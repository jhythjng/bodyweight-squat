import Combine
import Foundation
import UIKit

/// 진행 중인 운동. 워치에서 온 상태로 화면을 만들고, 버튼을 워치에 전하고, 소리를 낸다.
final class LiveWorkout: ObservableObject {
    enum Stage: Equatable { case none, connecting, running, done }

    @Published private(set) var stage = Stage.none
    @Published private(set) var flow: WorkoutFlow?
    @Published private(set) var heartRate: Int?
    @Published private(set) var calories: Double?
    @Published private(set) var isLost = false
    /// 덤벨을 끝까지 밀지 않아 세지 않은 횟수.
    @Published private(set) var halves = 0
    /// 완료 화면에서 고치는 운동.
    @Published var result: Workout?
    /// 저장하지 않고 넘어간 운동. 잠시 되돌릴 수 있다.
    @Published private(set) var undo: Workout?
    @Published private(set) var watch = WatchLink.State.ready
    @Published var problem: String?
    /// 화면에 크게 띄울 카운트다운.
    @Published private(set) var cue: Cue?
    private var counted: Countdown?
    private var cueEnd = Date.distantFuture
    /// 마지막으로 시작한 운동.
    private(set) var plan: Plan?
    /// 휴식을 시작할 때의 심박.
    private(set) var restStart: Int?

    private let library: Library
    private let link = WatchLink()
    let volumes = Volumes()
    private(set) lazy var sounds = Sounds(volumes)
    /// 몬스터 대결의 장면. 티비와 아이폰 가운데 보이는 쪽에 그린다.
    let duel = Duel()
    private var mirror: Mirror?
    private var timer: Timer?
    private var began = Date()
    private var finished: Date?
    private var spokenLeft = 0
    /// 화면을 떠난 뒤에도 워치가 받을 때까지 보내는 명령.
    private var leftover: [(command: Command, until: Date)] = []
    private var lastResend = Date.distantPast
    private var discarding: DispatchWorkItem?

