import Charts
import SwiftData
import SwiftUI

/// Ernährung im Rückblick: Kalorien und Protein pro Tag bzw. Woche, Durchschnitte, Ziel-Treffer, Makro-Verteilung.
struct NutritionHistoryView: View {
    @Query private var profiles: [UserProfile]
    @Query(sort: \MealEntry.date) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date) private var water: [WaterEntry]
    @State private var range: Window = .week

    enum Window: String, CaseIterable, Identifiable {
        case week, month, quarter
        var id: String { rawValue }
        var title: String {
            switch self {
            case .week: "7 Tage"
            case .month: "30 Tage"
            case .quarter: "12 Wochen"
            }
        }
        var days: Int {
            switch self {
            case .week: 7
            case .month: 30
            case .quarter: 84
            }
        }
    }

    private var goals: NutritionGoalsInput {
        let profile = profiles.first
        return NutritionGoalsInput(
            kcal: Double(profile?.calorieGoal ?? 2600),
            protein: Double(profile?.proteinGoal ?? 150),
            carbs: Double(profile?.carbsGoal ?? 300),
            fat: Double(profile?.fatGoal ?? 75),
            waterMl: profile?.waterGoalMl ?? 3000
        )
    }

    var body: some View {
        let now = AppClock.now
        let goals = goals
        let all = MotivationSnapshot.days(meals: meals, water: water, now: now, calendar: .gym)
        let days = NutritionHistory.days(all, lastDays: range.days, now: now)
        let summary = NutritionHistory.summary(days, totalDays: range.days, goals: goals)
        let weeks = NutritionHistory.weeks(all, count: 12, now: now)

        ScrollView {
            VStack(spacing: Spacing.l) {
                Picker("Zeitraum", selection: $range.animation(.snappy)) {
                    ForEach(Window.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                if summary.loggedDays == 0 {
                    EmptyStateView(
                        icon: "fork.knife",
                        title: "Noch keine Einträge",
                        message: "Trag ein paar Tage dein Essen ein – hier siehst du dann Durchschnitte und ob du deine Ziele triffst. Heute zählt erst, wenn der Tag vorbei ist."
                    )
                    .card()
                } else {
                    HStack(spacing: Spacing.s) {
                        StatTile(icon: "flame.fill", title: "Ø kcal", value: Fmt.number(summary.avgKcal), tint: Theme.calories)
                        StatTile(icon: "bolt.fill", title: "Ø Protein", value: Fmt.number(summary.avgProtein), unit: "g", tint: Theme.protein)
                        StatTile(icon: "drop.fill", title: "Ø Wasser", value: Fmt.liters(fromMilliliters: Int(summary.avgWaterMl)), unit: "l", tint: Theme.water)
                    }

                    chartCard(
                        title: "Kalorien",
                        unit: "kcal",
                        goal: goals.kcal,
                        color: Theme.calories,
                        days: days,
                        weeks: weeks,
                        value: { $0.kcal },
                        weekValue: { $0.avgKcal }
                    )
                    chartCard(
                        title: "Protein",
                        unit: "g",
                        goal: goals.protein,
                        color: Theme.protein,
                        days: days,
                        weeks: weeks,
                        value: { $0.protein },
                        weekValue: { $0.avgProtein }
                    )
                    hitsCard(summary)
                    macroCard(summary)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Ernährung im Rückblick")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Diagramme

    private func chartCard(
        title: String,
        unit: String,
        goal: Double,
        color: Color,
        days: [DayNutrition],
        weeks: [WeekNutrition],
        value: @escaping (DayNutrition) -> Double,
        weekValue: @escaping (WeekNutrition) -> Double
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: title)
                Spacer()
                Text("Ziel \(Fmt.number(goal)) \(unit)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            Chart {
                if range == .quarter {
                    ForEach(weeks.filter { $0.loggedDays > 0 }) { week in
                        BarMark(x: .value("Woche", week.weekStart, unit: .weekOfYear), y: .value(title, weekValue(week)))
                            .foregroundStyle(color.gradient)
                            .cornerRadius(4)
                    }
                } else {
                    ForEach(days.filter { $0.kcal > 0 }, id: \.day) { day in
                        BarMark(x: .value("Tag", day.day, unit: .day), y: .value(title, value(day)))
                            .foregroundStyle(value(day) >= goal * 0.9 ? color : color.opacity(0.45))
                            .cornerRadius(3)
                    }
                }
                RuleMark(y: .value("Ziel", goal))
                    .foregroundStyle(Theme.textSecondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: range == .week ? 7 : 4)) { axisValue in
                    AxisValueLabel {
                        if let date = axisValue.as(Date.self) {
                            Text(axisLabel(date))
                        }
                    }
                }
            }
            .frame(height: 170)
            if range == .quarter {
                Text("Durchschnitt pro Woche, nur Tage mit Einträgen.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .card()
    }

    private func axisLabel(_ date: Date) -> String {
        range == .week
            ? date.formatted(.dateTime.weekday(.abbreviated).locale(Fmt.locale))
            : date.formatted(.dateTime.day().month(.abbreviated).locale(Fmt.locale))
    }

    private func hitsCard(_ summary: NutritionSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Ziele getroffen")
                Spacer()
                Text("\(summary.loggedDays) von \(summary.totalDays) Tagen erfasst")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            hitRow("Kalorien (± 10 %)", hits: summary.kcalHits, of: summary.loggedDays, color: Theme.calories)
            hitRow("Protein erreicht", hits: summary.proteinHits, of: summary.loggedDays, color: Theme.protein)
            hitRow("Wasser erreicht", hits: summary.waterHits, of: summary.totalDays, color: Theme.water)
        }
        .card()
    }

    private func hitRow(_ title: String, hits: Int, of total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs + 2) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(hits) / \(total)")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            ProgressBar(progress: total == 0 ? 0 : Double(hits) / Double(total), color: color, height: 6)
        }
    }

    private func macroCard(_ summary: NutritionSummary) -> some View {
        let shares = summary.macroShares
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Makro-Verteilung")
            GeometryReader { geo in
                HStack(spacing: 2) {
                    Rectangle().fill(Theme.protein).frame(width: geo.size.width * shares.protein)
                    Rectangle().fill(Theme.carbs).frame(width: geo.size.width * shares.carbs)
                    Rectangle().fill(Theme.fat)
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            HStack {
                macroLegend("Protein", share: shares.protein, grams: summary.avgProtein, color: Theme.protein)
                Spacer()
                macroLegend("Kohlenh.", share: shares.carbs, grams: summary.avgCarbs, color: Theme.carbs)
                Spacer()
                macroLegend("Fett", share: shares.fat, grams: summary.avgFat, color: Theme.fat)
            }
            Text("Anteil an den Kalorien, Ø pro erfasstem Tag.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .card()
    }

    private func macroLegend(_ title: String, share: Double, grams: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: "circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .labelStyle(.titleAndIcon)
                .imageScale(.small)
            Text("\(Int((share * 100).rounded())) %")
                .font(.number(18, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("Ø \(Fmt.number(grams)) g")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }
}

#Preview {
    NavigationStack {
        NutritionHistoryView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
