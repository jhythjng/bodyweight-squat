import Foundation

struct Settings: Codable, Equatable {
    var dailyGoal = 100
    var reps = 20
    var sets = 3
    var rest = 60
    var speaks = true

    static let dailyGoals = Array(stride(from: 10, through: 500, by: 10))
    static let repChoices = Array(5...50)
    static let setChoices = Array(1...10)
    static let restChoices = Array(stride(from: 15, through: 180, by: 15))
}

extension UserDefaults {
    var settings: Settings {
        get { data(forKey: "settings").flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings() }
        set { set(try? JSONEncoder().encode(newValue), forKey: "settings") }
    }
}
