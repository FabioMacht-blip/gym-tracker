import SwiftUI

/// Standard-Karte: abgerundet, leicht abgehoben, optional mit Glow für aktive Elemente.
struct CardModifier: ViewModifier {
    var padding: CGFloat = Spacing.l
    var glow: Color?

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(glow.map { $0.opacity(0.55) } ?? Theme.stroke, lineWidth: glow == nil ? 1 : 1.5)
            )
            .shadow(color: (glow ?? .clear).opacity(0.28), radius: 20, y: 6)
    }
}

extension View {
    func card(padding: CGFloat = Spacing.l, glow: Color? = nil) -> some View {
        modifier(CardModifier(padding: padding, glow: glow))
    }

    /// Hintergrund für ganze Bildschirme.
    func screenBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }
}

/// Überschrift einer Sektion mit optionaler Aktion rechts.
struct SectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.label)
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, Spacing.xs)
    }
}

/// Kleine Großbuchstaben-Zeile über Titeln (z. B. "HEUTE · PUSH").
struct Overline: View {
    let text: String
    var color: Color = Theme.textSecondary

    var body: some View {
        Text(text.uppercased())
            .font(.overline)
            .tracking(1.2)
            .foregroundStyle(color)
    }
}
