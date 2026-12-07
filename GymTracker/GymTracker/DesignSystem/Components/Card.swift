import SwiftUI

/// Standard-Karte im Apple-Stil: flache Fläche, keine Umrandung, kein Leuchten.
struct CardModifier: ViewModifier {
    var padding: CGFloat = Spacing.l

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(Theme.card)
            )
    }
}

extension View {
    func card(padding: CGFloat = Spacing.l) -> some View {
        modifier(CardModifier(padding: padding))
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
            .tracking(0.6)
            .foregroundStyle(color)
    }
}
