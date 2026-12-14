import XCTest
@testable import GymTracker

final class NutritionTests: XCTestCase {
    func testMifflinStJeor() {
        // 80 kg, 180 cm, 30 Jahre, Mann: 10·80 + 6,25·180 − 5·30 + 5 = 1780
        XCTAssertEqual(NutritionGoals.basalMetabolicRate(weightKg: 80, heightCm: 180, age: 30, sex: .male), 1780, accuracy: 0.01)
        XCTAssertEqual(NutritionGoals.basalMetabolicRate(weightKg: 60, heightCm: 165, age: 30, sex: .female), 1320.25, accuracy: 0.01)
    }

    func testGoalsFollowFitnessGoal() {
        let gain = NutritionGoals.calculate(weightKg: 80, heightCm: 180, age: 30, sex: .male, activity: .moderate, goal: .muscleGain)
        let loss = NutritionGoals.calculate(weightKg: 80, heightCm: 180, age: 30, sex: .male, activity: .moderate, goal: .fatLoss)
        XCTAssertGreaterThan(gain.calories, loss.calories)
        XCTAssertGreaterThan(loss.protein, 150)
        XCTAssertEqual(gain.calories % 50, 0)
        XCTAssertEqual(gain.waterMl, 2750)
        // Makros sollen grob die Kalorien ergeben.
        let fromMacros = gain.protein * 4 + gain.carbs * 4 + gain.fat * 9
        XCTAssertEqual(Double(fromMacros), Double(gain.calories), accuracy: 60)
    }

    func testCaloriesNeverBelowMinimum() {
        let goals = NutritionGoals.calculate(weightKg: 45, heightCm: 150, age: 70, sex: .female, activity: .sedentary, goal: .fatLoss)
        XCTAssertGreaterThanOrEqual(goals.calories, 1200)
    }

    func testOpenFoodFactsParsing() throws {
        let json = """
        {"status": 1, "product": {"product_name": "Protein Pudding", "brands": "Milbona, Lidl",
         "quantity": "200 g", "serving_quantity": "200",
         "nutriments": {"energy-kcal_100g": 73, "proteins_100g": "10", "carbohydrates_100g": 5.5, "fat_100g": 1.24}}}
        """
        let product = try XCTUnwrap(OpenFoodFacts.parse(Data(json.utf8), barcode: "4056489000000"))
        XCTAssertEqual(product.name, "Protein Pudding")
        XCTAssertEqual(product.brand, "Milbona")
        XCTAssertEqual(product.kcal, 73)
        XCTAssertEqual(product.protein, 10)
        XCTAssertEqual(product.fat, 1.2)
        XCTAssertEqual(product.servingGrams, 200)
        XCTAssertFalse(product.isLiquid)
    }

    func testOpenFoodFactsKilojouleFallbackAndDrinks() throws {
        let json = """
        {"status": 1, "product": {"product_name_de": "Apfelschorle", "product_name": "Apple spritzer",
         "quantity": "0,5 l", "nutriments": {"energy_100g": 100}}}
        """
        let product = try XCTUnwrap(OpenFoodFacts.parse(Data(json.utf8), barcode: "123456789"))
        XCTAssertEqual(product.name, "Apfelschorle")
        XCTAssertEqual(product.kcal, 24)
        XCTAssertTrue(product.isLiquid)
    }

    func testOpenFoodFactsNotFound() {
        let json = #"{"status": 0, "status_verbose": "product not found"}"#
        XCTAssertNil(OpenFoodFacts.parse(Data(json.utf8), barcode: "1"))
    }

    func testLiquidQuantity() {
        XCTAssertTrue(OpenFoodFacts.isLiquidQuantity("500 ml"))
        XCTAssertTrue(OpenFoodFacts.isLiquidQuantity("1,5 l"))
        XCTAssertTrue(OpenFoodFacts.isLiquidQuantity("33cl"))
        XCTAssertFalse(OpenFoodFacts.isLiquidQuantity("500 g"))
        XCTAssertFalse(OpenFoodFacts.isLiquidQuantity(""))
        XCTAssertTrue(OpenFoodFacts.isLiquidQuantity("6 x 0,5 l"))
        XCTAssertTrue(OpenFoodFacts.isLiquidQuantity("1,0 L PET"))
        XCTAssertFalse(OpenFoodFacts.isLiquidQuantity("1 kg"))
    }

    func testDrinkDetectionByCategoryAndName() throws {
        // Cola Mix: Werte pro 100 g, Menge ohne Einheit – erkannt über Kategorie bzw. Namen.
        let json = """
        {"status": 1, "product": {"product_name": "Cola Mix", "brands": "Adelholzener", "quantity": "0.5",
         "nutrition_data_per": "100g", "categories_tags": ["en:beverages", "en:carbonated-drinks"],
         "nutriments": {"energy-kcal_100g": 21, "carbohydrates_100g": 5}}}
        """
        let product = try XCTUnwrap(OpenFoodFacts.parse(Data(json.utf8), barcode: "4005906000000"))
        XCTAssertTrue(product.isLiquid)

        XCTAssertTrue(OpenFoodFacts.looksLikeDrink("Cola Mix"))
        XCTAssertTrue(OpenFoodFacts.looksLikeDrink("Apfelschorle naturtrüb"))
        XCTAssertTrue(OpenFoodFacts.looksLikeDrink("Mineralwasser still"))
        XCTAssertFalse(OpenFoodFacts.looksLikeDrink("Wassermelone"))
        XCTAssertFalse(OpenFoodFacts.looksLikeDrink("Saftschinken"))
        XCTAssertFalse(OpenFoodFacts.looksLikeDrink("Protein Pudding"))
        XCTAssertFalse(OpenFoodFacts.isBeverage(categories: ["en:beverages", "en:beverage-preparations", "en:instant-powders"]))
    }

    func testFoodSearchRanksPrefixAndFavorites() {
        let oats = FoodItem(name: "Haferflocken", kcal: 372, protein: 13.5, carbs: 58.7, fat: 7)
        let milk = FoodItem(name: "Hafermilch", kcal: 45, protein: 1, carbs: 7, fat: 1.5)
        let bar = FoodItem(name: "Müsliriegel Hafer", kcal: 400, protein: 6, carbs: 60, fat: 14)
        milk.isFavorite = true
        let results = FoodSearch.results([oats, milk, bar], query: "hafer")
        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results.first?.name, "Hafermilch")
        XCTAssertEqual(FoodSearch.results([bar], query: "musli").count, 1)
        XCTAssertTrue(FoodSearch.results([oats], query: "   ").isEmpty)
    }

    func testMacrosForAmount() {
        let food = FoodItem(name: "Skyr", kcal: 63, protein: 11, carbs: 4, fat: 0.2)
        let macros = Macros(food: food, amount: 250)
        XCTAssertEqual(macros.kcal, 157.5, accuracy: 0.001)
        XCTAssertEqual(macros.protein, 27.5, accuracy: 0.001)
    }

    func testSuggestedMealType() {
        let calendar = Calendar.gym
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        func at(_ hour: Int) -> Date { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)! }
        XCTAssertEqual(MealType.suggested(for: at(7)), .breakfast)
        XCTAssertEqual(MealType.suggested(for: at(12)), .lunch)
        XCTAssertEqual(MealType.suggested(for: at(16)), .snack)
        XCTAssertEqual(MealType.suggested(for: at(20)), .dinner)
    }
}
