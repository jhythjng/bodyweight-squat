import Foundation

/// 세트와 휴식을 진행하는 규칙. 시각을 밖에서 받으므로 기기 없이 검사할 수 있다.
struct WorkoutFlow: Codable, Equatable {
    enum Phase: Codable, Equatable {
        case ready(until: Date)
        /// 시간 운동이면 끝나는 시각이 있다.
        case active(until: Date?)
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

    let plan: Plan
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
    /// 정한 운동을 끝까지 했다.
    private(set) var isComplete = false

    init(plan: Plan, now: Date) {
        self.plan = plan
        start = now
        phase = .ready(until: now.addingTimeInterval(Self.countdown))
    }

    var isPaused: Bool { pausedAt != nil }

    /// 지금 하고 있거나 방금 끝낸 세트. 1부터.
    var setNumber: Int {
        switch phase {
        case .ready, .active: return min(sets.count + 1, plan.goals.count)
        case .resting, .finished: return max(sets.count, 1)
        }
    }

    func elapsed(_ now: Date) -> Double {
        max(0, (end ?? pausedAt ?? now).timeIntervalSince(start) - pausedTotal)
    }

    /// 준비, 휴식, 시간 운동이 끝날 때까지 남은 시간(초).
    func remaining(_ now: Date) -> Double {
        switch phase {
        case .ready(let until), .resting(let until), .active(let until?):
            return max(0, until.timeIntervalSince(pausedAt ?? now))
        case .active(nil), .finished: return 0
        }
    }

    var isActive: Bool { if case .active = phase { return true } else { return false } }
    var isResting: Bool { if case .resting = phase { return true } else { return false } }

    /// 센서를 세야 하는 때.
    var isCounting: Bool { isActive && !isPaused }

    /// 지금 세트의 목표.
    var goal: Plan.Goal { plan.goals[min(setNumber, plan.goals.count) - 1] }

    /// 끝낸 세트와 지금 세트를 더한 개수.
    var total: Int { sets.reduce(isActive ? reps : 0) { $0 + $1.reps } }

    /// 지금 세트를 얼마나 했는지. 0부터 1까지.
    func part(_ now: Date) -> Double {
        guard isActive else { return 0 }
        switch goal {
        case .reps(let reps): return min(1, Double(self.reps) / Double(max(reps, 1)))
        case .time(let seconds): return min(1, max(0, 1 - remaining(now) / max(seconds, 1)))
        case .free: return 0
        }
    }

    /// 운동 전체를 얼마나 했는지. 자유 운동은 100개를 끝으로 본다.
    func progress(_ now: Date) -> Double {
        if plan.isFree { return min(1, Double(total) / 100) }
        return min(1, (Double(sets.count) + part(now)) / Double(plan.goals.count))
    }

    // MARK: 진행

    mutating func tick(_ now: Date) -> Event? {
        guard !isPaused else { return nil }
        switch phase {
        case .ready(let until) where now >= until: return beginSet(now)
        case .resting(let until) where now >= until: return beginSet(now)
        case .active(let until?) where now >= until: return endSet(until)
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
        return isReached ? endSet(now) : .counted(reps)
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
        case .active(let until): phase = .active(until: until?.addingTimeInterval(gap))
        case .finished: break
        }
    }

    /// 지금 세트나, 휴식 중이면 방금 끝낸 세트의 개수를 고친다.
    mutating func adjust(_ change: Int, _ now: Date) -> Event? {
        if isActive {
            reps = max(0, reps + change)
            return isReached ? endSet(now) : nil
        }
        if isResting, let last = sets.indices.last { sets[last].reps = max(0, sets[last].reps + change) }
        return nil
    }

    mutating func skipRest(_ now: Date) -> Event? {
        guard case .resting = phase else { return nil }
        if isPaused { resume(now) }
        return beginSet(now)
    }

    /// 쉬는 동안 이미 `reps`개를 했다. 그만큼 한 채로 다음 세트를 시작한다.
    mutating func startEarly(_ now: Date, reps done: Int) -> Event? {
        guard case .resting = phase, !isPaused else { return nil }
        let event = beginSet(now)
        reps = done
        lastRep = now
        return event
    }

    /// 쉬는 시간을 늘린다.
    mutating func extendRest(_ seconds: Double) {
        guard case .resting(let until) = phase else { return }
        phase = .resting(until: until.addingTimeInterval(seconds))
    }

    mutating func stop(_ now: Date) {
        guard phase != .finished else { return }
        if isPaused { resume(now) }
        if isActive, reps > 0 { closeSet(now) }
        finish(now)
    }

    /// 한 개도 하지 않았으면 남길 것이 없다.
    func workout(calories: Double? = nil) -> Workout? {
        guard let end, sets.contains(where: { $0.reps > 0 }) else { return nil }
        return Workout(id: plan.id, start: start, end: end, duration: elapsed(end), sets: sets, hearts: hearts,
                       zones: HeartZones(age: plan.age), plan: plan, calories: calories, isComplete: isComplete)
    }

    /// 자주 보내도 되도록 심박은 최근 1분만 남긴다.
    var light: WorkoutFlow {
        var copy = self
        let last = hearts.last?.time ?? 0
        copy.hearts = hearts.filter { $0.time > last - 60 }
        return copy
    }

    mutating func replaceHearts(_ all: [Workout.Heart]) { hearts = all }

    // MARK: 내부

    private var isReached: Bool {
        if case .reps(let goal) = goal { return reps >= goal } else { return false }
    }

    private mutating func endSet(_ now: Date) -> Event {
        closeSet(now)
        if sets.count >= plan.goals.count {
            isComplete = true
            finish(now)
            return .workoutFinished
        }
        phase = .resting(until: now.addingTimeInterval(plan.rest(after: sets.count)))
        return .setFinished
    }

    private mutating func beginSet(_ now: Date) -> Event {
        reps = 0
        lastPace = nil
        lastRep = nil
        paces = []
        setStart = elapsed(now)
        if case .time(let seconds) = plan.goals[sets.count] {
            phase = .active(until: now.addingTimeInterval(seconds))
        } else {
            phase = .active(until: nil)
        }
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

/// 소리 내어 거꾸로 세는 때.
enum Countdown: Equatable {
    /// 운동이나 다음 세트를 시작하기 전. 3, 2, 1.
    case start(Int)
    /// 시간 운동이 끝나기 전. 5부터 1까지.
    case end(Int)
    /// 목표까지 남은 개수. 3, 2, 1.
    case reps(Int)
}

extension WorkoutFlow {
    func countdown(_ now: Date) -> Countdown? {
        guard !isPaused else { return nil }
        let left = Int(remaining(now).rounded(.up))
        switch phase {
        case .ready, .resting: return (1...3).contains(left) ? .start(left) : nil
        case .active:
            switch goal {
            case .time(let whole): return (1...5).contains(left) && left < Int(whole) ? .end(left) : nil
            case .reps(let goal): return reps > 0 && (1...3).contains(goal - reps) ? .reps(goal - reps) : nil
            case .free: return nil
            }
        case .finished: return nil
        }
    }
}
