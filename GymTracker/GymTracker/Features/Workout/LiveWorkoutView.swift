import SwiftData
import SwiftUI

/// Live-Training im Vollbild: Sätze abhaken, Gewicht/Wdh. anpassen, Pausentimer, Abschluss.
struct LiveWorkoutView: View {
    @Bindable var session: WorkoutSession
    var onClose: () -> Void

    @Environment(\.modelContext) private var context
    @State private var timer = RestTimer()
    @State private var suggestions: [Int: SetSuggestion] = [:]
    @State private var lastTexts: [Int: String] = [:]
    @State private var summary: WorkoutSummary?
    @State private var showsFinishDialog = false
    @State private var showsPicker = false
    @State private var infoExercise: Exercise?
    @State private var historyExercise: Exercise?
    @State private var noteExercise: Exercise?
    @State private var noteDraft = ""
    @State private var openWarmups: Set<Int> = []
    @State private var doneWarmups: Set<String> = []
    @AppStorage(PlateCalculator.barKey) private var barWeight = PlateCalculator.defaultBar
    @FocusState private var focusedField: SetField?

    private var sets: [SetEntry] { session.sets ?? [] }
    private var orders: [Int] { Array(Set(sets.map(\.exerciseOrder))).sorted() }
    private var doneCount: Int { sets.filter(\.isDone).count }

