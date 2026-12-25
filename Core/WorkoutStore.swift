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
