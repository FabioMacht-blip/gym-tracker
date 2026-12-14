import Foundation

/// Passende Satzpause je Übung (Standard 2 Minuten, vom Nutzer einstellbar).
/// Grundlage: Schwere Grundübungen brauchen 2–5 min für volle Kraft (Schoenfeld 2016, ACSM),
/// Isolationsübungen und hohe Wiederholungen kommen mit 60–90 s aus.
enum RestAdvisor {
    static let baseKey = "restBaseSeconds"
    static let autoKey = "restAutoAdjust"
    static let standard = 120
    static let range = 45...300

    struct Advice: Equatable {
        var seconds: Int
        var reason: String
    }

    static func advice(isCompound: Bool, isTimed: Bool, repMax: Int, isDeload: Bool = false, base: Int = standard) -> Advice {
        var seconds: Int
        var reason: String
        if isTimed {
            seconds = base - 30
            reason = "Halteübung – kurze Pause reicht"
        } else if isCompound && repMax <= 6 {
            seconds = base + 60
            reason = "Schwere Grundübung – volle Erholung für maximale Kraft"
        } else if isCompound {
            seconds = base
            reason = "Grundübung – genug Zeit, damit der nächste Satz gleich stark wird"
        } else if repMax >= 15 {
            seconds = base - 45
            reason = "Leichte Isolationsübung mit vielen Wiederholungen"
        } else {
            seconds = base - 30
            reason = "Isolationsübung – kleiner Muskel, schneller erholt"
        }
        if isDeload {
            seconds -= 30
            reason += " · Deload-Woche"
        }
        return Advice(seconds: clamp(seconds), reason: reason)
    }

    /// Auf 15 s gerundet und in sinnvollen Grenzen.
    static func clamp(_ seconds: Int) -> Int {
        let rounded = Int((Double(seconds) / 15).rounded()) * 15
        return min(range.upperBound, max(range.lowerBound, rounded))
    }

    static func base(_ defaults: UserDefaults = .standard) -> Int {
        let value = defaults.integer(forKey: baseKey)
        return value == 0 ? standard : clamp(value)
    }

    static func isAuto(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: autoKey) == nil ? true : defaults.bool(forKey: autoKey)
    }

    static func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
