import Foundation

/// 세트와 휴식을 진행하는 규칙. 시각을 밖에서 받으므로 기기 없이 검사할 수 있다.
struct WorkoutFlow {
    enum Phase: Equatable {
        case ready(until: Date)
        case active
        case resting(until: Date)
        case finished
    }

    /// 화면과 진동이 알아야 할 변화.
    enum Event: Equatable {
        case setStarted
        case counted(Int)
        case setFinished
        case workoutFinished
    }

    static let countdown = 3.0

    let settings: Settings
    let start: Date
    private(set) var phase: Phase
    private(set) var reps = 0
    /// 방금 한 개에 걸린 시간(초). 앞 개수가 끝난 때부터 잰다.
    private(set) var lastPace: Double?
    private(set) var sets: [Workout.Set] = []
    private(set) var hearts: [Workout.Heart] = []

    private var pausedAt: Date?
    private var pausedTotal = 0.0
    private var lastRep: Date?
    private var paces: [Double] = []
    private var setStart = 0.0
    private var end: Date?

    init(settings: Settings, now: Date) {
        self.settings = settings
        start = now
        phase = .ready(until: now.addingTimeInterval(Self.countdown))
    }

    var isPaused: Bool { pausedAt != nil }

    /// 지금 하고 있거나 방금 끝낸 세트. 1부터.
    var setNumber: Int {
        switch phase {
        case .ready, .active: return min(sets.count + 1, settings.sets)
        case .resting, .finished: return max(sets.count, 1)
        }
    }

    func elapsed(_ now: Date) -> Double {
        max(0, (end ?? pausedAt ?? now).timeIntervalSince(start) - pausedTotal)
    }

    /// 준비나 휴식이 끝날 때까지 남은 시간(초).
    func remaining(_ now: Date) -> Double {
        switch phase {
        case .ready(let until), .resting(let until): return max(0, until.timeIntervalSince(pausedAt ?? now))
        case .active, .finished: return 0
        }
    }

    /// 센서를 세야 하는 때.
    var isCounting: Bool { phase == .active && !isPaused }

    // MARK: 진행

    mutating func tick(_ now: Date) -> Event? {
        guard !isPaused else { return nil }
        switch phase {
        case .ready(let until) where now >= until: return beginSet(now)
        case .resting(let until) where now >= until: return beginSet(now)
        default: return nil
        }
    }

    mutating func rep(_ now: Date) -> Event? {
        guard isCounting else { return nil }
        reps += 1
        if let lastRep {
            let pace = now.timeIntervalSince(lastRep)
            lastPace = pace
            paces.append(pace)
        }
        lastRep = now
        guard reps >= settings.reps else { return .counted(reps) }
        closeSet(now)
        if sets.count >= settings.sets {
            finish(now)
            return .workoutFinished
        }
        phase = .resting(until: now.addingTimeInterval(Double(settings.rest)))
        return .setFinished
    }

    mutating func heart(_ rate: Double, _ now: Date) {
        guard phase != .finished, !isPaused else { return }
        hearts.append(Workout.Heart(time: elapsed(now), rate: rate))
    }

    // MARK: 사용자 동작

    mutating func pause(_ now: Date) {
        guard !isPaused, phase != .finished else { return }
        pausedAt = now
    }

    mutating func resume(_ now: Date) {
        guard let pausedAt else { return }
        let gap = now.timeIntervalSince(pausedAt)
        pausedTotal += gap
        self.pausedAt = nil
        // 멈춘 시간은 속도와 휴식에 넣지 않는다.
        lastRep = nil
        switch phase {
        case .ready(let until): phase = .ready(until: until.addingTimeInterval(gap))
        case .resting(let until): phase = .resting(until: until.addingTimeInterval(gap))
        case .active, .finished: break
        }
    }

    /// 휴식 중에 방금 끝낸 세트의 개수를 고친다.
    mutating func adjust(_ change: Int) {
        guard case .resting = phase, let last = sets.indices.last else { return }
        sets[last].reps = max(0, sets[last].reps + change)
    }

    mutating func skipRest(_ now: Date) -> Event? {
        guard case .resting = phase else { return nil }
        if isPaused { resume(now) }
        return beginSet(now)
    }

    mutating func stop(_ now: Date) {
        guard phase != .finished else { return }
        if isPaused { resume(now) }
        if phase == .active, reps > 0 { closeSet(now) }
        finish(now)
    }

    /// 한 개도 하지 않았으면 남길 것이 없다.
    func workout(zones: HeartZones) -> Workout? {
        let done = sets.filter { $0.reps > 0 }
        guard let end, !done.isEmpty else { return nil }
        return Workout(id: UUID(), start: start, end: end, duration: elapsed(end), sets: done, hearts: hearts, zones: zones)
    }

    // MARK: 내부

    private mutating func beginSet(_ now: Date) -> Event {
        phase = .active
        reps = 0
        lastPace = nil
        lastRep = nil
        paces = []
        setStart = elapsed(now)
        return .setStarted
    }

    private mutating func closeSet(_ now: Date) {
        let rates = hearts.filter { $0.time >= setStart }.map(\.rate)
        sets.append(Workout.Set(
            reps: reps,
            pace: paces.isEmpty ? nil : paces.reduce(0, +) / Double(paces.count),
            heartRate: rates.isEmpty ? nil : Int((rates.reduce(0, +) / Double(rates.count)).rounded())
        ))
    }

    private mutating func finish(_ now: Date) {
        end = now
        phase = .finished
    }
}
