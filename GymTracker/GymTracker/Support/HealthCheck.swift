import Foundation
import SwiftData

// MARK: - Gesundheits-Check
//
// Bewertet die eigenen Werte mit allgemeinen Richtwerten (WHO, ESC/ESH, Deutsche Hochdruckliga, ACE)
// und sagt in einfachen Worten, was gut ist und wo es sich lohnt, hinzuschauen.
// Keine Diagnose – nur Orientierung. Reine Logik, getestet in `HealthCheckTests`.

enum RatingStatus: Int, Comparable, CaseIterable {
    case attention = 0, ok = 1, good = 2

    static func < (lhs: RatingStatus, rhs: RatingStatus) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .good: "Gut"
        case .ok: "Okay"
        case .attention: "Hinweis"
        }
    }

    var icon: String {
        switch self {
        case .good: "checkmark.circle.fill"
        case .ok: "minus.circle.fill"
        case .attention: "exclamationmark.circle.fill"
        }
    }

    /// Punkte für den Gesamtwert (0–100).
    var points: Double {
        switch self {
        case .good: 100
        case .ok: 65
        case .attention: 30
        }
    }
}

enum HealthCategory: String, CaseIterable, Identifiable {
    case body, heart, everyday, nutrition, training
    var id: String { rawValue }
    var title: String {
        switch self {
        case .body: "Körper"
        case .heart: "Herz & Kreislauf"
        case .everyday: "Schlaf & Alltag (Apple Health)"
        case .nutrition: "Ernährung (letzte 14 Tage)"
        case .training: "Training"
        }
    }
    var icon: String {
        switch self {
        case .body: "figure.arms.open"
        case .heart: "heart.fill"
        case .everyday: "bed.double.fill"
        case .nutrition: "fork.knife"
        case .training: "dumbbell.fill"
        }
    }
}

struct HealthRating: Identifiable, Equatable {
    let id: String
    let category: HealthCategory
    let title: String
    /// Messwert, z. B. „24,7“ oder „128/82 mmHg“.
    let value: String
    let status: RatingStatus
    /// Einordnung in einem Satz, z. B. „Normalgewicht“.
    let verdict: String
    /// Was du tun kannst.
    let advice: String
    /// Richtwert, z. B. „Normal: 18,5–24,9 (WHO)“.
    let reference: String
}

struct HealthCheckInput: Equatable {
    var age: Int?
    var sex: Sex = .unspecified
    var heightCm: Double?
    var weightKg: Double?
    var bodyFatPercent: Double?
    var waistCm: Double?
    var systolic: Int?
    var diastolic: Int?
    var restingHeartRate: Int?
    var activity: ActivityLevel = .moderate
    var goal: FitnessGoal = .muscleGain
    /// Aktuelle Tagesziele aus dem Profil.
    var currentGoals: NutritionGoals?
    /// Ernährung der letzten 14 Tage (ohne heute).
    var nutrition: NutritionSummary?
    /// Ø Trainings pro Woche (letzte 4 Wochen) und das eigene Wochenziel.
    var workoutsPerWeek: Double?
    var weeklyWorkoutGoal: Int = 3
    /// Gewichtsveränderung in kg pro Woche (Trend der letzten 4 Wochen).
    var weightRatePerWeek: Double?
    /// Übungen ohne Fortschritt (`PlateauDetector`), nil ohne genug Trainings.
    var stalledExercises: Int?
    var decliningExercises: Int = 0
    /// Aus Apple Health (Kurzbefehl): Ø Schlaf (h) und Ø Schritte der letzten 7 Tage.
    var sleepHours: Double?
    var stepsPerDay: Double?
    var hasHealthData = false
}

struct HealthReport {
    var ratings: [HealthRating]
    /// Empfohlene Tagesziele für Alter, Größe, Gewicht, Geschlecht, Alltag und Ziel.
    var recommendedGoals: NutritionGoals?
    /// Was für einen vollständigen Check fehlt.
    var missing: [String]

