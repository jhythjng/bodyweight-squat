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
        coach = Coach(plan: plan, now: Date())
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
        report()
        if case .keep(let keep) = command.action, coach?.flow.phase == .finished { close(keep: keep) }
    }

    /// 같은 시작 명령이 두 길로 와도 한 번만 시작한다.
    private var lastPlan: UUID?

    private func tick() {
        let now = Date()
        react(coach?.tick(now))
        if coach == nil, now.timeIntervalSince(opened) > 40 { return close(keep: false) }
        if let deadline, now > deadline { return close(keep: true) }
        if now.timeIntervalSince(lastSent) >= (deadline == nil ? 1 : 3) { report() }
    }

    private func motion(_ acceleration: Vector, _ gravity: Vector) {
        guard let event = coach?.motion(acceleration, gravity, Date()) else { return }
        react(event)
        report()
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
        case .setStarted: play(.start)
        case .counted: play(strength.haptic)
        case .setFinished: play(.success)
        case .workoutFinished:
            if coach?.result != nil { play(.success) }
            finish()
        case nil: break
        }
    }

    private func play(_ haptic: WKHapticType) {
        // 진동이 막히는 상태였는지 나중에 확인할 수 있게 횟수를 남긴다. 0 앞, 1 멈춤, 2 뒤.
        let key = "haptics\(WKApplication.shared().applicationState.rawValue)"
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: key) + 1, forKey: key)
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

    private func report() {
        guard let snapshot = coach?.snapshot(Date()), let data = try? JSONEncoder().encode(snapshot) else { return }
        lastSent = Date()
        sensors.send(data) { [weak self] isSent in
            if !isSent { self?.link.send(data) }
        }
    }

    /// 운동이 끝났다. 기록을 먼저 안전하게 두고, 애플 건강에 남길지는 폰의 답을 기다린다.
    private func finish() {
        guard deadline == nil else { return }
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
