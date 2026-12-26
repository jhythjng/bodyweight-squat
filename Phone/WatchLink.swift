import Foundation
import HealthKit
import WatchConnectivity

/// 워치와의 연결. 운동 중에는 운동 세션으로 주고받고, 안 되면 워치 연결 기능으로 보낸다.
/// 콜백은 모두 메인 스레드로 온다.
final class WatchLink: NSObject {
    enum State { case ready, noApp, noWatch }

    /// 상태와 그것이 온 길.
    var onSnapshot: ((Snapshot, String) -> Void)?
    var onMotion: ((Result<Void, Error>) -> Void)?
    /// 워치로 가는 길이 새로 열렸다.
    var onOpen: (() -> Void)?
    var onWorkout: ((Result<Workout, Error>) -> Void)?
    var onState: ((State) -> Void)?

    private let health = HKHealthStore()
    private var session: HKWorkoutSession?

    override init() {
        super.init()
        #if targetEnvironment(simulator)
        if !UserDefaults.standard.bool(forKey: "fake") {
            wire = Wire("phone", to: "watch") { [weak self] data, isFile in
                if isFile { self?.onWorkout?(Result { try JSONDecoder().decode(Workout.self, from: data) }) } else { self?.receive(data, "시험") }
            }
        }
        #endif
        if HKHealthStore.isHealthDataAvailable() {
            health.workoutSessionMirroringStartHandler = { [weak self] session in
                DispatchQueue.main.async {
                    session.delegate = self
                    self?.session = session
                    self?.onOpen?()
                }
            }
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    /// 워치 앱을 연다. 처음 한 번은 건강 권한을 묻는다.
    func open() async throws {
        #if !targetEnvironment(simulator)
        let workout = HKObjectType.workoutType()
        try await health.requestAuthorization(toShare: [workout], read: [
            HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), workout,
        ])
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .functionalStrengthTraining
        configuration.locationType = .indoor
        try await health.startWatchApp(toHandle: configuration)
        #endif
    }

    func send(_ command: Command) {
        guard let data = try? JSONEncoder().encode(command) else { return }
        // 두 길로 함께 보낸다. 워치는 같은 번호의 명령을 한 번만 따른다.
        sendMessage(data)
        session?.sendToRemoteWorkoutSession(data: data) { _, _ in }
    }

    /// 워치 앱이 쉬고 있어도 언젠가는 닿게 맡긴다.
    func leave(_ command: Command) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, let data = try? JSONEncoder().encode(command) else { return }
        WCSession.default.transferUserInfo(["command": data])
    }

    #if targetEnvironment(simulator)
    private var wire: Wire?
    #endif

    private func sendMessage(_ data: Data) {
        #if targetEnvironment(simulator)
        wire?.send(data)
        #endif
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isReachable else { return }
        WCSession.default.sendMessageData(data, replyHandler: nil)
    }

    private func receive(_ data: Data, _ path: String) {
        guard let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        DispatchQueue.main.async { self.onSnapshot?(snapshot, path) }
    }

    static let motions = URL.applicationSupportDirectory.appendingPathComponent("motions")

    private static func keep(_ file: URL) throws {
        try FileManager.default.createDirectory(at: motions, withIntermediateDirectories: true)
        let target = motions.appendingPathComponent(file.lastPathComponent)
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.copyItem(at: file, to: target)
    }

    private func checkState() {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let state: State = !session.isPaired ? .noWatch : session.isWatchAppInstalled ? .ready : .noApp
        DispatchQueue.main.async { self.onState?(state) }
    }
}

extension WatchLink: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        data.forEach { receive($0, "운동 세션") }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?) {
        forget(workoutSession)
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState, date: Date) {
        if toState == .ended { forget(workoutSession) }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) { forget(workoutSession) }

    private func forget(_ old: HKWorkoutSession) {
        DispatchQueue.main.async { if self.session === old { self.session = nil } }
    }
}

extension WatchLink: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) { checkState() }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async { self.onOpen?() }
    }

    func sessionWatchStateDidChange(_ session: WCSession) { checkState() }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data) { receive(messageData, "메시지") }

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        // 이 함수가 끝나면 시스템이 파일을 지우므로 여기서 바로 읽는다.
        if file.fileURL.pathExtension == "motion" {
            let result = Result { try Self.keep(file.fileURL) }
            return DispatchQueue.main.async { self.onMotion?(result) }
        }
        let result = Result { try WorkoutStore.read(file.fileURL) }
        DispatchQueue.main.async { self.onWorkout?(result) }
    }
}
