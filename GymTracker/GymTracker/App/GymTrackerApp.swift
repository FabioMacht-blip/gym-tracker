import SwiftData
import SwiftUI

@main
struct GymTrackerApp: App {
    private let container: ModelContainer
    @AppStorage("appearance") private var appearance: String = AppearanceSetting.dark.rawValue

    init() {
        container = DataStore.makeContainer(inMemory: DemoData.isEnabled)
        if DemoData.isEnabled {
            DemoData.seed(into: container.mainContext)
        } else {
            DataStore.bootstrap(container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(colorScheme)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }

    private var colorScheme: ColorScheme? {
        switch AppearanceSetting(rawValue: appearance) ?? .dark {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}
