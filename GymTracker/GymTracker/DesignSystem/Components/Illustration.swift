import SwiftUI

/// Illustrationen aus dem Icon-Set des Nutzers (Assets › Illustrations).
enum Illustration: String, CaseIterable {
    // Abzeichen & Fortschritt
    case badgeProtein = "badge_protein", badgeStreak = "badge_streak", badgeKing = "badge_king", badgeLevelUp = "badge_levelup"
    case badgeLifter = "badge_lifter", badgeWater = "badge_water", badgeHealth = "badge_health", badgeChart = "badge_chart"
    case badgeTarget = "badge_target", badgeCalories = "badge_calories", badgeCalendar = "badge_calendar", badgeVIP = "badge_vip"
    // Ernährung
    case muesli = "food_muesli", skyr = "food_skyr", banana = "food_banana", oats = "food_oats"
    case chicken = "food_chicken", rice = "food_rice", shake = "food_shake", water = "food_water"
    case creatine = "food_creatine", snackBar = "food_bar", cutlery = "food_cutlery", kcal = "food_kcal"
    // Training
    case dumbbell = "gym_dumbbell", barbell = "gym_barbell", pullUp = "gym_pullup", kettlebell = "gym_kettlebell"
    case bench = "gym_bench", muscle = "gym_muscle", plate = "gym_plate", timer = "gym_timer"
    case trainingPlus = "gym_plus", pushUp = "gym_pushup", today = "gym_today", sets = "gym_sets"

    var image: Image { Image(rawValue) }
}

/// Illustration auf einer dunklen, abgerundeten Kachel (wie ein App-Icon).
struct IllustrationTile: View {
    let illustration: Illustration
    var size: CGFloat = 44
    /// Ohne Kachel (z. B. auf dunklen Flächen, die schon passen).
    var plain = false

    init(_ illustration: Illustration, size: CGFloat = 44, plain: Bool = false) {
        self.illustration = illustration
        self.size = size
        self.plain = plain
    }

    var body: some View {
        illustration.image
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .padding(plain ? 0 : size * 0.1)
            .frame(width: size, height: size)
            .background {
                if !plain {
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                        .fill(Theme.illustrationTile)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Passende Illustration zu einem Lebensmittel (nach Name). Getestet in `IllustrationTests`.
enum FoodIllustration {
    private static let rules: [(Illustration, [String])] = [
        (.shake, ["shake", "whey", "proteinpulver", "eiweisspulver", "protein pulver", "milch", "kakao", "smoothie"]),
        (.skyr, ["skyr", "quark", "joghurt", "jogurt", "huttenkase", "frischkase", "pudding"]),
        (.muesli, ["musli", "muesli", "granola", "porridge", "cornflakes", "cerealien", "fruhstucksflocken", "crunchy"]),
        (.oats, ["haferflocken", "hafer", "oats", "dinkelflocken", "brot", "toast", "brotchen", "semmel"]),
        (.chicken, ["hahnchen", "huhn", "chicken", "pute", "truthahn", "geflugel", "steak", "rind", "fleisch", "schnitzel",
                    "hack", "lachs", "thunfisch", "fisch", "garnele", "schinken", "wurst", "ei", "eier", "tofu"]),
        (.rice, ["reis", "rice", "risotto", "sushi", "nudel", "pasta", "spaghetti", "kartoffel", "couscous", "quinoa", "bulgur"]),
        (.snackBar, ["riegel", "schoko", "chips", "keks", "cookie", "nuss", "nusse", "mandel", "erdnuss", "snack", "praline",
                     "gummi", "kuchen", "waffel", "croissant", "eis"]),
        (.banana, ["banane", "apfel", "birne", "beere", "erdbeer", "heidelbeer", "himbeer", "obst", "orange", "kiwi", "traube",
                   "mango", "ananas", "pfirsich", "melone", "gemuse", "salat", "tomate", "gurke", "brokkoli", "paprika", "karotte", "mohre"]),
        (.water, ["wasser", "mineralwasser", "sprudel", "tee", "kaffee", "espresso"])
    ]

    static func illustration(forName name: String, isCreatine: Bool = false) -> Illustration {
        if isCreatine { return .creatine }
        let text = FoodSearch.normalize(name).lowercased()
        let words = text.split(whereSeparator: { !$0.isLetter }).map(String.init)
        for (illustration, keywords) in rules {
            for keyword in keywords where matches(keyword, text: text, words: words) {
                return illustration
            }
        }
        return .cutlery
    }

    static func illustration(for food: FoodItem) -> Illustration {
        illustration(forName: food.name, isCreatine: food.isCreatine)
    }

    /// Lange Schlüsselwörter auch mitten im Wort (Proteinriegel), kurze nur am Wortanfang (Reis, aber nicht Preiselbeeren).
    private static func matches(_ keyword: String, text: String, words: [String]) -> Bool {
        if keyword.contains(" ") { return text.contains(keyword) }
        if keyword.count <= 3 { return words.contains(keyword) }
        if keyword.count <= 4 { return words.contains { $0.hasPrefix(keyword) } }
        return text.contains(keyword)
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(64)), count: 5)) {
            ForEach(Illustration.allCases, id: \.self) { item in
                IllustrationTile(item, size: 56)
            }
        }
        .padding()
    }
    .screenBackground()
}
