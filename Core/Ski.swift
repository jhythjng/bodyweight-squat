import Foundation

/// 스쿼트로 설산을 내려오는 스키 게임. 산과 난이도, 세트를 나누는 법은 화면(Phone/Ski)이 정하고,
/// 워치는 보통 개수 운동으로 알고 센다.
enum Ski {
    static let program = "ski"
    static let mountains = 5
    /// 쉬운 산부터. 화면(Phone/Ski/game.js의 COURSES)과 같은 차례, 같은 개수다.
    static let names = ["북한산", "설악산", "한라산", "백두산", "에베레스트"]
    static let reps = [30, 60, 100, 150, 200]
    static let levels = 3

    /// 화면에서 고른 산. 세트마다 할 개수와 그 사이 휴식(초)이 들어 있다.
    struct Course: Decodable, Equatable {
        var course: Int
        var level: Int
        var name: String
        var goals: [Int]
        var rests: [Double]

        var isValid: Bool {
            (0..<Ski.mountains).contains(course) && (0..<Ski.levels).contains(level) && !goals.isEmpty
                && goals.allSatisfy { $0 > 0 } && rests.count == goals.count - 1 && rests.allSatisfy { $0 > 0 }
        }

        func plan(_ settings: Settings) -> Plan {
            Plan(title: name, goals: goals.map { .reps($0) }, rest: rests.first ?? 0, rests: rests, age: settings.age,
                 theme: settings.theme, step: .init(program: Ski.program, index: course * Ski.levels + level))
        }
    }

    static func isSki(_ plan: Plan?) -> Bool { plan?.step?.program == program }

    /// 몇 번째 산인지. 0부터.
    static func mountain(_ plan: Plan?) -> Int? {
        guard isSki(plan), let index = plan?.step?.index, (0..<mountains * levels).contains(index) else { return nil }
        return index / levels
    }

    /// 쉬는 동안 심박이 이만큼 내려가면 다시 해도 좋다.
    static func calm(from start: Int, zones: HeartZones) -> Int { max(start - 20, Int(zones.starts[0])) }
}
