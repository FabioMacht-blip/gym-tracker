import Foundation

// MARK: - Eingabedaten (ohne SwiftData, damit alles testbar bleibt)

/// Kompakte Sicht auf ein abgeschlossenes Training.
struct WorkoutRecord {
    var start: Date
    var end: Date
    var volume: Double
    var sets: Int
    var records: Int
    var muscleSets: [Muscle: Double]
    /// Erledigte Sätze je Übungsname.
    var exerciseSets: [String: Int]

    var minutes: Double { max(end.timeIntervalSince(start), 0) / 60 }
}

extension WorkoutRecord {
    init(_ session: WorkoutSession) {
        let done = session.completedSets
        var perExercise: [String: Int] = [:]
        for set in done {
            perExercise[set.exercise?.name ?? "Übung", default: 0] += 1
        }
        self.init(
            start: session.startDate,
            end: session.endDate ?? session.startDate,
            volume: session.volume,
            sets: done.count,
            records: done.filter(\.isPersonalRecord).count,
            muscleSets: MuscleStats.sets(in: [session]),
            exerciseSets: perExercise
        )
    }
}

/// Ernährung eines Tages.
struct DayNutrition {
    var day: Date
    var kcal: Double
    var protein: Double
    var waterMl: Int
    var carbs: Double = 0
    var fat: Double = 0
}

struct MotivationInput {
    var now: Date
    var records: [WorkoutRecord]
    var weeklyGoal: Int
    var calorieGoal: Double = 2600
    var proteinGoal: Double = 150
    var waterGoalMl: Int = 3000
    var nutrition: [DayNutrition] = []
    var calendar: Calendar = .gym

    init(now: Date, records: [WorkoutRecord], weeklyGoal: Int, calorieGoal: Double = 2600, proteinGoal: Double = 150,
         waterGoalMl: Int = 3000, nutrition: [DayNutrition] = [], calendar: Calendar = .gym) {
        self.now = now
        self.records = records.filter { $0.start <= now }.sorted { $0.start < $1.start }
        self.weeklyGoal = min(max(weeklyGoal, 1), 7)
        self.calorieGoal = calorieGoal
        self.proteinGoal = proteinGoal
        self.waterGoalMl = waterGoalMl
        self.nutrition = nutrition.sorted { $0.day < $1.day }
        self.calendar = calendar
    }
}

// MARK: - Wochen-Serie mit Joker (wie die „Streak-Freeze“ bei Duolingo)

struct StreakWeek: Identifiable {
    enum State { case achieved, joker, missed, current }
    let start: Date
    let workouts: Int
    let state: State
    /// Serienlänge nach dieser Woche.
    let streakAfter: Int
    /// Zeitpunkt, an dem das Wochenziel erreicht wurde.
    let achievedAt: Date?
    var id: Date { start }
}

struct StreakStatus {
    var current: Int
    var best: Int
    var jokers: Int
    var goal: Int
    var weeks: [StreakWeek]
    var thisWeekWorkouts: Int
    var daysLeftThisWeek: Int

    static let maxJokers = 2
    static let weeksPerJoker = 4

    var thisWeekAchieved: Bool { thisWeekWorkouts >= goal }
    var remainingThisWeek: Int { max(goal - thisWeekWorkouts, 0) }
    /// Serie läuft, Wochenziel noch offen.
    var isAtRisk: Bool { current > 0 && !thisWeekAchieved }

    var headline: String {
        if current == 0 { return thisWeekAchieved ? "Serie gestartet!" : "Starte deine Serie" }
        return current == 1 ? "1 Woche in Folge" : "\(current) Wochen in Folge"
    }

    var detail: String {
        if thisWeekAchieved { return "Wochenziel erreicht – die Serie wächst." }
        let trainings = remainingThisWeek == 1 ? "1 Training" : "\(remainingThisWeek) Trainings"
        let days = daysLeftThisWeek == 1 ? "heute" : "in \(daysLeftThisWeek) Tagen"
        if current == 0 { return "Schaffe \(trainings) \(days) für eine neue Serie." }
        if jokers > 0 && remainingThisWeek > daysLeftThisWeek {
            return "Knapp – zur Not rettet ein Joker deine Serie."
        }
        return "Noch \(trainings) \(days), dann hält deine Serie."
    }
}

