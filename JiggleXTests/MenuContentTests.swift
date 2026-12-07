import XCTest
@testable import JiggleX

final class MenuContentTests: XCTestCase {
    private let cal = newYorkCalendar

    func testStatusTitles() {
        XCTAssertEqual(MenuContent.statusTitle(.active, calendar: cal), "Active — keeping you available")
        XCTAssertEqual(MenuContent.statusTitle(.paused, calendar: cal), "Paused")
        XCTAssertEqual(MenuContent.statusTitle(.pausedUntil(date(2026, 10, 26, 8)), calendar: cal),
                       "Paused until Mon 8:00 AM")
        XCTAssertEqual(MenuContent.statusTitle(.outsideHours, calendar: cal), "Outside working hours")
    }

    func testScreenOnStatus() {
        XCTAssertEqual(MenuContent.screenOnStatus(until: date(2026, 12, 5, 15, 40), calendar: cal), "Screen on until 3:40 PM")
    }

    func testIconActiveWhenActiveOrKeepingScreenOn() {
        let end = date(2026, 12, 5, 15, 40)
        XCTAssertTrue(MenuContent.isIconActive(.active, keepScreenOnUntil: nil))
        XCTAssertFalse(MenuContent.isIconActive(.outsideHours, keepScreenOnUntil: nil))
        XCTAssertFalse(MenuContent.isIconActive(.paused, keepScreenOnUntil: nil))
        XCTAssertTrue(MenuContent.isIconActive(.outsideHours, keepScreenOnUntil: end))
        XCTAssertTrue(MenuContent.isIconActive(.paused, keepScreenOnUntil: end))
    }

    func testTooltipShowsScreenOnUnlessActive() {
        let end = date(2026, 12, 5, 15, 40)
        XCTAssertEqual(MenuContent.tooltip(.outsideHours, keepScreenOnUntil: end, calendar: cal), "Screen on until 3:40 PM")
        XCTAssertEqual(MenuContent.tooltip(.active, keepScreenOnUntil: end, calendar: cal), "Active — keeping you available")
        XCTAssertEqual(MenuContent.tooltip(.outsideHours, keepScreenOnUntil: nil, calendar: cal), "Outside working hours")
    }

    func testActions() {
        XCTAssertEqual(MenuContent.actions(for: .active), [.pause, .pauseUntilTomorrow])
        XCTAssertEqual(MenuContent.actions(for: .paused), [.resume])
        XCTAssertEqual(MenuContent.actions(for: .pausedUntil(date(2026, 10, 26, 8))), [.resume])
        XCTAssertEqual(MenuContent.actions(for: .outsideHours), [.pause])
    }
}

final class MenuPermissionTests: XCTestCase {
    func testPermissionWarningOnlyWhenMissing() {
        XCTAssertEqual(MenuContent.permissionWarning(hasAccess: false),
                       "⚠︎ Needs Accessibility permission — Open Settings…")
        XCTAssertNil(MenuContent.permissionWarning(hasAccess: true))
    }
}
