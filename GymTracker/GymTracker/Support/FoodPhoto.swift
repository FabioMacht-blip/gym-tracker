import Foundation

// MARK: - Text aus dem Foto

/// Ein erkannter Textblock (Vision-Koordinaten: 0…1, Ursprung unten links).
struct TextBox: Equatable {
    var text: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var midY: Double { y + height / 2 }
}

enum TextLayout {
    /// Fasst Textblöcke zu Zeilen zusammen (oben → unten, links → rechts).
    /// Nährwerttabellen werden oft als getrennte Zellen erkannt („Fett“ | „9,0 g“).
    static func rows(_ boxes: [TextBox]) -> [String] {
        let sorted = boxes.sorted { $0.midY > $1.midY }
        var rows: [[TextBox]] = []
        for box in sorted {
            if let last = rows.last, let reference = last.first {
                let tolerance = 0.5 * min(reference.height, box.height)
                let rowMid = last.map(\.midY).reduce(0, +) / Double(last.count)
                if abs(box.midY - rowMid) <= tolerance {
                    rows[rows.count - 1].append(box)
                    continue
                }
            }
            rows.append([box])
        }
        return rows.map { row in
            row.sorted { $0.x < $1.x }.map(\.text).joined(separator: "  ")
        }
    }

    /// Größter Text ohne Ziffern – meist der Produktname auf der Verpackung.
    static func productName(_ boxes: [TextBox]) -> String? {
        let ignored = ["nährwert", "naehrwert", "zutaten", "ingredients", "nutrition", "energie", "brennwert", "mindestens", "haltbar"]
        return boxes
            .filter { box in
                let text = box.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let lower = text.lowercased()
                return (3...40).contains(text.count)
                    && text.rangeOfCharacter(from: .decimalDigits) == nil
                    && text.rangeOfCharacter(from: .letters) != nil
                    && !ignored.contains { lower.contains($0) }
            }
            .max { $0.height < $1.height }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}

// MARK: - Nährwerttabelle

struct ParsedLabel: Equatable {
    var kcal: Double
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var isLiquid: Bool
    var servingGrams: Double?
    /// kcal standen nicht auf dem Etikett, sondern wurden aus den Makros berechnet.
    var kcalFromMacros: Bool

    var foundCount: Int { [protein, carbs, fat].compactMap { $0 }.count }
}

/// Liest Nährwerte pro 100 g/ml aus dem Text einer Nährwerttabelle (deutsch/englisch).
enum NutritionLabelParser {
    private static let excluded = [
        "davon", "gesättigt", "gesattigt", "gesaettigt", "fettsäure", "fettsaure", "fettsaeure",
        "saturate", "zucker", "sugar", "ungesättigt", "mehrfach", "einfach", "ballast", "fibre", "fiber"
    ]
    static let fatKeys = ["fett", "fat", "lipide"]
    static let carbKeys = ["kohlenhydrat", "kohlehydrat", "carbohydrate", "carbs", "glucides"]
    static let proteinKeys = ["eiweiß", "eiweiss", "eiweis", "protein", "proteine", "eiwei"]

