import XCTest
@testable import JiggleX

@MainActor
final class KeepScreenOnControllerTests: XCTestCase {
    private var defaults: UserDefaults!
    private var persistence: PersistenceManager!
    private var idle: FakeIdleMonitor!
    private var nudger: FakeNudger!
    private var screenWaker: FakeNudger!
    private var clock: FakeClock!
    private var napPreventer: FakeNapPreventer!
    private var eventLog: FakeEventLog!

    private let weekday = date(2026, 10, 21, 10)  // Wednesday 10:00, in hours
    private let saturday = date(2026, 12, 5, 13)  // outside hours

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: UUID().uuidString)!
        persistence = PersistenceManager(defaults: defaults)
        idle = FakeIdleMonitor()
        nudger = FakeNudger()
        screenWaker = FakeNudger()
        clock = FakeClock(saturday)
        napPreventer = FakeNapPreventer()
        eventLog = FakeEventLog()
    }

    private func makeController() -> ActivityController {
        let controller = ActivityController(persistence: persistence, idleMonitor: idle, nudger: nudger,
                                            screenWaker: screenWaker, clock: clock, napPreventer: napPreventer,
                                            eventLog: eventLog, calendar: newYorkCalendar)
        controller.refresh()
        return controller
    }

    func testStartDeclaresImmediately() {
        let controller = makeController()
        let end = clock.current + 3600
        controller.keepScreenOn(until: end)
        XCTAssertEqual(screenWaker.nudges, 1)
        XCTAssertEqual(controller.keepScreenOnUntil, end)
        XCTAssertEqual(persistence.keepScreenOnUntil, end)
    }

    func testDeclaresEveryTickOutsideHoursRegardlessOfIdle() {
        let controller = makeController()
        controller.keepScreenOn(until: clock.current + 3600)
        idle.idle = 0
        for _ in 0..<3 {
            clock.current += 15
            controller.tick()
        }
        XCTAssertEqual(screenWaker.nudges, 4)
        XCTAssertEqual(nudger.nudges, 0)
        XCTAssertEqual(controller.state, .outsideHours)
    }

    func testExpiresAndReleases() {
        let controller = makeController()
        controller.keepScreenOn(until: clock.current + 3600)
        clock.current += 3600
        controller.tick()
        XCTAssertNil(controller.keepScreenOnUntil)
        XCTAssertNil(persistence.keepScreenOnUntil)
        XCTAssertEqual(screenWaker.releases, 1)
        XCTAssertEqual(screenWaker.nudges, 1)
        XCTAssertTrue(eventLog.lines.contains("[Activity] Keep Screen On ended (expired)"))
    }

    func testExpiredKeepScreenOnReadsAsNil() {
        persistence.keepScreenOnUntil = clock.current - 60
        let controller = makeController()
        XCTAssertNil(controller.keepScreenOnUntil)
        controller.tick()
        XCTAssertEqual(screenWaker.nudges, 0)
        XCTAssertNil(persistence.keepScreenOnUntil)
    }

    func testStopReleasesAndClears() {
        let controller = makeController()
        controller.keepScreenOn(until: clock.current + 3600)
        controller.stopKeepingScreenOn()
        XCTAssertNil(controller.keepScreenOnUntil)
        XCTAssertNil(persistence.keepScreenOnUntil)
        XCTAssertEqual(screenWaker.releases, 1)
        XCTAssertTrue(eventLog.lines.contains("[Activity] Keep Screen On stopped"))
    }

    func testPauseDoesNotStopScreenOn() {
        clock.current = weekday
        let controller = makeController()
        controller.keepScreenOn(until: clock.current + 3600)
        controller.pause()
        clock.current += 15
        controller.tick()
        XCTAssertEqual(screenWaker.nudges, 2)
        XCTAssertEqual(screenWaker.releases, 0)
        XCTAssertEqual(nudger.releases, 1)
    }

    func testHoldsNapPreventionWhileScreenOnOutsideHours() {
        let controller = makeController()
        XCTAssertFalse(napPreventer.isHeld)
        controller.keepScreenOn(until: clock.current + 3600)
        XCTAssertTrue(napPreventer.isHeld)
        clock.current += 3600
        controller.tick()
        XCTAssertFalse(napPreventer.isHeld)
    }

    func testNapPreventionStaysHeldWhenActiveAndScreenOnEnds() {
        clock.current = weekday
        let controller = makeController()
        controller.keepScreenOn(until: clock.current + 3600)
        controller.stopKeepingScreenOn()
        XCTAssertTrue(napPreventer.isHeld)
    }

    func testRelaunchHoldsNapPreventionWhenScreenOnPersisted() {
        persistence.keepScreenOnUntil = clock.current + 3600
        let controller = makeController()
        XCTAssertTrue(napPreventer.isHeld)
        controller.tick()
        XCTAssertEqual(screenWaker.nudges, 1)
    }

    func testNotifiesOnStartStopAndExpiry() {
        let controller = makeController()
        var changes = 0
        controller.onKeepScreenOnChange = { changes += 1 }
        controller.keepScreenOn(until: clock.current + 3600)
        XCTAssertEqual(changes, 1)
        controller.stopKeepingScreenOn()
        XCTAssertEqual(changes, 2)
        controller.keepScreenOn(until: clock.current + 60)
        clock.current += 60
        controller.tick()
        XCTAssertEqual(changes, 4)
    }

    func testLogsStart() {
        let controller = makeController()
        let end = clock.current + 3600
        controller.keepScreenOn(until: end)
        XCTAssertTrue(eventLog.lines.contains("[Activity] Keep Screen On until \(ISO8601DateFormatter().string(from: end))"))
    }
}
