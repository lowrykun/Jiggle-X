import XCTest
@testable import JiggleX

final class KeepScreenOnTests: XCTestCase {
    func testFixedDurations() {
        let now = date(2026, 12, 5, 13, 40)
        XCTAssertEqual(KeepScreenOnDuration.oneHour.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 14, 40))
        XCTAssertEqual(KeepScreenOnDuration.twoHours.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 15, 40))
        XCTAssertEqual(KeepScreenOnDuration.fourHours.endDate(from: now, calendar: newYorkCalendar), date(2026, 12, 5, 17, 40))
    }

    func testRestOfTodayEndsAtNextMidnight() {
        XCTAssertEqual(KeepScreenOnDuration.restOfToday.endDate(from: date(2026, 12, 5, 13, 40), calendar: newYorkCalendar),
                       date(2026, 12, 6, 0))
    }

    func testRestOfTodayEndsAtNextMidnightOnDSTDay() { // 2026-11-01 is 25 h long in New York
        XCTAssertEqual(KeepScreenOnDuration.restOfToday.endDate(from: date(2026, 11, 1, 0, 30), calendar: newYorkCalendar),
                       date(2026, 11, 2, 0))
    }

    func testTitles() {
        XCTAssertEqual(KeepScreenOnDuration.allCases.map(\.title), ["1 Hour", "2 Hours", "4 Hours", "Rest of Today"])
    }
}
