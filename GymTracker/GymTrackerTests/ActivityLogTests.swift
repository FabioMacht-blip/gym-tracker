import SwiftData
import XCTest
@testable import GymTracker

@MainActor
final class ActivityLogTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
        DataStore.bootstrap(container.mainContext)
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    private func fetch<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    private func items(now: Date = Date()) -> [ActivityItem] {
        ActivityLog.items(meals: fetch(MealEntry.self), water: fetch(WaterEntry.self), sessions: fetch(WorkoutSession.self),
                          measurements: fetch(BodyMeasurement.self), now: now)
    }

    func testCollectsLast30DaysNewestFirstAndGroupsByDay() throws {
        let now = Date()
        let food = try XCTUnwrap(fetch(FoodItem.self).first)
        context.insert(MealEntry(date: now.addingTimeInterval(-3600), mealType: .lunch, food: food, grams: 200))
        context.insert(WaterEntry(date: now.addingTimeInterval(-60), milliliters: 250))
        context.insert(WaterEntry(date: now.addingTimeInterval(-86_400), milliliters: 500))
        context.insert(WaterEntry(date: now.addingTimeInterval(-40 * 86_400), milliliters: 750)) // zu alt
        context.insert(BodyMeasurement(date: now.addingTimeInterval(-2 * 86_400), weightKg: 80))
        try context.save()

        let list = items(now: now)
        XCTAssertEqual(list.count, 4)
        XCTAssertEqual(list.first?.kind, .water)
        XCTAssertEqual(list.first?.amount, "+250 ml")
        XCTAssertEqual(list.map(\.date), list.map(\.date).sorted(by: >))

        let days = ActivityLog.days(list)
        XCTAssertGreaterThanOrEqual(days.count, 3)
        XCTAssertTrue(days[0].summary.contains("kcal") || days[0].summary.contains("l"))
        XCTAssertEqual(ActivityLog.dayName(now, now: now), "heute")
    }

    func testResetRemovesManyWaterEntriesAtOnce() throws {
        let now = Date()
        for i in 0..<100 {
            context.insert(WaterEntry(date: now.addingTimeInterval(-Double(i) * 30), milliliters: 250))
        }
        try context.save()
        let water = items(now: now).filter { $0.kind == .water }
        XCTAssertEqual(water.count, 100)
        ActivityLog.delete(Array(water.prefix(99)), in: context)
        XCTAssertEqual(fetch(WaterEntry.self).count, 1)
    }

    func testResettingWorkoutRemovesSetsAndXP() throws {
        let plan = PlanGenerator.materialize(PlanGenerator.generate(PlanInput()), in: context)
        let day = try XCTUnwrap(plan.sortedDays.first)
        let session = WorkoutService.start(day: day, in: context, now: Date().addingTimeInterval(-7200))
        for set in session.sets ?? [] {
            set.weightKg = 40
            set.reps = 10
            set.isDone = true
        }
        _ = WorkoutService.finish(session, in: context, now: Date().addingTimeInterval(-3600))
        XCTAssertFalse(fetch(XPEvent.self).isEmpty)
        XCTAssertFalse(fetch(SetEntry.self).isEmpty)

        let workout = try XCTUnwrap(items().first { $0.kind == .workout })
        XCTAssertTrue(workout.detail.contains("Sätze"))
        ActivityLog.delete([workout], in: context)

        XCTAssertTrue(fetch(WorkoutSession.self).isEmpty)
        XCTAssertTrue(fetch(SetEntry.self).isEmpty)
        XCTAssertTrue(fetch(XPEvent.self).isEmpty)
        XCTAssertNotNil(fetch(WorkoutPlan.self).first, "Plan bleibt erhalten")
    }

    func testRunningWorkoutIsNotListed() throws {
        _ = WorkoutService.startEmpty(in: context)
        XCTAssertTrue(items().filter { $0.kind == .workout }.isEmpty)
    }
}
