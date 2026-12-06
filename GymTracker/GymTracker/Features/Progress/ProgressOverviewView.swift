import Charts
import SwiftData
import SwiftUI

struct ProgressOverviewView: View {
    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @Query(sort: \BodyMeasurement.date) private var measurements: [BodyMeasurement]

    private var totalVolume: Double { sessions.reduce(0) { $0 + $1.volume } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    HStack(spacing: Spacing.s) {
                        StatTile(icon: "flame.fill", title: "Trainings", value: "\(sessions.count)", tint: Theme.streak)
                        StatTile(icon: "scalemass.fill", title: "Gesamtvolumen", value: Fmt.volume(totalVolume), tint: Theme.accent)
                    }

                    weightCard

                    EmptyStateView(
                        icon: "figure.arms.open",
                        title: "Deine Körperkarte",
                        message: "Bald siehst du hier, welche Muskeln du diese Woche und insgesamt trainiert hast – Region für Region."
                    )
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.xxl)
            }
            .screenBackground()
            .navigationTitle("Fortschritt")
        }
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
        }
        .card()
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