enum StreakEngine {
    static func status(_ input: MotivationInput) -> StreakStatus {
        let calendar = input.calendar
        let goal = input.weeklyGoal
        let currentWeek = calendar.startOfWeek(for: input.now)
        let daysLeft = 8 - calendar.isoWeekday(of: input.now)

        guard let first = input.records.first else {
            return StreakStatus(current: 0, best: 0, jokers: 1, goal: goal, weeks: [], thisWeekWorkouts: 0, daysLeftThisWeek: daysLeft)
        }

        var weekStart = calendar.startOfWeek(for: first.start)
        var streak = 0
        var best = 0
        var jokers = 1
        var inRow = 0
        var weeks: [StreakWeek] = []
        var index = 0
        let records = input.records

        while weekStart <= currentWeek {
            guard let next = calendar.date(byAdding: .day, value: 7, to: weekStart) else { break }
            var inWeek: [WorkoutRecord] = []
            while index < records.count && records[index].start < next {
                if records[index].start >= weekStart { inWeek.append(records[index]) }
                index += 1
            }
            let achievedAt = inWeek.count >= goal ? inWeek[goal - 1].end : nil

            if weekStart == currentWeek {
                let after = achievedAt != nil ? streak + 1 : streak
                weeks.append(StreakWeek(start: weekStart, workouts: inWeek.count, state: .current, streakAfter: after, achievedAt: achievedAt))
                best = max(best, after)
                return StreakStatus(current: after, best: best, jokers: jokers, goal: goal, weeks: weeks,
                                    thisWeekWorkouts: inWeek.count, daysLeftThisWeek: daysLeft)
            }

            let state: StreakWeek.State
            if achievedAt != nil {
                streak += 1
                inRow += 1
                state = .achieved
                if inRow % StreakStatus.weeksPerJoker == 0 && jokers < StreakStatus.maxJokers { jokers += 1 }
            } else if streak > 0 && jokers > 0 {
                jokers -= 1
                inRow = 0
                state = .joker
            } else {
                streak = 0
                inRow = 0
                state = .missed
            }
            best = max(best, streak)
            weeks.append(StreakWeek(start: weekStart, workouts: inWeek.count, state: state, streakAfter: streak, achievedAt: achievedAt))
            weekStart = next
        }
        return StreakStatus(current: streak, best: best, jokers: jokers, goal: goal, weeks: weeks, thisWeekWorkouts: 0, daysLeftThisWeek: daysLeft)
    }
}

// MARK: - Monats-Challenge (wie die persönliche Monats-Challenge der Apple Watch)

struct MonthlyChallenge {
    enum Kind: String { case workouts, volume, sets }
    let monthStart: Date
    let kind: Kind
    let target: Double
    let progress: Double
    let completedAt: Date?

    var isCompleted: Bool { completedAt != nil }
    var fraction: Double { target > 0 ? min(progress / target, 1) : 0 }

    var monthName: String { monthStart.formatted(.dateTime.month(.wide).locale(Fmt.locale)) }
    var title: String { "\(monthName)-Challenge" }

    var goalText: String {
        switch kind {
        case .workouts: "Schaffe \(Int(target)) Trainings im \(monthName)."
        case .volume: "Bewege \(Fmt.volume(target)) im \(monthName)."
        case .sets: "Schaffe \(Int(target)) Sätze im \(monthName)."
        }
    }

    var progressText: String {
        switch kind {
        case .workouts: "\(Int(progress)) / \(Int(target)) Trainings"
        case .volume: "\(Fmt.volume(progress)) / \(Fmt.volume(target))"
        case .sets: "\(Int(progress)) / \(Int(target)) Sätze"
        }
    }

    var symbol: String {
        switch kind {
        case .workouts: "calendar.badge.checkmark"
        case .volume: "scalemass.fill"
        case .sets: "square.stack.3d.up.fill"
        }
    }
}

