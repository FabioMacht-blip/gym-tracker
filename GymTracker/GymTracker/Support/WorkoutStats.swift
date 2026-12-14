import Foundation

// MARK: - Statistik nach dem Training und über alle Trainings (rein, testbar)

/// Besser, schlechter, gleich oder neu – verglichen mit dem letzten Mal.
enum StatTrend: Equatable {
    case up, down, same, new

    /// Unter ±1 % gilt als gleich (Tagesform, Rundung).
    static func of(_ change: Double?) -> StatTrend {
        guard let change else { return .new }
        if change > 0.01 { return .up }
        if change < -0.01 { return .down }
        return .same
    }
}

/// Eine Übung heute gegenüber dem letzten Training mit derselben Übung.
struct ExerciseComparison: Identifiable, Equatable {
    var key: String
    var name: String
    var kind: ExerciseKind
    /// Leistung: 1RM (kg) bzw. beste Wiederholungen/Sekunden.
    var today: Double
    var previous: Double?
    var bestSetText: String
    var volume: Double
    var sets: Int

    var id: String { key }

    var change: Double? {
        guard let previous, previous > 0 else { return nil }
        return today / previous - 1
    }

    var trend: StatTrend { StatTrend.of(change) }

    var valueText: String {
        switch kind {
        case .weighted: "1RM \(Fmt.weight(today)) kg"
        case .bodyweight: "\(Int(today)) Wdh."
        case .timed: "\(Int(today)) s"
        }
    }
}

/// Sätze je Muskelgruppe (für das Kreisdiagramm).
struct MuscleShare: Identifiable, Equatable {
    var group: MuscleGroup
    var sets: Double
    var id: String { group.rawValue }
}

/// Volumen je Übung (für das Balkendiagramm).
struct ExerciseVolume: Identifiable, Equatable {
    var name: String
    var volume: Double
    var sets: Int
    var id: String { name }
}

/// Alles zu einem Training.
struct SessionStats: Equatable {
    var date: Date
    var name: String
    var duration: TimeInterval?
    var volume: Double
    var sets: Int
    var reps: Int
    var heaviestText: String?
    var averageGap: TimeInterval?
    var muscles: [MuscleShare]
    var exerciseVolumes: [ExerciseVolume]
    var comparisons: [ExerciseComparison]

    var previousDate: Date?
    var previousVolume: Double?
    var previousDuration: TimeInterval?
    var previousSets: Int?

    /// Durchschnittliche Veränderung der Übungen, die es beide Male gab.
    var performanceChange: Double? {
        let changes = comparisons.compactMap(\.change)
        guard !changes.isEmpty else { return nil }
        return changes.reduce(0, +) / Double(changes.count)
    }

    var trend: StatTrend { StatTrend.of(performanceChange) }

    var volumeChange: Double? {
        guard let previousVolume, previousVolume > 0 else { return nil }
        return volume / previousVolume - 1
    }

    var improved: Int { comparisons.filter { $0.trend == .up }.count }
    var declined: Int { comparisons.filter { $0.trend == .down }.count }

    /// kg pro Minute (Dichte) – nur mit Dauer.
    var density: Double? {
        guard let duration, duration >= 60, volume > 0 else { return nil }
        return volume / (duration / 60)
    }

    var headline: String {
        switch trend {
        case .up: "Stärker als beim letzten Mal"
        case .down: "Etwas schwächer als beim letzten Mal"
        case .same: "Genauso stark wie beim letzten Mal"
        case .new: "Dein erstes Training dieser Art"
        }
    }

    var message: String {
        let total = comparisons.filter { $0.previous != nil }.count
        switch trend {
        case .up: return "\(improved) von \(total) Übungen besser – genau so wächst Muskel."
        case .down: return "Tagesform, Schlaf und Essen spielen mit. Ein schwächerer Tag gehört dazu – dranbleiben!"
        case .same: return "Konstanz ist die Basis – nächstes Mal ein Satz oder eine Wiederholung mehr."
        case .new: return "Ab dem nächsten Mal siehst du hier, ob du besser geworden bist."
        }
    }
}

/// Ein Training in der Übersicht.
struct SessionPoint: Identifiable, Equatable {
    var date: Date
    var name: String
    var volume: Double
    var duration: TimeInterval?
    var sets: Int
    var change: Double?
    var trend: StatTrend { StatTrend.of(change) }
    var id: Date { date }
}

struct WeekCount: Identifiable, Equatable {
    var weekStart: Date
    var sessions: Int
    var volume: Double
    var id: Date { weekStart }
}

struct WeekdayCount: Identifiable, Equatable {
    /// 1 = Montag … 7 = Sonntag.
    var weekday: Int
    var sessions: Int
    var id: Int { weekday }

