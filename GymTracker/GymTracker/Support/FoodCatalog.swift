import Foundation
import SwiftData

/// Mitgelieferte Grundnahrungsmittel ohne Verpackung (Durchschnittswerte pro 100 g bzw. 100 ml).
enum FoodCatalog {
    struct Basic {
        let name: String
        let kcal: Double
        let protein: Double
        let carbs: Double
        let fat: Double
        var serving: Double? = nil
        var liquid = false
    }

    static let basics: [Basic] = [
        // Getreide & Beilagen
        Basic(name: "Haferflocken", kcal: 372, protein: 13.5, carbs: 58.7, fat: 7, serving: 60),
        Basic(name: "Reis (gekocht)", kcal: 130, protein: 2.7, carbs: 28, fat: 0.3, serving: 200),
        Basic(name: "Reis (roh)", kcal: 350, protein: 7, carbs: 78, fat: 0.6, serving: 75),
        Basic(name: "Nudeln (gekocht)", kcal: 150, protein: 5.5, carbs: 30, fat: 0.9, serving: 250),
        Basic(name: "Nudeln (roh)", kcal: 355, protein: 12.5, carbs: 71, fat: 1.5, serving: 100),
        Basic(name: "Kartoffeln (gekocht)", kcal: 72, protein: 2, carbs: 15.6, fat: 0.1, serving: 250),
        Basic(name: "Süßkartoffel (gekocht)", kcal: 86, protein: 1.6, carbs: 20, fat: 0.1, serving: 200),
        Basic(name: "Vollkornbrot", kcal: 215, protein: 7, carbs: 39, fat: 1.5, serving: 50),
        Basic(name: "Brötchen", kcal: 260, protein: 8.5, carbs: 51, fat: 1.5, serving: 60),
        Basic(name: "Toastbrot", kcal: 260, protein: 8, carbs: 48, fat: 3.5, serving: 28),
        // Fleisch & Fisch
        Basic(name: "Hähnchenbrust (roh)", kcal: 110, protein: 23, carbs: 0, fat: 1.5, serving: 150),
        Basic(name: "Hähnchenbrust (gebraten)", kcal: 165, protein: 31, carbs: 0, fat: 3.6, serving: 150),
        Basic(name: "Putenbrust (roh)", kcal: 107, protein: 24, carbs: 0, fat: 1, serving: 150),
        Basic(name: "Rinderhack (roh)", kcal: 215, protein: 19, carbs: 0, fat: 15, serving: 125),
        Basic(name: "Rindersteak (roh)", kcal: 125, protein: 22, carbs: 0, fat: 4, serving: 200),
        Basic(name: "Lachs (roh)", kcal: 200, protein: 20, carbs: 0, fat: 13, serving: 125),
        Basic(name: "Thunfisch (Dose, Wasser)", kcal: 110, protein: 25, carbs: 0, fat: 1, serving: 130),
        // Eier & Milchprodukte
        Basic(name: "Ei", kcal: 155, protein: 13, carbs: 1.1, fat: 11, serving: 60),
        Basic(name: "Magerquark", kcal: 67, protein: 12, carbs: 4, fat: 0.3, serving: 250),
        Basic(name: "Skyr", kcal: 63, protein: 11, carbs: 4, fat: 0.2, serving: 150),
        Basic(name: "Griechischer Joghurt (10 %)", kcal: 122, protein: 4, carbs: 4, fat: 10, serving: 150),
        Basic(name: "Naturjoghurt (1,5 %)", kcal: 50, protein: 4, carbs: 5, fat: 1.5, serving: 150),
        Basic(name: "Hüttenkäse", kcal: 98, protein: 12, carbs: 2.6, fat: 4.3, serving: 200),
        Basic(name: "Gouda", kcal: 356, protein: 25, carbs: 0, fat: 28, serving: 30),
        Basic(name: "Mozzarella", kcal: 250, protein: 18, carbs: 1, fat: 19, serving: 125),
        Basic(name: "Milch (1,5 %)", kcal: 47, protein: 3.4, carbs: 4.9, fat: 1.5, serving: 250, liquid: true),
        Basic(name: "Milch (3,5 %)", kcal: 64, protein: 3.3, carbs: 4.8, fat: 3.5, serving: 250, liquid: true),
        Basic(name: "Whey-Protein (Pulver)", kcal: 380, protein: 78, carbs: 7, fat: 5, serving: 30),
        // Obst
        Basic(name: "Banane", kcal: 93, protein: 1.2, carbs: 20, fat: 0.2, serving: 120),
        Basic(name: "Apfel", kcal: 54, protein: 0.3, carbs: 12, fat: 0.2, serving: 150),
        Basic(name: "Orange", kcal: 47, protein: 1, carbs: 9, fat: 0.2, serving: 150),
        Basic(name: "Beeren (gemischt)", kcal: 45, protein: 1, carbs: 8, fat: 0.4, serving: 125),
        Basic(name: "Weintrauben", kcal: 70, protein: 0.7, carbs: 16, fat: 0.2, serving: 125),
        // Gemüse & Hülsenfrüchte
        Basic(name: "Brokkoli", kcal: 34, protein: 3, carbs: 3, fat: 0.4, serving: 200),
        Basic(name: "Paprika", kcal: 30, protein: 1, carbs: 5, fat: 0.3, serving: 150),
        Basic(name: "Tomate", kcal: 18, protein: 0.9, carbs: 2.6, fat: 0.2, serving: 100),
        Basic(name: "Gurke", kcal: 14, protein: 0.6, carbs: 2, fat: 0.1, serving: 150),
        Basic(name: "Salat (Blattsalat)", kcal: 15, protein: 1.3, carbs: 1.5, fat: 0.2, serving: 80),
        Basic(name: "Linsen (gekocht)", kcal: 116, protein: 9, carbs: 17, fat: 0.4, serving: 200),
        Basic(name: "Kichererbsen (gekocht)", kcal: 140, protein: 8, carbs: 20, fat: 2.5, serving: 150),
        Basic(name: "Avocado", kcal: 160, protein: 2, carbs: 2, fat: 15, serving: 80),
        // Fette, Nüsse, Sonstiges
        Basic(name: "Olivenöl", kcal: 884, protein: 0, carbs: 0, fat: 100, serving: 10),
        Basic(name: "Butter", kcal: 741, protein: 0.7, carbs: 0.6, fat: 82, serving: 10),
        Basic(name: "Erdnussbutter", kcal: 600, protein: 25, carbs: 13, fat: 49, serving: 20),
        Basic(name: "Mandeln", kcal: 600, protein: 21, carbs: 6, fat: 52, serving: 30),
        Basic(name: "Walnüsse", kcal: 660, protein: 15, carbs: 7, fat: 65, serving: 30),
        Basic(name: "Honig", kcal: 310, protein: 0.4, carbs: 76, fat: 0, serving: 20),
        Basic(name: "Zartbitterschokolade (70 %)", kcal: 580, protein: 8, carbs: 33, fat: 43, serving: 20),
        // Getränke
        Basic(name: "Orangensaft", kcal: 45, protein: 0.7, carbs: 9, fat: 0.2, serving: 250, liquid: true),
        Basic(name: "Cola", kcal: 42, protein: 0, carbs: 10.6, fat: 0, serving: 330, liquid: true),
        Basic(name: "Bier", kcal: 43, protein: 0.5, carbs: 3.6, fat: 0, serving: 500, liquid: true),
        Basic(name: "Kaffee mit Milch", kcal: 15, protein: 0.8, carbs: 1.2, fat: 0.7, serving: 250, liquid: true)
    ]

    /// Legt die Grundnahrungsmittel an, wenn noch keine mitgelieferten vorhanden sind.
    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        let descriptor = FetchDescriptor<FoodItem>(predicate: #Predicate { !$0.isCustom })
        let existing = (try? context.fetchCount(descriptor)) ?? 0
        guard existing == 0 else { return }
        for basic in basics {
            let item = FoodItem(name: basic.name, kcal: basic.kcal, protein: basic.protein, carbs: basic.carbs, fat: basic.fat)
            item.servingGrams = basic.serving
            item.isLiquid = basic.liquid
            item.isCustom = false
            context.insert(item)
        }
        try? context.save()
    }
}
