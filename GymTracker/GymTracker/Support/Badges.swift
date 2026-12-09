import Foundation

/// Abzeichen – angelehnt an die „Auszeichnungen“ der Apple Watch: viele kleine Ziele, jedes mit eigener Medaille.
struct Badge: Identifiable, Hashable {
    enum Category: String, CaseIterable, Identifiable {
        case milestones, streaks, strength, habits, nutrition, challenges
        var id: String { rawValue }
        var title: String {
            switch self {
            case .milestones: "Meilensteine"
            case .streaks: "Serien"
            case .strength: "Kraft & Rekorde"
            case .habits: "Gewohnheiten"
            case .nutrition: "Ernährung"
            case .challenges: "Monats-Challenges"
            }
        }

        /// Bild aus dem Icon-Set für die Abzeichen-Galerie.
        var illustration: Illustration {
            switch self {
            case .milestones: .badgeKing
            case .streaks: .badgeCalendar
            case .strength: .badgeLifter
            case .habits: .badgeTarget
            case .nutrition: .badgeProtein
            case .challenges: .badgeLevelUp
            }
        }
    }

    /// Metall der Medaille.
    enum Finish: Int { case bronze, silver, gold, platinum, special }

    let id: String
    let title: String
    let detail: String
    let symbol: String
    /// Kurzer Text auf der Medaille, z. B. „100“.
    let label: String?
    let category: Category
    let finish: Finish
    let target: Double
    let value: Double
    let earnedAt: Date?

    var isEarned: Bool { earnedAt != nil }
    var progress: Double { target > 0 ? min(value / target, 1) : 0 }
    static let xp = 100

