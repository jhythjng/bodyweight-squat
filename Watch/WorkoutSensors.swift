import CoreMotion
import Foundation
import HealthKit

/// 운동 중에 필요한 기기 기능. 모든 콜백은 메인 스레드로 온다.
protocol WorkoutSensors: AnyObject {
    func start(onMotion: @escaping (Vector, Vector) -> Void,
               onHeart: @escaping (Double) -> Void,
               onCalories: @escaping (Double) -> Void,
               onData: @escaping (Data) -> Void,
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Error?) -> Void)

    /// 폰으로 보낸다. 보내지 못했으면 false.
    func send(_ data: Data, completion: @escaping (Bool) -> Void)

    /// 운동은 끝났지만 폰의 답을 기다리는 동안. 세션은 열어 둔다.
    func pauseMotion()

    /// 운동 세션을 닫는다. 이때부터 워치는 운동 중이 아니다.
    /// - Parameter keep: 운동을 애플 건강에 남기려면 그 운동의 번호.
    func stop(keep: UUID?, completion: @escaping (String?) -> Void)

    /// 애플 건강에 남긴 운동을 지운다. 아직 남기는 중이면 남긴 뒤에 지운다.
    func erase(_ id: UUID)
}

func makeSensors() -> WorkoutSensors {
    #if targetEnvironment(simulator)
    return FakeSensors()
    #else
    return DeviceSensors()
    #endif
}

struct WorkoutError: LocalizedError {
    var errorDescription: String?
}

/// 실제 워치. 운동 세션을 열어 화면이 꺼져도 계속 세고, 심박과 운동을 애플 건강에 저장한다.
final class DeviceSensors: NSObject, WorkoutSensors {
    private let health = HKHealthStore()
    private let motion = CMMotionManager()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var onHeart: ((Double) -> Void)?
    private var onCalories: ((Double) -> Void)?
    private var onData: ((Data) -> Void)?
    private var onEnd: ((String) -> Void)?
    private var isMirroring = false
    private var lastTry = Date.distantPast

    func start(onMotion: @escaping (Vector, Vector) -> Void,
               onHeart: @escaping (Double) -> Void,
               onCalories: @escaping (Double) -> Void,
               onData: @escaping (Data) -> Void,
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Error?) -> Void) {
        self.onHeart = onHeart
        self.onCalories = onCalories
        self.onData = onData
        self.onEnd = onEnd
        Task { @MainActor in
            do {
                try await self.askPermission()
                try self.openSession()
                self.motion.deviceMotionUpdateInterval = 1 / SquatCounter.hz
                self.motion.startDeviceMotionUpdates(to: .main) { data, _ in
                    guard let data else { return }
                    let a = data.userAcceleration, g = data.gravity
                    onMotion(Vector(x: a.x, y: a.y, z: a.z), Vector(x: g.x, y: g.y, z: g.z))
                }
                completion(nil)
            } catch {
                self.discard()
                completion(error)
            }
        }
    }

    func send(_ data: Data, completion: @escaping (Bool) -> Void) {
        guard let session, isMirroring else {
            mirror()
            return completion(false)
        }
        session.sendToRemoteWorkoutSession(data: data) { [weak self] success, _ in
            DispatchQueue.main.async {
                if !success { self?.isMirroring = false }
                completion(success)
            }
        }
    }

    func pauseMotion() {
        motion.stopDeviceMotionUpdates()
        session?.stopActivity(with: Date())
    }

    func stop(keep: UUID?, completion: @escaping (String?) -> Void) {
        motion.stopDeviceMotionUpdates()
        guard let session, let builder else { return completion(nil) }
        // 비워 두면 뒤늦게 오는 콜백이 다음 운동에 섞이지 않는다.
        self.session = nil
        self.builder = nil
        onHeart = nil
        onCalories = nil
        onData = nil
        onEnd = nil
        isMirroring = false
        guard let id = keep else {
            session.end()
            builder.discardWorkout()
            return completion(nil)
        }
        // 세션을 먼저 닫으면 남기는 도중에 앱이 멈출 수 있다. 다만 남기는 일이 늦어져도 세션은 닫는다.
        if session.state == .running || session.state == .paused { session.stopActivity(with: Date()) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { session.end() }
        Task { @MainActor in
            defer { session.end() }
            do {
                try await builder.endCollection(at: Date())
                if let workout = try await builder.finishWorkout() { self.remember(workout.uuid, for: id) }
                completion(nil)
            } catch {
                completion("개수는 저장했지만 애플 건강에는 남기지 못했습니다. \(error.localizedDescription)")
            }
        }
    }

    // MARK: 애플 건강에 남긴 운동

    /// 운동 번호와 애플 건강의 번호. 저장하지 않기로 하면 찾아 지운다.
    private var kept: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "kept") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "kept") }
    }
    private var unwanted: Set<UUID> = []

    private func remember(_ workout: UUID, for id: UUID) {
        var all = kept
        // 답이 늦게 와도 되게 최근 것만 남겨 둔다.
        if all.count > 30 { all = [:] }
        all[id.uuidString] = workout.uuidString
        kept = all
        if unwanted.remove(id) != nil { erase(id) }
    }

    func erase(_ id: UUID) {
        guard let found = kept[id.uuidString].flatMap(UUID.init(uuidString:)) else {
            unwanted.insert(id)
            return
        }
        health.deleteObjects(of: .workoutType(), predicate: HKQuery.predicateForObject(with: found)) { [weak self] success, _, _ in
            guard success else { return }
            DispatchQueue.main.async { self?.kept[id.uuidString] = nil }
        }
    }

    // MARK: 내부

    @MainActor
    private func askPermission() async throws {
        guard motion.isDeviceMotionAvailable, HKHealthStore.isHealthDataAvailable() else {
            throw WorkoutError(errorDescription: "이 워치에서는 스쿼트를 셀 수 없습니다.")
        }
        let workout = HKObjectType.workoutType()
        try await health.requestAuthorization(toShare: [workout], read: [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            workout,
        ])
        guard health.authorizationStatus(for: workout) == .sharingAuthorized else {
            throw WorkoutError(errorDescription: "아이폰의 건강 앱에서 맨몸스쿼트의 운동 권한을 켜 주세요.")
        }
    }

    @MainActor
    private func openSession() throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .functionalStrengthTraining
        configuration.locationType = .indoor
        let session = try HKWorkoutSession(healthStore: health, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: configuration)
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder
        let now = Date()
        session.startActivity(with: now)
        lastTry = .distantPast
        mirror()
        builder.beginCollection(withStart: now) { [weak self] success, error in
            guard !success else { return }
            DispatchQueue.main.async {
                self?.onEnd?(error?.localizedDescription ?? "심박 기록을 시작하지 못했습니다.")
            }
        }
    }

    /// 폰에 같은 세션을 연다. 끊기면 다음에 보낼 때 다시 연다.
    private func mirror() {
        guard let session, Date().timeIntervalSince(lastTry) > 4 else { return }
        lastTry = Date()
        session.startMirroringToCompanionDevice { [weak self] success, _ in
            DispatchQueue.main.async {
                guard session === self?.session else { return }
                self?.isMirroring = success
            }
        }
    }

    private func discard() {
        motion.stopDeviceMotionUpdates()
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
        isMirroring = false
    }
}

