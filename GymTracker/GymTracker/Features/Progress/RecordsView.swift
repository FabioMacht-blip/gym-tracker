import SwiftData
import SwiftUI

/// Alle trainierten Übungen mit Bestwert und Entwicklung, dazu die neuesten Rekorde.
struct RecordsView: View {
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @State private var search = ""

    private var histories: [ExerciseHistory] {
        ExerciseHistoryEngine.histories(SessionLog.logs(from: sessions, now: AppClock.now))
    }

    var body: some View {
        let histories = histories
        let filtered = search.isEmpty
            ? histories
            : histories.filter { $0.name.localizedCaseInsensitiveContains(search) }
        let since = Calendar.gym.date(byAdding: .day, value: -30, to: AppClock.now)
        let recent = ExerciseHistoryEngine.recentRecords(histories, since: since, limit: 6)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.l) {
                if histories.isEmpty {
                    EmptyStateView(
                        icon: "trophy",
                        title: "Noch keine Rekorde",
                        message: "Schließ dein erstes Training ab – danach siehst du hier jede Übung mit Bestwert und Verlauf."
                    )
                    .card()
                } else {
                    if search.isEmpty && !recent.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.m) {
                            SectionHeader(title: "Neue Rekorde (30 Tage)")
                            VStack(spacing: 0) {
                                ForEach(Array(recent.enumerated()), id: \.element.id) { index, event in
                                    NavigationLink {
                                        ExerciseDetailView(exerciseKey: event.history.key, fallbackName: event.history.name)
                                    } label: {
                                        RecordEventRow(event: event)
                                    }
                                    .buttonStyle(.plain)
                                    if index < recent.count - 1 {
                                        Divider().overlay(Theme.stroke)
                                    }
                                }
                            }
                            .card(padding: Spacing.m)
                        }
                    }

                    VStack(alignment: .leading, spacing: Spacing.m) {
                        SectionHeader(title: "Alle Übungen (\(filtered.count))")
                        ForEach(filtered) { history in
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
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Übungen & Rekorde")
        .searchable(text: $search, prompt: "Übung suchen")
    }
}

/// Zeile für eine Übung: Vorschaubild, Bestwert, Entwicklung.
struct HistoryRow: View {
    let history: ExerciseHistory

    private var changeText: String? {
        guard let change = history.change, abs(change) >= 0.1 else { return nil }
        let sign = change >= 0 ? "+" : "−"
        return history.mainMetric == .reps
            ? "\(sign)\(Int(abs(change).rounded())) Wdh."
            : "\(sign)\(Fmt.weight(abs(change))) kg"
    }

    var body: some View {
        HStack(spacing: Spacing.s) {
            ExerciseRow(
                name: history.name,
                primary: history.primary,
                secondary: history.secondary,
                detail: "Bestwert \(history.bestText) · \(history.days.count)× trainiert",
                trailing: nil,
                thumbnailSize: 48
            )
            if let changeText {
                ChangeBadge(text: changeText, isUp: (history.change ?? 0) >= 0)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.card))
        .contentShape(Rectangle())
    }
}

/// Zeile „Bankdrücken · 1RM 99 kg (+2,5 kg) · 3. Dez.“.
struct RecordEventRow: View {
    let event: ExerciseHistoryEngine.RecordEvent

    private var valueText: String {
        let history = event.history
        let metric = history.mainMetric
        let value = history.format(event.day.value(metric), metric: metric)
        let gain = metric == .reps ? "+\(Int(event.gain.rounded()))" : "+\(Fmt.weight(event.gain)) kg"
        return metric == .e1RM ? "1RM \(value) (\(gain))" : "\(value) (\(gain))"
    }

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.gold)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Theme.gold.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(event.history.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(valueText)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.s)
            Text(Fmt.dayMonth(event.date))
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.vertical, Spacing.s)
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack {
        RecordsView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
