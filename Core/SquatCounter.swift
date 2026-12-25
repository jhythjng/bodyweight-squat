import Foundation

struct Vector: Equatable {
    var x, y, z: Double

    static func + (a: Vector, b: Vector) -> Vector { Vector(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    static func - (a: Vector, b: Vector) -> Vector { Vector(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    static func * (a: Vector, k: Double) -> Vector { Vector(x: a.x * k, y: a.y * k, z: a.z * k) }

    func dot(_ b: Vector) -> Double { x * b.x + y * b.y + z * b.z }
    var length: Double { dot(self).squareRoot() }

    /// 두 방향 사이의 각도(도).
    func angle(to b: Vector) -> Double {
        let size = length * b.length
        guard size > 0 else { return 0 }
        return acos(min(1, max(-1, dot(b) / size))) * 180 / .pi
    }
}

/// 손목 움직임을 초당 50번 받아 스쿼트를 센다. 미래 값은 쓰지 않으므로 운동 중에 바로 셀 수 있다.
///
/// 두 가지 신호를 함께 본다.
/// - 높이: 손목이 내려갔다가 다시 올라온다. 팔을 고정하면 또렷하다.
/// - 기울기: 앉으면서 팔을 들면 높이 변화가 상쇄되지만 손목이 기울었다가 돌아온다.
///
/// 기울기 상수는 공개 자료 MM-Fit의 스쿼트 기록에, 높이 상수는 애플워치로 직접 잰 기록에 맞춰 정했다.
struct SquatCounter {
    static let hz = 50.0

    /// 센 동작 하나. 값은 센서 값의 순번이다.
    private struct Move {
        var start, end: Int
        var isTilt: Bool
    }

    private var index = -1
    private var height = HeightDetector()
    private var tilt = TiltDetector()
    private var recent: [Move] = []

    /// - Parameters:
    ///   - acceleration: 중력을 뺀 가속도(g). Core Motion의 `userAcceleration`.
    ///   - gravity: 중력 방향. Core Motion의 `gravity`.
    /// - Returns: 이번 값에서 한 개가 완성되었으면 true.
    mutating func add(acceleration: Vector, gravity: Vector) -> Bool {
        index += 1
        // Core Motion의 가속도는 실제 움직임과 부호가 반대라서, 중력 방향과 곱하면 위쪽이 양수가 된다.
        let up = acceleration.dot(gravity)
        var moves: [Move] = []
        if let start = height.add(up: up, gravity: gravity, index: index) {
            moves.append(Move(start: start, end: index, isTilt: false))
        }
        if let start = tilt.add(gravity: gravity, index: index) {
            moves.append(Move(start: start, end: index, isTilt: true))
        }
        var counted = false
        for move in moves.sorted(by: { $0.start < $1.start }) where accept(move) {
            recent = recent.suffix(2) + [move]
            counted = true
        }
        return counted
    }

    /// 두 신호가 같은 동작을 두 번 세지 않게 한다.
    private func accept(_ move: Move) -> Bool {
        // 높이로 잘 세고 있으면 기울기는 보지 않는다. 끝나고 폰을 만지는 손을 세지 않게 한다.
        if move.isTilt, recent.count > 1, recent.suffix(2).allSatisfy({ !$0.isTilt }), let last = recent.last,
           Double(move.end - last.end) < 10 * Self.hz { return false }
        for old in recent {
            let overlap = min(move.end, old.end) - max(move.start, old.start)
            let shorter = min(move.end - move.start, old.end - old.start)
            if Double(overlap) > 0.4 * Double(shorter) { return false }
        }
        // 한 신호가 규칙적으로 이어지는 동안 다른 신호가 끼어들면 받지 않는다.
        if let last = recent.last, let previous = recent.dropLast().last,
           last.isTilt == previous.isTilt, move.isTilt != last.isTilt,
           Double(move.end - last.end) < 0.85 * Double(last.end - previous.end) { return false }
        return true
    }
}

/// 일어서는 움직임이 또렷하면 한 개로 본다. 천천히 앉으면 내려가는 속도는 거의 드러나지 않지만
/// 일어서는 속도는 늘 드러난다. 앉으면서 팔을 고쳐 잡는 것은 괜찮고, 일어서는 동안 손목이 크게 돌면 팔만 움직인 것이다.
private struct HeightDetector {
    private static let speed = 0.25 // m/s. 일어서는 가장 빠른 속도
    private static let rise = 0.18 // m
    private static let descent = 0.06 // m
    private static let riseTurn = 60.0 // 도. 일어서는 동안
    private static let turn = 100.0 // 도. 앉기 시작한 때부터

    private var smooth = Biquad.lowPass(3)
    private var drift = Biquad.highPass(0.15)
    private let leak = exp(-2 * Double.pi * 0.15 / SquatCounter.hz)
    private var velocity = 0.0
    private var descended = 0.0
    /// 앉기 시작한 순번과 그때의 손목 방향.
    private var start: (index: Int, gravity: Vector)?
    private var maxTurn = 0.0
    private var up: (gravity: Vector, height: Double, speed: Double, turn: Double)?

    mutating func add(up value: Double, gravity: Vector, index: Int) -> Int? {
        velocity = velocity * leak + drift.add(smooth.add(value) * 9.81) / SquatCounter.hz

        if start == nil, velocity < -0.1 {
            start = (index, gravity)
            descended = 0
            maxTurn = 0
        }
        guard let start else { return nil }
        maxTurn = max(maxTurn, gravity.angle(to: start.gravity))
        if up == nil {
            descended -= min(velocity, 0) / SquatCounter.hz
            // 너무 오래 앉아 있으면 다시 앉을 때부터 새로 본다.
            if index - start.index > 350, velocity > -0.1 { self.start = nil }
            if velocity > 0.1 { up = (gravity, 0, 0, 0) }
        }
        guard var rising = up else { return nil }
        rising.height += max(velocity, 0) / SquatCounter.hz
        rising.speed = max(rising.speed, velocity)
        rising.turn = max(rising.turn, gravity.angle(to: rising.gravity))
        guard velocity < 0.075 else {
            up = rising
            return nil
        }
        up = nil
        // 일어서다 잠깐 멈춘 것일 수 있으므로 앉은 것은 그대로 두고 다음 움직임을 본다.
        guard rising.height > Self.rise, rising.speed > Self.speed else { return nil }
        self.start = nil
        guard descended > Self.descent, rising.turn < Self.riseTurn, maxTurn < Self.turn,
              Double(index - start.index) / SquatCounter.hz > 0.7 else { return nil }
        return start.index
    }
}

/// 손목이 선 자세에서 크게 기울었다가 돌아오면 한 개로 본다.
private struct TiltDetector {
    private static let minimum = 25.0 // 도
    private static let maximum = 110.0 // 도. 이보다 크면 팔을 휘저은 것이다.

    private var filters = [Biquad.lowPass(1.5), Biquad.lowPass(1.5), Biquad.lowPass(1.5)]
    private var origin: Vector?
    private var standing = Vector(x: 0, y: 0, z: 0)
    private var peaks: [Double] = []
    private var start: Int?
    private var peak = 0.0
    /// 팔을 휘저은 뒤 이 순번까지는 세지 않는다.
    private var quietUntil = 0

    mutating func add(gravity: Vector, index: Int) -> Int? {
        guard let origin else {
            origin = gravity
            standing = gravity
            return nil
        }
        let change = gravity - origin
        let smooth = origin + Vector(x: filters[0].add(change.x), y: filters[1].add(change.y), z: filters[2].add(change.z))
        let direction = smooth * (1 / max(smooth.length, 1e-9))
        let angle = direction.angle(to: standing)

        guard let start else {
            if angle < Self.minimum * 0.6 || index < 100 {
                standing = standing + (direction - standing) * (1 / (1.5 * SquatCounter.hz))
            }
            if angle > max(Self.minimum, median(peaks) * 0.4) {
                self.start = index
                peak = angle
            }
            return nil
        }
        peak = max(peak, angle)
        if angle < peak * 0.65 {
            self.start = nil
            let seconds = Double(index - start) / SquatCounter.hz
            if peak > Self.maximum { quietUntil = index + Int(3 * SquatCounter.hz) }
            guard seconds > 0.6, seconds < 6, index >= quietUntil else { return nil }
            peaks = peaks.suffix(3) + [peak]
            return start
        }
        if index - start > 300 {
            // 기운 채로 오래 있으면 새로 잡은 자세로 본다.
            self.start = nil
            standing = direction
            peaks = []
        }
        return nil
    }

    private func median(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    }
}

/// 버터워스 필터 한 단.
private struct Biquad {
    private let b0, b1, b2, a1, a2: Double
    private var z1 = 0.0, z2 = 0.0

    static func lowPass(_ cutoff: Double) -> Biquad {
        let k = tan(.pi * cutoff / SquatCounter.hz)
        let n = 1 / (1 + 2.0.squareRoot() * k + k * k)
        return Biquad(b0: k * k * n, b1: 2 * k * k * n, b2: k * k * n,
                      a1: 2 * (k * k - 1) * n, a2: (1 - 2.0.squareRoot() * k + k * k) * n)
    }

    static func highPass(_ cutoff: Double) -> Biquad {
        let k = tan(.pi * cutoff / SquatCounter.hz)
        return Biquad(b0: 1 / (1 + k), b1: -1 / (1 + k), b2: 0, a1: (k - 1) / (k + 1), a2: 0)
    }

    private init(b0: Double, b1: Double, b2: Double, a1: Double, a2: Double) {
        self.b0 = b0
        self.b1 = b1
        self.b2 = b2
        self.a1 = a1
        self.a2 = a2
    }

    mutating func add(_ x: Double) -> Double {
        let y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2
        z2 = b2 * x - a2 * y
        return y
    }
}
