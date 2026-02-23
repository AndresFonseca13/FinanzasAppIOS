import Foundation

struct DateHelper {
    static let shared = DateHelper()

    private let calendar = Calendar.current

    func startOfDay(_ date: Date = .now) -> Date {
        calendar.startOfDay(for: date)
    }

    func startOfWeek(_ date: Date = .now) -> Date {
        var components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        components.weekday = 2 // Monday
        return calendar.date(from: components) ?? date
    }

    func startOfMonth(_ date: Date = .now) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: components) ?? date
    }

    func endOfMonth(_ date: Date = .now) -> Date {
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date)),
              let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) else {
            return date
        }
        return end
    }

    func monthsAgo(_ months: Int, from date: Date = .now) -> Date {
        calendar.date(byAdding: .month, value: -months, to: date) ?? date
    }

    func daysInRange(from start: Date, to end: Date) -> Int {
        let components = calendar.dateComponents([.day], from: start, to: end)
        return max((components.day ?? 0) + 1, 1)
    }

    func weeksInRange(from start: Date, to end: Date) -> Int {
        let days = daysInRange(from: start, to: end)
        return max(days / 7, 1)
    }

    static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CO")
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CO")
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    static let shortMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CO")
        f.dateFormat = "MMM"
        return f
    }()

    static let dayMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CO")
        f.dateFormat = "d MMM"
        return f
    }()
}
