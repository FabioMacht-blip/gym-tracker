import SwiftData
import XCTest
@testable import GymTracker

final class GymMathTests: XCTestCase {
    // MARK: Scheiben

    func testPlatesPerSide() {
        let result = PlateCalculator.plates(for: 100, bar: 20)
        XCTAssertEqual(result?.perSide, [25, 15])
        XCTAssertEqual(result?.isExact, true)
        XCTAssertEqual(PlateCalculator.plates(for: 87.5, bar: 20)?.perSide, [25, 5, 2.5, 1.25])
        XCTAssertEqual(PlateCalculator.plates(for: 140, bar: 20)?.perSide, [25, 25, 10])
        XCTAssertEqual(PlateCalculator.plates(for: 20, bar: 20)?.perSide, [])
        XCTAssertNil(PlateCalculator.plates(for: 15, bar: 20))
    }

    func testPlatesNotExact() {
        let result = PlateCalculator.plates(for: 61, bar: 20)
        XCTAssertEqual(result?.perSide, [20])
        XCTAssertEqual(result?.isExact, false)
        XCTAssertEqual(result?.loaded, 60)
        XCTAssertEqual(result?.remainder ?? 0, 1, accuracy: 0.001)
    }

    func testPlateText() {
        XCTAssertEqual(PlateCalculator.text([25, 25, 10]), "2 × 25 + 10")
        XCTAssertEqual(PlateCalculator.text([20, 2.5]), "20 + 2,5")
        XCTAssertEqual(PlateCalculator.text([]), "nur Stange")
        XCTAssertEqual(PlateCalculator.text([25, 1.25]), "25 + 1,25")
    }

    // MARK: Aufwärmen

    func testBarbellWarmup() {
        XCTAssertEqual(WarmupPlanner.sets(working: 100, equipment: .barbell), [
            WarmupSet(weight: 20, reps: 10), WarmupSet(weight: 40, reps: 8),
            WarmupSet(weight: 60, reps: 5), WarmupSet(weight: 80, reps: 3)
        ])
        XCTAssertEqual(WarmupPlanner.sets(working: 50, equipment: .barbell), [
            WarmupSet(weight: 20, reps: 10), WarmupSet(weight: 25, reps: 8), WarmupSet(weight: 37.5, reps: 4)
        ])
    }

    func testWarmupNeverReachesWorkingWeightAndRises() {
        for equipment in [Equipment.barbell, .dumbbell, .machine, .cable] {
            for working in stride(from: 5.0, through: 200, by: 7.5) {
                let sets = WarmupPlanner.sets(working: working, equipment: equipment)
                XCTAssertTrue(sets.allSatisfy { $0.weight < working }, "\(equipment) \(working)")
                XCTAssertEqual(sets.map(\.weight), sets.map(\.weight).sorted(), "\(equipment) \(working)")
                XCTAssertEqual(Set(sets.map(\.weight)).count, sets.count)
            }
        }
    }

    func testNoWarmupWithoutWeight() {
        XCTAssertTrue(WarmupPlanner.sets(working: 0, equipment: .barbell).isEmpty)
        XCTAssertTrue(WarmupPlanner.sets(working: 40, equipment: .bodyweight).isEmpty)
    }

    // MARK: Deload

    func testDeloadSetsAndWeight() {
        XCTAssertEqual(Deload.sets(4), 2)
        XCTAssertEqual(Deload.sets(3), 2)
        XCTAssertEqual(Deload.sets(1), 1)
        XCTAssertEqual(Deload.weight(100, increment: 2.5), 90)
        XCTAssertEqual(Deload.weight(62.5, increment: 2.5), 55)
        XCTAssertEqual(Deload.weight(0, increment: 2.5), 0)
        XCTAssertEqual(Deload.weight(10, increment: 0), 10, "Körpergewicht bleibt")
    }

    private let calendar = Calendar.gym

    /// Thursday of a fixed week, plus training dates `perWeek` times a week for `weeks` weeks (current week included).
    private func dates(weeks: Int, perWeek: Int, now: Date) -> [Date] {
        let monday = calendar.startOfWeek(for: now)
        var result: [Date] = []
        for week in 0..<weeks {
            guard let start = calendar.date(byAdding: .weekOfYear, value: -week, to: monday) else { continue }
            for day in 0..<perWeek {
                if let date = calendar.date(byAdding: .hour, value: day * 48 + 9, to: start), date <= now { result.append(date) }
            }
        }
        return result
    }

