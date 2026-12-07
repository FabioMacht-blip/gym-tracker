import SwiftUI

/// Großer Haupt-Button wie bei Nike/Apple: weiß auf Schwarz (Hellmodus umgekehrt), ohne Leuchten.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.primaryFill
    var foreground: Color = Theme.onPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .default, weight: .bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
            .background(
                Capsule(style: .continuous)
                    .fill(fill)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Zweitrangiger Button: graue Fläche mit normaler Schrift (wie „Bearbeiten“ bei Apple).
struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .default, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.cardRaised)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Kompakter Chip-Button (z. B. "+250 ml").
struct ChipButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .default, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 40)
            .background(Capsule().fill(tint.opacity(configuration.isPressed ? 0.25 : 0.14)))
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static func chip(_ tint: Color = Theme.accent) -> ChipButtonStyle { ChipButtonStyle(tint: tint) }
}

/// Typgelöschter Button-Stil, um zwischen Stilen umzuschalten (z. B. „heute“ = primär).
struct AnyButtonStyle: ButtonStyle {
    private let makeBodyClosure: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        makeBodyClosure = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyClosure(configuration)
    }
}
