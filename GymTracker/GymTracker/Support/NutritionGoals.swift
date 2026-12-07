import Foundation

/// Tagesziele aus Körperdaten (Mifflin-St-Jeor + Aktivitätsfaktor + Ziel).
struct NutritionGoals: Equatable {
    var calories: Int
    var protein: Int
    var carbs: Int
    var fat: Int
    var waterMl: Int

    /// Grundumsatz nach Mifflin-St Jeor in kcal.
    static func basalMetabolicRate(weightKg: Double, heightCm: Double, age: Int, sex: Sex) -> Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        switch sex {
        case .male: return base + 5
        case .female: return base - 161
        case .unspecified: return base - 78
        }
    }

    static func calculate(weightKg: Double, heightCm: Double, age: Int, sex: Sex,
                          activity: ActivityLevel, goal: FitnessGoal) -> NutritionGoals {
        let bmr = basalMetabolicRate(weightKg: weightKg, heightCm: heightCm, age: age, sex: sex)
        let maintenance = bmr * activity.factor
        let adjustment: Double
        let proteinPerKg: Double
        switch goal {
        case .muscleGain:
            adjustment = 300
            proteinPerKg = 1.8
        case .fatLoss:
            adjustment = -500
            proteinPerKg = 2.2
        case .recomposition:
            adjustment = -150
            proteinPerKg = 2.0
        }
        let minimum: Double = sex == .female ? 1200 : 1500
        let calories = max(minimum, maintenance + adjustment)
        let protein = proteinPerKg * weightKg
        let fat = max(0.8 * weightKg, calories * 0.25 / 9)
        let carbs = max(50, (calories - protein * 4 - fat * 9) / 4)
        return NutritionGoals(
            calories: roundTo(calories, step: 50),
            protein: roundTo(protein, step: 5),
            carbs: roundTo(carbs, step: 5),
            fat: roundTo(fat, step: 5),
            waterMl: roundTo(35 * weightKg, step: 250)
        )
    }

    private static func roundTo(_ value: Double, step: Double) -> Int {
        Int((value / step).rounded() * step)
    }

    /// Alter in vollen Jahren.
    static func age(birthDate: Date, now: Date, calendar: Calendar = .gym) -> Int {
        calendar.dateComponents([.year], from: birthDate, to: now).year ?? 0
    }
}

extension UserProfile {
    /// Berechnet Ziele, sobald Größe, Geburtsdatum und ein Gewicht vorhanden sind.
    func suggestedGoals(weightKg: Double?, now: Date) -> NutritionGoals? {
        guard let weightKg, let heightCm, let birthDate else { return nil }
        return NutritionGoals.calculate(
            weightKg: weightKg,
            heightCm: heightCm,
            age: NutritionGoals.age(birthDate: birthDate, now: now),
            sex: sex,
            activity: activity,
            goal: goal
        )
    }

    func apply(_ goals: NutritionGoals) {
        calorieGoal = goals.calories
        proteinGoal = goals.protein
        carbsGoal = goals.carbs
        fatGoal = goals.fat
        waterGoalMl = goals.waterMl
    }
}
