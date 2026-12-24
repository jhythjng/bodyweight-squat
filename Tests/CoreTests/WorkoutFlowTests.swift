import XCTest
@testable import Core

final class WorkoutFlowTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 1_800_000_000)
    private var settings = Settings()

    override func setUp() {
        settings = Settings()
        settings.reps = 3
        settings.sets = 2
        settings.rest = 30
    }

    private func at(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds) }

    func testWholeWorkout() throws {
        var flow = WorkoutFlow(settings: settings, now: zero)
        XCTAssertNil(flow.rep(at(1)), "준비 중에는 세지 않는다")
        XCTAssertNil(flow.tick(at(2.9)))
        XCTAssertEqual(flow.tick(at(3)), .setStarted)
        flow.heart(120, at(4))
        XCTAssertEqual(flow.rep(at(5)), .counted(1))
        XCTAssertNil(flow.lastPace)
        XCTAssertEqual(flow.rep(at(7)), .counted(2))
        XCTAssertEqual(flow.lastPace, 2)
        XCTAssertEqual(flow.rep(at(10)), .setFinished)
        XCTAssertEqual(flow.phase, .resting(until: at(40)))
        XCTAssertEqual(flow.setNumber, 1)
        XCTAssertNil(flow.rep(at(12)), "쉬는 동안에는 세지 않는다")
        flow.adjust(-1)
        XCTAssertEqual(flow.sets[0].reps, 2)
        XCTAssertNil(flow.tick(at(39)))
        XCTAssertEqual(flow.tick(at(40)), .setStarted)
        XCTAssertEqual(flow.setNumber, 2)
        XCTAssertEqual(flow.reps, 0)
        flow.heart(140, at(41))
        _ = flow.rep(at(42)); _ = flow.rep(at(43))
        XCTAssertEqual(flow.rep(at(44)), .workoutFinished)
        let workout = try XCTUnwrap(flow.workout(zones: HeartZones(age: 30)))
        XCTAssertEqual(workout.reps, 5)
        XCTAssertEqual(workout.duration, 44)
        XCTAssertEqual(workout.sets.map(\.pace), [2.5, 1])
        XCTAssertEqual(workout.sets.map(\.heartRate), [120, 140])
        XCTAssertEqual(workout.heartRate, 130)
    }

    func testPauseStopsCountingClockAndRest() {
        var flow = WorkoutFlow(settings: settings, now: zero)
        _ = flow.tick(at(3))
        _ = flow.rep(at(5))
        flow.pause(at(6))
        XCTAssertNil(flow.rep(at(8)))
        XCTAssertEqual(flow.elapsed(at(100)), 6)
        flow.resume(at(106))
        XCTAssertEqual(flow.elapsed(at(107)), 7)
        _ = flow.rep(at(108))
        XCTAssertNil(flow.lastPace, "멈춘 시간은 속도가 아니다")
        XCTAssertEqual(flow.rep(at(110)), .setFinished)
        flow.pause(at(120))
        XCTAssertNil(flow.tick(at(1000)))
        XCTAssertEqual(flow.remaining(at(1000)), 20)
        flow.resume(at(130))
        XCTAssertEqual(flow.phase, .resting(until: at(150)))
    }

    func testSkipRestAndStopEarly() throws {
        var flow = WorkoutFlow(settings: settings, now: zero)
        _ = flow.tick(at(3))
        for i in 0..<3 { _ = flow.rep(at(5 + Double(i))) }
        XCTAssertEqual(flow.skipRest(at(9)), .setStarted)
        _ = flow.rep(at(11))
        flow.stop(at(12))
        XCTAssertEqual(flow.phase, .finished)
        XCTAssertEqual(flow.elapsed(at(500)), 12)
        XCTAssertEqual(try XCTUnwrap(flow.workout(zones: HeartZones(age: nil))).sets.map(\.reps), [3, 1])
    }

    func testEmptyWorkoutIsNotKept() {
        var flow = WorkoutFlow(settings: settings, now: zero)
        _ = flow.tick(at(3))
        flow.stop(at(20))
        XCTAssertNil(flow.workout(zones: HeartZones(age: 30)))
    }

    func testZones() {
        let zones = HeartZones(age: 40)
        XCTAssertEqual(zones.starts, [108, 126, 144, 162])
        XCTAssertEqual([90, 108, 130, 150, 190].map(zones.index), [0, 1, 2, 3, 4])
        let hearts = [Workout.Heart(time: 0, rate: 100), .init(time: 5, rate: 130), .init(time: 60, rate: 150)]
        XCTAssertEqual(zones.times(hearts, until: 65), [5, 0, 15, 5, 0])
    }

    func testFormat() {
        XCTAssertEqual(Format.time(306), "5:06")
        XCTAssertEqual(Format.pace(nil), "–")
        XCTAssertEqual([1, 10, 20, 21, 35, 100].map(Format.spoken), ["하나", "열", "스물", "스물하나", "서른다섯", "100"])
    }

    func testStoreAndTodayCount() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try WorkoutStore(folder: folder)
        func make(_ reps: Int, _ start: Date) -> Workout {
            Workout(id: UUID(), start: start, end: start, duration: 60, sets: [.init(reps: reps, pace: 2.5, heartRate: nil)],
                    hearts: [], zones: HeartZones(age: 30))
        }
        let old = make(50, at(-90_000 * 2)), first = make(20, zero), second = make(30, at(60))
        for workout in [old, second, first] { try store.save(workout) }
        XCTAssertEqual(store.load(), [second, first, old])

        let watch = store.load()
        XCTAssertEqual(PhoneState.today(nil, watch: watch, now: at(100)), 50)
        // 폰이 first를 받아 19개로 고친 상태
        let state = PhoneState(settings: Settings(), day: zero, reps: 19, known: [first.id])
        XCTAssertEqual(PhoneState.today(state, watch: watch, now: at(100)), 49)
        XCTAssertEqual(PhoneState.today(state, watch: [], now: at(90_000 * 2)), 0)
        XCTAssertEqual(PhoneState(message: state.message), state)

        try store.delete(old.id)
        XCTAssertEqual(store.load().count, 2)
    }
}
