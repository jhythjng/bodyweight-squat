import XCTest
@testable import Core

/// 폰과 워치가 주고받는 규칙. 워치 시계가 폰보다 100초 빠르다고 두고 본다.
final class LiveTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 1_800_000_000)
    private let plan = Plan(title: "개수 운동", goals: [.reps(3), .reps(3)], rest: 30)
    private func phone(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds) }
    private func watch(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds + 100) }

    private func started() -> (Coach, Mirror) {
        var coach = Coach(plan: plan, now: watch(0)), mirror = Mirror(plan: plan)
        XCTAssertNil(mirror.flow(phone(0)))
        XCTAssertTrue(mirror.receive(coach.snapshot(watch(0)), phone(0.1)))
        XCTAssertTrue(mirror.waiting.isEmpty)
        return (coach, mirror)
    }

    private func pass(_ value: Snapshot) throws -> Snapshot {
        try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(value))
    }

    /// 가짜 스쿼트를 `from`초부터 이어 하면서 `to`초까지 민다.
    private func squat(_ coach: inout Coach, from: Double, to: Double, phase: Double = 0) {
        var fake = FakeSquats()
        for _ in 0..<Int(phase * SquatCounter.hz) { _ = fake.next() }
        for i in Int(from * 50)..<Int(to * 50) {
            let now = watch(Double(i) / 50), next = fake.next()
            _ = coach.tick(now)
            _ = coach.motion(next.acceleration, next.gravity, now)
        }
    }

    func testWatchCanEndTheWorkout() throws {
        var (coach, mirror) = started()
        squat(&coach, from: 0, to: 9)
        let count = coach.flow.total
        XCTAssertGreaterThan(count, 0)
        XCTAssertEqual(coach.stop(watch(9)), .workoutFinished)
        XCTAssertNil(coach.stop(watch(10)))
        XCTAssertTrue(mirror.receive(try pass(coach.snapshot(watch(9))), phone(9.1)))
        XCTAssertEqual(mirror.flow(phone(9.2))?.phase, .finished)
        XCTAssertEqual(mirror.result?.reps, count)
        // 폰이 받았다고 하면 워치는 바로 닫아도 된다.
        XCTAssertFalse(coach.isReceived)
        _ = coach.handle(mirror.send(.received, phone(9.3)), watch(9.4))
        XCTAssertTrue(coach.isReceived)
    }

    func testForgottenWorkoutEndsByItself() {
        let late = Coach.forgotten + 20
        // 개수를 정한 운동은 끝낸다.
        var coach = Coach(plan: plan, now: watch(0))
        _ = coach.tick(watch(3))
        XCTAssertNil(coach.tick(watch(late - 30)))
        XCTAssertEqual(coach.tick(watch(late)), .workoutFinished)
        // 멈춰 두고 잊어도 끝낸다.
        coach = Coach(plan: Plan(title: "", goals: [.time(30)]), now: watch(0))
        _ = coach.handle(Command(plan: coach.flow.plan.id, set: 1, action: .setPaused(true)), watch(5))
        XCTAssertEqual(coach.tick(watch(late)), .workoutFinished)
        // 오래 하는 시간 운동은 시간이 다 될 때까지 둔다.
        coach = Coach(plan: Plan(title: "", goals: [.time(1800), .time(60)], rest: 30), now: watch(0))
        _ = coach.tick(watch(3))
        XCTAssertNil(coach.tick(watch(1700)))
        XCTAssertEqual(coach.tick(watch(1804)), .setFinished)
    }

    func testFirstSquatCountsWhenAlreadyMoving() {
        // 세기 시작하는 3초에는 이미 앉는 중이다.
        var coach = Coach(plan: Plan(title: "", goals: [.free]), now: watch(0))
        squat(&coach, from: 1.7, to: 12.4)
        XCTAssertEqual(coach.flow.reps, 4)
    }

    func testSquatsDuringRestStartTheNextFight() {
        for isGame in [true, false] {
            let step = isGame ? Plan.Step(program: Game.program, index: 0) : nil
            var coach = Coach(plan: Plan(title: "", goals: [.reps(3), .reps(9)], rest: 60, step: step), now: watch(0))
            squat(&coach, from: 0, to: 20)
            XCTAssertEqual(coach.flow.sets.count, 1)
            XCTAssertEqual(coach.flow.isActive, isGame)
            if isGame { XCTAssertGreaterThanOrEqual(coach.flow.reps, 3) }
        }
    }

    func testPhoneKeepsTimeByItself() {
        let (_, mirror) = started()
        XCTAssertEqual(mirror.flow(phone(2))?.remaining(mirror.watchTime(phone(2))) ?? 0, 1.1, accuracy: 0.001)
        XCTAssertEqual(mirror.flow(phone(4))?.isActive, true)
    }

    func testButtonShowsAtOnceAndCountsOnce() throws {
        var (coach, mirror) = started()
        _ = coach.tick(watch(3))
        XCTAssertTrue(mirror.receive(try pass(coach.snapshot(watch(3))), phone(3.1)))
        let plus = mirror.send(.adjust(1), phone(4))
        XCTAssertEqual(mirror.flow(phone(4))?.reps, 1, "워치가 답하기 전에도 보인다")
        _ = coach.handle(plus, watch(4.2))
        _ = coach.handle(plus, watch(4.3))
        XCTAssertEqual(coach.flow.reps, 1, "두 번 닿아도 한 번만 센다")
        XCTAssertTrue(mirror.receive(coach.snapshot(watch(4.4)), phone(4.5)))
        XCTAssertTrue(mirror.waiting.isEmpty)
        XCTAssertEqual(mirror.flow(phone(5))?.reps, 1)
    }

    func testLateButtonDoesNotTouchTheNextSet() {
        var (coach, mirror) = started()
        _ = coach.tick(watch(3))
        _ = mirror.receive(coach.snapshot(watch(3)), phone(3))
        let late = mirror.send(.adjust(1), phone(4))
        for _ in 0..<3 { _ = coach.handle(Command(plan: plan.id, set: 1, action: .adjust(1)), watch(5)) }
        _ = coach.handle(Command(plan: plan.id, set: 1, action: .skipRest), watch(6))
        XCTAssertEqual(coach.flow.setNumber, 2)
        _ = coach.handle(late, watch(7))
        XCTAssertEqual(coach.flow.reps, 0)
    }

    func testOldStatesAndOtherWorkoutsAreIgnored() {
        var (coach, mirror) = started()
        let old = coach.snapshot(watch(1)), new = coach.snapshot(watch(2))
        XCTAssertTrue(mirror.receive(new, phone(2)))
        XCTAssertFalse(mirror.receive(old, phone(2.1)))
        var other = Coach(plan: Plan(title: "", goals: [.free]), now: watch(0))
        XCTAssertFalse(mirror.receive(other.snapshot(watch(3)), phone(3)))
        XCTAssertNil(coach.handle(Command(plan: UUID(), set: 1, action: .stop), watch(3)))
    }

    /// 가벼운 보고가 끼어도 심박이 빠지지 않고, 두 길로 와도 한 번만 받는다.
    func testBriefReports() throws {
        var (coach, mirror) = started()
        _ = coach.tick(watch(3))
        for i in 0..<20 {
            coach.heart(120, watch(4 + Double(i)))
            _ = coach.handle(Command(plan: plan.id, set: 9, action: .adjust(1)), watch(4 + Double(i)))
            let brief = try pass(coach.snapshot(watch(4 + Double(i)), isBrief: true))
            XCTAssertTrue(brief.flow.hearts.isEmpty)
            XCTAssertTrue(mirror.receive(brief, phone(4 + Double(i))))
            XCTAssertFalse(mirror.receive(brief, phone(4.1 + Double(i))))
            if i % 5 == 4 { _ = mirror.receive(coach.snapshot(watch(4 + Double(i))), phone(4 + Double(i))) }
        }
        XCTAssertEqual(mirror.flow(phone(24))?.hearts.count, 20)
        let full = try JSONEncoder().encode(coach.snapshot(watch(24))).count, small = try JSONEncoder().encode(coach.snapshot(watch(24), isBrief: true)).count
        XCTAssertLessThan(small, full)
    }

    /// 다 일어서기 전후로 세야 늦게 느껴지지 않는다.
    func testCountsAsSoonAsStanding() {
        var counter = SquatCounter(), squats = FakeSquats(), late: [Double] = []
        for i in 0..<1_500 {
            let value = squats.next()
            guard counter.add(acceleration: value.acceleration, gravity: value.gravity) else { continue }
            let time = Double(i) / SquatCounter.hz, top = (time / 2.6).rounded() * 2.6
            late.append(time - top)
        }
        XCTAssertGreaterThan(late.count, 8)
        print("다 일어선 때부터 세기까지(초):", late.map { ($0 * 100).rounded() / 100 })
        XCTAssertLessThan(late.max() ?? 9, 0.25)
    }

    func testLostAndBack() {
        var (coach, mirror) = started()
        XCTAssertFalse(mirror.isLost(phone(5)))
        XCTAssertTrue(mirror.isLost(phone(9)))
        _ = coach.tick(watch(3))
        for i in 0..<2 { _ = coach.handle(Command(plan: plan.id, set: 1, action: .adjust(1)), watch(5 + Double(i))) }
        _ = mirror.receive(coach.snapshot(watch(10)), phone(10))
        XCTAssertFalse(mirror.isLost(phone(10)))
        XCTAssertEqual(mirror.flow(phone(10))?.reps, 2)
    }

    func testResultArrivesUntilReceivedAndKeepsAllHearts() throws {
        var (coach, mirror) = started()
        _ = coach.tick(watch(3))
        for i in 0..<100 {
            coach.heart(100 + Double(i % 9), watch(4 + Double(i)))
            _ = mirror.receive(coach.snapshot(watch(4 + Double(i))), phone(4 + Double(i)))
        }
        XCTAssertEqual(coach.snapshot(watch(104)).flow.hearts.count, 60)
        XCTAssertEqual(mirror.flow(phone(104))?.hearts.count, 100)
        _ = coach.handle(Command(plan: plan.id, set: 1, action: .adjust(1)), watch(105))
        XCTAssertEqual(coach.handle(mirror.send(.stop, phone(106)), watch(106)), .workoutFinished)
        _ = mirror.receive(try pass(coach.snapshot(watch(107))), phone(107))
        XCTAssertEqual(mirror.result?.reps, 1)
        XCTAssertEqual(mirror.result?.id, plan.id)
        XCTAssertEqual(mirror.result?.hearts.count, 100)
        _ = coach.handle(mirror.send(.received, phone(108)), watch(108))
        XCTAssertNil(coach.snapshot(watch(109)).result)
    }

    func testCoachCountsRealMovement() {
        var coach = Coach(plan: Plan(title: "", goals: [.reps(8)]), now: zero), squats = FakeSquats(), finished = false
        for i in 0..<2_000 {
            let now = zero.addingTimeInterval(Double(i) / SquatCounter.hz)
            _ = coach.tick(now)
            let value = squats.next()
            if coach.motion(value.acceleration, value.gravity, now) == .workoutFinished { finished = true }
        }
        XCTAssertTrue(finished)
        XCTAssertEqual(coach.result?.reps, 8)
    }
}

