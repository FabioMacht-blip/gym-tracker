import SwiftData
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
    case scanFood, searchFood, photoFood, measurements
    var id: String { rawValue }
}

/// Einstieg der App mit schwebender Tab-Leiste. Das Profil öffnet sich über den Avatar im Dashboard.
/// Über das Launch-Argument `-initialTab <name>` (heute, training, …, showcase, schnell)
/// lässt sich für Screenshots direkt ein Bildschirm öffnen.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive }) private var activePlans: [WorkoutPlan]
    @State private var coordinator = WorkoutCoordinator()
    @State private var undo = UndoCenter()
    @State private var showsOnboarding = false
    private let initialTab: String
    @State private var selection: AppTab
    @State private var showsQuickAdd: Bool
    @State private var pendingRoute: QuickRoute?
    @State private var pendingStart = false
    @State private var route: QuickRoute?
    @State private var healthMessage: String?
    /// Screenshot `abschluss`: Zusammenfassung eines frisch beendeten Trainings.
    @State private var screenshotSummary: SummaryScreen?

    struct SummaryScreen: Identifiable {
        let id = UUID()
        let session: WorkoutSession
        let summary: WorkoutSummary
    }
    private let showcaseOnly: Bool

    init() {
        let initial = UserDefaults.standard.string(forKey: "initialTab") ?? ""
        initialTab = initial
        _selection = State(initialValue: AppTab(rawValue: ["koerper", "galerie", "uebung", "rekorde", "muskel", "ernaehrungsverlauf", "koerperverlauf", "statistik"].contains(initial) ? "fortschritt" : (initial == "plaene" ? "training" : initial)) ?? .today)
        _showsQuickAdd = State(initialValue: initial == "schnell")
        _route = State(initialValue: ["essen", "bewertung", "auswaerts"].contains(initial) ? .searchFood : (initial == "foto" ? .photoFood : nil))
        showcaseOnly = initial == "showcase"
    }

    var body: some View {
        if showcaseOnly {
            NavigationStack { ShowcaseView() }
        } else {
            TabView(selection: $selection) {
                TodayView(
                    onOpenTraining: { selection = .training },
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
                VStack(spacing: Spacing.s) {
                    if let toast = undo.toast {
                        UndoToastView(toast: toast, onUndo: { undo.undo() }, onClose: { undo.dismiss() })
                            .id(toast.id)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    FloatingTabBar(selection: $selection) { showsQuickAdd = true }
                }
                .padding(.bottom, Spacing.xs)
            }
            .ignoresSafeArea(.keyboard)
            .sheet(isPresented: $showsQuickAdd, onDismiss: {
                route = pendingRoute
                pendingRoute = nil
                if pendingStart {
                    pendingStart = false
                    startTodayOrOpenTraining()
                }
            }) {
                QuickAddSheet(
                    onStartWorkout: { pendingStart = true },
                    onScanFood: { pendingRoute = .scanFood },
                    onSearchFood: { pendingRoute = .searchFood },
                    onPhotoFood: { pendingRoute = .photoFood },
                    onMeasurements: { pendingRoute = .measurements }
                )
                .presentationDetents([.height(590), .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(32)
            }
            .sheet(item: $route) { route in
                switch route {
                case .scanFood:
                    AddFoodView(startsWithScanner: true)
                case .searchFood:
                    AddFoodView()
                case .photoFood:
                    AddFoodView(startsWithPhoto: true)
                case .measurements:
                    NavigationStack {
                        MeasurementEditorView(lastWeight: nil)
                    }
                }
            }
            .fullScreenCover(item: $coordinator.presented) { session in
                LiveWorkoutView(session: session) { coordinator.presented = nil }
                    .environment(coordinator)
            }
            .fullScreenCover(item: $screenshotSummary) { screen in
                WorkoutSummaryView(session: screen.session, summary: screen.summary) { screenshotSummary = nil }
            }
            .fullScreenCover(isPresented: $showsOnboarding) {
                PlanWizardView(mode: .onboarding) { showsOnboarding = false }
                    .interactiveDismissDisabled()
            }
            .environment(coordinator)
            .environment(undo)
            .task { handleLaunch() }
            .onOpenURL { url in
                // Health-Brücke per Link: gymtracker://health?schritte=…
                guard let payload = HealthImport.payload(from: url) else { return }
                let result = HealthImport.receive(payload, context: context, now: AppClock.now)
                Haptics.success()
                healthMessage = result.message
            }
            .alert("Apple Health", isPresented: Binding(get: { healthMessage != nil }, set: { if !$0 { healthMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(healthMessage ?? "")
            }
        }
    }

    private var todayDay: PlanDay? {
        guard let plan = activePlans.first else { return nil }
        return PlanSchedule.pick(plan: plan, sessions: WorkoutService.finishedSessions(context), now: AppClock.now)?.day
    }

    private func startTodayOrOpenTraining() {
        if let day = todayDay {
            coordinator.start(day: day, in: context)
        } else if let running = WorkoutService.unfinishedSession(context) {
            coordinator.resume(running)
        } else {
            selection = .training
        }
    }

    /// Erststart → Einrichtung; Screenshot-Modi `live` und `einrichtung`.
    private func handleLaunch() {
        switch initialTab {
        case "einrichtung":
            showsOnboarding = true
        case "abschluss":
            // Screenshot: Oberkörper A komplett abgehakt (ca. 2:30 Abstand) → Zusammenfassung mit Statistik.
            let plans = (try? context.fetch(FetchDescriptor<WorkoutPlan>())) ?? []
            guard let day = plans.first(where: \.isActive)?.sortedDays.first else { return }
            let session = WorkoutService.start(day: day, in: context)
            let ordered = (session.sets ?? []).sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
            for (index, set) in ordered.enumerated() {
                if set.weightKg == 0, set.exercise?.equipment != .bodyweight { set.weightKg = 40 }
                set.isDone = true
                set.completedAt = session.startDate.addingTimeInterval(Double(index + 1) * 150)
            }
            let end = session.startDate.addingTimeInterval(Double(ordered.count) * 150 + 240)
            let summary = WorkoutService.finish(session, in: context, now: end)
            screenshotSummary = SummaryScreen(session: session, summary: summary)
        case "aufwaermen", "pause":
            // Screenshot: Oberkörper A (Bankdrücken) frisch gestartet – Scheiben, Aufwärmsätze, Notiz.
            let plans = (try? context.fetch(FetchDescriptor<WorkoutPlan>())) ?? []
            guard let day = plans.first(where: \.isActive)?.sortedDays.first else { return }
            coordinator.start(day: day, in: context)
        case "live":
            guard let day = todayDay else { return }
            coordinator.start(day: day, in: context)
            // Für das Vorschaubild die ersten Sätze als erledigt markieren.
            let sets = (coordinator.presented?.sets ?? []).sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
            for set in sets.prefix(4) {
                if set.weightKg == 0 { set.weightKg = 60 }
                set.isDone = true
            }
        default:
            if !(profiles.first?.hasCompletedOnboarding ?? false) {
                showsOnboarding = true
            }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
