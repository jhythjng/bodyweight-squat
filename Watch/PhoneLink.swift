import Combine
import Foundation
import WatchConnectivity

/// 폰과의 연결. 끝난 운동은 워치에 먼저 저장하고 파일로 보내므로, 운동 중에 연결이 끊겨도 사라지지 않는다.
final class PhoneLink: NSObject, ObservableObject {
    @Published var problem: String?
    var onCommand: ((Command) -> Void)?

    /// 아직 폰에 닿지 않은 운동.
    private var waiting: WorkoutStore?

    override init() {
        super.init()
        do {
            waiting = try WorkoutStore(name: "waiting")
        } catch {
            problem = error.localizedDescription
        }
        #if targetEnvironment(simulator)
        wire = Wire("watch", to: "phone") { [weak self] data, _ in
            if let command = try? JSONDecoder().decode(Command.self, from: data) { self?.onCommand?(command) }
        }
        #endif
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// 운동 세션으로 보내지 못할 때 쓰는 두 번째 길.
    func send(_ data: Data) {
        #if targetEnvironment(simulator)
        // -mute 9: 앱을 연 지 9초부터 폰과 끊긴다.
        let mute = UserDefaults.standard.double(forKey: "mute")
        if mute == 0 || Date().timeIntervalSince(opened) < mute { wire?.send(data) }
        #endif
        guard WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
        WCSession.default.sendMessageData(data, replyHandler: nil)
    }

    #if targetEnvironment(simulator)
    private var wire: Wire?
    private let opened = Date()
    #endif

    func save(_ workout: Workout) {
        #if targetEnvironment(simulator)
        if let data = try? JSONEncoder().encode(workout) { wire?.send(data, isFile: true) }
        #endif
        do {
            guard let waiting else { throw CocoaError(.fileWriteUnknown) }
            try waiting.save(workout)
        } catch {
            problem = "운동을 저장하지 못했습니다. \(error.localizedDescription)"
        }
        sendFiles()
    }

    func save(_ recording: Recording) {
        do {
            try FileManager.default.createDirectory(at: Self.motions, withIntermediateDirectories: true)
            let name = "\(recording.kind.rawValue)-\(Int(recording.start.timeIntervalSince1970)).motion"
            try recording.file.write(to: Self.motions.appendingPathComponent(name), options: .atomic)
        } catch {
            problem = "움직임을 기록하지 못했습니다. \(error.localizedDescription)"
        }
        sendFiles()
    }

    private static let motions = URL.applicationSupportDirectory.appendingPathComponent("motions")

    func sendFiles() {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let motions = (try? FileManager.default.contentsOfDirectory(at: Self.motions, includingPropertiesForKeys: nil)) ?? []
        let sending = Set(session.outstandingFileTransfers.map { $0.file.fileURL.lastPathComponent })
        for file in (waiting?.files ?? []) + motions where !sending.contains(file.lastPathComponent) {
            session.transferFile(file, metadata: nil)
        }
    }
}

extension PhoneLink: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        DispatchQueue.main.async { self.sendFiles() }
    }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        guard let command = try? JSONDecoder().decode(Command.self, from: messageData) else { return }
        DispatchQueue.main.async { self.onCommand?(command) }
    }

    /// 워치 앱이 쉬고 있어도 시스템이 깨워 건네는 명령.
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        guard let data = userInfo["command"] as? Data else { return }
        self.session(session, didReceiveMessageData: data)
    }

    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        let name = fileTransfer.file.fileURL.deletingPathExtension().lastPathComponent
        DispatchQueue.main.async {
            // 실패한 운동은 남겨 두고 다음에 앱을 열거나 저장할 때 다시 보낸다.
            guard error == nil else { return }
            if fileTransfer.file.fileURL.pathExtension == "motion" {
                try? FileManager.default.removeItem(at: Self.motions.appendingPathComponent(name + ".motion"))
                return
            }
            guard let id = UUID(uuidString: name) else { return }
            try? self.waiting?.delete(id)
        }
    }
}
