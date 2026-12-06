import XCTest
@testable import GymTracker

final class HelpersTests: XCTestCase {
    func testIsoWeekday() {
        let calendar = Calendar.gym
        // 7. Dezember 2026 ist ein Montag.
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        XCTAssertEqual(calendar.isoWeekday(of: monday), 1)
        let sunday = calendar.date(byAdding: .day, value: 6, to: monday)!
        XCTAssertEqual(calendar.isoWeekday(of: sunday), 7)
    }

    func testWeekStartsOnMonday() {
        let calendar = Calendar.gym
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9))!
        let days = calendar.daysOfWeek(containing: wednesday)
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(calendar.isoWeekday(of: days[0]), 1)
        XCTAssertEqual(calendar.component(.day, from: days[0]), 7)
    }

    func testGermanNumberFormats() {
        XCTAssertEqual(Fmt.weight(62.5), "62,5")
        XCTAssertEqual(Fmt.weight(80), "80")
        XCTAssertEqual(Fmt.liters(fromMilliliters: 1500), "1,5")
        XCTAssertEqual(Fmt.volume(12_400), "12,4 t")
    }

    func testMealMacrosScaleWithGrams() {
        let food = FoodItem(name: "Test", kcal: 200, protein: 20, carbs: 10, fat: 5)
        let meal = MealEntry(mealType: .lunch, food: food, grams: 150)
        XCTAssertEqual(meal.kcal, 300, accuracy: 0.001)
        XCTAssertEqual(meal.protein, 30, accuracy: 0.001)
    }

    func testSetVolume() {
        let set = SetEntry(exercise: nil, setNumber: 1, weightKg: 62.5, reps: 8)
        XCTAssertEqual(set.volume, 500, accuracy: 0.001)
    }
}
