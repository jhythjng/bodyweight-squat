import XCTest
@testable import Core

final class SkiTests: XCTestCase {
    private let zero = Date(timeIntervalSince1970: 0)
    private func at(_ seconds: Double) -> Date { zero.addingTimeInterval(seconds) }
    private let course = Ski.Course(course: 1, level: 2, name: "설악산", goals: [2, 1, 1], rests: [30, 120])

    func testPlanKeepsMountainAndRests() throws {
        let plan = course.plan(Settings())
        XCTAssertEqual(Ski.mountain(plan), 1)
        XCTAssertEqual(try JSONDecoder().decode(Plan.self, from: JSONEncoder().encode(plan)), plan)
        XCTAssertTrue(course.isValid)
        XCTAssertFalse(Ski.Course(course: 1, level: 2, name: "", goals: [2, 1], rests: []).isValid)
        XCTAssertNil(Ski.mountain(Game.stages[0].plan(Settings())))
    }

    func testEachRestHasItsOwnLengthAndCanGrow() {
        let plan = course.plan(Settings())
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
        XCTAssertEqual(workout.map { Records([$0], now: at(200)).mountains }, [1])
    }

    func testPlansSavedBeforeStillOpen() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"개수 운동","goals":[{"free":{}}],"rest":60,"age":40,"theme":"sky"}"#
        let plan = try JSONDecoder().decode(Plan.self, from: Data(old.utf8))
        XCTAssertEqual(plan.rest(after: 1), 60)
    }
}