final class PlanTests: XCTestCase {
    func testOldSettingsAreKept() throws {
        let old = Data(#"{"dailyGoal":150,"reps":25,"sets":4,"rest":45,"speaks":false}"#.utf8)
        let settings = try JSONDecoder().decode(Settings.self, from: old)
        XCTAssertEqual([settings.dailyGoal, settings.reps, settings.sets, settings.rest, settings.age], [150, 25, 4, 45, 40])
        XCTAssertFalse(settings.speaks)
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings)), settings)
        XCTAssertEqual(settings.plan.goals, Array(repeating: .reps(25), count: 4))
    }

    func testOldWorkoutsAreRead() throws {
        let old = Data(#"{"id":"6D2B0D5C-1111-4222-8333-444455556666","start":0,"end":60,"duration":60,"sets":[{"reps":20}],"hearts":[],"zones":{"starts":[1,2,3,4]}}"#.utf8)
        let workout = try JSONDecoder().decode(Workout.self, from: old)
        XCTAssertEqual(workout.energy, 7)
        XCTAssertEqual(workout.title, "개수 운동")
    }

    func testPrograms() throws {
        XCTAssertEqual(Program.all.map(\.days.count), [12, 18, 8, 12, 18])
        XCTAssertEqual(Program.all[0].days[4].label, "40초 × 6")
        XCTAssertEqual(Program.all[1].days[17].label, "10분")
        XCTAssertEqual(Program.all[3].days[0].label, "8개 × 3")
        let plan = try XCTUnwrap(Program.all[0].plan(0, settings: Settings()))
        XCTAssertEqual(plan.title, "하루 5분 1단계")
        XCTAssertNil(Program.all[0].plan(12, settings: Settings()))
    }

    func testRecords() {
        let now = Date(timeIntervalSince1970: 1_800_000_000), day = 86_400.0
        func made(_ ago: Double, _ reps: Int) -> Workout {
            let start = now.addingTimeInterval(-ago * day)
            return Workout(id: UUID(), start: start, end: start, duration: 1, sets: [.init(reps: reps)], hearts: [],
                           zones: HeartZones(age: 40))
        }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let list = [made(1, 30), made(1, 30), made(2, 20), made(4, 50), made(400, 10)]
        let records = Records(list, now: now, calendar: utc)
        XCTAssertEqual(records.daily.count, 126)
        XCTAssertEqual(Array(records.daily.suffix(5)), [50, 0, 20, 60, 0])
        XCTAssertEqual([records.total, records.best, records.streak, records.longest], [140, 60, 2, 2])
        XCTAssertEqual(records.level.xp, records.total * 10)
        XCTAssertEqual(Records(list + [made(0, 5)], now: now, calendar: utc).streak, 3)
        XCTAssertEqual(records.medals.filter(\.isEarned).map(\.mark), ["1", "50"])
        XCTAssertEqual(Records([], now: now).level.number, 1)
    }
}

