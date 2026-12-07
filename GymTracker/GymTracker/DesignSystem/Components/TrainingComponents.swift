import SwiftUI

/// Rundes Vorschaubild einer Muskelgruppe mit leuchtender Figur („Fokus“-Auswahl).
struct MuscleGroupCircle: View {
    let group: MuscleGroup
    var isSelected = false
    var size: CGFloat = 68

    var body: some View {
        VStack(spacing: Spacing.xs + 2) {
            BodyThumbnail(primary: group.muscles, side: group.displaySide)
                .padding(.top, size * 0.08)
                .frame(width: size, height: size)
                .background(Circle().fill(Theme.cardRaised))
                .clipShape(Circle())
                .overlay(
                    Circle().strokeBorder(isSelected ? Theme.accentFill : Theme.stroke, lineWidth: isSelected ? 2.5 : 1)
                )
            Text(group.title)
                .font(.system(.caption, design: .default, weight: .semibold))
                .foregroundStyle(isSelected ? Theme.accent : Theme.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Übungszeile mit Muskel-Vorschaubild, Name und Sätzen × Wiederholungen.
struct ExerciseRow: View {
    let name: String
    let primary: [Muscle]
    var secondary: [Muscle] = []
    var detail: String
    var trailing: String?
    var thumbnailSize: CGFloat = 52
    @Environment(\.isOnHighlight) private var isOnHighlight

    var body: some View {
        HStack(spacing: Spacing.m) {
            BodyThumbnail(primary: primary, secondary: secondary)
                .padding(.vertical, 4)
                .frame(width: thumbnailSize, height: thumbnailSize)
                .background(
                    RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(isOnHighlight ? Theme.onHighlightSurface : Theme.cardRaised)
                )
                .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(.subheadline, design: .default, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.s)
            if let trailing {
                Text(trailing)
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension ExerciseRow {
    init(planned: PlannedExercise) {
        let exercise = planned.exercise
        self.init(
            name: exercise?.name ?? "Übung",
            primary: exercise?.primaryMuscles ?? [],
            secondary: exercise?.secondaryMuscles ?? [],
            detail: (exercise?.primaryMuscles ?? []).map(\.title).joined(separator: ", "),
            trailing: "\(planned.targetSets) × \(planned.repRangeText)"
        )
    }
}

/// Große Kennzahl mit kleinem Balkendiagramm (z. B. Trainings pro Woche).
struct BigStatBars: View {
    let overline: String
    let value: String
    let caption: String
    /// Werte von alt nach neu; der letzte Balken wird hervorgehoben.
    let bars: [Double]
    var barLabels: [String] = []
    var tint: Color = Theme.accentFill

    var body: some View {
        HStack(alignment: .bottom, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Overline(text: overline)
                Text(value)
                    .font(.number(56, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(caption)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            MiniBars(values: bars, labels: barLabels, tint: tint)
                .frame(width: 150, height: 96)
        }
        .accessibilityElement(children: .combine)
    }
}

struct MiniBars: View {
    let values: [Double]
    var labels: [String] = []
    var tint: Color = Theme.accentFill

    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isOnHighlight) private var isOnHighlight

    private var highlightBar: Color { isOnHighlight ? Theme.primaryFill : tint }
    private var idleBar: Color { isOnHighlight ? Color.white.opacity(0.55) : Theme.muscleIdle }

    var body: some View {
        let maxValue = max(values.max() ?? 1, 1)
        VStack(spacing: Spacing.xs) {
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(values.indices, id: \.self) { index in
                    let isLast = index == values.count - 1
                    let fraction = values[index] / maxValue
                    GeometryReader { geo in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isLast ? highlightBar : idleBar)
                                .frame(height: max(4, geo.size.height * (appeared ? fraction : 0)))
                        }
                    }
                }
            }
            if !labels.isEmpty {
                HStack(spacing: 5) {
                    ForEach(labels.indices, id: \.self) { index in
                        Text(labels[index])
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(index == labels.count - 1 ? (isOnHighlight ? Theme.onAccent : Theme.accent) : (isOnHighlight ? Theme.onAccent.opacity(0.5) : Theme.textTertiary))
                            .frame(maxWidth: .infinity)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
        }
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) { appeared = true }
            }
        }
    }
}

/// Runder Avatar mit Initiale.
struct AvatarView: View {
    let name: String
    var size: CGFloat = 48

    private var initial: String {
        name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
    }

    var body: some View {
        Text(initial)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(Theme.onAccent)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.brandGradient))
            .overlay(Circle().strokeBorder(Theme.background, lineWidth: 2))
            .overlay(Circle().strokeBorder(Theme.mint.opacity(0.6), lineWidth: 1.5).padding(-3))
    }
}

#Preview {
    VStack(spacing: 20) {
        HStack {
            ForEach(MuscleGroup.allCases.prefix(4)) { group in
                MuscleGroupCircle(group: group, isSelected: group == .chest)
            }
        }
        ExerciseRow(name: "Bankdrücken", primary: [.chest], secondary: [.frontDelts, .triceps], detail: "Brust", trailing: "4 × 6–8")
        BigStatBars(overline: "Trainings im Dezember", value: "9", caption: "Ø 3,5 pro Woche", bars: [2, 3, 4, 3, 4, 2], barLabels: ["45", "46", "47", "48", "49", "50"])
        AvatarView(name: "Alex")
    }
    .padding()
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
