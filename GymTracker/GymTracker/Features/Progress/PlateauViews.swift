import SwiftUI

/// Hinweis-Karte auf der Übungsseite: was los ist und was hilft.
struct PlateauCard: View {
    let insight: PlateauInsight
    var showsName = true

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                Image(systemName: insight.kind == .declining ? "arrow.down.right.circle.fill" : "pause.circle.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(insight.kind == .declining ? Theme.recoveryStrained : Theme.recoveryMid)
                Text(showsName ? insight.title : headline)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Spacing.s) {
                ForEach(Array(insight.advice.enumerated()), id: \.offset) { index, tip in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                        Text("\(index + 1)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(Theme.onAccent)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Theme.accentFill))
                        Text(tip)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .card()
    }

    private var headline: String {
        insight.kind == .declining ? "Leistung sinkt" : "Seit \(insight.sessionsSinceBest) Trainings kein Fortschritt"
    }

    private var summary: String {
        let best = insight.history.format(insight.best, metric: insight.history.mainMetric)
        let recent = insight.history.format(insight.recent, metric: insight.history.mainMetric)
        let label = insight.history.mainMetric == .e1RM ? "Geschätztes Maximum" : "Bestwert"
        return "\(label): \(best), zuletzt im Schnitt \(recent). Das ist normal – mit einer kleinen Änderung geht es meist weiter:"
    }
}

/// Kompakte Zeile für die Fortschritt-Seite.
struct PlateauRow: View {
    let insight: PlateauInsight

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: insight.kind == .declining ? "arrow.down.right" : "pause.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 32, height: 32)
                .background(Circle().fill(insight.kind == .declining ? Theme.recoveryStrained : Theme.recoveryMid))
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.history.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(insight.shortAdvice)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.vertical, Spacing.xs)
        .contentShape(Rectangle())
    }
}
