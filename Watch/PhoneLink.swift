import Combine
import Foundation
import WatchConnectivity

/// 끝난 운동을 워치에 먼저 저장하고 폰으로 보낸다. 폰에서 바꾼 설정도 받는다.
final class PhoneLink: NSObject, ObservableObject {
    @Published private(set) var settings = UserDefaults.standard.settings
    @Published private(set) var today = 0
    @Published var problem: String?

    /// 아직 폰에 닿지 않은 운동.
    private var waiting: WorkoutStore?
    /// 폰에 닿은 운동. 오늘 개수를 세는 데만 쓰고 하루가 지나면 지운다.
    private var sent: WorkoutStore?
    private var phone: PhoneState?

    override init() {
        super.init()
        do {
            waiting = try WorkoutStore(name: "waiting")
            sent = try WorkoutStore(name: "sent")
        } catch {
            problem = error.localizedDescription
        }
        WCSession.default.delegate = self
        WCSession.default.activate()
        refresh()
    }

    func save(_ workout: Workout) {
        do {
            guard let waiting else { throw CocoaError(.fileWriteUnknown) }
            try waiting.save(workout)
        } catch {
            problem = "운동을 저장하지 못했습니다. \(error.localizedDescription)"
        }
        refresh()
        send()
    }

    /// 날짜가 바뀌었을 수 있으므로 화면을 열 때도 부른다.
    func refresh() {
        let calendar = Calendar.current
        for workout in sent?.load() ?? [] where !calendar.isDateInToday(workout.start) {
            try? sent?.delete(workout.id)
        }
        today = PhoneState.today(phone, watch: (waiting?.load() ?? []) + (sent?.load() ?? []), now: Date())
    }

    private func send() {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let sending = Set(session.outstandingFileTransfers.map { $0.file.fileURL.lastPathComponent })
        for file in waiting?.files ?? [] where !sending.contains(file.lastPathComponent) {
            session.transferFile(file, metadata: nil)
        }
    }

    private func receive(_ message: [String: Any]) {
        guard let state = PhoneState(message: message) else { return }
        phone = state
        settings = state.settings
        UserDefaults.standard.settings = state.settings
        refresh()
    }
}

extension PhoneLink: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        let message = session.receivedApplicationContext
        DispatchQueue.main.async {
            self.receive(message)
            self.send()
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async { self.receive(applicationContext) }
    }

    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        let name = fileTransfer.file.fileURL.deletingPathExtension().lastPathComponent
        DispatchQueue.main.async {
            // 실패한 운동은 남겨 두고 다음에 앱을 열거나 저장할 때 다시 보낸다.
            guard error == nil, let id = UUID(uuidString: name), let waiting = self.waiting,
                  let workout = try? WorkoutStore.read(waiting.url(id)) else { return }
            try? self.sent?.save(workout)
            try? waiting.delete(id)
            self.refresh()
        }
    }
}
