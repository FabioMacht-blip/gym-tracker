import Foundation

extension MealType {
    /// Vorschlag nach Uhrzeit: bis 10 Uhr Frühstück, bis 15 Uhr Mittag, bis 18 Uhr Snack, danach Abendessen.
    static func suggested(for date: Date, calendar: Calendar = .gym) -> MealType {
        switch calendar.component(.hour, from: date) {
        case 4..<10: .breakfast
        case 10..<15: .lunch
        case 15..<18: .snack
        default: .dinner
        }
    }
}

/// Nährwerte für eine bestimmte Menge.
struct Macros: Equatable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double

    static let zero = Macros(kcal: 0, protein: 0, carbs: 0, fat: 0)

    init(kcal: Double, protein: Double, carbs: Double, fat: Double) {
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    init(food: FoodItem, amount: Double) {
        let factor = amount / 100
        self.init(
            kcal: food.kcalPer100g * factor,
            protein: food.proteinPer100g * factor,
            carbs: food.carbsPer100g * factor,
            fat: food.fatPer100g * factor
        )
    }

    static func + (lhs: Macros, rhs: Macros) -> Macros {
        Macros(kcal: lhs.kcal + rhs.kcal, protein: lhs.protein + rhs.protein,
               carbs: lhs.carbs + rhs.carbs, fat: lhs.fat + rhs.fat)
    }
}

extension Array where Element == MealEntry {
    var macros: Macros {
        reduce(.zero) { $0 + Macros(kcal: $1.kcal, protein: $1.protein, carbs: $1.carbs, fat: $1.fat) }
    }
}

/// Suche in den gespeicherten Lebensmitteln.
enum FoodSearch {
    /// Treffer zur Eingabe: Favoriten und Wortanfänge zuerst, dann alphabetisch.
    static func results(_ foods: [FoodItem], query: String, limit: Int = 40) -> [FoodItem] {
        let needle = normalize(query)
        guard !needle.isEmpty else { return [] }
        let matches = foods.filter { food in
            let haystack = normalize(food.name + " " + food.brand)
            return needle.split(separator: " ").allSatisfy { haystack.contains($0) }
        }
        return matches.sorted { lhs, rhs in
            let lScore = score(lhs, needle: needle)
            let rScore = score(rhs, needle: needle)
            if lScore != rScore { return lScore > rScore }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        .prefix(limit)
        .map { $0 }
    }

    /// Zuletzt benutzte Lebensmittel (neueste zuerst).
    static func recent(_ foods: [FoodItem], limit: Int = 8) -> [FoodItem] {
        foods
            .filter { $0.lastUsed != nil }
            .sorted { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
            .prefix(limit)
            .map { $0 }
    }

    private static func score(_ food: FoodItem, needle: String) -> Int {
        let name = normalize(food.name)
        var score = 0
        if name.hasPrefix(needle) { score += 4 }
        if name.split(separator: " ").contains(where: { $0.hasPrefix(needle) }) { score += 2 }
        if food.isFavorite { score += 3 }
        if food.lastUsed != nil { score += 1 }
        return score
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Fmt.locale)
            .replacingOccurrences(of: "ß", with: "ss")
            .trimmingCharacters(in: .whitespaces)
    }
}