enum ChallengeEngine {
    /// Ziel aus den drei Vormonaten (+10 %), damit es fordernd, aber machbar ist. Wechselt monatlich die Art.
    static func challenge(for date: Date, input: MotivationInput) -> MonthlyChallenge {
        let calendar = input.calendar
        let monthStart = calendar.dateInterval(of: .month, for: date)?.start ?? date
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
        let month = calendar.component(.month, from: monthStart)

        let previousMonths: [[WorkoutRecord]] = (1...3).compactMap { offset in
            guard let start = calendar.date(byAdding: .month, value: -offset, to: monthStart),
                  let end = calendar.date(byAdding: .month, value: 1, to: start) else { return nil }
            let inMonth = input.records.filter { $0.start >= start && $0.start < end }
            return inMonth.isEmpty ? nil : inMonth
        }

        let kinds: [MonthlyChallenge.Kind] = [.workouts, .volume, .sets]
        var kind = kinds[month % 3]
        if previousMonths.isEmpty { kind = .workouts }

        func metric(_ records: [WorkoutRecord]) -> Double {
            switch kind {
            case .workouts: Double(records.count)
            case .volume: records.reduce(0) { $0 + $1.volume }
            case .sets: Double(records.reduce(0) { $0 + $1.sets })
            }
        }

        let target: Double
        if previousMonths.isEmpty {
            target = Double(input.weeklyGoal * 4)
        } else {
            let average = previousMonths.map(metric).reduce(0, +) / Double(previousMonths.count)
            let days = Double(calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30)
            switch kind {
            case .workouts: target = min(max((average * 1.1).rounded(.up), 4), days - 2)
            case .volume: target = max((average * 1.1 / 1000).rounded(.up) * 1000, 1000)
            case .sets: target = max((average * 1.1 / 10).rounded(.up) * 10, 20)
            }
        }

        var progress = 0.0
        var completedAt: Date?
        for record in input.records where record.start >= monthStart && record.start < monthEnd {
            progress += metric([record])
            if completedAt == nil && progress >= target { completedAt = record.end }
        }
        return MonthlyChallenge(monthStart: monthStart, kind: kind, target: target, progress: progress, completedAt: completedAt)
    }
}

// MARK: - Trends (90 Tage gegenüber 365 Tagen, wie „Trends“ in Apple Fitness)

struct Trend: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let recent: Double
    let baseline: Double
    let format: (Double) -> String

    var isUp: Bool { recent >= baseline * 0.97 }
    var recentText: String { format(recent) }
    var baselineText: String { format(baseline) }
}

enum TrendEngine {
    static let minimumDays = 28

    static func trends(_ input: MotivationInput) -> [Trend] {
        guard let first = input.records.first else { return [] }
        let calendar = input.calendar
        let daysOfData = calendar.dateComponents([.day], from: first.start, to: input.now).day ?? 0
        guard daysOfData >= minimumDays else { return [] }

        // Nur ganze Wochen vergleichen – die laufende Woche würde den Schnitt verfälschen.
        let end = calendar.startOfWeek(for: input.now)
        let firstWeek = calendar.startOfWeek(for: first.start)
        func window(_ weeks: Int) -> (records: [WorkoutRecord], weeks: Double, start: Date) {
            let start = max(calendar.date(byAdding: .weekOfYear, value: -weeks, to: end) ?? end, firstWeek)
            let span = max(Double(calendar.dateComponents([.day], from: start, to: end).day ?? 7) / 7, 1)
            return (input.records.filter { $0.start >= start && $0.start < end }, span, start)
        }
        let short = window(13)
        let long = window(52)

        func perWeek(_ w: (records: [WorkoutRecord], weeks: Double, start: Date), _ value: (WorkoutRecord) -> Double) -> Double {
            w.records.reduce(0) { $0 + value($1) } / w.weeks
        }
        func perWorkout(_ w: (records: [WorkoutRecord], weeks: Double, start: Date), _ value: (WorkoutRecord) -> Double) -> Double {
            w.records.isEmpty ? 0 : w.records.reduce(0) { $0 + value($1) } / Double(w.records.count)
        }

        var result = [
            Trend(id: "workouts", title: "Trainings pro Woche", symbol: "figure.strengthtraining.traditional",
                  recent: perWeek(short) { _ in 1 }, baseline: perWeek(long) { _ in 1 },
                  format: { Fmt.number($0, digits: 1) }),
            Trend(id: "volume", title: "Volumen pro Woche", symbol: "scalemass.fill",
                  recent: perWeek(short, \.volume), baseline: perWeek(long, \.volume),
                  format: { Fmt.volume($0) }),
            Trend(id: "sets", title: "Sätze pro Training", symbol: "square.stack.3d.up.fill",
                  recent: perWorkout(short) { Double($0.sets) }, baseline: perWorkout(long) { Double($0.sets) },
                  format: { Fmt.number($0, digits: 0) }),
            Trend(id: "minutes", title: "Minuten pro Training", symbol: "stopwatch.fill",
                  recent: perWorkout(short, \.minutes), baseline: perWorkout(long, \.minutes),
                  format: { "\(Fmt.number($0, digits: 0)) min" })
        ]

        let loggedDays = input.nutrition.filter { $0.protein > 0 }
        let recentDays = loggedDays.filter { $0.day >= short.start }
        let longDays = loggedDays.filter { $0.day >= long.start }
        if recentDays.count >= 7 {
            let recentProtein = recentDays.reduce(0) { $0 + $1.protein } / Double(recentDays.count)
            let longProtein = longDays.reduce(0) { $0 + $1.protein } / Double(max(longDays.count, 1))
            result.append(Trend(id: "protein", title: "Protein pro Tag", symbol: "fork.knife",
                                recent: recentProtein, baseline: longProtein, format: { "\(Fmt.number($0)) g" }))
        }
        return result
    }
}

