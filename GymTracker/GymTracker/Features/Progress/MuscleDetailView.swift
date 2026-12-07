import Charts
import SwiftData
import SwiftUI

/// Detailseite eines Muskels: Erholung, Sätze pro Woche, Level und passende Übungen.
struct MuscleDetailView: View {
    let muscle: Muscle

    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    var body: some View {
        let now = AppClock.now
        let logs = SessionLog.logs(from: sessions, now: now)
        let recovery = MuscleInsights.recovery(for: muscle, logs: logs, now: now)
        let weeks = MuscleInsights.weeklySets(for: muscle, logs: logs, weeks: 8, now: now)
        let histories = ExerciseHistoryEngine.histories(logs)
        let own = histories.filter { $0.primary.contains(muscle) }
        let helping = histories.filter { !$0.primary.contains(muscle) && $0.secondary.contains(muscle) }
        let trainedKeys = Set(histories.map(\.key))
        let suggestions = exercises
            .filter { $0.primaryMuscles.contains(muscle) && !trainedKeys.contains($0.key) }
            .prefix(5)
        let total = logs.reduce(0) { $0 + ($1.muscleSets[muscle] ?? 0) }
        let thisWeek = MuscleStats.weeklySets(sessions.filter { $0.endDate != nil }, now: now)[muscle] ?? 0

        ScrollView {
            VStack(spacing: Spacing.l) {
                Body3DView(intensity: [muscle: 1], selected: muscle, autoRotate: false)
                    .frame(height: 280)
                    .frame(maxWidth: .infinity)
                    .card(padding: Spacing.s)

                HStack(spacing: Spacing.s) {
                    StatTile(icon: "calendar", title: "Sätze (7 Tage)", value: Fmt.number(thisWeek, digits: thisWeek == thisWeek.rounded() ? 0 : 1), tint: Theme.accent)
                    StatTile(icon: "sum", title: "Sätze gesamt", value: Fmt.number(total), tint: Theme.protein)
                    StatTile(icon: "star.fill", title: "Level", value: "\(MuscleStats.muscleLevel(totalSets: total))", tint: Theme.gold)
                }

                recoveryCard(recovery)
                weeklyCard(weeks)

                if !own.isEmpty {
                    exerciseSection(title: "Deine Übungen", histories: own)
                }
                if !helping.isEmpty {
                    exerciseSection(title: "Trainiert ihn mit", histories: Array(helping.prefix(5)))
                }
                if !suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        SectionHeader(title: own.isEmpty ? "Passende Übungen" : "Zur Abwechslung")
                        ForEach(Array(suggestions)) { exercise in
                            ExerciseRow(
                                name: exercise.name,
                                primary: exercise.primaryMuscles,
                                secondary: exercise.secondaryMuscles,
                                detail: exercise.equipment.title,
                                trailing: nil,
                                thumbnailSize: 44
                            )
                            .padding(.horizontal, Spacing.m)
                            .padding(.vertical, Spacing.xs)
                            .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.card))
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle(muscle.title)
        .navigationBarTitleDisplayMode(.large)
    }

    private func recoveryCard(_ status: RecoveryStatus) -> some View {
        let color = status.fraction >= 1 ? Theme.accent : (status.fraction >= 0.66 ? Theme.recoveryMid : Theme.recoveryStrained)
        return HStack(spacing: Spacing.l) {
            ZStack {
                ProgressRing(progress: status.fraction, color: color, lineWidth: 9)
                Text("\(Int((status.fraction * 100).rounded())) %")
                    .font(.number(15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(width: 76, height: 76)
            VStack(alignment: .leading, spacing: 4) {
                Overline(text: "Erholung")
                Text(status.title)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(status.detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card()
    }

    private func weeklyCard(_ weeks: [WeekSets]) -> some View {
        let range = MuscleInsights.recommendedWeeklySets
        let average = weeks.dropLast().map(\.sets).reduce(0, +) / Double(max(weeks.count - 1, 1))
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Sätze pro Woche")
                Spacer()
                Text("Ø \(Fmt.number(average, digits: 1))")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            Chart {
                ForEach(weeks) { week in
                    BarMark(
                        x: .value("Woche", week.weekStart, unit: .weekOfYear),
                        y: .value("Sätze", week.sets)
                    )
                    .foregroundStyle(range.contains(week.sets) ? Theme.accentFill : Theme.textTertiary.opacity(0.6))
                    .cornerRadius(5)
                }
                RuleMark(y: .value("Minimum", range.lowerBound))
                    .foregroundStyle(Theme.textTertiary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Ziel 10–20")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { value in
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text("KW\(Calendar.gym.component(.weekOfYear, from: date))")
                        }
                    }
                }
            }
            .frame(height: 170)
            Text("Für Muskelaufbau gelten 10–20 harte Sätze pro Woche als guter Bereich (grün). Sekundär trainiert zählt halb.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func exerciseSection(title: String, histories: [ExerciseHistory]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: title)
            ForEach(histories) { history in
                NavigationLink {
                    ExerciseDetailView(exerciseKey: history.key, fallbackName: history.name)
                } label: {
                    HistoryRow(history: history)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    NavigationStack {
        MuscleDetailView(muscle: .chest)
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
