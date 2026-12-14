import SwiftData
import XCTest
@testable import GymTracker

final class RestAdvisorTests: XCTestCase {
    func testDefaultIsTwoMinutesForCompound() {
        let advice = RestAdvisor.advice(isCompound: true, isTimed: false, repMax: 10)
        XCTAssertEqual(advice.seconds, 120)
    }

    func testHeavyCompoundGetsMoreAndIsolationLess() {
        XCTAssertEqual(RestAdvisor.advice(isCompound: true, isTimed: false, repMax: 5).seconds, 180)
        XCTAssertEqual(RestAdvisor.advice(isCompound: false, isTimed: false, repMax: 12).seconds, 90)
        XCTAssertEqual(RestAdvisor.advice(isCompound: false, isTimed: false, repMax: 20).seconds, 75)
        XCTAssertEqual(RestAdvisor.advice(isCompound: true, isTimed: true, repMax: 60).seconds, 90)
    }

    func testDeloadAndCustomBase() {
        XCTAssertEqual(RestAdvisor.advice(isCompound: true, isTimed: false, repMax: 10, isDeload: true).seconds, 90)
        XCTAssertEqual(RestAdvisor.advice(isCompound: true, isTimed: false, repMax: 10, base: 150).seconds, 150)
        // Grenzen: nie unter 45 s, nie über 5 min.
        XCTAssertEqual(RestAdvisor.advice(isCompound: false, isTimed: false, repMax: 20, isDeload: true, base: 60).seconds, 45)
        XCTAssertEqual(RestAdvisor.advice(isCompound: true, isTimed: false, repMax: 3, base: 280).seconds, 300)
    }

    func testFormat() {
        XCTAssertEqual(RestAdvisor.format(120), "2:00")
        XCTAssertEqual(RestAdvisor.format(75), "1:15")
    }
}

@MainActor
final class EatingOutTests: XCTestCase {
    func testDishValuesAreConsistent() {
        XCTAssertGreaterThanOrEqual(EatingOut.dishes.count, 60)
        XCTAssertEqual(Set(EatingOut.dishes.map(\.name)).count, EatingOut.dishes.count, "Namen doppelt")
        for dish in EatingOut.dishes + EatingOut.extras where !dish.liquid {
            let fromMacros = dish.protein * 4 + dish.carbs * 4 + dish.fat * 9
            XCTAssertEqual(fromMacros, dish.kcal, accuracy: dish.kcal * 0.12, dish.name)
            XCTAssertGreaterThan(dish.grams, 0, dish.name)
        }
        for cuisine in Cuisine.allCases {
            XCTAssertFalse(EatingOut.search("", cuisine: cuisine).isEmpty, cuisine.title)
        }
    }

    func testEstimateRangeAndPortions() {
        let doener = try! XCTUnwrap(EatingOut.dish(named: "Döner Kebab"))
        let normal = EatingOut.estimate(doener)
        XCTAssertEqual(normal.kcal, doener.kcal)
        XCTAssertLessThan(normal.low, normal.kcal)
        XCTAssertGreaterThan(normal.high, normal.kcal)
        let large = EatingOut.estimate(doener, portion: .large)
        XCTAssertEqual(large.kcal, (doener.kcal * 1.3).rounded())
        XCTAssertEqual(EatingOut.estimate(doener, portion: .half).grams, (doener.grams / 2).rounded())

        // Fettige Gerichte sind unsicherer als magere.
        let schnitzel = try! XCTUnwrap(EatingOut.dish(named: "Schnitzel mit Pommes"))
        let pho = try! XCTUnwrap(EatingOut.dish(named: "Pho mit Rind"))
        XCTAssertGreaterThan(schnitzel.spread, pho.spread)

        let sauce = try! XCTUnwrap(EatingOut.extras.first)
        let total = EatingOut.total(doener, portion: .normal, extras: [sauce])
        XCTAssertEqual(total.kcal, normal.kcal + sauce.kcal)
    }

