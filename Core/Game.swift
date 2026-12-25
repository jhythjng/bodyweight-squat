import Foundation

/// 스쿼트 게임. 상대 하나가 한 세트이고, 스쿼트 한 개가 공격 한 번이다.
/// 워치는 보통 개수 운동으로 알고 세므로 세는 규칙은 그대로다.
enum Game {
    static let program = "game"

    struct Monster: Equatable {
        enum Kind: String, CaseIterable {
            case blob, mushroom, stump, puffer, octopus, bird, storm, robot, ghost, golem, dragon
        }

        var kind: Kind
        var name: String
        var reps: Int
        var isBoss = false
    }

    struct World: Equatable {
        /// 테마 이름과 같다.
        var id: String
        var name: String
    }

    struct Stage: Equatable, Identifiable {
        var id: Int
        var monsters: [Monster]

        var world: World { Game.worlds[id / Game.size] }
        var isBoss: Bool { monsters.last?.isBoss == true }
        var name: String { "\(world.name) \(id / Game.size + 1)-\(id % Game.size + 1)" }
        var reps: Int { monsters.reduce(0) { $0 + $1.reps } }
        var rest: Double { [30, 40, 45, 50, 60][id / Game.size] }

        func plan(_ settings: Settings) -> Plan {
            Plan(title: name, goals: monsters.map { .reps($0.reps) }, rest: rest, age: settings.age,
                 theme: world.id, step: .init(program: Game.program, index: id))
        }
    }

    /// 한 세계의 스테이지 수.
    static let size = 5
    static let worlds = [
        World(id: "wood", name: "숲"), World(id: "water", name: "바다"), World(id: "sky", name: "하늘"),
        World(id: "city", name: "네온 도시"), World(id: "fire", name: "화산"),
    ]

    static let stages: [Stage] = {
        let casts: [[(Monster.Kind, String)]] = [
            [(.blob, "말랑이"), (.mushroom, "버섯 병정"), (.stump, "그루터기 대왕")],
            [(.puffer, "뾰족 복어"), (.blob, "물방울 말랑이"), (.octopus, "문어 대왕")],
            [(.bird, "번개 새"), (.ghost, "안개 유령"), (.storm, "폭풍 대왕")],
            [(.robot, "고철 로봇"), (.ghost, "네온 유령"), (.robot, "로봇 대장")],
            [(.blob, "불꽃 말랑이"), (.golem, "용암 골렘"), (.dragon, "화산의 용")],
        ]
        let reps: [[[Int]]] = [
            [[5, 5], [6, 6], [5, 6, 7], [6, 7, 8], [6, 6, 12]],
            [[7, 8, 9], [8, 8, 10], [9, 9, 10], [10, 10, 10], [8, 10, 16]],
            [[10, 12, 12], [11, 12, 13], [12, 13, 14], [10, 10, 10, 12], [12, 12, 22]],
            [[14, 15, 17], [12, 12, 13, 13], [13, 13, 14, 15], [15, 15, 15, 15], [14, 16, 35]],
            [[16, 17, 17, 18], [18, 18, 19, 20], [20, 20, 20, 22], [22, 22, 23, 23], [20, 20, 20, 40]],
        ]
        return reps.indices.flatMap { w in
            reps[w].indices.map { s in
                Stage(id: w * size + s, monsters: reps[w][s].enumerated().map { i, count in
                    let isBoss = s == size - 1 && i == reps[w][s].count - 1, cast = casts[w][isBoss ? 2 : i % 2]
                    return Monster(kind: cast.0, name: cast.1, reps: count, isBoss: isBoss)
                })
            }
        }
    }()

    static func stage(_ plan: Plan?) -> Stage? {
        guard let step = plan?.step, step.program == program, stages.indices.contains(step.index) else { return nil }
        return stages[step.index]
    }

    /// 끝까지 하면 하나, 모든 상대에게 한 개당 4초 안이면 하나, 처음부터 끝까지 속도가 고르면 하나.
    /// 빨리 할수록 더 주지는 않는다.
    static func stars(_ workout: Workout) -> [Bool] {
        guard stage(workout.plan) != nil, workout.passes else { return [false, false, false] }
        let paces = workout.sets.compactMap(\.pace)
        guard let low = paces.min(), let high = paces.max(), paces.count == workout.sets.count else { return [true, false, false] }
        return [true, high <= 4, high - low <= 1]
    }

    /// 운동 하나로 얻는 경험치. 게임이 아닌 운동도 스쿼트 한 개에 10씩 준다.
    static func xp(_ workout: Workout) -> Int {
        var sum = workout.reps * 10
        guard workout.passes, workout.plan?.step != nil else { return sum }
        sum += 50
        if let stage = stage(workout.plan) { sum += stars(workout).filter { $0 }.count * 20 + (stage.isBoss ? 150 : 0) }
        return sum
    }
}

/// 경험치로 오르는 레벨. 갈수록 조금씩 더 필요하다.
struct Level: Equatable {
    static let most = 99
    static let rewards: [(level: Int, name: String)] = [
        (2, "나무 검"), (4, "머리띠"), (6, "망토"), (9, "강철 검"), (12, "투구"),
        (16, "황금 갑옷"), (20, "불꽃 검"), (25, "왕관"), (30, "전설의 빛"),
    ]

    let xp: Int
    let number: Int

    init(xp: Int) {
        self.xp = xp
        var number = 1
        while number < Self.most, xp >= Self.start(number + 1) { number += 1 }
        self.number = number
    }

    /// 그 레벨이 되는 데 필요한 경험치.
    static func start(_ level: Int) -> Int { 100 * (level - 1) + 25 * (level - 1) * (level - 2) }

    var left: Int? { number < Self.most ? Self.start(number + 1) - xp : nil }
    var part: Double {
        guard number < Self.most else { return 1 }
        let low = Self.start(number)
        return Double(xp - low) / Double(Self.start(number + 1) - low)
    }

    var title: String {
        let names = ["새내기", "견습 모험가", "모험가", "용사", "베테랑 용사", "영웅", "전설"]
        return names[[4, 9, 16, 25, 40, 60].filter { number >= $0 }.count]
    }

    var next: (level: Int, name: String)? { Self.rewards.first { $0.level > number } }
}
