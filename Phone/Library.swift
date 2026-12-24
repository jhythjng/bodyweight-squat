import Combine
import Foundation
import WatchConnectivity

/// 워치에서 온 운동을 보관하고, 설정과 오늘 개수를 워치에 알린다.
final class Library: NSObject, ObservableObject {
    @Published private(set) var workouts: [Workout] = []
    @Published var settings = UserDefaults.standard.settings {
        didSet {
            guard settings != oldValue else { return }
            UserDefaults.standard.settings = settings
            tellWatch()
        }
    }
    @Published var problem: String?

    private var store: WorkoutStore?

    override init() {
        super.init()
        do {
            store = try WorkoutStore(name: "workouts")
        } catch {
            problem = error.localizedDescription
        }
        #if targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey: "sample") { Sample.fill(store) }
        #endif
        refresh()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func today(_ now: Date) -> Int {
        workouts.filter { Calendar.current.isDate($0.start, inSameDayAs: now) }.reduce(0) { $0 + $1.reps }
    }

    func update(_ workout: Workout) {
        perform { try store?.save(workout) }
    }

    func delete(_ workout: Workout) {
        // 워치가 다시 보내도 되살아나지 않게 기억해 둔다.
        deleted = (deleted + [workout.id.uuidString]).suffix(200)
        perform { try store?.delete(workout.id) }
    }

    private func perform(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            problem = error.localizedDescription
        }
        refresh()
        tellWatch()
    }

    private var deleted: [String] {
        get { UserDefaults.standard.stringArray(forKey: "deleted") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "deleted") }
    }

    private func refresh() {
        workouts = store?.load() ?? []
    }

    private func tellWatch() {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isWatchAppInstalled else { return }
        let now = Date()
        let known = workouts.filter { Calendar.current.isDate($0.start, inSameDayAs: now) }.map(\.id)
        let state = PhoneState(settings: settings, day: now, reps: today(now),
                               known: known + deleted.compactMap(UUID.init(uuidString:)))
        do {
            try session.updateApplicationContext(state.message)
        } catch {
            problem = "설정을 워치에 보내지 못했습니다. \(error.localizedDescription)"
        }
    }
}

extension Library: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        DispatchQueue.main.async { self.tellWatch() }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.tellWatch() }
    }

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        // 이 함수가 끝나면 시스템이 파일을 지우므로 여기서 바로 읽는다.
        let result = Result { try WorkoutStore.read(file.fileURL) }
        DispatchQueue.main.async {
            switch result {
            case .success(let workout):
                // 이미 있는 운동은 폰에서 고쳤을 수 있으므로 덮어쓰지 않는다.
                guard !self.deleted.contains(workout.id.uuidString),
                      !self.workouts.contains(where: { $0.id == workout.id }) else { return self.tellWatch() }
                self.update(workout)
            case .failure(let error):
                self.problem = "워치에서 온 운동을 읽지 못했습니다. \(error.localizedDescription)"
            }
        }
    }
}

#if targetEnvironment(simulator)
/// 화면 검사용 예시 운동. 실제 기기용 빌드에는 들어가지 않는다.
private enum Sample {
    static func fill(_ store: WorkoutStore?) {
        guard let store, store.files.isEmpty else { return }
        let day = 86_400.0
        for (ago, reps) in [(0.0, [20, 20]), (1, [20, 20, 20]), (1.2, [20, 20, 20]), (3, [25, 25, 25, 25]), (9, [20, 20, 18])] {
            let length = Double(reps.count) * 120 - 54
            let hearts = stride(from: 0.0, through: length, by: 5).map { t -> Workout.Heart in
                let inSet = t.truncatingRemainder(dividingBy: 120)
                let base = 95 + min(t / 120, 2) * 14
                return .init(time: t, rate: inSet < 60 ? base + inSet * 0.65 : base + 39 - (inSet - 60) * 0.4)
            }
            let start = Date().addingTimeInterval(-ago * day - 600)
            try? store.save(Workout(
                id: UUID(), start: start, end: start.addingTimeInterval(length), duration: length,
                sets: reps.enumerated().map { .init(reps: $1, pace: 2.8 + Double($0) * 0.2, heartRate: 118 + $0 * 9) },
                hearts: hearts, zones: HeartZones(age: 40)
            ))
        }
    }
}
#endif