    /// 0–100, nil ohne bewertbare Werte.
    var score: Int? {
        guard !ratings.isEmpty else { return nil }
        return Int((ratings.reduce(0) { $0 + $1.status.points } / Double(ratings.count)).rounded())
    }

    func count(_ status: RatingStatus) -> Int { ratings.filter { $0.status == status }.count }

    func items(in category: HealthCategory) -> [HealthRating] { ratings.filter { $0.category == category } }

    /// Die wichtigsten Hinweise zuerst.
    var topHints: [HealthRating] { ratings.filter { $0.status != .good }.sorted { $0.status < $1.status } }

    var scoreVerdict: String {
        guard let score else { return "Noch keine Werte" }
        switch score {
        case 85...: return "Stark – weiter so!"
        case 70..<85: return "Gut unterwegs"
        case 55..<70: return "Solide Basis, mit Luft nach oben"
        default: return "Hier lohnt es sich, dranzubleiben"
        }
    }
}

enum HealthCheck {
    static func evaluate(_ input: HealthCheckInput) -> HealthReport {
        var ratings: [HealthRating] = []
        var missing: [String] = []

        if let bmi = bmiRating(input) { ratings.append(bmi) } else { missing.append("Größe und Gewicht") }
        if let fat = bodyFatRating(input) { ratings.append(fat) }
        if let waist = waistRating(input) { ratings.append(waist) } else { missing.append("Bauchumfang") }
        if let trend = weightTrendRating(input) { ratings.append(trend) }
        if let pressure = bloodPressureRating(input) { ratings.append(pressure) } else { missing.append("Blutdruck") }
        if let pulse = restingPulseRating(input) { ratings.append(pulse) } else { missing.append("Ruhepuls") }
        if let sleep = sleepRating(input) { ratings.append(sleep) }
        if let steps = stepsRating(input) { ratings.append(steps) }
        if !input.hasHealthData { missing.append("Apple Health verbinden (Schlaf, Schritte)") }
        let nutrition = nutritionRatings(input)
        ratings.append(contentsOf: nutrition)
        if nutrition.isEmpty { missing.append("Essen an mind. 3 Tagen eintragen") }
        if let training = trainingRating(input) { ratings.append(training) }
        if let progress = progressRating(input) { ratings.append(progress) }

        return HealthReport(ratings: ratings, recommendedGoals: recommendedGoals(input), missing: missing)
    }

    // MARK: Ziele

    static func recommendedGoals(_ input: HealthCheckInput) -> NutritionGoals? {
        guard let age = input.age, let height = input.heightCm, let weight = input.weightKg else { return nil }
        return NutritionGoals.calculate(weightKg: weight, heightCm: height, age: age, sex: input.sex,
                                        activity: input.activity, goal: input.goal)
    }

    /// Weicht ein Ziel (Kalorien, Protein, Wasser) um mehr als 5 % von der Empfehlung ab?
    static func goalsDiffer(current: NutritionGoals, recommended: NutritionGoals) -> Bool {
        func differs(_ a: Int, _ b: Int) -> Bool { b > 0 && abs(Double(a - b)) / Double(b) > 0.05 }
        return differs(current.calories, recommended.calories)
            || differs(current.protein, recommended.protein)
            || differs(current.waterMl, recommended.waterMl)
    }

    // MARK: Körper

    static func bmi(weightKg: Double, heightCm: Double) -> Double {
        let meters = heightCm / 100
        return weightKg / (meters * meters)
    }

