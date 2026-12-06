import Foundation

/// Zeitraum der Körperkarte.
enum BodyMapRange: String, CaseIterable, Identifiable {
    case week, overall

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Woche"
        case .overall: "Gesamt"
        }
    }
}

/// Reine Berechnungen für die Fortschritt-Seite.
struct ProgressViewModel {
    let now: Date
    let sessions: [WorkoutSession]
    var calendar: Calendar = .gym

    struct MuscleRow: Identifiable {
        let muscle: Muscle
        let weeklySets: Double
        let totalSets: Double
        var id: Muscle { muscle }
        var level: Int { MuscleStats.muscleLevel(totalSets: totalSets) }
    }

    private var pastSessions: [WorkoutSession] { sessions.filter { $0.startDate <= now } }

    var sessionsCount: Int { pastSessions.count }
    var totalVolume: Double { pastSessions.reduce(0) { $0 + $1.volume } }

    var weeklySets: [Muscle: Double] { MuscleStats.weeklySets(pastSessions, now: now, calendar: calendar) }
    var totalSets: [Muscle: Double] { MuscleStats.sets(in: pastSessions) }

    func intensity(for range: BodyMapRange) -> [Muscle: Double] {
        switch range {
        case .week: MuscleStats.heatmap(weeklySets)
        case .overall: MuscleStats.overallIntensity(totalSets)
        }
    }

    /// Alle 17 Muskeln, sortiert nach Sätzen im gewählten Zeitraum.
    func rows(for range: BodyMapRange) -> [MuscleRow] {
        let weekly = weeklySets
        let total = totalSets
        return Muscle.allCases
            .map { MuscleRow(muscle: $0, weeklySets: weekly[$0] ?? 0, totalSets: total[$0] ?? 0) }
            .sorted { lhs, rhs in
                let l = range == .week ? lhs.weeklySets : lhs.totalSets
                let r = range == .week ? rhs.weeklySets : rhs.totalSets
                return l == r ? lhs.muscle.title < rhs.muscle.title : l > r
            }
    }

    /// Hinweis auf den am wenigsten trainierten großen Muskel der letzten 7 Tage.
    var neglectedHint: (muscle: Muscle, text: String)? {
        guard !pastSessions.isEmpty, let neglected = MuscleStats.mostNeglected(weeklySets) else { return nil }
        let sets = neglected.sets
        let text: String
        if sets == 0 {
            text = "\(neglected.muscle.title): diese Woche noch kein Satz."
        } else {
            text = "\(neglected.muscle.title): erst \(Fmt.number(sets, digits: sets == sets.rounded() ? 0 : 1)) Sätze in 7 Tagen."
        }
        return (neglected.muscle, text)
    }

    // MARK: Volumen pro Woche

    /// Volumen (kg) pro Kalenderwoche, älteste zuerst; die letzte ist die laufende Woche.
    func weeklyVolumes(weeks: Int = 6) -> [Double] {
        let currentStart = calendar.startOfWeek(for: now)
        return (0..<weeks).reversed().map { offset in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
            return pastSessions
                .filter { $0.startDate >= start && $0.startDate < end }
                .reduce(0) { $0 + $1.volume }
        }
    }

    func weekLabels(weeks: Int = 6) -> [String] {
        let currentStart = calendar.startOfWeek(for: now)
        return (0..<weeks).reversed().map { offset in
            let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart) ?? currentStart
            return "KW\(calendar.component(.weekOfYear, from: start))"
        }
    }
}
