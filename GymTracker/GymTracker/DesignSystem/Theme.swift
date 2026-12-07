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
    static let background = Color(light: 0xF2F2F7, dark: 0x000000)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let cardRaised = Color(light: 0xF2F2F7, dark: 0x2C2C2E)
    static let stroke = Color(light: 0xE5E5EA, dark: 0x38383A)

    // Text
    static let textPrimary = Color(light: 0x000000, dark: 0xFFFFFF)
    static let textSecondary = Color(light: 0x6C6C70, dark: 0x98989F)
    static let textTertiary = Color(light: 0xAEAEB2, dark: 0x636366)

    // Akzente
    /// Grün (gedämpftes Lime, kein Neon): Fortschritt, erledigt, aktive Muskeln. Für Text und Symbole.
    /// Sparsam einsetzen – Hauptaktionen sind schwarz/weiß (`primaryFill`).
    static let accent = Color(light: 0x3E7A0E, dark: 0xB4E05A)
    /// Grün für Flächen (Häkchen, Balken, Muskeln).
    static let accentFill = Color(light: 0x8DC63F, dark: 0xB4E05A)
    /// Text auf Akzent-Flächen.
    static let onAccent = Color(hex: 0x0B0B0F)
    /// Haupt-Buttons wie bei Nike/Apple: weiß im Dunkel-, schwarz im Hellmodus.
    static let primaryFill = Color(light: 0x000000, dark: 0xFFFFFF)
    /// Text auf `primaryFill`.
    static let onPrimary = Color(light: 0xFFFFFF, dark: 0x000000)
    /// Warmes Orange: Streaks und Feuer.
    static let streak = Color(light: 0xF26A1B, dark: 0xFF8A3D)

    // Körperfigur
    static let bodyBase = Color(light: 0xDCDCE1, dark: 0x2C2C2E)
    static let muscleIdle = Color(light: 0xC7C7CC, dark: 0x3A3A3C)
    static let bodySeam = Color(light: 0xF2F2F7, dark: 0x1C1C1E)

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
    static let card: CGFloat = 20
    static let button: CGFloat = 16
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

    // Texte in SF Pro (wie Apple/Nike), nur Zahlen gerundet.
    static let screenTitle = Font.system(.largeTitle, design: .default, weight: .heavy)
    static let cardTitle = Font.system(.title3, design: .default, weight: .bold)
    static let sectionTitle = Font.system(.title3, design: .default, weight: .bold)
    static let label = Font.system(.subheadline, design: .default, weight: .medium)
    static let overline = Font.system(.caption, design: .default, weight: .semibold)
}
