import CoreMotion
import Foundation
import HealthKit

/// 운동 중에 필요한 기기 기능. 모든 콜백은 메인 스레드로 온다.
protocol WorkoutSensors: AnyObject {
    func start(onMotion: @escaping (Vector, Vector) -> Void,
               onHeart: @escaping (Double) -> Void,
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Result<HeartZones, Error>) -> Void)

    /// - Parameter keep: 애플 건강에 운동을 남길지.
    func stop(keep: Bool, completion: @escaping (String?) -> Void)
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
    private var onEnd: ((String) -> Void)?

    func start(onMotion: @escaping (Vector, Vector) -> Void,
               onHeart: @escaping (Double) -> Void,
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Result<HeartZones, Error>) -> Void) {
        self.onHeart = onHeart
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
                completion(.success(await self.loadZones()))
            } catch {
                self.discard()
                completion(.failure(error))
            }
        }
    }

    func stop(keep: Bool, completion: @escaping (String?) -> Void) {
        motion.stopDeviceMotionUpdates()
        guard let session, let builder else { return completion(nil) }
        // 비워 두면 뒤늦게 오는 콜백이 다음 운동에 섞이지 않는다.
        self.session = nil
        self.builder = nil
        onHeart = nil
        onEnd = nil
        session.end()
        Task { @MainActor in
            guard keep else {
                builder.discardWorkout()
                return completion(nil)
            }
            do {
                try await builder.endCollection(at: Date())
                _ = try await builder.finishWorkout()
                completion(nil)
            } catch {
                completion("개수는 저장했지만 애플 건강에는 남기지 못했습니다. \(error.localizedDescription)")
            }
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
            HKCharacteristicType(.dateOfBirth),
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
        builder.beginCollection(withStart: now) { [weak self] success, error in
            guard !success else { return }
            DispatchQueue.main.async {
                self?.onEnd?(error?.localizedDescription ?? "심박 기록을 시작하지 못했습니다.")
            }
        }
    }

    private func discard() {
        motion.stopDeviceMotionUpdates()
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
    }

    /// 애플 건강에 설정된 내 심박 구간. 읽을 수 없으면 나이로 나눈다.
    @MainActor
    private func loadZones() async -> HeartZones {
        #if compiler(>=6.4)
        if #available(watchOS 27, *),
           let mine = try? await health.preferredWorkoutZoneConfiguration(for: HKQuantityType(.heartRate)),
           mine.zones.count == HeartZones.names.count {
            let unit = HKUnit.count().unitDivided(by: .minute())
            let starts = mine.zones.dropFirst().compactMap { $0.minimum?.doubleValue(for: unit) }
            if starts.count == HeartZones.names.count - 1 { return HeartZones(starts: starts) }
        }
        #endif
        let birth = (try? health.dateOfBirthComponents())?.year
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        return HeartZones(age: birth.map { year - $0 })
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
        let type = HKQuantityType(.heartRate)
        guard collectedTypes.contains(type),
              let rate = workoutBuilder.statistics(for: type)?.mostRecentQuantity()?
                  .doubleValue(for: .count().unitDivided(by: .minute())) else { return }
        DispatchQueue.main.async {
            guard workoutBuilder === self.builder else { return }
            self.onHeart?(rate)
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
               onEnd: @escaping (String) -> Void,
               completion: @escaping (Result<HeartZones, Error>) -> Void) {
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
        completion(.success(HeartZones(age: 40)))
    }

    func stop(keep: Bool, completion: @escaping (String?) -> Void) {
        timer?.invalidate()
        timer = nil
        completion(nil)
    }
}
#endif
