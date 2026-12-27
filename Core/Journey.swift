import Foundation

/// 화면을 웹 파일로 그리는 게임. 코스와 난이도, 세트를 나누는 법은 화면이 정하고, 워치는 보통 개수 운동으로 알고 센다.
struct Journey: Equatable {
    /// 화면 파일이 든 폴더(Phone/Ski, Phone/Run, Phone/Sky, Phone/Tour, Phone/Press).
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
    /// 하늘을 난다. 스쿼트로도 덤벨로도 할 수 있어 개수는 화면이 정한다.
    static let sky = Journey(folder: "Sky", program: "sky", names: ["제주의 봄", "남해 노을", "설악 단풍", "서울의 밤", "백두산 겨울"], reps: [])
    /// 컬아놀드 코스. 하늘 주먹의 다섯 풍경을 웜업부터 마무리까지 아홉 세트로 한 번에 잇는다.
    static let tour = Journey(folder: "Tour", program: "tour", names: ["컬아놀드 코스"], reps: [90])
    /// 게임은 아니지만 같은 방법으로 화면을 그리는 덤벨 운동. 운동 탭에서 연다.
    static let press = Journey(folder: "Press", program: "press", names: ["컬 앤 아놀드 프레스", "무게 찾기"], reps: [])
    static let all = [ski, run, sky, tour, press]
    var isGame: Bool { program != "press" }

    /// 화면에서 고른 코스. 세트마다 할 개수와 그 사이 휴식(초)이 들어 있다.
    struct Course: Decodable, Equatable {
        var course: Int
        var level: Int
        var name: String
        var goals: [Int]
        var rests: [Double]
        /// 덤벨 운동이면 그 이름과 한 손 무게.
        var move: Plan.Move?
        var kg: Double?
    }

    func plan(_ course: Course, _ settings: Settings) -> Plan? {
        guard names.indices.contains(course.course), (0..<Self.levels).contains(course.level), !course.goals.isEmpty,
              course.goals.allSatisfy({ $0 > 0 }), course.rests.count == course.goals.count - 1, course.rests.allSatisfy({ $0 > 0 }) else { return nil }
        return Plan(title: course.name, goals: course.goals.map { .reps($0) }, rest: course.rests.first ?? 0, rests: course.rests, age: settings.age,
                    theme: settings.theme, step: .init(program: program, index: course.course * Self.levels + course.level),
                    move: course.move, kg: course.move == nil ? nil : course.kg.map { min(max($0, 0.5), 60) })
    }

    /// 하늘 주먹에서 날아오른 높이(m). 어느 운동으로 하든 한 풍경은 약 750m다. 화면(game.js의 high)과 같은 셈이다.
    static func climbed(_ workout: Workout) -> Int {
        // 컬아놀드 코스는 세트가 하나인 가운데 세 풍경에서 한 개에 더 멀리 난다.
        let length = of(workout.plan) == tour
            ? workout.sets.enumerated().reduce(0) { $0 + Double($1.element.reps) * 1_300 / ((3...5).contains($1.offset) ? 16 : 30) }
            : Double(workout.reps) * 1_300 / (workout.plan?.move == nil ? 30 : 24)
        return Int((length * tan(.pi / 6)).rounded())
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