    var body: some View {
        Group {
            if let summary {
                WorkoutSummaryView(session: session, summary: summary, onDone: onClose)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                workout
                    .overlay {
                        if timer.isRunning && !timer.isMinimized {
                            RestOverlay(timer: timer)
                                .transition(.opacity.combined(with: .scale(scale: 1.04)))
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: timer.isRunning && !timer.isMinimized)
            }
        }
        .animation(.snappy, value: summary == nil)
    }

    // MARK: Training

    private var workout: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    header
                    if session.isDeload {
                        deloadNote
                    }
                    if orders.isEmpty {
                        EmptyStateView(
                            icon: "dumbbell.fill",
                            title: "Noch keine Übung",
                            message: "Füge Übungen hinzu und leg los.",
                            actionTitle: "Übung hinzufügen",
                            action: { showsPicker = true }
                        )
                    }
                    ForEach(orders, id: \.self) { order in
                        exerciseCard(order)
                    }
                    Button {
                        showsPicker = true
                    } label: {
                        Label("Übung hinzufügen", systemImage: "plus")
                    }
                    .buttonStyle(.secondary)

                    Button {
                        focusedField = nil
                        showsFinishDialog = true
                    } label: {
                        Label("Training beenden", systemImage: "flag.checkered")
                    }
                    .buttonStyle(.primary)
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, timer.isRunning && timer.isMinimized ? 120 : Spacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .navigationTitle(session.planDayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        focusedField = nil
                        onClose()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .accessibilityLabel("Minimieren – das Training läuft weiter")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Beenden") {
                        focusedField = nil
                        showsFinishDialog = true
                    }
                    .fontWeight(.bold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
            .overlay(alignment: .bottom) {
                if timer.isRunning && timer.isMinimized {
                    RestTimerBar(timer: timer)
                        .padding(.horizontal, Spacing.screen)
                        .padding(.bottom, Spacing.s)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: timer.isRunning && timer.isMinimized)
            .confirmationDialog(finishTitle, isPresented: $showsFinishDialog, titleVisibility: .visible) {
                if doneCount > 0 {
                    Button("Training abschließen") { finish() }
                }
                Button("Training verwerfen", role: .destructive) { discard() }
                Button("Weiter trainieren", role: .cancel) {}
            } message: {
                Text(finishMessage)
            }
            .sheet(isPresented: $showsPicker) {
                ExercisePickerView { exercise in
                    WorkoutService.addExercise(exercise, to: session, in: context)
                    loadHints()
                }
            }
            .sheet(item: $infoExercise) { exercise in
                ExerciseInfoSheet(exercise: exercise)
                    .presentationDetents([.medium])
            }
            .sheet(item: $historyExercise) { exercise in
                NavigationStack {
                    ExerciseDetailView(exerciseKey: exercise.key, fallbackName: exercise.name)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Fertig") { historyExercise = nil }
                            }
                        }
                }
            }
            .alert(noteExercise.map { "Notiz: \($0.name)" } ?? "Notiz", isPresented: Binding(
                get: { noteExercise != nil },
                set: { if !$0 { noteExercise = nil } }
            )) {
                TextField("z. B. Sitz Stufe 4, Griff eng", text: $noteDraft)
                Button("Abbrechen", role: .cancel) { noteExercise = nil }
                if !(noteExercise?.userNote.isEmpty ?? true) {
                    Button("Löschen", role: .destructive) { saveNote("") }
                }
                Button("Speichern") { saveNote(noteDraft) }
            } message: {
                Text("Erscheint ab jetzt bei jedem Training mit dieser Übung.")
            }
            .onAppear {
                loadHints()
                if !DemoData.isEnabled { RestTimer.requestPermission() }
                if UserDefaults.standard.string(forKey: "initialTab") == "aufwaermen", let first = orders.first {
                    // Screenshot: Aufwärmsätze der ersten Übung aufgeklappt, der erste erledigt.
                    openWarmups.insert(first)
                    doneWarmups.insert("\(first)-0")
                }
            }
            .onDisappear { timer.stop() }
            .task { await runScreenshotScenario() }
        }
    }

    /// Screenshot-Modi `pause` und `abschluss` – erst wenn das Vollbild fertig eingeblendet ist.
    private func runScreenshotScenario() async {
        let mode = UserDefaults.standard.string(forKey: "initialTab")
        guard mode == "pause" || mode == "abschluss" else { return }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let ordered = sets.sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
        if mode == "abschluss", summary == nil {
            // Alle Sätze erledigt (ca. 2:30 Abstand) → Zusammenfassung mit Statistik.
            for (index, set) in ordered.enumerated() {
                if set.weightKg == 0, set.exercise?.equipment != .bodyweight { set.weightKg = 40 }
                set.isDone = true
                set.completedAt = session.startDate.addingTimeInterval(Double(index + 1) * 150)
            }
            let end = session.startDate.addingTimeInterval(Double(ordered.count) * 150 + 240)
            summary = WorkoutService.finish(session, in: context, now: end)
        } else if mode == "pause", let first = ordered.first, !timer.isRunning {
            // Erster Satz erledigt, türkise Pause läuft.
            first.isDone = true
            first.completedAt = Date()
            startRest(after: first)
        }
    }

    private var finishTitle: String { doneCount > 0 ? "Training beenden?" : "Training verwerfen?" }

    private var finishMessage: String {
        let open = sets.count - doneCount
        if doneCount == 0 { return "Du hast noch keinen Satz abgehakt." }
        return open > 0 ? "\(open) Sätze sind noch offen und werden nicht gespeichert." : "Alle Sätze erledigt – stark!"
    }

    private var header: some View {
        HStack(spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: 2) {
                Overline(text: "Dauer")
                TimelineView(.periodic(from: session.startDate, by: 1)) { context in
                    Text(elapsedText(at: context.date))
                        .font(.number(34, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                Text("\(doneCount) / \(sets.count) Sätze")
                    .font(.number(17, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText(value: Double(doneCount)))
                ProgressBar(progress: sets.isEmpty ? 0 : Double(doneCount) / Double(sets.count), color: Theme.accentFill, height: 8)
                    .frame(width: 130)
            }
        }
        .card()
        .padding(.top, Spacing.s)
    }

    private func elapsedText(at date: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(session.startDate)))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    // MARK: Übungskarte

    private func exerciseCard(_ order: Int) -> some View {
        let exerciseSets = sets.filter { $0.exerciseOrder == order }.sorted { $0.setNumber < $1.setNumber }
        let exercise = exerciseSets.first?.exercise
        let allDone = !exerciseSets.isEmpty && exerciseSets.allSatisfy(\.isDone)
        let target = exerciseSets.first.map { set in
            set.targetRepMin == set.targetRepMax ? "\(set.targetRepMin)" : "\(set.targetRepMin)–\(set.targetRepMax)"
        } ?? ""
        let isTimed = exercise?.isTimed ?? false

        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.m) {
                BodyThumbnail(primary: exercise?.primaryMuscles ?? [], secondary: exercise?.secondaryMuscles ?? [])
                    .padding(.vertical, 4)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
                    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise?.name ?? "Übung")
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Ziel: \(exerciseSets.count) × \(target)\(isTimed ? " s" : "")")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if allDone {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.accent)
                        .transition(.scale.combined(with: .opacity))
                }
                Menu {
                    if let exercise {
                        Button {
                            editNote(exercise)
                        } label: {
                            Label(exercise.userNote.isEmpty ? "Notiz hinzufügen" : "Notiz bearbeiten", systemImage: "note.text")
                        }
                        Button {
                            infoExercise = exercise
                        } label: {
                            Label("Ausführung", systemImage: "info.circle")
                        }
                        Button {
                            historyExercise = exercise
                        } label: {
                            Label("Verlauf & Rekorde", systemImage: "chart.xyaxis.line")
                        }
                    }
                    Button(role: .destructive) {
                        withAnimation(.snappy) {
                            for set in exerciseSets { WorkoutService.delete(set, from: session, in: context) }
                        }
                    } label: {
                        Label("Übung entfernen", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 36, height: 36)
                }
            }

            if let exercise {
                exerciseExtras(exercise, sets: exerciseSets, order: order, allDone: allDone)
            }

            if let hint = suggestions[order] {
                Label(hint.note, systemImage: icon(for: hint.kind))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(hint.kind == .increaseWeight ? Theme.accent : Theme.textSecondary)
            }
            if let last = lastTexts[order] {
                Text(last)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }

            HStack(spacing: Spacing.s) {
                Text("Satz").frame(width: 44)
                Text(isTimed || exercise?.equipment.increment == 0 ? "Zusatz-kg" : "kg").frame(maxWidth: .infinity)
                Text(isTimed ? "Sek." : "Wdh.").frame(maxWidth: .infinity)
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(Theme.textTertiary)

            ForEach(exerciseSets) { set in
                SetRowView(set: set, focusedField: $focusedField) {
                    toggle(set, isLastOfWorkout: isLastOpenSet(set))
                }
                .contextMenu {
                    Button(role: .destructive) {
                        withAnimation(.snappy) { WorkoutService.delete(set, from: session, in: context) }
                    } label: {
                        Label("Satz löschen", systemImage: "trash")
                    }
                }
            }

            if let last = exerciseSets.last {
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { WorkoutService.addSet(to: session, copying: last, in: context) }
                } label: {
                    Label("Satz hinzufügen", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
            }
        }
        .card()
        .animation(.snappy, value: allDone)
    }

    private func icon(for kind: SetSuggestion.Kind) -> String {
        switch kind {
        case .firstTime: "sparkles"
        case .increaseWeight: "arrow.up.circle.fill"
        case .addReps: "plus.circle"
        case .hold: "equal.circle"
        case .deload: "arrow.down.circle"
        }
    }

    // MARK: Deload, Scheiben, Aufwärmen

    private var deloadNote: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Deload-Woche")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Weniger Sätze, ca. 10 % leichter. Sauber und locker trainieren – nicht bis zum Muskelversagen.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card()
    }

    @ViewBuilder
    private func exerciseExtras(_ exercise: Exercise, sets exerciseSets: [SetEntry], order: Int, allDone: Bool) -> some View {
        if !exercise.userNote.isEmpty {
            Button {
                editNote(exercise)
            } label: {
                Label(exercise.userNote, systemImage: "note.text")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.m)
                    .padding(.vertical, Spacing.s)
                    .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.accent2.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Notiz bearbeiten")
        }
        if !exercise.isTimed {
            let working = workingWeight(exerciseSets)
            if exercise.equipment == .barbell, working > 0, let plates = PlateCalculator.plates(for: working, bar: barWeight) {
                platesRow(plates)
            }
            if exercise.isCompound, !allDone {
                let warmups = WarmupPlanner.sets(working: working, equipment: exercise.equipment, bar: barWeight)
                if !warmups.isEmpty {
                    warmupSection(order: order, sets: warmups, isBarbell: exercise.equipment == .barbell)
                }
            }
        }
    }

    /// Arbeitsgewicht: erster offener Satz, sonst der schwerste.
    private func workingWeight(_ sets: [SetEntry]) -> Double {
        sets.first(where: { !$0.isDone })?.weightKg ?? sets.map(\.weightKg).max() ?? 0
    }

    private func platesRow(_ result: PlateCalculator.Result) -> some View {
        HStack(spacing: Spacing.s) {
            PlateStack(plates: result.perSide)
            VStack(alignment: .leading, spacing: 1) {
                Text("Pro Seite")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
                Text(PlateCalculator.text(result.perSide))
                    .font(.number(15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                if !result.isExact {
                    Text("Nicht genau legbar – \(PlateCalculator.format(result.loaded)) kg")
                        .font(.caption2)
                        .foregroundStyle(Theme.streak)
                }
            }
            Spacer(minLength: 0)
            Menu {
                Picker("Stange", selection: $barWeight) {
                    ForEach(PlateCalculator.barOptions, id: \.weight) { option in
                        Text(option.title).tag(option.weight)
                    }
                }
            } label: {
                Text("Stange \(Fmt.weight(result.bar)) kg")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, Spacing.s + 2)
                    .padding(.vertical, Spacing.xs + 2)
                    .background(Capsule().fill(Theme.cardRaised))
            }
        }
    }

    private func warmupSection(order: Int, sets: [WarmupSet], isBarbell: Bool) -> some View {
        let isOpen = openWarmups.contains(order)
        let done = sets.indices.filter { doneWarmups.contains("\(order)-\($0)") }.count
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Button {
                Haptics.selection()
                withAnimation(.snappy) {
                    if isOpen { openWarmups.remove(order) } else { openWarmups.insert(order) }
                }
            } label: {
                HStack(spacing: Spacing.s) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(Theme.streak)
                    Text("Aufwärmen")
                        .foregroundStyle(Theme.textPrimary)
                    Text(done > 0 ? "\(done) / \(sets.count)" : "\(sets.count) Sätze")
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .font(.subheadline.weight(.semibold))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                ForEach(Array(sets.enumerated()), id: \.offset) { index, warmup in
                    let id = "\(order)-\(index)"
                    let isDone = doneWarmups.contains(id)
                    Button {
                        Haptics.tap()
                        withAnimation(.snappy) {
                            if isDone { doneWarmups.remove(id) } else { doneWarmups.insert(id) }
                        }
                    } label: {
                        HStack(spacing: Spacing.m) {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(isDone ? Theme.accent : Theme.textTertiary)
                            Text("\(Fmt.weight(warmup.weight)) kg × \(warmup.reps)")
                                .font(.number(16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            if isBarbell, let plates = PlateCalculator.plates(for: warmup.weight, bar: barWeight) {
                                Text(plates.perSide.isEmpty ? "leere Stange" : "je Seite \(PlateCalculator.text(plates.perSide))")
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        .opacity(isDone ? 0.6 : 1)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Text("Zählen nicht als Arbeitssätze. Kurze Pausen (ca. 1 min).")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised.opacity(0.6)))
    }

    // MARK: Aktionen

    private func editNote(_ exercise: Exercise) {
        noteDraft = exercise.userNote
        noteExercise = exercise
    }

    private func saveNote(_ text: String) {
        guard let exercise = noteExercise else { return }
        exercise.userNote = text.trimmingCharacters(in: .whitespacesAndNewlines)
        try? context.save()
        Haptics.success()
        noteExercise = nil
    }

    private func isLastOpenSet(_ set: SetEntry) -> Bool {
        sets.filter { !$0.isDone }.count == 1 && !set.isDone
    }

    private func toggle(_ set: SetEntry, isLastOfWorkout: Bool) {
        focusedField = nil
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            set.isDone.toggle()
            set.completedAt = set.isDone ? Date() : nil
        }
        try? context.save()
        if set.isDone {
            Haptics.setDone()
            if isLastOfWorkout {
                timer.stop()
                showsFinishDialog = true
            } else {
                startRest(after: set)
            }
        } else {
            Haptics.tap()
        }
    }

    /// Pause passend zur Übung (Standard 2 min) – oder wie im Plan eingestellt, wenn die Automatik aus ist.
    private func startRest(after set: SetEntry) {
        let base = RestAdvisor.base()
        let advice: RestAdvisor.Advice
        if RestAdvisor.isAuto(), let exercise = set.exercise {
            advice = RestAdvisor.advice(isCompound: exercise.isCompound, isTimed: exercise.isTimed,
                                        repMax: set.targetRepMax, isDeload: session.isDeload, base: base)
        } else {
            advice = RestAdvisor.Advice(seconds: set.restSeconds > 0 ? set.restSeconds : base, reason: "Pause laut Plan")
        }
        timer.start(seconds: advice.seconds, reason: advice.reason, next: nextSetText(after: set))
    }

    /// „Bankdrücken · Satz 3 · 80 kg × 8“ für den nächsten offenen Satz.
    private func nextSetText(after set: SetEntry) -> String? {
        let ordered = sets.sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
        let open = ordered.filter { !$0.isDone }
        let after = open.first { ($0.exerciseOrder, $0.setNumber) > (set.exerciseOrder, set.setNumber) }
        guard let next = after ?? open.first, let exercise = next.exercise else { return nil }
        let load = exercise.isTimed ? "\(next.reps) s" : (next.weightKg > 0 ? "\(Fmt.weight(next.weightKg)) kg × \(next.reps)" : "\(next.reps) Wdh.")
        return "\(exercise.name) · Satz \(next.setNumber) · \(load)"
    }

    private func loadHints() {
        let history = WorkoutService.finishedSessions(context).filter { $0.persistentModelID != session.persistentModelID }
        var hints: [Int: SetSuggestion] = [:]
        var texts: [Int: String] = [:]
        for order in orders {
            guard let first = sets.first(where: { $0.exerciseOrder == order }), let exercise = first.exercise else { continue }
            hints[order] = WorkoutService.suggestion(for: exercise, repMin: first.targetRepMin, repMax: first.targetRepMax, sessions: history)
            if let last = WorkoutService.history(of: exercise, in: history, limit: 1).first, let date = last.first?.session?.startDate {
                let values = last.map { "\(Fmt.weight($0.weightKg))×\($0.reps)" }.joined(separator: "  ")
                texts[order] = "Letztes Mal (\(Fmt.dayMonth(date))): \(values)"
            }
        }
        suggestions = hints
        lastTexts = texts
    }

    private func finish() {
        timer.stop()
        let result = WorkoutService.finish(session, in: context, now: max(AppClock.now, Date()))
        Haptics.success()
        if !result.records.isEmpty { Haptics.record() }
        summary = result
    }

    private func discard() {
        timer.stop()
        WorkoutService.discard(session, in: context)
        onClose()
    }
}

// MARK: - Satz-Zeile

enum SetField: Hashable {
    case weight(PersistentIdentifier)
    case reps(PersistentIdentifier)
}

struct SetRowView: View {
    @Bindable var set: SetEntry
    var focusedField: FocusState<SetField?>.Binding
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: Spacing.s) {
            Button(action: onToggle) {
                ZStack {
                    Circle()
                        .fill(set.isDone ? Theme.accentFill : Theme.cardRaised)
                    Circle()
                        .strokeBorder(set.isDone ? Theme.accentFill : Theme.stroke, lineWidth: 1.5)
                    if set.isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(Theme.onAccent)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Text("\(set.setNumber)")
                            .font(.number(17, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                .frame(width: 44, height: 44)
                .overlay(alignment: .topTrailing) {
                    if set.isPersonalRecord {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.gold)
                            .offset(x: 4, y: -4)
                    }
                }
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(set.isDone ? "Satz \(set.setNumber) erledigt" : "Satz \(set.setNumber) abhaken")

            numberField(value: $set.weightKg, field: .weight(set.persistentModelID), decimals: true)
            numberField(value: Binding(get: { Double(set.reps) }, set: { set.reps = max(0, Int($0.rounded())) }),
                        field: .reps(set.persistentModelID), decimals: false)
        }
        .opacity(set.isDone ? 0.75 : 1)
    }

    private func numberField(value: Binding<Double>, field: SetField, decimals: Bool) -> some View {
        TextField("0", value: value, format: .number.precision(.fractionLength(0...(decimals ? 2 : 0))).locale(Fmt.locale))
            .keyboardType(decimals ? .decimalPad : .numberPad)
            .focused(focusedField, equals: field)
            .multilineTextAlignment(.center)
            .font(.number(20, weight: .bold))
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
    }
}

// MARK: - Pausentimer-Leiste

struct RestTimerBar: View {
    let timer: RestTimer
    @State private var didNotify = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = timer.remaining(at: context.date)
            HStack(spacing: Spacing.m) {
                ZStack {
                    Circle().stroke(Theme.accentFill.opacity(0.2), lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: 1 - timer.progress(at: context.date))
                        .stroke(Theme.accentFill, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Pause")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    Text(remaining <= 0 ? "Los geht's!" : format(remaining))
                        .font(.number(24, weight: .heavy))
                        .foregroundStyle(remaining <= 0 ? Theme.accent : Theme.textPrimary)
                        .monospacedDigit()
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { timer.isMinimized = false }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Pause groß anzeigen")
                Spacer()
                timerButton("−15") { timer.add(-15) }
                timerButton("+15") { timer.add(15) }
                Button {
                    Haptics.tap()
                    timer.stop()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.accentFill))
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Pause überspringen")
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.card.opacity(0.8)))
                    .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(Theme.accentFill.opacity(0.35)))
                    .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
            )
            .onChange(of: remaining <= 0) { _, finished in
                if finished, !didNotify {
                    didNotify = true
                    Haptics.success()
                }
            }
        }
        .task(id: timer.endDate) {
            didNotify = false
            guard let end = timer.endDate else { return }
            // Nach Ablauf noch kurz „Los geht's!“ zeigen, dann ausblenden.
            let wait = end.timeIntervalSinceNow + 4
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            if !Task.isCancelled, timer.endDate == end { timer.stop() }
        }
    }

    private func timerButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(.number(14, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.cardRaised))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func format(_ interval: TimeInterval) -> String {
        let seconds = Int(interval.rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// Scheiben einer Hantelseite, maßstäblich nach Gewicht (schwerste innen).
struct PlateStack: View {
    let plates: [Double]

    var body: some View {
        HStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Theme.textTertiary)
                .frame(width: 10, height: 6)
            ForEach(Array(plates.enumerated()), id: \.offset) { _, plate in
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(color(plate))
                    .frame(width: plate >= 10 ? 7 : 5, height: height(plate))
            }
            RoundedRectangle(cornerRadius: 2)
                .fill(Theme.textTertiary)
                .frame(width: 8, height: 6)
        }
        .frame(height: 44)
        .accessibilityHidden(true)
    }

    private func height(_ plate: Double) -> CGFloat {
        switch plate {
        case 20...: 44
        case 15..<20: 38
        case 10..<15: 32
        case 5..<10: 24
        case 2.5..<5: 18
        default: 14
        }
    }

    /// Farben nach Wettkampf-Konvention (25 rot, 20 blau, 15 gelb, 10 grün), kleine grau.
    private func color(_ plate: Double) -> Color {
        switch plate {
        case 25: Color(red: 0.86, green: 0.27, blue: 0.27)
        case 20: Color(red: 0.25, green: 0.47, blue: 0.85)
        case 15: Color(red: 0.93, green: 0.76, blue: 0.24)
        case 10: Color(red: 0.30, green: 0.68, blue: 0.40)
        default: Theme.textSecondary
        }
    }
}

/// Kurzinfo zur Ausführung einer Übung.
struct ExerciseInfoSheet: View {
    let exercise: Exercise

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack(spacing: Spacing.m) {
                BodyThumbnail(primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
                    .padding(.vertical, 6)
                    .frame(width: 80, height: 80)
                    .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
                    .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name)
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(exercise.equipment.title)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            FlowLayout(spacing: Spacing.xs + 2) {
                ForEach(exercise.primaryMuscles) { MuscleChip(muscle: $0) }
                ForEach(exercise.secondaryMuscles) { MuscleChip(muscle: $0, isPrimary: false) }
            }
            if !exercise.userNote.isEmpty {
                Label(exercise.userNote, systemImage: "note.text")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.accent2)
            }
            if !exercise.instructions.isEmpty {
                Label(exercise.instructions, systemImage: "lightbulb.fill")
                    .font(.body)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .screenBackground()
    }
}
