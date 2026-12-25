import Combine
import Foundation

/// 끝난 운동과 설정을 보관한다.
final class Library: ObservableObject {
    @Published private(set) var workouts: [Workout] = [] {
        didSet { records = Records(workouts, now: Date()) }
    }
    @Published private(set) var records = Records([], now: Date())
    @Published var settings = UserDefaults.standard.settings {
        didSet { if settings != oldValue { UserDefaults.standard.settings = settings } }
    }
    @Published var problem: String?
    /// 게임 지도에서 보고 있는 세계. 그동안 화면을 그 세계의 테마로 바꾼다.
    @Published var visiting: String?

    private var store: WorkoutStore?
    /// 완료 화면에서 저장할지 고르는 중인 운동. 고르기 전에 앱이 꺼지면 다음에 열 때 저장한다.
    private var undecided: WorkoutStore?
    private var deciding: UUID?

    init() {
        do {
            store = try WorkoutStore(name: "workouts")
            undecided = try WorkoutStore(name: "undecided")
        } catch {
            problem = error.localizedDescription
        }
        #if targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey: "sample") { Sample.fill(store) }
        #endif
        for workout in undecided?.load() ?? [] {
            try? store?.save(workout)
            try? undecided?.delete(workout.id)
        }
        refresh()
    }

    /// 이 운동까지 더했을 때의 기록.
    func records(with workout: Workout) -> Records {
        Records(workouts.filter { $0.id != workout.id } + [workout], now: Date())
    }

    /// 날짜가 바뀌었을 수 있으므로 앱을 열 때도 부른다.
    func refresh() { workouts = store?.load() ?? [] }

    func update(_ workout: Workout) { perform { try store?.save(workout) } }

    func delete(_ workout: Workout) {
        forget(workout.id)
        perform { try store?.delete(workout.id) }
    }

    // MARK: 완료 화면

    func hold(_ workout: Workout) {
        deciding = workout.id
        try? undecided?.save(workout)
    }

    func keep(_ workout: Workout) {
        if workout.passes, let step = workout.plan?.step {
            settings.steps[step.program] = max(settings.steps[step.program] ?? 0, step.index + 1)
        }
        update(workout)
        release(workout.id)
    }

    func discard(_ workout: Workout) {
        forget(workout.id)
        release(workout.id)
    }

    private func release(_ id: UUID) {
        try? undecided?.delete(id)
        if deciding == id { deciding = nil }
    }

    /// 워치가 파일로 보낸 운동. 완료 화면에서 이미 다룬 운동이면 넘어간다.
    func receive(_ result: Result<Workout, Error>) {
        switch result {
        case .success(let workout):
            guard workout.id != deciding, !deleted.contains(workout.id.uuidString),
                  !workouts.contains(where: { $0.id == workout.id }) else { return }
            keep(workout)
        case .failure(let error):
            problem = "워치에서 온 운동을 읽지 못했습니다. \(error.localizedDescription)"
        }
    }

    // MARK: 내부

    private func perform(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            problem = error.localizedDescription
        }
        refresh()
    }

    /// 워치가 다시 보내도 되살아나지 않게 기억해 둔다.
    private func forget(_ id: UUID) { deleted = (deleted + [id.uuidString]).suffix(200) }

    private var deleted: [String] {
        get { UserDefaults.standard.stringArray(forKey: "deleted") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "deleted") }
    }
}

#if targetEnvironment(simulator)
/// 화면 검사용 예시 운동. 실제 기기용 빌드에는 들어가지 않는다.
private enum Sample {
    static func fill(_ store: WorkoutStore?) {
        guard let store, store.files.isEmpty else { return }
        for ago in 0..<120 {
            let recent = [40, 33, 30, 48, 45]
            let reps = ago < 5 ? recent[ago] : ago == 5 ? 0 : (ago * 7 + ago % 5 * 3) % 9 < (ago < 60 ? 4 : 2) ? 20 + ago * 13 % 40 : 0
            guard reps > 0 else { continue }
            let sets = [reps / 2, reps - reps / 2], length = 186.0
            let hearts = stride(from: 0.0, through: length, by: 5).map { t -> Workout.Heart in
                let inSet = t.truncatingRemainder(dividingBy: 120), base = 95 + min(t / 120, 2) * 14
                return .init(time: t, rate: inSet < 60 ? base + inSet * 0.65 : base + 39 - (inSet - 60) * 0.4)
            }
            let start = Date().addingTimeInterval(-Double(ago) * 86_400 - 600)
            try? store.save(Workout(
                id: UUID(), start: start, end: start.addingTimeInterval(length), duration: length,
                sets: sets.enumerated().map { .init(reps: $1, pace: 2.8 + Double($0) * 0.2, heartRate: 118 + $0 * 9) },
                hearts: hearts, zones: HeartZones(age: 40)
            ))
        }
    }
}
#endif