    func testHardWeekStreak() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 20))! // Donnerstag
        XCTAssertEqual(Deload.hardWeekStreak(trainingDates: dates(weeks: 7, perWeek: 3, now: now), now: now), 7)
        // Laufende Woche mit nur 1 Training unterbricht nicht.
        var mostly = dates(weeks: 7, perWeek: 3, now: now).filter { !calendar.isDate($0, equalTo: now, toGranularity: .weekOfYear) }
        mostly.append(calendar.startOfWeek(for: now).addingTimeInterval(9 * 3600))
        XCTAssertEqual(Deload.hardWeekStreak(trainingDates: mostly, now: now), 6)
        // Eine lockere Woche dazwischen beendet die Serie.
        let gap = calendar.date(byAdding: .weekOfYear, value: -3, to: now)!
        let withGap = dates(weeks: 7, perWeek: 3, now: now).filter { !calendar.isDate($0, equalTo: gap, toGranularity: .weekOfYear) }
        XCTAssertEqual(Deload.hardWeekStreak(trainingDates: withGap, now: now), 3)
        // Nach einem Deload zählt es neu.
        let lastDeload = calendar.date(byAdding: .weekOfYear, value: -2, to: calendar.startOfWeek(for: now))!
        XCTAssertEqual(Deload.hardWeekStreak(trainingDates: dates(weeks: 7, perWeek: 3, now: now), since: lastDeload, now: now), 3)
    }

    func testAdvice() {
        let now = Date()
        XCTAssertEqual(Deload.advice(streak: 6, plateaus: 0, now: now, activeUntil: nil, snoozedUntil: nil)?.reason, .longStreak)
        XCTAssertEqual(Deload.advice(streak: 4, plateaus: 2, now: now, activeUntil: nil, snoozedUntil: nil)?.reason, .plateaus(2))
        XCTAssertNil(Deload.advice(streak: 4, plateaus: 1, now: now, activeUntil: nil, snoozedUntil: nil))
        XCTAssertNil(Deload.advice(streak: 8, plateaus: 0, now: now, activeUntil: nil, snoozedUntil: now.addingTimeInterval(3600)))
        XCTAssertNil(Deload.advice(streak: 8, plateaus: 0, now: now, activeUntil: now.addingTimeInterval(3600), snoozedUntil: nil))
    }

    func testDeloadStateLifecycle() {
        let defaults = UserDefaults(suiteName: "GymMathTests")!
        defaults.removePersistentDomain(forName: "GymMathTests")
        let now = Date()
        XCTAssertFalse(Deload.isActive(defaults, now: now))
        Deload.start(defaults, now: now)
        XCTAssertTrue(Deload.isActive(defaults, now: now))
        XCTAssertFalse(Deload.isActive(defaults, now: now.addingTimeInterval(8 * 86_400)))
        Deload.stop(defaults, now: now)
        XCTAssertFalse(Deload.isActive(defaults, now: now))
        XCTAssertEqual(Deload.lastEnd(defaults)?.timeIntervalSince1970 ?? 0, now.timeIntervalSince1970, accuracy: 1)
    }
}

@MainActor
final class DeloadWorkoutTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
    }

    func testDeloadSessionHalvesSetsAndIsIgnoredForProgression() throws {
        let library = ExerciseLibrary.seed(context)
        let bench = try XCTUnwrap(library["bench_press"])
        let plan = PlanLibrary.createPlan(named: "Test", in: context)
        let day = plan.sortedDays[0]
        day.exercises = [PlannedExercise(exercise: bench, targetSets: 4, repMin: 6, repMax: 8, restSeconds: 150, order: 0)]

        // Normales Training: 4 × 100 kg × 6.
        let start = Date().addingTimeInterval(-3 * 86_400)
        let normal = WorkoutService.start(day: day, in: context, now: start, deload: false)
        for set in normal.sets ?? [] {
            set.weightKg = 100
            set.reps = 6
            set.isDone = true
        }
        _ = WorkoutService.finish(normal, in: context, now: start.addingTimeInterval(3600))

        // Deload: halb so viele Sätze, ca. 10 % leichter.
        let deload = WorkoutService.start(day: day, in: context, now: start.addingTimeInterval(86_400), deload: true)
        XCTAssertTrue(deload.isDeload)
        XCTAssertEqual(deload.sets?.count, 2)
        XCTAssertEqual(deload.sets?.first?.weightKg, 90)
        for set in deload.sets ?? [] { set.isDone = true }
        _ = WorkoutService.finish(deload, in: context, now: start.addingTimeInterval(86_400 + 3600))

        // Danach richtet sich der Vorschlag wieder nach dem normalen Training (100 kg), nicht nach dem Deload.
        let next = WorkoutService.start(day: day, in: context, now: start.addingTimeInterval(2 * 86_400), deload: false)
        XCTAssertEqual(next.sets?.count, 4)
        XCTAssertEqual(next.sets?.first?.weightKg, 100)
        XCTAssertFalse(next.isDeload)
    }
}

