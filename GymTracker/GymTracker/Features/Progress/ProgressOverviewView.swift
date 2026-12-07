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

    private var model: ProgressViewModel { ProgressViewModel(now: AppClock.now, sessions: sessions) }

    private var snapshot: MotivationSnapshot {
        MotivationSnapshot(now: AppClock.now, sessions: sessions, profile: profiles.first, meals: meals, water: water)
    }

    var body: some View {
        let model = model
        let snapshot = snapshot
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    volumeCard(model)

                    HStack(spacing: Spacing.s) {
                        StatTile(icon: "flame.fill", title: "Trainings", value: "\(model.sessionsCount)", tint: Theme.streak)
                        StatTile(icon: "scalemass.fill", title: "Gesamtvolumen", value: Fmt.volume(model.totalVolume), tint: Theme.accent)
                    }

                    TrendsCard(trends: TrendEngine.trends(snapshot.input))
                    bodyMapCard(model)
                    awardsCard(snapshot)
                    muscleListCard(model)
                    recapCard(snapshot)
                    weightCard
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
        .card()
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
                selectedMuscleRow(muscle, model: model)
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
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private var weightCard: some View {
        let points = measurements.compactMap { m in m.weightKg.map { WeightPoint(date: m.date, kg: $0) } }
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Körpergewicht")
                Spacer()
                if let last = points.last {
                    Text("\(Fmt.weight(last.kg)) kg")
                        .font(.number(20))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
            if points.count >= 2 {
                let lower = ((points.map(\.kg).min() ?? 0) - 1.5).rounded(.down)
                let upper = ((points.map(\.kg).max() ?? 0) + 1.5).rounded(.up)
                Chart(points) { point in
                    AreaMark(x: .value("Datum", point.date), yStart: .value("kg", lower), yEnd: .value("kg", point.kg))
                        .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.3), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Datum", point.date), y: .value("kg", point.kg))
                        .foregroundStyle(Theme.accent)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: lower...upper)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Fmt.locale))
                    }
                }
                .frame(height: 160)
            } else {
                Text("Trag dein Gewicht ein, um den Verlauf zu sehen.")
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
                MeasurementEditorView(lastWeight: points.last?.kg)
            }
        }
    }
}

#Preview {
    ProgressOverviewView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}

private struct WeightPoint: Identifiable {
    let date: Date
    let kg: Double
    var id: Date { date }
}
