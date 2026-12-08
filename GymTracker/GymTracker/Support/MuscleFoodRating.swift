import Foundation

/// Nährwerte pro 100 g bzw. 100 ml – ohne SwiftData, damit die Bewertung testbar bleibt.
struct NutrientProfile: Equatable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var isLiquid = false
    var name = ""

    /// Energie aus den Makros (4/4/9 kcal pro g).
    var macroKcal: Double { protein * 4 + carbs * 4 + fat * 9 }

    /// Kalorien laut Etikett, sonst aus den Makros.
    var energy: Double { kcal > 0 ? kcal : macroKcal }

    /// Gramm Protein pro 100 kcal – das wichtigste Maß für „Muskelaufbau pro Kalorie“.
    var proteinPer100kcal: Double { energy > 0 ? protein / energy * 100 : 0 }

    var proteinShare: Double { macroKcal > 0 ? protein * 4 / macroKcal : 0 }
    var carbShare: Double { macroKcal > 0 ? carbs * 4 / macroKcal : 0 }
    var fatShare: Double { macroKcal > 0 ? fat * 9 / macroKcal : 0 }

    /// Zwei Lebensmittel zu einer Mahlzeit zusammenrechnen (Ergebnis wieder pro 100 g).
    static func combine(_ a: NutrientProfile, amount amountA: Double, with b: NutrientProfile, amount amountB: Double) -> NutrientProfile {
        let total = max(amountA + amountB, 1)
        func mix(_ value: KeyPath<NutrientProfile, Double>) -> Double {
            (a[keyPath: value] * amountA + b[keyPath: value] * amountB) / total
        }
        return NutrientProfile(kcal: mix(\.energy), protein: mix(\.protein), carbs: mix(\.carbs), fat: mix(\.fat),
                               isLiquid: a.isLiquid && b.isLiquid, name: a.name)
    }
}

enum MuscleGrade: Int, Comparable, CaseIterable {
    case weak, okay, good, great

    static func < (lhs: MuscleGrade, rhs: MuscleGrade) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .weak: "Schwach"
        case .okay: "Okay"
        case .good: "Gut"
        case .great: "Sehr gut"
        }
    }

    init(score: Int) {
        switch score {
        case 75...: self = .great
        case 60..<75: self = .good
        case 25..<60: self = .okay
        default: self = .weak
        }
    }
}

/// Warum ein Lebensmittel nicht gut für den Muskelaufbau abschneidet.
enum MuscleProblem: Equatable {
    case lowProtein
    case mostlyFat
    /// Fett + Zucker/Stärke bei wenig Protein (Chips, Schokolade, Gebäck).
    case junk
    /// Fast nur Zucker (Süßigkeiten, Honig).
    case sugar
    /// Flüssige Kalorien ohne Eiweiß (Limo, Saft, Bier).
    case sugaryDrink

    var text: String {
        switch self {
        case .lowProtein: "Wenig Protein – liefert vor allem Energie."
        case .mostlyFat: "Die meisten Kalorien kommen aus Fett."
        case .junk: "Fett und Zucker/Stärke zusammen, aber wenig Protein."
        case .sugar: "Fast nur Zucker – kaum etwas für die Muskeln."
        case .sugaryDrink: "Flüssige Kalorien ohne Eiweiß."
        }
    }
}

struct MuscleRating: Equatable {
    /// 0–100.
    var score: Int
    var grade: MuscleGrade
    var proteinPer100kcal: Double
    var problem: MuscleProblem?

    /// Kurze Einordnung des Proteingehalts.
    var proteinText: String {
        let density = Fmt.number(proteinPer100kcal, digits: 1)
        switch proteinPer100kcal {
        case 10...: return "Sehr eiweißreich: \(density) g Protein pro 100 kcal."
        case 6..<10: return "Eiweißreich: \(density) g Protein pro 100 kcal."
        case 3..<6: return "Mäßig Eiweiß: \(density) g Protein pro 100 kcal."
        default: return "Kaum Eiweiß: \(density) g Protein pro 100 kcal."
        }
    }
}

/// Ein Vorschlag, wie die Mahlzeit besser für den Muskelaufbau wird.
struct FoodImprovement: Identifiable, Equatable {
    enum Kind: Equatable {
        /// Lebensmittel aus dem Katalog dazu essen.
        case addPartner(name: String, grams: Double)
        /// Menge verkleinern.
        case smallerPortion(Double)
        /// Nur ein Hinweis, keine Aktion.
        case tip
    }

