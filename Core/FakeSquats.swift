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

#if targetEnvironment(simulator)
/// 시뮬레이터끼리는 워치 연결이 되지 않을 때가 많아, 화면 검사에서는 맥의 임시 폴더로 주고받는다. 실제 기기용 빌드에는 들어가지 않는다.
final class Wire {
    private let mine: URL, other: URL
    private var timer: Timer?, number = 0

    /// - Parameter name: 이 앱의 이름과 받는 쪽의 이름.
    init(_ name: String, to other: String, receive: @escaping (Data, _ isFile: Bool) -> Void) {
        let root = URL(fileURLWithPath: "/private/tmp/squat-wire")
        mine = root.appendingPathComponent(name)
        self.other = root.appendingPathComponent(other)
        for folder in [mine, self.other] { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [mine] _ in
            let files = (try? FileManager.default.contentsOfDirectory(at: mine, includingPropertiesForKeys: nil)) ?? []
            for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard let data = try? Data(contentsOf: file) else { continue }
                try? FileManager.default.removeItem(at: file)
                receive(data, file.pathExtension == "file")
            }
        }
    }

    func send(_ data: Data, isFile: Bool = false) {
        number += 1
        let name = String(format: "%.3f-%05d", Date().timeIntervalSince1970, number) + (isFile ? ".file" : ".message")
        try? data.write(to: other.appendingPathComponent(name), options: .atomic)
    }
}
#endif
