import Foundation

/// Reine Berechnungen für das Dashboard – ohne SwiftUI, damit testbar.
struct TodayViewModel {
    let now: Date
    let profile: UserProfile?
    let activePlan: WorkoutPlan?
    let sessions: [WorkoutSession]
    let meals: [MealEntry]
    let water: [WaterEntry]
    let xpTotal: Int
    let weekStreak: Int
    var calendar: Calendar = .gym

    var greeting: String {
        let hour = calendar.component(.hour, from: now)
        let base: String
        switch hour {
        case 5..<11: base = "Guten Morgen"
        case 11..<17: base = "Hallo"
        case 17..<22: base = "Guten Abend"
        default: base = "Gute Nacht"
        }
        let name = profile?.name.trimmingCharacters(in: .whitespaces) ?? ""
        return name.isEmpty ? base : "\(base), \(name)"
    }

    var dateLine: String { Fmt.weekdayDayMonth(now) }

    var displayName: String {
        let name = profile?.name.trimmingCharacters(in: .whitespaces) ?? ""
        return name.isEmpty ? "Athlet" : name
    }

    var todayWeekday: Int { calendar.isoWeekday(of: now) }

    /// Heute dran: fester Wochentag oder – bei flexiblen Tagen – der nächste in der Reihe.
    var todayPick: (day: PlanDay, isFlexible: Bool)? {
        activePlan.flatMap { PlanSchedule.pick(plan: $0, sessions: sessions, now: now, calendar: calendar) }
    }

    var todayPlanDay: PlanDay? { todayPick?.day }

    var hasTrainedToday: Bool {
        sessions.contains { $0.endDate != nil && calendar.isDate($0.startDate, inSameDayAs: now) }
    }

    // MARK: Ernährung heute

    private var todaysMeals: [MealEntry] { meals.filter { calendar.isDate($0.date, inSameDayAs: now) } }

    var caloriesToday: Double { todaysMeals.reduce(0) { $0 + $1.kcal } }
    var proteinToday: Double { todaysMeals.reduce(0) { $0 + $1.protein } }
    var waterTodayMl: Int {
        water.filter { calendar.isDate($0.date, inSameDayAs: now) }.reduce(0) { $0 + $1.milliliters }
    }

    // MARK: Woche

    var weekDays: [WeekDay] {
        calendar.daysOfWeek(containing: now).map { date in
            let isToday = calendar.isDate(date, inSameDayAs: now)
            let trained = sessions.contains { $0.endDate != nil && calendar.isDate($0.startDate, inSameDayAs: date) }
            let planned = activePlan?.day(forWeekday: calendar.isoWeekday(of: date)) != nil
            let isPast = date < calendar.startOfDay(for: now)
            let state: DayState
            if trained {
                state = .done
            } else if planned {
                state = isPast ? .missed : .planned
            } else {
                state = .rest
            }
            return WeekDay(date: date, state: state, isToday: isToday)
        }
    }

    var workoutsThisWeek: Int { weekDays.filter { $0.state == .done }.count }

    // MARK: Monat & Wochenverlauf

    /// Monatsname, z. B. „Dezember“.
    var monthName: String { now.formatted(.dateTime.month(.wide).locale(Fmt.locale)) }

    var workoutsThisMonth: Int {
        sessions.filter { calendar.isDate($0.startDate, equalTo: now, toGranularity: .month) && $0.startDate <= now }.count
    }

    /// Trainings pro Woche, älteste zuerst; die letzte Zahl ist die laufende Woche.
    func weeklyWorkoutCounts(weeks: Int = 6) -> [Int] {
        let currentStart = calendar.startOfWeek(for: now)
        return (0..<weeks).reversed().map { offset in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
            return sessions.filter { $0.startDate >= start && $0.startDate < end && $0.startDate <= now }.count
        }
    }

    /// Kalenderwochen-Nummern passend zu `weeklyWorkoutCounts`.
    func weekNumbers(weeks: Int = 6) -> [Int] {
        let currentStart = calendar.startOfWeek(for: now)
        return (0..<weeks).reversed().map { offset in
            let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart) ?? currentStart
            return calendar.component(.weekOfYear, from: start)
        }
    }

    /// Durchschnitt der abgeschlossenen Wochen (ohne die laufende).
    func averagePerWeek(weeks: Int = 6) -> Double {
        let finished = weeklyWorkoutCounts(weeks: weeks).dropLast()
        guard !finished.isEmpty else { return 0 }
        return Double(finished.reduce(0, +)) / Double(finished.count)
    }

    // MARK: Heutige Muskeln

    /// Leuchtstärke für die Körperfigur: primäre Muskeln voll, sekundäre gedimmt.
    var todayMuscleIntensity: [Muscle: Double] {
        var map: [Muscle: Double] = [:]
        for planned in todayPlanDay?.sortedExercises ?? [] {
            for muscle in planned.exercise?.secondaryMuscles ?? [] where map[muscle] == nil {
                map[muscle] = 0.45
            }
            for muscle in planned.exercise?.primaryMuscles ?? [] {
                map[muscle] = 1
            }
        }
        return map
    }

    // MARK: Level & Motivation

    var level: Int { Leveling.level(forXP: xpTotal) }
    var levelProgress: Double { Leveling.progress(forXP: xpTotal) }

    /// Rotierende Motivationskarte: nächster Meilenstein, der fast erreicht ist.
    var nextMilestoneText: String {
        let total = sessions.count
        guard let next = WorkoutMilestones.next(after: total) else {
            return "Über 500 Trainings – du bist eine Legende."
        }
        let missing = next - total
        let label = next == 1 ? "„Erstes Training“" : "„\(next) Trainings“"
        return missing == 1 ? "Noch 1 Training bis \(label)" : "Noch \(missing) Trainings bis \(label)"
    }

    var weeklyGoalText: String {
        let goal = profile?.weeklyWorkoutGoal ?? 4
        let done = workoutsThisWeek
        if done >= goal { return "Wochenziel erreicht – stark!" }
        return "\(done) von \(goal) geschafft"
    }
}
