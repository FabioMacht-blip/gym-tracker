import Foundation

/// Alles Motivations-Relevante auf einmal berechnet (Serie, Abzeichen, Challenge) – für Heute, Fortschritt, Zusammenfassung.
struct MotivationSnapshot {
    let input: MotivationInput
    let streak: StreakStatus
    let badges: [Badge]
    let challenge: MonthlyChallenge

    init(input: MotivationInput) {
        let status = StreakEngine.status(input)
        self.input = input
        self.streak = status
        self.badges = BadgeEngine.evaluate(input, streak: status)
        self.challenge = ChallengeEngine.challenge(for: input.now, input: input)
    }

    init(now: Date, sessions: [WorkoutSession], profile: UserProfile?, meals: [MealEntry], water: [WaterEntry], calendar: Calendar = .gym) {
        let records = sessions.filter { $0.endDate != nil }.map { WorkoutRecord($0) }
        self.init(input: MotivationInput(
            now: now,
            records: records,
            weeklyGoal: profile?.weeklyWorkoutGoal ?? 4,
            calorieGoal: Double(profile?.calorieGoal ?? 2600),
            proteinGoal: Double(profile?.proteinGoal ?? 150),
            waterGoalMl: profile?.waterGoalMl ?? 3000,
            nutrition: Self.days(meals: meals, water: water, now: now, calendar: calendar),
            calendar: calendar
        ))
    }

    var earned: [Badge] { badges.filter(\.isEarned).sorted { ($0.earnedAt ?? .distantPast) > ($1.earnedAt ?? .distantPast) } }
    var badgeXP: Int { earned.count * Badge.xp }

    /// Erreichte, aber noch nicht gefeierte Abzeichen.
    func unseen(_ seen: Set<String>) -> [Badge] { earned.filter { !seen.contains($0.id) } }

    /// Abzeichen, die seit `date` erreicht wurden (für die Trainings-Zusammenfassung).
    func earned(since date: Date) -> [Badge] { earned.filter { ($0.earnedAt ?? .distantPast) >= date } }

    /// Tageswerte der Ernährung (heute zählt erst, wenn der Tag vorbei ist – sonst würde eine Serie zu früh brechen).
    static func days(meals: [MealEntry], water: [WaterEntry], now: Date, calendar: Calendar, includeToday: Bool = false) -> [DayNutrition] {
        var byDay: [Date: DayNutrition] = [:]
        let today = calendar.startOfDay(for: now)
        for meal in meals {
            let day = calendar.startOfDay(for: meal.date)
            guard day < today || (includeToday && day == today) else { continue }
            var entry = byDay[day] ?? DayNutrition(day: day, kcal: 0, protein: 0, waterMl: 0)
            entry.kcal += meal.kcal
            entry.protein += meal.protein
            entry.carbs += meal.carbs
            entry.fat += meal.fat
            byDay[day] = entry
        }
        for drink in water {
            let day = calendar.startOfDay(for: drink.date)
            guard day < today || (includeToday && day == today) else { continue }
            var entry = byDay[day] ?? DayNutrition(day: day, kcal: 0, protein: 0, waterMl: 0)
            entry.waterMl += drink.milliliters
            byDay[day] = entry
        }
        return byDay.values.sorted { $0.day < $1.day }
    }
}
