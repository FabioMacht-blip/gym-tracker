import SwiftData
import SwiftUI
import UIKit

@main
struct GymTrackerApp: App {
    private let container: ModelContainer
    @AppStorage("appearance") private var appearance: String = AppearanceSetting.dark.rawValue
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsRecovery = false

    init() {
        container = DataStore.makeContainer(inMemory: DemoData.isEnabled)
        if DemoData.isEnabled {
            DemoData.seed(into: container.mainContext)
        } else {
            DataStore.bootstrap(container.mainContext)
        }
        _showsRecovery = State(initialValue: DataStore.recoveredFromFailure && AutoBackup.newest() != nil)
        Self.styleNavigationTitles()
    }

    /// Seitentitel fett und kursiv wie in der Design-Vorlage.
    private static func styleNavigationTitles() {
        func italic(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            guard let descriptor = base.fontDescriptor.withSymbolicTraits(.traitItalic) else { return base }
            return UIFont(descriptor: descriptor, size: size)
        }
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = [.font: italic(34, .heavy)]
        bar.titleTextAttributes = [.font: italic(17, .bold)]
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(colorScheme)
                .tint(Theme.accent)
                .alert("Daten wiederherstellen?", isPresented: $showsRecovery) {
                    Button("Wiederherstellen") { restoreNewest() }
                    Button("Neu anfangen", role: .cancel) {}
                } message: {
                    Text("Der Datenspeicher konnte nach dem Update nicht geöffnet werden. Die alten Dateien liegen im Ordner „Defekt“. Soll die letzte automatische Sicherung zurückgespielt werden?")
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            // Offene Änderungen (z. B. gerade eingetragene Sätze) sofort auf die Platte schreiben.
            if phase != .active, container.mainContext.hasChanges {
                try? container.mainContext.save()
            }
            // Beim Verlassen der App automatisch sichern (Dateien-App › Gym Tracker › Sicherungen).
            if phase == .background && !DataStore.recoveredFromFailure {
                AutoBackup.run(context: container.mainContext)
            }
        }
    }

    private func restoreNewest() {
        guard let url = AutoBackup.newest(),
              let data = try? Data(contentsOf: url),
              let file = try? Backup.decode(data) else { return }
        try? Backup.restore(file, into: container.mainContext)
        DataStore.recoveredFromFailure = false
    }

    private var colorScheme: ColorScheme? {
        switch AppearanceSetting(rawValue: appearance) ?? .dark {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}
