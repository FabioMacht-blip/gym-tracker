import Foundation

/// Produktdaten aus einer Barcode-Abfrage (Nährwerte pro 100 g bzw. 100 ml).
struct ScannedProduct: Equatable {
    var barcode: String
    var name: String
    var brand: String
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var isLiquid: Bool
    var servingGrams: Double?

    /// Wurden überhaupt Nährwerte gefunden?
    var hasNutrition: Bool { kcal > 0 || protein > 0 || carbs > 0 || fat > 0 }
}

enum ProductLookupError: LocalizedError {
    case notFound
    case network
    case invalidBarcode

    var errorDescription: String? {
        switch self {
        case .notFound: "Produkt nicht gefunden. Du kannst es selbst anlegen – beim nächsten Scan kennt die App es."
        case .network: "Keine Verbindung. Prüfe dein Internet und versuch es nochmal."
        case .invalidBarcode: "Das sieht nicht nach einem Barcode aus."
        }
    }
}

/// Abfrage der freien Lebensmittel-Datenbank Open Food Facts (openfoodfacts.org, Daten unter ODbL).
/// Gesendet wird nur der Barcode – keine persönlichen Daten.
enum OpenFoodFacts {
    static func lookup(barcode raw: String, session: URLSession = .shared) async throws -> ScannedProduct {
        let barcode = raw.filter(\.isNumber)
        guard (6...14).contains(barcode.count) else { throw ProductLookupError.invalidBarcode }
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(barcode).json")!
        components.queryItems = [
            URLQueryItem(name: "fields", value: "product_name,product_name_de,generic_name_de,brands,quantity,product_quantity_unit,serving_quantity,nutrition_data_per,categories_tags,nutriments"),
            URLQueryItem(name: "lc", value: "de")
        ]
        var request = URLRequest(url: components.url!, timeoutInterval: 12)
        request.setValue("GymTracker/1.0 (private iOS app)", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ProductLookupError.network
        }
        if let http = response as? HTTPURLResponse, http.statusCode == 404 {
            throw ProductLookupError.notFound
        }
        guard let product = parse(data, barcode: barcode) else { throw ProductLookupError.notFound }
        return product
    }

    /// Wandelt die JSON-Antwort in ein Produkt um. Werte können als Zahl oder Text kommen.
    static func parse(_ data: Data, barcode: String) -> ScannedProduct? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              number(root["status"]) == 1,
              let product = root["product"] as? [String: Any] else { return nil }

        let nutriments = product["nutriments"] as? [String: Any] ?? [:]
        let name = [product["product_name_de"], product["product_name"], product["generic_name_de"]]
            .compactMap { ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "Unbekanntes Produkt"
        let brand = (product["brands"] as? String)?
            .split(separator: ",").first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""

        var kcal = number(nutriments["energy-kcal_100g"]) ?? 0
        if kcal == 0, let kj = number(nutriments["energy_100g"]) ?? number(nutriments["energy-kj_100g"]) {
            kcal = kj / 4.184
        }

        let per = (product["nutrition_data_per"] as? String ?? "").lowercased()
        let quantity = (product["quantity"] as? String ?? "").lowercased()
        let quantityUnit = (product["product_quantity_unit"] as? String ?? "").lowercased()
        let categories = (product["categories_tags"] as? [String]) ?? []
        let isLiquid = per.contains("ml") || quantityUnit == "ml" || isLiquidQuantity(quantity)
            || isBeverage(categories: categories) || looksLikeDrink(name)

        let serving = number(product["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil }

        return ScannedProduct(
            barcode: barcode,
            name: name,
            brand: brand,
            kcal: kcal.rounded(),
            protein: rounded1(number(nutriments["proteins_100g"]) ?? 0),
            carbs: rounded1(number(nutriments["carbohydrates_100g"]) ?? 0),
            fat: rounded1(number(nutriments["fat_100g"]) ?? 0),
            isLiquid: isLiquid,
            servingGrams: serving
        )
    }

    /// „500 ml“, „1,5 l“, „33cl“, „6 x 0,5 l“, „1,0 l PET“ → Getränk.
    static func isLiquidQuantity(_ text: String) -> Bool {
        let lower = text.lowercased()
        return lower.range(of: #"[0-9]\s*(ml|cl|dl|l|liter|litre)(?![a-zäöü])"#, options: .regularExpression) != nil
    }

    /// Kategorien von Open Food Facts: Getränke, aber kein Pulver zum Anrühren.
    static func isBeverage(categories: [String]) -> Bool {
        let tags = Set(categories.map { $0.lowercased() })
        let drink = tags.contains("en:beverages") || tags.contains("en:drinks") || tags.contains("en:waters")
            || tags.contains("en:sodas") || tags.contains("en:juices") || tags.contains("en:carbonated-drinks")
        let powder = tags.contains { $0.contains("powder") || $0.contains("beverage-preparations") || $0.contains("dried") }
        return drink && !powder
    }

    /// Name verrät ein Getränk („Cola Mix“, „Apfelschorle“, „Eistee Pfirsich“).
    static func looksLikeDrink(_ name: String) -> Bool {
        let lower = name.lowercased()
        guard !lower.contains("pulver"), !lower.contains("bonbon"), !lower.contains("gummi") else { return false }
        let words = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
        let wordHits: Set<String> = ["cola", "limo", "drink", "getränk", "bier", "radler", "spezi", "tonic",
                                     "smoothie", "mate", "wasser", "saft"]
        let suffixes = ["schorle", "limonade", "saft", "nektar", "wasser", "eistee", "getränk", "drink"]
        return words.contains { word in wordHits.contains(word) || suffixes.contains { word.hasSuffix($0) } }
    }

    private static func number(_ value: Any?) -> Double? {
        switch value {
        case let double as Double: return double
        case let int as Int: return Double(int)
        case let string as String: return Double(string.replacingOccurrences(of: ",", with: "."))
        default: return nil
        }
    }

    private static func rounded1(_ value: Double) -> Double { (value * 10).rounded() / 10 }
}