@MainActor
final class MealRepeatTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let calendar = Calendar.gym

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
    }

    private func food(_ name: String, kcal: Double = 100, protein: Double = 10) -> FoodItem {
        let item = FoodItem(name: name, kcal: kcal, protein: protein, carbs: 10, fat: 2)
        context.insert(item)
        return item
    }

    private func allMeals() -> [MealEntry] { (try? context.fetch(FetchDescriptor<MealEntry>())) ?? [] }

    func testCopyYesterday() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8))!
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let oats = food("Haferflocken", kcal: 370)
        let skyr = food("Skyr", kcal: 63)
        let creatine = food("Creatin Monohydrat", kcal: 0, protein: 0)
        context.insert(MealEntry(date: yesterday, mealType: .breakfast, food: oats, grams: 80))
        context.insert(MealEntry(date: yesterday, mealType: .breakfast, food: skyr, grams: 250))
        context.insert(MealEntry(date: yesterday, mealType: .breakfast, food: creatine, grams: 5))
        context.insert(MealEntry(date: yesterday, mealType: .lunch, food: oats, grams: 50))

        let previous = MealRepeat.previousDay(allMeals(), of: .breakfast, before: now)
        XCTAssertEqual(previous.count, 2, "Creatin hat seine eigene Karte")
        let created = MealRepeat.copy(previous, to: now, mealType: .breakfast, now: now, in: context)
        XCTAssertEqual(created.count, 2)
        let today = MealRepeat.entries(allMeals(), of: .breakfast, on: now)
        XCTAssertEqual(today.map(\.grams).sorted(), [80, 250])
        XCTAssertEqual(today.first?.date, now)
        XCTAssertEqual(oats.lastUsed, now)
    }

    func testCopyToPastDayUsesNoon() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8))!
        let past = calendar.date(byAdding: .day, value: -3, to: now)!
        let date = MealRepeat.entryDate(for: past, now: now)
        XCTAssertEqual(calendar.component(.hour, from: date), 12)
        XCTAssertTrue(calendar.isDate(date, inSameDayAs: past))
    }

    func testSaveAndApplyTemplate() throws {
        let now = Date()
        let oats = food("Haferflocken", kcal: 370, protein: 13)
        let skyr = food("Skyr", kcal: 63, protein: 11)
        let entries = [
            MealEntry(date: now, mealType: .breakfast, food: oats, grams: 90),
            MealEntry(date: now, mealType: .breakfast, food: skyr, grams: 250)
        ]
        entries.forEach { context.insert($0) }

        let template = try XCTUnwrap(MealRepeat.saveTemplate(named: "  Proteinfrühstück ", mealType: .breakfast, from: entries, in: context))
        XCTAssertEqual(template.name, "Proteinfrühstück")
        XCTAssertEqual(template.sortedItems.map(\.grams), [90, 250])
        XCTAssertEqual(template.kcal, 370 * 0.9 + 63 * 2.5, accuracy: 0.01)

        let tomorrow = now.addingTimeInterval(86_400)
        let created = MealRepeat.apply(template, to: tomorrow, mealType: .snack, now: tomorrow, in: context)
        XCTAssertEqual(created.count, 2)
        XCTAssertTrue(created.allSatisfy { $0.mealType == .snack })
        XCTAssertEqual(template.lastUsed, tomorrow)
        XCTAssertEqual(allMeals().count, 4)
        XCTAssertNil(MealRepeat.saveTemplate(named: "Leer", mealType: .lunch, from: [], in: context))
    }

    func testTemplatesSortPreferredMealFirst() {
        let old = MealTemplate(name: "Mittag", mealType: .lunch, createdAt: Date().addingTimeInterval(-100))
        let new = MealTemplate(name: "Snack", mealType: .snack, createdAt: Date())
        XCTAssertEqual(MealRepeat.sorted([new, old], preferring: .lunch).map(\.name), ["Mittag", "Snack"])
        XCTAssertEqual(MealRepeat.sorted([old, new], preferring: nil).map(\.name), ["Snack", "Mittag"])
    }

    func testBackupKeepsTemplatesNotesAndDeload() throws {
        let source = DataStore.makeContainer(inMemory: true)
        DemoData.seed(into: source.mainContext)
        let deload = WorkoutSession(startDate: Date().addingTimeInterval(-3600), planDayName: "Deload")
        deload.endDate = Date()
        deload.isDeload = true
        source.mainContext.insert(deload)
        try source.mainContext.save()

        let defaults = UserDefaults(suiteName: "MealRepeatTests")!
        let file = try Backup.decode(try Backup.encode(try Backup.make(from: source.mainContext, defaults: defaults)))
        XCTAssertEqual(file.mealTemplates?.count, 2)
        XCTAssertEqual(file.exerciseNotes?["bench_press"], "Griff: Zeigefinger am Ring · Schulterblätter zusammen")

        let target = DataStore.makeContainer(inMemory: true)
        try Backup.restore(file, into: target.mainContext, defaults: defaults)
        let templates = try target.mainContext.fetch(FetchDescriptor<MealTemplate>())
        XCTAssertEqual(templates.count, 2)
        XCTAssertEqual(templates.first { $0.name == "Proteinfrühstück" }?.sortedItems.count, 3)
        let exercises = try target.mainContext.fetch(FetchDescriptor<Exercise>())
        XCTAssertTrue(exercises.first { $0.key == "bench_press" }?.userNote.hasPrefix("Griff") ?? false)
        let sessions = try target.mainContext.fetch(FetchDescriptor<WorkoutSession>())
        XCTAssertEqual(sessions.filter(\.isDeload).count, 1)
    }
}
