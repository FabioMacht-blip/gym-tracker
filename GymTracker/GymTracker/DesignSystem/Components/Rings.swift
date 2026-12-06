import SwiftUI

/// Fortschrittsring im Stil der Aktivitätsringe. Läuft beim Erscheinen animiert auf seinen Wert;
/// über 100 % wird eine zweite Runde gezeichnet.
struct ProgressRing: View {
    var progress: Double
    var color: Color
    var lineWidth: CGFloat = 14

    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.16), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: min(shown, 1))
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.7), color],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(min(shown, 1), 0.001))
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(shown > 0.02 ? 0.45 : 0), radius: lineWidth * 0.45)

            if shown > 1 {
                Circle()
                    .trim(from: 0, to: min(shown - 1, 1))
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: .black.opacity(0.35), radius: 3)
            }
        }
        .padding(lineWidth / 2)
        .onAppear { animate(to: progress, delay: 0.15) }
        .onChange(of: progress) { _, newValue in animate(to: newValue, delay: 0) }
        .accessibilityElement()
        .accessibilityValue("\(Int(progress * 100)) Prozent")
    }

    private func animate(to value: Double, delay: Double) {
        let target = max(0, min(value, 2))
        if reduceMotion {
            shown = target
        } else {
            withAnimation(.spring(response: 1.1, dampingFraction: 0.85).delay(delay)) {
                shown = target
            }
        }
    }
}

/// Ein Eintrag in einem Ring-Stapel.
struct RingValue: Identifiable {
    let id = UUID()
    let title: String
    let current: Double
    let goal: Double
    let unit: String
    let color: Color
    var digits: Int = 0

    var progress: Double { goal > 0 ? current / goal : 0 }
}

/// Drei konzentrische Ringe (Kalorien, Protein, Wasser) mit Legende.
struct RingStack: View {
    let values: [RingValue]
    var size: CGFloat = 132
    var lineWidth: CGFloat = 13

    var body: some View {
        HStack(spacing: Spacing.xl) {
            ZStack {
                ForEach(Array(values.enumerated()), id: \.element.id) { index, value in
                    ProgressRing(progress: value.progress, color: value.color, lineWidth: lineWidth)
                        .frame(width: size - CGFloat(index) * (lineWidth * 2 + 4),
                               height: size - CGFloat(index) * (lineWidth * 2 + 4))
                }
            }
            .frame(width: size, height: size)

            VStack(alignment: .leading, spacing: Spacing.m) {
                ForEach(values) { value in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(value.title)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            AnimatedNumber(value: value.current, digits: value.digits, font: .number(20))
                                .foregroundStyle(value.color)
                            Text("/ \(Fmt.number(value.goal)) \(value.unit)")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// Linearer Fortschrittsbalken (z. B. für Makros).
struct ProgressBar: View {
    var progress: Double
    var color: Color
    var height: CGFloat = 8

    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.16))
                Capsule()
                    .fill(color)
                    .frame(width: max(height, geo.size.width * min(shown, 1)))
                    .opacity(shown > 0 ? 1 : 0)
                    .shadow(color: color.opacity(0.4), radius: 4)
            }
        }
        .frame(height: height)
        .onAppear { animate(to: progress) }
        .onChange(of: progress) { _, newValue in animate(to: newValue) }
    }

    private func animate(to value: Double) {
        if reduceMotion {
            shown = value
        } else {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.1)) { shown = value }
        }
    }
}

/// Makro-Zeile: Name, Wert / Ziel, Balken.
struct MacroBar: View {
    let title: String
    let current: Double
    let goal: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title)
                    .font(.label)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(Fmt.number(current)) / \(Fmt.number(goal)) g")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            ProgressBar(progress: goal > 0 ? current / goal : 0, color: color)
        }
    }
}
