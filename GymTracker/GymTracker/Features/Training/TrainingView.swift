import SwiftData
import SwiftUI

struct TrainingView: View {
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive }) private var activePlans: [WorkoutPlan]
    @AppStorage(Deload.untilKey) private var deloadUntil: Double = 0
    @Query private var allPlans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator
    @State private var focus: MuscleGroup?
    @State private var showsWizard = false
    @State private var showsPlans = false
    @State private var startsNewPlan = false
    @State private var editingPlan: WorkoutPlan?

    private var runningSession: WorkoutSession? { sessions.first { $0.endDate == nil } }
    private var finishedSessions: [WorkoutSession] { sessions.filter { $0.endDate != nil } }

    private var todayWeekday: Int { Calendar.gym.isoWeekday(of: AppClock.now) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    if let runningSession {
                        runningBanner(runningSession)
                    }
                    focusPicker
                    if let plan = activePlans.first {
                        let next = PlanSchedule.pick(plan: plan, sessions: sessions, now: AppClock.now)?.day
                        planHeader(plan)
                        ForEach(plan.sortedDays) { day in
                            dayCard(day, isNext: day.persistentModelID == next?.persistentModelID)
                        }
                        Button {
                            Haptics.tap()
                            editingPlan = plan
                        } label: {
                            Label("Trainingstag hinzufügen oder Plan bearbeiten", systemImage: "plus.circle")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
                    } else if !allPlans.isEmpty {
                        EmptyStateView(
                            icon: "list.bullet.clipboard.fill",
                            title: "Kein aktiver Plan",
                            message: "Du hast \(allPlans.count) gespeicherte \(allPlans.count == 1 ? "Plan" : "Pläne"). Wähle einen aus – er erscheint dann auf „Heute“.",
                            actionTitle: "Meine Pläne",
                            action: { showsPlans = true }
                        )
                        .card()
                    } else {
                        EmptyStateView(
                            icon: "list.bullet.clipboard.fill",
                            title: "Noch kein Trainingsplan",
                            message: "Stell dir einen eigenen Plan zusammen – oder beantworte ein paar Fragen und die App erstellt dir einen passenden.",
                            actionTitle: "Eigenen Plan anlegen",
                            action: {
                                startsNewPlan = true
                                showsPlans = true
                            }
                        )
                        .card()
                        Button {
                            showsWizard = true
                        } label: {
                            Label("Plan vom Assistenten erstellen lassen", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(.secondary)
                    }
                    Button {
                        Haptics.tap()
                        coordinator.startEmpty(in: context)
                    } label: {
                        Label("Freies Training starten", systemImage: "bolt.fill")
                    }
                    .buttonStyle(.secondary)
                    libraryCard
                    historyCard
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.l)
            }
            .screenBackground()
            .floatingTabBarInset()
            .navigationTitle("Training")
            .fullScreenCover(isPresented: $showsWizard) {
                PlanWizardView(mode: .newPlan) { showsWizard = false }
            }
            .navigationDestination(isPresented: $showsPlans) {
                PlansView(startsWithNewPlan: startsNewPlan)
                    .onDisappear { startsNewPlan = false }
            }
            .navigationDestination(item: $editingPlan) { plan in
                PlanEditorView(plan: plan)
            }
            .onAppear {
                if UserDefaults.standard.string(forKey: "initialTab") == "plaene", !showsPlans {
                    showsPlans = true
                }
            }
        }
    }

    private func runningBanner(_ session: WorkoutSession) -> some View {
        Button {
            Haptics.tap()
            coordinator.resume(session)
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.primaryFill))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Training läuft")
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(session.planDayName) · \(session.completedSets.count) Sätze erledigt")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Text("Fortsetzen")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
            }
            .highlightCard()
        }
        .buttonStyle(PressScaleStyle())
    }

    private func planHeader(_ plan: WorkoutPlan) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Overline(text: "Aktiver Plan")
                Text(plan.name)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            Button {
                Haptics.tap()
                showsPlans = true
            } label: {
                Label(allPlans.count > 1 ? "Pläne (\(allPlans.count))" : "Meine Pläne", systemImage: "square.stack.3d.up")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, Spacing.s + 2)
                    .padding(.vertical, Spacing.xs + 2)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
            }
            .buttonStyle(.plain)
            Menu {
                Button {
                    editingPlan = plan
                } label: {
                    Label("Plan bearbeiten", systemImage: "slider.horizontal.3")
                }
                Button {
                    showsPlans = true
                } label: {
                    Label("Meine Pläne", systemImage: "square.stack.3d.up")
                }
                Button {
                    startsNewPlan = true
                    showsPlans = true
                } label: {
                    Label("Neuer eigener Plan", systemImage: "plus")
                }
                Button {
                    showsWizard = true
                } label: {
                    Label("Plan vom Assistenten", systemImage: "wand.and.stars")
                }
                Divider()
                if deloadUntil > AppClock.now.timeIntervalSince1970 {
                    Button {
                        Deload.stop()
                        deloadUntil = 0
                    } label: {
                        Label("Deload-Woche beenden", systemImage: "leaf.arrow.triangle.circlepath")
                    }
                } else {
                    Button {
                        Deload.start()
                        deloadUntil = UserDefaults.standard.double(forKey: Deload.untilKey)
                        Haptics.success()
                    } label: {
                        Label("Deload-Woche starten", systemImage: "leaf")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, Spacing.xs)
    }

    private func dayCard(_ day: PlanDay, isNext: Bool) -> some View {
        let isToday = isNext
        let schedule = day.weekdays.isEmpty ? "Flexibel" : day.weekdays.map(Weekday.shortName).joined(separator: " · ")
        let marker = isNext ? (day.weekdays.contains(todayWeekday) ? " · Heute" : " · Als Nächstes") : ""
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: schedule + marker,
                             color: isToday ? Theme.accent : Theme.textSecondary)
                    Text(day.name)
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                Text("\(day.estimatedMinutes) min")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(day.sortedExercises) { planned in
                ExerciseRow(planned: planned)
                    .opacity(matchesFocus(planned.exercise) ? 1 : 0.35)
            }
            HStack(spacing: Spacing.s) {
                NavigationLink {
                    PlanDayEditorView(day: day)
                } label: {
                    Label("Bearbeiten", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
                Button {
                    Haptics.success()
                    coordinator.start(day: day, in: context)
                } label: {
                    Label("Starten", systemImage: "play.fill")
                }
                .buttonStyle(isToday ? AnyButtonStyle(PrimaryButtonStyle()) : AnyButtonStyle(SecondaryButtonStyle()))
                .disabled(day.sortedExercises.isEmpty)
            }
            .padding(.top, Spacing.xs)
        }
        .card(highlighted: isToday)
        .animation(.snappy, value: focus)
    }

    // MARK: Fokus

    private func matchesFocus(_ exercise: Exercise?) -> Bool {
        guard let focus else { return true }
        let muscles = exercise?.primaryMuscles ?? []
        return muscles.contains { focus.muscles.contains($0) }
    }

    private var focusPicker: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                SectionHeader(title: "Fokus")
                Spacer()
                if focus != nil {
                    Button("Alle zeigen") {
                        Haptics.selection()
                        withAnimation(.snappy) { focus = nil }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, Spacing.xs)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.m) {
                    ForEach(MuscleGroup.allCases) { group in
                        Button {
                            Haptics.selection()
                            withAnimation(.snappy) { focus = focus == group ? nil : group }
                        } label: {
                            MuscleGroupCircle(group: group, isSelected: focus == group)
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.s)
            }
            .scrollClipDisabled()
        }
    }

    // MARK: Übungen

    private var filteredExercises: [Exercise] {
        exercises.filter { matchesFocus($0) }
    }

    private var libraryCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                SectionHeader(title: focus.map { "Übungen · \($0.title)" } ?? "Übungen")
                Spacer()
                Text("\(filteredExercises.count)")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            if filteredExercises.isEmpty {
                EmptyStateView(
                    icon: "dumbbell",
                    title: "Keine Übungen",
                    message: "Für diese Muskelgruppe gibt es noch keine Übung. Die große Übungsbibliothek kommt mit dem nächsten Update."
                )
            }
            // Nur eine Auswahl zeigen – alle ~100 Übungen auf einmal mit Figur wären zu langsam.
            ForEach(filteredExercises.prefix(5)) { exercise in
                ExerciseRow(
                    name: exercise.name,
                    primary: exercise.primaryMuscles,
                    secondary: exercise.secondaryMuscles,
                    detail: exercise.primaryMuscles.map(\.title).joined(separator: ", "),
                    trailing: nil
                )
            }
            if filteredExercises.count > 5 {
                NavigationLink {
                    ExerciseLibraryView(focus: focus)
                } label: {
                    Label("Alle \(filteredExercises.count) Übungen", systemImage: "list.bullet")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .card()
        .animation(.snappy, value: focus)
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                SectionHeader(title: "Verlauf")
                Spacer()
                if !finishedSessions.isEmpty {
                    NavigationLink {
                        StatsOverviewView()
                    } label: {
                        Label("Statistik", systemImage: "chart.pie.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            if finishedSessions.isEmpty {
                Text("Noch keine Trainings. Dein erstes Training erscheint hier.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(finishedSessions.prefix(8)) { session in
                NavigationLink {
                    SessionDetailView(session: session)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: Spacing.xs) {
                                Text(session.planDayName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                if session.completedSets.contains(where: \.isPersonalRecord) {
                                    Image(systemName: "trophy.fill")
                                        .font(.caption)
                                        .foregroundStyle(Theme.gold)
                                }
                            }
                            Text(Fmt.weekdayDayMonth(session.startDate))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Text(Fmt.volume(session.volume))
                            .font(.number(15, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }
}

/// Vollständige Übungsbibliothek mit Suche (lazy geladen).
struct ExerciseLibraryView: View {
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var focus: MuscleGroup?
    @State private var search = ""

    init(focus: MuscleGroup? = nil) {
        _focus = State(initialValue: focus)
    }

    private var filtered: [Exercise] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return exercises.filter { exercise in
            let matchesGroup = focus.map { group in exercise.primaryMuscles.contains { group.muscles.contains($0) } } ?? true
            let matchesSearch = query.isEmpty || exercise.name.lowercased().contains(query)
            return matchesGroup && matchesSearch
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.s, pinnedViews: []) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.m) {
                        ForEach(MuscleGroup.allCases) { group in
                            Button {
                                Haptics.selection()
                                withAnimation(.snappy) { focus = focus == group ? nil : group }
                            } label: {
                                MuscleGroupCircle(group: group, isSelected: focus == group)
                            }
                            .buttonStyle(PressScaleStyle())
                        }
                    }
                    .padding(.vertical, Spacing.s)
                }
                .scrollClipDisabled()

                if filtered.isEmpty {
                    EmptyStateView(icon: "magnifyingglass", title: "Nichts gefunden", message: "Probier einen anderen Namen oder eine andere Muskelgruppe.")
                }
                ForEach(filtered) { exercise in
                    NavigationLink {
                        ExerciseDetailView(exerciseKey: exercise.key, fallbackName: exercise.name)
                    } label: {
                        ExerciseRow(
                            name: exercise.name,
                            primary: exercise.primaryMuscles,
                            secondary: exercise.secondaryMuscles,
                            detail: exercise.primaryMuscles.map(\.title).joined(separator: ", "),
                            trailing: nil
                        )
                        .padding(.horizontal, Spacing.m)
                        .padding(.vertical, Spacing.xs)
                        .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.card))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.l)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Übungen")
        .searchable(text: $search, prompt: "Übung suchen")
    }
}

#Preview {
    TrainingView()
        .environment(WorkoutCoordinator())
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
