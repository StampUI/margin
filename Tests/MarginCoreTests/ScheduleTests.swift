import XCTest
@testable import MarginCore

final class ScheduleTests: XCTestCase {
    func testClosedPanelStaysUnderTheWakeupBudget() {
        let perSecond = Schedule.wakeups(panelOpen: false, userIdle: false)
        XCTAssertLessThan(perSecond, 0.1, "Timer wakeups per second with the panel closed and the user at the Mac")
    }

    func testNoToolLaunchesMoreOftenThanEveryFiveMinutesWhileAway() {
        // Away means no input for two minutes, a locked screen or sleeping displays; all three set `userIdle`.
        let shortest = Schedule.shortestSpawnInterval(panelOpen: false, userIdle: true) ?? .infinity
        XCTAssertGreaterThanOrEqual(shortest, 300)
        for job in Schedule.jobs where job.spawnsProcess {
            XCTAssertGreaterThanOrEqual(job.idleInterval ?? .infinity, 300, job.name)
        }
    }

    func testAwayCostsLessThanPresent() {
        XCTAssertLessThan(Schedule.wakeups(userIdle: true), Schedule.wakeups(userIdle: false))
    }

    func testJobsAreUniqueAndSane() {
        XCTAssertEqual(Set(Schedule.jobs.map(\.name)).count, Schedule.jobs.count)
        for job in Schedule.jobs {
            XCTAssertGreaterThan(job.interval, 0, job.name)
            if let idle = job.idleInterval { XCTAssertGreaterThan(idle, 0, job.name) }
        }
        XCTAssertFalse(Schedule.accessibilitySetup.runsWhenClosed)
        XCTAssertTrue(Schedule.sessions.runsWhenUserIdle)
        XCTAssertFalse(Schedule.usage.runsWhenUserIdle)
    }

    func testBudgetArithmetic() {
        let jobs = [Job("a", every: 10), Job("b", every: 20, whenIdle: 400, spawns: true), Job("c", every: 1, whenClosed: false)]
        XCTAssertEqual(Schedule.wakeups(userIdle: false, jobs: jobs), 0.15, accuracy: 1e-9)
        XCTAssertEqual(Schedule.wakeups(panelOpen: true, userIdle: false, jobs: jobs), 1.15, accuracy: 1e-9)
        XCTAssertEqual(Schedule.wakeups(userIdle: true, jobs: jobs), 1.0 / 400, accuracy: 1e-9)
        XCTAssertEqual(Schedule.shortestSpawnInterval(userIdle: false, jobs: jobs), 20)
        XCTAssertEqual(Schedule.shortestSpawnInterval(userIdle: true, jobs: jobs), 400)
    }

    @MainActor
    func testRepeaterFollowsItsJob() {
        let repeater = Repeater(Schedule.sessions) {}
        XCTAssertEqual(repeater.currentInterval, 30)
        repeater.userIdle = true
        XCTAssertEqual(repeater.currentInterval, 300)
        let usage = Repeater(Schedule.usage) {}
        usage.userIdle = true
        XCTAssertNil(usage.currentInterval)
        repeater.start(); XCTAssertTrue(repeater.isRunning)
        repeater.stop(); XCTAssertFalse(repeater.isRunning)
    }
}
