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

    /// 천천히 앉았다가 일어서면 내려가는 속도가 거의 드러나지 않는다.
    func testCountsSlowDescentWithClearRise() {
        XCTAssertEqual(count(rows(reps: 10, down: 2.6, up: 1.1, depth: 0.45) { _ in 0 }), 10)
    }

    /// 앉으면서 팔을 고쳐 잡아도 센다. 옛 규칙은 이것을 빠뜨렸다.
    func testCountsWhenArmMovesWhileSittingDown() {
        XCTAssertEqual(count(rows(reps: 10, down: 1.2, up: 0.9, depth: 0.45) { $0 % 2 == 0 ? 0 : 55 }), 10, accuracy: 1)
    }

    private typealias Row = (acceleration: Vector, gravity: Vector)

    private func count(_ rows: [Row]) -> Int {
        var counter = SquatCounter()
        return rows.reduce(0) { $0 + (counter.add(acceleration: $1.acceleration, gravity: $1.gravity) ? 1 : 0) }
    }

    /// 앉기와 일어서기의 시간이 다른 움직임. 팔 각도는 개수마다 앉는 동안 바뀐다.
    private func rows(reps: Int, down: Double, up: Double, depth: Double, angle: (Int) -> Double) -> [Row] {
        var rows: [Row] = Array(repeating: (Vector(x: 0, y: 0, z: 0), Vector(x: 0, y: 0, z: -1)), count: 100), last = 0.0
        func add(_ seconds: Double, _ sign: Double, _ from: Double, _ to: Double) {
            for i in 0..<Int(seconds * SquatCounter.hz) {
                let k = Double(i) / SquatCounter.hz / seconds
                let value = sign * depth * 2 * .pi / (seconds * seconds) * sin(2 * .pi * k) / 9.81
                let turn = (from + (to - from) * k) * .pi / 180, gravity = Vector(x: 0, y: sin(turn), z: -cos(turn))
                rows.append((gravity * value, gravity))
            }
        }
        for rep in 0..<reps {
            add(down, -1, last, angle(rep))
            last = angle(rep)
            add(up, 1, last, last)
            add(0.4, 0, last, last)
        }
        add(1, 0, last, last)
        return rows
    }
}
