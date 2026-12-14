import Foundation
import SwiftData

/// Küche bzw. Art des Lokals (Filter in „Auswärts essen“).
enum Cuisine: String, CaseIterable, Identifiable {
    case doener, italian, fastfood, asian, german, mexican, bakery, healthy, drinks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .doener: "Döner & Türkisch"
        case .italian: "Italienisch"
        case .fastfood: "Burger & Imbiss"
        case .asian: "Asiatisch & Indisch"
        case .german: "Deutsch"
        case .mexican: "Mexikanisch"
        case .bakery: "Bäcker & Café"
        case .healthy: "Salat, Bowl & Steak"
        case .drinks: "Getränke"
        }
    }

    var shortTitle: String {
        switch self {
        case .doener: "Döner"
        case .italian: "Italienisch"
        case .fastfood: "Imbiss"
        case .asian: "Asiatisch"
        case .german: "Deutsch"
        case .mexican: "Mexikanisch"
        case .bakery: "Bäcker"
        case .healthy: "Salat & Steak"
        case .drinks: "Getränke"
        }
    }
}

/// Ein typisches Restaurant-Gericht mit Durchschnittswerten für eine normale Portion.
struct RestaurantDish: Identifiable, Equatable, Hashable {
    var name: String
    var cuisine: Cuisine
    /// Normale Portion in g bzw. ml.
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var liquid = false
    /// Getränk zählt auch zum Wasser (Alkohol nicht).
    var countsAsWater = true

    var id: String { name }

    /// Fettanteil an den Kalorien – je fetter, desto unsicherer (Öl, Sahne, Frittieren sieht man nicht).
    var fatShare: Double { kcal > 0 ? fat * 9 / kcal : 0 }

    /// Wie weit echte Werte typischerweise abweichen (±).
    var spread: Double {
        if liquid { return 0.1 }
        return fatShare > 0.45 ? 0.3 : 0.2
    }
}

/// Wie viel gegessen wurde.
enum PortionSize: String, CaseIterable, Identifiable {
    case half, small, normal, large

    var id: String { rawValue }

    var factor: Double {
        switch self {
        case .half: 0.5
        case .small: 0.75
        case .normal: 1
        case .large: 1.3
        }
    }

    var title: String {
        switch self {
        case .half: "Hälfte"
        case .small: "Klein"
        case .normal: "Normal"
        case .large: "Groß"
        }
    }
}

/// Geschätzte Werte einer Portion inkl. Spanne.
struct DishEstimate: Equatable {
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var low: Double
    var high: Double
}

/// „Auswärts essen“: Restaurant-Gerichte schätzen, wenn es keine Nährwerte gibt.
/// Werte = Durchschnitt typischer Restaurant-Portionen in Deutschland (Kalorien passen zu den Makros ±10 %).
enum EatingOut {
    /// Marke der angelegten Lebensmittel – so sieht man im Log, dass es eine Schätzung ist.
    static let brand = "Auswärts (geschätzt)"

