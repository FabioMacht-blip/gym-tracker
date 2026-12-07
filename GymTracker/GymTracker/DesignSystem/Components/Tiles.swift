import SwiftUI

/// Kennzahl-Kachel: Symbol, Wert, Einheit, Bezeichnung.
struct StatTile: View {
    let icon: String
    let title: String
    let value: String
    var unit: String = ""
    var tint: Color = Theme.accent
    /// Helle Kachel-Fläche (wie die Chips der Vorlage): weiß, `Theme.mint` oder `Theme.lavender`.
    var surface: Color = StatTile.defaultSurface

    static let defaultSurface = Color(light: 0xEDEDF2, dark: 0xF4F4F7)

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.14)))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.number(22))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        // Dunkle Schrift auf der hellen Kachel.
        .environment(\.colorScheme, .light)
        .background(
            RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous)
                .fill(surface)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Muskel-Chip (bis die Körperkarte da ist, auch als Legende genutzt).
struct MuscleChip: View {
    let muscle: Muscle
    var isPrimary = true
    @Environment(\.isOnHighlight) private var isOnHighlight

    var body: some View {
        Text(muscle.title)
            .font(.system(.caption, design: .default, weight: .semibold))
            .foregroundStyle(isPrimary ? Theme.accent : Theme.textSecondary)
            .padding(.horizontal, Spacing.s + 2)
            .padding(.vertical, Spacing.xs + 1)
            .background(Capsule().fill(isOnHighlight ? Theme.onHighlightSurface : (isPrimary ? Theme.accent.opacity(0.14) : Theme.cardRaised)))
    }
}

/// Einfacher Fließ-Umbruch für Chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = Spacing.s

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, width: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            width = max(width, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Leerer Zustand: nie ein leerer Bildschirm ohne Hinweis und nächsten Schritt.
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.m) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.08))
                    .frame(width: 96, height: 96)
                Circle()
                    .strokeBorder(Theme.accent.opacity(0.25), lineWidth: 1)
                    .frame(width: 96, height: 96)
                Image(systemName: icon)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .padding(.bottom, Spacing.s)
            Text(title)
                .font(.cardTitle)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.primary)
                    .padding(.top, Spacing.s)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
        .card()
    }
}
