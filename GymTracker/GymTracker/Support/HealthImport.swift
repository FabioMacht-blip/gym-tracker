import Foundation
import SwiftData

// MARK: - Health-Brücke (Kurzbefehl → App)
//
// Apple Health ist mit kostenloser Apple-ID für die App gesperrt (kein HealthKit-Entitlement).
// Die Kurzbefehle-App darf Health lesen und schickt die Werte über die App-Aktion
// „Gesundheitsdaten an Gym Tracker senden“ (`SendHealthDataIntent`) oder den Link
// `gymtracker://health?schritte=…` hierher. Reine Logik, getestet in `HealthImportTests`.

/// Rohwerte, wie sie der Kurzbefehl schickt: je Wert eine Liste (Health-Stichproben).
struct HealthPayload: Equatable {
    var date: Date?
    var steps: [Double] = []
    var activeKcal: [Double] = []
    var restingKcal: [Double] = []
    var restingHeartRate: [Double] = []
    var hrv: [Double] = []
    /// Dauer der Schlafphasen – Sekunden, Minuten oder Stunden (wird erkannt).
    var sleep: [Double] = []
    var weightKg: [Double] = []
    /// Körperfett als Anteil (0,18) oder Prozent (18).
    var bodyFat: [Double] = []
    var systolic: [Double] = []
    var diastolic: [Double] = []

    var isEmpty: Bool {
        [steps, activeKcal, restingKcal, restingHeartRate, hrv, sleep, weightKg, bodyFat, systolic, diastolic].allSatisfy(\.isEmpty)
    }
}

/// Zusammengefasste, geprüfte Tageswerte.
struct HealthValues: Equatable {
    var steps: Int?
    var activeKcal: Double?
    var restingKcal: Double?
    var restingHeartRate: Double?
    var hrv: Double?
    var sleepHours: Double?
    var weightKg: Double?
    var bodyFatPercent: Double?
    var systolic: Int?
    var diastolic: Int?
    /// Werte, die mitgeschickt wurden, aber unplausibel waren (z. B. „Schlaf“).
    var rejected: [String] = []

    var names: [String] {
        var result: [String] = []
        if steps != nil { result.append("Schritte") }
        if activeKcal != nil { result.append("Aktive kcal") }
        if restingKcal != nil { result.append("Ruheenergie") }
        if restingHeartRate != nil { result.append("Ruhepuls") }
        if hrv != nil { result.append("HRV") }
        if sleepHours != nil { result.append("Schlaf") }
        if weightKg != nil { result.append("Gewicht") }
        if bodyFatPercent != nil { result.append("Körperfett") }
        if systolic != nil && diastolic != nil { result.append("Blutdruck") }
        return result
    }

    var hasBodyValues: Bool { weightKg != nil || bodyFatPercent != nil || (systolic != nil && diastolic != nil) }
}

struct HealthImportResult: Equatable {
    var values: HealthValues
    var day: Date

    var message: String {
        let names = values.names
        var text = names.isEmpty
            ? "Keine Werte empfangen. Prüfe im Kurzbefehl, ob die Health-Stichproben eingesetzt sind."
            : "Übertragen: " + names.joined(separator: ", ") + "."
        if !values.rejected.isEmpty {
            text += " Unplausibel und ignoriert: " + values.rejected.joined(separator: ", ") + "."
        }
        return text
    }
}

enum HealthImport {
    static let lastImportKey = "healthLastImport"
    static let lastMessageKey = "healthLastMessage"

    // MARK: Zusammenfassen

    static func aggregate(_ payload: HealthPayload) -> HealthValues {
        var values = HealthValues()
        var rejected: [String] = []
        func sum(_ list: [Double], _ range: ClosedRange<Double>, _ name: String) -> Double? {
            let valid = list.filter { $0 >= 0 }
            guard !valid.isEmpty else { return nil }
            let total = valid.reduce(0, +)
            guard range.contains(total) else { rejected.append(name); return nil }
            return total
        }
        func average(_ list: [Double], _ range: ClosedRange<Double>, _ name: String) -> Double? {
            guard !list.isEmpty else { return nil }
            let valid = list.filter { range.contains($0) }
            guard !valid.isEmpty else { rejected.append(name); return nil }
            return valid.reduce(0, +) / Double(valid.count)
        }

        values.steps = sum(payload.steps, 0...150_000, "Schritte").map { Int($0.rounded()) }
        values.activeKcal = sum(payload.activeKcal, 0...8000, "Aktive kcal").map { $0.rounded() }
        values.restingKcal = sum(payload.restingKcal, 0...5000, "Ruheenergie").map { $0.rounded() }
        values.restingHeartRate = average(payload.restingHeartRate, 25...150, "Ruhepuls").map { $0.rounded() }
        values.hrv = average(payload.hrv, 3...300, "HRV").map { $0.rounded() }
        if !payload.sleep.isEmpty {
            values.sleepHours = sleepHours(payload.sleep.filter { $0 > 0 }.reduce(0, +))
            if values.sleepHours == nil { rejected.append("Schlaf") }
        }
        values.weightKg = average(payload.weightKg, 25...350, "Gewicht").map { ($0 * 10).rounded() / 10 }
        let fat = payload.bodyFat.map { $0 <= 1 ? $0 * 100 : $0 }
        values.bodyFatPercent = average(fat, 2...70, "Körperfett").map { ($0 * 10).rounded() / 10 }
        let systolic = average(payload.systolic, 60...260, "Blutdruck")
        let diastolic = average(payload.diastolic, 30...160, "Blutdruck")
        if let systolic, let diastolic, systolic > diastolic {
            values.systolic = Int(systolic.rounded())
            values.diastolic = Int(diastolic.rounded())
        } else if !payload.systolic.isEmpty || !payload.diastolic.isEmpty, !rejected.contains("Blutdruck") {
            rejected.append("Blutdruck")
        }
        values.rejected = rejected
        return values
    }