    func testSearchAndPhotoSuggestions() {
        XCTAssertTrue(EatingOut.search("döner").contains { $0.name == "Döner Kebab" })
        XCTAssertTrue(EatingOut.search("pizza salami").contains { $0.name == "Pizza Salami" })
        XCTAssertTrue(EatingOut.related(toPhotoGuess: "Pizza").allSatisfy { $0.name.contains("Pizza") })
        XCTAssertFalse(EatingOut.related(toPhotoGuess: "Nudeln mit Soße").isEmpty)
        XCTAssertTrue(EatingOut.related(toPhotoGuess: "Banane").isEmpty)
    }

    func testLogCreatesEntriesAndWaterForSoftDrinks() throws {
        let container = DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let pizza = try XCTUnwrap(EatingOut.dish(named: "Pizza Margherita"))
        let sauce = try XCTUnwrap(EatingOut.extras.first)
        EatingOut.log(pizza, portion: .normal, extras: [sauce], mealType: .dinner, date: date, in: context)
        let meals = try context.fetch(FetchDescriptor<MealEntry>())
        XCTAssertEqual(meals.count, 2)
        XCTAssertEqual(meals.reduce(0) { $0 + $1.kcal }, pizza.kcal + sauce.kcal, accuracy: 3)
        XCTAssertTrue(meals.allSatisfy { $0.food?.brand == EatingOut.brand })

        // Zweites Mal: gleiches Lebensmittel wird wiederverwendet.
        EatingOut.log(pizza, portion: .half, mealType: .lunch, date: date, in: context)
        let pizzas = try context.fetch(FetchDescriptor<FoodItem>()).filter { $0.name == pizza.name }
        XCTAssertEqual(pizzas.count, 1)

        let cola = try XCTUnwrap(EatingOut.dish(named: "Cola (0,4 l)"))
        EatingOut.log(cola, portion: .normal, mealType: .lunch, date: date, in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<WaterEntry>()).map(\.milliliters), [400])

        let beer = try XCTUnwrap(EatingOut.dish(named: "Bier (0,5 l)"))
        EatingOut.log(beer, portion: .normal, mealType: .dinner, date: date, in: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<WaterEntry>()).count, 1, "Alkohol zählt nicht als Wasser")
    }
}

