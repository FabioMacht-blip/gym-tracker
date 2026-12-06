import Foundation

/// Berechnungen für die Körperkarte: Sätze pro Muskel, Heatmap-Intensität, vernachlässigte Muskeln.
enum MuscleStats {
    /// Gewichtete Sätze pro Muskel (primär = 1, sekundär = 0,5) für alle erledigten Sätze der Trainings.
    static func sets(in sessions: [WorkoutSession]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for session in sessions {
            for set in session.completedSets {
                for link in set.exercise?.muscles ?? [] {
                    result[link.muscle, default: 0] += link.role.setWeight
                }
            }
        }
        return result
    }

    /// Sätze pro Muskel in den letzten 7 Tagen bis `now`.
    static func weeklySets(_ sessions: [WorkoutSession], now: Date, calendar: Calendar = .gym) -> [Muscle: Double] {
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        return sets(in: sessions.filter { $0.startDate >= start && $0.startDate <= now })
    }

    /// Heatmap-Farbskala: 0 Sätze = grau, 1–5 = kühl, ab 10 = voll leuchtend.
    static func heatIntensity(sets: Double) -> Double {
        guard sets > 0 else { return 0 }
        return 0.25 + 0.75 * min(sets, 10) / 10
    }

    static func heatmap(_ sets: [Muscle: Double]) -> [Muscle: Double] {
        sets.mapValues(heatIntensity(sets:))
    }

    /// Lebenslange Entwicklung: Level 1–50 aus kumulierten Sätzen (ca. 12 Sätze pro Level, wachsend).
    static func muscleLevel(totalSets: Double) -> Int {
        guard totalSets > 0 else { return 0 }
        return min(50, 1 + Int((totalSets / 12).squareRoot() * 4))
    }

    /// Intensität für die Gesamtansicht (Overall-Map) aus dem Muskel-Level.
    static func overallIntensity(_ sets: [Muscle: Double]) -> [Muscle: Double] {
        sets.mapValues { value in
            let level = muscleLevel(totalSets: value)
            return level == 0 ? 0 : 0.2 + 0.8 * Double(level) / 50
        }
    }

    /// Der am wenigsten trainierte Muskel der Woche (für Hinweise wie „Beinbeuger erst 2 Sätze“).
    static func mostNeglected(_ weekly: [Muscle: Double]) -> (muscle: Muscle, sets: Double)? {
        let candidates: [Muscle] = [.chest, .lats, .frontDelts, .sideDelts, .rearDelts, .biceps, .triceps,
                                    .quads, .hamstrings, .glutes, .calves, .abs]
        return candidates
            .map { (muscle: $0, sets: weekly[$0] ?? 0) }
            .min { $0.sets < $1.sets }
    }
}
