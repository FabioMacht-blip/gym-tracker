import AppIntents
import SwiftData

/// Kurzbefehle-Aktion „Gesundheitsdaten an Gym Tracker senden“.
/// Jedes Feld nimmt eine Health-Stichprobe oder eine Liste davon; die App rechnet Summe bzw. Durchschnitt.
struct SendHealthDataIntent: AppIntent {
    static var title: LocalizedStringResource = "Gesundheitsdaten an Gym Tracker senden"
    static var description = IntentDescription(
        "Überträgt Werte aus Apple Health (Schritte, Schlaf, Ruhepuls, HRV, Gewicht …) in Gym Tracker. Leere Felder werden ignoriert.",
        categoryName: "Gesundheit"
    )
    static var openAppWhenRun = false

    @Parameter(title: "Schritte", description: "Health-Stichproben „Schritte“ (gruppiert nach Tag) – werden addiert.")
    var steps: [Double]?

    @Parameter(title: "Aktive Energie (kcal)", description: "Werden addiert.")
    var activeKcal: [Double]?

    @Parameter(title: "Ruheenergie (kcal)", description: "Werden addiert.")
    var restingKcal: [Double]?

    @Parameter(title: "Ruhepuls (bpm)", description: "Durchschnitt.")
    var restingHeartRate: [Double]?

    @Parameter(title: "Herzfrequenzvariabilität (ms)", description: "Durchschnitt.")
    var hrv: [Double]?

    @Parameter(title: "Schlaf (Dauer)", description: "Dauer der Schlafphasen – Sekunden, Minuten oder Stunden. Wird addiert.")
    var sleep: [Double]?

    @Parameter(title: "Gewicht (kg)")
    var weight: [Double]?

    @Parameter(title: "Körperfett (%)")
    var bodyFat: [Double]?

    @Parameter(title: "Blutdruck oben (systolisch)")
    var systolic: [Double]?

    @Parameter(title: "Blutdruck unten (diastolisch)")
    var diastolic: [Double]?

    @Parameter(title: "Datum", description: "Leer = heute.")
    var date: Date?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let payload = HealthPayload(
            date: date,
            steps: steps ?? [],
            activeKcal: activeKcal ?? [],
            restingKcal: restingKcal ?? [],
            restingHeartRate: restingHeartRate ?? [],
            hrv: hrv ?? [],
            sleep: sleep ?? [],
            weightKg: weight ?? [],
            bodyFat: bodyFat ?? [],
            systolic: systolic ?? [],
            diastolic: diastolic ?? []
        )
        let result = HealthImport.receive(payload, context: DataStore.shared.mainContext, now: AppClock.now)
        return .result(dialog: "\(result.message)")
    }
}

struct GymTrackerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SendHealthDataIntent(),
            phrases: ["Gesundheitsdaten an \(.applicationName) senden"],
            shortTitle: "Health senden",
            systemImageName: "heart.text.square"
        )
    }
}
