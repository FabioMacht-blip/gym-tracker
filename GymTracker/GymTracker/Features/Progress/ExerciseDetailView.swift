import Charts
import SwiftData
import SwiftUI

/// Verlauf einer Übung: Diagramm (1RM, Gewicht, Volumen, Wdh.), Bestwerte und alle bisherigen Trainings.
struct ExerciseDetailView: View {
    let exerciseKey: String
    var fallbackName: String = ""

    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @State private var chosenMetric: ExerciseMetric?
    @State private var range: HistoryRange = .months6
    @State private var selectedDate: Date?
    @State private var showsAll = false

    private var history: ExerciseHistory? {
        ExerciseHistoryEngine.history(for: exerciseKey, logs: SessionLog.logs(from: sessions, now: AppClock.now))
    }

    var body: some View {
        let history = history
        ScrollView {
            VStack(spacing: Spacing.l) {
                if let history {
                    header(history)
                    if let insight = PlateauDetector.insight(for: history, now: AppClock.now) {
                        PlateauCard(insight: insight, showsName: false)
                    }
                    chartCard(history)
                    recordsGrid(history)
                    historyList(history)
                } else {
                    EmptyStateView(
                        icon: "chart.xyaxis.line",
                        title: "Noch kein Verlauf",
                        message: "Sobald du \(fallbackName.isEmpty ? "diese Übung" : fallbackName) trainierst, siehst du hier Bestwerte und deine Entwicklung."
                    )
                    .card()
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle(history?.name ?? fallbackName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func metric(for history: ExerciseHistory) -> ExerciseMetric {
        let available = ExerciseMetric.available(for: history.kind)
        if let chosenMetric, available.contains(chosenMetric) { return chosenMetric }
        return history.mainMetric
    }

    // MARK: Kopf

    private func header(_ history: ExerciseHistory) -> some View {
        HStack(spacing: Spacing.m) {
            BodyThumbnail(primary: history.primary, secondary: history.secondary)
                .padding(.vertical, 6)
                .frame(width: 72, height: 72)
                .background(RoundedRectangle(cornerRadius: Radius.small + 2, style: .continuous).fill(Theme.card))
                .clipShape(RoundedRectangle(cornerRadius: Radius.small + 2, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(history.name)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Text(history.primary.map(\.title).joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                if let first = history.days.first {
                    Text("\(history.days.count) Trainings · seit \(Fmt.dayMonth(first.date))")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            Spacer(minLength: 0)
            if let change = history.change {
                ChangeBadge(text: changeText(change, history: history), isUp: change >= 0)
            }
        }
        .padding(.top, Spacing.s)
    }

    private func changeText(_ change: Double, history: ExerciseHistory) -> String {
        let sign = change >= 0 ? "+" : "−"
        switch history.mainMetric {
        case .reps: return "\(sign)\(Int(abs(change).rounded())) Wdh."
        default: return "\(sign)\(Fmt.weight(abs(change))) kg"
        }
    }

    // MARK: Diagramm

    private func chartCard(_ history: ExerciseHistory) -> some View {
        let metric = metric(for: history)
        let days = history.days(in: range, now: AppClock.now)
        let selected = selectedDate.flatMap { date in
            days.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }
        let shown = selected ?? days.last
        let available = ExerciseMetric.available(for: history.kind)

        return VStack(alignment: .leading, spacing: Spacing.m) {
            if available.count > 1 {
                Picker("Kennzahl", selection: Binding(get: { metric }, set: { chosenMetric = $0 })) {
                    ForEach(available) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 2) {
                Overline(text: selected == nil ? "Zuletzt" : Fmt.weekdayDayMonth(shown?.date ?? AppClock.now))
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    Text(shown.map { history.format($0.value(metric), metric: metric) } ?? "–")
                        .font(.number(34, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText())
                    if shown?.isRecord == true {
                        Label("Rekord", systemImage: "trophy.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.gold)
                    }
                }
                if let best = shown?.bestSet, history.kind == .weighted {
                    Text("Bester Satz: \(Fmt.weight(best.weightKg)) kg × \(best.reps)")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if days.count >= 2 {
                Chart {
                    ForEach(days) { day in
                        LineMark(x: .value("Datum", day.date), y: .value(metric.title, day.value(metric)))
                            .foregroundStyle(Theme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Datum", day.date), y: .value(metric.title, day.value(metric)))
                            .foregroundStyle(day.isRecord ? Theme.gold : Theme.accent)
                            .symbolSize(day.isRecord ? 55 : 18)
                    }
                    if let selected {
                        RuleMark(x: .value("Datum", selected.date))
                            .foregroundStyle(Theme.textTertiary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXSelection(value: $selectedDate)
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Fmt.locale))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                        AxisValueLabel()
                    }
                }
                .frame(height: 220)
            } else {
                Text(days.isEmpty ? "In diesem Zeitraum kein Training." : "Ab dem zweiten Training siehst du hier eine Kurve.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }

            Picker("Zeitraum", selection: $range) {
                ForEach(HistoryRange.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)

            Text(metric.explanation)
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .onChange(of: range) { _, _ in selectedDate = nil }
    }

    // MARK: Bestwerte

    @ViewBuilder
    private func recordsGrid(_ history: ExerciseHistory) -> some View {
        let columns = [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)]
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Bestwerte")
            LazyVGrid(columns: columns, spacing: Spacing.s) {
                switch history.kind {
                case .weighted:
                    if let day = history.heaviestDay, let set = day.sets.max(by: { $0.weightKg < $1.weightKg }) {
                        RecordTile(icon: "scalemass.fill", title: "Schwerster Satz",
                                   value: "\(Fmt.weight(set.weightKg)) kg × \(set.reps)", date: day.date, tint: Theme.gold)
                    }
                    if let day = history.bestE1RMDay {
                        RecordTile(icon: "trophy.fill", title: "1RM geschätzt",
                                   value: "\(Fmt.weight(day.bestE1RM)) kg", date: day.date, tint: Theme.gold)
                    }
                    if let day = history.mostRepsDay, let set = day.sets.max(by: { $0.reps < $1.reps }) {
                        RecordTile(icon: "repeat", title: "Meiste Wdh.",
                                   value: "\(set.reps) × \(Fmt.weight(set.weightKg)) kg", date: day.date, tint: Theme.accent)
                    }
                    if let day = history.bestVolumeDay {
                        RecordTile(icon: "chart.bar.fill", title: "Bestes Volumen",
                                   value: Fmt.volume(day.volume), date: day.date, tint: Theme.protein)
                    }
                case .bodyweight, .timed:
                    if let day = history.mostRepsDay {
                        RecordTile(icon: "trophy.fill", title: history.kind == .timed ? "Längste Zeit" : "Meiste Wdh.",
                                   value: history.format(Double(day.maxReps), metric: .reps), date: day.date, tint: Theme.gold)
                    }
                    RecordTile(icon: "flame.fill", title: "Trainings", value: "\(history.days.count)", date: history.lastDate, tint: Theme.streak)
                }
                RecordTile(icon: "number", title: "Sätze gesamt", value: "\(history.totalSets)", date: nil, tint: Theme.textSecondary)
                RecordTile(icon: "star.fill", title: "Rekord-Tage", value: "\(history.recordDays.count)",
                           date: history.recordDays.last?.date, tint: Theme.streak)
            }
        }
    }

    // MARK: Verlauf

    private func historyList(_ history: ExerciseHistory) -> some View {
        let all = Array(history.days.reversed())
        let visible = showsAll ? all : Array(all.prefix(12))
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Alle Trainings")
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, day in
                    HistoryDayRow(day: day, kind: history.kind)
                    if index < visible.count - 1 {
                        Divider().overlay(Theme.stroke)
                    }
                }
            }
            .card(padding: Spacing.m)
            if all.count > visible.count {
                Button("Alle \(all.count) anzeigen") {
                    withAnimation(.snappy) { showsAll = true }
                }
                .buttonStyle(.secondary)
            }
        }
    }
}

// MARK: - Bausteine

/// „+12,5 kg“ als kleine Kapsel.
struct ChangeBadge: View {
    let text: String
    var isUp: Bool = true

    var body: some View {
        Label(text, systemImage: isUp ? "arrow.up.right" : "arrow.down.right")
            .font(.caption.weight(.bold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(isUp ? Theme.accent : Theme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill((isUp ? Theme.accent : Theme.textSecondary).opacity(0.14)))
            .fixedSize()
    }
}

private struct RecordTile: View {
    let icon: String
    let title: String
    let value: String
    let date: Date?
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
            Text(value)
                .font(.number(19, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(date.map { Fmt.dayMonth($0) } ?? " ")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.card))
    }
}

private struct HistoryDayRow: View {
    let day: ExerciseDay
    let kind: ExerciseKind

    private var setsText: String {
        day.sets.map { (set: SetLog) -> String in
            switch kind {
            case .weighted: "\(Fmt.weight(set.weightKg))×\(set.reps)"
            case .bodyweight: set.weightKg > 0 ? "+\(Fmt.weight(set.weightKg))×\(set.reps)" : "\(set.reps)"
            case .timed: "\(set.reps) s"
            }
        }
        .joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: Spacing.xs) {
                    Text(Fmt.weekdayDayMonth(day.date))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    if day.isRecord {
                        Image(systemName: "trophy.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.gold)
                    }
                }
                Text(setsText)
                    .font(.number(13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Spacing.s)
            if kind == .weighted {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(Fmt.weight(day.bestE1RM)) kg")
                        .font(.number(15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("1RM")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .padding(.vertical, Spacing.s)
    }
}

#Preview {
    NavigationStack {
        ExerciseDetailView(exerciseKey: "bench_press", fallbackName: "Bankdrücken")
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
