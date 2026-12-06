import SwiftUI

/// Zahl, die beim Erscheinen von 0 hochzählt und bei Änderungen rollt.
struct AnimatedNumber: View {
    var value: Double
    var digits: Int = 0
    var font: Font = .number(28)

    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(Fmt.number(shown, digits: digits))
            .font(font)
            .contentTransition(.numericText(value: shown))
            .onAppear { update(to: value) }
            .onChange(of: value) { _, newValue in update(to: newValue) }
    }

    private func update(to newValue: Double) {
        if reduceMotion {
            shown = newValue
        } else {
            withAnimation(.snappy(duration: 0.8)) { shown = newValue }
        }
    }
}

/// Streak-Flamme: flackert leicht und wächst mit der Streak-Länge.
struct StreakFlame: View {
    var count: Int
    var size: CGFloat = 22
    var showsCount = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var scale: CGFloat { 1 + min(CGFloat(count), 24) / 48 }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            flame
            if showsCount {
                Text("\(count)")
                    .font(.number(size * 0.9))
                    .foregroundStyle(count > 0 ? Theme.streak : Theme.textTertiary)
                    .contentTransition(.numericText(value: Double(count)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Streak: \(count)")
    }

    @ViewBuilder
    private var flame: some View {
        let icon = Image(systemName: "flame.fill")
            .font(.system(size: size * scale, weight: .bold))
            .foregroundStyle(count > 0 ? AnyShapeStyle(Theme.flameGradient) : AnyShapeStyle(Theme.textTertiary))

        if count > 0 && !reduceMotion {
            icon.phaseAnimator([1.0, 1.06, 0.97, 1.03]) { content, phase in
                content
                    .scaleEffect(x: 2 - phase, y: phase, anchor: .bottom)
                    .shadow(color: Theme.streak.opacity(0.55), radius: 8 * phase)
            } animation: { _ in
                .easeInOut(duration: 0.45)
            }
        } else {
            icon
        }
    }
}

/// Level-Abzeichen mit Titel (Rookie → Legende) und Fortschritt zum nächsten Level.
struct LevelBadge: View {
    var level: Int
    var progress: Double
    var compact = false

    var body: some View {
        HStack(spacing: Spacing.s) {
            ZStack {
                Circle()
                    .stroke(Theme.accent.opacity(0.18), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(level)")
                    .font(.number(compact ? 13 : 15))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(width: compact ? 30 : 36, height: compact ? 30 : 36)

            if !compact {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Level \(level)")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                    Text(Leveling.title(forLevel: level))
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level), \(Leveling.title(forLevel: level))")
    }
}

/// Status eines Tages in der Wochenleiste.
enum DayState {
    case done, planned, rest, missed
}

struct WeekDay: Identifiable {
    let id = UUID()
    let date: Date
    let state: DayState
    let isToday: Bool
}

/// 7 Punkte Mo–So: erledigt (gefüllt), geplant (Ring), Ruhetag (gedimmt).
struct WeekStrip: View {
    let days: [WeekDay]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                VStack(spacing: Spacing.s) {
                    Text(Weekday.shortNames[index])
                        .font(.caption)
                        .foregroundStyle(day.isToday ? Theme.textPrimary : Theme.textSecondary)
                    dot(for: day)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func dot(for day: WeekDay) -> some View {
        ZStack {
            switch day.state {
            case .done:
                Circle().fill(Theme.accentFill)
                    .shadow(color: Theme.accentFill.opacity(0.5), radius: 6)
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
            case .planned:
                Circle().strokeBorder(Theme.accent.opacity(0.7), lineWidth: 2)
            case .missed:
                Circle().strokeBorder(Theme.textTertiary, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            case .rest:
                Circle().fill(Theme.cardRaised)
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(width: 32, height: 32)
        .overlay(alignment: .bottom) {
            if day.isToday {
                Circle().fill(Theme.textPrimary).frame(width: 4, height: 4).offset(y: 8)
            }
        }
    }
}

/// Goldene Karte für neue persönliche Rekorde.
struct RecordCard: View {
    let exercise: String
    let oldValue: String
    let newValue: String

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Theme.goldGradient)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Theme.gold.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Overline(text: "Neuer Rekord!", color: Theme.gold)
                Text(exercise)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                HStack(spacing: Spacing.xs) {
                    Text(oldValue)
                        .strikethrough()
                        .foregroundStyle(Theme.textSecondary)
                    Image(systemName: "arrow.right")
                        .font(.caption.bold())
                        .foregroundStyle(Theme.textSecondary)
                    Text(newValue)
                        .foregroundStyle(Theme.gold)
                        .bold()
                }
                .font(.number(15, weight: .semibold))
            }
            Spacer(minLength: 0)
        }
        .card(glow: Theme.gold)
    }
}
