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
    static let card = Color(light: 0xFFFFFF, dark: 0x1A1A1E)
    static let cardRaised = Color(light: 0xF2F2F7, dark: 0x2A2A30)
    /// Kachel hinter Illustrationen (immer dunkel, damit die Bilder in Hell und Dunkel gleich wirken).
    static let illustrationTile = Color(light: 0x1C1C22, dark: 0x2A2A30)
    static let stroke = Color(light: 0xE5E5EA, dark: 0x34343A)

    /// Fläche für Zeilen/Chips innerhalb von Verlaufs-Karten.
    static let onHighlightSurface = Color.white.opacity(0.55)

    // Text
    static let textPrimary = Color(light: 0x000000, dark: 0xFFFFFF)
    static let textSecondary = Color(light: 0x6C6C70, dark: 0x98989F)
    static let textTertiary = Color(light: 0xAEAEB2, dark: 0x636366)

    // Marke: Mint → Lavendel (v1.0, nach Vorlage des Nutzers)
    /// Mint, hell und pastellig. Flächen, Verläufe, Muskeln.
    static let mint = Color(hex: 0x9EF0DA)
    /// Lavendel, zweite Verlaufsfarbe.
    static let lavender = Color(hex: 0xC6C2F8)
    /// Markenverlauf für Hervorhebungs-Karten, Tab-Leiste und Haupt-Buttons.
    static let brandGradient = LinearGradient(
        colors: [Color(hex: 0x9EF0DA), Color(hex: 0xB4DCEB), Color(hex: 0xC6C2F8)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    /// Gleicher Verlauf, waagrecht (Tab-Leiste, Buttons).
    static let brandGradientHorizontal = LinearGradient(
        colors: [Color(hex: 0x9EF0DA), Color(hex: 0xC6C2F8)],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Akzente
    /// Mint für Text und Symbole (im Hellmodus dunkles Petrol, damit es lesbar bleibt).
    static let accent = Color(light: 0x0F7F6C, dark: 0x9EF0DA)
    /// Mint für Flächen (Häkchen, Balken, Muskeln).
    static let accentFill = Color(light: 0x5FD8BC, dark: 0x9EF0DA)
    /// Lavendel für Text/Symbole (zweite Akzentfarbe).
    static let accent2 = Color(light: 0x5B54C9, dark: 0xC6C2F8)
    /// Text auf Mint-, Lavendel- und Verlaufsflächen.
    static let onAccent = Color(hex: 0x0B0B0F)
    /// Haupt-Buttons auf normalen Flächen: Markenverlauf mit schwarzer Schrift.
    /// Auf Verlaufs-Karten: schwarze Kapsel mit weißer Schrift (wie „Start Now“).
    static let primaryFill = Color(hex: 0x0B0B0F)
    /// Text auf `primaryFill`.
    static let onPrimary = Color(hex: 0xFFFFFF)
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
    /// Pausen-Bildschirm zwischen Sätzen (Türkis, Wunsch des Nutzers) – darauf dunkle Schrift (`onAccent`).
    static let rest = Color(light: 0x2CCBBB, dark: 0x40DCCB)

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

    // Texte in SF Pro, nur Zahlen gerundet.
    // Überschriften fett und kursiv (sportlich, wie in der Vorlage).
    static let screenTitle = Font.system(.largeTitle, design: .default, weight: .heavy).italic()
    static let cardTitle = Font.system(.title3, design: .default, weight: .heavy).italic()
    static let sectionTitle = Font.system(.title3, design: .default, weight: .heavy).italic()
    /// Große Überschrift in Hervorhebungs-Karten.
    static let heroTitle = Font.system(size: 32, weight: .black).italic()
    static let label = Font.system(.subheadline, design: .default, weight: .medium)
    static let overline = Font.system(.caption, design: .default, weight: .semibold)
}
