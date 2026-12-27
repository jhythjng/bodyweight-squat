import Foundation

/// 세는 규칙을 맞추려고 남기는 손목 움직임. 워치에서 폰으로만 옮기고 밖으로 보내지 않는다.
struct Recording: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case normal, slow, fast, press, other

        var name: String { ["보통 속도 10개", "느리게 10개", "빠르게 10개", "덤벨 컬 앤 프레스 10개", "스쿼트 없이 움직이기"][index] }
        var how: String {
            ["평소 하던 대로", "한 개에 4초쯤", "할 수 있는 만큼 빠르게", "말아 올려 머리 위까지 밀고, 팔을 다 내리기", "30초쯤 걷고, 팔을 흔들고, 물을 마시는 동작"][index]
        }
        /// 실제로 한 개수.
        var reps: Int { self == .other ? 0 : 10 }
        private var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    }

    var kind: Kind
    var start: Date
    /// 한 번에 가속도 셋과 중력 셋. 초당 50번이다.
    private(set) var samples = Data()
    /// 세기 시작한 순번과 센 순번.
    private(set) var begin: Int?
    private(set) var counts: [Int] = []

    init(kind: Kind, start: Date) {
        self.kind = kind
        self.start = start
    }

    var count: Int { samples.count / 24 }

    mutating func add(_ acceleration: Vector, _ gravity: Vector) {
        for value in [acceleration.x, acceleration.y, acceleration.z, gravity.x, gravity.y, gravity.z] {
            withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { samples.append(contentsOf: $0) }
        }
    }

    mutating func markBegin() { if begin == nil { begin = count } }
    mutating func markCount() { counts.append(count - 1) }

    var file: Data {
        get throws {
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            return try encoder.encode(self)
        }
    }
}