    static func bmiRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let weight = input.weightKg, let height = input.heightCm, height > 0 else { return nil }
        let value = bmi(weightKg: weight, heightCm: height)
        let status: RatingStatus
        let verdict: String
        var advice: String
        switch value {
        case ..<17:
            status = .attention; verdict = "Deutliches Untergewicht"
            advice = "Iss regelmäßig mehr, als du verbrauchst, und lass das ärztlich abklären."
        case 17..<18.5:
            status = .ok; verdict = "Leichtes Untergewicht"
            advice = "Ein kleiner Kalorienüberschuss mit viel Protein hilft beim Aufbau."
        case 18.5..<25:
            status = .good; verdict = "Normalgewicht"
            advice = "Passt. Halte dein Gewicht oder baue mit Training gezielt Muskeln auf."
        case 25..<30:
            status = .ok; verdict = "Leichtes Übergewicht"
            advice = "Ein moderates Defizit (ca. 300–500 kcal) bringt dich in den Normalbereich."
        default:
            status = .attention; verdict = "Adipositas"
            advice = "Ein langsames, stetiges Defizit und regelmäßige Bewegung senken das Risiko deutlich."
        }
        // Bei viel Muskelmasse überschätzt der BMI – mit niedrigem Körperfett ist das kein Problem.
        if value >= 25, let fat = input.bodyFatPercent, fat < bodyFatLimits(input.sex).healthyUpper {
            advice = "Dein Körperfett ist niedrig – der höhere BMI kommt von Muskeln. Kein Grund zur Sorge."
            return HealthRating(id: "bmi", category: .body, title: "BMI", value: Fmt.number(value, digits: 1),
                                status: .good, verdict: "\(verdict) laut BMI, aber muskulös", advice: advice,
                                reference: "Normal: 18,5–24,9 (WHO)")
        }
        return HealthRating(id: "bmi", category: .body, title: "BMI", value: Fmt.number(value, digits: 1),
                            status: status, verdict: verdict, advice: advice, reference: "Normal: 18,5–24,9 (WHO)")
    }

    /// Grenzen für Körperfett (ACE): darunter sehr niedrig, bis `healthyUpper` gut, bis `okUpper` durchschnittlich.
    static func bodyFatLimits(_ sex: Sex) -> (low: Double, healthyUpper: Double, okUpper: Double) {
        switch sex {
        case .male: (6, 18, 25)
        case .female: (14, 25, 32)
        case .unspecified: (10, 21, 28)
        }
    }

    static func bodyFatRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let fat = input.bodyFatPercent, fat > 0 else { return nil }
        let limits = bodyFatLimits(input.sex)
        let status: RatingStatus
        let verdict: String
        let advice: String
        switch fat {
        case ..<limits.low:
            status = .ok; verdict = "Sehr niedrig"
            advice = "Auf Dauer so niedrig kann Hormone und Energie belasten – nicht weiter senken."
        case limits.low..<limits.healthyUpper:
            status = .good; verdict = "Sportlich / fit"
            advice = "Top. Halte das mit genug Protein und Krafttraining."
        case limits.healthyUpper..<limits.okUpper:
            status = .ok; verdict = "Durchschnitt"
            advice = "Mit Krafttraining und leichtem Defizit wird es nach und nach weniger."
        default:
            status = .attention; verdict = "Erhöht"
            advice = "Ein leichtes Defizit plus Krafttraining senkt das Körperfett, ohne Muskeln zu verlieren."
        }
        return HealthRating(id: "bodyfat", category: .body, title: "Körperfett", value: "\(Fmt.number(fat, digits: 1)) %",
                            status: status, verdict: verdict, advice: advice,
                            reference: "Fit: \(Fmt.number(limits.low))–\(Fmt.number(limits.healthyUpper - 1)) % (ACE)")
    }

    static func waistRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let waist = input.waistCm, waist > 0, let height = input.heightCm, height > 0 else { return nil }
        let ratio = waist / height
        let status: RatingStatus
        let verdict: String
        let advice: String
        switch ratio {
        case ..<0.4:
            status = .ok; verdict = "Sehr schlank"
            advice = "Achte darauf, genug zu essen, besonders an Trainingstagen."
        case 0.4..<0.5:
            status = .good; verdict = "Gesunder Bauchumfang"
            advice = "Bauchfett ist im grünen Bereich."
        case 0.5..<0.6:
            status = .ok; verdict = "Etwas erhöht"
            advice = "Bauchfett ist das ungünstigste Fett – schon wenige Zentimeter weniger senken das Risiko."
        default:
            status = .attention; verdict = "Deutlich erhöht"
            advice = "Erhöhtes Risiko für Herz und Stoffwechsel. Defizit + Bewegung wirken hier am stärksten."
        }
        return HealthRating(id: "waist", category: .body, title: "Taille zu Größe", value: Fmt.number(ratio, digits: 2),
                            status: status, verdict: verdict, advice: advice,
                            reference: "Gut: unter 0,5 (Bauch \(Fmt.number(waist)) cm)")
    }

    static func weightTrendRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let rate = input.weightRatePerWeek, let weight = input.weightKg, weight > 0 else { return nil }
        let percent = rate / weight * 100
        let value = "\(rate >= 0 ? "+" : "−")\(Fmt.number(abs(rate), digits: 2)) kg/Woche"
        let status: RatingStatus
        let verdict: String
        let advice: String
        let reference: String
        switch input.goal {
        case .fatLoss:
            reference = "Ziel: 0,25–1 % weniger pro Woche"
            switch percent {
            case ..<(-1):
                status = .ok; verdict = "Du nimmst sehr schnell ab"
                advice = "Etwas mehr essen und viel Protein – so verlierst du Fett statt Muskeln."
            case -1...(-0.25):
                status = .good; verdict = "Ideales Abnehm-Tempo"
                advice = "Genau richtig. Einfach so weitermachen."
            case -0.25..<0:
                status = .ok; verdict = "Du nimmst langsam ab"
                advice = "Funktioniert, nur langsam. Ca. 200 kcal weniger am Tag beschleunigen es."
            default:
                status = .attention; verdict = "Dein Gewicht sinkt gerade nicht"
                advice = "Prüf deine Kalorien – vermutlich liegt das Defizit noch nicht vor."
            }
        case .muscleGain:
            reference = "Ziel: 0,1–0,5 % mehr pro Woche"
            switch percent {
            case ..<0:
                status = .attention; verdict = "Du nimmst ab statt zu"
                advice = "Für Muskelaufbau brauchst du einen kleinen Überschuss – iss ca. 300 kcal mehr."
            case 0..<0.1:
                status = .ok; verdict = "Kaum Zunahme"
                advice = "Etwas mehr essen (ca. 150–200 kcal), damit die Muskeln Baumaterial haben."
            case 0.1...0.5:
                status = .good; verdict = "Ideales Aufbau-Tempo"
                advice = "So baust du Muskeln mit wenig Fett auf."
            default:
                status = .ok; verdict = "Du nimmst schnell zu"
                advice = "Ein Teil davon ist Fett – etwas weniger essen reicht für den Aufbau."
            }
        case .recomposition:
            reference = "Ziel: Gewicht etwa stabil (±0,25 %)"
            if abs(percent) <= 0.25 {
                status = .good; verdict = "Gewicht stabil"
                advice = "Ideal zum Straffen: gleiches Gewicht, mehr Kraft."
            } else {
                status = .ok; verdict = percent > 0 ? "Gewicht steigt" : "Gewicht sinkt"
                advice = "Für die Rekomposition Kalorien etwas Richtung Erhaltung anpassen."
            }
        }
        return HealthRating(id: "trend", category: .body, title: "Gewichtsverlauf", value: value,
                            status: status, verdict: verdict, advice: advice, reference: reference)
    }

    // MARK: Herz & Kreislauf

    /// Einteilung nach ESC/ESH bzw. Deutscher Hochdruckliga.
    static func bloodPressureRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let sys = input.systolic, let dia = input.diastolic, sys > 0, dia > 0 else { return nil }
        let status: RatingStatus
        let verdict: String
        let advice: String
        if sys >= 180 || dia >= 110 {
            status = .attention; verdict = "Sehr hoch (Grad 3)"
            advice = "Bitte zeitnah ärztlich abklären lassen – nicht schwer trainieren, bis das geklärt ist."
        } else if sys >= 140 || dia >= 90 {
            status = .attention; verdict = "Erhöht (Bluthochdruck)"
            advice = "Mehrmals in Ruhe messen. Bleibt er so hoch, ärztlich abklären. Ausdauer, weniger Salz und Alkohol helfen."
        } else if sys >= 130 || dia >= 85 {
            status = .ok; verdict = "Hoch-normal"
            advice = "Noch okay. Regelmäßige Bewegung, weniger Salz und genug Schlaf senken ihn."
        } else if sys < 90 || dia < 60 {
            status = .ok; verdict = "Niedrig"
            advice = "Meist harmlos. Bei Schwindel genug trinken und langsam aufstehen."
        } else if sys < 120 && dia < 80 {
            status = .good; verdict = "Optimal"
            advice = "Bestwert für Herz und Gefäße."
        } else {
            status = .good; verdict = "Normal"
            advice = "Im grünen Bereich."
        }
        return HealthRating(id: "bloodpressure", category: .heart, title: "Blutdruck", value: "\(sys)/\(dia) mmHg",
                            status: status, verdict: verdict, advice: advice, reference: "Optimal: unter 120/80 mmHg")
    }

    static func restingPulseRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let pulse = input.restingHeartRate, pulse > 0 else { return nil }
        let status: RatingStatus
        let verdict: String
        let advice: String
        switch pulse {
        case ..<40:
            status = .ok; verdict = "Sehr niedrig"
            advice = "Bei Ausdauersportlern normal. Bei Schwindel oder Müdigkeit ärztlich abklären."
        case 40...60:
            status = .good; verdict = "Sportlich"
            advice = "Ein Zeichen für ein gut trainiertes Herz."
        case 61...80:
            status = .good; verdict = "Normal"
            advice = "Mit regelmäßigem Ausdauertraining sinkt er weiter."
        case 81...100:
            status = .ok; verdict = "Erhöht"
            advice = "Ausdauer (z. B. 2× pro Woche 30 min), Schlaf und weniger Stress senken den Ruhepuls."
        default:
            status = .attention; verdict = "Hoch"
            advice = "Ein Ruhepuls über 100 sollte ärztlich abgeklärt werden."
        }
        return HealthRating(id: "pulse", category: .heart, title: "Ruhepuls", value: "\(pulse) bpm",
                            status: status, verdict: verdict, advice: advice, reference: "Normal: 60–80, sportlich: unter 60")
    }

    // MARK: Schlaf & Alltag

    /// Empfehlung für Erwachsene: 7–9 Stunden (National Sleep Foundation, AASM).
    static func sleepRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let hours = input.sleepHours, hours > 0 else { return nil }
        let status: RatingStatus
        let verdict: String
        let advice: String
        switch hours {
        case ..<6:
            status = .attention; verdict = "Zu wenig Schlaf"
            advice = "Unter 6 Stunden leiden Erholung, Muskelaufbau und Hunger-Hormone. Feste Schlafenszeit, Handy weg, kühles Zimmer."
        case ..<7:
            status = .ok; verdict = "Etwas knapp"
            advice = "30–60 Minuten mehr Schlaf bringen spürbar bessere Erholung zwischen den Trainings."
        case ...9:
            status = .good; verdict = "Ausreichend"
            advice = "Genau richtig für Erholung und Muskelaufbau."
        default:
            status = .ok; verdict = "Sehr viel Schlaf"
            advice = "Dauerhaft über 9 Stunden kann auf schlechten Schlaf oder Krankheit hinweisen – im Blick behalten."
        }
        return HealthRating(id: "sleep", category: .everyday, title: "Schlaf", value: "\(Fmt.number(hours, digits: 1)) h",
                            status: status, verdict: verdict, advice: advice, reference: "Empfohlen: 7–9 h pro Nacht (Ø 7 Tage)")
    }

    /// Mehr Schritte senken das Sterberisiko deutlich bis ca. 8.000–10.000 pro Tag (Paluch et al., Lancet 2022).
    static func stepsRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let steps = input.stepsPerDay, steps > 0 else { return nil }
        let status: RatingStatus
        let verdict: String
        let advice: String
        switch steps {
        case ..<5000:
            status = .attention; verdict = "Wenig Bewegung im Alltag"
            advice = "Täglich 2 kurze Spaziergänge (je 15 min) bringen ca. 3.000 Schritte mehr – gut für Herz und Fettabbau."
        case ..<8000:
            status = .ok; verdict = "Mittel"
            advice = "Noch etwas mehr Alltagsbewegung lohnt sich: Treppe statt Aufzug, ein Spaziergang nach dem Essen."
        default:
            status = .good; verdict = "Aktiver Alltag"
            advice = "Sehr gut – das unterstützt Herz, Erholung und den Kalorienverbrauch."
        }
        return HealthRating(id: "steps", category: .everyday, title: "Schritte", value: "\(Fmt.number(steps)) / Tag",
                            status: status, verdict: verdict, advice: advice, reference: "Ziel: 8.000–10.000 pro Tag (Ø 7 Tage)")
    }

    // MARK: Ernährung

    static func nutritionRatings(_ input: HealthCheckInput) -> [HealthRating] {
        guard let summary = input.nutrition, summary.loggedDays >= 3,
              let goals = input.currentGoals else { return [] }
        var result: [HealthRating] = []

        let kcalRatio = summary.avgKcal / Double(max(goals.calories, 1))
        let kcalStatus: RatingStatus = abs(kcalRatio - 1) <= 0.1 ? .good : (abs(kcalRatio - 1) <= 0.2 ? .ok : .attention)
        let kcalVerdict = abs(kcalRatio - 1) <= 0.1 ? "Im Zielbereich"
            : (kcalRatio < 1 ? "Ø \(Fmt.number((1 - kcalRatio) * 100)) % unter deinem Ziel" : "Ø \(Fmt.number((kcalRatio - 1) * 100)) % über deinem Ziel")
        let kcalAdvice: String
        if kcalStatus == .good {
            kcalAdvice = "Deine Kalorien passen zu deinem Ziel."
        } else if kcalRatio < 1 {
            kcalAdvice = input.goal == .muscleGain ? "Für Muskelaufbau fehlt Energie – ein zusätzlicher Snack (z. B. Quark + Haferflocken) hilft."
                : "Ein zu großes Defizit kostet Muskeln und Energie. Iss etwas mehr."
        } else {
            kcalAdvice = input.goal == .fatLoss ? "Für die Fettreduktion bist du über dem Ziel – kleine Portionen oder weniger Snacks helfen."
                : "Etwas über dem Ziel. Ein bisschen weniger reicht völlig."
        }
        result.append(HealthRating(id: "kcal", category: .nutrition, title: "Kalorien",
                                   value: "Ø \(Fmt.number(summary.avgKcal)) kcal", status: kcalStatus,
                                   verdict: kcalVerdict, advice: kcalAdvice, reference: "Ziel: \(goals.calories) kcal ±10 %"))

        let proteinRatio = summary.avgProtein / Double(max(goals.protein, 1))
        let proteinStatus: RatingStatus = proteinRatio >= 0.9 ? .good : (proteinRatio >= 0.7 ? .ok : .attention)
        result.append(HealthRating(
            id: "protein", category: .nutrition, title: "Protein",
            value: "Ø \(Fmt.number(summary.avgProtein)) g", status: proteinStatus,
            verdict: proteinStatus == .good ? "Genug für deine Muskeln" : "Ø \(Fmt.number(Double(goals.protein) - summary.avgProtein)) g zu wenig",
            advice: proteinStatus == .good ? "Super – Protein ist die Basis für Muskelaufbau und -erhalt."
                : "Zu jeder Mahlzeit eine Proteinquelle (Quark, Eier, Fleisch, Fisch, Hülsenfrüchte) schließt die Lücke.",
            reference: "Ziel: \(goals.protein) g (\(input.weightKg.map { Fmt.number(Double(goals.protein) / $0, digits: 1) } ?? "–") g/kg)"
        ))

        if summary.avgWaterMl > 0 {
            let waterRatio = summary.avgWaterMl / Double(max(goals.waterMl, 1))
            let waterStatus: RatingStatus = waterRatio >= 0.9 ? .good : (waterRatio >= 0.6 ? .ok : .attention)
            result.append(HealthRating(
                id: "water", category: .nutrition, title: "Wasser",
                value: "Ø \(Fmt.liters(fromMilliliters: Int(summary.avgWaterMl))) l", status: waterStatus,
                verdict: waterStatus == .good ? "Gut versorgt" : "Etwas zu wenig",
                advice: waterStatus == .good ? "Weiter so – genug trinken hilft Kraft und Konzentration."
                    : "Stell dir eine Flasche sichtbar hin und trink zu jeder Mahlzeit ein Glas.",
                reference: "Ziel: \(Fmt.liters(fromMilliliters: goals.waterMl)) l (35 ml pro kg)"
            ))
        }
        return result
    }

    // MARK: Training

    static func trainingRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let perWeek = input.workoutsPerWeek else { return nil }
        let goal = Double(max(input.weeklyWorkoutGoal, 1))
        let status: RatingStatus
        let verdict: String
        let advice: String
        if perWeek >= goal * 0.9 {
            status = .good; verdict = "Du erreichst dein Wochenziel"
            advice = "Stark! Regelmäßigkeit ist der wichtigste Faktor für Fortschritt."
        } else if perWeek >= 2 {
            status = .ok; verdict = "Über der WHO-Empfehlung, unter deinem Ziel"
            advice = "Plan feste Trainingstage ein – die Erinnerungen in der App helfen dabei."
        } else {
            status = .attention; verdict = "Weniger als 2× pro Woche"
            advice = "Die WHO empfiehlt mindestens 2× Krafttraining pro Woche. Schon 2 kurze Einheiten machen einen Unterschied."
        }
        return HealthRating(id: "training", category: .training, title: "Trainings pro Woche",
                            value: "Ø \(Fmt.number(perWeek, digits: 1))", status: status, verdict: verdict, advice: advice,
                            reference: "Dein Ziel: \(input.weeklyWorkoutGoal)×, WHO: mind. 2×")
    }
}