    var shortTitle: String { ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][max(0, min(6, weekday - 1))] }
}

/// Übersicht über alle Trainings eines Zeitraums.
struct StatsOverview: Equatable {
    var points: [SessionPoint]
    var muscles: [MuscleShare]
    var weeks: [WeekCount]
    var weekdays: [WeekdayCount]

    var count: Int { points.count }
    var totalVolume: Double { points.reduce(0) { $0 + $1.volume } }
    var totalSets: Int { points.reduce(0) { $0 + $1.sets } }

    var averageDuration: TimeInterval? {
        let durations = points.compactMap(\.duration)
        guard !durations.isEmpty else { return nil }
        return durations.reduce(0, +) / Double(durations.count)
    }

    var compared: [SessionPoint] { points.filter { $0.change != nil } }
    var improved: Int { compared.filter { $0.trend == .up }.count }
    var declined: Int { compared.filter { $0.trend == .down }.count }

    /// Größter Fortschritt gegenüber dem Training davor.
    var best: SessionPoint? { compared.max { ($0.change ?? 0) < ($1.change ?? 0) } }
    /// Größter Rückschritt (nur wenn wirklich schlechter).
    var worst: SessionPoint? {
        compared.filter { $0.trend == .down }.min { ($0.change ?? 0) < ($1.change ?? 0) }
    }
    var biggest: SessionPoint? { points.max { $0.volume < $1.volume } }

    /// Gleitender Durchschnitt des Volumens (letzte 4 Trainings) für die Trendlinie.
    var volumeTrend: [SessionPoint] {
        points.indices.map { index in
            let window = points[max(0, index - 3)...index]
            var point = points[index]
            point.volume = window.reduce(0) { $0 + $1.volume } / Double(window.count)
            return point
        }
    }
}

enum WorkoutStatsEngine {
    /// Muskelgruppe eines Muskels.
    static func group(of muscle: Muscle) -> MuscleGroup? {
        MuscleGroup.allCases.first { $0.muscles.contains(muscle) }
    }

    static func kind(of sets: [SetLog]) -> ExerciseKind {
        if sets.contains(where: \.isTimed) { return .timed }
        return sets.allSatisfy { $0.weightKg <= 0 } ? .bodyweight : .weighted
    }

    /// Leistungswert einer Übung in einem Training.
    static func performance(_ sets: [SetLog], kind: ExerciseKind) -> Double {
        switch kind {
        case .weighted: sets.map(\.e1RM).max() ?? 0
        case .bodyweight, .timed: Double(sets.map(\.reps).max() ?? 0)
        }
    }

    /// Sätze je Muskelgruppe: jeder Satz zählt 1 für seine Hauptmuskeln (bei mehreren Gruppen geteilt).
    static func muscleShares(_ sets: [SetLog]) -> [MuscleShare] {
        var totals: [MuscleGroup: Double] = [:]
        for set in sets {
            var groups: [MuscleGroup] = []
            for muscle in set.primary {
                if let group = group(of: muscle), !groups.contains(group) { groups.append(group) }
            }
            guard !groups.isEmpty else { continue }
            for group in groups { totals[group, default: 0] += 1 / Double(groups.count) }
        }
        return MuscleGroup.allCases.compactMap { group in
            guard let value = totals[group], value > 0 else { return nil }
            return MuscleShare(group: group, sets: value)
        }
        .sorted { $0.sets > $1.sets }
    }

    /// Das letzte Training davor: gleicher Name, sonst das letzte mit gemeinsamen Übungen.
    static func previous(of log: SessionLog, in history: [SessionLog]) -> SessionLog? {
        let earlier = history.filter { $0.date < log.date && !$0.sets.isEmpty }.sorted { $0.date > $1.date }
        if let same = earlier.first(where: { $0.name == log.name }) { return same }
        let keys = Set(log.sets.map(\.key))
        return earlier.first { previous in previous.sets.contains { keys.contains($0.key) } }
    }

