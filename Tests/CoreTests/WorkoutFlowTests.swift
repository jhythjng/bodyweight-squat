import XCTest
@testable import Core

final class WorkoutFlowTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 1_800_000_000)
    private let plan = Plan(title: "개수 운동", goals: [.reps(3), .reps(3)], rest: 30)

    private func at(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds) }

    func testWholeWorkout() throws {
        var flow = WorkoutFlow(plan: plan, now: zero)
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
        XCTAssertNil(flow.adjust(-1, at(13)))
        XCTAssertEqual(flow.sets[0].reps, 2)
        XCTAssertNil(flow.tick(at(39)))
        XCTAssertEqual(flow.tick(at(40)), .setStarted)
        XCTAssertEqual(flow.setNumber, 2)
        XCTAssertEqual(flow.reps, 0)
        flow.heart(140, at(41))
        _ = flow.rep(at(42)); _ = flow.rep(at(43))
        XCTAssertEqual(flow.rep(at(44)), .workoutFinished)
        let workout = try XCTUnwrap(flow.workout())
        XCTAssertEqual(workout.reps, 5)
        XCTAssertEqual(workout.duration, 44)
        XCTAssertEqual(workout.sets.map(\.pace), [2.5, 1])
        XCTAssertEqual(workout.sets.map(\.heartRate), [120, 140])
        XCTAssertEqual(workout.heartRate, 130)
    }

    func testCountdown() {
        var flow = WorkoutFlow(plan: Plan(title: "", goals: [.reps(5), .time(20), .time(4)], rest: 10), now: zero)
        XCTAssertEqual(flow.countdown(at(0)), .start(3))
        XCTAssertEqual(flow.countdown(at(2.5)), .start(1))
        _ = flow.tick(at(3))
        XCTAssertNil(flow.countdown(at(4)))
        _ = flow.rep(at(5)); XCTAssertNil(flow.countdown(at(5)))
        _ = flow.rep(at(6)); XCTAssertEqual(flow.countdown(at(6)), .reps(3))
        _ = flow.rep(at(7)); _ = flow.rep(at(8)); XCTAssertEqual(flow.countdown(at(8)), .reps(1))
        flow.pause(at(8.5)); XCTAssertNil(flow.countdown(at(9)), "멈춘 동안에는 세지 않는다")
        flow.resume(at(8.5))
        _ = flow.rep(at(9))
        XCTAssertNil(flow.countdown(at(15.9)))
        XCTAssertEqual(flow.countdown(at(16.1)), .start(3))
        _ = flow.tick(at(19))
        XCTAssertNil(flow.countdown(at(33.9)))
        XCTAssertEqual(flow.countdown(at(34)), .end(5))
        XCTAssertEqual(flow.countdown(at(38.5)), .end(1))
        _ = flow.tick(at(39)); _ = flow.tick(at(49))
        XCTAssertNil(flow.countdown(at(49)), "시작하자마자 세지 않는다")
        XCTAssertEqual(flow.countdown(at(50)), .end(3))
    }

    func testPauseStopsCountingClockAndRest() {
        var flow = WorkoutFlow(plan: plan, now: zero)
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
        var flow = WorkoutFlow(plan: plan, now: zero)
        _ = flow.tick(at(3))
        for i in 0..<3 { _ = flow.rep(at(5 + Double(i))) }
        XCTAssertEqual(flow.skipRest(at(9)), .setStarted)
        _ = flow.rep(at(11))
        flow.stop(at(12))
        XCTAssertEqual(flow.phase, .finished)
        XCTAssertEqual(flow.elapsed(at(500)), 12)
        XCTAssertEqual(try XCTUnwrap(flow.workout()).sets.map(\.reps), [3, 1])
    }

    func testEmptyWorkoutIsNotKept() {
        var flow = WorkoutFlow(plan: plan, now: zero)
        _ = flow.tick(at(3))
        flow.stop(at(20))
        XCTAssertNil(flow.workout())
    }

    func testTimedWorkout() throws {
        var flow = WorkoutFlow(plan: Plan(title: "인터벌", goals: [.time(20), .time(20)], rest: 10), now: zero)
        _ = flow.tick(at(3))
        for i in 0..<5 { XCTAssertEqual(flow.rep(at(4 + Double(i))), .counted(i + 1)) }
        XCTAssertEqual(flow.part(at(13)), 0.5)
        flow.pause(at(13))
        flow.resume(at(33))
        XCTAssertEqual(flow.remaining(at(33)), 10)
        XCTAssertEqual(flow.tick(at(43.05)), .setFinished)
        XCTAssertEqual(flow.phase, .resting(until: at(53)), "늦게 확인해도 휴식은 제때 끝난다")
        _ = flow.tick(at(53))
        XCTAssertEqual(flow.progress(at(63)), 0.75)
        XCTAssertEqual(flow.tick(at(73)), .workoutFinished)
        let workout = try XCTUnwrap(flow.workout())
        XCTAssertEqual(workout.sets.map(\.reps), [5, 0])
        XCTAssertTrue(workout.passes)
    }

    func testFreeWorkoutGoesOnUntilStopped() throws {
        var flow = WorkoutFlow(plan: Plan(title: "자유 운동", goals: [.free]), now: zero)
        _ = flow.tick(at(3))
        for i in 0..<150 { XCTAssertEqual(flow.rep(at(5 + Double(i))), .counted(i + 1)) }
        flow.stop(at(200))
        XCTAssertEqual(try XCTUnwrap(flow.workout()).reps, 150)
    }

    func testPlusFinishesTheSetAndMinusStopsAtZero() {
        var flow = WorkoutFlow(plan: plan, now: zero)
        _ = flow.tick(at(3))
        XCTAssertNil(flow.adjust(-1, at(4)))
        XCTAssertEqual(flow.reps, 0)
        _ = flow.adjust(1, at(5)); _ = flow.adjust(1, at(6))
        XCTAssertEqual(flow.adjust(1, at(7)), .setFinished)
    }

    func testPassingAStep() throws {
        var flow = WorkoutFlow(plan: plan, now: zero)
        _ = flow.tick(at(3))
        for i in 0..<3 { _ = flow.rep(at(5 + Double(i))) }
        _ = flow.skipRest(at(9))
        _ = flow.rep(at(11)); _ = flow.rep(at(12))
        flow.stop(at(13))
        var workout = try XCTUnwrap(flow.workout())
        XCTAssertFalse(workout.passes)
        workout.sets[1].reps = 3
        XCTAssertTrue(workout.passes, "개수를 바로잡으면 통과한다")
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

    func testStore() throws {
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

        try store.delete(old.id)
        XCTAssertEqual(store.load().count, 2)
    }
}
