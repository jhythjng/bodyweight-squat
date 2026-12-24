import XCTest
@testable import Core

final class SquatCounterTests: XCTestCase {
    private func count(_ squats: FakeSquats, reps: Int, then still: Double = 2) -> Int {
        var squats = squats, counter = SquatCounter(), total = 0
        for _ in 0..<50 { _ = counter.add(acceleration: Vector(x: 0, y: 0, z: 0), gravity: Vector(x: 0, y: 0, z: -1)) }
        for _ in 0..<Int(Double(reps) * squats.period * SquatCounter.hz) {
            let value = squats.next()
            if counter.add(acceleration: value.acceleration, gravity: value.gravity) { total += 1 }
        }
        for _ in 0..<Int(still * SquatCounter.hz) {
            if counter.add(acceleration: Vector(x: 0, y: 0, z: 0), gravity: Vector(x: 0, y: 0, z: -1)) { total += 1 }
        }
        return total
    }

    func testCountsSlowNormalAndFastSquats() {
        for period in [1.4, 2.0, 2.6, 3.5] {
            XCTAssertEqual(count(FakeSquats(period: period), reps: 20), 20, accuracy: 1, "\(period)초")
        }
    }

    func testCountsSquatsWithSwingingArms() {
        XCTAssertEqual(count(FakeSquats(depth: 0.05, armSwing: 60), reps: 20), 20, accuracy: 1)
        XCTAssertEqual(count(FakeSquats(depth: 0.4, armSwing: 60), reps: 20), 20, accuracy: 1)
    }

    func testIgnoresShallowBobbingAndStandingStill() {
        XCTAssertEqual(count(FakeSquats(depth: 0.06), reps: 20), 0)
        XCTAssertEqual(count(FakeSquats(depth: 0), reps: 20), 0)
    }
}
