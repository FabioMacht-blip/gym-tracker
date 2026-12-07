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
            URLQueryItem(name: "fields", value: "product_name,product_name_de,generic_name_de,brands,quantity,serving_quantity,nutrition_data_per,nutriments"),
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
        let isLiquid = per.contains("ml") || isLiquidQuantity(quantity)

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

    /// „500 ml“, „1,5 l“, „33cl“ → Getränk.
    static func isLiquidQuantity(_ text: String) -> Bool {
        let cleaned = text.replacingOccurrences(of: " ", with: "")
        guard let unitStart = cleaned.firstIndex(where: { $0.isLetter }) else { return false }
        let unit = cleaned[unitStart...]
        return unit.hasPrefix("ml") || unit.hasPrefix("cl") || unit.hasPrefix("dl") || unit == "l"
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
