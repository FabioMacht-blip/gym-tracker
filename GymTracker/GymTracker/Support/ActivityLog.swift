import Foundation
import SwiftData

// MARK: - Aktivitäten-Verlauf
//
// Alle Einträge der letzten Tage in einer Liste – wie die Umsätze in einer Banking-App:
// Essen, Wasser, Trainings und Körpermessungen, nach Tagen gruppiert. Jeder Eintrag lässt sich
// (nach Rückfrage) zurücksetzen, d. h. löschen. Getestet in `ActivityLogTests`.

enum ActivityKind: String, CaseIterable, Identifiable {
    case meal, water, workout, body
    var id: String { rawValue }

    var title: String {
        switch self {
        case .meal: "Essen"
        case .water: "Wasser"
        case .workout: "Training"
        case .body: "Körper"
        }
    }

    var icon: String {
        switch self {
        case .meal: "fork.knife"
        case .water: "drop.fill"
        case .workout: "dumbbell.fill"
        case .body: "figure.arms.open"
        }
    }
}

struct ActivityItem: Identifiable {
    enum Source {
        case meal(MealEntry)
        case water(WaterEntry)
        case workout(WorkoutSession)
        case body(BodyMeasurement)
    }

    let id: PersistentIdentifier
    let kind: ActivityKind
    let date: Date
    let title: String
    let detail: String
    /// Betrag rechts, z. B. „+250 ml“ oder „320 kcal“.
    let amount: String
    let source: Source
}

struct ActivityDay: Identifiable {
    let day: Date
    let items: [ActivityItem]
    var id: Date { day }

    /// Kurze Tagessumme, z. B. „1.850 kcal · 2,5 l · 1 Training“.
    var summary: String {
        var parts: [String] = []
        var kcal = 0.0
        var water = 0
        var workouts = 0
        for item in items {
            switch item.source {
            case .meal(let meal): kcal += meal.kcal
            case .water(let entry): water += entry.milliliters
            case .workout: workouts += 1
            case .body: break
            }
        }
        if kcal > 0 { parts.append("\(Fmt.number(kcal)) kcal") }
        if water > 0 { parts.append("\(Fmt.liters(fromMilliliters: water)) l") }
        if workouts > 0 { parts.append(workouts == 1 ? "1 Training" : "\(workouts) Trainings") }
        return parts.joined(separator: " · ")
    }
}

@MainActor
enum ActivityLog {
    static let defaultDays = 30

    /// Alle Einträge der letzten `days` Tage (heute eingeschlossen), neueste zuerst.
    /// Laufende Trainings fehlen – die werden im Training selbst beendet oder verworfen.
    static func items(meals: [MealEntry], water: [WaterEntry], sessions: [WorkoutSession], measurements: [BodyMeasurement],
                      now: Date, days: Int = defaultDays, calendar: Calendar = .gym) -> [ActivityItem] {
        let start = calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: now)) ?? now
        func inRange(_ date: Date) -> Bool { date >= start }
        var result: [ActivityItem] = []

        for meal in meals where inRange(meal.date) {
            let name = meal.food?.name ?? "Lebensmittel"
            let unit = (meal.food?.isLiquid ?? false) ? "ml" : "g"
            result.append(ActivityItem(
                id: meal.persistentModelID, kind: .meal, date: meal.date, title: name,
                detail: "\(meal.mealType.title) · \(Fmt.number(meal.grams)) \(unit) · \(time(meal.date))",
                amount: "\(Fmt.number(meal.kcal)) kcal", source: .meal(meal)
            ))
        }
        for entry in water where inRange(entry.date) {
            result.append(ActivityItem(
                id: entry.persistentModelID, kind: .water, date: entry.date, title: "Wasser",
                detail: time(entry.date), amount: "+\(Fmt.number(Double(entry.milliliters))) ml", source: .water(entry)
            ))
        }
        for session in sessions where session.endDate != nil && inRange(session.startDate) {
            var parts: [String] = []
            if let duration = session.duration { parts.append(Fmt.minutes(duration)) }
            parts.append("\(session.completedSets.count) Sätze")
            parts.append(time(session.startDate))
            result.append(ActivityItem(
                id: session.persistentModelID, kind: .workout, date: session.startDate,
                title: session.planDayName.isEmpty ? "Freies Training" : session.planDayName,
                detail: parts.joined(separator: " · "), amount: Fmt.volume(session.volume), source: .workout(session)
            ))
        }
        for measurement in measurements where inRange(measurement.date) {
            result.append(ActivityItem(
                id: measurement.persistentModelID, kind: .body, date: measurement.date, title: "Körperdaten",
                detail: bodyDetail(measurement), amount: bodyAmount(measurement), source: .body(measurement)
            ))
        }
        return result.sorted { $0.date > $1.date }
    }

    /// Nach Tagen gruppiert, neuester Tag zuerst.
    static func days(_ items: [ActivityItem], calendar: Calendar = .gym) -> [ActivityDay] {
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { day in
            ActivityDay(day: day, items: (grouped[day] ?? []).sorted { $0.date > $1.date })
        }
    }

    /// Setzt Einträge zurück (löscht sie). Bei Trainings verschwinden auch Sätze und die XP dafür.
    static func delete(_ items: [ActivityItem], in context: ModelContext) {
        var xpEvents: [XPEvent]?
        for item in items {
            switch item.source {
            case .meal(let meal):
                context.delete(meal)
            case .water(let entry):
                context.delete(entry)
            case .body(let measurement):
                context.delete(measurement)
            case .workout(let session):
                if let end = session.endDate {
                    if xpEvents == nil { xpEvents = (try? context.fetch(FetchDescriptor<XPEvent>())) ?? [] }
                    // `WorkoutService.finish` legt die XP mit derselben Zeit wie das Trainingsende an.
                    for event in xpEvents ?? [] where event.sourceRaw == XPSource.workout.rawValue && abs(event.date.timeIntervalSince(end)) < 2 {
                        context.delete(event)
                    }
                }
                context.delete(session)
            }
        }
        try? context.save()
    }

    /// Text für die Rückfrage, z. B. „Wasser +250 ml (heute, 14:02)“.
    static func describe(_ item: ActivityItem, now: Date, calendar: Calendar = .gym) -> String {
        "\(item.title) \(item.amount) (\(dayName(item.date, now: now, calendar: calendar)), \(time(item.date)))"
    }

    static func dayName(_ date: Date, now: Date, calendar: Calendar = .gym) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "heute" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "gestern"
        }
        return Fmt.dayMonth(date)
    }

    static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Fmt.locale))
    }

    private static func bodyDetail(_ m: BodyMeasurement) -> String {
        var parts: [String] = []
        if let fat = m.bodyFatPercent { parts.append("KFA \(Fmt.number(fat, digits: 1)) %") }
        if let waist = m.waistCm { parts.append("Bauch \(Fmt.weight(waist)) cm") }
        if let sys = m.systolic, let dia = m.diastolic { parts.append("Blutdruck \(sys)/\(dia)") }
        if let pulse = m.restingHeartRate { parts.append("Puls \(pulse)") }
        if parts.isEmpty { parts.append("Messung") }
        return parts.joined(separator: " · ")
    }

    private static func bodyAmount(_ m: BodyMeasurement) -> String {
        if let weight = m.weightKg { return "\(Fmt.weight(weight)) kg" }
        if let sys = m.systolic, let dia = m.diastolic { return "\(sys)/\(dia)" }
        return ""
    }
}
