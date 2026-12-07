import Foundation

/// How long "Keep Screen On" keeps the display awake.
enum KeepScreenOnDuration: CaseIterable {
    case oneHour, twoHours, fourHours, restOfToday

    var title: String {
        switch self {
        case .oneHour: return String(localized: "1 Hour")
        case .twoHours: return String(localized: "2 Hours")
        case .fourHours: return String(localized: "4 Hours")
        case .restOfToday: return String(localized: "Rest of Today")
        }
    }

    /// When the override ends. "Rest of today" is the next local midnight, so it
    /// stays right on 23- and 25-hour DST days.
    func endDate(from now: Date, calendar: Calendar) -> Date {
        switch self {
        case .oneHour: return now.addingTimeInterval(3600)
        case .twoHours: return now.addingTimeInterval(2 * 3600)
        case .fourHours: return now.addingTimeInterval(4 * 3600)
        case .restOfToday:
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        }
    }
}
