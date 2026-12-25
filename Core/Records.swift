import Foundation

/// 저장한 운동으로 만드는 숫자. 날짜마다 더한 개수의 마지막 칸이 오늘이다.
struct Records: Equatable {
    static let days = 126
    static let levels = [0, 100, 500, 1_000, 2_500, 5_000, 10_000, 20_000, 50_000, 100_000]

    struct Medal: Equatable, Identifiable {
        var name: String
        var how: String
        var mark: String
        var isEarned: Bool
        var id: String { name }
    }

    let daily: [Int]
    let energy: [Double]
    let total: Int
    let best: Int
    /// 하루도 빠지지 않고 이어 온 날. 오늘 아직 하지 않았으면 어제까지 센다.
    let streak: Int
    let longest: Int

    init(_ workouts: [Workout], now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        var sums: [Int: Int] = [:], heats: [Int: Double] = [:]
        for workout in workouts {
            let day = calendar.startOfDay(for: workout.start)
            let ago = calendar.dateComponents([.day], from: day, to: today).day ?? 0
            sums[ago, default: 0] += workout.reps
            heats[ago, default: 0] += workout.energy
        }
        daily = (0..<Self.days).reversed().map { sums[$0] ?? 0 }
        energy = (0..<Self.days).reversed().map { heats[$0] ?? 0 }
        total = sums.values.reduce(0, +)
        best = sums.values.max() ?? 0
        func did(_ ago: Int) -> Bool { (sums[ago] ?? 0) > 0 }
        var first = did(0) ? 0 : 1, run = 0
        while did(first) { run += 1; first += 1 }
        streak = run
        var most = 0, current = 0, previous: Int?
        for ago in sums.filter({ $0.value > 0 }).keys.sorted() {
            current = previous == ago - 1 ? current + 1 : 1
            most = max(most, current)
            previous = ago
        }
        longest = most
    }

    var today: Int { daily.last ?? 0 }

    /// 1부터.
    var level: Int { Self.levels.filter { total >= $0 }.count }
    var nextLevel: Int? { Self.levels.indices.contains(level) ? Self.levels[level] - total : nil }
    var levelPart: Double {
        guard Self.levels.indices.contains(level) else { return 1 }
        let low = Self.levels[level - 1]
        return Double(total - low) / Double(Self.levels[level] - low)
    }

    var medals: [Medal] {
        [
            Medal(name: "첫 스쿼트", how: "한 번이라도 하기", mark: "1", isEarned: total > 0),
            Medal(name: "하루 50개", how: "하루에 50개", mark: "50", isEarned: best >= 50),
            Medal(name: "하루 100개", how: "하루에 100개", mark: "100", isEarned: best >= 100),
            Medal(name: "7일 연속", how: "일주일 매일 하기", mark: "7", isEarned: longest >= 7),
            Medal(name: "누적 1,000개", how: "모두 더해 1,000개", mark: "1천", isEarned: total >= 1_000),
            Medal(name: "누적 5,000개", how: "모두 더해 5,000개", mark: "5천", isEarned: total >= 5_000),
        ]
    }
}
