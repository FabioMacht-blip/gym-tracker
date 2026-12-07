import Charts
import SwiftData
import SwiftUI

/// Körper-Verlauf: Monat für Monat Gewicht, Magermasse und Fett – mit 3D-Körper, der sich mitverändert.
/// Rechnung in `BodyProgressEngine` (realistische Grenzen für Muskelzuwachs).
struct BodyProgressView: View {
    @Query(sort: \BodyMeasurement.date) private var measurements: [BodyMeasurement]
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @Query private var profiles: [UserProfile]

    @State private var selectedMonth: Date?
    @State private var chartSelection: Date?
    @State private var scale: DisplayScale = .clear
    @State private var showsEditor = false
    @State private var playback: Task<Void, Never>?

    enum DisplayScale: String, CaseIterable, Identifiable {
        case real, clear
        var id: String { rawValue }
        var title: String { self == .real ? "Echt" : "Deutlich ×5" }
        var factor: Double { self == .real ? 1 : 5 }
    }

    private var report: BodyProgressReport? {
        BodyProgressEngine.report(.make(
            profile: profiles.first, measurements: measurements, sessions: sessions, now: AppClock.now
        ))
    }

    var body: some View {
        let report = report
        ScrollView {
            VStack(spacing: Spacing.l) {
                if let report, let current = report.current {
                    let month = report.months.first { $0.monthStart == selectedMonth } ?? current
                    bodyCard(report, month: month)
                    monthPicker(report, month: month)
                    chartCard(report, month: month)
                    changeCard(report, month: month)
                    explanationCard(report)
                } else {
                    EmptyStateView(
                        icon: "figure.arms.open",
                        title: "Noch kein Verlauf",
                        message: "Trag dein Gewicht ein – dann rechnet die App Monat für Monat aus, wie sich Muskeln und Fett verändern.",
                        actionTitle: "Gewicht eintragen"
                    ) { showsEditor = true }
                    .padding(.top, Spacing.xl)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.l)
        }
        .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Körper-Verlauf")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsEditor) {
            NavigationStack {
                MeasurementEditorView(lastWeight: measurements.last(where: { $0.weightKg != nil })?.weightKg)
            }
        }
        .onDisappear { playback?.cancel() }
    }

    // MARK: 3D-Körper

