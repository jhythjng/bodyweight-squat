import XCTest
@testable import Core

final class JourneyTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 0)
    private func at(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds) }
    private let course = Journey.Course(course: 1, level: 2, name: "설악산", goals: [2, 1, 1], rests: [30, 120])

    private var plan: Plan { Journey.ski.plan(course, Settings())! }

    func testPlanKeepsCourseAndRests() throws {
        let plan = plan
        XCTAssertEqual(Journey.ski.course(plan), 1)
        XCTAssertEqual(Journey.of(plan), .ski)
        XCTAssertNil(Journey.run.course(plan), "다른 게임의 기록과 섞이지 않는다")
        XCTAssertEqual(try JSONDecoder().decode(Plan.self, from: JSONEncoder().encode(plan)), plan)
        XCTAssertNil(Journey.ski.plan(Journey.Course(course: 1, level: 2, name: "", goals: [2, 1], rests: []), Settings()))
        XCTAssertNil(Journey.of(Game.stages[0].plan(Settings())))
    }

    func testEachRestHasItsOwnLengthAndCanGrow() {
        let plan = plan
        var flow = WorkoutFlow(plan: plan, now: zero)
        _ = flow.tick(at(3)); _ = flow.rep(at(5)); _ = flow.rep(at(7))
        XCTAssertEqual(flow.phase, .resting(until: at(37)))
        let more = Command(plan: plan.id, set: 1, action: .extendRest(15))
        _ = flow.apply(more, at(10))
        XCTAssertEqual(flow.phase, .resting(until: at(52)))
        _ = flow.tick(at(52))
        _ = flow.apply(more, at(53))
        XCTAssertTrue(flow.isActive, "늦게 닿은 명령은 운동을 바꾸지 않는다")
        _ = flow.rep(at(55))
        XCTAssertEqual(flow.phase, .resting(until: at(175)))
        _ = flow.apply(more, at(60))
        XCTAssertEqual(flow.phase, .resting(until: at(175)), "앞 휴식에 누른 버튼")
        _ = flow.tick(at(175)); _ = flow.rep(at(180))
        let workout = flow.workout()
        XCTAssertEqual(workout?.passes, true)
        XCTAssertEqual(workout.map { Records([$0], now: at(200)).courses(.ski) }, [1])
    }

    func testPlansSavedBeforeStillOpen() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"개수 운동","goals":[{"free":{}}],"rest":60,"age":40,"theme":"sky"}"#
        let plan = try JSONDecoder().decode(Plan.self, from: Data(old.utf8))
        XCTAssertEqual(plan.rest(after: 1), 60)
    }

    func testNextCourseAndLastPaceComeFromFinishedRuns() throws {
        func workout(_ index: Int, _ day: Double, pace: Double, reps: Int = 20) throws -> Workout {
            let plan = try XCTUnwrap(Journey.run.plan(.init(course: index, level: 0, name: "", goals: [20], rests: []), Settings()))
            return Workout(id: UUID(), start: at(day * 86_400), end: at(day * 86_400 + 60), duration: 60,
                           sets: [.init(reps: reps, pace: pace)], hearts: [], zones: HeartZones(age: 40), plan: plan)
        }
        let done = try [workout(0, 2, pace: 2.5), workout(0, 1, pace: 3), workout(0, 3, pace: 9, reps: 5), workout(1, 1, pace: 4, reps: 3)]
        XCTAssertEqual(Journey.run.lastPace(0, done), 2.5)
        XCTAssertNil(Journey.run.lastPace(1, done), "끝까지 하지 않은 기록과는 겨루지 않는다")
        let records = Records(done, now: at(4 * 86_400))
        XCTAssertEqual(records.nextCourse(.run), 1)
        XCTAssertEqual(records.nextCourse(.ski), 0)
        XCTAssertEqual(Journey.run.names.count, Journey.run.reps.count)
    }
}
