import Foundation

/// Gesamt-Level aus gesammelten XP. Jedes Level braucht etwas mehr XP als das vorige.
enum Leveling {
    static let maxLevel = 50

    /// XP, die insgesamt nötig sind, um `level` zu erreichen (Level 1 = 0 XP).
    static func totalXP(forLevel level: Int) -> Int {
        guard level > 1 else { return 0 }
        // Level 2 bei 150 XP, danach wächst der Abstand pro Level um 50 XP.
        let n = level - 1
        return 150 * n + 25 * n * (n - 1)
    }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        while level < maxLevel && xp >= totalXP(forLevel: level + 1) {
            level += 1
        }
        return level
    }

    /// Fortschritt (0…1) zwischen aktuellem und nächstem Level.
    static func progress(forXP xp: Int) -> Double {
        let level = level(forXP: xp)
        guard level < maxLevel else { return 1 }
        let lower = totalXP(forLevel: level)
        let upper = totalXP(forLevel: level + 1)
        return Double(xp - lower) / Double(upper - lower)
    }

    static func xpToNextLevel(forXP xp: Int) -> Int {
        let level = level(forXP: xp)
        guard level < maxLevel else { return 0 }
        return totalXP(forLevel: level + 1) - xp
    }

    static func title(forLevel level: Int) -> String {
        switch level {
        case ..<5: "Rookie"
        case 5..<10: "Stammgast"
        case 10..<20: "Athlet"
        case 20..<35: "Biest"
        default: "Legende"
        }
    }
}

/// Meilensteine für die Anzahl der Trainings.
enum WorkoutMilestones {
    static let steps = [1, 10, 25, 50, 100, 250, 500]

    static func next(after count: Int) -> Int? {
        steps.first { $0 > count }
    }
}