extension DeviceSensors: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended else { return }
        DispatchQueue.main.async {
            // 직접 끝낸 세션은 이미 비워 두었으므로 여기에 걸리지 않는다.
            guard workoutSession === self.session else { return }
            self.onEnd?("다른 운동이 시작되어 여기까지 저장했습니다.")
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard workoutSession === self.session else { return }
            self.onEnd?(error.localizedDescription)
        }
    }

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let heart = HKQuantityType(.heartRate), energy = HKQuantityType(.activeEnergyBurned)
        let rate = collectedTypes.contains(heart) ? workoutBuilder.statistics(for: heart)?.mostRecentQuantity()?
            .doubleValue(for: .count().unitDivided(by: .minute())) : nil
        let calories = collectedTypes.contains(energy) ? workoutBuilder.statistics(for: energy)?.sumQuantity()?
            .doubleValue(for: .kilocalorie()) : nil
        DispatchQueue.main.async {
            guard workoutBuilder === self.builder else { return }
            if let rate { self.onHeart?(rate) }
            if let calories { self.onCalories?(calories) }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        DispatchQueue.main.async {
            guard workoutSession === self.session else { return }
            data.forEach { self.onData?($0) }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
        DispatchQueue.main.async {
            guard workoutSession === self.session else { return }
            self.isMirroring = false
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

#if targetEnvironment(simulator)
/// 시뮬레이터에는 움직임 센서와 심박이 없어서 가짜 값을 흘려보낸다. 실제 워치용 빌드에는 들어가지 않는다.
final class FakeSensors: WorkoutSensors {
    private var timer: Timer?
    private var squats = FakeSquats()
    private var ticks = 0
    private var rate = 96.0

    func start(onMotion: @escaping (Vector, Vector) -> Void,
               onHeart: @escaping (Double) -> Void,
               onCalories: @escaping (Double) -> Void,
               onData: @escaping (Data) -> Void,
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Error?) -> Void) {
        squats = FakeSquats()
        ticks = 0
        rate = 96
        timer = Timer.scheduledTimer(withTimeInterval: 1 / SquatCounter.hz, repeats: true) { [weak self] _ in
            guard let self else { return }
            let value = self.squats.next()
            onMotion(value.acceleration, value.gravity)
            self.ticks += 1
            if self.ticks % 50 == 0 {
                self.rate += (150 - self.rate) * 0.06
                onHeart(self.rate)
            }
        }
        completion(nil)
    }

    func send(_ data: Data, completion: @escaping (Bool) -> Void) { completion(false) }

    func pauseMotion() { timer?.invalidate() }

    func erase(_ id: UUID) {}

    func stop(keep: UUID?, completion: @escaping (String?) -> Void) {
        timer?.invalidate()
        timer = nil
        completion(nil)
    }
}
#endif