// MARK: - Monatsrückblick (wie „Wrapped“ / „Year in Sport“)

struct MonthRecap: Identifiable {
    let monthStart: Date
    let workouts: Int
    let minutes: Double
    let volume: Double
    let sets: Int
    let records: Int
    let favoriteExercise: (name: String, sets: Int)?
    let topMuscle: Muscle?
    let favoriteWeekday: Int?
    let previousWorkouts: Int
    let activeDays: Int

    var id: Date { monthStart }
    var monthName: String { monthStart.formatted(.dateTime.month(.wide).locale(Fmt.locale)) }
    var monthYear: String { monthStart.formatted(.dateTime.month(.wide).year().locale(Fmt.locale)) }

    var comparisonText: String? {
        guard previousWorkouts > 0 else { return nil }
        let change = Double(workouts - previousWorkouts) / Double(previousWorkouts)
        if abs(change) < 0.05 { return "Genauso fleißig wie im Vormonat." }
        let percent = Fmt.number(abs(change) * 100)
        return change > 0 ? "\(percent) % mehr Trainings als im Vormonat." : "\(percent) % weniger Trainings als im Vormonat."
    }
}

enum RecapEngine {
    static func recap(for date: Date, input: MotivationInput) -> MonthRecap? {
        let calendar = input.calendar
        guard let interval = calendar.dateInterval(of: .month, for: date) else { return nil }
        let inMonth = input.records.filter { interval.contains($0.start) }
        guard !inMonth.isEmpty else { return nil }

        let previousStart = calendar.date(byAdding: .month, value: -1, to: interval.start) ?? interval.start
        let previous = input.records.filter { $0.start >= previousStart && $0.start < interval.start }

        var exercises: [String: Int] = [:]
        var muscles: [Muscle: Double] = [:]
        var weekdays: [Int: Int] = [:]
        for record in inMonth {
            for (name, sets) in record.exerciseSets { exercises[name, default: 0] += sets }
            for (muscle, sets) in record.muscleSets { muscles[muscle, default: 0] += sets }
            weekdays[calendar.isoWeekday(of: record.start), default: 0] += 1
        }
        let favorite = exercises.max { ($0.value, $1.key) < ($1.value, $0.key) }
        let days = Set(inMonth.map { calendar.startOfDay(for: $0.start) })

        return MonthRecap(
            monthStart: interval.start,
            workouts: inMonth.count,
            minutes: inMonth.reduce(0) { $0 + $1.minutes },
            volume: inMonth.reduce(0) { $0 + $1.volume },
            sets: inMonth.reduce(0) { $0 + $1.sets },
            records: inMonth.reduce(0) { $0 + $1.records },
            favoriteExercise: favorite.map { (name: $0.key, sets: $0.value) },
            topMuscle: muscles.max { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }?.key,
            favoriteWeekday: weekdays.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key,
            previousWorkouts: previous.count,
            activeDays: days.count
        )
    }

    /// Alle Monate mit Trainings, neueste zuerst (ohne den laufenden Monat).
    static func availableMonths(_ input: MotivationInput) -> [Date] {
        let calendar = input.calendar
        let current = calendar.dateInterval(of: .month, for: input.now)?.start ?? input.now
        let months = Set(input.records.compactMap { calendar.dateInterval(of: .month, for: $0.start)?.start })
        return months.filter { $0 < current }.sorted(by: >)
    }
}

/// Anschauliche Vergleiche für bewegtes Gewicht.
enum VolumeComparison {
    private static let objects: [(kg: Double, singular: String, plural: String)] = [
        (150_000, "Blauwal", "Blauwale"),
        (6_000, "Elefant", "Elefanten"),
        (1_200, "Kleinwagen", "Kleinwagen"),
        (450, "Eisbär", "Eisbären"),
        (80, "Mensch", "Menschen")
    ]

    static func text(for kg: Double) -> String? {
        guard kg >= 80 else { return nil }
        for object in objects where kg >= object.kg {
            let count = kg / object.kg
            let rounded = count >= 10 ? Fmt.number(count) : Fmt.number(count, digits: count.rounded() == count ? 0 : 1)
            return "So viel wie \(rounded) \(count < 1.05 ? object.singular : object.plural)"
        }
        return nil
    }
}
