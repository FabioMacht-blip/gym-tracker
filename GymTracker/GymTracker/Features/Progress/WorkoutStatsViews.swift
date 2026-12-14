import Charts
import SwiftData
import SwiftUI

// MARK: - Bausteine

extension MuscleGroup {
    /// Feste Farbe je Muskelgruppe (Kreisdiagramme, Legenden).
    var chartColor: Color {
        switch self {
        case .chest: Theme.protein
        case .back: Theme.accentFill
        case .shoulders: Theme.accent2
        case .arms: Theme.carbs
        case .core: Theme.streak
        case .legs: Theme.fat
        case .glutes: Theme.water
        }
    }
}

extension StatTrend {
    var color: Color {
        switch self {
        case .up: Theme.accent
        case .down: Theme.recoveryStrained
        case .same: Theme.textSecondary
        case .new: Theme.accent2
        }
    }

    var icon: String {
        switch self {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .same: "equal"
        case .new: "sparkles"
        }
    }
}

/// „▲ +6 %“ / „▼ −3 %“ / „= 0 %“ / „Neu“.
struct ChangeBadge: View {
    let change: Double?
    var compact = false

    var body: some View {
        let trend = StatTrend.of(change)
        HStack(spacing: 3) {
            Image(systemName: trend.icon)
                .font(.system(size: compact ? 10 : 11, weight: .heavy))
            Text(text)
                .font(.number(compact ? 12 : 13, weight: .bold))
        }
        .foregroundStyle(trend.color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 4)
        .background(Capsule().fill(trend.color.opacity(0.15)))
        .accessibilityLabel(accessibility)
    }

    private var text: String {
        guard let change else { return "Neu" }
        let percent = change * 100
        let rounded = abs(percent) < 10 ? (percent * 10).rounded() / 10 : percent.rounded()
        return (rounded > 0 ? "+" : rounded < 0 ? "−" : "") + Fmt.number(abs(rounded), digits: abs(rounded) < 10 ? 1 : 0) + " %"
    }

    private var accessibility: String {
        guard let change else { return "Neu" }
        return change >= 0 ? "\(Int((change * 100).rounded())) Prozent besser" : "\(Int((-change * 100).rounded())) Prozent schwächer"
    }
}

/// Kreisdiagramm (Ring) der Muskelgruppen mit Legende.
struct MuscleDonut: View {
    let shares: [MuscleShare]
    var centerTitle = "Sätze"