    static func stats(for log: SessionLog, history: [SessionLog]) -> SessionStats {
        let earlier = history.filter { $0.date < log.date }.sorted { $0.date > $1.date }
        let last = previous(of: log, in: earlier)

        var order: [String] = []
        var byKey: [String: [SetLog]] = [:]
        for set in log.sets {
            if byKey[set.key] == nil { order.append(set.key) }
            byKey[set.key, default: []].append(set)
        }

        let comparisons: [ExerciseComparison] = order.compactMap { (key: String) -> ExerciseComparison? in
            guard let sets = byKey[key], let first = sets.first else { return nil }
            let exerciseKind = kind(of: sets)
            let today = performance(sets, kind: exerciseKind)
            // Letztes Training mit dieser Übung (nicht nur das gleichnamige).
            let before = earlier.first { session in session.sets.contains { $0.key == key } }
            let previousValue = before.map { session in
                performance(session.sets.filter { $0.key == key }, kind: exerciseKind)
            }
            let best: SetLog? = switch exerciseKind {
            case .weighted: sets.max { $0.e1RM < $1.e1RM }
            case .bodyweight, .timed: sets.max { $0.reps < $1.reps }
            }
            let bestText: String = {
                guard let best else { return "" }
                switch exerciseKind {
                case .weighted: return "\(Fmt.weight(best.weightKg)) kg × \(best.reps)"
                case .bodyweight: return "\(best.reps) Wdh."
                case .timed: return "\(best.reps) s"
                }
            }()
            return ExerciseComparison(
                key: key, name: first.name, kind: exerciseKind, today: today,
                previous: (previousValue ?? 0) > 0 ? previousValue : nil,
                bestSetText: bestText,
                volume: sets.reduce(0) { $0 + $1.volume },
                sets: sets.count
            )
        }

        let heaviest = log.sets.filter { !$0.isTimed && $0.weightKg > 0 }.max { $0.weightKg < $1.weightKg }
        let gaps = log.restTimes
        return SessionStats(
            date: log.date,
            name: log.name,
            duration: log.duration,
            volume: log.sets.reduce(0) { $0 + $1.volume },
            sets: log.sets.count,
            reps: log.sets.filter { !$0.isTimed }.reduce(0) { $0 + $1.reps },
            heaviestText: heaviest.map { "\(Fmt.weight($0.weightKg)) kg · \($0.name)" },
            averageGap: gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count),
            muscles: muscleShares(log.sets),
            exerciseVolumes: comparisons.filter { $0.volume > 0 }.map { ExerciseVolume(name: $0.name, volume: $0.volume, sets: $0.sets) },
            comparisons: comparisons,
            previousDate: last?.date,
            previousVolume: last.map { session in session.sets.reduce(0) { $0 + $1.volume } },
            previousDuration: last?.duration,
            previousSets: last?.sets.count
        )
    }

    /// Übersicht ab `start` (nil = alle). `logs` = alle Trainings (älteste zuerst), damit auch das erste
    /// Training im Zeitraum mit seinem Vorgänger verglichen werden kann.
    static func overview(_ logs: [SessionLog], start: Date?, now: Date, calendar: Calendar = .gym) -> StatsOverview {
        let sorted = logs.sorted { $0.date < $1.date }
        let inRange = sorted.filter { log in log.date <= now && (start.map { log.date >= $0 } ?? true) }

        let points: [SessionPoint] = inRange.map { log in
            let info = stats(for: log, history: sorted)
            return SessionPoint(date: log.date, name: log.name, volume: info.volume, duration: log.duration,
                                sets: info.sets, change: info.performanceChange)
        }

        // Wochen: vom ersten Training (bzw. Start) bis jetzt, auch leere Wochen.
        var weeks: [WeekCount] = []
        if let first = inRange.first?.date {
            let firstWeek = calendar.dateInterval(of: .weekOfYear, for: start ?? first)?.start ?? first
            let lastWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            var cursor = firstWeek
            var guardCount = 0
            while cursor <= lastWeek && guardCount < 600 {
                let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) ?? lastWeek.addingTimeInterval(1)
                let inWeek = inRange.filter { $0.date >= cursor && $0.date < next }
                weeks.append(WeekCount(weekStart: cursor, sessions: inWeek.count,
                                       volume: inWeek.reduce(0) { sum, log in sum + log.sets.reduce(0) { $0 + $1.volume } }))
                cursor = next
                guardCount += 1
            }
        }

        var weekdayTotals = [Int](repeating: 0, count: 7)
        for log in inRange {
            let weekday = calendar.component(.weekday, from: log.date) // 1 = So
            let iso = weekday == 1 ? 7 : weekday - 1
            weekdayTotals[iso - 1] += 1
        }

        return StatsOverview(
            points: points,
            muscles: muscleShares(inRange.flatMap(\.sets)),
            weeks: weeks,
            weekdays: (1...7).map { WeekdayCount(weekday: $0, sessions: weekdayTotals[$0 - 1]) }
        )
    }
}

/// Zeitraum der Statistik-Übersicht.
enum StatsRange: String, CaseIterable, Identifiable {
    case weeks4, months3, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weeks4: "4 W"
        case .months3: "3 M"
        case .year: "1 J"
        case .all: "Alle"
        }
    }

    func start(now: Date, calendar: Calendar = .gym) -> Date? {
        switch self {
        case .weeks4: calendar.date(byAdding: .weekOfYear, value: -4, to: now)
        case .months3: calendar.date(byAdding: .month, value: -3, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }
}
