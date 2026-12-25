import Foundation

/// 화면을 웹 파일로 그리는 게임. 코스와 난이도, 세트를 나누는 법은 화면이 정하고, 워치는 보통 개수 운동으로 알고 센다.
struct Journey: Equatable {
    /// 화면 파일이 든 폴더(Phone/Ski, Phone/Run).
    var folder: String
    /// 기록에 남는 이름. 화면이 앱과 주고받을 때도 쓴다.
    var program: String
    /// 쉬운 코스부터. 화면(game.js의 COURSES)과 같은 차례, 같은 개수다.
    var names: [String]
    var reps: [Int]

    static let levels = 3
    /// 한 개에 10m씩 설산을 내려온다.
    static let ski = Journey(folder: "Ski", program: "ski", names: ["북한산", "설악산", "한라산", "백두산", "에베레스트"], reps: [30, 60, 100, 150, 200])
    /// 한 개에 장애물 하나를 넘는다.
    static let run = Journey(folder: "Run", program: "run", names: ["고양이 골목", "방방 운동장", "한강 징검다리", "서울 옥상", "올림픽 성화탑"], reps: [20, 40, 60, 90, 120])
    static let all = [ski, run]

    /// 화면에서 고른 코스. 세트마다 할 개수와 그 사이 휴식(초)이 들어 있다.
    struct Course: Decodable, Equatable {
        var course: Int
        var level: Int
        var name: String
        var goals: [Int]
        var rests: [Double]
    }

    func plan(_ course: Course, _ settings: Settings) -> Plan? {
        guard names.indices.contains(course.course), (0..<Self.levels).contains(course.level), !course.goals.isEmpty,
              course.goals.allSatisfy({ $0 > 0 }), course.rests.count == course.goals.count - 1, course.rests.allSatisfy({ $0 > 0 }) else { return nil }
        return Plan(title: course.name, goals: course.goals.map { .reps($0) }, rest: course.rests.first ?? 0, rests: course.rests, age: settings.age,
                    theme: settings.theme, step: .init(program: program, index: course.course * Self.levels + course.level))
    }

    static func of(_ plan: Plan?) -> Journey? { all.first { $0.program == plan?.step?.program } }

    /// 몇 번째 코스인지. 0부터.
    func course(_ plan: Plan?) -> Int? {
        guard let step = plan?.step, step.program == program, (0..<names.count * Self.levels).contains(step.index) else { return nil }
        return step.index / Self.levels
    }

    /// 같은 코스를 마지막으로 끝냈을 때 한 개에 걸린 시간. 처음이면 없다.
    func lastPace(_ course: Int, _ workouts: [Workout]) -> Double? {
        workouts.filter { $0.passes && self.course($0.plan) == course && $0.pace != nil }.max { $0.start < $1.start }?.pace
    }

    /// 쉬는 동안 심박이 이만큼 내려가면 다시 해도 좋다.
    static func calm(from start: Int, zones: HeartZones) -> Int { max(start - 20, Int(zones.starts[0])) }
}