final class RecordingTests: XCTestCase {
    /// 기록을 다시 돌리면 워치가 센 것과 같아야 분석을 믿을 수 있다.
    func testReplayMatches() throws {
        var recording = Recording(kind: .normal, start: Date(timeIntervalSince1970: 0)), squats = FakeSquats(), counter = SquatCounter()
        recording.markBegin()
        for _ in 0..<1_400 {
            let value = squats.next()
            recording.add(value.acceleration, value.gravity)
            if counter.add(acceleration: value.acceleration, gravity: value.gravity) { recording.markCount() }
        }
        let read = try PropertyListDecoder().decode(Recording.self, from: recording.file)
        XCTAssertEqual(read, recording)
        XCTAssertEqual(read.count, 1_400)
        let numbers = read.samples.withUnsafeBytes { bytes in
            (0..<read.count * 6).map { Double(Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self)))) }
        }
        var again = SquatCounter(), counts: [Int] = []
        for i in 0..<read.count {
            let v = numbers[i * 6..<i * 6 + 6].map { $0 }
            if again.add(acceleration: Vector(x: v[0], y: v[1], z: v[2]), gravity: Vector(x: v[3], y: v[4], z: v[5])) { counts.append(i) }
        }
        XCTAssertGreaterThan(counts.count, 8)
        XCTAssertEqual(counts, read.counts)
    }

    func testOldPlansAreRead() throws {
        let data = try JSONEncoder().encode(Plan(title: "", goals: [.free]))
        XCTAssertNil(try JSONDecoder().decode(Plan.self, from: data).recording)
    }
}
