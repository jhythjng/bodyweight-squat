import XCTest
@testable import Core

final class GameTests: XCTestCase {
    private func made(_ stage: Game.Stage, reps: [Int]? = nil, paces: [Double]? = nil) -> Workout {
        let start = Date(timeIntervalSince1970: 1_800_000_000), counts = reps ?? stage.monsters.map(\.reps)
        return Workout(id: UUID(), start: start, end: start + 100, duration: 100,
                       sets: counts.enumerated().map { .init(reps: $1, pace: paces?[$0] ?? 3, heartRate: nil) },
                       hearts: [], zones: HeartZones(age: 40), plan: stage.plan(Settings()), isComplete: true)
    }

    func testStages() {
        XCTAssertEqual(Game.stages.count, 25)
        XCTAssertEqual(Game.stages.map(\.id), Array(0..<25))
        for stage in Game.stages {
            XCTAssertEqual(stage.isBoss, stage.id % 5 == 4)
            XCTAssertEqual(Game.stage(stage.plan(Settings())), stage)
            // 워치에는 보통 개수 운동으로 보인다.
            XCTAssertTrue(stage.plan(Settings()).hasSets)
            XCTAssertFalse(stage.plan(Settings()).isTimed)
        }
        XCTAssertEqual(Game.stages.map(\.reps), Game.stages.map(\.reps).sorted())
        XCTAssertEqual([Game.stages[0].reps, Game.stages[24].reps], [10, 100])
    }

    /// 상대의 체력만큼 하면 쓰러지고, 마지막 상대를 이기면 끝난다.
    func testFight() {
        let stage = Game.stages[0]
        var now = Date(timeIntervalSince1970: 0), flow = WorkoutFlow(plan: stage.plan(Settings()), now: now)
        now += 3
        XCTAssertEqual(flow.tick(now), .setStarted)
        for i in 1...5 {
            now += 3
            XCTAssertEqual(flow.rep(now), i < 5 ? .counted(i) : .setFinished)
        }
        now += stage.rest
        XCTAssertEqual(flow.tick(now), .setStarted)
        for i in 1...5 {
            now += 3
            XCTAssertEqual(flow.rep(now), i < 5 ? .counted(i) : .workoutFinished)
        }
        XCTAssertEqual(flow.workout().map(Game.stars), [true, true, true])
    }

    func testStarsAndXP() {
        let stage = Game.stages[0], boss = Game.stages[4]
        XCTAssertEqual(Game.stars(made(stage)), [true, true, true])
        XCTAssertEqual(Game.stars(made(stage, paces: [3, 4.5])), [true, false, false])
        XCTAssertEqual(Game.stars(made(stage, paces: [4.5, 5])), [true, false, true])
        XCTAssertEqual(Game.stars(made(stage, reps: [5, 4])), [false, false, false])
        XCTAssertEqual(Game.xp(made(stage)), 100 + 50 + 60)
        XCTAssertEqual(Game.xp(made(stage, reps: [5, 4])), 90)
        XCTAssertEqual(Game.xp(made(boss)), 240 + 50 + 60 + 150)
    }

    func testLevel() {
        XCTAssertEqual([0, 99, 100, 249, 250].map { Level(xp: $0).number }, [1, 1, 2, 2, 3])
        XCTAssertEqual(Level(xp: 175).part, 0.5)
        XCTAssertEqual(Level(xp: 175).left, 75)
        XCTAssertEqual(Level(xp: 9_999_999).number, 99)
        XCTAssertNil(Level(xp: 9_999_999).left)
    }

    func testUnlocking() {
        let none = Records([], now: Date())
        XCTAssertEqual([none.isOpen(0), none.isOpen(1)], [true, false])
        XCTAssertEqual(none.nextStage, 0)
        let one = Records([made(Game.stages[0])], now: Date())
        XCTAssertEqual([one.isOpen(1), one.isOpen(2)], [true, false])
        XCTAssertEqual(one.nextStage, 1)
        XCTAssertTrue(one.medals.contains { $0.name == "첫 승리" && $0.isEarned })
        let all = Records(Game.stages.map { made($0) }, now: Date())
        XCTAssertEqual(all.nextStage, 24)
        XCTAssertEqual(all.medals.suffix(7).filter(\.isEarned).count, 7)
    }
}