final class WorkoutStatsTests: XCTestCase {
    private let calendar = Calendar.gym
    private let base = Calendar.gym.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 18))! // Montag

    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: base)! }

    private func bench(_ weight: Double, _ reps: Int) -> SetLog {
        SetLog(key: "bench_press", name: "Bankdrücken", weightKg: weight, reps: reps, primary: [.chest], secondary: [.triceps])
    }

    private func squat(_ weight: Double, _ reps: Int) -> SetLog {
        SetLog(key: "squat", name: "Kniebeuge", weightKg: weight, reps: reps, primary: [.quads, .glutes])
    }

    private func pushUps(_ reps: Int) -> SetLog {
        SetLog(key: "push_up", name: "Liegestütz", weightKg: 0, reps: reps, primary: [.chest])
    }

    func testComparisonAgainstPreviousSession() {
        let first = SessionLog(date: day(0), name: "Ganzkörper", sets: [bench(80, 8), bench(80, 8), squat(100, 5), pushUps(20)],
                               duration: 3000)
        let second = SessionLog(date: day(3), name: "Ganzkörper", sets: [bench(82.5, 8), bench(82.5, 7), squat(95, 5), pushUps(20)],
                                duration: 2700, restTimes: [120, 150, 600])
        let stats = WorkoutStatsEngine.stats(for: second, history: [first, second])

        XCTAssertEqual(stats.previousDate, day(0))
        XCTAssertEqual(stats.comparisons.map(\.key), ["bench_press", "squat", "push_up"])
        XCTAssertEqual(stats.comparisons[0].trend, .up)
        XCTAssertEqual(stats.comparisons[1].trend, .down)
        XCTAssertEqual(stats.comparisons[2].trend, .same)
        XCTAssertEqual(stats.comparisons[2].kind, .bodyweight)
        XCTAssertEqual(stats.improved, 1)
        XCTAssertEqual(stats.declined, 1)
        XCTAssertEqual(stats.averageGap ?? 0, 290, accuracy: 0.1)
        XCTAssertEqual(stats.sets, 4)
        XCTAssertEqual(stats.reps, 40)
        XCTAssertNotNil(stats.volumeChange)
        XCTAssertNotNil(stats.density)
    }

    func testFirstSessionIsNew() {
        let only = SessionLog(date: day(0), name: "Push", sets: [bench(60, 10)])
        let stats = WorkoutStatsEngine.stats(for: only, history: [only])
        XCTAssertEqual(stats.trend, .new)
        XCTAssertNil(stats.previousDate)
        XCTAssertEqual(stats.comparisons.first?.trend, .new)
    }

    func testComparesExerciseWithLastSessionContainingIt() {
        // Dazwischen ein anderes Training ohne Bankdrücken.
        let a = SessionLog(date: day(0), name: "Push", sets: [bench(80, 5)])
        let b = SessionLog(date: day(2), name: "Beine", sets: [squat(100, 5)])
        let c = SessionLog(date: day(4), name: "Freies Training", sets: [bench(85, 5)])
        let stats = WorkoutStatsEngine.stats(for: c, history: [a, b, c])
        XCTAssertEqual(stats.previousDate, day(0), "Vergleich mit dem letzten Training mit gemeinsamen Übungen")
        XCTAssertEqual(stats.comparisons.first?.trend, .up)
    }

    func testMuscleSharesSplitAcrossGroups() {
        let shares = WorkoutStatsEngine.muscleShares([bench(80, 8), bench(80, 8), squat(100, 5)])
        let chest = shares.first { $0.group == .chest }?.sets
        let legs = shares.first { $0.group == .legs }?.sets
        let glutes = shares.first { $0.group == .glutes }?.sets
        XCTAssertEqual(chest, 2)
        XCTAssertEqual(legs, 0.5)
        XCTAssertEqual(glutes, 0.5)
        XCTAssertEqual(shares.first?.group, .chest)
    }

    func testOverviewCountsBetterAndWorse() {
        let logs = [
            SessionLog(date: day(0), name: "A", sets: [bench(80, 8)], duration: 3000),
            SessionLog(date: day(2), name: "A", sets: [bench(85, 8)], duration: 3300),
            SessionLog(date: day(7), name: "A", sets: [bench(80, 8)], duration: 2700),
            SessionLog(date: day(9), name: "A", sets: [bench(80, 8)])
        ]
        let overview = WorkoutStatsEngine.overview(logs, start: nil, now: day(10))
        XCTAssertEqual(overview.count, 4)
        XCTAssertEqual(overview.compared.count, 3)
        XCTAssertEqual(overview.improved, 1)
        XCTAssertEqual(overview.declined, 1)
        XCTAssertEqual(overview.best?.date, day(2))
        XCTAssertEqual(overview.worst?.date, day(7))
        XCTAssertEqual(overview.averageDuration ?? 0, 3000, accuracy: 0.1)
        XCTAssertEqual(overview.weeks.map(\.sessions), [2, 2])
        XCTAssertEqual(overview.weekdays.first { $0.weekday == 1 }?.sessions, 2) // zweimal Montag
        XCTAssertEqual(overview.volumeTrend.count, 4)

        // Zeitraum: das erste Training im Zeitraum wird trotzdem mit dem davor verglichen.
        let recent = WorkoutStatsEngine.overview(logs, start: day(5), now: day(10))
        XCTAssertEqual(recent.count, 2)
        XCTAssertEqual(recent.points.first?.trend, .down)
    }

    func testGapsIgnoreInterruptions() {
        let start = day(0)
        let times = [0, 100, 250, 1200, 1210].map { start.addingTimeInterval(Double($0)) }
        XCTAssertEqual(SessionLog.gaps(times), [100, 150])
    }
}