    var body: some View {
        let total = max(shares.reduce(0) { $0 + $1.sets }, 0.0001)
        HStack(spacing: Spacing.l) {
            Chart(shares) { share in
                SectorMark(angle: .value("Sätze", share.sets), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(4)
                    .foregroundStyle(share.group.chartColor)
            }
            .chartLegend(.hidden)
            .frame(width: 140, height: 140)
            .overlay {
                VStack(spacing: 0) {
                    Text(Fmt.number(total))
                        .font(.number(24, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text(centerTitle)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(shares) { share in
                    HStack(spacing: Spacing.s) {
                        Circle().fill(share.group.chartColor).frame(width: 9, height: 9)
                        Text(share.group.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer(minLength: 4)
                        Text("\(Int((share.sets / total * 100).rounded())) %")
                            .font(.number(14, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
    }
}

// MARK: - Statistik eines Trainings

/// Statistik-Karten zu einem Training (Zusammenfassung nach dem Training und in den Trainingsdetails).
struct SessionStatsSection: View {
    let stats: SessionStats

    var body: some View {
        VStack(spacing: Spacing.l) {
            comparisonCard
            if !stats.muscles.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    SectionHeader(title: "Muskelverteilung")
                    MuscleDonut(shares: stats.muscles)
                }
                .card()
            }
            if stats.exerciseVolumes.count > 1 {
                volumeCard
            }
            factsCard
        }
    }

    private var comparisonCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top, spacing: Spacing.m) {
                Image(systemName: stats.trend.icon)
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(stats.trend.color)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(stats.trend.color.opacity(0.15)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(stats.headline)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(stats.message)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if stats.performanceChange != nil {
                    ChangeBadge(change: stats.performanceChange)
                }
            }
            if let previousDate = stats.previousDate {
                HStack(spacing: Spacing.s) {
                    deltaTile("Volumen", now: Fmt.volume(stats.volume), change: stats.volumeChange)
                    deltaTile("Sätze", now: "\(stats.sets)", change: stats.previousSets.flatMap { $0 > 0 ? Double(stats.sets) / Double($0) - 1 : nil })
                    deltaTile("Dauer", now: stats.duration.map(Fmt.minutes) ?? "–", change: durationChange, neutral: true)
                }
                Text("Verglichen mit \(Fmt.weekdayDayMonth(previousDate))")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
            Divider().overlay(Theme.stroke)
            ForEach(stats.comparisons) { item in
                HStack(spacing: Spacing.m) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text("Bester Satz \(item.bestSetText) · \(item.valueText)")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: Spacing.s)
                    ChangeBadge(change: item.change, compact: true)
                }
            }
        }
        .card()
    }

    private var durationChange: Double? {
        guard let now = stats.duration, let before = stats.previousDuration, before > 0 else { return nil }
        return now / before - 1
    }

    private func deltaTile(_ title: String, now: String, change: Double?, neutral: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            Text(now)
                .font(.number(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if neutral, let change {
                // Dauer: länger ist weder gut noch schlecht.
                Text((change >= 0 ? "+" : "−") + "\(Int(abs(change * 100).rounded())) %")
                    .font(.number(12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ChangeBadge(change: change, compact: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.s)
        .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
    }

    private var volumeCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Volumen je Übung")
            Chart(stats.exerciseVolumes) { item in
                BarMark(x: .value("Volumen", item.volume), y: .value("Übung", item.name))
                    .foregroundStyle(Theme.brandGradientHorizontal)
                    .cornerRadius(6)
                    .annotation(position: .trailing, alignment: .leading) {
                        Text(Fmt.volume(item.volume))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks { _ in
                    AxisValueLabel()
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .chartXScale(domain: 0...(stats.exerciseVolumes.map(\.volume).max() ?? 1) * 1.3)
            .frame(height: CGFloat(stats.exerciseVolumes.count) * 34 + 10)
        }
        .card()
    }

    private var factsCard: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
            fact("repeat", "Wiederholungen", "\(stats.reps)", Theme.protein)
            fact("timer", "Ø zwischen Sätzen", stats.averageGap.map { RestAdvisor.format(Int($0.rounded())) + " min" } ?? "–", Theme.rest)
            fact("bolt.fill", "Tempo", stats.density.map { "\(Fmt.number($0)) kg/min" } ?? "–", Theme.streak)
            fact("scalemass.fill", "Schwerster Satz", stats.heaviestText ?? "–", Theme.gold)
        }
    }

    private func fact(_ icon: String, _ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.number(17, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.card))
    }
}

/// Statistik eines vergangenen Trainings (aus den Trainingsdetails).
struct SessionStatsView: View {
    let session: WorkoutSession
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]

    var body: some View {
        let history = SessionLog.logs(from: sessions, now: .distantFuture)
        let stats = WorkoutStatsEngine.stats(for: SessionLog(session), history: history)
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: Fmt.weekdayDayMonth(session.startDate))
                    Text(session.planDayName)
                        .font(.screenTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                SessionStatsSection(stats: stats)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .navigationTitle("Statistik")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Übersicht über alle Trainings

struct StatsOverviewView: View {
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @State private var range: StatsRange = .months3

    var body: some View {
        let now = AppClock.now
        let logs = SessionLog.logs(from: sessions, now: now)
        let overview = WorkoutStatsEngine.overview(logs, start: range.start(now: now), now: now)
        ScrollView {
            VStack(spacing: Spacing.l) {
                Picker("Zeitraum", selection: $range.animation(.snappy)) {
                    ForEach(StatsRange.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                if overview.points.isEmpty {
                    EmptyStateView(
                        icon: "chart.xyaxis.line",
                        title: "Noch keine Trainings",
                        message: "Nach deinem ersten Training siehst du hier, wie du dich von Mal zu Mal verbesserst."
                    )
                    .card()
                } else {
                    summaryCard(overview)
                    tiles(overview)
                    performanceCard(overview)
                    volumeCard(overview)
                    if !overview.muscles.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.m) {
                            SectionHeader(title: "Was du trainiert hast")
                            MuscleDonut(shares: overview.muscles)
                        }
                        .card()
                    }
                    weeksCard(overview)
                    weekdayCard(overview)
                    highlightsCard(overview)
                    listCard(overview)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        .screenBackground()
        .navigationTitle("Trainings-Statistik")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Karten

    private func summaryCard(_ overview: StatsOverview) -> some View {
        let compared = overview.compared.count
        return VStack(alignment: .leading, spacing: Spacing.s) {
            Overline(text: "Von Mal zu Mal")
            Text(compared == 0 ? "\(overview.count) Trainings" : "\(overview.improved) von \(compared) besser")
                .font(.heroTitle)
                .foregroundStyle(Theme.onAccent)
            Text(compared == 0
                 ? "Sobald du eine Übung zum zweiten Mal machst, vergleicht die App."
                 : "\(overview.improved) Trainings stärker als das davor, \(overview.declined) schwächer, \(compared - overview.improved - overview.declined) gleich.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.onAccent.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            if compared > 0 {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let up = CGFloat(overview.improved) / CGFloat(compared)
                    let down = CGFloat(overview.declined) / CGFloat(compared)
                    HStack(spacing: 2) {
                        Capsule().fill(Theme.onAccent).frame(width: max(0, width * up - 2))
                        Capsule().fill(Theme.onAccent.opacity(0.35)).frame(width: max(0, width * (1 - up - down) - 2))
                        Capsule().fill(Theme.recoveryStrained.opacity(0.8)).frame(width: max(0, width * down))
                    }
                }
                .frame(height: 10)
                HStack(spacing: Spacing.m) {
                    legend("besser", Theme.onAccent)
                    legend("gleich", Theme.onAccent.opacity(0.35))
                    legend("schwächer", Theme.recoveryStrained.opacity(0.8))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .highlightCard()
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.onAccent.opacity(0.7))
        }
    }

    private func tiles(_ overview: StatsOverview) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
            StatTile(icon: "flame.fill", title: "Trainings", value: "\(overview.count)", tint: Theme.streak, surface: Theme.mint)
            StatTile(icon: "scalemass.fill", title: "Volumen", value: Fmt.volume(overview.totalVolume), tint: Theme.accent2, surface: Theme.lavender)
            StatTile(icon: "clock.fill", title: "Ø Dauer", value: overview.averageDuration.map(Fmt.minutes) ?? "–", tint: Theme.water)
            StatTile(icon: "checkmark.circle.fill", title: "Sätze", value: "\(overview.totalSets)", tint: Theme.protein)
        }
    }

    /// Veränderung je Training gegenüber dem davor: Balken nach oben = besser, nach unten = schwächer.
    private func performanceCard(_ overview: StatsOverview) -> some View {
        let compared = overview.compared
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Besser oder schwächer?")
            Text("Jedes Training gegenüber dem letzten gleicher Art (Ø der Übungen)")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
            if compared.isEmpty {
                Text("Noch kein Vergleich möglich.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Chart {
                    ForEach(compared) { point in
                        BarMark(x: .value("Datum", point.date, unit: .day), y: .value("Veränderung", (point.change ?? 0) * 100))
                            .foregroundStyle(barColor(point.trend))
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Null", 0))
                        .foregroundStyle(Theme.stroke)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                        AxisValueLabel {
                            if let number = value.as(Double.self) {
                                Text("\(number > 0 ? "+" : "")\(Int(number)) %")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Fmt.locale))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(height: 180)
            }
        }
        .card()
    }

    private func barColor(_ trend: StatTrend) -> Color {
        switch trend {
        case .up: Theme.accentFill
        case .down: Theme.recoveryStrained
        case .same, .new: Theme.textTertiary
        }
    }

    /// Volumen je Training mit Trendlinie.
    private func volumeCard(_ overview: StatsOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Volumen pro Training")
            Chart {
                ForEach(overview.points) { point in
                    PointMark(x: .value("Datum", point.date), y: .value("Volumen", point.volume))
                        .foregroundStyle(point.trend.color)
                        .symbolSize(36)
                }
                ForEach(overview.volumeTrend) { point in
                    LineMark(x: .value("Datum", point.date), y: .value("Trend", point.volume))
                        .foregroundStyle(Theme.brandGradientHorizontal)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(Fmt.volume(number))
                                .font(.caption2)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Fmt.locale))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(height: 190)
            HStack(spacing: Spacing.m) {
                dot("besser", StatTrend.up.color)
                dot("schwächer", StatTrend.down.color)
                dot("gleich", StatTrend.same.color)
                HStack(spacing: 4) {
                    Capsule().fill(Theme.brandGradientHorizontal).frame(width: 16, height: 4)
                    Text("Trend").font(.caption2).foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .card()
    }

    private func dot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption2).foregroundStyle(Theme.textSecondary)
        }
    }

    private func weeksCard(_ overview: StatsOverview) -> some View {
        let weeks = Array(overview.weeks.suffix(16))
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Trainings pro Woche")
            Chart(weeks) { week in
                BarMark(x: .value("Woche", week.weekStart, unit: .weekOfYear), y: .value("Trainings", week.sessions))
                    .foregroundStyle(week.sessions >= 2 ? Theme.accentFill : Theme.accent2.opacity(0.6))
                    .cornerRadius(4)
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                    AxisValueLabel().foregroundStyle(Theme.textSecondary)
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Fmt.locale))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(height: 150)
        }
        .card()
    }

    private func weekdayCard(_ overview: StatsOverview) -> some View {
        let top = overview.weekdays.max { $0.sessions < $1.sessions }
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Deine Trainingstage")
            Chart(overview.weekdays) { day in
                BarMark(x: .value("Tag", day.shortTitle), y: .value("Trainings", day.sessions))
                    .foregroundStyle(day.weekday == top?.weekday ? Theme.accentFill : Theme.cardRaised)
                    .cornerRadius(6)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel().foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(height: 120)
            if let top, top.sessions > 0 {
                Text("Am liebsten trainierst du \(weekdayName(top.weekday)).")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .card()
    }

    private func weekdayName(_ weekday: Int) -> String {
        ["montags", "dienstags", "mittwochs", "donnerstags", "freitags", "samstags", "sonntags"][max(0, min(6, weekday - 1))]
    }

    private func highlightsCard(_ overview: StatsOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Highlights")
            if let best = overview.best, best.trend == .up {
                highlight(icon: "arrow.up.right.circle.fill", tint: Theme.accent, title: "Größter Sprung",
                          text: "\(best.name) am \(Fmt.weekdayDayMonth(best.date))", badge: best.change)
            }
            if let biggest = overview.biggest {
                highlight(icon: "trophy.fill", tint: Theme.gold, title: "Meistes Volumen",
                          text: "\(Fmt.volume(biggest.volume)) · \(biggest.name), \(Fmt.dayMonth(biggest.date))", badge: nil)
            }
            if let worst = overview.worst {
                highlight(icon: "arrow.down.right.circle.fill", tint: Theme.recoveryStrained, title: "Schwächster Tag",
                          text: "\(worst.name) am \(Fmt.weekdayDayMonth(worst.date)) – passiert jedem mal", badge: worst.change)
            }
        }
        .card()
    }

    private func highlight(icon: String, tint: Color, title: String, text: String, badge: Double?) -> some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: icon)
                .font(.system(size: 26))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(text)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if let badge { ChangeBadge(change: badge, compact: true) }
        }
    }

    private func listCard(_ overview: StatsOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: "Alle Trainings")
            ForEach(overview.points.reversed()) { point in
                NavigationLink {
                    if let session = session(at: point.date) {
                        SessionStatsView(session: session)
                    }
                } label: {
                    HStack(spacing: Spacing.m) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text("\(Fmt.weekdayDayMonth(point.date)) · \(point.sets) Sätze · \(Fmt.volume(point.volume))")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: Spacing.s)
                        ChangeBadge(change: point.change, compact: true)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func session(at date: Date) -> WorkoutSession? {
        sessions.first { $0.startDate == date && $0.endDate != nil }
    }
}

#Preview {
    NavigationStack {
        StatsOverviewView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
