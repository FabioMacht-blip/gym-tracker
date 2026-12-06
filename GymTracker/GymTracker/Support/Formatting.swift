import Foundation

/// Einheitliche deutsche Zahlenformate (Komma als Dezimaltrennzeichen).
enum Fmt {
    static let locale = Locale(identifier: "de_DE")

    static func number(_ value: Double, digits: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }

    /// Gewicht: ganze Zahlen ohne Nachkommastelle, sonst eine (62,5).
    static func weight(_ kg: Double) -> String {
        let rounded = (kg * 10).rounded() / 10
        let digits = rounded == rounded.rounded() ? 0 : 1
        return number(rounded, digits: digits)
    }

    static func liters(fromMilliliters ml: Int) -> String {
        number(Double(ml) / 1000, digits: 1)
    }

    /// Volumen in kg, ab 10 000 kg als Tonnen.
    static func volume(_ kg: Double) -> String {
        kg >= 10_000 ? "\(number(kg / 1000, digits: 1)) t" : "\(number(kg)) kg"
    }

    static func minutes(_ interval: TimeInterval) -> String {
        "\(Int((interval / 60).rounded())) min"
    }

    static func dayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).locale(locale))
    }

    static func weekdayDayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
    }
}
