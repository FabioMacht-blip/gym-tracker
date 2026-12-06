import Foundation

extension Calendar {
    /// Deutscher Kalender: Woche beginnt am Montag.
    static let gym: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }()

    /// Wochentag im ISO-Format: 1 = Montag … 7 = Sonntag.
    func isoWeekday(of date: Date) -> Int {
        (component(.weekday, from: date) + 5) % 7 + 1
    }

    func startOfWeek(for date: Date) -> Date {
        let components = dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return self.date(from: components) ?? startOfDay(for: date)
    }

    /// Die 7 Tage (Mo–So) der Woche, in der `date` liegt.
    func daysOfWeek(containing date: Date) -> [Date] {
        let start = startOfWeek(for: date)
        return (0..<7).compactMap { self.date(byAdding: .day, value: $0, to: start) }
    }
}

enum Weekday {
    static let shortNames = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
    static let longNames = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]

    static func shortName(_ isoWeekday: Int) -> String {
        shortNames[(isoWeekday - 1).clamped(to: 0...6)]
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
