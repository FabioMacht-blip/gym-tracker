import Charts
import SwiftData
import SwiftUI

struct ProgressOverviewView: View {
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @Query(sort: \BodyMeasurement.date) private var measurements: [BodyMeasurement]
    @Query private var profiles: [UserProfile]
    @Query private var meals: [MealEntry]
    @Query private var water: [WaterEntry]
    @State private var recap: MonthRecap?
    @State private var showsAwards = UserDefaults.standard.string(forKey: "initialTab") == "galerie"

    @State private var range: BodyMapRange = .week
    @State private var selectedMuscle: Muscle?
    @State private var showsMeasurementEditor = false
    @State private var showsExplorer = UserDefaults.standard.string(forKey: "initialTab") == "koerper"
    @State private var route: ProgressRoute? = ProgressRoute.launch
    @State private var bodyMetric: BodyMetric = .weight

    private var model: ProgressViewModel { ProgressViewModel(now: AppClock.now, sessions: sessions) }

    private var snapshot: MotivationSnapshot {
        MotivationSnapshot(now: AppClock.now, sessions: sessions, profile: profiles.first, meals: meals, water: water)
    }

    var body: some View {
        let model = model
        let snapshot = snapshot
        let histories = ExerciseHistoryEngine.histories(SessionLog.logs(from: sessions, now: AppClock.now))
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    volumeCard(model)

                    HStack(spacing: Spacing.s) {
                        StatTile(icon: "flame.fill", title: "Trainings", value: "\(model.sessionsCount)", tint: Theme.streak, surface: Theme.mint)
                        StatTile(icon: "scalemass.fill", title: "Gesamtvolumen", value: Fmt.volume(model.totalVolume), tint: Theme.accent2, surface: Theme.lavender)
                    }

                    statsCard

                    TrendsCard(trends: TrendEngine.trends(snapshot.input))
                    recordsCard(histories)
                    coachCard(histories)
                    bodyMapCard(model)
                    weightCard
                    bodyProgressCard
                    nutritionCard
                    awardsCard(snapshot)
                    muscleListCard(model)
                    recapCard(snapshot)
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.l)
            }
            .screenBackground()
            .floatingTabBarInset()
            .navigationTitle("Fortschritt")
            .navigationDestination(isPresented: $showsAwards) {
                AwardsView(badges: snapshot.badges)
            }
            .navigationDestination(item: $route) { route in
                switch route {
                case .exercise(let key): ExerciseDetailView(exerciseKey: key)
                case .records: RecordsView()
                case .muscle(let muscle): MuscleDetailView(muscle: muscle)
                case .nutrition: NutritionHistoryView()
                case .bodyProgress: BodyProgressView()
                case .stats: StatsOverviewView()
                }
            }
            .fullScreenCover(item: $recap) { recap in
                RecapView(recap: recap, badges: snapshot.earned.filter { badge in
                    guard let date = badge.earnedAt else { return false }
                    return Calendar.gym.isDate(date, equalTo: recap.monthStart, toGranularity: .month)
                })
            }
            .fullScreenCover(isPresented: $showsExplorer) {
                BodyExplorerView(model: model, initialRange: range)
            }
            .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        }
    }

    // MARK: Statistik

    private var statsCard: some View {
        Button {
            Haptics.tap()
            route = .stats
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.accent2)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Theme.accent2.opacity(0.15)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trainings-Statistik")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Besser oder schwächer als zuvor? Alle Trainings mit Diagrammen.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
    }

    // MARK: Volumen

    private func volumeCard(_ model: ProgressViewModel) -> some View {
        let volumes = model.weeklyVolumes()
        let previous = volumes.dropLast().last ?? 0
        let current = volumes.last ?? 0
        return BigStatBars(
            overline: "Volumen diese Woche",
            value: Fmt.volume(current),
            caption: previous > 0 ? "Vorwoche: \(Fmt.volume(previous))" : "Gewicht × Wiederholungen",
            bars: volumes,
            barLabels: model.weekLabels()
        )
        .highlightCard()
    }

    // MARK: Körperkarte

    private func bodyMapCard(_ model: ProgressViewModel) -> some View {
        let hint = range == .week ? model.neglectedHint : nil
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                SectionHeader(title: "Körperkarte")
                Spacer()
                Picker("Zeitraum", selection: $range.animation(.snappy)) {
                    ForEach(BodyMapRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
            }

            ZStack(alignment: .topTrailing) {
                Body3DView(
                    intensity: model.intensity(for: range),
                    selected: selectedMuscle,
                    pulsing: hint.map { Set([$0.muscle]) } ?? []
                ) { muscle in
                    withAnimation(.snappy) { selectedMuscle = selectedMuscle == muscle ? nil : muscle }
                }
                Button {
                    Haptics.tap()
                    showsExplorer = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.footnote.weight(.bold))
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                        .foregroundStyle(Theme.textPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Körper im Vollbild")
            }
            .frame(height: 400)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.s)

            legend

            if let muscle = selectedMuscle {
                NavigationLink {
                    MuscleDetailView(muscle: muscle)
                } label: {
                    selectedMuscleRow(muscle, model: model)
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                Text("Ziehen zum Drehen · Tippe auf einen Muskel für Details.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }

            if let hint {
                Label(hint.text, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .symbolRenderingMode(.multicolor)
                    .padding(Spacing.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                            .fill(Theme.recoveryMid.opacity(0.14))
                    )
            }
        }
        .card()
    }

    private var legend: some View {
        HStack(spacing: Spacing.s) {
            Text(range == .week ? "0 Sätze" : "Neu")
            LinearGradient(
                colors: [Theme.muscleIdle, Theme.accentFill.opacity(0.45), Theme.accentFill],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 6)
            .clipShape(Capsule())
            Text(range == .week ? "10+ Sätze" : "Level 50")
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Theme.textTertiary)
    }

    private func selectedMuscleRow(_ muscle: Muscle, model: ProgressViewModel) -> some View {
        let weekly = model.weeklySets[muscle] ?? 0
        let total = model.totalSets[muscle] ?? 0
        return HStack(spacing: Spacing.m) {
            BodyThumbnail(primary: [muscle])
                .padding(.vertical, 4)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
                .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(muscle.title)
                    .font(.system(.headline, design: .default, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Fmt.number(weekly, digits: weekly == weekly.rounded() ? 0 : 1)) Sätze in 7 Tagen · \(Fmt.number(total)) gesamt")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            VStack(spacing: 0) {
                Text("\(MuscleStats.muscleLevel(totalSets: total))")
                    .font(.number(22, weight: .heavy))
                    .foregroundStyle(Theme.accent)
                Text("Level")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.cardRaised.opacity(0.6)))
    }

    // MARK: Abzeichen & Rückblicke

    private func awardsCard(_ snapshot: MotivationSnapshot) -> some View {
        let earned = snapshot.earned
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Abzeichen")
                Spacer()
                Text("\(earned.count) von \(snapshot.badges.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            if earned.isEmpty {
                Text("Dein erstes Abzeichen gibt es nach dem ersten Training.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                HStack(spacing: Spacing.s) {
                    ForEach(earned.prefix(4)) { badge in
                        MedalView(badge: badge, size: 66)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            NavigationLink {
                AwardsView(badges: snapshot.badges)
            } label: {
                Label("Alle Abzeichen", systemImage: "medal.fill")
            }
            .buttonStyle(.secondary)
        }
        .card()
    }

    @ViewBuilder
    private func recapCard(_ snapshot: MotivationSnapshot) -> some View {
        let months = Array(RecapEngine.availableMonths(snapshot.input).prefix(6))
        if !months.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Monatsrückblicke")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.m) {
                        ForEach(Array(months.enumerated()), id: \.element) { index, month in
                            Button {
                                Haptics.tap()
                                recap = RecapEngine.recap(for: month, input: snapshot.input)
                            } label: {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 18, weight: .bold))
                                    Spacer()
                                    Text(month.formatted(.dateTime.month(.wide).locale(Fmt.locale)))
                                        .font(.system(.headline, design: .default, weight: .heavy))
                                    Text(month.formatted(.dateTime.year().locale(Fmt.locale)))
                                        .font(.caption.weight(.semibold))
                                        .opacity(0.8)
                                }
                                .foregroundStyle(.white)
                                .padding(Spacing.m)
                                .frame(width: 120, height: 140, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(RecapPalette.gradient(index)))
                            }
                            .buttonStyle(PressScaleStyle())
                        }
                    }
                }
                .scrollClipDisabled()
            }
            .card()
        }
    }

    // MARK: Muskelliste

    private func muscleListCard(_ model: ProgressViewModel) -> some View {
        let rows = model.rows(for: range)
        let top = Array(rows.prefix(6))
        let maxValue = max(top.map { range == .week ? $0.weeklySets : $0.totalSets }.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: range == .week ? "Meiste Sätze (7 Tage)" : "Stärkste Muskeln")
            if top.allSatisfy({ (range == .week ? $0.weeklySets : $0.totalSets) == 0 }) {
                EmptyStateView(
                    icon: "figure.strengthtraining.traditional",
                    title: "Noch keine Sätze",
                    message: "Schließ dein erstes Training ab – dann füllt sich die Liste."
                )
            } else {
                ForEach(top) { row in
                    let value = range == .week ? row.weeklySets : row.totalSets
                    NavigationLink {
                        MuscleDetailView(muscle: row.muscle)
                    } label: {
                    VStack(alignment: .leading, spacing: Spacing.xs + 2) {
                        HStack {
                            Text(row.muscle.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Text(range == .week ? "\(Fmt.number(value, digits: value == value.rounded() ? 0 : 1)) Sätze" : "Lvl \(row.level)")
                                .font(.number(14, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        ProgressBar(progress: value / maxValue, color: Theme.accentFill, height: 6)
                    }
                    .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card()
    }

    // MARK: Rekorde

    // MARK: Coach

    @ViewBuilder
    private func coachCard(_ histories: [ExerciseHistory]) -> some View {
        let insights = PlateauDetector.insights(histories, now: AppClock.now)
        if !insights.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.m) {
                SectionHeader(title: "Coach-Hinweise")
                Text(insights.count == 1 ? "Eine Übung kommt gerade nicht voran." : "\(insights.count) Übungen kommen gerade nicht voran.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                ForEach(insights.prefix(3)) { insight in
                    NavigationLink {
                        ExerciseDetailView(exerciseKey: insight.history.key, fallbackName: insight.history.name)
                    } label: {
                        PlateauRow(insight: insight)
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    private func recordsCard(_ histories: [ExerciseHistory]) -> some View {
        let since = Calendar.gym.date(byAdding: .day, value: -60, to: AppClock.now)
        let recent = ExerciseHistoryEngine.recentRecords(histories, since: since, limit: 3)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Rekorde")
                Spacer()
                Text("\(histories.count) Übungen")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            if recent.isEmpty {
                Text(histories.isEmpty
                     ? "Nach deinem ersten Training siehst du hier Bestwerte und Verlauf jeder Übung."
                     : "In den letzten 60 Tagen kein neuer Rekord – Zeit, das Gewicht zu steigern!")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(recent) { event in
                        NavigationLink {
                            ExerciseDetailView(exerciseKey: event.history.key, fallbackName: event.history.name)
                        } label: {
                            RecordEventRow(event: event)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            NavigationLink {
                RecordsView()
            } label: {
                Label("Alle Übungen & Verläufe", systemImage: "chart.xyaxis.line")
            }
            .buttonStyle(.secondary)
        }
        .card()
    }

    // MARK: Ernährung

    private var nutritionCard: some View {
        let profile = profiles.first
        let goals = NutritionGoalsInput(
            kcal: Double(profile?.calorieGoal ?? 2600),
            protein: Double(profile?.proteinGoal ?? 150),
            carbs: Double(profile?.carbsGoal ?? 300),
            fat: Double(profile?.fatGoal ?? 75),
            waterMl: profile?.waterGoalMl ?? 3000
        )
        let all = MotivationSnapshot.days(meals: meals, water: water, now: AppClock.now, calendar: .gym)
        let days = NutritionHistory.days(all, lastDays: 7, now: AppClock.now)
        let summary = NutritionHistory.summary(days, totalDays: 7, goals: goals)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Ernährung")
                Spacer()
                Text("letzte 7 Tage")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            if summary.loggedDays == 0 {
                Text("Trag dein Essen ein – hier siehst du dann Durchschnitte und Ziel-Treffer.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                HStack(spacing: 0) {
                    miniStat("Ø kcal", Fmt.number(summary.avgKcal), color: Theme.calories)
                    miniStat("Ø Protein", "\(Fmt.number(summary.avgProtein)) g", color: Theme.protein)
                    miniStat("Protein-Ziel", "\(summary.proteinHits)/\(summary.loggedDays)", color: Theme.protein)
                    miniStat("Wasser-Ziel", "\(summary.waterHits)/7", color: Theme.water)
                }
            }
            NavigationLink {
                NutritionHistoryView()
            } label: {
                Label("Ernährung im Rückblick", systemImage: "chart.bar.fill")
            }
            .buttonStyle(.secondary)
        }
        .card()
    }

    private func miniStat(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.number(18, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Körper

    private var weightCard: some View {
        let available = BodyMetric.allCases.filter { metric in
            measurements.compactMap { metric.value(of: $0) }.count >= 2
        }
        let metric = available.contains(bodyMetric) ? bodyMetric : .weight
        let values: [(date: Date, value: Double)] = measurements.compactMap { m in
            metric.value(of: m).map { (date: m.date, value: $0) }
        }
        let points = BodyTrend.points(values)
        let lastWeight = measurements.last(where: { $0.weightKg != nil })?.weightKg
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Körper")
                Spacer()
                if let last = points.last {
                    Text("\(Fmt.weight(last.average)) \(metric.unit)")
                        .font(.number(20))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
            if available.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.s) {
                        ForEach(available) { item in
                            Button(item.title) {
                                Haptics.selection()
                                withAnimation(.snappy) { bodyMetric = item }
                            }
                            .buttonStyle(.chip(item == metric ? Theme.textPrimary : Theme.textSecondary))
                        }
                    }
                }
            }
            if points.count >= 2 {
                bodyChart(points)
                HStack(spacing: 0) {
                    if let change = BodyTrend.change(points) {
                        miniStat("30 Tage", signed(change, unit: metric.unit), color: Theme.textPrimary)
                    }
                    if let rate = BodyTrend.weeklyRate(points) {
                        miniStat("Tempo / Woche", signed(rate, unit: metric.unit), color: Theme.textPrimary)
                    }
                    miniStat("Messungen", "\(points.count)", color: Theme.textPrimary)
                }
                Text("Linie = 7-Tage-Durchschnitt, Punkte = einzelne Messungen. So stören Tagesschwankungen nicht.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Trag dein Gewicht regelmäßig ein (am besten morgens), um den Verlauf zu sehen.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: Spacing.s) {
                Button {
                    Haptics.tap()
                    showsMeasurementEditor = true
                } label: {
                    Label("Eintragen", systemImage: "plus")
                }
                .buttonStyle(.secondary)
                NavigationLink {
                    BodyDataView()
                } label: {
                    Label("Alle Maße", systemImage: "list.bullet")
                }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
            }
        }
        .card()
        .sheet(isPresented: $showsMeasurementEditor) {
            NavigationStack {
                MeasurementEditorView(lastWeight: lastWeight)
            }
        }
    }

    /// Einstieg in den Körper-Verlauf (Monate, Muskeln/Fett, 3D-Körper).
    private var bodyProgressCard: some View {
        let report = BodyProgressEngine.report(.make(
            profile: profiles.first, measurements: measurements, sessions: sessions, now: AppClock.now
        ))
        let change = report.flatMap { report in report.current.flatMap { report.change(to: $0) } }
        return Button {
            Haptics.tap()
            route = .bodyProgress
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: "figure.arms.open")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 52, height: 52)
                    .background(Theme.brandGradient, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Körper-Verlauf")
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    if let change, let first = report?.first {
                        Text("Seit \(BodyProgressView.shortMonth(first.monthStart)): Muskeln \(BodyProgressView.signed(change.lean, unit: "kg")) · Fett \(BodyProgressView.signed(change.fat, unit: "kg"))")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    } else {
                        Text("Muskeln & Fett pro Monat – mit 3D-Körper")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .card()
    }

    private func bodyChart(_ points: [TrendPoint]) -> some View {
        let all = points.map(\.value) + points.map(\.average)
        let lower = ((all.min() ?? 0) - 1).rounded(.down)
        let upper = ((all.max() ?? 0) + 1).rounded(.up)
        return Chart {
            ForEach(points) { point in
                PointMark(x: .value("Datum", point.date), y: .value("Wert", point.value))
                    .foregroundStyle(Theme.textTertiary)
                    .symbolSize(16)
            }
            ForEach(points) { point in
                LineMark(x: .value("Datum", point.date), y: .value("Durchschnitt", point.average))
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartYScale(domain: lower...upper)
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
        .frame(height: 180)
    }

    private func signed(_ value: Double, unit: String) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == 0 { return "± 0 \(unit)" }
        return "\(rounded > 0 ? "+" : "−")\(Fmt.number(abs(rounded), digits: 1)) \(unit)"
    }
}

/// Direkt geöffnete Unterseiten (Launch-Argumente für Screenshots).
enum ProgressRoute: Hashable {
    case exercise(String)
    case records
    case muscle(Muscle)
    case nutrition
    case bodyProgress
    case stats

    static var launch: ProgressRoute? {
        switch UserDefaults.standard.string(forKey: "initialTab") {
        case "uebung": .exercise("bench_press")
        case "rekorde": .records
        case "muskel": .muscle(.chest)
        case "ernaehrungsverlauf": .nutrition
        case "koerperverlauf": .bodyProgress
        case "statistik": .stats
        default: nil
        }
    }
}

#Preview {
    ProgressOverviewView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
