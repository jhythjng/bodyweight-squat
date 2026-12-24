import Combine
import Foundation
import WatchKit

/// 센서, 심박, 진행 규칙을 이어 운동 하나를 이끈다. 상태는 모두 메인 스레드에서만 바꾼다.
final class Trainer: ObservableObject {
    @Published private(set) var flow: WorkoutFlow?
    @Published private(set) var heartRate: Int?
    @Published private(set) var zones = HeartZones(age: nil)
    @Published private(set) var isStarting = false
    /// 끝난 운동. 요약 화면에서 보여 준다.
    @Published private(set) var result: Workout?
    @Published var problem: String?

    private let save: (Workout) -> Void
    private let sensors: WorkoutSensors = makeSensors()
    private let voice = Voice()
    private var counter = SquatCounter()
    private var timer: Timer?

    init(save: @escaping (Workout) -> Void) {
        self.save = save
    }

    var zoneTime: Double {
        guard let flow, let heartRate else { return 0 }
        return zones.times(flow.hearts, until: flow.elapsed(Date()))[zones.index(Double(heartRate))]
    }

    // MARK: 사용자 동작

    func start(_ settings: Settings) {
        guard flow == nil, !isStarting else { return }
        isStarting = true
        result = nil
        heartRate = nil
        sensors.start(
            onMotion: { [weak self] in self?.motion($0, $1) },
            onHeart: { [weak self] in self?.heart($0) },
            onEnd: { [weak self] in self?.interrupted($0) },
            completion: { [weak self] outcome in
                guard let self else { return }
                self.isStarting = false
                switch outcome {
                case .success(let zones):
                    self.zones = zones
                    self.flow = WorkoutFlow(settings: settings, now: Date())
                    self.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                        guard let self else { return }
                        self.handle(self.flow?.tick(Date()))
                    }
                case .failure(let error):
                    self.problem = error.localizedDescription
                }
            }
        )
    }

    func togglePause() {
        guard let flow else { return }
        if flow.isPaused {
            // 멈추기 전의 움직임이 이어지지 않게 새로 센다.
            counter = SquatCounter()
            self.flow?.resume(Date())
        } else {
            self.flow?.pause(Date())
        }
        WKInterfaceDevice.current().play(flow.isPaused ? .start : .stop)
    }

    func adjust(_ change: Int) { flow?.adjust(change) }

    func skipRest() { handle(flow?.skipRest(Date())) }

    func stop() {
        flow?.stop(Date())
        finish()
    }

    func closeSummary() { result = nil }

    // MARK: 기기에서 온 값

    private func motion(_ acceleration: Vector, _ gravity: Vector) {
        guard flow?.isCounting == true, counter.add(acceleration: acceleration, gravity: gravity) else { return }
        handle(flow?.rep(Date()))
    }

    private func heart(_ rate: Double) {
        heartRate = Int(rate.rounded())
        flow?.heart(rate, Date())
    }

    private func interrupted(_ message: String) {
        guard flow != nil else { return }
        problem = message
        stop()
    }

    private func handle(_ event: WorkoutFlow.Event?) {
        guard let event, let flow else { return }
        let device = WKInterfaceDevice.current()
        switch event {
        case .setStarted:
            counter = SquatCounter()
            device.play(.start)
        case .counted(let reps):
            device.play(.click)
            if flow.settings.speaks { voice.say(Format.spoken(reps)) }
        case .setFinished:
            device.play(.stop)
            if flow.settings.speaks { voice.say("\(Format.spoken(flow.settings.reps)). 쉬세요") }
        case .workoutFinished:
            device.play(.success)
            if flow.settings.speaks { voice.say("운동 완료") }
            finish()
        }
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        let workout = flow?.workout(zones: zones)
        flow = nil
        result = workout
        if let workout { save(workout) }
        sensors.stop(keep: workout != nil) { [weak self] message in
            if let message { self?.problem = message }
        }
    }
}
