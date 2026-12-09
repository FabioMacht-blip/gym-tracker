import Foundation
import SwiftData

/// Mahlzeiten wiederholen: „Wie gestern“ und gespeicherte Mahlzeiten (`MealTemplate`).
/// Getestet in `MealRepeatTests`.
@MainActor
enum MealRepeat {
    /// Für vergangene Tage: Eintrag auf 12 Uhr des gewählten Tages legen (wie beim normalen Eintragen).
    nonisolated static func entryDate(for day: Date, now: Date, calendar: Calendar = .gym) -> Date {
        if calendar.isDate(day, inSameDayAs: now) { return now }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }

    /// Einträge einer Mahlzeit an einem Tag (ohne Creatin – das hat seine eigene Karte).
    nonisolated static func entries(_ meals: [MealEntry], of type: MealType, on day: Date, calendar: Calendar = .gym) -> [MealEntry] {
        meals
            .filter { $0.mealType == type && calendar.isDate($0.date, inSameDayAs: day) && $0.food != nil && $0.food?.isCreatine != true }
            .sorted { $0.date < $1.date }
    }

    /// Dieselbe Mahlzeit vom Vortag.
    nonisolated static func previousDay(_ meals: [MealEntry], of type: MealType, before day: Date, calendar: Calendar = .gym) -> [MealEntry] {
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return [] }
        return entries(meals, of: type, on: yesterday, calendar: calendar)
    }

    /// Kopiert Einträge auf einen Tag (z. B. „Frühstück wie gestern“).
    @discardableResult
    static func copy(_ entries: [MealEntry], to day: Date, mealType: MealType, now: Date = AppClock.now, in context: ModelContext) -> [MealEntry] {
        let date = entryDate(for: day, now: now)
        let created = entries.compactMap { entry -> MealEntry? in
            guard let food = entry.food else { return nil }
            food.lastUsed = now
            let copy = MealEntry(date: date, mealType: mealType, food: food, grams: entry.grams)
            context.insert(copy)
            return copy
        }
        try? context.save()
        return created
    }

    /// Speichert Einträge als Mahlzeit zum Wiederholen.
    @discardableResult
    static func saveTemplate(named name: String, mealType: MealType, from entries: [MealEntry], now: Date = AppClock.now, in context: ModelContext) -> MealTemplate? {
        let usable = entries.filter { $0.food != nil }
        guard !usable.isEmpty else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = MealTemplate(name: trimmed.isEmpty ? "Mein \(mealType.title)" : trimmed, mealType: mealType, createdAt: now)
        context.insert(template)
        template.items = usable.enumerated().compactMap { index, entry in
            entry.food.map { MealTemplateItem(food: $0, grams: entry.grams, order: index) }
        }
        try? context.save()
        return template
    }

    /// Trägt eine gespeicherte Mahlzeit ein.
    @discardableResult
    static func apply(_ template: MealTemplate, to day: Date, mealType: MealType? = nil, now: Date = AppClock.now, in context: ModelContext) -> [MealEntry] {
        let date = entryDate(for: day, now: now)
        let type = mealType ?? template.mealType
        let created = template.sortedItems.compactMap { item -> MealEntry? in
            guard let food = item.food else { return nil }
            food.lastUsed = now
            let entry = MealEntry(date: date, mealType: type, food: food, grams: item.grams)
            context.insert(entry)
            return entry
        }
        template.lastUsed = now
        try? context.save()
        return created
    }

    /// Gespeicherte Mahlzeiten: passende Mahlzeit zuerst, dann zuletzt benutzte.
    nonisolated static func sorted(_ templates: [MealTemplate], preferring type: MealType?) -> [MealTemplate] {
        templates.sorted { lhs, rhs in
            if let type, (lhs.mealType == type) != (rhs.mealType == type) { return lhs.mealType == type }
            let l = lhs.lastUsed ?? lhs.createdAt
            let r = rhs.lastUsed ?? rhs.createdAt
            return l > r
        }
    }

    /// Kurzbeschreibung: „3 Lebensmittel · 540 kcal · 42 g Protein“.
    nonisolated static func summary(kcal: Double, protein: Double, count: Int) -> String {
        "\(count) Lebensmittel · \(Fmt.number(kcal)) kcal · \(Fmt.number(protein)) g Protein"
    }
}
