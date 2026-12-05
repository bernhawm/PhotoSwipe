//
//  MonthKey.swift
//  PhotoSwipe2
//

import Foundation

/// A calendar month, used to browse and review photos one month at a time.
struct MonthKey: Hashable, Comparable, Identifiable, Codable, Sendable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init(date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1)
    }

    var id: String { String(format: "%04d-%02d", year, month) }

    static func < (lhs: MonthKey, rhs: MonthKey) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    /// From the first moment of the month up to (not including) the first moment of the next.
    func dateRange(calendar: Calendar = .current) -> Range<Date> {
        let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return start..<end
    }

    /// "June 2025" in the person's language.
    func title(calendar: Calendar = .current, locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return formatter.string(from: dateRange(calendar: calendar).lowerBound)
    }
}

enum DateRules {
    /// True when a photo was taken on today's month and day in an earlier year.
    static func isOnThisDay(_ date: Date, today: Date = Date(), calendar: Calendar = .current) -> Bool {
        let a = calendar.dateComponents([.year, .month, .day], from: date)
        let b = calendar.dateComponents([.year, .month, .day], from: today)
        guard let year = a.year, let todayYear = b.year else { return false }
        return a.month == b.month && a.day == b.day && year < todayYear
    }
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }
}