extension HealthCheck {
    static func progressRating(_ input: HealthCheckInput) -> HealthRating? {
        guard let stalled = input.stalledExercises else { return nil }
        let status: RatingStatus
        let verdict: String
        let advice: String
        if input.decliningExercises > 0 {
            status = .attention
            verdict = input.decliningExercises == 1 ? "Eine Übung wird schwächer" : "\(input.decliningExercises) Übungen werden schwächer"
            advice = "Oft ein Zeichen für zu wenig Erholung: Schlaf, Kalorien und Protein prüfen, evtl. eine leichtere Woche."
        } else if stalled == 0 {
            status = .good
            verdict = "Alle Übungen machen Fortschritte"
            advice = "Die Progression greift – weiter so."
        } else {
            status = stalled >= 3 ? .attention : .ok
            verdict = stalled == 1 ? "Eine Übung steckt fest" : "\(stalled) Übungen stecken fest"
            advice = "Unter Fortschritt › Coach-Hinweise steht für jede Übung, was hilft."
        }
        return HealthRating(id: "progress", category: .training, title: "Kraft-Fortschritt",
                            value: stalled + input.decliningExercises == 0 ? "✓" : "\(stalled + input.decliningExercises)",
                            status: status, verdict: verdict, advice: advice,
                            reference: "Stillstand = 3 Trainings ohne neuen Bestwert")
    }
}