    init(library: Library) {
        self.library = library
        link.onSnapshot = { [weak self] in
            self?.note($0, $1)
            self?.receive($0)
        }
        link.onOpen = { [weak self] in
            guard let self else { return }
            for command in self.mirror?.waiting ?? [] { self.deliver(command) }
        }
        link.onWorkout = { [weak self] in
            // 연결이 끊긴 채 워치에서 끝냈으면 기록이 파일로 온다. 하던 화면이면 완료 화면으로 넘어간다.
            if case .success(let workout) = $0, let self, self.stage == .running, workout.id == self.mirror?.plan.id { return self.complete(workout) }
            self?.library.receive($0)
        }
        link.onMotion = { [weak self] result in
            if case .failure(let error) = result { self?.problem = "움직임 기록을 받지 못했습니다. \(error.localizedDescription)" }
            self?.countMotions()
        }
        duel.onBlow = { [weak self] in if let self, self.stage != .none { self.sounds.blow($0) } }
        countMotions()
        link.onState = { [weak self] in self?.watch = $0 }
        for name in [UIApplication.didEnterBackgroundNotification, UIApplication.willTerminateNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.settle()
            }
        }
    }

    var settings: Settings { library.settings }

    /// 종류마다 받은 움직임 기록의 수.
    @Published private(set) var motions: [Recording.Kind: Int] = [:]

    private func countMotions() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: WatchLink.motions.path)) ?? []
        motions = Dictionary(grouping: names.compactMap { name in Recording.Kind.allCases.first { name.hasPrefix($0.rawValue + "-") } }) { $0 }
            .mapValues(\.count)
    }

    /// 지금 시각을 워치 시계로 바꾼 값. `flow`에 묻는 시각은 모두 이것이다.
    var now: Date { mirror?.watchTime(Date()) ?? Date() }

    // MARK: 사용자 동작

    func start(_ plan: Plan) {
        guard stage == .none || stage == .done else { return }
        settle()
        reset()
        prepare(plan)
        #if targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey: "fake") {
            // -wait 3: 실제 워치처럼 연결에 시간이 걸린다.
            return DispatchQueue.main.asyncAfter(deadline: .now() + UserDefaults.standard.double(forKey: "wait")) { self.fake.start(plan) { [weak self] in self?.receive($0) } }
        }
        #endif
        Task { @MainActor in
            do {
                try await link.open()
            } catch {
                guard self.stage == .connecting, self.mirror?.plan.id == plan.id else { return }
                self.fail("워치에서 앱을 열지 못했습니다. 워치를 차고 잠금을 푼 뒤 다시 눌러 주세요. (\(error.localizedDescription))")
            }
        }
    }

    private func prepare(_ plan: Plan) {
        self.plan = plan
        past.insert(plan.id)
        mirror = Mirror(plan: plan)
        stage = .connecting
        began = Date()
        sounds.start()
        if let game = Game.stage(plan) {
            sounds.enter(game.world.id)
            duel.show(game, level: library.records.level.number, isLineup: false, plan: plan.id)
        }
        run()
    }

    func cancel() {
        send(.stop)
        leave()
    }

    func togglePause() {
        guard let flow else { return }
        send(.setPaused(!flow.isPaused))
        say(flow.isPaused ? "계속합니다" : "일시정지")
    }

    func setPaused(_ isPaused: Bool) {
        guard stage == .running, let flow, flow.isPaused != isPaused else { return }
        send(.setPaused(isPaused))
    }

    func adjust(_ change: Int) { send(.adjust(change)) }

    func skipRest() { send(.skipRest) }

    func extendRest(_ seconds: Double) { send(.extendRest(seconds)) }

    func stop() {
        send(.stop)
        if flow?.total == 0 { leave() }
    }

    func save() {
        guard let result else { return }
        library.keep(result)
        send(.keep(true))
        leave()
    }

    func skip() {
        guard let result else { return }
        undo = result
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.library.discard(result)
            let command = Command(plan: result.id, set: 1, action: .keep(false))
            self.hand([command])
            self.link.leave(command)
            self.undo = nil
            self.discarding = nil
        }
        discarding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (UIAccessibility.isVoiceOverRunning ? 30 : 12), execute: work)
        undoMirror = mirror
        leave()
    }

    /// 되돌리기를 기다리지 않고 바로 버린다.
    private func settle() {
        guard let work = discarding else { return }
        work.perform()
        work.cancel()
    }

    func takeBack() {
        guard let undo else { return }
        discarding?.cancel()
        discarding = nil
        mirror = undoMirror
        result = undo
        self.undo = nil
        stage = .done
    }

    private var undoMirror: Mirror?

    // MARK: 진행

    private func receive(_ snapshot: Snapshot) {
        leftover.removeAll { snapshot.done.contains($0.command.id) }
        let id = snapshot.flow.plan.id
        if id != mirror?.plan.id, snapshot.flow.phase != .finished {
            // 여기서는 끝냈거나 다른 운동을 시작했는데 워치가 아직 하고 있다.
            if stage != .none || past.contains(id) { return deliver(Command(plan: id, set: 1, action: .stop)) }
            // 운동하다가 앱이 꺼졌다 켜졌다. 하던 운동을 잇는다.
            follow(snapshot.flow.plan)
        }
        guard mirror?.receive(snapshot, Date()) == true, stage != .done else { return }
        if stage == .connecting { stage = .running }
        heartRate = snapshot.heartRate ?? heartRate
        calories = snapshot.calories ?? calories
        if let new = snapshot.halves, new > halves {
            halves = new
            say("끝까지 밀어 주세요")
        }
        refresh()
    }

    /// 이 앱이 켜진 뒤에 시작한 운동.
    private var past: Set<UUID> = []

    /// 워치가 하고 있는 운동을 이어받는다.
    private func follow(_ plan: Plan) {
        settle()
        reset()
        prepare(plan)
    }

    /// 워치가 보낸 때부터 여기 닿기까지 걸린 시간을 최근 것만 남긴다. 느리다고 할 때 꺼내 본다.
    private func note(_ snapshot: Snapshot, _ path: String) {
        guard snapshot.flow.hearts.isEmpty else { return }
        delays = delays.suffix(199) + ["\(snapshot.number) \(path) \(Int(Date().timeIntervalSince(snapshot.sent) * 1000))"]
    }

    private var delays: [String] = []

    private func run() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
    }

    private func tick() {
        let now = Date()
        if now.timeIntervalSince(lastResend) > 1 {
            lastResend = now
            leftover.removeAll { $0.until < now }
            for command in (mirror?.waiting ?? []) + leftover.map(\.command) { deliver(command) }
        }
        switch stage {
        case .connecting:
            if now.timeIntervalSince(began) > 45 {
                fail("워치와 연결되지 않았습니다. 워치를 차고 잠금을 푼 뒤, 워치에서 맨몸스쿼트를 한 번 열고 다시 눌러 주세요.")
            }
        case .running:
            let lost = mirror?.isLost(now) ?? false
            if lost != isLost { isLost = lost }
            refresh()
        case .none, .done:
            if leftover.isEmpty {
                timer?.invalidate()
                timer = nil
            }
        }
    }

    /// 화면을 새로 만들고, 달라진 것에 맞춰 소리를 낸다.
    private func refresh() {
        guard stage == .running, let new = mirror?.flow(Date()) else { return }
        let old = flow
        if new != old { flow = new }
        duel.set(new, level: library.records.level.number)
        if new.phase == .finished { return finish(new, after: old) }
        let last = (old?.sets.count ?? 0, old?.isActive ?? false)
        if new.sets.count > last.0 {
            restStart = heartRate
            if Game.stage(new.plan) != nil {
                sounds.victory()
                say("처치했습니다. 쉬세요")
            } else {
                chime(new.sets.last?.reps ?? 0, after: old?.reps ?? 0)
                say("\(Format.spoken(new.sets.last?.reps ?? 0)). 쉬세요")
            }
        } else if new.isActive, !last.1 {
            spokenLeft = .max
            // 시작과 카운트다운은 웹 게임에서도 여기서 낸다.
            sounds.go()
            sounds.say("시작")
            show(.go, for: 0.9)
        } else if new.isActive {
            chime(new.reps, after: old?.reps ?? 0)
            speakLeft(new)
        }
        count(new)
    }

    /// 시작하기 전과 끝나기 전에 거꾸로 센다. 화면이 꺼져 있어도 들린다.
    private func count(_ flow: WorkoutFlow) {
        if Date() > cueEnd { show(nil) }
        let next = flow.countdown(now)
        guard next != counted else { return }
        counted = next
        switch next {
        case .start(let left), .end(let left):
            sounds.tick()
            sounds.say(Format.spoken(left), rate: 1.15)
            show(.seconds(left), for: 1.1)
        case .reps(let left):
            // 게임에서 한 개마다 나는 소리를 껐으면 말하지 않는다.
            if !isQuiet || volumes.rep != "off" { sounds.say(left == 1 ? "마지막 하나" : left == 2 ? "두 개 남았어요" : "세 개 남았어요", rate: 1.15) }
            show(.reps(left), for: 1.3)
        case nil: if cue != .go { show(nil) }
        }
    }

    private func show(_ next: Cue?, for seconds: Double = .infinity) {
        cueEnd = next == nil ? .distantFuture : Date().addingTimeInterval(seconds)
        if cue != next { cue = next }
    }

    private func chime(_ reps: Int, after old: Int) {
        guard reps > old, !isQuiet else { return }
        // 연결이 돌아와 여러 개가 한꺼번에 늘어도 한 번만 울린다.
        sounds.rep(reps / 10 > old / 10 ? 10 : reps)
    }

    private func speakLeft(_ flow: WorkoutFlow) {
        guard case .time(let whole) = flow.goal else { return }
        let left = Int(flow.remaining(now).rounded(.up))
        defer { spokenLeft = left }
        guard left < spokenLeft, left < Int(whole), left > 0, left % 60 == 0 || left == 30 || left == 10 else { return }
        say("\(Format.length(Double(left))) 남았습니다")
    }

    private func finish(_ flow: WorkoutFlow, after old: WorkoutFlow?) {
        show(nil)
        counted = nil
        if finished == nil {
            finished = Date()
            if Game.stage(flow.plan) != nil, flow.isComplete {
                sounds.victory()
            } else if let last = flow.sets.last, let old, old.isActive { chime(last.reps, after: old.reps) }
        }
        // 워치의 전체 기록을 기다리되, 연결이 끊겼으면 폰에 있는 기록으로 끝낸다.
        let waited = Date().timeIntervalSince(finished ?? Date())
        // 마지막 상대가 쓰러지는 것을 보고 넘어간다.
        if Game.stage(flow.plan) != nil, flow.isComplete, waited < 2.4 { return }
        guard let workout = mirror?.result ?? (waited > 4 ? flow.workout(calories: calories) : nil) else {
            // 한 개도 하지 않고 워치에서 끝냈으면 남길 것이 없다.
            if waited > 4 || flow.workout() == nil { leave() }
            return
        }
        complete(workout)
    }

    private func complete(_ workout: Workout) {
        show(nil)
        counted = nil
        library.hold(workout)
        result = workout
        // 아래 send가 이 함수를 다시 부르지 않게 먼저 끝낸다.
        stage = .done
        send(.received)
        say(Game.stage(plan) != nil && workout.passes ? "스테이지 클리어" : "운동 완료")
        // 웹 게임은 마지막 장면이 남아 있다. 완료 화면을 떠날 때 끈다.
        if !isQuiet { sounds.stop() }
        // 스쿼트가 아닌 움직임을 기록한 것이라 센 것이 있어도 운동으로 남기지 않는다.
        if plan?.recording == .other {
            skip()
            settle()
        }
    }

    // MARK: 내부

    private func send(_ action: Command.Action) {
        guard let command = mirror?.send(action, Date()) else { return }
        deliver(command)
        refresh()
    }

    private func deliver(_ command: Command) {
        #if targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey: "fake") { return fake.handle(command) }
        #endif
        link.send(command)
    }

    private func say(_ text: String) { if !isQuiet { sounds.say(text) } }

    /// 웹 게임은 화면이 보이는 동안 제 소리를 낸다.
    private var isQuiet: Bool { Journey.of(plan) != nil && UIApplication.shared.applicationState == .active }

    private func fail(_ message: String) {
        problem = message
        cancel()
    }

    private func leave() {
        reset(keeping: mirror?.waiting ?? [])
        stage = .none
    }

    private func hand(_ commands: [Command]) {
        leftover += commands.map { ($0, Date().addingTimeInterval(20)) }
        commands.forEach(deliver)
        if !leftover.isEmpty, timer == nil { run() }
    }

    private func reset(keeping commands: [Command] = []) {
        if !delays.isEmpty { UserDefaults.standard.set(delays, forKey: "delays") }
        delays = []
        hand(commands.filter { if case .start = $0.action { return false } else { return true } })
        sounds.stop()
        show(nil)
        counted = nil
        mirror = nil
        flow = nil
        result = nil
        heartRate = nil
        calories = nil
        restStart = nil
        halves = 0
        finished = nil
        isLost = false
    }

    #if targetEnvironment(simulator)
    private let fake = FakeWatch()

    /// 화면 검사용: 워치 소식을 끊는다.
    func loseForCheck() { fake.isSilent = true }
    #endif
}

