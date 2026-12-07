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
                .padding(.bottom, timer.isRunning ? 120 : Spacing.xl)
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
                if timer.isRunning {
                    RestTimerBar(timer: timer)
                        .padding(.horizontal, Spacing.screen)
                        .padding(.bottom, Spacing.s)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: timer.isRunning)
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
            .onAppear {
                loadHints()
                if !DemoData.isEnabled { RestTimer.requestPermission() }
            }
            .onDisappear { timer.stop() }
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

    // MARK: Aktionen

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
                timer.start(seconds: set.restSeconds)
            }
        } else {
            Haptics.tap()
        }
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
