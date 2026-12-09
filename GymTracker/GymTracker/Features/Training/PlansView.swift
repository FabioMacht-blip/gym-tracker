import SwiftData
import SwiftUI

/// „Meine Pläne“: alle gespeicherten Pläne. Einer ist aktiv und erscheint auf „Heute“.
struct PlansView: View {
    /// Direkt mit „Neuer Plan“ starten.
    var startsWithNewPlan = false

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator
    @Query(sort: \WorkoutPlan.createdAt, order: .reverse) private var plans: [WorkoutPlan]
    @State private var asksName = false
    @State private var newName = ""
    @State private var editing: WorkoutPlan?
    @State private var deleting: WorkoutPlan?
    @State private var showsWizard = false
    @State private var didAutoStart = false

    /// Aktiver Plan zuerst, danach die neuesten.
    private var sortedPlans: [WorkoutPlan] {
        plans.filter(\.isActive) + plans.filter { !$0.isActive }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                Text("Stell dir eigene Pläne zusammen und speichere so viele, wie du willst. Der aktive Plan erscheint auf „Heute“ – wechseln geht jederzeit.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: Spacing.s) {
                    Button {
                        Haptics.tap()
                        newName = ""
                        asksName = true
                    } label: {
                        Label("Eigener Plan", systemImage: "plus")
                    }
                    .buttonStyle(.primary)
                    Button {
                        Haptics.tap()
                        showsWizard = true
                    } label: {
                        Label("Assistent", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(.secondary)
                }

                if plans.isEmpty {
                    EmptyStateView(
                        icon: "list.bullet.clipboard",
                        title: "Noch keine Pläne",
                        message: "Leg einen eigenen Plan an oder lass dir vom Assistenten einen erstellen."
                    )
                    .card()
                }
                ForEach(sortedPlans) { plan in
                    planCard(plan)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.l)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Meine Pläne")
        .navigationDestination(item: $editing) { plan in
            PlanEditorView(plan: plan)
        }
        .alert("Neuer Plan", isPresented: $asksName) {
            TextField("Name, z. B. Push Pull Beine", text: $newName)
            Button("Abbrechen", role: .cancel) {}
            Button("Anlegen") {
                let plan = PlanLibrary.createPlan(named: newName, in: context)
                Haptics.success()
                editing = plan
            }
        } message: {
            Text("Der neue Plan wird dein aktiver Plan und erscheint auf „Heute“.")
        }
        .confirmationDialog("„\(deleting?.name ?? "")“ löschen?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Plan löschen", role: .destructive) {
                if let deleting { PlanLibrary.delete(deleting, in: context) }
                Haptics.tap()
                deleting = nil
            }
        } message: {
            Text("Deine absolvierten Trainings bleiben erhalten.")
        }
        .fullScreenCover(isPresented: $showsWizard) {
            PlanWizardView(mode: .newPlan) { showsWizard = false }
        }
        .onAppear {
            guard startsWithNewPlan, !didAutoStart else { return }
            didAutoStart = true
            asksName = true
        }
    }

    private func planCard(_ plan: WorkoutPlan) -> some View {
        let days = plan.sortedDays
        let exerciseCount = days.reduce(0) { $0 + $1.sortedExercises.count }
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: plan.isActive ? "Aktiv · auf „Heute“" : "Gespeichert", color: plan.isActive ? Theme.accent : Theme.textSecondary)
                    Text(plan.name)
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(days.count) \(days.count == 1 ? "Tag" : "Tage") · \(exerciseCount) Übungen")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Menu {
                    Button {
                        editing = plan
                    } label: {
                        Label("Bearbeiten", systemImage: "slider.horizontal.3")
                    }
                    Button {
                        PlanLibrary.duplicate(plan, in: context)
                        Haptics.success()
                    } label: {
                        Label("Duplizieren", systemImage: "plus.square.on.square")
                    }
                    Button(role: .destructive) {
                        deleting = plan
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Mehr zu \(plan.name)")
            }

            VStack(spacing: Spacing.s) {
                ForEach(days) { day in
                    HStack(spacing: Spacing.m) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(day.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(PlanEditorView.scheduleText(day) + " · \(day.sortedExercises.count) Übungen")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Button {
                            Haptics.success()
                            coordinator.start(day: day, in: context)
                        } label: {
                            Image(systemName: "play.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.onAccent)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Theme.accentFill))
                        }
                        .buttonStyle(PressScaleStyle())
                        .disabled(day.sortedExercises.isEmpty)
                        .opacity(day.sortedExercises.isEmpty ? 0.4 : 1)
                        .accessibilityLabel("\(day.name) starten")
                    }
                }
            }

            HStack(spacing: Spacing.s) {
                Button {
                    editing = plan
                } label: {
                    Label("Bearbeiten", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
                if !plan.isActive {
                    Button {
                        Haptics.success()
                        withAnimation(.snappy) { PlanLibrary.activate(plan, in: context) }
                    } label: {
                        Label("Aktivieren", systemImage: "checkmark.circle")
                    }
                    .buttonStyle(.primary)
                }
            }
        }
        .card(highlighted: plan.isActive)
    }
}

/// Einen Plan bearbeiten: Name, Trainingstage (hinzufügen, sortieren, löschen), aktiv schalten.
struct PlanEditorView: View {
    @Bindable var plan: WorkoutPlan
    @Environment(\.modelContext) private var context
    @State private var newDay: PlanDay?

    var body: some View {
        List {
            Section("Name") {
                TextField("Name des Plans", text: $plan.name)
                    .font(.system(.body, design: .default, weight: .semibold))
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(plan.sortedDays) { day in
                    NavigationLink {
                        PlanDayEditorView(day: day)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(day.name)
                                .font(.body.weight(.semibold))
                            Text(Self.scheduleText(day) + " · \(day.sortedExercises.count) Übungen · \(day.totalSets) Sätze")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .onMove(perform: move)
                .onDelete(perform: delete)

                Button {
                    Haptics.tap()
                    newDay = PlanLibrary.addDay(to: plan, in: context)
                } label: {
                    Label("Trainingstag hinzufügen", systemImage: "plus.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
            } header: {
                Text("Trainingstage")
            } footer: {
                Text("Mit Wochentagen erscheint ein Tag an diesen Tagen auf „Heute“. Ohne Wochentage ist er flexibel: Die Tage kommen reihum dran – immer der nächste nach deinem letzten Training.")
            }
            .listRowBackground(Theme.card)

            Section {
                Toggle("Aktiver Plan (auf „Heute“)", isOn: Binding(
                    get: { plan.isActive },
                    set: { isOn in
                        Haptics.selection()
                        if isOn {
                            PlanLibrary.activate(plan, in: context)
                        } else {
                            plan.isActive = false
                            try? context.save()
                        }
                    }
                ))
                .tint(Theme.accentFill)
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(plan.name.isEmpty ? "Plan" : plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .navigationDestination(item: $newDay) { day in
            PlanDayEditorView(day: day)
        }
        .onDisappear { try? context.save() }
    }

    static func scheduleText(_ day: PlanDay) -> String {
        day.weekdays.isEmpty ? "Flexibel" : day.weekdays.map(Weekday.shortName).joined(separator: ", ")
    }

    private func move(from source: IndexSet, to destination: Int) {
        var items = plan.sortedDays
        items.move(fromOffsets: source, toOffset: destination)
        for (index, item) in items.enumerated() { item.order = index }
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        let items = plan.sortedDays
        for index in offsets { PlanLibrary.deleteDay(items[index], from: plan, in: context) }
    }
}

#Preview {
    NavigationStack { PlansView() }
        .environment(WorkoutCoordinator())
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
