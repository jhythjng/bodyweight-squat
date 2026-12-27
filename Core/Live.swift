import Foundation

/// 폰이 워치에 보내는 명령. 같은 명령이 두 번 닿아도 번호로 한 번만 따른다.
struct Command: Codable, Equatable, Identifiable {
    enum Action: Codable, Equatable {
        case start(Plan)
        case setPaused(Bool)
        case adjust(Int)
        case skipRest
        /// 쉬는 시간을 이만큼(초) 늘린다.
        case extendRest(Double)
        case stop
        /// 끝난 운동을 잘 받았다.
        case received
        /// 끝난 운동을 애플 건강에 남길지.
        case keep(Bool)
    }

    var id = UUID()
    /// 어느 운동에 내린 명령인지.
    var plan: UUID
    /// 버튼을 누를 때의 세트. 늦게 닿은 명령이 다음 세트를 바꾸지 않게 한다.
    var set: Int
    var action: Action
}

/// 워치가 폰에 알리는 지금 상태. 통째로 보내므로 중간에 몇 개가 빠져도 어긋나지 않는다.
struct Snapshot: Codable, Equatable {
    var number: Int
    var sent: Date
    var flow: WorkoutFlow
    var heartRate: Int?
    var calories: Double?
    /// 최근에 따른 명령.
    var done: [UUID]
    /// 끝난 운동 전체.
    var result: Workout?
    /// 덤벨을 끝까지 밀지 않아 세지 않은 횟수.
    var halves: Int?
}

extension WorkoutFlow {
    /// 워치와 폰이 똑같이 적용한다.
    mutating func apply(_ command: Command, _ now: Date) -> Event? {
        guard command.plan == plan.id else { return nil }
        switch command.action {
        case .setPaused(true): pause(now)
        case .setPaused(false): resume(now)
        case .adjust(let change) where command.set == setNumber: return adjust(change, now)
        case .skipRest where command.set == setNumber: return skipRest(now)
        case .extendRest(let seconds) where command.set == setNumber: extendRest(seconds)
        case .stop:
            guard phase != .finished else { return nil }
            stop(now)
            return .workoutFinished
        default: break
        }
        return nil
    }
}

/// 워치 쪽 진행. 개수를 세고, 명령을 따르고, 상태를 만든다. 기기 기능은 모른다.
struct Coach {
    private(set) var flow: WorkoutFlow
    private(set) var heartRate: Int?
    var calories: Double?
    private var counter: RepCounter
    /// 쉬거나 준비하는 동안에도 끊지 않고 세는 것. 새로 세기 시작한 `counter`는 이미 앉는 중이던 첫 개를 놓친다.
    private var warm: RepCounter
    /// 이번에 세기 시작한 때와, `warm`이 첫 개를 대신 센 때.
    private var began = Date.distantPast, helped: Date?
    private var isFirst = true
    /// 게임에서 쉬는 동안 한 스쿼트와, 쉬기 시작한 때.
    private var early: [Date] = []
    private var rested = Date.distantPast
    private var number = 0
    private var done: [UUID] = []
    private(set) var isReceived = false
    /// 마지막으로 한 개를 세거나 명령을 따르거나 다음으로 넘어간 때.
    private var touched: Date
    /// 이만큼 아무 일도 없으면 끝내는 것을 잊은 것으로 본다.
    static let forgotten = 900.0

    /// 덤벨을 끝까지 밀지 않아 세지 않은 횟수. 운동 전체에서 센다.
    private(set) var halves = 0

    init(plan: Plan, now: Date) {
        flow = WorkoutFlow(plan: plan, now: now)
        counter = RepCounter(plan.move)
        warm = counter
        touched = now
    }

    mutating func motion(_ acceleration: Vector, _ gravity: Vector, _ now: Date) -> WorkoutFlow.Event? {
        let missed = warm.halves, isMove = warm.add(acceleration: acceleration, gravity: gravity)
        guard flow.isCounting else { return isMove ? hurry(now) : nil }
        halves += warm.halves - missed
        if counter.add(acceleration: acceleration, gravity: gravity) {
            // 방금 `warm`이 센 바로 그 한 개다.
            if let helped, now.timeIntervalSince(helped) < 0.6 { return nil }
        } else {
            guard isMove, isFirst, now.timeIntervalSince(began) > 0.4 else { return nil }
            helped = now
        }
        isFirst = false
        touched = now
        let event = flow.rep(now)
        if event == .setFinished { rested = now }
        return event
    }

    /// 대결에서는 쉬는 동안 스쿼트를 잇달아 두 개 하면 기다리지 않고 다음 상대와 싸운다. 그 두 개도 공격으로 친다.
    private mutating func hurry(_ now: Date) -> WorkoutFlow.Event? {
        guard case .resting = flow.phase, !flow.isPaused, flow.plan.step?.program == Game.program, now.timeIntervalSince(rested) > 1 else { return nil }
        early = early.filter { now.timeIntervalSince($0) < 3.5 } + [now]
        guard early.count > 1 else { return nil }
        return restarting(now) { $0.startEarly(now, reps: 2) }
    }

