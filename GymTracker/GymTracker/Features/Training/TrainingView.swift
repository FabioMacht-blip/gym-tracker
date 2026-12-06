import SwiftData
import SwiftUI

struct TrainingView: View {
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive }) private var activePlans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]

    private var todayWeekday: Int { Calendar.gym.isoWeekday(of: AppClock.now) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    if let plan = activePlans.first {
                        planHeader(plan)
                        ForEach(plan.sortedDays) { day in
                            dayCard(day)
                        }
                        historyCard
                    } else {
                        EmptyStateView(
                            icon: "list.bullet.clipboard.fill",
                            title: "Noch kein Trainingsplan",
                            message: "Hier entsteht dein Plan: Split wählen, Übungen festlegen, Sätze und Wiederholungen bestimmen. Kommt mit dem nächsten Update."
                        )
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.xxl)
            }
            .screenBackground()
            .navigationTitle("Training")
        }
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
            Text("\(plan.sortedDays.count) Tage / Woche")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, Spacing.s + 2)
                .padding(.vertical, Spacing.xs + 2)
                .background(Capsule().fill(Theme.accent.opacity(0.14)))
        }
        .padding(.horizontal, Spacing.xs)
    }

    private func dayCard(_ day: PlanDay) -> some View {
        let isToday = day.weekdays.contains(todayWeekday)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: day.weekdays.map(Weekday.shortName).joined(separator: " · ") + (isToday ? " · Heute" : ""),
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
                HStack {
                    Text(planned.exercise?.name ?? "Übung")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text("\(planned.targetSets) × \(planned.repRangeText)")
                        .font(.number(14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .card(glow: isToday ? Theme.accent : nil)
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Verlauf")
            if sessions.isEmpty {
                Text("Noch keine Trainings. Dein erstes Training erscheint hier.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(sessions.prefix(5)) { session in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.planDayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(Fmt.weekdayDayMonth(session.startDate))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    Text(Fmt.volume(session.volume))
                        .font(.number(15, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .card()
    }
}

#Preview {
    TrainingView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