    static func parse(rows: [String]) -> ParsedLabel? {
        let lowerRows = rows.map { $0.lowercased() }
        let all = lowerRows.joined(separator: "\n")

        var kcal = firstNumber(in: all, before: "kcal")
        if kcal == nil, let kj = firstNumber(in: all, before: "kj") {
            kcal = kj / 4.184
        }
        if let value = kcal, value > 950 { kcal = nil } // vermutlich kJ falsch gelesen

        let fat = macro(fatKeys, rows: lowerRows)
        let carbs = macro(carbKeys, rows: lowerRows)
        let protein = macro(proteinKeys, rows: lowerRows)
        let macros = [fat, carbs, protein].compactMap { $0 }
        guard (kcal != nil && !macros.isEmpty) || macros.count >= 2 else { return nil }
        guard macros.allSatisfy({ $0 <= 100 }), macros.reduce(0, +) <= 105 else { return nil }

        let fromMacros = kcal == nil
        let energy = kcal ?? ((protein ?? 0) * 4 + (carbs ?? 0) * 4 + (fat ?? 0) * 9)
        let hasMl = all.range(of: #"100\s*ml"#, options: .regularExpression) != nil
        let hasG = all.range(of: #"100\s*g\b"#, options: .regularExpression) != nil
        return ParsedLabel(
            kcal: energy.rounded(),
            protein: protein,
            carbs: carbs,
            fat: fat,
            isLiquid: hasMl && !hasG,
            servingGrams: serving(in: all),
            kcalFromMacros: fromMacros
        )
    }

    /// Erste Zahl direkt vor einer Einheit, z. B. „250 kcal“ → 250.
    static func firstNumber(in text: String, before unit: String) -> Double? {
        let pattern = #"(\d+(?:[.,]\d+)?)\s*"# + NSRegularExpression.escapedPattern(for: unit)
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        return number(in: String(text[range]))
    }

    /// Wert hinter einem Stichwort in derselben Zeile (erste Spalte = pro 100 g), sonst in der nächsten Zeile.
    static func macro(_ keys: [String], rows: [String]) -> Double? {
        for (index, row) in rows.enumerated() {
            guard let key = keys.first(where: { row.contains($0) }),
                  !excluded.contains(where: { row.contains($0) }),
                  let keyRange = row.range(of: key) else { continue }
            let rest = String(row[keyRange.upperBound...])
            if let value = gramValue(in: rest) { return value }
            if index + 1 < rows.count {
                let next = rows[index + 1]
                let isOtherKey = (fatKeys + carbKeys + proteinKeys).contains { next.contains($0) }
                if !isOtherKey, let value = gramValue(in: next) { return value }
            }
        }
        return nil
    }

    /// Erste Mengenangabe in Gramm („9,0 g“, „<0,5 g“, „12g“); kJ/kcal/% werden übersprungen.
    static func gramValue(in text: String) -> Double? {
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(kcal|kj|%|mg|g)?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let unitRange = match.range(at: 2)
            let unit = unitRange.location == NSNotFound ? "" : ns.substring(with: unitRange)
            guard let value = Double(ns.substring(with: match.range(at: 1)).replacingOccurrences(of: ",", with: ".")) else { continue }
            switch unit {
            case "kcal", "kj", "%": continue
            case "mg": return value / 1000
            default: return value
            }
        }
        return nil
    }

    /// Portionsgröße, z. B. „pro Portion (30 g)“ oder „1 Riegel = 45 g“.
    static func serving(in text: String) -> Double? {
        let pattern = #"(portion|serving|riegel|stück|stueck|scheibe|glas|becher|flasche|packung)\D{0,14}?(\d+(?:[.,]\d+)?)\s*(g|ml)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let value = Double(ns.substring(with: match.range(at: 2)).replacingOccurrences(of: ",", with: "."))
        guard let value, value > 0, value != 100 else { return nil }
        return value
    }

    private static func number(in text: String) -> Double? {
        guard let range = text.range(of: #"\d+(?:[.,]\d+)?"#, options: .regularExpression) else { return nil }
        return Double(text[range].replacingOccurrences(of: ",", with: "."))
    }
}

// MARK: - Essen erkennen

/// Ein Vorschlag aus der Bilderkennung mit Nährwerten pro 100 g und typischer Portion.
struct FoodGuess: Identifiable, Equatable {
    var name: String
    var confidence: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var serving: Double
    var isLiquid: Bool
    /// Steht so in den mitgelieferten Grundnahrungsmitteln.
    var isCatalog: Bool

    var id: String { name }
    var portionKcal: Double { kcal * serving / 100 }
}

/// Ordnet die Bildklassen von Apple Vision (englische Kennungen) Lebensmitteln zu.
enum FoodPhotoMatcher {
    /// Gerichte, die es nicht als Grundnahrungsmittel gibt (Durchschnittswerte, typische Portion).
    static let dishes: [FoodCatalog.Basic] = [
        .init(name: "Pizza", kcal: 266, protein: 11, carbs: 33, fat: 10, serving: 350),
        .init(name: "Burger", kcal: 250, protein: 13, carbs: 24, fat: 11, serving: 220),
        .init(name: "Pommes frites", kcal: 312, protein: 3.4, carbs: 41, fat: 15, serving: 150),
        .init(name: "Hotdog", kcal: 250, protein: 10, carbs: 22, fat: 14, serving: 150),
        .init(name: "Sandwich", kcal: 240, protein: 11, carbs: 28, fat: 9, serving: 180),
        .init(name: "Wrap / Burrito", kcal: 206, protein: 9, carbs: 25, fat: 8, serving: 300),
        .init(name: "Taco", kcal: 210, protein: 9, carbs: 20, fat: 10, serving: 150),
        .init(name: "Sushi", kcal: 150, protein: 6, carbs: 28, fat: 1.5, serving: 250),
        .init(name: "Nudeln mit Soße", kcal: 140, protein: 5.5, carbs: 20, fat: 4, serving: 350),
        .init(name: "Lasagne", kcal: 150, protein: 8, carbs: 14, fat: 7, serving: 350),
        .init(name: "Suppe", kcal: 50, protein: 2.5, carbs: 6, fat: 2, serving: 350),
        .init(name: "Curry mit Reis", kcal: 140, protein: 6, carbs: 18, fat: 5, serving: 400),
        .init(name: "Salat mit Dressing", kcal: 90, protein: 2, carbs: 5, fat: 7, serving: 250),
        .init(name: "Steak (gebraten)", kcal: 220, protein: 27, carbs: 0, fat: 12, serving: 200),
        .init(name: "Fisch (gebraten)", kcal: 180, protein: 22, carbs: 3, fat: 9, serving: 150),
        .init(name: "Garnelen", kcal: 99, protein: 24, carbs: 0.2, fat: 0.3, serving: 120),
        .init(name: "Kuchen", kcal: 370, protein: 5, carbs: 50, fat: 17, serving: 100),
        .init(name: "Muffin", kcal: 400, protein: 5, carbs: 50, fat: 20, serving: 80),
        .init(name: "Keks", kcal: 480, protein: 6, carbs: 65, fat: 22, serving: 30),
        .init(name: "Donut", kcal: 450, protein: 5, carbs: 51, fat: 25, serving: 60),
        .init(name: "Croissant", kcal: 406, protein: 8, carbs: 45, fat: 21, serving: 60),
        .init(name: "Brezel", kcal: 340, protein: 9, carbs: 70, fat: 2, serving: 90),
        .init(name: "Pfannkuchen / Waffel", kcal: 230, protein: 6, carbs: 28, fat: 10, serving: 150),
        .init(name: "Eis", kcal: 207, protein: 3.5, carbs: 24, fat: 11, serving: 100),
        .init(name: "Müsli / Cornflakes", kcal: 370, protein: 9, carbs: 70, fat: 5, serving: 50),
        .init(name: "Porridge (mit Milch)", kcal: 110, protein: 4.5, carbs: 16, fat: 3, serving: 300),
        .init(name: "Popcorn", kcal: 480, protein: 9, carbs: 58, fat: 23, serving: 40),
        .init(name: "Gummibärchen", kcal: 340, protein: 6, carbs: 77, fat: 0.5, serving: 30),
        .init(name: "Erdnüsse", kcal: 590, protein: 25, carbs: 12, fat: 49, serving: 30),
        .init(name: "Karotte", kcal: 41, protein: 0.9, carbs: 7.6, fat: 0.2, serving: 100),
        .init(name: "Champignons", kcal: 22, protein: 3.1, carbs: 0.6, fat: 0.3, serving: 100),
        .init(name: "Mais", kcal: 86, protein: 3.3, carbs: 16, fat: 1.2, serving: 150),
        .init(name: "Birne", kcal: 57, protein: 0.4, carbs: 12, fat: 0.1, serving: 150),
        .init(name: "Kiwi", kcal: 61, protein: 1.1, carbs: 11, fat: 0.5, serving: 75),
        .init(name: "Mango", kcal: 60, protein: 0.8, carbs: 13, fat: 0.4, serving: 200),
        .init(name: "Ananas", kcal: 50, protein: 0.5, carbs: 12, fat: 0.1, serving: 150),
        .init(name: "Melone", kcal: 30, protein: 0.6, carbs: 7, fat: 0.2, serving: 300),
        .init(name: "Pfirsich", kcal: 39, protein: 0.9, carbs: 8, fat: 0.3, serving: 150),
        .init(name: "Kirschen", kcal: 63, protein: 1, carbs: 14, fat: 0.2, serving: 125),
        .init(name: "Wein", kcal: 83, protein: 0.1, carbs: 2.6, fat: 0, serving: 200, liquid: true),
        .init(name: "Tee (ungesüßt)", kcal: 1, protein: 0, carbs: 0.2, fat: 0, serving: 250, liquid: true),
        .init(name: "Smoothie", kcal: 60, protein: 1, carbs: 13, fat: 0.3, serving: 300, liquid: true)
    ]

    /// Vision-Kennung → Name (Grundnahrungsmittel oder Gericht).
    static let mapping: [String: String] = [
        "pizza": "Pizza", "hamburger": "Burger", "cheeseburger": "Burger", "burger": "Burger",
        "french_fries": "Pommes frites", "fries": "Pommes frites", "hotdog": "Hotdog", "hot_dog": "Hotdog",
        "sandwich": "Sandwich", "burrito": "Wrap / Burrito", "wrap": "Wrap / Burrito", "taco": "Taco",
        "sushi": "Sushi", "sashimi": "Sushi", "spaghetti": "Nudeln mit Soße", "pasta": "Nudeln mit Soße",
        "noodles": "Nudeln mit Soße", "ramen": "Suppe", "lasagna": "Lasagne", "soup": "Suppe", "curry": "Curry mit Reis",
        "salad": "Salat mit Dressing", "steak": "Steak (gebraten)", "meat": "Steak (gebraten)",
        "fish": "Fisch (gebraten)", "shrimp": "Garnelen", "salmon": "Lachs (roh)", "chicken": "Hähnchenbrust (gebraten)",
        "cake": "Kuchen", "cheesecake": "Kuchen", "pie": "Kuchen", "cupcake": "Muffin", "muffin": "Muffin",
        "cookie": "Keks", "biscuit": "Keks", "donut": "Donut", "doughnut": "Donut", "croissant": "Croissant",
        "pretzel": "Brezel", "pancake": "Pfannkuchen / Waffel", "waffle": "Pfannkuchen / Waffel", "crepe": "Pfannkuchen / Waffel",
        "ice_cream": "Eis", "gelato": "Eis", "cereal": "Müsli / Cornflakes", "oatmeal": "Porridge (mit Milch)",
        "porridge": "Porridge (mit Milch)", "popcorn": "Popcorn", "candy": "Gummibärchen", "gummy": "Gummibärchen",
        "peanut": "Erdnüsse", "carrot": "Karotte", "mushroom": "Champignons", "corn": "Mais",
        "pear": "Birne", "kiwi": "Kiwi", "mango": "Mango", "pineapple": "Ananas", "watermelon": "Melone",
        "melon": "Melone", "peach": "Pfirsich", "cherry": "Kirschen", "wine": "Wein", "tea": "Tee (ungesüßt)",
        "smoothie": "Smoothie",
        // Grundnahrungsmittel
        "banana": "Banane", "apple": "Apfel", "orange": "Orange", "grape": "Weintrauben",
        "strawberry": "Beeren (gemischt)", "blueberry": "Beeren (gemischt)", "raspberry": "Beeren (gemischt)",
        "blackberry": "Beeren (gemischt)", "berry": "Beeren (gemischt)", "broccoli": "Brokkoli",
        "bell_pepper": "Paprika", "pepper_veggie": "Paprika", "tomato": "Tomate", "cucumber": "Gurke",
        "lettuce": "Salat (Blattsalat)", "avocado": "Avocado", "potato": "Kartoffeln (gekocht)",
        "sweet_potato": "Süßkartoffel (gekocht)", "rice": "Reis (gekocht)", "bread": "Vollkornbrot",
        "baguette": "Brötchen", "bagel": "Brötchen", "bun": "Brötchen", "toast": "Toastbrot",
        "egg": "Ei", "omelet": "Ei", "cheese": "Gouda", "mozzarella": "Mozzarella", "yogurt": "Naturjoghurt (1,5 %)",
        "milk": "Milch (1,5 %)", "coffee": "Kaffee mit Milch", "cappuccino": "Kaffee mit Milch", "latte": "Kaffee mit Milch",
        "beer": "Bier", "juice": "Orangensaft", "orange_juice": "Orangensaft", "soda": "Cola", "cola": "Cola",
        "chocolate": "Zartbitterschokolade (70 %)", "almond": "Mandeln", "walnut": "Walnüsse", "nut": "Mandeln",
        "honey": "Honig", "butter": "Butter", "peanut_butter": "Erdnussbutter", "lentil": "Linsen (gekocht)",
        "chickpea": "Kichererbsen (gekocht)", "hummus": "Kichererbsen (gekocht)", "oats": "Haferflocken"
    ]

    /// Kennungen, die nur „irgendein Essen“ bedeuten.
    static let generic: Set<String> = [
        "food", "meal", "dish", "fruit", "vegetable", "dessert", "baked_goods", "drink", "beverage",
        "snack", "sweet", "produce", "cuisine", "plate", "bowl", "breakfast", "lunch", "dinner"
    ]

    static func target(for identifier: String) -> String? {
        let key = identifier.lowercased().replacingOccurrences(of: " ", with: "_")
        if let direct = mapping[key] { return direct }
        // „green_apple“, „pizza_slice“ … → einzelne Wörter prüfen (längste zuerst, „peanut_butter“ vor „butter“).
        let words = key.split(separator: "_").map(String.init)
        for size in stride(from: words.count, through: 1, by: -1) {
            for start in 0...(words.count - size) {
                let part = words[start..<(start + size)].joined(separator: "_")
                if let match = mapping[part] { return match }
            }
        }
        return nil
    }

    static func food(named name: String) -> (basic: FoodCatalog.Basic, isCatalog: Bool)? {
        if let basic = FoodCatalog.basics.first(where: { $0.name == name }) { return (basic, true) }
        if let dish = dishes.first(where: { $0.name == name }) { return (dish, false) }
        return nil
    }

    /// Bis zu `limit` Vorschläge, beste zuerst. Unsichere Klassen (< 8 %) zählen nicht.
    static func guesses(_ classifications: [(identifier: String, confidence: Double)], limit: Int = 3) -> [FoodGuess] {
        var best: [String: Double] = [:]
        for item in classifications where item.confidence >= 0.08 {
            guard let name = target(for: item.identifier) else { continue }
            best[name] = max(best[name] ?? 0, item.confidence)
        }
        return best
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit)
            .compactMap { entry in
                guard let food = food(named: entry.key) else { return nil }
                return FoodGuess(
                    name: entry.key, confidence: entry.value,
                    kcal: food.basic.kcal, protein: food.basic.protein, carbs: food.basic.carbs, fat: food.basic.fat,
                    serving: food.basic.serving ?? 100, isLiquid: food.basic.liquid, isCatalog: food.isCatalog
                )
            }
    }

    /// Die Bilderkennung sieht Essen, kann es aber nicht genauer zuordnen.
    static func seesFood(_ classifications: [(identifier: String, confidence: Double)]) -> Bool {
        classifications.contains { $0.confidence >= 0.2 && generic.contains($0.identifier.lowercased()) }
    }
}
