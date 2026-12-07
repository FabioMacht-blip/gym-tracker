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

/// Hervorhebungs-Karte: Mint-Lavendel-Verlauf mit dunkler Schrift (wie in der Vorlage).
/// Inhalte schalten auf das helle Farbschema, damit `Theme`-Texte dunkel werden;
/// Haupt-Buttons darin werden schwarz.
struct HighlightCardModifier: ViewModifier {
    var padding: CGFloat = Spacing.l

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.colorScheme, .light)
            .environment(\.isOnHighlight, true)
            .background(
                RoundedRectangle(cornerRadius: Radius.card + 4, style: .continuous)
                    .fill(Theme.brandGradient)
            )
    }
}

private struct OnHighlightKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// `true` innerhalb von `.highlightCard()`.
    var isOnHighlight: Bool {
        get { self[OnHighlightKey.self] }
        set { self[OnHighlightKey.self] = newValue }
    }
}

extension View {
    func highlightCard(padding: CGFloat = Spacing.l) -> some View {
        modifier(HighlightCardModifier(padding: padding))
    }

    /// Normale oder hervorgehobene Karte (z. B. „heute“).
    @ViewBuilder
    func card(highlighted: Bool, padding: CGFloat = Spacing.l) -> some View {
        if highlighted {
            highlightCard(padding: padding)
        } else {
            card(padding: padding)
        }
    }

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
    @Environment(\.isOnHighlight) private var isOnHighlight

    var body: some View {
        Text(text.uppercased())
            .font(.overline)
            .tracking(0.6)
            // Auf Verlaufs-Karten immer dunkel, farbige Schrift wäre dort schlecht lesbar.
            .foregroundStyle(isOnHighlight ? Theme.onAccent.opacity(0.6) : color)
    }
}
