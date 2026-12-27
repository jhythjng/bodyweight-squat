import Foundation

/// 끝난 운동 하나. 워치에서 만들어 폰으로 보낸다.
struct Workout: Codable, Equatable, Identifiable {
    struct Set: Codable, Equatable {
        var reps: Int
        /// 한 개에 걸린 평균 시간(초). 한 개만 했으면 알 수 없다.
        var pace: Double?
        var heartRate: Int?
    }

    struct Heart: Codable, Equatable {
        /// 운동을 시작한 뒤 지난 시간(초).
        var time: Double
        var rate: Double
    }

    var id: UUID
    var start: Date
    var end: Date
    /// 일시정지를 뺀 시간(초).
    var duration: Double
    var sets: [Set]
    var hearts: [Heart]
    var zones: HeartZones
    // 전에 저장한 운동에는 없는 값.
    var plan: Plan?
    var calories: Double?
    var isComplete: Bool?

    var title: String { plan?.title ?? "개수 운동" }

    /// 재지 못했으면 스쿼트 한 개에 0.35kcal, 덤벨 한 개에 0.5kcal로 어림잡는다.
    var energy: Double { calories ?? Double(reps) * (isSquat ? 0.35 : 0.5) }

    var isSquat: Bool { plan?.move == nil }

    /// 덤벨로 들어 올린 무게(kg). 두 손을 더한다.
    var lifted: Double? { plan?.kg.map { $0 * 2 * Double(reps) } }

    /// 프로그램 단계를 통과했는지. 개수 운동은 고친 개수로 다시 본다.
    var passes: Bool {
        guard let plan, sets.count == plan.goals.count else { return false }
        if plan.isTimed { return isComplete == true }
        return zip(sets, plan.goals).allSatisfy { set, goal in
            if case .reps(let reps) = goal { return set.reps >= reps } else { return true }
        }
    }

    var reps: Int { sets.reduce(0) { $0 + $1.reps } }

    var pace: Double? {
        let known = sets.compactMap { set in set.pace.map { (pace: $0, weight: Double(max(set.reps - 1, 1))) } }
        let weight = known.reduce(0) { $0 + $1.weight }
        return weight > 0 ? known.reduce(0) { $0 + $1.pace * $1.weight } / weight : nil
    }

    var heartRate: Int? {
        hearts.isEmpty ? nil : Int((hearts.reduce(0) { $0 + $1.rate } / Double(hearts.count)).rounded())
    }

    /// 구간마다 머문 시간(초).
    var zoneTimes: [Double] { zones.times(hearts, until: duration) }
}

/// 심박 다섯 구간. `starts`는 2~5구간이 시작하는 심박수다.
struct HeartZones: Codable, Equatable {
    var starts: [Double]

    static let names = ["아주 가벼움", "가벼움", "적당함", "힘듦", "아주 힘듦"]
    static let advice = ["몸을 푸는 중입니다", "편안한 강도입니다", "딱 좋습니다. 이대로 가세요", "숨이 찹니다. 조금 천천히", "너무 높습니다. 잠깐 쉬세요"]

    init(starts: [Double]) {
        self.starts = starts
    }

    /// 나이로 최대 심박수를 어림잡아 나눈다.
    init(age: Int) {
        let most = Double(220 - age)
        starts = [0.6, 0.7, 0.8, 0.9].map { (most * $0).rounded() }
    }

    /// 0부터 4까지.
    func index(_ rate: Double) -> Int {
        starts.filter { rate >= $0 }.count
    }

    func times(_ hearts: [Workout.Heart], until end: Double) -> [Double] {
        var result = [Double](repeating: 0, count: starts.count + 1)
        for (i, heart) in hearts.enumerated() {
            let next = i + 1 < hearts.count ? hearts[i + 1].time : end
            // 심박이 오래 안 들어온 구간은 마지막 값이 이어졌다고 보지 않는다.
            result[index(heart.rate)] += min(max(next - heart.time, 0), 15)
        }
        return result
    }
}

enum Format {
    static func time(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// 30초, 5분, 1분 30초
    static func length(_ seconds: Double) -> String {
        let total = Int(seconds)
        if total < 60 { return "\(total)초" }
        return total % 60 == 0 ? "\(total / 60)분" : "\(total / 60)분 \(total % 60)초"
    }

    static func pace(_ pace: Double?) -> String {
        pace.map { String(format: "%.1f", $0) } ?? "–"
    }

    /// 소리 내어 셀 때 쓰는 우리말 수.
    static func spoken(_ number: Int) -> String {
        guard (1...99).contains(number) else { return String(number) }
        let ones = ["", "하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟", "아홉"]
        let tens = ["", "열", "스물", "서른", "마흔", "쉰", "예순", "일흔", "여든", "아흔"]
        return tens[number / 10] + ones[number % 10]
    }
}