    /// Schlafdauer in Stunden. Kurzbefehle liefern je nach Weg Sekunden, Minuten oder Stunden:
    /// über 1440 → Sekunden, über 24 → Minuten, sonst Stunden. Mehr als 16 h ist unplausibel
    /// (meist doppelt gezählt: „Im Bett“ + „Schlafend“).
    static func sleepHours(_ total: Double) -> Double? {
        guard total > 0 else { return nil }
        let hours: Double
        if total > 1440 {
            hours = total / 3600
        } else if total > 24 {
            hours = total / 60
        } else {
            hours = total
        }
        guard (0.5...16).contains(hours) else { return nil }
        return (hours * 100).rounded() / 100
    }

    // MARK: Link

    /// `gymtracker://health?schritte=8412&schlaf=432&ruhepuls=54&gewicht=78,4&datum=2026-12-07`
    /// Mehrere Werte je Feld getrennt durch Zeilenumbruch, „;“ oder „|“.
    static func payload(from url: URL) -> HealthPayload? {
        guard url.scheme?.lowercased() == "gymtracker", url.host?.lowercased() == "health",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        var payload = HealthPayload()
        for item in items {
            let key = item.name.lowercased()
            let raw = item.value ?? ""
            if key == "datum" || key == "date" {
                payload.date = parseDate(raw)
                continue
            }
            let numbers = raw
                .components(separatedBy: CharacterSet(charactersIn: "\n;|"))
                .compactMap(number)
            switch key {
            case "schritte", "steps": payload.steps += numbers
            case "aktiv", "aktivekcal", "activekcal", "active": payload.activeKcal += numbers
            case "ruheenergie", "restingkcal", "basal": payload.restingKcal += numbers
            case "ruhepuls", "restinghr", "rhr": payload.restingHeartRate += numbers
            case "hrv": payload.hrv += numbers
            case "schlaf", "sleep": payload.sleep += numbers
            case "gewicht", "weight": payload.weightKg += numbers
            case "kfa", "koerperfett", "bodyfat": payload.bodyFat += numbers
            case "sys", "systolisch", "systolic": payload.systolic += numbers
            case "dia", "diastolisch", "diastolic": payload.diastolic += numbers
            default: break
            }
        }
        return payload
    }

    /// Zahl aus Text wie „78,4 kg“, „8.412“ (Tausenderpunkt) oder „54.0“.
    static func number(_ text: String) -> Double? {
        var cleaned = text.filter { "0123456789,.-".contains($0) }
        guard !cleaned.isEmpty else { return nil }
        if cleaned.contains(",") && cleaned.contains(".") {
            // Deutsch: 1.234,5
            cleaned = cleaned.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if cleaned.contains(",") {
            cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
        } else if let dot = cleaned.firstIndex(of: "."), !cleaned.hasPrefix("0"), !cleaned.hasPrefix("-"),
                  cleaned.filter({ $0 == "." }).count > 1 || (cleaned[cleaned.index(after: dot)...].count == 3 && cleaned.count >= 5) {
            // 8.412 bzw. 12.345.678 → Tausenderpunkte
            cleaned = cleaned.replacingOccurrences(of: ".", with: "")
        }
        return Double(cleaned)
    }

    static func parseDate(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.gym
        formatter.timeZone = Calendar.gym.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd", "dd.MM.yyyy", "d.M.yyyy"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text.trimmingCharacters(in: .whitespaces)) { return date }
        }
        return nil
    }

    // MARK: Speichern