#if targetEnvironment(simulator)
/// 화면 검사용 가짜 워치. 실제 세기 규칙을 그대로 돌린다. 실제 기기용 빌드에는 들어가지 않는다.
final class FakeWatch {
    private var coach: Coach?
    private var timer: Timer?
    private var squats = FakeSquats()
    private var press = FakePress()
    private var rate = 96.0
    private var ticks = 0
    var isSilent = false

    func start(_ plan: Plan, report: @escaping (Snapshot) -> Void) {
        coach = Coach(plan: plan, now: Date())
        squats = FakeSquats()
        press = FakePress()
        rate = 96
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1 / SquatCounter.hz, repeats: true) { [weak self] _ in
            guard let self, self.coach != nil else { return }
            let now = Date(), value = plan.move == .press ? self.press.next() : self.squats.next()
            _ = self.coach?.tick(now)
            let event = self.coach?.motion(value.acceleration, value.gravity, now)
            self.ticks += 1
            if self.ticks % 50 == 0 {
                self.rate += ((self.coach?.flow.isResting == true ? 100 : 156) - self.rate) * 0.04
                self.coach?.heart(self.rate, now)
            }
            if !self.isSilent, event != nil || self.ticks % 25 == 0, let snapshot = self.coach?.snapshot(now) { report(snapshot) }
        }
    }

    func handle(_ command: Command) {
        _ = coach?.handle(command, Date())
        // 앞 운동을 버리라는 신호가 늦게 와도 새 운동은 그대로 둔다.
        if case .keep = command.action, coach?.flow.phase == .finished { coach = nil }
    }
}
#endif