    static let dishes: [RestaurantDish] = [
        .init(name: "Döner Kebab", cuisine: .doener, grams: 380, kcal: 760, protein: 38, carbs: 72, fat: 34),
        .init(name: "Dürüm Döner", cuisine: .doener, grams: 420, kcal: 820, protein: 40, carbs: 78, fat: 37),
        .init(name: "Dönerteller mit Pommes", cuisine: .doener, grams: 550, kcal: 1100, protein: 50, carbs: 92, fat: 58),
        .init(name: "Dönerbox mit Pommes", cuisine: .doener, grams: 400, kcal: 900, protein: 34, carbs: 78, fat: 50),
        .init(name: "Lahmacun mit Salat", cuisine: .doener, grams: 250, kcal: 460, protein: 20, carbs: 62, fat: 14),
        .init(name: "Falafel im Brot", cuisine: .doener, grams: 350, kcal: 660, protein: 20, carbs: 82, fat: 27),
        .init(name: "Pide mit Käse und Hack", cuisine: .doener, grams: 350, kcal: 820, protein: 36, carbs: 90, fat: 34),
        .init(name: "Köfte-Teller mit Reis", cuisine: .doener, grams: 500, kcal: 860, protein: 44, carbs: 82, fat: 38),
        .init(name: "Pizza Margherita", cuisine: .italian, grams: 380, kcal: 880, protein: 36, carbs: 112, fat: 30),
        .init(name: "Pizza Salami", cuisine: .italian, grams: 400, kcal: 1060, protein: 46, carbs: 112, fat: 47),
        .init(name: "Pizza Tonno", cuisine: .italian, grams: 420, kcal: 1000, protein: 56, carbs: 112, fat: 36),
        .init(name: "Pizza Prosciutto/Funghi", cuisine: .italian, grams: 420, kcal: 960, protein: 48, carbs: 112, fat: 35),
        .init(name: "Spaghetti Bolognese", cuisine: .italian, grams: 450, kcal: 700, protein: 32, carbs: 90, fat: 22),
        .init(name: "Spaghetti Carbonara", cuisine: .italian, grams: 400, kcal: 900, protein: 34, carbs: 86, fat: 46),
        .init(name: "Penne Arrabbiata", cuisine: .italian, grams: 400, kcal: 560, protein: 16, carbs: 96, fat: 12),
        .init(name: "Lasagne", cuisine: .italian, grams: 400, kcal: 650, protein: 34, carbs: 46, fat: 36),
        .init(name: "Pilzrisotto", cuisine: .italian, grams: 400, kcal: 620, protein: 14, carbs: 82, fat: 25),
        .init(name: "Tagliatelle Lachs-Sahne", cuisine: .italian, grams: 450, kcal: 900, protein: 36, carbs: 86, fat: 45),
        .init(name: "Tiramisu", cuisine: .italian, grams: 150, kcal: 420, protein: 7, carbs: 40, fat: 26),
        .init(name: "Burger (Restaurant)", cuisine: .fastfood, grams: 320, kcal: 800, protein: 42, carbs: 48, fat: 48),
        .init(name: "Hamburger (Fast Food)", cuisine: .fastfood, grams: 120, kcal: 300, protein: 15, carbs: 32, fat: 12),
        .init(name: "Doppel-Cheeseburger (Fast Food)", cuisine: .fastfood, grams: 230, kcal: 560, protein: 32, carbs: 40, fat: 30),
        .init(name: "Chicken-Burger (paniert)", cuisine: .fastfood, grams: 220, kcal: 520, protein: 24, carbs: 52, fat: 24),
        .init(name: "Pommes (mittel)", cuisine: .fastfood, grams: 115, kcal: 330, protein: 4, carbs: 42, fat: 16),
        .init(name: "Pommes (groß)", cuisine: .fastfood, grams: 150, kcal: 440, protein: 5, carbs: 56, fat: 21),
        .init(name: "Chicken Nuggets (9 Stück)", cuisine: .fastfood, grams: 160, kcal: 420, protein: 24, carbs: 26, fat: 24),
        .init(name: "Currywurst mit Pommes", cuisine: .fastfood, grams: 400, kcal: 860, protein: 22, carbs: 76, fat: 51),
        .init(name: "Hotdog", cuisine: .fastfood, grams: 150, kcal: 380, protein: 13, carbs: 34, fat: 21),
        .init(name: "Chicken-Wrap", cuisine: .fastfood, grams: 250, kcal: 550, protein: 30, carbs: 56, fat: 22),
        .init(name: "Gebratene Nudeln mit Hähnchen", cuisine: .asian, grams: 450, kcal: 760, protein: 34, carbs: 96, fat: 26),
        .init(name: "Gebratener Reis mit Ei", cuisine: .asian, grams: 400, kcal: 660, protein: 18, carbs: 96, fat: 22),
        .init(name: "Ente süß-sauer mit Reis", cuisine: .asian, grams: 500, kcal: 1000, protein: 34, carbs: 120, fat: 43),
        .init(name: "Hähnchen süß-sauer mit Reis", cuisine: .asian, grams: 500, kcal: 860, protein: 34, carbs: 126, fat: 23),
        .init(name: "Thai-Curry mit Reis", cuisine: .asian, grams: 500, kcal: 860, protein: 34, carbs: 90, fat: 39),
        .init(name: "Sushi (12 Stück, Maki/Nigiri)", cuisine: .asian, grams: 300, kcal: 500, protein: 20, carbs: 90, fat: 6),
        .init(name: "Inside-Out-Rolls (8 Stück)", cuisine: .asian, grams: 250, kcal: 560, protein: 16, carbs: 70, fat: 23),
        .init(name: "Ramen", cuisine: .asian, grams: 650, kcal: 700, protein: 34, carbs: 80, fat: 26),
        .init(name: "Pho mit Rind", cuisine: .asian, grams: 650, kcal: 460, protein: 30, carbs: 60, fat: 10),
        .init(name: "Poke Bowl", cuisine: .asian, grams: 450, kcal: 660, protein: 34, carbs: 80, fat: 22),
        .init(name: "Frühlingsrollen (4 Stück)", cuisine: .asian, grams: 160, kcal: 380, protein: 8, carbs: 40, fat: 21),
        .init(name: "Butter Chicken mit Reis", cuisine: .asian, grams: 500, kcal: 960, protein: 40, carbs: 96, fat: 45),
        .init(name: "Naan-Brot", cuisine: .asian, grams: 90, kcal: 260, protein: 8, carbs: 45, fat: 5),
        .init(name: "Schnitzel mit Pommes", cuisine: .german, grams: 450, kcal: 1100, protein: 46, carbs: 86, fat: 62),
        .init(name: "Jägerschnitzel mit Spätzle", cuisine: .german, grams: 550, kcal: 1150, protein: 48, carbs: 96, fat: 62),
        .init(name: "Schweinebraten mit Knödel", cuisine: .german, grams: 550, kcal: 1000, protein: 52, carbs: 70, fat: 55),
        .init(name: "Bratwurst mit Kartoffelsalat", cuisine: .german, grams: 400, kcal: 800, protein: 24, carbs: 50, fat: 56),
        .init(name: "Käsespätzle", cuisine: .german, grams: 400, kcal: 900, protein: 34, carbs: 80, fat: 49),
        .init(name: "Leberkäse-Semmel", cuisine: .german, grams: 200, kcal: 560, protein: 20, carbs: 46, fat: 33),
        .init(name: "Rinderroulade mit Rotkohl und Kartoffeln", cuisine: .german, grams: 550, kcal: 860, protein: 50, carbs: 60, fat: 44),
        .init(name: "Flammkuchen", cuisine: .german, grams: 350, kcal: 760, protein: 22, carbs: 80, fat: 38),
        .init(name: "Gulaschsuppe", cuisine: .german, grams: 400, kcal: 350, protein: 25, carbs: 20, fat: 19),
        .init(name: "Burrito", cuisine: .mexican, grams: 400, kcal: 860, protein: 40, carbs: 100, fat: 32),
        .init(name: "Tacos (3 Stück)", cuisine: .mexican, grams: 300, kcal: 600, protein: 30, carbs: 50, fat: 31),
        .init(name: "Nachos mit Käse", cuisine: .mexican, grams: 250, kcal: 700, protein: 20, carbs: 70, fat: 38),
        .init(name: "Quesadilla", cuisine: .mexican, grams: 250, kcal: 660, protein: 30, carbs: 50, fat: 37),
        .init(name: "Chili con Carne mit Reis", cuisine: .mexican, grams: 500, kcal: 700, protein: 40, carbs: 86, fat: 21),
        .init(name: "Belegtes Brötchen", cuisine: .bakery, grams: 130, kcal: 330, protein: 16, carbs: 38, fat: 12),
        .init(name: "Laugenbrezel mit Butter", cuisine: .bakery, grams: 110, kcal: 340, protein: 8, carbs: 55, fat: 10),
        .init(name: "Croissant", cuisine: .bakery, grams: 60, kcal: 240, protein: 5, carbs: 27, fat: 13),
        .init(name: "Schoko-Croissant", cuisine: .bakery, grams: 80, kcal: 320, protein: 6, carbs: 35, fat: 17),
        .init(name: "Stück Kuchen", cuisine: .bakery, grams: 120, kcal: 350, protein: 7, carbs: 42, fat: 17),
        .init(name: "Cappuccino (groß)", cuisine: .bakery, grams: 300, kcal: 120, protein: 6, carbs: 9, fat: 6, liquid: true),
        .init(name: "Latte Macchiato", cuisine: .bakery, grams: 400, kcal: 180, protein: 10, carbs: 15, fat: 8, liquid: true),
        .init(name: "Caesar Salad mit Hähnchen", cuisine: .healthy, grams: 400, kcal: 600, protein: 40, carbs: 20, fat: 40),
        .init(name: "Gemischter Salat mit Dressing", cuisine: .healthy, grams: 300, kcal: 250, protein: 5, carbs: 15, fat: 19),
        .init(name: "Bowl mit Hähnchen und Reis", cuisine: .healthy, grams: 500, kcal: 700, protein: 46, carbs: 80, fat: 20),
        .init(name: "Steak mit Beilage", cuisine: .healthy, grams: 500, kcal: 1000, protein: 60, carbs: 60, fat: 56),
        .init(name: "Lachs mit Gemüse und Reis", cuisine: .healthy, grams: 500, kcal: 760, protein: 40, carbs: 66, fat: 34),
        .init(name: "Cola (0,4 l)", cuisine: .drinks, grams: 400, kcal: 168, protein: 0, carbs: 42, fat: 0, liquid: true),
        .init(name: "Apfelschorle (0,4 l)", cuisine: .drinks, grams: 400, kcal: 100, protein: 0, carbs: 24, fat: 0, liquid: true),
        .init(name: "Bier (0,5 l)", cuisine: .drinks, grams: 500, kcal: 210, protein: 2.5, carbs: 16, fat: 0, liquid: true, countsAsWater: false),
        .init(name: "Weißwein (0,2 l)", cuisine: .drinks, grams: 200, kcal: 166, protein: 0, carbs: 5, fat: 0, liquid: true, countsAsWater: false),
        .init(name: "Aperol Spritz", cuisine: .drinks, grams: 250, kcal: 200, protein: 0, carbs: 22, fat: 0, liquid: true, countsAsWater: false)
    ]

