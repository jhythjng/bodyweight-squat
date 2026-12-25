import Combine
import Foundation
import WatchKit

/// 폰이 시킨 운동을 이끈다. 스쿼트를 세고, 진동을 울리고, 상태를 폰에 알린다. 상태는 모두 메인 스레드에서만 바꾼다.
final class Trainer: ObservableObject {
    @Published private(set) var coach: Coach?
    @Published private(set) var isOpening = false
    @Published var problem: String?

    private let link: PhoneLink
    private let sensors: WorkoutSensors = makeSensors()
    private var isOpen = false
    private var timer: Timer?
    private var opened = Date.distantPast
    private var lastSent = Date.distantPast
    /// 폰이 저장할지 정하기를 기다리는 마지막 시각.
    private var deadline: Date?

    init(link: PhoneLink) {
        self.link = link
        link.onCommand = { [weak self] in self?.handle($0) }
    }

    /// 폰이 워치 앱을 깨웠다. 센서를 켜 두고 운동 내용을 기다린다.
    func open() { open(then: nil) }

    private func open(then plan: Plan?) {
        guard !isOpen else {
            if let plan { begin(plan) }
            return
        }
        guard !isOpening else {
            waitingPlan = plan ?? waitingPlan
            return
        }
        isOpening = true
        waitingPlan = plan
        opened = Date()
        sensors.start(
            onMotion: { [weak self] in self?.motion($0, $1) },
            onHeart: { [weak self] in self?.coach?.heart($0, Date()) },
            onCalories: { [weak self] in self?.coach?.calories = $0 },
            onData: { [weak self] in
                guard let command = try? JSONDecoder().decode(Command.self, from: $0) else { return }
                self?.handle(command)
            },
            onEnd: { [weak self] in self?.interrupted($0) },
            completion: { [weak self] error in
                guard let self else { return }
                self.isOpening = false
                if let error {
                    self.problem = error.localizedDescription
                    return
                }
                self.isOpen = true
                self.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
                if let plan = self.waitingPlan { self.begin(plan) }
            }
        )
    }

    private var waitingPlan: Plan?

    private func begin(_ plan: Plan) {
        guard coach?.flow.plan.id != plan.id else { return }
        waitingPlan = nil
        if coach?.flow.phase == .finished {
            // 앞 운동을 저장할지 듣지 못한 채 새 운동이 왔다. 앞 운동은 남기고 센서를 새로 연다.
            close(keep: true) { [weak self] in self?.open(then: plan) }
            return
        }
        busy = nil
        queued = nil
        lastPassed = .distantPast
        coach = Coach(plan: plan, now: Date())
        recording = plan.recording.map { Recording(kind: $0, start: Date()) }
        report()
    }

    private func handle(_ command: Command) {
        if case .start(let plan) = command.action {
            guard coach == nil || coach?.flow.phase == .finished, plan.id != lastPlan else { return }
            lastPlan = plan.id
            open(then: plan)
            return
        }
        guard command.plan == coach?.flow.plan.id else { return }
        let wasPaused = coach?.flow.isPaused
        let event = coach?.handle(command, Date())
        if let isPaused = coach?.flow.isPaused, isPaused != wasPaused, event == nil, coach?.flow.phase != .finished {
            play(isPaused ? .stop : .start)
        }
        react(event)
        report(isUrgent: true)
        if case .keep(let keep) = command.action, coach?.flow.phase == .finished { close(keep: keep) }
    }

    /// 같은 시작 명령이 두 길로 와도 한 번만 시작한다.
    private var lastPlan: UUID?

    private func tick() {
        let now = Date()
        if let event = coach?.tick(now) {
            react(event)
            report(isUrgent: true)
        }
        if coach == nil, now.timeIntervalSince(opened) > 40 { return close(keep: false) }
        if let deadline, now > deadline { return close(keep: true) }
        if now.timeIntervalSince(lastSent) >= (deadline == nil ? 1 : 3) { report() }
    }

