import SwiftUI
import UIKit

// MARK: - Farben

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// Farbe, die sich automatisch an Hell- und Dunkelmodus anpasst.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// Zentrale Farbpalette. Farbe nur dort, wo sie etwas bedeutet.
enum Theme {
    // Flächen
    static let background = Color(light: 0xF2F3F6, dark: 0x0B0B0F)
    static let card = Color(light: 0xFFFFFF, dark: 0x16161D)
    static let cardRaised = Color(light: 0xF6F7F9, dark: 0x1F1F29)
    static let stroke = Color(light: 0xE4E6EB, dark: 0x262633)

    // Text
    static let textPrimary = Color(light: 0x0B0B0F, dark: 0xF5F5F7)
    static let textSecondary = Color(light: 0x6A6E7A, dark: 0x9B9BAB)
    static let textTertiary = Color(light: 0xA3A7B2, dark: 0x5E5E6E)

    // Akzente
    /// Neon-Lime: Aktion, Fortschritt, aktive Muskeln. Für Text und Symbole.
    static let accent = Color(light: 0x4F8A00, dark: 0xC6FF3D)
    /// Lime für Flächen (Buttons, Muskeln) – auch im Hellmodus leuchtend.
    static let accentFill = Color(light: 0xA8E61E, dark: 0xC6FF3D)
    /// Text auf Akzent-Flächen.
    static let onAccent = Color(hex: 0x0B0B0F)
    /// Warmes Orange: Streaks und Feuer.
    static let streak = Color(light: 0xF26A1B, dark: 0xFF8A3D)

    // Körperfigur
    static let bodyBase = Color(light: 0xDADDE4, dark: 0x22222B)
    static let muscleIdle = Color(light: 0xC4C8D1, dark: 0x343441)
    static let bodySeam = Color(light: 0xF2F3F6, dark: 0x0B0B0F)

    // Makros – überall identisch
    static let protein = Color(light: 0x3D6BFF, dark: 0x5B82FF)
    static let carbs = Color(light: 0xE5A800, dark: 0xFFD23F)
    static let fat = Color(light: 0xE5468A, dark: 0xFF5FA2)
    static let calories = Color(light: 0xE5482E, dark: 0xFF5A3C)
    static let water = Color(light: 0x0AA5D8, dark: 0x3FD4FF)

    // Erholung
    static let recoveryFresh = accent
    static let recoveryMid = Color(light: 0xE5A800, dark: 0xFFC83D)
    static let recoveryStrained = Color(light: 0xE5333F, dark: 0xFF4D5E)

    // Rekorde
    static let goldGradient = LinearGradient(
        colors: [Color(hex: 0xFFE69A), Color(hex: 0xF7BE45), Color(hex: 0xC98A1B)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let gold = Color(hex: 0xF7BE45)

    static let flameGradient = LinearGradient(
        colors: [Color(hex: 0xFFD45A), Color(hex: 0xFF8A3D), Color(hex: 0xFF4433)],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Abstände & Formen

enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    /// Seitenrand der Bildschirme.
    static let screen: CGFloat = 16
}

enum Radius {
    static let card: CGFloat = 22
    static let button: CGFloat = 18
    static let small: CGFloat = 12
}

enum Metrics {
    /// Mindesthöhe für Tippflächen im Gym (verschwitzte Finger).
    static let minTap: CGFloat = 56
}

// MARK: - Typografie

extension Font {
    /// Große Zahlen: SF Pro Rounded, fett, gleich breite Ziffern.
    static func number(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static let screenTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let cardTitle = Font.system(.title3, design: .rounded, weight: .bold)
    static let sectionTitle = Font.system(.headline, design: .rounded, weight: .semibold)
    static let label = Font.system(.subheadline, design: .default, weight: .medium)
    static let overline = Font.system(.caption2, design: .rounded, weight: .bold)
}
