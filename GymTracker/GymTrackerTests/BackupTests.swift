import SwiftData
import XCTest
@testable import GymTracker

@MainActor
final class BackupTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "BackupTests")!

    override func setUp() {
        super.setUp()
        defaults.removePersistentDomain(forName: "BackupTests")
    }

    private func demoContext() -> ModelContext {
        let container = DataStore.makeContainer(inMemory: true)
        DemoData.seed(into: container.mainContext)
        // Container am Leben halten, solange der Kontext benutzt wird.
        containers.append(container)
        return container.mainContext
    }

    private var containers: [ModelContainer] = []

    private struct Totals: Equatable {
        var sessions: Int
        var sets: Int
        var volume: Int
        var meals: Int
        var grams: Int
        var waterMl: Int
        var measurements: Int
        var plans: Int
        var plannedExercises: Int
        var profileName: String
        var favorites: Int
    }

    private func totals(_ file: BackupFile) -> Totals {
        Totals(
            sessions: file.sessions.count,
            sets: file.sessions.reduce(0) { $0 + $1.sets.count },
            volume: Int(file.sessions.flatMap(\.sets).filter(\.isDone).reduce(0) { $0 + $1.weightKg * Double($1.reps) }.rounded()),
            meals: file.meals.count,
            grams: Int(file.meals.reduce(0) { $0 + $1.grams }.rounded()),
            waterMl: file.water.reduce(0) { $0 + $1.milliliters },
            measurements: file.measurements.count,
            plans: file.plans.count,
            plannedExercises: file.plans.flatMap(\.days).reduce(0) { $0 + $1.exercises.count },
            profileName: file.profile?.name ?? "",
            favorites: file.foods.filter(\.isFavorite).count
        )
    }

    func testRoundTripKeepsAllData() throws {
        let source = demoContext()
        defaults.set("streak-2,workouts-1", forKey: BadgeSeenStore.key)
        let original = try Backup.make(from: source, defaults: defaults)
        XCTAssertFalse(original.isEmpty)
        XCTAssertGreaterThan(original.sessions.count, 50)
        XCTAssertGreaterThan(original.meals.count, 0)

        let decoded = try Backup.decode(try Backup.encode(original))
        XCTAssertEqual(totals(decoded), totals(original))
        XCTAssertEqual(decoded.profile?.name, original.profile?.name)
        XCTAssertEqual(decoded.sessions.first?.sets.first?.exerciseKey, original.sessions.first?.sets.first?.exerciseKey)

        // In einen Speicher mit anderen Daten zurückspielen: alles wird ersetzt, nichts doppelt.
        let target = demoContext()
        target.insert(WaterEntry(date: .now, milliliters: 999))
        try target.save()
        let otherDefaults = UserDefaults(suiteName: "BackupTests")!
        otherDefaults.removeObject(forKey: BadgeSeenStore.key)
        try Backup.restore(decoded, into: target, defaults: otherDefaults)

        let restored = try Backup.make(from: target, defaults: otherDefaults)
        XCTAssertEqual(totals(restored), totals(original))
        XCTAssertEqual(try target.fetchCount(FetchDescriptor<UserProfile>()), 1)
        XCTAssertEqual(BadgeSeenStore.seen(otherDefaults), ["streak-2", "workouts-1"])
    }

    func testRestoreTwiceDoesNotDuplicate() throws {
        let context = demoContext()
        let file = try Backup.make(from: context, defaults: defaults)
        try Backup.restore(file, into: context, defaults: defaults)
        try Backup.restore(file, into: context, defaults: defaults)
        XCTAssertEqual(totals(try Backup.make(from: context, defaults: defaults)), totals(file))
    }

    func testRejectsForeignFiles() {
        XCTAssertThrowsError(try Backup.decode(Data("{\"hello\": 1}".utf8)))
        XCTAssertThrowsError(try Backup.decode(Data("kein json".utf8)))
    }

    func testRejectsNewerVersion() throws {
        var file = BackupFile(createdAt: .now, appVersion: "test")
        file.version = BackupFile.currentVersion + 1
        let data = try Backup.encode(file)
        XCTAssertThrowsError(try Backup.decode(data)) { error in
            guard case BackupError.newerVersion? = error as? BackupError else { return XCTFail("falscher Fehler: \(error)") }
        }
    }

    func testDrinkModeSuggestion() {
        let water = FoodItem(name: "Mineralwasser", kcal: 0, protein: 0, carbs: 0, fat: 0)
        water.isLiquid = true
        XCTAssertTrue(water.canCountAsWater)
        XCTAssertEqual(water.suggestedDrinkMode, .water)

        let juice = FoodItem(name: "Orangensaft", kcal: 45, protein: 0.7, carbs: 10, fat: 0.1)
        juice.isLiquid = true
        // v1.8: Getränke mit Kalorien zählen standardmäßig auch als Wasser.
        XCTAssertEqual(juice.suggestedDrinkMode, .both)
        juice.drinkModeRaw = DrinkMode.food.rawValue
        XCTAssertEqual(juice.suggestedDrinkMode, .both)
        juice.drinkModeRaw = DrinkMode.water.rawValue
        XCTAssertEqual(juice.suggestedDrinkMode, .water)

        let bread = FoodItem(name: "Brot", kcal: 250, protein: 8, carbs: 48, fat: 2)
        XCTAssertFalse(bread.canCountAsWater)
        bread.drinkModeRaw = DrinkMode.water.rawValue
        XCTAssertEqual(bread.suggestedDrinkMode, .food)
    }
}