    /// Was oft dazukommt und gern vergessen wird.
    static let extras: [RestaurantDish] = [
        .init(name: "Extra Soße / Dressing", cuisine: .fastfood, grams: 30, kcal: 120, protein: 0.5, carbs: 3, fat: 12),
        .init(name: "Pommes als Beilage", cuisine: .fastfood, grams: 150, kcal: 440, protein: 5, carbs: 56, fat: 21),
        .init(name: "Brot / Brotkorb", cuisine: .italian, grams: 80, kcal: 210, protein: 6, carbs: 40, fat: 2.5),
        .init(name: "Nachtisch (Eis, 2 Kugeln)", cuisine: .bakery, grams: 120, kcal: 250, protein: 4, carbs: 30, fat: 13)
    ]

    static func dish(named name: String) -> RestaurantDish? {
        dishes.first { $0.name == name } ?? extras.first { $0.name == name }
    }

    /// Suche über Name und Küche (Groß-/Kleinschreibung egal), sonst alle der gewählten Küche.
    static func search(_ query: String, cuisine: Cuisine? = nil) -> [RestaurantDish] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        return dishes.filter { dish in
            if let cuisine, dish.cuisine != cuisine { return false }
            guard !words.isEmpty else { return true }
            let text = "\(dish.name) \(dish.cuisine.title)".lowercased()
            return words.allSatisfy { text.contains($0) }
        }
    }

    /// Passende Restaurant-Gerichte zu einem Foto-Vorschlag („Pizza“ → alle Pizzen).
    static func related(toPhotoGuess name: String) -> [RestaurantDish] {
        let lower = name.lowercased()
        let keywords: [(String, [String])] = [
            ("pizza", ["pizza"]), ("burger", ["burger"]), ("pommes", ["pommes", "currywurst"]),
            ("sushi", ["sushi", "rolls"]), ("nudeln", ["spaghetti", "penne", "tagliatelle", "nudeln", "ramen"]),
            ("lasagne", ["lasagne"]), ("wrap", ["burrito", "dürüm", "wrap"]), ("burrito", ["burrito", "dürüm"]),
            ("taco", ["tacos", "nachos"]), ("curry", ["curry", "butter chicken"]), ("suppe", ["ramen", "pho", "suppe"]),
            ("salat", ["salat", "salad", "bowl"]), ("steak", ["steak", "schnitzel"]), ("fisch", ["lachs"]),
            ("sandwich", ["brötchen", "semmel", "döner"]), ("hotdog", ["hotdog", "bratwurst"]),
            ("hähnchen", ["hähnchen", "chicken", "nuggets"]), ("reis", ["reis"]), ("kuchen", ["kuchen", "tiramisu"]),
            ("croissant", ["croissant"]), ("brezel", ["brezel"]), ("kaffee", ["cappuccino", "latte"])
        ]
        var result: [RestaurantDish] = []
        for (key, targets) in keywords where lower.contains(key) {
            for dish in dishes where targets.contains(where: { dish.name.lowercased().contains($0) }) && !result.contains(dish) {
                result.append(dish)
            }
        }
        return result
    }

    static func estimate(_ dish: RestaurantDish, portion: PortionSize = .normal) -> DishEstimate {
        let f = portion.factor
        let kcal = dish.kcal * f
        return DishEstimate(
            grams: (dish.grams * f).rounded(),
            kcal: kcal.rounded(),
            protein: dish.protein * f,
            carbs: dish.carbs * f,
            fat: dish.fat * f,
            low: roundTo10(kcal * (1 - dish.spread)),
            high: roundTo10(kcal * (1 + dish.spread))
        )
    }

    /// Summe aus Gericht und Extras (Spannen addieren sich).
    static func total(_ dish: RestaurantDish, portion: PortionSize, extras: [RestaurantDish]) -> DishEstimate {
        var sum = estimate(dish, portion: portion)
        for extra in extras {
            let part = estimate(extra)
            sum.kcal += part.kcal
            sum.protein += part.protein
            sum.carbs += part.carbs
            sum.fat += part.fat
            sum.low += part.low
            sum.high += part.high
        }
        return sum
    }

    private static func roundTo10(_ value: Double) -> Double { (value / 10).rounded() * 10 }

    /// Vorhandenes Lebensmittel zum Gericht holen oder anlegen (Werte pro 100 g/ml).
    @MainActor
    static func foodItem(for dish: RestaurantDish, in context: ModelContext) -> FoodItem {
        let name = dish.name
        let brandName = Self.brand
        let descriptor = FetchDescriptor<FoodItem>(predicate: #Predicate { $0.name == name && $0.brand == brandName })
        if let existing = try? context.fetch(descriptor).first { return existing }
        let factor = 100 / dish.grams
        let item = FoodItem(name: dish.name, kcal: (dish.kcal * factor * 10).rounded() / 10,
                            protein: (dish.protein * factor * 10).rounded() / 10,
                            carbs: (dish.carbs * factor * 10).rounded() / 10,
                            fat: (dish.fat * factor * 10).rounded() / 10)
        item.brand = brandName
        item.servingGrams = dish.grams
        item.isLiquid = dish.liquid
        item.isCustom = true
        if dish.liquid { item.drinkModeRaw = dish.countsAsWater ? DrinkMode.both.rawValue : DrinkMode.food.rawValue }
        context.insert(item)
        return item
    }

    /// Trägt Gericht + Extras ein (Getränke ohne Alkohol auch als Wasser). Gibt die neuen Einträge zurück.
    @MainActor
    @discardableResult
    static func log(_ dish: RestaurantDish, portion: PortionSize, extras: [RestaurantDish] = [], mealType: MealType,
                    date: Date, in context: ModelContext) -> [any PersistentModel] {
        var created: [any PersistentModel] = []
        let main = estimate(dish, portion: portion)
        let food = foodItem(for: dish, in: context)
        food.lastUsed = date
        let entry = MealEntry(date: date, mealType: mealType, food: food, grams: main.grams)
        context.insert(entry)
        created.append(entry)
        if dish.liquid && dish.countsAsWater {
            let water = WaterEntry(date: date, milliliters: Int(main.grams))
            context.insert(water)
            created.append(water)
        }
        for extra in extras {
            let item = foodItem(for: extra, in: context)
            item.lastUsed = date
            let extraEntry = MealEntry(date: date, mealType: mealType, food: item, grams: extra.grams)
            context.insert(extraEntry)
            created.append(extraEntry)
        }
        try? context.save()
        return created
    }

    /// Faustregeln zum Nachprüfen, wenn man nicht weiß, was drin ist.
    struct HandRule: Identifiable {
        var icon: String
        var title: String
        var text: String
        var id: String { title }
    }

    static let handRules: [HandRule] = [
        HandRule(icon: "hand.raised.fill", title: "Handfläche = Fleisch/Fisch", text: "So groß und dick wie deine Handfläche ≈ 120–150 g, rund 30 g Protein."),
        HandRule(icon: "hand.thumbsup.fill", title: "Faust = Beilage", text: "Reis, Nudeln, Kartoffeln oder Pommes in Faustgröße ≈ 150 g gekocht, rund 200 kcal."),
        HandRule(icon: "hand.point.up.fill", title: "Daumen = Fett", text: "Ein Daumen Öl, Butter, Mayo oder Käse ≈ 1 EL ≈ 100 kcal."),
        HandRule(icon: "drop.fill", title: "Glänzt es? Dann ist Öl drin", text: "Frittiertes, Sahnesoßen und glänzendes Gemüse → lieber „Groß“ wählen.")
    ]
}
