import Foundation

struct Settings: Codable, Equatable {
    enum Mode: String, Codable, CaseIterable {
        case reps, interval, time, free
    }

    var theme = "sky"
    var dailyGoal = 100
    var age = 40
    var mode = Mode.reps
    // 개수
    var reps = 20
    var sets = 3
    var rest = 60
    // 인터벌
    var work = 30
    var pause = 30
    var rounds = 8
    // 시간(분)
    var minutes = 5
    /// 한 손에 드는 덤벨의 무게와 한 칸(kg). 하늘 주먹과 덤벨 운동이 함께 쓴다.
    var kg = 4.0
    var kgStep = 1.0
    /// 이어서 할 프로그램과 프로그램마다 끝낸 단계 수.
    var program = Program.all[0].id
    var steps: [String: Int] = [:]
    /// 소리를 켜고 끄기만 하던 때의 설정. 이제 크기는 아이폰 앱의 Volumes가 정한다.
    var speaks = true
    var chimes = true
    var staysAwake = true

    init() {}

    /// 새 항목이 생겨도 전에 저장한 설정을 그대로 읽는다.
    init(from decoder: Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) {
            if let old = try? saved.decodeIfPresent(T.self, forKey: key) { value = old }
        }
        read(.theme, &theme)
        read(.dailyGoal, &dailyGoal)
        read(.age, &age)
        read(.mode, &mode)
        read(.reps, &reps)
        read(.sets, &sets)
        read(.rest, &rest)
        read(.work, &work)
        read(.pause, &pause)
        read(.rounds, &rounds)
        read(.minutes, &minutes)
        read(.kg, &kg)
        read(.kgStep, &kgStep)
        read(.program, &program)
        read(.steps, &steps)
        read(.speaks, &speaks)
        read(.chimes, &chimes)
        read(.staysAwake, &staysAwake)
    }

    var plan: Plan {
        var plan: Plan
        switch mode {
        case .reps:
            plan = Plan(title: "개수 운동", goals: Array(repeating: .reps(reps), count: sets), rest: Double(rest))
        case .interval:
            plan = Plan(title: "인터벌", goals: Array(repeating: .time(Double(work)), count: rounds), rest: Double(pause))
        case .time:
            plan = Plan(title: "\(minutes)분 운동", goals: [.time(Double(minutes * 60))])
        case .free:
            plan = Plan(title: "자유 운동", goals: [.free])
        }
        plan.age = age
        plan.theme = theme
        return plan
    }
}

extension UserDefaults {
    var settings: Settings {
        get { data(forKey: "settings").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings() }
        set { set(try? JSONEncoder().encode(newValue), forKey: "settings") }
    }
}
