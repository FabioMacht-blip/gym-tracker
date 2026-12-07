import SwiftUI

/// Großer Haupt-Button in Akzentfarbe mit Glow und Druck-Animation.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accentFill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
            .background(
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(tint)
            )
            .shadow(color: tint.opacity(configuration.isPressed ? 0.15 : 0.4), radius: configuration.isPressed ? 6 : 16, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Zweitrangiger Button: Kartenfläche mit farbiger Schrift.
struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
            .background(
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .strokeBorder(tint.opacity(0.25), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Kompakter Chip-Button (z. B. "+250 ml").
struct ChipButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .bold))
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
