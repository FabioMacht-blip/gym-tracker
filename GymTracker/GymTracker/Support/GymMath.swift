import Foundation

// MARK: - Hantelscheiben-Rechner

/// Welche Scheiben pro Seite auf die Langhantel kommen. Reine Logik, getestet in `GymMathTests`.
enum PlateCalculator {
    /// Übliche Studio-Scheiben in kg.
    static let defaultPlates: [Double] = [25, 20, 15, 10, 5, 2.5, 1.25]
    /// Gewicht der Stange (einstellbar, `@AppStorage`).
    static let barKey = "barWeightKg"
    static let defaultBar: Double = 20
    struct BarOption: Hashable {
        var weight: Double
        var title: String
    }

    static let barOptions: [BarOption] = [
        BarOption(weight: 20, title: "Olympia-Stange 20 kg"),
        BarOption(weight: 15, title: "Damen-Stange 15 kg"),
        BarOption(weight: 10, title: "SZ-Stange 10 kg"),
        BarOption(weight: 7, title: "Kurze Stange 7 kg")
    ]

    struct Result: Equatable {
        /// Scheiben einer Seite, schwerste zuerst.
        var perSide: [Double]
        var bar: Double
        /// Was sich mit den Scheiben nicht legen lässt (gesamt, beide Seiten).
        var remainder: Double

        var loaded: Double { bar + 2 * perSide.reduce(0, +) }
        var isExact: Bool { remainder < 0.01 }
    }

    /// nil, wenn das Gewicht leichter als die Stange ist.
    static func plates(for total: Double, bar: Double = defaultBar, available: [Double] = defaultPlates) -> Result? {
        guard total >= bar - 0.001 else { return nil }
        var side = (total - bar) / 2
        var result: [Double] = []
        for plate in available.sorted(by: >) {
            while side + 0.0001 >= plate {
                result.append(plate)
                side -= plate
            }
        }
        return Result(perSide: result, bar: bar, remainder: max(0, (side * 2 * 100).rounded() / 100))
    }

    /// Scheibengewicht mit nötigen Nachkommastellen: „20“, „2,5“, „1,25“.
    static func format(_ plate: Double) -> String {
        let tenths = plate * 10
        return Fmt.number(plate, digits: abs(tenths - tenths.rounded()) < 0.001 ? (plate == plate.rounded() ? 0 : 1) : 2)
    }

    /// „2 × 20 + 2,5“ bzw. „nur Stange“.
    static func text(_ plates: [Double]) -> String {
        guard !plates.isEmpty else { return "nur Stange" }
        var parts: [String] = []
        var index = 0
        while index < plates.count {
            let plate = plates[index]
            var count = 0
            while index < plates.count, plates[index] == plate {
                count += 1
                index += 1
            }
            parts.append(count > 1 ? "\(count) × \(format(plate))" : format(plate))
        }
        return parts.joined(separator: " + ")
    }
}

// MARK: - Aufwärmsätze

struct WarmupSet: Equatable, Hashable {
    var weight: Double
    var reps: Int
}

/// Aufwärmsätze vor dem ersten schweren Satz: leere Stange, dann ca. 40/60/80 % mit fallenden Wiederholungen.
enum WarmupPlanner {
    static func sets(working: Double, equipment: Equipment, bar: Double = PlateCalculator.defaultBar) -> [WarmupSet] {
        guard working > 0, equipment.increment > 0 else { return [] }
        let isBarbell = equipment == .barbell
        let step = isBarbell ? 2.5 : equipment.increment
        var result: [WarmupSet] = []
        if isBarbell, working >= bar + 20 {
            result.append(WarmupSet(weight: bar, reps: 10))
        }
        let scheme: [(share: Double, reps: Int)]
        if working >= 60 {
            scheme = [(0.4, 8), (0.6, 5), (0.8, 3)]
        } else if working >= 30 {
            scheme = [(0.5, 8), (0.75, 4)]
        } else {
            scheme = [(0.5, 10)]
        }
        for item in scheme {
            var weight = (working * item.share / step).rounded(.down) * step
            if isBarbell { weight = max(weight, bar) }
            guard weight > 0, weight < working - 0.001, weight > (result.last?.weight ?? 0) + 0.001 else { continue }
            result.append(WarmupSet(weight: weight, reps: item.reps))
        }
        return result
    }
}

// MARK: - Deload (leichtere Woche)

/// Wann eine leichtere Woche sinnvoll ist und wie sie aussieht. Reine Logik, getestet in `GymMathTests`.
enum Deload {
    /// Ende der laufenden Deload-Woche (Sekunden seit 1970, 0 = keine).
    static let untilKey = "deloadUntil"
    /// Hinweis bis dahin ausgeblendet („Später“).
    static let snoozeKey = "deloadSnoozedUntil"
    /// Ende der letzten Deload-Woche – danach zählen die Wochen neu.
    static let lastEndKey = "deloadLastEnd"

