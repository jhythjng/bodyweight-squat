import Foundation

/// 저장한 운동으로 만드는 숫자. 날짜마다 더한 개수의 마지막 칸이 오늘이다.
struct Records: Equatable {
    static let days = 126

    struct Medal: Equatable, Identifiable {
        var name: String
        var how: String
        var mark: String
        var now: Int
        var goal: Int
        var isEarned: Bool { now >= goal }
        var id: String { name }
    }

    /// 스쿼트만 더한다. 덤벨은 경험치와 칼로리, 이어 온 날에만 넣는다.
    let daily: [Int]
    let energy: [Double]
    let total: Int
    let best: Int
    /// 하루도 빠지지 않고 이어 온 날. 오늘 아직 하지 않았으면 어제까지 센다.
    let streak: Int
    let longest: Int
    let level: Level
    /// 깬 스테이지마다 가장 많이 받은 별.
    let stars: [Int: Int]
    /// 웹 게임마다 끝까지 간 코스.
    let cleared: [String: Set<Int>]

    init(_ workouts: [Workout], now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        var sums: [Int: Int] = [:], moved: [Int: Int] = [:], heats: [Int: Double] = [:]
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.start)
            let ago = calendar.dateComponents([.day], from: day, to: today).day ?? 0
            if workout.isSquat { sums[ago, default: 0] += workout.reps }
            moved[ago, default: 0] += workout.reps
            heats[ago, default: 0] += workout.energy
        }
        daily = (0..<Self.days).reversed().map { sums[$0] ?? 0 }
        energy = (0..<Self.days).reversed().map { heats[$0] ?? 0 }
        total = sums.values.reduce(0, +)
        best = sums.values.max() ?? 0
        func did(_ ago: Int) -> Bool { (moved[ago] ?? 0) > 0 }
        var first = did(0) ? 0 : 1, run = 0
        while did(first) { run += 1; first += 1 }
        streak = run
        var most = 0, current = 0, previous: Int?
        for ago in moved.filter({ $0.value > 0 }).keys.sorted() {
            current = previous == ago - 1 ? current + 1 : 1
            most = max(most, current)
            previous = ago
        }
        longest = most
        level = Level(xp: workouts.reduce(0) { $0 + Game.xp($1) })
        var stars: [Int: Int] = [:]
        for workout in workouts where workout.passes {
            guard let stage = Game.stage(workout.plan) else { continue }
            stars[stage.id] = max(stars[stage.id] ?? 0, Game.stars(workout).filter { $0 }.count)
        }
        self.stars = stars
        let passed = workouts.filter(\.passes)
        cleared = Dictionary(uniqueKeysWithValues: Journey.all.map { journey in (journey.program, Set(passed.compactMap { journey.course($0.plan) })) })
    }

    var today: Int { daily.last ?? 0 }

    /// 다음에 도전할 스테이지. 다 깼으면 마지막이다.
    var nextStage: Int { Game.stages.first { stars[$0.id] == nil }?.id ?? Game.stages.count - 1 }

    func courses(_ journey: Journey) -> Set<Int> { cleared[journey.program] ?? [] }

    /// 다음에 갈 코스. 모두 끝냈으면 없다.
    func nextCourse(_ journey: Journey) -> Int? { journey.names.indices.first { !courses(journey).contains($0) } }

    var medals: [Medal] {
        let sum = stars.values.reduce(0, +)
        return [
            Medal(name: "첫 스쿼트", how: "한 번이라도 하기", mark: "1", now: total, goal: 1),
            Medal(name: "하루 50개", how: "하루에 50개", mark: "50", now: best, goal: 50),
            Medal(name: "하루 100개", how: "하루에 100개", mark: "100", now: best, goal: 100),
            Medal(name: "하루 200개", how: "하루에 200개", mark: "200", now: best, goal: 200),
            Medal(name: "7일 연속", how: "일주일 매일 하기", mark: "7일", now: longest, goal: 7),
            Medal(name: "30일 연속", how: "한 달 매일 하기", mark: "30일", now: longest, goal: 30),
            Medal(name: "누적 1천", how: "모두 더해 1,000개", mark: "1천", now: total, goal: 1_000),
            Medal(name: "누적 1만", how: "모두 더해 10,000개", mark: "1만", now: total, goal: 10_000),
            Medal(name: "첫 승리", how: "게임 스테이지 하나 깨기", mark: "승", now: stars.count, goal: 1),
        ] + Game.worlds.enumerated().map { i, world in
            Medal(name: "\(world.name) 정복", how: "\(world.name)의 대장 이기기", mark: ["숲", "바다", "하늘", "도시", "화산"][i],
                  now: stars[i * Game.size + Game.size - 1] == nil ? 0 : 1, goal: 1)
        } + [
            Medal(name: "별 30개", how: "게임에서 별 30개", mark: "★30", now: sum, goal: 30),
            Medal(name: "별 모두", how: "게임에서 별 75개", mark: "★75", now: sum, goal: Game.stages.count * 3),
        ]
    }
}
