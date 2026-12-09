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
        WeeklyRecap.self,
        HealthDay.self,
        MealTemplate.self,
        MealTemplateItem.self
    ])

    /// Gesetzt, wenn der Speicher beim Start nicht geöffnet werden konnte und beiseitegelegt wurde.
    /// Die App bietet dann an, die letzte automatische Sicherung zurückzuspielen.
    @MainActor static var recoveredFromFailure = false

    /// Der eine Speicher der App – auch für Kurzbefehl-Aktionen, die ohne sichtbare App laufen.
    @MainActor static let shared: ModelContainer = makeContainer(inMemory: DemoData.isEnabled)

    @MainActor
    static func makeContainer(inMemory: Bool) -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        if let container = try? ModelContainer(for: schema, configurations: [configuration]) {
            return container
        }
        // Speicher lässt sich nicht öffnen (z. B. fehlgeschlagene Migration nach einem Update):
        // Dateien nicht löschen, sondern in einen Ordner „Defekt-…“ verschieben und neu anfangen.
        if !inMemory {
            moveAside(configuration.url)
            recoveredFromFailure = true
            if let container = try? ModelContainer(for: schema, configurations: [configuration]) {
                return container
            }
        }
        // Letzter Ausweg: nur im Arbeitsspeicher, damit die App wenigstens startet.
        let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [memory])
        } catch {
            fatalError("Datenspeicher konnte nicht geöffnet werden: \(error)")
        }
    }

    private static func moveAside(_ storeURL: URL) {
        let manager = FileManager.default
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        let base = manager.urls(for: .documentDirectory, in: .userDomainMask).first ?? storeURL.deletingLastPathComponent()
        let target = base.appendingPathComponent("Defekt-\(formatter.string(from: Date()))", isDirectory: true)
        try? manager.createDirectory(at: target, withIntermediateDirectories: true)
        for suffix in ["", "-shm", "-wal"] {
            let source = URL(fileURLWithPath: storeURL.path + suffix)
            guard manager.fileExists(atPath: source.path) else { continue }
            try? manager.moveItem(at: source, to: target.appendingPathComponent(source.lastPathComponent))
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
