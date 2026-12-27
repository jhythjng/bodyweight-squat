import Foundation

/// 폰에서 정해 워치로 보내는 운동 한 번의 내용.
struct Plan: Codable, Equatable {
    enum Goal: Codable, Equatable {
        case reps(Int)
        case time(Double)
        case free
    }

    /// 프로그램의 몇 번째 단계인지. `index`는 0부터.
    struct Step: Codable, Equatable {
        var program: String
        var index: Int
    }

    /// 끝난 운동도 이 번호를 그대로 쓴다. 폰과 워치가 같은 운동을 두 번 저장하지 않는다.
    var id = UUID()
    var title: String
    var goals: [Goal]
    var rest = 0.0
    /// 세트마다 휴식이 다를 때. 첫 칸이 첫 세트 뒤의 휴식이다.
    var rests: [Double]?
    var age = 40
    var theme = "sky"
    var step: Step?
    /// 있으면 손목 움직임을 기록한다.
    var recording: Recording.Kind?
    /// 스쿼트가 아닌 운동. 없으면 스쿼트다.
    var move: Move?
    /// 한 손에 든 덤벨의 무게(kg).
    var kg: Double?

    enum Move: String, Codable {
        /// 컬 앤 아놀드 프레스.
        case press
    }

    static func recording(_ kind: Recording.Kind, _ settings: Settings) -> Plan {
        Plan(title: kind.name, goals: [.free], age: settings.age, theme: settings.theme, recording: kind, move: kind == .press ? .press : nil)
    }

    /// `set`번째 세트를 끝낸 뒤 쉬는 시간. 1부터.
    func rest(after set: Int) -> Double {
        guard let rests, rests.indices.contains(set - 1) else { return rest }
        return rests[set - 1]
    }

    var isFree: Bool { goals == [.free] }
    var isTimed: Bool { if case .time = goals.first { return true } else { return false } }
    /// 세트가 나뉘는 운동. 개수 운동과 인터벌이다.
    var hasSets: Bool { !isFree && (!isTimed || goals.count > 1) }
    /// 인터벌은 세트 대신 번째로 센다.
    var unit: String { isTimed ? "번째" : "세트" }
}

/// 단계별 프로그램.
struct Program: Identifiable, Equatable {
    var id: String
    var name: String
    var summary: String
    var length: String
    var isTimed: Bool
    /// 단계마다 할 세트와 휴식(초).
    var days: [Day]

    struct Day: Equatable {
        var goals: [Plan.Goal]
        var rest: Double

        var label: String {
            switch goals.first {
            case .time(let seconds): return Format.length(seconds) + (goals.count > 1 ? " × \(goals.count)" : "")
            case .reps(let reps): return "\(reps)개 × \(goals.count)"
            default: return ""
            }
        }
    }

    func plan(_ index: Int, settings: Settings) -> Plan? {
        guard days.indices.contains(index) else { return nil }
        return Plan(title: "\(name) \(index + 1)단계", goals: days[index].goals, rest: days[index].rest,
                    age: settings.age, theme: settings.theme, step: .init(program: id, index: index))
    }

    static let all = [
        timed("five", "하루 5분", "2분 30초에서 5분까지", "4주, 주 3번", [
            (5, 30, 30), (6, 30, 30), (7, 30, 30), (8, 30, 30), (6, 40, 30), (6, 40, 20),
            (7, 40, 30), (7, 40, 20), (6, 45, 15), (5, 60, 30), (5, 60, 20), (5, 60, 15),
        ]),
        timed("ten", "꾸준히 10분", "1분씩 나눠 하다가 10분 내내", "6주, 주 3번", [
            (4, 60, 60), (4, 60, 45), (5, 60, 45), (3, 90, 60), (4, 90, 60), (4, 90, 45),
            (3, 120, 60), (3, 120, 45), (4, 120, 60), (2, 180, 90), (3, 180, 90), (3, 180, 60),
            (2, 240, 90), (2, 240, 60), (2, 300, 90), (2, 300, 60), (1, 480, 0), (1, 600, 0),
        ]),
        timed("short", "짧고 강하게", "20초 운동, 휴식을 점점 짧게", "4주, 주 2번", [
            (6, 20, 30), (6, 20, 30), (8, 20, 30), (8, 20, 30), (8, 20, 20), (8, 20, 20), (8, 20, 15), (8, 20, 10),
        ]),
        counted("start", "입문", "24개에서 60개까지", "4주, 주 3번", rest: 60, [
            (3, 8), (3, 9), (3, 10), (3, 11), (3, 12), (3, 13), (4, 10), (4, 11), (4, 12), (4, 13), (4, 14), (4, 15),
        ]),
        counted("hundred", "100개 도전", "50개에서 100개까지", "6주, 주 3번", rest: 75, [
            (5, 10), (4, 10), (5, 11), (5, 12), (4, 12), (5, 13), (5, 14), (4, 14), (5, 15),
            (4, 20), (3, 20), (4, 21), (3, 29), (3, 24), (3, 31), (3, 32), (3, 25), (4, 25),
        ]),
    ]

    private static func timed(_ id: String, _ name: String, _ summary: String, _ length: String,
                              _ days: [(Int, Double, Double)]) -> Program {
        Program(id: id, name: name, summary: summary, length: length, isTimed: true,
                days: days.map { Day(goals: Array(repeating: .time($0.1), count: $0.0), rest: $0.2) })
    }

    private static func counted(_ id: String, _ name: String, _ summary: String, _ length: String, rest: Double,
                                _ days: [(Int, Int)]) -> Program {
        Program(id: id, name: name, summary: summary, length: length, isTimed: false,
                days: days.map { Day(goals: Array(repeating: .reps($0.1), count: $0.0), rest: rest) })
    }
}
