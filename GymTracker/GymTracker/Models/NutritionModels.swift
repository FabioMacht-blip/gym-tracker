import Foundation
import SwiftData

@Model
final class FoodItem {
    var name: String = ""
    var kcalPer100g: Double = 0
    var proteinPer100g: Double = 0
    var carbsPer100g: Double = 0
    var fatPer100g: Double = 0
    var isFavorite: Bool = false
    var lastUsed: Date?
    /// EAN/GTIN der Verpackung, falls gescannt.
    var barcode: String?
    var brand: String = ""
    /// Getränk: Nährwerte pro 100 ml, Menge in ml.
    var isLiquid: Bool = false
    /// Typische Portion in g bzw. ml (z. B. 1 Riegel = 45 g).
    var servingGrams: Double?
    /// true = vom Nutzer angelegt oder gescannt, false = mitgelieferte Grundnahrungsmittel.
    var isCustom: Bool = true
    /// Wie das Produkt zuletzt gezählt wurde (`DrinkMode.rawValue`, leer = noch nie gewählt).
    /// Wird beim nächsten Scan wieder vorgeschlagen.
    var drinkModeRaw: String = ""
    /// Vom Nutzer als Creatin markiert (zusätzlich zur Erkennung am Namen).
    var creatineFlag: Bool = false

    init(name: String, kcal: Double, protein: Double, carbs: Double, fat: Double) {
        self.name = name
        self.kcalPer100g = kcal
        self.proteinPer100g = protein
        self.carbsPer100g = carbs
        self.fatPer100g = fat
    }

    var unit: String { isLiquid ? "ml" : "g" }

    var displayName: String { brand.isEmpty ? name : "\(name) · \(brand)" }

    /// Creatin-Produkt → zählt für die Tagesdosis statt als Mahlzeit bewertet zu werden.
    var isCreatine: Bool { creatineFlag || Creatine.looksLikeCreatine("\(name) \(brand)") }

    /// Nährwerte als reine Werte (für die Muskelaufbau-Bewertung).
    var nutrients: NutrientProfile {
        NutrientProfile(kcal: kcalPer100g, protein: proteinPer100g, carbs: carbsPer100g, fat: fatPer100g, isLiquid: isLiquid, name: name)
    }

    /// Getränk oder nahezu kalorienfrei (Wasser, Tee, Light-Getränke) → kann als Wasser zählen.
    var canCountAsWater: Bool { !isCreatine && (isLiquid || kcalPer100g <= 5) }

    /// Vorschlag beim Eintragen: Getränke zählen immer auch zum Wasser (v1.8, Wunsch des Nutzers) –
    /// kalorienfreie nur als Wasser, alle anderen als „Beides“. Gemerkt wird nur Wasser/Beides;
    /// ein früher gespeichertes „Essen“ (alter Standard) wird bei Getränken ignoriert.
    var suggestedDrinkMode: DrinkMode {
        guard canCountAsWater else { return .food }
        if let mode = DrinkMode(rawValue: drinkModeRaw), mode != .food { return mode }
        guard isLiquid else { return .food }
        return kcalPer100g <= 5 ? .water : .both
    }
}

/// Wohin ein Getränk gezählt wird.
enum DrinkMode: String, CaseIterable, Identifiable {
    /// Nur Kalorien/Makros (Mahlzeiten-Log).
    case food
    /// Nur Wasser-Ring, keine Kalorien (Wasser, Tee …).
    case water
    /// Beides: Nährwerte und Wasser (Saft, Milch, Iso-Getränk …).
    case both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "Essen"
        case .water: "Wasser"
        case .both: "Beides"
        }
    }

    var countsWater: Bool { self != .food }
    var countsFood: Bool { self != .water }
}

@Model
final class MealEntry {
    var date: Date = Date()
    var mealTypeRaw: String = MealType.snack.rawValue
    var food: FoodItem?
    var grams: Double = 100

    init(date: Date = .now, mealType: MealType, food: FoodItem, grams: Double) {
        self.date = date
        self.mealTypeRaw = mealType.rawValue
        self.food = food
        self.grams = grams
    }

    var mealType: MealType { MealType(rawValue: mealTypeRaw) ?? .snack }

    private var factor: Double { grams / 100 }
    var kcal: Double { (food?.kcalPer100g ?? 0) * factor }
    var protein: Double { (food?.proteinPer100g ?? 0) * factor }
    var carbs: Double { (food?.carbsPer100g ?? 0) * factor }
    var fat: Double { (food?.fatPer100g ?? 0) * factor }
}

@Model
final class WaterEntry {
    var date: Date = Date()
    var milliliters: Int = 250

    init(date: Date = .now, milliliters: Int) {
        self.date = date
        self.milliliters = milliliters
    }
}

/// Gespeicherte Mahlzeit (z. B. „Proteinfrühstück“) – mit einem Tipp komplett eintragen.
@Model
final class MealTemplate {
    var name: String = ""
    var mealTypeRaw: String = MealType.breakfast.rawValue
    var createdAt: Date = Date()
    var lastUsed: Date?

    @Relationship(deleteRule: .cascade, inverse: \MealTemplateItem.template)
    var items: [MealTemplateItem]? = []

    init(name: String, mealType: MealType, createdAt: Date = .now) {
        self.name = name
        self.mealTypeRaw = mealType.rawValue
        self.createdAt = createdAt
    }

    var mealType: MealType { MealType(rawValue: mealTypeRaw) ?? .snack }

    var sortedItems: [MealTemplateItem] {
        (items ?? []).filter { $0.food != nil }.sorted { $0.order < $1.order }
    }

    var kcal: Double { sortedItems.reduce(0) { $0 + ($1.food?.kcalPer100g ?? 0) * $1.grams / 100 } }
    var protein: Double { sortedItems.reduce(0) { $0 + ($1.food?.proteinPer100g ?? 0) * $1.grams / 100 } }
}

@Model
final class MealTemplateItem {
    var template: MealTemplate?
    var food: FoodItem?
    var grams: Double = 100
    var order: Int = 0

    init(food: FoodItem, grams: Double, order: Int) {
        self.food = food
        self.grams = grams
        self.order = order
    }
}