    /// Speichert die Werte für den Tag von `date`: Tageswerte in `HealthDay`, Gewicht/Körperfett/Blutdruck
    /// als Körpermessung (eine Health-Messung pro Tag, keine Dopplung mit gleicher eigener Messung).
    @MainActor
    @discardableResult
    static func apply(_ values: HealthValues, date: Date, context: ModelContext, now: Date,
                      calendar: Calendar = .gym) -> HealthImportResult {
        let day = calendar.startOfDay(for: date)
        let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        let result = HealthImportResult(values: values, day: day)
        guard !values.names.isEmpty else { return result }

        let descriptor = FetchDescriptor<HealthDay>(predicate: #Predicate { $0.day >= day && $0.day < next })
        let existing = (try? context.fetch(descriptor)) ?? []
        if values.steps != nil || values.activeKcal != nil || values.restingKcal != nil
            || values.restingHeartRate != nil || values.hrv != nil || values.sleepHours != nil {
            let entry = existing.first ?? {
                let created = HealthDay(day: day)
                context.insert(created)
                return created
            }()
            if let steps = values.steps { entry.steps = steps }
            if let kcal = values.activeKcal { entry.activeKcal = kcal }
            if let kcal = values.restingKcal { entry.restingKcal = kcal }
            if let pulse = values.restingHeartRate { entry.restingHeartRate = pulse }
            if let hrv = values.hrv { entry.hrv = hrv }
            if let sleep = values.sleepHours { entry.sleepHours = sleep }
            entry.updatedAt = now
        }

        if values.hasBodyValues {
            let measurements = (try? context.fetch(FetchDescriptor<BodyMeasurement>(
                predicate: #Predicate { $0.date >= day && $0.date < next }
            ))) ?? []
            let own = measurements.filter { !$0.isFromHealth }
            let sameAsOwn = own.contains { m in
                (values.weightKg == nil || abs((m.weightKg ?? -99) - values.weightKg!) < 0.05)
                    && (values.bodyFatPercent == nil || abs((m.bodyFatPercent ?? -99) - values.bodyFatPercent!) < 0.15)
                    && (values.systolic == nil || m.systolic == values.systolic)
            }
            if !sameAsOwn {
                let target = measurements.first(where: \.isFromHealth) ?? {
                    let isToday = calendar.isDate(now, inSameDayAs: day)
                    let created = BodyMeasurement(date: isToday ? min(now, date) : day.addingTimeInterval(8 * 3600))
                    created.sourceRaw = "health"
                    context.insert(created)
                    return created
                }()
                if let weight = values.weightKg { target.weightKg = weight }
                if let fat = values.bodyFatPercent { target.bodyFatPercent = fat }
                if let systolic = values.systolic, let diastolic = values.diastolic {
                    target.systolic = systolic
                    target.diastolic = diastolic
                }
                if let pulse = values.restingHeartRate { target.restingHeartRate = Int(pulse) }
            }
        }

        try? context.save()
        UserDefaults.standard.set(now, forKey: lastImportKey)
        UserDefaults.standard.set(result.message, forKey: lastMessageKey)
        return result
    }

    @MainActor
    @discardableResult
    static func receive(_ payload: HealthPayload, context: ModelContext, now: Date) -> HealthImportResult {
        let values = aggregate(payload)
        return apply(values, date: payload.date ?? now, context: context, now: now)
    }

    static var lastImport: Date? { UserDefaults.standard.object(forKey: lastImportKey) as? Date }
    static var lastMessage: String? { UserDefaults.standard.string(forKey: lastMessageKey) }
}

// MARK: - Auswertung für Heute/Check

/// Durchschnitte der letzten Tage aus `HealthDay`.
struct HealthSummary: Equatable {
    var latest: HealthDay?
    var stepsAverage: Double?
    var sleepAverage: Double?
    var restingHeartRateAverage: Double?
    var hrvAverage: Double?
    var daysWithData: Int

    /// `days`: Fenster vor `now` (heute zählt bei Schritten nicht mit, der Tag ist noch nicht vorbei).
    static func make(_ days: [HealthDay], now: Date, window: Int = 7, calendar: Calendar = .gym) -> HealthSummary {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -window, to: today) ?? today
        let recent = days.filter { $0.day >= start && $0.day <= today && $0.hasValues }
        let past = recent.filter { $0.day < today }
        func average(_ values: [Double], minimum: Int = 3) -> Double? {
            values.count >= minimum ? values.reduce(0, +) / Double(values.count) : nil
        }
        return HealthSummary(
            latest: recent.max { $0.day < $1.day },
            stepsAverage: average(past.compactMap { day in day.steps.map { Double($0) } }),
            sleepAverage: average(recent.compactMap(\.sleepHours)),
            restingHeartRateAverage: average(recent.compactMap(\.restingHeartRate), minimum: 1),
            hrvAverage: average(recent.compactMap(\.hrv), minimum: 1),
            daysWithData: recent.count
        )
    }
}