    private func motion(_ acceleration: Vector, _ gravity: Vector) {
        recording?.add(acceleration, gravity)
        guard let event = coach?.motion(acceleration, gravity, Date()) else { return }
        recording?.markCount()
        react(event)
        report(isUrgent: true)
    }

    private func interrupted(_ message: String) {
        guard coach != nil || isOpen else { return }
        problem = message
        coach?.stop(Date())
        finish()
        close(keep: true)
    }

    private func react(_ event: WorkoutFlow.Event?) {
        switch event {
        case .setStarted:
            recording?.markBegin()
            play(.start)
        case .counted: play(strength.haptic)
        case .setFinished: play(.success)
        case .workoutFinished:
            if coach?.result != nil { play(.success) }
            finish()
        case nil: break
        }
    }

    private func play(_ haptic: WKHapticType) {
        WKInterfaceDevice.current().play(haptic)
    }

    /// 한 개를 셀 때의 진동. 워치에서 느껴 보고 고른다.
    enum Strength: Int, CaseIterable {
        case weak, soft, medium, strong

        var name: String { ["약하게", "조금 약하게", "보통", "세게"][rawValue] }
        var haptic: WKHapticType { [.click, .directionUp, .start, .notification][rawValue] }
    }

    @Published private(set) var strength = UserDefaults.standard.object(forKey: "strength")
        .flatMap { $0 as? Int }.flatMap(Strength.init(rawValue:)) ?? .medium

    /// 다음 세기로 바꾸고 바로 울려 본다.
    func nextStrength() {
        strength = Strength(rawValue: (strength.rawValue + 1) % Strength.allCases.count) ?? .medium
        UserDefaults.standard.set(strength.rawValue, forKey: "strength")
        play(strength.haptic)
    }

    /// 개수처럼 급한 소식은 두 길로 함께 보내 먼저 닿는 쪽을 쓴다. 폰은 번호를 보고 한 번만 받는다.
    /// 운동 세션 길은 앞의 것이 끝나야 다음 것을 보내고, 그사이에는 가장 새 소식만 남겨 밀리지 않게 한다.
    private func report(isUrgent: Bool = false) {
        let now = Date()
        guard let snapshot = coach?.snapshot(now, isBrief: isUrgent), let data = try? JSONEncoder().encode(snapshot) else { return }
        if !isUrgent { lastSent = now }
        // 세션 길이 답하지 않은 지 오래면 보통 소식도 다른 길로 보낸다.
        if isUrgent || now.timeIntervalSince(lastPassed) > 3 { link.send(data) }
        if let busy, now.timeIntervalSince(busy) < 2 {
            queued = data
            return
        }
        pass(data)
    }

    private func pass(_ data: Data) {
        let start = Date()
        busy = start
        queued = nil
        sensors.send(data) { [weak self] isSent in
            guard let self else { return }
            if isSent { self.lastPassed = Date() } else { self.link.send(data) }
            // 답이 너무 늦어 이미 새로 보냈으면 그쪽에 맡긴다.
            guard self.busy == start else { return }
            self.busy = nil
            if isSent, let next = self.queued { self.pass(next) }
        }
    }

    private var recording: Recording?
    private var busy: Date?
    private var queued: Data?
    private var lastPassed = Date.distantPast

    /// 운동이 끝났다. 기록을 먼저 안전하게 두고, 애플 건강에 남길지는 폰의 답을 기다린다.
    private func finish() {
        guard deadline == nil else { return }
        if let recording { link.save(recording) }
        recording = nil
        guard let workout = coach?.result else {
            report()
            return close(keep: false)
        }
        link.save(workout)
        sensors.pauseMotion()
        deadline = Date().addingTimeInterval(180)
        report()
    }

    private func close(keep: Bool, then next: (() -> Void)? = nil) {
        guard isOpen else { return }
        timer?.invalidate()
        timer = nil
        isOpen = false
        deadline = nil
        let hasResult = coach?.result != nil
        coach = nil
        sensors.stop(keep: keep && hasResult) { [weak self] message in
            if let message { self?.problem = message }
            next?()
        }
    }
}
