import Foundation

/// 움직임 센서가 없는 시뮬레이터와 테스트에서 쓰는 가짜 손목 움직임.
struct FakeSquats {
    /// 한 개에 걸리는 시간(초).
    var period = 2.6
    /// 앉는 깊이(m).
    var depth = 0.4
    /// 앉으면서 팔이 기우는 각도(도).
    var armSwing = 0.0
    private var time = 0.0

    init(period: Double = 2.6, depth: Double = 0.4, armSwing: Double = 0) {
        self.period = period
        self.depth = depth
        self.armSwing = armSwing
    }

    mutating func next() -> (acceleration: Vector, gravity: Vector) {
        let w = 2 * Double.pi / period
        // 높이 = -depth/2 * (1 - cos wt)
        let up = -depth / 2 * w * w * cos(w * time) / 9.81
        let angle = armSwing * .pi / 180 * (1 - cos(w * time)) / 2
        time += 1 / SquatCounter.hz
        let gravity = Vector(x: 0, y: sin(angle), z: -cos(angle))
        return (gravity * up, gravity)
    }
}
