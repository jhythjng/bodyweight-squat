import XCTest
@testable import Core

final class PressCounterTests: XCTestCase {
    private func count(_ fake: FakePress, _ seconds: Double, lead: Double = 1) -> (reps: Int, halves: Int, times: [Double]) {
        var counter = PressCounter(), fake = fake, times: [Double] = []
        let first = FakePress().gravityAtRest
        for _ in 0..<Int(lead * SquatCounter.hz) { _ = counter.add(acceleration: first * fake.error, gravity: first) }
        for i in 0..<Int(seconds * SquatCounter.hz) {
            let value = fake.next()
            // 손 떨림.
            let shake = 0.02 * sin(Double(i) * 1.9) + 0.015 * sin(Double(i) * 0.83)
            if counter.add(acceleration: value.acceleration + Vector(x: shake, y: -shake, z: shake / 2), gravity: value.gravity) { times.append(Double(i) / SquatCounter.hz) }
        }
        return (times.count, counter.halves, times)
    }

    func testCountsEachPressOnceAtAnySpeed() {
        for period in [2.6, 3, 3.5, 4, 4.5, 5, 6, 7, 8, 10] {
            for error in [-0.008, -0.004, 0, 0.004, 0.008] {
                let found = count(FakePress(period: period, error: error), period * 10 + 0.5)
                XCTAssertEqual(found.reps, 10, "\(period)초, 오차 \(error)")
                XCTAssertEqual(found.halves, 0, "\(period)초, 오차 \(error)")
            }
        }
    }

    func testCountsNearTheTop() {
        let times = count(FakePress(), 60).times
        for (i, time) in times.enumerated() {
            let part = time - Double(i) * 6
            XCTAssertGreaterThan(part, 1.9)
            XCTAssertLessThan(part, 2.75, "팔을 다 뻗기 전후로 바로 알려야 한다")
        }
    }

    func testCurlAloneIsNotCounted() {
        for period in [3.0, 4, 4.5, 5, 6, 7, 8] {
            for error in [-0.006, -0.003, 0, 0.003, 0.006] {
                let found = count(FakePress(period: period, isHalf: true, error: error), period * 8 + 1)
                XCTAssertEqual(found.reps, 0, "\(period)초, 오차 \(error)")
                XCTAssertGreaterThanOrEqual(found.halves, 7, "\(period)초, 오차 \(error)")
            }
        }
    }

    /// 어깨 앞, 머리 위, 팔을 내린 자리에서 쉬었다 해도 한 개다.
    func testPausesInTheMiddle() {
        for (at, wait) in [(1.35, 1.0), (1.35, 3), (2.9, 2), (5.9, 4), (5.9, 20)] {
            var counter = PressCounter(), fake = FakePress(error: 0.003), reps = 0
            for _ in 0..<8 {
                for i in 0..<300 {
                    let value = fake.next()
                    if counter.add(acceleration: value.acceleration, gravity: value.gravity) { reps += 1 }
                    guard i == Int(at * 50) else { continue }
                    for _ in 0..<Int(wait * 50) where counter.add(acceleration: value.gravity * 0.003, gravity: value.gravity) { reps += 1 }
                }
            }
            XCTAssertEqual(reps, 8, "\(at)초에서 \(wait)초 쉼")
            XCTAssertEqual(counter.halves, 0)
        }
    }

    /// 덤벨을 어깨에 올린 채 시작했다. 첫 개는 팔을 내리지 않아 놓쳐도 다음부터는 맞게 센다.
    func testStartsAtTheShoulder() {
        var counter = PressCounter(), fake = FakePress(), reps = 0
        for _ in 0..<72 { _ = fake.next() }
        for _ in 72..<3000 {
            let value = fake.next()
            if counter.add(acceleration: value.acceleration, gravity: value.gravity) { reps += 1 }
        }
        XCTAssertEqual(reps, 9)
    }

    func testSquatsAreNotCounted() {
        for swing in [0.0, 45, 90] {
            var counter = PressCounter(), squats = FakeSquats(armSwing: swing)
            for _ in 0..<2000 {
                let value = squats.next()
                XCTAssertFalse(counter.add(acceleration: value.acceleration, gravity: value.gravity))
            }
        }
    }

    func testCoachCountsDumbbells() throws {
        let zero = Date(timeIntervalSince1970: 0)
        let course = Journey.Course(course: 0, level: 0, name: "제주의 봄", goals: [3, 3], rests: [5], move: .press, kg: 4)
        let plan = try XCTUnwrap(Journey.sky.plan(course, Settings()))
        XCTAssertEqual(try JSONDecoder().decode(Plan.self, from: JSONEncoder().encode(plan)), plan)
        var coach = Coach(plan: plan, now: zero), fake = FakePress(), finished = false
        for i in 0..<Int(90 * SquatCounter.hz) where !finished {
            let now = zero.addingTimeInterval(Double(i) / SquatCounter.hz), value = fake.next()
            _ = coach.tick(now)
            finished = coach.motion(value.acceleration, value.gravity, now) == .workoutFinished
        }
        XCTAssertTrue(finished)
        let workout = try XCTUnwrap(coach.result)
        XCTAssertTrue(workout.passes)
        XCTAssertEqual(workout.lifted, 48)
        XCTAssertEqual(coach.snapshot(zero).halves, 0)
        let records = Records([workout], now: zero)
        XCTAssertEqual(records.today, 0, "덤벨은 스쿼트 하루 목표에 넣지 않는다")
        XCTAssertEqual(records.streak, 1)
        XCTAssertEqual(records.level.xp, 110)
        XCTAssertEqual(records.courses(.sky), [0])
    }

    /// 맥에만 있는 실제 기록으로 본다. 스쿼트와 다른 움직임에서 덤벨이 세어지면 안 된다.
    func testRealSquatsAreNotDumbbells() throws {
        guard let path = ProcessInfo.processInfo.environment["MOTIONS"] else { throw XCTSkip("기록이 없다") }
        for name in try FileManager.default.contentsOfDirectory(atPath: path) where name.hasSuffix(".motion") {
            let recording = try PropertyListDecoder().decode(Recording.self, from: Data(contentsOf: URL(fileURLWithPath: path).appendingPathComponent(name)))
            var counter = PressCounter(), found = 0
            let values = recording.samples.withUnsafeBytes { bytes in
                (0..<recording.count * 6).map { Double(Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self)))) }
            }
            for i in stride(from: 0, to: values.count, by: 6) {
                if counter.add(acceleration: Vector(x: values[i], y: values[i + 1], z: values[i + 2]), gravity: Vector(x: values[i + 3], y: values[i + 4], z: values[i + 5])) { found += 1 }
            }
            print(name, recording.count, found, counter.halves)
            XCTAssertEqual(found, 0, name)
        }
    }
}

private extension FakePress {
    var gravityAtRest: Vector { var copy = self; return copy.next().gravity }
}