    var id: String
    var kind: Kind
    var title: String
    var detail: String
    var icon: String
    /// Bewertung der ganzen Mahlzeit, wenn der Vorschlag umgesetzt wird.
    var combinedGrade: MuscleGrade?
}

/// Bewertet Lebensmittel für den Muskelaufbau.
///
/// Grundlage: Protein ist der Engpass (ca. 1,6–2,2 g pro kg Körpergewicht am Tag, 20–40 g pro Mahlzeit).
/// - 70 Punkte für Protein: Dichte (g pro 100 kcal, voll ab 10) und Menge (voll ab 15 g pro 100 g, Getränke 6 g pro 100 ml);
///   der kleinere Wert zählt, damit z. B. Gurke nicht „sehr gut“ wird.
/// - 30 Punkte für die Energiequelle: voll bis 35 % Fett-Anteil, danach weniger; halbiert bei Fett + Zucker/Stärke
///   mit wenig Protein; null bei fast reinem Zucker oder zuckrigen Getränken.
enum MuscleFoodRating {
    /// Kalorienfreies (Wasser, Kaffee schwarz, Creatin) wird nicht bewertet.
    static func rate(_ food: NutrientProfile) -> MuscleRating? {
        guard food.energy >= 10 || food.protein >= 1, food.macroKcal > 0 else { return nil }

        let density = food.proteinPer100kcal
        let absoluteReference = food.isLiquid ? 6.0 : 15.0
        let proteinFactor = min(min(density / 10, food.protein / absoluteReference), 1)
        let proteinPoints = 70 * max(proteinFactor, 0)

        var balance = 30 * clamp((0.85 - food.fatShare) / 0.5)
        var problem: MuscleProblem?

        let isSugaryDrink = food.isLiquid && food.protein < 1.5 && food.carbShare > 0.6 && food.energy > 15
        let isSugar = !food.isLiquid && food.carbShare > 0.9 && density < 3 && food.energy > 200
        let isJunk = food.fatShare >= 0.3 && food.carbShare >= 0.35 && food.proteinShare < 0.2

        if isSugaryDrink {
            balance = 0
            problem = .sugaryDrink
        } else if isSugar {
            balance = 0
            problem = .sugar
        } else if isJunk {
            balance *= 0.5
            problem = .junk
        } else if food.fatShare > 0.6, density < 6 {
            problem = .mostlyFat
        } else if density < 6 {
            problem = .lowProtein
        }

        let score = Int((proteinPoints + balance).rounded())
        let grade = MuscleGrade(score: score)
        return MuscleRating(score: score, grade: grade, proteinPer100kcal: density,
                            problem: grade >= .good ? nil : (problem ?? .lowProtein))
    }

    /// Einordnung der gewählten Menge (20–40 g Protein pro Mahlzeit reizen den Muskelaufbau gut).
    static func portionText(protein: Double) -> String {
        let grams = Fmt.number(protein, digits: protein < 10 ? 1 : 0)
        if protein >= 20 { return "Diese Menge: \(grams) g Protein – genug für eine Muskelaufbau-Mahlzeit." }
        let missing = Fmt.number((20 - protein).rounded())
        return "Diese Menge: \(grams) g Protein – für eine Muskelaufbau-Mahlzeit fehlen ca. \(missing) g."
    }

    // MARK: Verbesserungen

    struct Partner {
        let name: String
        let grams: Double
        let label: String
    }

    /// Eiweißreiche Ergänzungen für Süßes/Frühstück (Haferflocken, Obst, Müsli …).
    static let sweetPartners = [
        Partner(name: "Skyr", grams: 150, label: "150 g Skyr"),
        Partner(name: "Magerquark", grams: 150, label: "150 g Magerquark"),
        Partner(name: "Whey-Protein (Pulver)", grams: 30, label: "1 Shake Whey (30 g)")
    ]

    /// Eiweißreiche Ergänzungen für Herzhaftes (Reis, Nudeln, Brot, Pizza …).
    static let savoryPartners = [
        Partner(name: "Hähnchenbrust (gebraten)", grams: 150, label: "150 g Hähnchenbrust"),
        Partner(name: "Thunfisch (Dose, Wasser)", grams: 130, label: "1 Dose Thunfisch (130 g)"),
        Partner(name: "Hüttenkäse", grams: 200, label: "200 g Hüttenkäse"),
        Partner(name: "Ei", grams: 120, label: "2 Eier")
    ]

    static let savoryHints = ["reis", "nudel", "pasta", "spaghetti", "kartoffel", "pommes", "pizza", "brot", "brötchen",
                              "toast", "wrap", "burger", "chips", "döner", "lasagne", "salat", "suppe", "baguette"]

