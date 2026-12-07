import SwiftData
import XCTest
@testable import GymTracker

/// Spielt einen echten Erststart ohne Demo-Daten durch: Grunddaten → Plan → Training → Abschluss →
/// Essen/Wasser → Auswertungen → Sicherung. Prüft die Logik, die die Bildschirme aufrufen.
@MainActor
final class BetaSmokeTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let defaults = UserDefaults(suiteName: "BetaSmokeTests")!

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
        DataStore.bootstrap(container.mainContext)
        defaults.removePersistentDomain(forName: "BetaSmokeTests")
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    private func fetch<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    func testFreshInstallHasProfileLibraryAndFoods() {
        let profiles = fetch(UserProfile.self)
        XCTAssertEqual(profiles.count, 1)
        XCTAssertFalse(profiles[0].hasCompletedOnboarding, "Erststart muss die Einrichtung zeigen")
        XCTAssertGreaterThan(fetch(Exercise.self).count, 50)
        XCTAssertGreaterThan(fetch(FoodItem.self).count, 30)
        XCTAssertTrue(fetch(WorkoutSession.self).isEmpty)

        // Zweiter Start legt nichts doppelt an.
        DataStore.bootstrap(context)
        XCTAssertEqual(fetch(UserProfile.self).count, 1)
        let foods = fetch(FoodItem.self).count
        FoodCatalog.seedIfNeeded(context)
        XCTAssertEqual(fetch(FoodItem.self).count, foods)
    }

    func testPlanWorkoutFinishAndRecords() throws {
        // Einrichtung: Plan aus Standardangaben, für alle Ausrüstungs-Varianten.
        for setup in TrainingSetup.allCases {
            var input = PlanInput()
            input.setup = setup
            let blueprint = PlanGenerator.generate(input)
            XCTAssertFalse(blueprint.days.isEmpty, "Plan für \(setup) ist leer")
            XCTAssertTrue(blueprint.days.allSatisfy { !$0.items.isEmpty }, "Tag ohne Übungen bei \(setup)")
        }
        let plan = PlanGenerator.materialize(PlanGenerator.generate(PlanInput()), in: context)
        XCTAssertTrue(plan.isActive)
        let day = try XCTUnwrap(plan.sortedDays.first)
        XCTAssertFalse(day.sortedExercises.isEmpty)
        XCTAssertTrue(day.sortedExercises.allSatisfy { $0.exercise != nil }, "Plan verweist auf fehlende Übung")

        // Erstes Training: starten, Sätze ausfüllen, abschließen.
        let start = Date().addingTimeInterval(-3 * 86_400)
        let first = WorkoutService.start(day: day, in: context, now: start)
        XCTAssertNotNil(WorkoutService.unfinishedSession(context), "laufendes Training muss fortsetzbar sein")
        let firstSets = first.sets ?? []
        XCTAssertEqual(firstSets.count, day.totalSets)
        for set in firstSets {
            set.weightKg = set.exercise?.equipment == .bodyweight ? 0 : 40
            set.reps = 10
            set.isDone = true
            set.completedAt = start
        }
        let firstSummary = WorkoutService.finish(first, in: context, now: start.addingTimeInterval(3600))
        XCTAssertEqual(firstSummary.sets, firstSets.count)
        XCTAssertTrue(firstSummary.records.isEmpty, "erstes Training hat keinen Vergleich")
        XCTAssertGreaterThan(firstSummary.xp, 0)
        XCTAssertNil(WorkoutService.unfinishedSession(context))

        // Zweites Training: Vorschläge kommen aus dem ersten, schwerer → Rekorde.
        let secondStart = Date().addingTimeInterval(-86_400)
        let second = WorkoutService.start(day: day, in: context, now: secondStart)
        let secondSets = second.sets ?? []
        XCTAssertTrue(secondSets.contains { $0.weightKg > 0 || $0.reps > 0 }, "Vorschläge fehlen")
        for (index, set) in secondSets.enumerated() {
            set.weightKg = set.exercise?.equipment == .bodyweight ? 0 : 45
            set.reps = set.exercise?.equipment == .bodyweight ? 12 : 10
            set.isDone = index != 0 // ein Satz nicht erledigt → wird beim Abschluss entfernt
        }
        let secondSummary = WorkoutService.finish(second, in: context, now: secondStart.addingTimeInterval(3600))
        XCTAssertEqual(secondSummary.sets, secondSets.count - 1)
        XCTAssertFalse(secondSummary.records.isEmpty, "schwereres Training muss Rekorde zeigen")
        XCTAssertEqual(WorkoutService.finishedSessions(context).count, 2)

        // Auswertungen auf echten Daten.
        let sessions = fetch(WorkoutSession.self)
        let logs = SessionLog.logs(from: sessions, now: Date())
        XCTAssertEqual(logs.count, 2)
        let histories = ExerciseHistoryEngine.histories(logs)
        XCTAssertFalse(histories.isEmpty)
        XCTAssertFalse(ExerciseHistoryEngine.recentRecords(histories).isEmpty)
        let snapshot = MotivationSnapshot(now: Date(), sessions: sessions, profile: fetch(UserProfile.self).first, meals: [], water: [])
        XCTAssertFalse(snapshot.earned.isEmpty, "erstes Training gibt ein Abzeichen")
        let progress = ProgressViewModel(now: Date(), sessions: sessions)
        XCTAssertEqual(progress.sessionsCount, 2)
        XCTAssertGreaterThan(progress.totalVolume, 0)
    }

    func testEmptyWorkoutCanBeDiscarded() {
        let session = WorkoutService.startEmpty(in: context)
        XCTAssertNotNil(WorkoutService.unfinishedSession(context))
        WorkoutService.discard(session, in: context)
        XCTAssertNil(WorkoutService.unfinishedSession(context))
        XCTAssertTrue(fetch(WorkoutSession.self).isEmpty)
    }

    func testNutritionWaterAndMeasurements() throws {
        let banana = try XCTUnwrap(fetch(FoodItem.self).first { $0.name == "Banane" } ?? fetch(FoodItem.self).first)
        let now = Date()
        context.insert(MealEntry(date: now, mealType: .breakfast, food: banana, grams: 120))
        context.insert(WaterEntry(date: now, milliliters: 500))
        context.insert(BodyMeasurement(date: now, weightKg: 80))
        try context.save()

        let meals = fetch(MealEntry.self)
        XCTAssertEqual(meals.count, 1)
        XCTAssertEqual(meals[0].kcal, banana.kcalPer100g * 1.2, accuracy: 0.01)
        let today = MotivationSnapshot.days(meals: meals, water: fetch(WaterEntry.self), now: now, calendar: .gym, includeToday: true)
        XCTAssertEqual(today.count, 1)
        XCTAssertEqual(today.first?.waterMl, 500)
        // Heute zählt für Serien erst, wenn der Tag vorbei ist.
        XCTAssertTrue(MotivationSnapshot.days(meals: meals, water: [], now: now, calendar: .gym).isEmpty)

        let profile = try XCTUnwrap(fetch(UserProfile.self).first)
        profile.heightCm = 180
        profile.birthDate = Calendar.gym.date(byAdding: .year, value: -30, to: now)
        profile.sex = .male
        let goals = try XCTUnwrap(profile.suggestedGoals(weightKg: 80, now: now))
        XCTAssertGreaterThan(goals.calories, 1500)
        XCTAssertGreaterThan(goals.protein, 80)
    }

    func testBackupOfRealUseRestoresIntoFreshInstall() throws {
        let plan = PlanGenerator.materialize(PlanGenerator.generate(PlanInput()), in: context)
        let day = try XCTUnwrap(plan.sortedDays.first)
        let session = WorkoutService.start(day: day, in: context, now: Date().addingTimeInterval(-7200))
        for set in session.sets ?? [] {
            set.weightKg = 50
            set.reps = 8
            set.isDone = true
        }
        _ = WorkoutService.finish(session, in: context, now: Date().addingTimeInterval(-3600))
        let food = try XCTUnwrap(fetch(FoodItem.self).first)
        food.isFavorite = true
        context.insert(MealEntry(date: Date(), mealType: .lunch, food: food, grams: 200))
        context.insert(WaterEntry(date: Date(), milliliters: 750))
        try context.save()

        let data = try Backup.encode(try Backup.make(from: context, defaults: defaults))

        // Neues iPhone / neu installiert: leerer Speicher mit Grunddaten.
        let fresh = DataStore.makeContainer(inMemory: true)
        DataStore.bootstrap(fresh.mainContext)
        try Backup.restore(try Backup.decode(data), into: fresh.mainContext, defaults: defaults)

        let restoredSessions = try fresh.mainContext.fetch(FetchDescriptor<WorkoutSession>())
        XCTAssertEqual(restoredSessions.count, 1)
        let restoredSets = restoredSessions[0].sets ?? []
        XCTAssertEqual(restoredSets.count, (session.sets ?? []).count)
        XCTAssertTrue(restoredSets.allSatisfy { $0.exercise != nil }, "Sätze müssen ihre Übung behalten")
        let restoredPlans = try fresh.mainContext.fetch(FetchDescriptor<WorkoutPlan>())
        XCTAssertEqual(restoredPlans.filter(\.isActive).count, 1)
        XCTAssertEqual(try fresh.mainContext.fetchCount(FetchDescriptor<MealEntry>()), 1)
        XCTAssertEqual(try fresh.mainContext.fetch(FetchDescriptor<WaterEntry>()).first?.milliliters, 750)
        XCTAssertEqual(try fresh.mainContext.fetchCount(FetchDescriptor<UserProfile>()), 1)
        XCTAssertTrue(try fresh.mainContext.fetch(FetchDescriptor<FoodItem>()).contains { $0.isFavorite && $0.name == food.name })
    }
}