// MARK: - Aus den gespeicherten Daten

extension HealthCheckInput {
    @MainActor
    static func make(profile: UserProfile?, measurements: [BodyMeasurement], meals: [MealEntry], water: [WaterEntry],
                     sessions: [WorkoutSession], healthDays: [HealthDay] = [], now: Date, calendar: Calendar = .gym) -> HealthCheckInput {
        var input = HealthCheckInput()
        let sorted = measurements.sorted { $0.date > $1.date }
        func latest<T>(_ value: (BodyMeasurement) -> T?) -> T? { sorted.compactMap(value).first }

        if let profile {
            input.age = profile.birthDate.map { NutritionGoals.age(birthDate: $0, now: now, calendar: calendar) }
            input.sex = profile.sex
            input.heightCm = profile.heightCm
            input.activity = profile.activity
            input.goal = profile.goal
            input.weeklyWorkoutGoal = profile.weeklyWorkoutGoal
            input.currentGoals = NutritionGoals(calories: profile.calorieGoal, protein: profile.proteinGoal,
                                                carbs: profile.carbsGoal, fat: profile.fatGoal, waterMl: profile.waterGoalMl)
        }
        input.weightKg = latest { $0.weightKg }
        input.bodyFatPercent = latest { $0.bodyFatPercent }
        input.waistCm = latest { $0.waistCm }
        if let pressure = sorted.first(where: { ($0.systolic ?? 0) > 0 && ($0.diastolic ?? 0) > 0 }) {
            input.systolic = pressure.systolic
            input.diastolic = pressure.diastolic
        }
        input.restingHeartRate = latest { $0.restingHeartRate }

        // Apple Health (Kurzbefehl): aktueller als einzelne Messungen.
        let health = HealthSummary.make(healthDays, now: now, calendar: calendar)
        input.hasHealthData = health.daysWithData > 0
        input.sleepHours = health.sleepAverage
        input.stepsPerDay = health.stepsAverage
        if let pulse = health.restingHeartRateAverage { input.restingHeartRate = Int(pulse.rounded()) }

        let weights: [(date: Date, value: Double)] = sorted.reversed().compactMap { m in
            guard let kg = m.weightKg else { return nil }
            return (date: m.date, value: kg)
        }
        input.weightRatePerWeek = BodyTrend.weeklyRate(BodyTrend.points(weights))

        if let goals = input.currentGoals {
            let all = MotivationSnapshot.days(meals: meals, water: water, now: now, calendar: calendar)
            let recent = NutritionHistory.days(all, lastDays: 14, now: now, calendar: calendar)
            input.nutrition = NutritionHistory.summary(recent, totalDays: 14, goals: NutritionGoalsInput(
                kcal: Double(goals.calories), protein: Double(goals.protein), carbs: Double(goals.carbs),
                fat: Double(goals.fat), waterMl: goals.waterMl))
        }

        // Trainings pro Woche über die letzten 4 Wochen (bei neuer App ab dem ersten Training).
        let finished = sessions.filter { $0.endDate != nil && $0.startDate <= now }
        if let first = finished.map(\.startDate).min() {
            let windowStart = max(first, now.addingTimeInterval(-28 * 86_400))
            let days = max(7, now.timeIntervalSince(windowStart) / 86_400)
            let count = finished.filter { $0.startDate >= windowStart }.count
            input.workoutsPerWeek = Double(count) / (days / 7)
        }
        let histories = ExerciseHistoryEngine.histories(SessionLog.logs(from: finished, now: now))
        if histories.contains(where: { $0.days.count >= PlateauDetector.stalledAfter + 2 }) {
            let insights = PlateauDetector.insights(histories, now: now)
            input.decliningExercises = insights.filter { $0.kind == .declining }.count
            input.stalledExercises = insights.count - input.decliningExercises
        }
        return input
    }
}
