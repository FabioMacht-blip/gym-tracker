import Foundation
import SwiftData

enum DataStore {
    static let schema = Schema([
        UserProfile.self,
        BodyMeasurement.self,
        ProgressPhoto.self,
        Exercise.self,
        ExerciseMuscle.self,
        WorkoutPlan.self,
        PlanDay.self,
        PlannedExercise.self,
        WorkoutSession.self,
        SetEntry.self,
        MuscleProgress.self,
        FoodItem.self,
        MealEntry.self,
        WaterEntry.self,
        Streak.self,
        XPEvent.self,
        Achievement.self,
        WeeklyRecap.self
    ])

    @MainActor
    static func makeContainer(inMemory: Bool) -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Datenspeicher konnte nicht geöffnet werden: \(error)")
        }
    }

    /// Legt beim ersten Start die Grunddaten an (Profil, Streaks).
    @MainActor
    static func bootstrap(_ context: ModelContext) {
        let profiles = (try? context.fetchCount(FetchDescriptor<UserProfile>())) ?? 0
        if profiles == 0 {
            context.insert(UserProfile())
        }
        let streaks = (try? context.fetch(FetchDescriptor<Streak>())) ?? []
        for type in StreakType.allCases where !streaks.contains(where: { $0.type == type }) {
            context.insert(Streak(type: type))
        }
        try? context.save()
        FoodCatalog.seedIfNeeded(context)
        ExerciseLibrary.seed(context)
    }

    /// Container mit Beispieldaten für SwiftUI-Previews.
    @MainActor
    static var preview: ModelContainer = {
        let container = makeContainer(inMemory: true)
        DemoData.seed(into: container.mainContext)
        return container
    }()
}
