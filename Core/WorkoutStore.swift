import Foundation

/// 운동을 파일 하나씩 폴더에 보관한다. 워치와 폰이 같이 쓴다.
struct WorkoutStore {
    let folder: URL

    init(folder: URL) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    init(name: String) throws {
        let documents = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
        try self.init(folder: documents.appendingPathComponent(name))
    }

    func url(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".json") }

    var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }
    }

    func save(_ workout: Workout) throws {
        try JSONEncoder().encode(workout).write(to: url(workout.id), options: .atomic)
    }

    static func read(_ url: URL) throws -> Workout {
        try JSONDecoder().decode(Workout.self, from: Data(contentsOf: url))
    }

    /// 최근 운동부터.
    func load() -> [Workout] {
        files.compactMap { try? Self.read($0) }.sorted { $0.start > $1.start }
    }

    func delete(_ id: UUID) throws {
        try FileManager.default.removeItem(at: url(id))
    }
}

/// 폰이 워치에 알려 주는 것. 폰에서 고치거나 지운 운동도 오늘 개수에 맞게 반영된다.
struct PhoneState: Codable, Equatable {
    var settings: Settings
    var day: Date
    /// 폰에 있는 오늘 운동의 개수.
    var reps: Int
    /// `reps`에 이미 들어갔거나 지운 운동.
    var known: [UUID]

    /// 워치에서 보는 오늘 개수.
    static func today(_ state: PhoneState?, watch: [Workout], now: Date, calendar: Calendar = .current) -> Int {
        let fresh = state.flatMap { calendar.isDate($0.day, inSameDayAs: now) ? $0 : nil }
        return watch
            .filter { calendar.isDate($0.start, inSameDayAs: now) && fresh?.known.contains($0.id) != true }
            .reduce(fresh?.reps ?? 0) { $0 + $1.reps }
    }

    static let key = "phoneState"

    var message: [String: Any] {
        (try? JSONEncoder().encode(self)).map { [Self.key: $0] } ?? [:]
    }

    init(settings: Settings, day: Date, reps: Int, known: [UUID]) {
        self.settings = settings
        self.day = day
        self.reps = reps
        self.known = known
    }

    init?(message: [String: Any]) {
        guard let data = message[Self.key] as? Data,
              let state = try? JSONDecoder().decode(PhoneState.self, from: data) else { return nil }
        self = state
    }
}
