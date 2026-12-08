import Foundation

/// Creatin: tägliche Dosis (Standard 5 g Monohydrat, Erhaltungsdosis 3–5 g) und Serie.
/// Eingetragen wird Creatin wie ein Lebensmittel (`MealEntry` mit einem Creatin-Produkt, 0 kcal) –
/// per Barcode, Suche oder Knopf „Eingenommen“ auf dem Heute-Bildschirm.
enum Creatine {
    static let doseKey = "creatineDoseGrams"
    static let defaultDose = 5.0
    static let doseOptions: [Double] = [3, 4, 5, 6, 8, 10]
    /// Name des Produkts, das der „Eingenommen“-Knopf anlegt, wenn noch keins gescannt wurde.
    static let genericName = "Creatin Monohydrat"

    static let keywords = ["creatin", "kreatin", "creapure", "kre-alkalyn", "kre alkalyn"]

    static func looksLikeCreatine(_ text: String) -> Bool {
        let lower = text.lowercased()
        return keywords.contains { lower.contains($0) }
    }

    static func dose(_ defaults: UserDefaults = .standard) -> Double {
        let value = defaults.double(forKey: doseKey)
        return value > 0 ? value : defaultDose
    }
}

struct CreatineIntake: Equatable {
    var date: Date
    var grams: Double
}

struct CreatineDay: Equatable, Identifiable {
    var day: Date
    var grams: Double
    var isDone: Bool
    var id: Date { day }
}

struct CreatineStatus: Equatable {
    var dose: Double
    var todayGrams: Double
    /// Tage in Folge mit voller Dosis (heute zählt mit, sobald genommen; offen heute bricht nichts).
    var streak: Int
    /// Mo–So der aktuellen Woche.
    var week: [CreatineDay]
    var lastTaken: Date?

    var isDoneToday: Bool { CreatineTracker.isDone(todayGrams, dose: dose) }
    var remaining: Double { max(dose - todayGrams, 0) }
    var progress: Double { dose > 0 ? min(todayGrams / dose, 1) : 0 }
}

enum CreatineTracker {
    /// 90 % der Dosis reichen (z. B. 4,5 g aus einem gehäuften Messlöffel).
    static func isDone(_ grams: Double, dose: Double) -> Bool { grams >= dose * 0.9 - 0.001 }

    static func status(intakes: [CreatineIntake], dose: Double, now: Date, calendar: Calendar = .gym) -> CreatineStatus {
        var perDay: [Date: Double] = [:]
        for intake in intakes where intake.date <= now {
            perDay[calendar.startOfDay(for: intake.date), default: 0] += intake.grams
        }
        let today = calendar.startOfDay(for: now)
        let todayGrams = perDay[today] ?? 0

        var streak = 0
        var day = isDone(todayGrams, dose: dose) ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        while isDone(perDay[day] ?? 0, dose: dose) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }

        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        let week = (0..<7).compactMap { offset -> CreatineDay? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let grams = perDay[date] ?? 0
            return CreatineDay(day: date, grams: grams, isDone: isDone(grams, dose: dose))
        }

        return CreatineStatus(dose: dose, todayGrams: todayGrams, streak: streak, week: week,
                              lastTaken: intakes.filter { $0.date <= now }.map(\.date).max())
    }
}
