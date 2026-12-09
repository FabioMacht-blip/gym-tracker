import Foundation

/// Welcher Trainingstag eines Plans heute dran ist.
///
/// - Tage mit Wochentagen erscheinen an diesen Wochentagen (wie bisher).
/// - Tage ohne Wochentage sind „flexibel“: Sie kommen reihum dran – nach dem zuletzt trainierten Tag der nächste.
///   So lässt sich ein eigener Plan an beliebigen Tagen wiederholen.
enum PlanSchedule {
    struct DayInfo: Equatable {
        var name: String
        var weekdays: [Int]
    }

    enum Pick: Equatable {
        /// Tag mit festem Wochentag (heute).
        case scheduled(Int)
        /// Nächster flexibler Tag.
        case next(Int)
        /// Ruhetag (nur feste Tage, heute keiner).
        case rest
    }

    /// - Parameters:
    ///   - days: Tage in Plan-Reihenfolge.
    ///   - weekday: heutiger ISO-Wochentag (1 = Montag).
    ///   - recentSessionNames: Namen der letzten abgeschlossenen Trainings, neueste zuerst.
    ///   - trainedTodayName: Name des heute schon absolvierten Trainings (dann bleibt dieser Tag stehen).
    static func pick(days: [DayInfo], weekday: Int, recentSessionNames: [String], trainedTodayName: String? = nil) -> Pick {
        if let index = days.firstIndex(where: { $0.weekdays.contains(weekday) }) {
            return .scheduled(index)
        }
        let flexible = days.indices.filter { days[$0].weekdays.isEmpty }
        guard !flexible.isEmpty else { return .rest }
        if let trainedTodayName, let index = flexible.first(where: { days[$0].name == trainedTodayName }) {
            return .next(index)
        }
        guard let lastName = recentSessionNames.first(where: { name in flexible.contains { days[$0].name == name } }),
              let position = flexible.firstIndex(where: { days[$0].name == lastName }) else {
            return .next(flexible[0])
        }
        return .next(flexible[(position + 1) % flexible.count])
    }

    static func pick(plan: WorkoutPlan, sessions: [WorkoutSession], now: Date, calendar: Calendar = .gym) -> (day: PlanDay, isFlexible: Bool)? {
        let days = plan.sortedDays
        let finished = sessions.filter { $0.endDate != nil }.sorted { $0.startDate > $1.startDate }
        let today = finished.first { calendar.isDate($0.startDate, inSameDayAs: now) }?.planDayName
        let result = pick(days: days.map { DayInfo(name: $0.name, weekdays: $0.weekdays) },
                          weekday: calendar.isoWeekday(of: now),
                          recentSessionNames: finished.prefix(30).map(\.planDayName),
                          trainedTodayName: today)
        switch result {
        case .scheduled(let index): return (days[index], false)
        case .next(let index): return (days[index], true)
        case .rest: return nil
        }
    }
}
