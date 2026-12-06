import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today = "heute"
    case training
    case nutrition = "ernaehrung"
    case progress = "fortschritt"
    case profile = "profil"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Heute"
        case .training: "Training"
        case .nutrition: "Ernährung"
        case .progress: "Fortschritt"
        case .profile: "Profil"
        }
    }

    var icon: String {
        switch self {
        case .today: "sun.max.fill"
        case .training: "dumbbell.fill"
        case .nutrition: "fork.knife"
        case .progress: "chart.line.uptrend.xyaxis"
        case .profile: "person.crop.circle.fill"
        }
    }
}

/// Einstieg der App. Über das Launch-Argument `-initialTab <name>` (heute, training, …, showcase)
/// lässt sich für Screenshots direkt ein Bildschirm öffnen.
struct RootView: View {
    @State private var selection: AppTab
    private let showcaseOnly: Bool

    init() {
        let initial = UserDefaults.standard.string(forKey: "initialTab") ?? ""
        _selection = State(initialValue: AppTab(rawValue: initial) ?? .today)
        showcaseOnly = initial == "showcase"
    }

    var body: some View {
        if showcaseOnly {
            NavigationStack { ShowcaseView() }
        } else {
            TabView(selection: $selection) {
                TodayView(onStartWorkout: { selection = .training })
                    .tabItem { Label(AppTab.today.title, systemImage: AppTab.today.icon) }
                    .tag(AppTab.today)

                TrainingView()
                    .tabItem { Label(AppTab.training.title, systemImage: AppTab.training.icon) }
                    .tag(AppTab.training)

                NutritionView()
                    .tabItem { Label(AppTab.nutrition.title, systemImage: AppTab.nutrition.icon) }
                    .tag(AppTab.nutrition)

                ProgressOverviewView()
                    .tabItem { Label(AppTab.progress.title, systemImage: AppTab.progress.icon) }
                    .tag(AppTab.progress)

                ProfileView()
                    .tabItem { Label(AppTab.profile.title, systemImage: AppTab.profile.icon) }
                    .tag(AppTab.profile)
            }
            .onChange(of: selection) { _, _ in Haptics.selection() }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