    static let length: TimeInterval = 7 * 86_400
    /// Ab so vielen harten Wochen am Stück (≥ 2 Trainings) wird eine leichtere Woche vorgeschlagen.
    static let weeksForAdvice = 6
    /// Mit mehreren festgefahrenen Übungen schon ab so vielen Wochen.
    static let weeksWithPlateaus = 4

    struct Advice: Equatable {
        enum Reason: Equatable {
            case longStreak
            case plateaus(Int)
        }
        var weeks: Int
        var reason: Reason

        var message: String {
            switch reason {
            case .longStreak:
                "Du trainierst seit \(weeks) Wochen hart am Stück. Eine leichtere Woche lässt Muskeln, Sehnen und Gelenke aufholen – danach geht's meist mit neuer Kraft weiter."
            case .plateaus(let count):
                "Bei \(count) Übungen geht es gerade nicht voran, und du trainierst seit \(weeks) Wochen am Stück. Oft hilft eine leichtere Woche mehr als noch härter zu trainieren."
            }
        }
    }

    /// Sätze in der Deload-Woche: etwa die Hälfte (aufgerundet, mindestens 1).
    static func sets(_ planned: Int) -> Int { max(1, Int((Double(planned) / 2).rounded(.up))) }

    /// Gewicht in der Deload-Woche: ca. 10 % leichter, auf die Gewichtsstufe abgerundet.
    static func weight(_ weight: Double, increment: Double) -> Double {
        guard weight > 0 else { return weight }
        guard increment > 0 else { return weight }
        return max(0, (weight * 0.9 / increment).rounded(.down) * increment)
    }

    /// Harte Wochen am Stück (≥ 2 Trainings), bis zur aktuellen Woche. Die laufende Woche zählt mit, wenn sie schon
    /// 2 Trainings hat, unterbricht die Serie aber nicht (sie ist ja noch nicht vorbei).
    static func hardWeekStreak(trainingDates: [Date], since: Date? = nil, now: Date, calendar: Calendar = .gym) -> Int {
        let dates = trainingDates.filter { date in
            guard date <= now else { return false }
            guard let since else { return true }
            return date > since
        }
        guard !dates.isEmpty, var week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        func count(in interval: DateInterval) -> Int { dates.filter { interval.contains($0) && $0 < interval.end }.count }
        var streak = count(in: week) >= 2 ? 1 : 0
        while let previous = calendar.date(byAdding: .day, value: -7, to: week.start),
              let interval = calendar.dateInterval(of: .weekOfYear, for: previous) {
            guard count(in: interval) >= 2 else { break }
            streak += 1
            week = interval
        }
        return streak
    }

    static func advice(streak: Int, plateaus: Int, now: Date, activeUntil: Date?, snoozedUntil: Date?) -> Advice? {
        if let activeUntil, activeUntil > now { return nil }
        if let snoozedUntil, snoozedUntil > now { return nil }
        if streak >= weeksForAdvice { return Advice(weeks: streak, reason: .longStreak) }
        if streak >= weeksWithPlateaus, plateaus >= 2 { return Advice(weeks: streak, reason: .plateaus(plateaus)) }
        return nil
    }

    // MARK: Zustand (UserDefaults)

    static func activeUntil(_ defaults: UserDefaults = .standard, now: Date = AppClock.now) -> Date? {
        let value = defaults.double(forKey: untilKey)
        guard value > 0 else { return nil }
        let date = Date(timeIntervalSince1970: value)
        return date > now ? date : nil
    }

    static func isActive(_ defaults: UserDefaults = .standard, now: Date = AppClock.now) -> Bool {
        activeUntil(defaults, now: now) != nil
    }

    static func start(_ defaults: UserDefaults = .standard, now: Date = AppClock.now, calendar: Calendar = .gym) {
        // Bis Ende des 7. Tags (heute mitgezählt).
        let end = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(length)
        defaults.set(end.timeIntervalSince1970, forKey: untilKey)
        defaults.set(end.timeIntervalSince1970, forKey: lastEndKey)
    }

    static func stop(_ defaults: UserDefaults = .standard, now: Date = AppClock.now) {
        defaults.set(0.0, forKey: untilKey)
        defaults.set(now.timeIntervalSince1970, forKey: lastEndKey)
    }

    static func snooze(_ defaults: UserDefaults = .standard, now: Date = AppClock.now) {
        defaults.set(now.addingTimeInterval(length).timeIntervalSince1970, forKey: snoozeKey)
    }

    static func lastEnd(_ defaults: UserDefaults = .standard) -> Date? {
        let value = defaults.double(forKey: lastEndKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    static func snoozedUntil(_ defaults: UserDefaults = .standard) -> Date? {
        let value = defaults.double(forKey: snoozeKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }
}
