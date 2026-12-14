import Foundation

/// Calendar helpers. Weeks start on Monday, like the web app.
enum Day {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = .current
        return c
    }()

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let longFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMMM d, yyyy"
        return f
    }()

    private static let shortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d, yyyy"
        return f
    }()

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEEE, MMM d"
        return f
    }()

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM"
        return f
    }()

    static func key(_ date: Date) -> String { keyFormatter.string(from: date) }
    static func date(fromKey key: String) -> Date? { keyFormatter.date(from: key) }
    static func long(_ date: Date) -> String { longFormatter.string(from: date) }
    static func short(_ date: Date) -> String { shortFormatter.string(from: date) }
    static func monthDay(_ date: Date) -> String { monthDayFormatter.string(from: date) }
    static func weekday(_ date: Date) -> String { weekdayFormatter.string(from: date) }
    static func monthAbbrev(_ date: Date) -> String { monthFormatter.string(from: date).uppercased() }

    static var today: Date { calendar.startOfDay(for: Date()) }
    static var currentYear: Int { calendar.component(.year, from: Date()) }

    static func year(of date: Date) -> Int { calendar.component(.year, from: date) }
    static func dayOfMonth(_ date: Date) -> Int { calendar.component(.day, from: date) }

    static func addDays(_ n: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: n, to: date) ?? date
    }

    static func startOfYear(_ year: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? Date()
    }

    static func endOfYear(_ year: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: 12, day: 31)) ?? Date()
    }

    static func weekStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
    }

    /// Every day of the year, Jan 1 ... Dec 31.
    static func daysInYear(_ year: Int) -> [Date] {
        var days: [Date] = []
        var d = startOfYear(year)
        let end = endOfYear(year)
        while d <= end {
            days.append(d)
            d = addDays(1, to: d)
        }
        return days
    }

    /// Columns of Monday...Sunday weeks covering the whole year
    /// (padding days from neighbouring years are included and hidden by the grid).
    static func gridWeeks(year: Int) -> [[Date]] {
        var weeks: [[Date]] = []
        var d = weekStart(startOfYear(year))
        let end = endOfYear(year)
        while d <= end {
            var week: [Date] = []
            for _ in 0..<7 {
                week.append(d)
                d = addDays(1, to: d)
            }
            weeks.append(week)
        }
        return weeks
    }
}