    static func isSavory(_ food: NutrientProfile) -> Bool {
        let name = food.name.lowercased()
        if savoryHints.contains(where: { name.contains($0) }) { return true }
        return food.carbShare < 0.5
    }

    static func catalogProfile(named name: String) -> NutrientProfile? {
        guard let basic = FoodCatalog.basics.first(where: { $0.name == name }) else { return nil }
        return NutrientProfile(kcal: basic.kcal, protein: basic.protein, carbs: basic.carbs, fat: basic.fat,
                               isLiquid: basic.liquid, name: basic.name)
    }

    /// Vorschläge – nur auf Wunsch angezeigt (Knopf „Verbessern“), nie aufgedrängt.
    static func improvements(for food: NutrientProfile, amount: Double) -> [FoodImprovement] {
        guard let rating = rate(food), rating.grade <= .okay else { return [] }
        var result: [FoodImprovement] = []
        let unit = food.isLiquid ? "ml" : "g"

        // 1. Eiweiß dazu – sortiert nach der Bewertung der ganzen Mahlzeit.
        let pool = food.isLiquid ? [sweetPartners[2]] : (isSavory(food) ? savoryPartners : sweetPartners)
        var partners: [(FoodImprovement, Int)] = []
        for partner in pool {
            guard let profile = catalogProfile(named: partner.name) else { continue }
            let combined = NutrientProfile.combine(food, amount: amount, with: profile, amount: partner.grams)
            let combinedRating = rate(combined)
            let addedProtein = profile.protein * partner.grams / 100
            let addedKcal = profile.energy * partner.grams / 100
            let grade = combinedRating?.grade
            var detail = "+\(Fmt.number(addedProtein)) g Protein · +\(Fmt.number(addedKcal)) kcal"
            if let grade, grade > rating.grade { detail += " → zusammen „\(grade.title)“" }
            partners.append((FoodImprovement(
                id: "partner-\(partner.name)",
                kind: .addPartner(name: partner.name, grams: partner.grams),
                title: food.isLiquid ? "\(partner.label) dazu trinken" : "\(partner.label) dazu",
                detail: detail,
                icon: "plus.circle.fill",
                combinedGrade: grade
            ), combinedRating?.score ?? 0))
        }
        result += partners.sorted { $0.1 > $1.1 }.prefix(3).map { $0.0 }

        // 2. Weniger davon, wenn es vor allem Kalorien liefert.
        let caloric: Set<MuscleProblem> = [.junk, .mostlyFat, .sugar, .sugaryDrink]
        if let problem = rating.problem, caloric.contains(problem), amount >= 20 {
            let half = (amount / 2).rounded()
            let saved = food.energy * (amount - half) / 100
            result.append(FoodImprovement(
                id: "portion",
                kind: .smallerPortion(half),
                title: "Halbe Menge: \(Fmt.number(half)) \(unit)",
                detail: "Spart \(Fmt.number(saved)) kcal – Platz für eiweißreiches Essen.",
                icon: "arrow.down.right.circle.fill",
                combinedGrade: nil
            ))
        }

        // 3. Tausch-Tipps.
        switch rating.problem {
        case .sugaryDrink:
            result.append(FoodImprovement(id: "tip-zero", kind: .tip, title: "Zero-Variante oder Wasser mit Geschmack",
                                          detail: "Gleiche Erfrischung ohne Zucker-Kalorien. Milch oder ein Proteindrink liefern zusätzlich Eiweiß.",
                                          icon: "arrow.triangle.2.circlepath", combinedGrade: nil))
        case .junk, .sugar:
            result.append(FoodImprovement(id: "tip-swap", kind: .tip, title: "Lust auf Süßes oder Knabbern?",
                                          detail: "Proteinriegel, Skyr mit Beeren oder Proteinpudding stillen den Appetit mit 15–25 g Eiweiß.",
                                          icon: "arrow.triangle.2.circlepath", combinedGrade: nil))
        case .mostlyFat:
            result.append(FoodImprovement(id: "tip-fat", kind: .tip, title: "Fettärmere Variante wählen",
                                          detail: "Z. B. Light-Käse, mageres Fleisch oder weniger Öl – gleiche Menge, mehr Protein pro Kalorie.",
                                          icon: "arrow.triangle.2.circlepath", combinedGrade: nil))
        default:
            break
        }
        return result
    }

    private static func clamp(_ value: Double) -> Double { min(max(value, 0), 1) }
}
