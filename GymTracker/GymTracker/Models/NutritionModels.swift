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

    init(name: String, kcal: Double, protein: Double, carbs: Double, fat: Double) {
        self.name = name
        self.kcalPer100g = kcal
        self.proteinPer100g = protein
        self.carbsPer100g = carbs
        self.fatPer100g = fat
    }

    var unit: String { isLiquid ? "ml" : "g" }

    var displayName: String { brand.isEmpty ? name : "\(name) · \(brand)" }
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