    mutating func heart(_ rate: Double, _ now: Date) {
        heartRate = Int(rate.rounded())
        flow.heart(rate, now)
    }

    mutating func tick(_ now: Date) -> WorkoutFlow.Event? {
        if flow.phase != .finished, now.timeIntervalSince(touched) > Self.forgotten, flow.isPaused || flow.phase == .active(until: nil) { return stop(now) }
        let event = restarting(now) { $0.tick(now) }
        if event != nil { touched = now }
        return event
    }

    mutating func handle(_ command: Command, _ now: Date) -> WorkoutFlow.Event? {
        guard command.plan == flow.plan.id, !done.contains(command.id) else { return nil }
        done = done.suffix(30) + [command.id]
        touched = now
        if command.action == .received { isReceived = true }
        return restarting(now) { $0.apply(command, now) }
    }

    /// 워치에서 끝낸다.
    mutating func stop(_ now: Date) -> WorkoutFlow.Event? {
        guard flow.phase != .finished else { return nil }
        flow.stop(now)
        return .workoutFinished
    }

    /// - Parameter isBrief: 개수처럼 바로 알려야 할 때. 심박 기록을 빼서 가볍게 보낸다. 빠진 심박은 다음 보고가 채운다.
    mutating func snapshot(_ now: Date, isBrief: Bool = false) -> Snapshot {
        number += 1
        var light = flow.light
        if isBrief { light.replaceHearts([]) }
        return Snapshot(number: number, sent: now, flow: light, heartRate: heartRate, calories: calories,
                        done: done, result: isReceived ? nil : result, halves: halves)
    }

    var result: Workout? { flow.workout(calories: calories) }

    /// 세기 시작할 때마다 앞 움직임이 이어지지 않게 새로 센다.
    private mutating func restarting(_ now: Date, _ change: (inout WorkoutFlow) -> WorkoutFlow.Event?) -> WorkoutFlow.Event? {
        let was = flow.isCounting
        let event = change(&flow)
        if flow.isCounting, !was || event == .setStarted {
            counter = RepCounter(flow.plan.move)
            began = now
            helped = nil
            isFirst = true
            early = []
        }
        return event
    }
}

/// 폰 쪽에서 보는 워치. 마지막 상태에 아직 따르지 않은 명령과 흐른 시간을 더해 지금 화면을 만든다.
struct Mirror {
    let plan: Plan
    private(set) var last: Snapshot?
    private(set) var result: Workout?
    private(set) var waiting: [Command] = []
    private var hearts: [Workout.Heart] = []
    /// 워치 시계에서 폰 시계를 뺀 값(초).
    private var offset: Double?
    private var seen: Date?

    init(plan: Plan) {
        self.plan = plan
        waiting = [Command(plan: plan.id, set: 1, action: .start(plan))]
    }

    /// - Returns: 이 운동의 새 상태이면 true.
    mutating func receive(_ snapshot: Snapshot, _ now: Date) -> Bool {
        guard snapshot.flow.plan.id == plan.id else { return false }
        waiting.removeAll { command in
            if case .start = command.action { return true }
            return snapshot.done.contains(command.id)
        }
        // 전달이 가장 빨랐던 때가 실제 시계 차이에 가장 가깝다.
        offset = max(offset ?? -.infinity, snapshot.sent.timeIntervalSince(now))
        seen = now
        guard snapshot.number > last?.number ?? 0 else { return false }
        last = snapshot
        result = snapshot.result ?? result
        let known = hearts.last?.time ?? -1
        hearts += snapshot.flow.hearts.filter { $0.time > known }
        return true
    }

    mutating func send(_ action: Command.Action, _ now: Date) -> Command {
        let command = Command(plan: plan.id, set: flow(now)?.setNumber ?? 1, action: action)
        waiting.append(command)
        return command
    }

    /// 워치 시계로 바꾼 시각. 진행 규칙의 시각은 모두 워치 시계다.
    func watchTime(_ now: Date) -> Date { now.addingTimeInterval(offset ?? 0) }

    /// 지금 화면에 보여 줄 진행.
    func flow(_ now: Date) -> WorkoutFlow? {
        guard var flow = last?.flow else { return nil }
        let time = watchTime(now)
        flow.replaceHearts(hearts)
        for command in waiting { _ = flow.apply(command, time) }
        _ = flow.tick(time)
        return flow
    }

    func isLost(_ now: Date) -> Bool {
        seen.map { now.timeIntervalSince($0) > 6 } ?? false
    }
}