    private func bodyCard(_ report: BodyProgressReport, month: BodyMonth) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: month.isForecast ? "Prognose" : (month.monthStart == report.current?.monthStart ? "Dieser Monat" : "Rückblick"))
                    Text(Self.monthTitle(month.monthStart))
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Fmt.weight(month.weightKg)) kg")
                        .font(.number(24, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(month.isWeightMeasured ? "gemessen (Ø)" : (month.isForecast ? "berechnet" : "ergänzt"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Body3DView(
                intensity: Self.intensity(month),
                autoRotate: false,
                showsControls: true,
                shape: month.shape.scaled(scale.factor)
            )
            .frame(height: 380)
            .opacity(month.isForecast ? 0.85 : 1)

            compositionBar(month)

            HStack(spacing: Spacing.s) {
                Picker("Darstellung", selection: $scale.animation(.snappy)) {
                    ForEach(DisplayScale.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                Button {
                    play(report)
                } label: {
                    Label(playback == nil ? "Abspielen" : "Stopp", systemImage: playback == nil ? "play.fill" : "stop.fill")
                        .font(.footnote.weight(.bold))
                }
                .buttonStyle(.secondary)
                .fixedSize()
            }
            Text(scale == .real
                 ? "Maßstabsgetreu: echte Veränderungen sind nur Millimeter dick."
                 : "Form 5-fach verstärkt, damit man sie sieht. Die Zahlen sind unverändert.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func compositionBar(_ month: BodyMonth) -> some View {
        let leanShare = month.weightKg > 0 ? month.leanKg / month.weightKg : 0
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    Capsule().fill(Theme.accentFill)
                        .frame(width: max(0, proxy.size.width * leanShare - 1))
                    Capsule().fill(Theme.fat)
                }
            }
            .frame(height: 10)
            HStack {
                legend(color: Theme.accentFill, title: "Magermasse", value: "\(Fmt.number(month.leanKg, digits: 1)) kg")
                Spacer()
                legend(color: Theme.fat, title: "Fett", value: "\(Fmt.number(month.fatKg, digits: 1)) kg · \(Fmt.number(month.bodyFatPercent, digits: 1)) %")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func legend(color: Color, title: String, value: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Circle().fill(color).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                Text(value).font(.number(14, weight: .bold)).foregroundStyle(Theme.textPrimary)
            }
        }
    }

    // MARK: Monate

    private func monthPicker(_ report: BodyProgressReport, month: BodyMonth) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.s) {
                    ForEach(report.months) { item in
                        Button {
                            select(item.monthStart)
                        } label: {
                            Text(Self.shortMonth(item.monthStart) + (item.isForecast ? " ·" : ""))
                                .italic(item.isForecast)
                        }
                        .buttonStyle(.chip(item.id == month.id ? Theme.textPrimary : (item.isForecast ? Theme.textTertiary : Theme.textSecondary)))
                        .id(item.id)
                    }
                }
            }
            .onAppear { proxy.scrollTo(month.id, anchor: .center) }
            .onChange(of: month.id) { _, id in
                withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func select(_ date: Date) {
        Haptics.selection()
        withAnimation(.snappy) { selectedMonth = date }
    }

    private func play(_ report: BodyProgressReport) {
        if let running = playback {
            running.cancel()
            playback = nil
            return
        }
        Haptics.tap()
        let months = report.months.map(\.monthStart)
        playback = Task { @MainActor in
            for date in months {
                if Task.isCancelled { break }
                withAnimation(.snappy) { selectedMonth = date }
                try? await Task.sleep(for: .milliseconds(1100))
            }
            playback = nil
        }
    }

    // MARK: Diagramm

    private struct ChangePoint: Identifiable {
        var date: Date
        var series: String
        var segment: String
        var value: Double
        var color: Color
        var dashed: Bool
        var id: String { series + segment + String(date.timeIntervalSince1970) }
    }

    private func chartPoints(_ report: BodyProgressReport) -> [ChangePoint] {
        guard let current = report.current else { return [] }
        let metrics: [(name: String, color: Color, pick: (BodyProgressReport.Change) -> Double)] = [
            ("Gewicht", Theme.textPrimary, { $0.weight }),
            ("Magermasse", Theme.accentFill, { $0.lean }),
            ("Fett", Theme.fat, { $0.fat })
        ]
        var points: [ChangePoint] = []
        for metric in metrics {
            for month in report.months {
                guard let change = report.change(to: month) else { continue }
                let delta = metric.pick(change)
                // Die Prognose beginnt am aktuellen Monat, damit die Linie durchgeht.
                if !month.isForecast {
                    points.append(ChangePoint(date: month.monthStart, series: metric.name, segment: "", value: delta, color: metric.color, dashed: false))
                }
                if month.isForecast || month.monthStart == current.monthStart {
                    points.append(ChangePoint(date: month.monthStart, series: metric.name, segment: "p", value: delta, color: metric.color, dashed: true))
                }
            }
        }
        return points
    }

    private func chartCard(_ report: BodyProgressReport, month: BodyMonth) -> some View {
        let points = chartPoints(report)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Veränderung seit Start")
            Chart {
                ForEach(points) { point in
                    LineMark(
                        x: .value("Monat", point.date, unit: .month),
                        y: .value("kg", point.value),
                        series: .value("Reihe", point.series + point.segment)
                    )
                    .foregroundStyle(point.color)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: point.dashed ? [4, 5] : []))
                    .interpolationMethod(.monotone)
                }
                ForEach(points.filter { $0.date == month.monthStart && ($0.segment == "" || month.isForecast) }) { point in
                    PointMark(x: .value("Monat", point.date, unit: .month), y: .value("kg", point.value))
                        .foregroundStyle(point.color)
                        .symbolSize(60)
                }
                RuleMark(x: .value("Monat", month.monthStart, unit: .month))
                    .foregroundStyle(Theme.textTertiary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                RuleMark(y: .value("Null", 0))
                    .foregroundStyle(Theme.stroke)
            }
            .chartXSelection(value: $chartSelection)
            .onChange(of: chartSelection) { _, date in
                guard let date else { return }
                let nearest = report.months.min { abs($0.monthStart.timeIntervalSince(date)) < abs($1.monthStart.timeIntervalSince(date)) }
                if let nearest, nearest.monthStart != selectedMonth { select(nearest.monthStart) }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                    AxisValueLabel(format: .dateTime.month(.narrow).locale(Fmt.locale), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.stroke.opacity(0.5))
                    AxisValueLabel {
                        if let kg = value.as(Double.self) {
                            Text("\(kg > 0 ? "+" : "")\(Fmt.number(kg, digits: 0))")
                        }
                    }
                }
            }
            .frame(height: 200)

            HStack(spacing: Spacing.m) {
                legendDot(Theme.textPrimary, "Gewicht")
                legendDot(Theme.accentFill, "Magermasse")
                legendDot(Theme.fat, "Fett")
                Spacer()
                Text("- - Prognose")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .card()
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: Veränderung

    private func changeCard(_ report: BodyProgressReport, month: BodyMonth) -> some View {
        let change = report.change(to: month)
        let growth = month.shape.muscleInflate
            .filter { $0.value > 0.00005 }
            .sorted { $0.value > $1.value }
            .prefix(4)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Seit \(Self.monthTitle(report.first?.monthStart ?? month.monthStart))")
            if let change {
                HStack(spacing: Spacing.s) {
                    StatTile(icon: "scalemass.fill", title: "Gewicht", value: Self.signed(change.weight, unit: "kg"), tint: Theme.accent2, surface: Theme.lavender)
                    StatTile(icon: "figure.strengthtraining.traditional", title: "Magermasse", value: Self.signed(change.lean, unit: "kg"), tint: Theme.accent, surface: Theme.mint)
                }
                HStack(spacing: Spacing.s) {
                    StatTile(icon: "drop.fill", title: "Fett", value: Self.signed(change.fat, unit: "kg"), tint: Theme.fat)
                    StatTile(icon: "percent", title: "Körperfett", value: Self.signed(change.bodyFat, unit: "%"), tint: Theme.fat)
                }
            }
            if !growth.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Overline(text: "Am meisten gewachsen (Muskeldicke)")
                    ForEach(Array(growth), id: \.key) { entry in
                        HStack {
                            Text(entry.key.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Text("+\(Fmt.number(entry.value * 1000, digits: 1)) mm")
                                .font(.number(15, weight: .bold))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            if let ffmi = report.ffmi(month) {
                let limit = BodyProgressEngine.maxFFMI(profiles.first?.sex ?? .unspecified)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack {
                        Text("FFMI (Magermasse je Größe)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("\(Fmt.number(ffmi, digits: 1)) / \(Fmt.number(limit, digits: 1))")
                            .font(.number(15, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    ProgressView(value: min(ffmi / limit, 1))
                        .tint(Theme.accentFill)
                    Text("Rund \(Fmt.number(limit, digits: 1)) ist ohne Hilfsmittel etwa die natürliche Obergrenze – die App rechnet nie darüber hinaus.")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(month.isForecast
                 ? "Angenommen: \(month.workouts) Trainings pro Monat wie bisher · realistisch möglich: bis +\(Fmt.number(month.leanCapKg, digits: 1)) kg Magermasse"
                 : "\(month.workouts) Trainings \(month.monthFraction < 1 ? "bisher in diesem Monat" : "in diesem Monat") · realistisch möglich: bis +\(Fmt.number(month.leanCapKg, digits: 1)) kg Magermasse")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if month.leanLimited {
                Label("Die Zunahme war größer, als Muskeln in einem Monat wachsen können – der Rest zählt als Fett/Wasser.", systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    // MARK: Erklärung

    private func explanationCard(_ report: BodyProgressReport) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: "So rechnet die App")
            bullet("Gewicht: Durchschnitt deiner Messungen im Monat, fehlende Monate werden ergänzt.")
            switch report.startEstimatedWith {
            case .measured:
                bullet("Start-Körperfett: deine Messung.")
            case .deurenberg:
                bullet("Start-Körperfett geschätzt aus BMI, Alter und Geschlecht (Deurenberg-Formel).")
            case .typical:
                bullet("Start-Körperfett: typischer Wert – trag Größe und Geburtsdatum ein, dann wird es genauer.")
            }
            bullet("Muskeln wachsen höchstens so schnell wie realistisch: Anfänger ~1,25 %, Fortgeschrittene ~0,75 %, Erfahrene ~0,4 % des Gewichts pro Monat (Frauen etwa die Hälfte) – und nur mit regelmäßigem Training.")
            bullet("Nimmst du schneller zu, ist der Rest Fett. Beim Abnehmen gehen mit Krafttraining ~10 %, ohne ~25 % der Abnahme von der Magermasse.")
            bullet("Welche Muskeln wachsen, hängt von deinen Sätzen ab. Fett legt sich als Schicht über den ganzen Körper.")
            bullet("Prognose: dein Tempo der letzten Monate (höchstens ±1 % pro Monat) mit gleichem Training.")
            if report.startEstimatedWith != .measured {
                Button {
                    Haptics.tap()
                    showsEditor = true
                } label: {
                    Label("Körperfett eintragen (genauer)", systemImage: "plus")
                }
                .buttonStyle(.secondary)
                .padding(.top, Spacing.xs)
            }
        }
        .card()
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Circle().fill(Theme.accent).frame(width: 5, height: 5)
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Hilfen

    static func intensity(_ month: BodyMonth) -> [Muscle: Double] {
        month.muscleSets.mapValues { MuscleStats.heatIntensity(sets: $0 / 4.35) }
    }

    static func monthTitle(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year().locale(Fmt.locale))
    }

    static func shortMonth(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).locale(Fmt.locale))
    }

    static func signed(_ value: Double, unit: String) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == 0 { return "± 0 \(unit)" }
        return "\(rounded > 0 ? "+" : "−")\(Fmt.number(abs(rounded), digits: 1)) \(unit)"
    }
}

#Preview {
    NavigationStack { BodyProgressView() }
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