    static func == (lhs: Badge, rhs: Badge) -> Bool { lhs.id == rhs.id && lhs.earnedAt == rhs.earnedAt && lhs.value == rhs.value }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum BadgeEngine {
    private struct Step {
        let threshold: Double
        let finish: Badge.Finish
    }

    static func evaluate(_ input: MotivationInput, streak: StreakStatus) -> [Badge] {
        var badges: [Badge] = []
        let records = input.records
        let calendar = input.calendar

        // Laufende Summen über die Trainings in zeitlicher Reihenfolge.
        var countDates: [Date] = []
        var volumeRunning: [(date: Date, total: Double)] = []
        var recordRunning: [(date: Date, total: Int)] = []
        var volume = 0.0
        var prs = 0
        for record in records {
            countDates.append(record.end)
            volume += record.volume
            volumeRunning.append((record.end, volume))
            prs += record.records
            recordRunning.append((record.end, prs))
        }

        // Meilensteine: Anzahl Trainings
        let workoutSteps: [(Int, Badge.Finish)] = [(1, .bronze), (10, .bronze), (25, .silver), (50, .silver), (100, .gold), (250, .gold), (500, .platinum)]
        for (target, finish) in workoutSteps {
            badges.append(Badge(
                id: "workouts-\(target)",
                title: target == 1 ? "Erstes Training" : "\(target) Trainings",
                detail: target == 1 ? "Schließe dein erstes Training ab." : "Schließe \(target) Trainings ab.",
                symbol: "figure.strengthtraining.traditional", label: "\(target)", category: .milestones, finish: finish,
                target: Double(target), value: Double(records.count),
                earnedAt: records.count >= target ? countDates[target - 1] : nil
            ))
        }

        // Meilensteine: bewegtes Gewicht
        let volumeSteps: [(Double, Badge.Finish)] = [(10_000, .bronze), (50_000, .silver), (100_000, .silver), (250_000, .gold), (500_000, .gold), (1_000_000, .platinum)]
        for (target, finish) in volumeSteps {
            let tons = Int(target / 1000)
            badges.append(Badge(
                id: "volume-\(tons)",
                title: "\(tons.formatted(.number.locale(Fmt.locale))) Tonnen",
                detail: "Bewege insgesamt \(tons.formatted(.number.locale(Fmt.locale))) t (Gewicht × Wiederholungen).",
                symbol: "scalemass.fill", label: "\(tons)t", category: .milestones, finish: finish,
                target: target, value: volume,
                earnedAt: volumeRunning.first { $0.total >= target }?.date
            ))
        }

        // Serien
        let streakSteps: [(Int, Badge.Finish)] = [(2, .bronze), (4, .bronze), (8, .silver), (12, .silver), (26, .gold), (52, .platinum)]
        var bestSoFar = 0
        var streakReached: [Int: Date] = [:]
        for week in streak.weeks {
            if week.streakAfter > bestSoFar {
                bestSoFar = week.streakAfter
                for (target, _) in streakSteps where target <= bestSoFar && streakReached[target] == nil {
                    streakReached[target] = week.achievedAt ?? week.start
                }
            }
        }
        for (target, finish) in streakSteps {
            badges.append(Badge(
                id: "streak-\(target)",
                title: "\(target) Wochen am Stück",
                detail: "Erreiche \(target) Wochen in Folge dein Wochenziel (\(streak.goal) Trainings).",
                symbol: "flame.fill", label: "\(target)", category: .streaks, finish: finish,
                target: Double(target), value: Double(streak.best),
                earnedAt: streakReached[target]
            ))
        }
        let firstAchieved = streak.weeks.first { $0.achievedAt != nil }?.achievedAt
        badges.append(Badge(
            id: "perfect-week", title: "Perfekte Woche", detail: "Erreiche zum ersten Mal dein Wochenziel.",
            symbol: "checkmark.seal.fill", label: nil, category: .streaks, finish: .gold,
            target: Double(streak.goal), value: Double(min(streak.weeks.map(\.workouts).max() ?? 0, streak.goal)),
            earnedAt: firstAchieved
        ))
        let jokerWeek = streak.weeks.first { $0.state == .joker }
        badges.append(Badge(
            id: "joker", title: "Gerettet!", detail: "Ein Joker hat deine Serie in einer verpassten Woche gerettet.",
            symbol: "shield.lefthalf.filled", label: nil, category: .streaks, finish: .special,
            target: 1, value: jokerWeek == nil ? 0 : 1,
            earnedAt: jokerWeek.flatMap { calendar.date(byAdding: .day, value: 7, to: $0.start) }
        ))

        // Kraft & Rekorde
        let recordSteps: [(Int, Badge.Finish)] = [(1, .bronze), (10, .silver), (25, .gold), (100, .platinum)]
        for (target, finish) in recordSteps {
            badges.append(Badge(
                id: "records-\(target)",
                title: target == 1 ? "Erster Rekord" : "\(target) Rekorde",
                detail: target == 1 ? "Stelle einen persönlichen Rekord auf." : "Stelle \(target) persönliche Rekorde auf.",
                symbol: "trophy.fill", label: target == 1 ? nil : "\(target)", category: .strength, finish: finish,
                target: Double(target), value: Double(prs),
                earnedAt: recordRunning.first { $0.total >= target }?.date
            ))
        }
        let bestPRDay = records.map(\.records).max() ?? 0
        badges.append(Badge(
            id: "record-day", title: "Rekordtag", detail: "Stelle 3 Rekorde in einem einzigen Training auf.",
            symbol: "bolt.fill", label: "3×", category: .strength, finish: .gold,
            target: 3, value: Double(bestPRDay), earnedAt: records.first { $0.records >= 3 }?.end
        ))
        let heaviest = records.map(\.volume).max() ?? 0
        badges.append(Badge(
            id: "ton-day", title: "Tonnen-Tag", detail: "Bewege 10 t in einem Training.",
            symbol: "dumbbell.fill", label: "10t", category: .strength, finish: .silver,
            target: 10_000, value: heaviest, earnedAt: records.first { $0.volume >= 10_000 }?.end
        ))

        // Muskel-Level aus laufenden Satzsummen
        var muscleTotals: [Muscle: Double] = [:]
        var masterAt: Date?
        var allRounderAt: Date?
        var wholeBodyAt: Date?
        var weekMuscles: [Date: Set<Muscle>] = [:]
        for record in records {
            for (muscle, sets) in record.muscleSets { muscleTotals[muscle, default: 0] += sets }
            let levels = Muscle.allCases.map { MuscleStats.muscleLevel(totalSets: muscleTotals[$0] ?? 0) }
            if masterAt == nil && (levels.max() ?? 0) >= 10 { masterAt = record.end }
            if allRounderAt == nil && (levels.min() ?? 0) >= 5 { allRounderAt = record.end }
            let week = calendar.startOfWeek(for: record.start)
            weekMuscles[week, default: []].formUnion(record.muscleSets.filter { $0.value >= 1 }.keys)
            if wholeBodyAt == nil && weekMuscles[week]?.count == Muscle.allCases.count { wholeBodyAt = record.end }
        }
        let levels = Muscle.allCases.map { MuscleStats.muscleLevel(totalSets: muscleTotals[$0] ?? 0) }
        badges.append(Badge(
            id: "muscle-master", title: "Muskel-Meister", detail: "Bringe einen Muskel auf Level 10.",
            symbol: "figure.arms.open", label: "10", category: .strength, finish: .gold,
            target: 10, value: Double(levels.max() ?? 0), earnedAt: masterAt
        ))
        badges.append(Badge(
            id: "all-rounder", title: "Allrounder", detail: "Bringe alle 17 Muskelregionen auf Level 5.",
            symbol: "circle.hexagongrid.fill", label: "5", category: .strength, finish: .platinum,
            target: 5, value: Double(levels.min() ?? 0), earnedAt: allRounderAt
        ))
        let mostInWeek = weekMuscles.values.map(\.count).max() ?? 0
        badges.append(Badge(
            id: "whole-body", title: "Ganzkörper", detail: "Trainiere alle 17 Muskelregionen in einer Woche.",
            symbol: "figure.walk", label: "17", category: .strength, finish: .silver,
            target: Double(Muscle.allCases.count), value: Double(mostInWeek), earnedAt: wholeBodyAt
        ))

        // Gewohnheiten
        let early = records.filter { calendar.component(.hour, from: $0.start) < 8 }
        badges.append(Badge(
            id: "early-bird", title: "Frühaufsteher", detail: "Starte 5 Trainings vor 8 Uhr.",
            symbol: "sunrise.fill", label: nil, category: .habits, finish: .gold,
            target: 5, value: Double(early.count), earnedAt: early.count >= 5 ? early[4].end : nil
        ))
        let late = records.filter { calendar.component(.hour, from: $0.start) >= 20 }
        badges.append(Badge(
            id: "night-owl", title: "Nachteule", detail: "Starte 5 Trainings ab 20 Uhr.",
            symbol: "moon.stars.fill", label: nil, category: .habits, finish: .silver,
            target: 5, value: Double(late.count), earnedAt: late.count >= 5 ? late[4].end : nil
        ))
        var weekendAt: Date?
        for record in records where calendar.isoWeekday(of: record.start) == 7 {
            let saturday = calendar.date(byAdding: .day, value: -1, to: record.start) ?? record.start
            if records.contains(where: { calendar.isDate($0.start, inSameDayAs: saturday) }) {
                weekendAt = record.end
                break
            }
        }
        badges.append(Badge(
            id: "weekend", title: "Wochenendkrieger", detail: "Trainiere am Samstag und am Sonntag desselben Wochenendes.",
            symbol: "sun.max.fill", label: nil, category: .habits, finish: .bronze,
            target: 1, value: weekendAt == nil ? 0 : 1, earnedAt: weekendAt
        ))
        let longest = records.map(\.minutes).max() ?? 0
        badges.append(Badge(
            id: "marathon", title: "Marathon-Einheit", detail: "Trainiere 90 Minuten am Stück.",
            symbol: "stopwatch.fill", label: "90", category: .habits, finish: .silver,
            target: 90, value: longest, earnedAt: records.first { $0.minutes >= 90 }?.end
        ))
        var comebackAt: Date?
        for (index, record) in records.enumerated() where index > 0 {
            let gap = record.start.timeIntervalSince(records[index - 1].end) / 86_400
            if gap >= 21 { comebackAt = record.end; break }
        }
        badges.append(Badge(
            id: "comeback", title: "Comeback", detail: "Komm nach mindestens 3 Wochen Pause zurück ins Training.",
            symbol: "arrow.uturn.up", label: nil, category: .habits, finish: .special,
            target: 1, value: comebackAt == nil ? 0 : 1, earnedAt: comebackAt
        ))
        let anniversary = records.first.flatMap { first in
            records.first { $0.start.timeIntervalSince(first.start) >= 365 * 86_400 }?.end
        }
        let daysSinceFirst = records.first.map { input.now.timeIntervalSince($0.start) / 86_400 } ?? 0
        badges.append(Badge(
            id: "anniversary", title: "Jahrestag", detail: "Trainiere noch ein Jahr nach deinem ersten Training.",
            symbol: "birthday.cake.fill", label: "1", category: .habits, finish: .gold,
            target: 365, value: min(daysSinceFirst, 365), earnedAt: anniversary
        ))

        // Ernährung: Tage in Folge mit erreichtem Ziel
        func run(_ ok: (DayNutrition) -> Bool) -> (best: Int, reachedSevenAt: Date?) {
            var best = 0
            var current = 0
            var previousDay: Date?
            var reached: Date?
            for day in input.nutrition {
                let consecutive = previousDay.map { calendar.dateComponents([.day], from: $0, to: day.day).day == 1 } ?? false
                if ok(day) {
                    current = consecutive ? current + 1 : 1
                } else {
                    current = 0
                }
                previousDay = day.day
                best = max(best, current)
                if reached == nil && current >= 7 { reached = calendar.date(byAdding: .day, value: 1, to: day.day) }
            }
            return (best, reached)
        }
        let protein = run { $0.protein >= input.proteinGoal }
        badges.append(Badge(
            id: "protein-7", title: "Protein-Profi", detail: "Erreiche 7 Tage in Folge dein Protein-Ziel.",
            symbol: "fork.knife", label: "7", category: .nutrition, finish: .gold,
            target: 7, value: Double(protein.best), earnedAt: protein.reachedSevenAt
        ))
        let water = run { $0.waterMl >= input.waterGoalMl }
        badges.append(Badge(
            id: "water-7", title: "Wasser-Held", detail: "Trinke 7 Tage in Folge genug Wasser.",
            symbol: "drop.fill", label: "7", category: .nutrition, finish: .silver,
            target: 7, value: Double(water.best), earnedAt: water.reachedSevenAt
        ))
        let calories = run { $0.kcal > 0 && abs($0.kcal - input.calorieGoal) <= input.calorieGoal * 0.1 }
        badges.append(Badge(
            id: "calories-7", title: "Punktlandung", detail: "Liege 7 Tage in Folge höchstens 10 % neben deinem Kalorienziel.",
            symbol: "target", label: "7", category: .nutrition, finish: .silver,
            target: 7, value: Double(calories.best), earnedAt: calories.reachedSevenAt
        ))

        // Monats-Challenges: eine Medaille je geschafftem Monat
        let currentMonth = calendar.dateInterval(of: .month, for: input.now)?.start ?? input.now
        if let first = records.first, var month = calendar.dateInterval(of: .month, for: first.start)?.start {
            while month <= currentMonth {
                let challenge = ChallengeEngine.challenge(for: month, input: input)
                if let done = challenge.completedAt {
                    badges.append(Badge(
                        id: "challenge-\(Int(month.timeIntervalSince1970))",
                        title: month.formatted(.dateTime.month(.wide).year().locale(Fmt.locale)),
                        detail: challenge.goalText, symbol: challenge.symbol,
                        label: month.formatted(.dateTime.month(.abbreviated).locale(Fmt.locale)),
                        category: .challenges, finish: .special, target: challenge.target, value: challenge.progress,
                        earnedAt: done
                    ))
                }
                guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
                month = next
            }
        }
        return badges
    }

    /// Nicht erreichtes Abzeichen, das am nächsten dran ist (für „Fast geschafft“).
    static func closest(_ badges: [Badge]) -> Badge? {
        badges.filter { !$0.isEarned && $0.value > 0 && $0.category != .challenges }
            .max { $0.progress < $1.progress }
    }
}

/// Merkt sich, welche Abzeichen schon gefeiert wurden.
enum BadgeSeenStore {
    static let key = "seenBadges"

    static func seen(_ defaults: UserDefaults = .standard) -> Set<String> {
        Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
    }

    static func markSeen(_ ids: some Sequence<String>, defaults: UserDefaults = .standard) {
        let all = seen(defaults).union(ids)
        defaults.set(all.sorted().joined(separator: ","), forKey: key)
    }
}
