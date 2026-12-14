import SwiftData
import SwiftUI

/// Einen Trainingstag bearbeiten: Name, Wochentage, Übungen (hinzufügen, sortieren, löschen, anpassen).
struct PlanDayEditorView: View {
    @Bindable var day: PlanDay

    @Environment(\.modelContext) private var context
    @Environment(WorkoutCoordinator.self) private var coordinator
    @State private var showsPicker = false

    var body: some View {
        List {
            Section {
                TextField("Name", text: $day.name)
                    .font(.system(.body, design: .default, weight: .semibold))
                HStack(spacing: Spacing.xs) {
                    ForEach(1...7, id: \.self) { weekday in
                        let selected = day.weekdays.contains(weekday)
                        Button {
                            Haptics.selection()
                            toggle(weekday)
                        } label: {
                            Text(Weekday.shortName(weekday))
                                .font(.system(.caption, design: .default, weight: .bold))
                                .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(Circle().fill(selected ? Theme.accentFill : Theme.cardRaised))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } header: {
                Text("Tag")
            } footer: {
                Text(day.weekdays.isEmpty
                     ? "Kein Wochentag gewählt: flexibel – kommt reihum dran, wann immer du trainierst."
                     : "Erscheint an diesen Tagen auf „Heute“. Alle abwählen = flexibel.")
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach(day.sortedExercises) { planned in
                    NavigationLink {
                        PlannedExerciseEditorView(planned: planned)
                    } label: {
                        ExerciseRow(planned: planned)
                    }
                }
                .onMove(perform: move)
                .onDelete(perform: delete)

                Button {
                    showsPicker = true
                } label: {
                    Label("Übung hinzufügen", systemImage: "plus.circle.fill")
                        .font(.system(.body, design: .default, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            } header: {
                Text("\(day.sortedExercises.count) Übungen · \(day.totalSets) Sätze · ca. \(day.estimatedMinutes) min")
            } footer: {
                Text("Antippen zum Anpassen, nach links wischen zum Löschen, „Bearbeiten“ zum Sortieren.")
            }
            .listRowBackground(Theme.card)

            Section {
                Button {
                    Haptics.success()
                    coordinator.start(day: day, in: context)
                } label: {
                    Label("Training starten", systemImage: "play.fill")
                }
                .buttonStyle(.primary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .disabled(day.sortedExercises.isEmpty)
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(day.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(isPresented: $showsPicker) {
            ExercisePickerView { exercise in
                add(exercise)
            }
        }
        .onDisappear { try? context.save() }
    }

    private func toggle(_ weekday: Int) {
        if let index = day.weekdays.firstIndex(of: weekday) {
            day.weekdays.remove(at: index)
        } else {
            day.weekdays = (day.weekdays + [weekday]).sorted()
        }
        try? context.save()
    }

    private func move(from source: IndexSet, to destination: Int) {
        var items = day.sortedExercises
        items.move(fromOffsets: source, toOffset: destination)
        for (index, item) in items.enumerated() { item.order = index }
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        let items = day.sortedExercises
        for index in offsets {
            let item = items[index]
            day.exercises = (day.exercises ?? []).filter { $0.persistentModelID != item.persistentModelID }
            context.delete(item)
        }
        for (index, item) in day.sortedExercises.enumerated() { item.order = index }
        try? context.save()
    }

    private func add(_ exercise: Exercise) {
        let compound = exercise.isCompound
        let planned = PlannedExercise(
            exercise: exercise,
            targetSets: 3,
            repMin: exercise.isTimed ? 30 : (compound ? 8 : 10),
            repMax: exercise.isTimed ? 60 : (compound ? 10 : 15),
            restSeconds: compound ? 120 : 75,
            order: (day.sortedExercises.map(\.order).max() ?? -1) + 1
        )
        day.exercises = (day.exercises ?? []) + [planned]
        try? context.save()
    }
}

/// Sätze, Wiederholungen und Pause einer Übung im Plan.
struct PlannedExerciseEditorView: View {
    @Bindable var planned: PlannedExercise
    @Environment(\.modelContext) private var context
    @State private var showsPicker = false

    var body: some View {
        Form {
            if let exercise = planned.exercise {
                Section {
                    ExerciseRow(planned: planned)
                    if !exercise.instructions.isEmpty {
                        Label(exercise.instructions, systemImage: "lightbulb.fill")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Button {
                        showsPicker = true
                    } label: {
                        Label("Übung tauschen", systemImage: "arrow.triangle.2.circlepath")
                            .foregroundStyle(Theme.accent)
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Stepper("Sätze: \(planned.targetSets)", value: $planned.targetSets, in: 1...8)
                Stepper("Min. \(unit): \(planned.repMin)", value: repMin, in: 1...120, step: isTimed ? 5 : 1)
                Stepper("Max. \(unit): \(planned.repMax)", value: repMax, in: 1...120, step: isTimed ? 5 : 1)
                Stepper("Pause: \(restText)", value: $planned.restSeconds, in: 30...300, step: 15)
            } header: {
                Text("Vorgabe")
            } footer: {
                Text("Schaffst du in allen Sätzen das Maximum, schlägt die App beim nächsten Mal mehr Gewicht vor.")
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(planned.exercise?.name ?? "Übung")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsPicker) {
            ExercisePickerView { exercise in
                planned.exercise = exercise
                try? context.save()
            }
        }
        .onDisappear { try? context.save() }
    }

    private var isTimed: Bool { planned.exercise?.isTimed ?? false }
    private var unit: String { isTimed ? "Sekunden" : "Wdh." }

    private var repMin: Binding<Int> {
        Binding(get: { planned.repMin }, set: { value in
            planned.repMin = value
            if planned.repMax < value { planned.repMax = value }
        })
    }

    private var repMax: Binding<Int> {
        Binding(get: { planned.repMax }, set: { value in
            planned.repMax = value
            if planned.repMin > value { planned.repMin = value }
        })
    }

    private var restText: String {
        let seconds = planned.restSeconds
        return seconds % 60 == 0 ? "\(seconds / 60) min" : "\(seconds / 60):\(String(format: "%02d", seconds % 60)) min"
    }
}

/// Ein vergangenes Training im Detail.
struct SessionDetailView: View {
    let session: WorkoutSession
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false

    private struct ExerciseGroup: Identifiable {
        let order: Int
        let sets: [SetEntry]
        var id: Int { order }
    }

    private var groups: [ExerciseGroup] {
        Dictionary(grouping: session.completedSets) { $0.exerciseOrder }
            .map { ExerciseGroup(order: $0.key, sets: $0.value.sorted { $0.setNumber < $1.setNumber }) }
            .sorted { $0.order < $1.order }
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Datum", value: Fmt.weekdayDayMonth(session.startDate))
                if let duration = session.duration {
                    LabeledContent("Dauer", value: Fmt.minutes(duration))
                }
                LabeledContent("Volumen", value: Fmt.volume(session.volume))
                LabeledContent("Sätze", value: "\(session.completedSets.count)")
                NavigationLink {
                    SessionStatsView(session: session)
                } label: {
                    Label("Statistik & Vergleich zum letzten Mal", systemImage: "chart.pie.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .listRowBackground(Theme.card)

            ForEach(groups) { group in
                Section(group.sets.first?.exercise?.name ?? "Übung") {
                    ForEach(group.sets) { set in
                        HStack {
                            Text("Satz \(set.setNumber)")
                                .foregroundStyle(Theme.textSecondary)
                            Spacer()
                            if set.isPersonalRecord {
                                Image(systemName: "trophy.fill").foregroundStyle(Theme.gold)
                            }
                            Text(set.exercise?.isTimed == true ? "\(set.reps) s" : "\(Fmt.weight(set.weightKg)) kg × \(set.reps)")
                                .font(.number(16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                        }
                    }
                    if let exercise = group.sets.first?.exercise {
                        NavigationLink {
                            ExerciseDetailView(exerciseKey: exercise.key, fallbackName: exercise.name)
                        } label: {
                            Label("Verlauf & Rekorde", systemImage: "chart.xyaxis.line")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                SaveAsPlanButton(session: session)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            } footer: {
                Text("Speichert Übungen und Sätze als eigenen Plan – zum Wiederholen, wann immer du willst.")
            }

            Section {
                Button("Training löschen", role: .destructive) { confirmsDelete = true }
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(session.planDayName)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Training löschen?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                context.delete(session)
                try? context.save()
                dismiss()
            }
        }
    }
}
