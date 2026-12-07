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
        case .today: "house.fill"
        case .training: "dumbbell.fill"
        case .nutrition: "fork.knife"
        case .progress: "chart.bar.fill"
        case .profile: "person.crop.circle.fill"
        }
    }
}

/// Was nach dem Schließen des „+“-Blatts geöffnet werden soll.
enum QuickRoute: String, Identifiable {
    case scanFood, searchFood, measurements
    var id: String { rawValue }
}

/// Einstieg der App mit schwebender Tab-Leiste. Das Profil öffnet sich über den Avatar im Dashboard.
/// Über das Launch-Argument `-initialTab <name>` (heute, training, …, showcase, schnell)
/// lässt sich für Screenshots direkt ein Bildschirm öffnen.
struct RootView: View {
    @State private var selection: AppTab
    @State private var showsQuickAdd: Bool
    @State private var pendingRoute: QuickRoute?
    @State private var route: QuickRoute?
    private let showcaseOnly: Bool

    init() {
        let initial = UserDefaults.standard.string(forKey: "initialTab") ?? ""
        _selection = State(initialValue: AppTab(rawValue: initial) ?? .today)
        _showsQuickAdd = State(initialValue: initial == "schnell")
        _route = State(initialValue: initial == "essen" ? .searchFood : nil)
        showcaseOnly = initial == "showcase"
    }

    var body: some View {
        if showcaseOnly {
            NavigationStack { ShowcaseView() }
        } else {
            TabView(selection: $selection) {
                TodayView(
                    onStartWorkout: { selection = .training },
                    onOpenProfile: { selection = .profile }
                )
                .tag(AppTab.today)
                .toolbar(.hidden, for: .tabBar)

                TrainingView()
                    .tag(AppTab.training)
                    .toolbar(.hidden, for: .tabBar)

                NutritionView()
                    .tag(AppTab.nutrition)
                    .toolbar(.hidden, for: .tabBar)

                ProgressOverviewView()
                    .tag(AppTab.progress)
                    .toolbar(.hidden, for: .tabBar)

                ProfileView()
                    .tag(AppTab.profile)
                    .toolbar(.hidden, for: .tabBar)
            }
            .overlay(alignment: .bottom) {
                FloatingTabBar(selection: $selection) { showsQuickAdd = true }
                    .padding(.bottom, Spacing.xs)
            }
            .ignoresSafeArea(.keyboard)
            .sheet(isPresented: $showsQuickAdd, onDismiss: {
                route = pendingRoute
                pendingRoute = nil
            }) {
                QuickAddSheet(
                    onStartWorkout: { selection = .training },
                    onScanFood: { pendingRoute = .scanFood },
                    onSearchFood: { pendingRoute = .searchFood },
                    onMeasurements: { pendingRoute = .measurements }
                )
                .presentationDetents([.height(560), .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(32)
            }
            .sheet(item: $route) { route in
                switch route {
                case .scanFood:
                    AddFoodView(startsWithScanner: true)
                case .searchFood:
                    AddFoodView()
                case .measurements:
                    NavigationStack {
                        MeasurementEditorView(lastWeight: nil)
                    }
                }
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
