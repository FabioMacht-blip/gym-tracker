import Foundation
import SwiftData

// MARK: - Trainings-Protokoll (unabhängig von SwiftData, testbar)

/// Ein erledigter Satz einer Übung.
struct SetLog: Equatable {
    var key: String
    var name: String
    var weightKg: Double
    var reps: Int
    var isTimed: Bool = false
    var primary: [Muscle] = []
    var secondary: [Muscle] = []

    var e1RM: Double { OneRepMax.estimate(weightKg: weightKg, reps: reps) }
    var volume: Double { isTimed ? 0 : weightKg * Double(reps) }
}

/// Ein abgeschlossenes Training mit seinen erledigten Sätzen (in Reihenfolge).
struct SessionLog: Equatable {
    var date: Date
    var name: String
    var sets: [SetLog]
    /// Training aus einer Deload-Woche (zählt nicht für Stillstand).
    var isDeload: Bool = false
    /// Dauer des Trainings (Start bis Ende), falls bekannt.
    var duration: TimeInterval? = nil
    /// Abstände zwischen zwei abgehakten Sätzen (Pause + Satz), nur plausible Werte.
    var restTimes: [TimeInterval] = []

    /// Gewichtete Sätze pro Muskel (primär 1, sekundär 0,5).
    var muscleSets: [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for set in sets {
            for muscle in set.primary { result[muscle, default: 0] += 1 }
            for muscle in set.secondary { result[muscle, default: 0] += 0.5 }
        }
        return result
    }
}

extension SessionLog {
    /// Muskeln je Übung nur einmal auslesen (SwiftData-Beziehungen sind teuer bei tausenden Sätzen).
    final class ExerciseCache {
        private var info: [PersistentIdentifier: (primary: [Muscle], secondary: [Muscle])] = [:]

        func muscles(of exercise: Exercise) -> (primary: [Muscle], secondary: [Muscle]) {
            if let cached = info[exercise.persistentModelID] { return cached }
            let value = (primary: exercise.primaryMuscles, secondary: exercise.secondaryMuscles)
            info[exercise.persistentModelID] = value
            return value
        }
    }

    init(_ session: WorkoutSession, cache: ExerciseCache = ExerciseCache()) {
        let done = session.completedSets.sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
        self.init(
            date: session.startDate,
            name: session.planDayName,
            sets: done.compactMap { set in
                guard let exercise = set.exercise else { return nil }
                let muscles = cache.muscles(of: exercise)
                return SetLog(
                    key: exercise.key,
                    name: exercise.name,
                    weightKg: set.weightKg,
                    reps: set.reps,
                    isTimed: exercise.isTimed,
                    primary: muscles.primary,
                    secondary: muscles.secondary
                )
            },
            isDeload: session.isDeload,
            duration: session.duration,
            restTimes: Self.gaps(done.compactMap(\.completedAt))
        )
    }

    /// Abstände zwischen abgehakten Sätzen: 15 s bis 10 min (länger = Unterbrechung, kürzer = nachgetragen).
    static func gaps(_ times: [Date]) -> [TimeInterval] {
        let sorted = times.sorted()
        guard sorted.count > 1 else { return [] }
        return zip(sorted, sorted.dropFirst())
            .map { pair in pair.1.timeIntervalSince(pair.0) }
            .filter { gap in gap >= 15 && gap <= 600 }
    }

    /// Nur abgeschlossene Trainings bis `now`, älteste zuerst.
    static func logs(from sessions: [WorkoutSession], now: Date) -> [SessionLog] {
        let cache = ExerciseCache()
        return sessions
            .filter { $0.endDate != nil && $0.startDate <= now }
            .sorted { $0.startDate < $1.startDate }
            .map { SessionLog($0, cache: cache) }
    }
}

enum OneRepMax {
    /// Epley-Formel; bei 1 Wiederholung das Gewicht selbst.
    static func estimate(weightKg: Double, reps: Int) -> Double {
        guard reps > 0, weightKg > 0 else { return 0 }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }
}

// MARK: - Zeiträume

enum HistoryRange: String, CaseIterable, Identifiable {
    case months3, months6, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .months3: "3 M"
        case .months6: "6 M"
        case .year: "1 J"
        case .all: "Alle"
        }
    }

    func start(now: Date, calendar: Calendar = .gym) -> Date? {
        switch self {
        case .months3: calendar.date(byAdding: .month, value: -3, to: now)
        case .months6: calendar.date(byAdding: .month, value: -6, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: nil
        }
    }
}

// MARK: - Übungsverlauf

enum ExerciseKind: Equatable {
    case weighted, bodyweight, timed
}

/// Was im Diagramm einer Übung gezeigt wird.
enum ExerciseMetric: String, CaseIterable, Identifiable {
    case e1RM, topWeight, volume, reps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .e1RM: "1RM"
        case .topWeight: "Gewicht"
        case .volume: "Volumen"
        case .reps: "Wdh."
        }
    }

    var explanation: String {
        switch self {
        case .e1RM: "Geschätztes Maximum für 1 Wiederholung (Epley) – vergleicht schwere und leichte Sätze fair."
        case .topWeight: "Schwerster Satz pro Training."
        case .volume: "Gewicht × Wiederholungen aller Sätze pro Training."
        case .reps: "Meiste Wiederholungen in einem Satz."
        }
    }

    static func available(for kind: ExerciseKind) -> [ExerciseMetric] {
        switch kind {
        case .weighted: [.e1RM, .topWeight, .volume, .reps]
        case .bodyweight, .timed: [.reps]
        }
    }
}

/// Eine Übung an einem Trainingstag.
struct ExerciseDay: Identifiable, Equatable {
    var date: Date
    var sessionName: String
    var sets: [SetLog]
    /// Neuer Bestwert (Hauptkennzahl) gegenüber allen früheren Tagen.
    var isRecord: Bool = false
    /// Aus einer Deload-Woche.
    var isDeload: Bool = false

    var id: Date { date }
    var topWeight: Double { sets.map(\.weightKg).max() ?? 0 }
    var bestE1RM: Double { sets.map(\.e1RM).max() ?? 0 }
    var volume: Double { sets.reduce(0) { $0 + $1.volume } }
    var maxReps: Int { sets.map(\.reps).max() ?? 0 }

    /// Bester Satz: höchstes 1RM, bei Gleichstand der schwerere.
    var bestSet: SetLog? {
        sets.max { lhs, rhs in
            lhs.e1RM == rhs.e1RM ? lhs.weightKg < rhs.weightKg : lhs.e1RM < rhs.e1RM
        }
    }

    func value(_ metric: ExerciseMetric) -> Double {
        switch metric {
        case .e1RM: bestE1RM
        case .topWeight: topWeight
        case .volume: volume
        case .reps: Double(maxReps)
        }
    }
}

struct ExerciseHistory: Identifiable, Equatable {
    var key: String
    var name: String
    var kind: ExerciseKind
    var primary: [Muscle]
    var secondary: [Muscle]
    /// Älteste zuerst.
    var days: [ExerciseDay]

    var id: String { key }
    var mainMetric: ExerciseMetric { kind == .weighted ? .e1RM : .reps }
    var lastDate: Date? { days.last?.date }
    var totalSets: Int { days.reduce(0) { $0 + $1.sets.count } }

    var heaviestDay: ExerciseDay? { best(by: .topWeight) }
    var bestE1RMDay: ExerciseDay? { best(by: .e1RM) }
    var mostRepsDay: ExerciseDay? { best(by: .reps) }
    var bestVolumeDay: ExerciseDay? { best(by: .volume) }
    var recordDays: [ExerciseDay] { days.filter(\.isRecord) }

    /// Frühester Tag mit dem höchsten Wert.
    func best(by metric: ExerciseMetric) -> ExerciseDay? {
        days.reduce(nil as ExerciseDay?) { current, day in
            guard let current else { return day }
            return day.value(metric) > current.value(metric) ? day : current
        }
    }

    func days(in range: HistoryRange, now: Date) -> [ExerciseDay] {
        guard let start = range.start(now: now) else { return days }
        return days.filter { $0.date >= start }
    }

    /// Veränderung der Hauptkennzahl: Bestwert der letzten 4 Wochen gegenüber den ersten 4 Wochen.
    /// Erst ab 2 Wochen Abstand sinnvoll.
    var change: Double? {
        guard let first = days.first?.date, let last = days.last?.date,
              last.timeIntervalSince(first) >= 14 * 86_400 else { return nil }
        let window: TimeInterval = 28 * 86_400
        let metric = mainMetric
        let early = days.filter { $0.date.timeIntervalSince(first) < window }.map { $0.value(metric) }.max() ?? 0
        let recent = days.filter { last.timeIntervalSince($0.date) < window }.map { $0.value(metric) }.max() ?? 0
        return recent - early
    }

    /// Kurzer Text zum besten Satz, z. B. „82,5 kg × 6“ oder „12 Wdh.“.
    var bestText: String {
        switch kind {
        case .weighted:
            guard let set = bestE1RMDay?.bestSet else { return "–" }
            return "\(Fmt.weight(set.weightKg)) kg × \(set.reps)"
        case .bodyweight:
            return "\(mostRepsDay?.maxReps ?? 0) Wdh."
        case .timed:
            return "\(mostRepsDay?.maxReps ?? 0) s"
        }
    }

    func format(_ value: Double, metric: ExerciseMetric) -> String {
        switch metric {
        case .e1RM, .topWeight: "\(Fmt.weight(value)) kg"
        case .volume: Fmt.volume(value)
        case .reps: kind == .timed ? "\(Int(value)) s" : "\(Int(value)) Wdh."
        }
    }
}

enum ExerciseHistoryEngine {
    /// Verlauf aller trainierten Übungen, zuletzt trainierte zuerst.
    static func histories(_ logs: [SessionLog]) -> [ExerciseHistory] {
        var order: [String] = []
        var byKey: [String: ExerciseHistory] = [:]
        for log in logs.sorted(by: { $0.date < $1.date }) {
            var setsByKey: [String: [SetLog]] = [:]
            var keysInSession: [String] = []
            for set in log.sets {
                if setsByKey[set.key] == nil { keysInSession.append(set.key) }
                setsByKey[set.key, default: []].append(set)
            }
            for key in keysInSession {
                guard let sets = setsByKey[key], let first = sets.first else { continue }
                if byKey[key] == nil {
                    order.append(key)
                    byKey[key] = ExerciseHistory(
                        key: key, name: first.name, kind: .weighted,
                        primary: first.primary, secondary: first.secondary, days: []
                    )
                }
                byKey[key]?.days.append(ExerciseDay(date: log.date, sessionName: log.name, sets: sets, isDeload: log.isDeload))
            }
        }
        return order.compactMap { key in
            guard var history = byKey[key] else { return nil }
            let allSets = history.days.flatMap(\.sets)
            if allSets.contains(where: \.isTimed) {
                history.kind = .timed
            } else if allSets.allSatisfy({ $0.weightKg <= 0 }) {
                history.kind = .bodyweight
            }
            markRecords(&history)
            return history
        }
        .sorted { ($0.lastDate ?? .distantPast) > ($1.lastDate ?? .distantPast) }
    }

    static func history(for key: String, logs: [SessionLog]) -> ExerciseHistory? {
        histories(logs.map { log in
            SessionLog(date: log.date, name: log.name, sets: log.sets.filter { $0.key == key }, isDeload: log.isDeload)
        }).first
    }

    /// Ein Tag ist ein Rekord, wenn seine Hauptkennzahl alle früheren Tage übertrifft (der erste Tag zählt nicht).
    private static func markRecords(_ history: inout ExerciseHistory) {
        let metric = history.mainMetric
        var best: Double?
        for index in history.days.indices {
            let value = history.days[index].value(metric)
            if let previous = best, value > previous + 0.001 {
                history.days[index].isRecord = true
            }
            best = max(best ?? value, value)
        }
    }

    struct RecordEvent: Identifiable, Equatable {
        var date: Date
        var history: ExerciseHistory
        var day: ExerciseDay
        /// Zuwachs gegenüber dem vorherigen Bestwert.
        var gain: Double
        var id: String { history.key + "-\(date.timeIntervalSince1970)" }
    }

    /// Neueste Rekorde über alle Übungen.
    static func recentRecords(_ histories: [ExerciseHistory], since: Date? = nil, limit: Int = 10) -> [RecordEvent] {
        var events: [RecordEvent] = []
        for history in histories {
            let metric = history.mainMetric
            var best: Double?
            for day in history.days {
                let value = day.value(metric)
                if day.isRecord, let previous = best, since.map({ day.date >= $0 }) ?? true {
                    events.append(RecordEvent(date: day.date, history: history, day: day, gain: value - previous))
                }
                best = max(best ?? value, value)
            }
        }
        return Array(events.sorted { $0.date > $1.date }.prefix(limit))
    }
}

// MARK: - Körperwerte (Gewicht, Umfänge)

enum BodyMetric: String, CaseIterable, Identifiable {
    case weight, bodyFat, waist, chest, arm, leg

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weight: "Gewicht"
        case .bodyFat: "Körperfett"
        case .waist: "Bauch"
        case .chest: "Brust"
        case .arm: "Arm"
        case .leg: "Bein"
        }
    }

    var unit: String {
        switch self {
        case .weight: "kg"
        case .bodyFat: "%"
        default: "cm"
        }
    }

    func value(of measurement: BodyMeasurement) -> Double? {
        switch self {
        case .weight: measurement.weightKg
        case .bodyFat: measurement.bodyFatPercent
        case .waist: measurement.waistCm
        case .chest: measurement.chestCm
        case .arm: measurement.armCm
        case .leg: measurement.legCm
        }
    }
}

struct TrendPoint: Identifiable, Equatable {
    var date: Date
    var value: Double
    /// Gleitender Durchschnitt der letzten 7 Tage (glättet Wasser- und Tagesschwankungen).
    var average: Double
    var id: Date { date }
}

enum BodyTrend {
    static func points(_ values: [(date: Date, value: Double)], windowDays: Int = 7) -> [TrendPoint] {
        let sorted = values.sorted { $0.date < $1.date }
        let window = TimeInterval(windowDays) * 86_400
        return sorted.map { point in
            let inWindow = sorted.filter { $0.date <= point.date && point.date.timeIntervalSince($0.date) < window }
            let average = inWindow.reduce(0) { $0 + $1.value } / Double(max(inWindow.count, 1))
            return TrendPoint(date: point.date, value: point.value, average: average)
        }
    }

    /// Veränderung des Durchschnitts in den letzten `days` Tagen (oder seit Beginn, wenn kürzer, mind. 7 Tage).
    static func change(_ points: [TrendPoint], days: Int = 30) -> Double? {
        guard let last = points.last, let first = points.first,
              last.date.timeIntervalSince(first.date) >= 7 * 86_400 else { return nil }
        let target = last.date.addingTimeInterval(-TimeInterval(days) * 86_400)
        let reference = points.last(where: { $0.date <= target }) ?? first
        return last.average - reference.average
    }

    /// Steigung pro Woche (lineare Regression über die letzten 4 Wochen), ab 3 Messungen.
    static func weeklyRate(_ points: [TrendPoint], days: Int = 28) -> Double? {
        guard let last = points.last else { return nil }
        let recent = points.filter { last.date.timeIntervalSince($0.date) <= TimeInterval(days) * 86_400 }
        guard recent.count >= 3 else { return nil }
        let xs = recent.map { $0.date.timeIntervalSince(recent[0].date) / 86_400 }
        let ys = recent.map(\.value)
        let n = Double(recent.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        let denominator = xs.reduce(0) { $0 + ($1 - meanX) * ($1 - meanX) }
        guard denominator > 0 else { return nil }
        let numerator = zip(xs, ys).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        return numerator / denominator * 7
    }
}

// MARK: - Ernährung im Rückblick

struct NutritionGoalsInput: Equatable {
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var waterMl: Int
}

struct NutritionSummary: Equatable {
    /// Tage mit Einträgen im Zeitraum.
    var loggedDays: Int
    var totalDays: Int
    var avgKcal: Double
    var avgProtein: Double
    var avgCarbs: Double
    var avgFat: Double
    var avgWaterMl: Double
    var kcalHits: Int
    var proteinHits: Int
    var waterHits: Int

    /// Anteile der Kalorien aus Protein/KH/Fett (4/4/9 kcal pro g).
    var macroShares: (protein: Double, carbs: Double, fat: Double) {
        let p = avgProtein * 4, c = avgCarbs * 4, f = avgFat * 9
        let total = p + c + f
        guard total > 0 else { return (0, 0, 0) }
        return (p / total, c / total, f / total)
    }
}

struct WeekNutrition: Identifiable, Equatable {
    var weekStart: Date
    var avgKcal: Double
    var avgProtein: Double
    var loggedDays: Int
    var id: Date { weekStart }
}

enum NutritionHistory {
    /// Tageswerte bis einschließlich gestern (heute ist noch nicht fertig).
    static func days(_ all: [DayNutrition], lastDays: Int, now: Date, calendar: Calendar = .gym) -> [DayNutrition] {
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -lastDays, to: today) else { return [] }
        return all.filter { $0.day >= start && $0.day < today }.sorted { $0.day < $1.day }
    }

    /// Nur Tage mit gegessenen Kalorien zählen für Durchschnitte und Treffer.
    static func summary(_ days: [DayNutrition], totalDays: Int, goals: NutritionGoalsInput) -> NutritionSummary {
        let logged = days.filter { $0.kcal > 0 }
        let count = Double(max(logged.count, 1))
        let waterDays = days.filter { $0.waterMl > 0 }
        return NutritionSummary(
            loggedDays: logged.count,
            totalDays: totalDays,
            avgKcal: logged.reduce(0) { $0 + $1.kcal } / count,
            avgProtein: logged.reduce(0) { $0 + $1.protein } / count,
            avgCarbs: logged.reduce(0) { $0 + $1.carbs } / count,
            avgFat: logged.reduce(0) { $0 + $1.fat } / count,
            avgWaterMl: Double(waterDays.reduce(0) { $0 + $1.waterMl }) / Double(max(waterDays.count, 1)),
            kcalHits: logged.filter { abs($0.kcal - goals.kcal) <= goals.kcal * 0.1 }.count,
            proteinHits: logged.filter { $0.protein >= goals.protein }.count,
            waterHits: days.filter { $0.waterMl >= goals.waterMl }.count
        )
    }

    /// Durchschnitt pro Kalenderwoche (nur Tage mit Einträgen), älteste zuerst; ohne laufende Woche.
    static func weeks(_ all: [DayNutrition], count: Int, now: Date, calendar: Calendar = .gym) -> [WeekNutrition] {
        let currentStart = calendar.startOfWeek(for: now)
        return (1...max(count, 1)).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let days = all.filter { $0.day >= start && $0.day < end && $0.kcal > 0 }
            let n = Double(max(days.count, 1))
            return WeekNutrition(
                weekStart: start,
                avgKcal: days.reduce(0) { $0 + $1.kcal } / n,
                avgProtein: days.reduce(0) { $0 + $1.protein } / n,
                loggedDays: days.count
            )
        }
    }
}

// MARK: - Muskeln: Erholung und Wochenverlauf

struct WeekSets: Identifiable, Equatable {
    var weekStart: Date
    var sets: Double
    var id: Date { weekStart }
}

struct RecoveryStatus: Equatable {
    /// 0 = gerade trainiert, 1 = erholt.
    var fraction: Double
    var hoursSince: Double?
    var hoursLeft: Double
    var lastSets: Double

    var title: String {
        guard hoursSince != nil else { return "Noch nicht trainiert" }
        if fraction >= 1 { return "Erholt" }
        if fraction >= 0.66 { return "Fast erholt" }
        return "Erholt sich"
    }

    var detail: String {
        guard let hoursSince else { return "Sobald du ihn trainierst, siehst du hier die Erholung." }
        let since = hoursSince < 48 ? "vor \(Int(hoursSince.rounded())) h" : "vor \(Int((hoursSince / 24).rounded())) Tagen"
        if fraction >= 1 { return "Zuletzt \(since) trainiert – bereit für das nächste Training." }
        return "Zuletzt \(since) trainiert – noch ca. \(Int(hoursLeft.rounded())) h bis voll erholt."
    }
}

enum MuscleInsights {
    /// Große Muskeln brauchen länger.
    static func baseRecoveryHours(_ muscle: Muscle) -> Double {
        switch muscle {
        case .chest, .lats, .quads, .hamstrings, .glutes, .lowerBack, .traps: 72
        case .abs, .obliques, .forearms, .calves: 36
        default: 48
        }
    }

    /// Erholung nach dem letzten Training, in dem der Muskel mindestens 1 gewichteten Satz bekam.
    /// Viele Sätze verlängern, wenige verkürzen die Erholungszeit.
    static func recovery(for muscle: Muscle, logs: [SessionLog], now: Date) -> RecoveryStatus {
        guard let last = logs.filter({ $0.date <= now && ($0.muscleSets[muscle] ?? 0) >= 1 }).max(by: { $0.date < $1.date }) else {
            return RecoveryStatus(fraction: 1, hoursSince: nil, hoursLeft: 0, lastSets: 0)
        }
        let sets = last.muscleSets[muscle] ?? 0
        let factor = sets < 4 ? 0.75 : (sets > 8 ? 1.25 : 1)
        let needed = baseRecoveryHours(muscle) * factor
        let hours = max(now.timeIntervalSince(last.date) / 3600, 0)
        return RecoveryStatus(
            fraction: min(hours / needed, 1),
            hoursSince: hours,
            hoursLeft: max(needed - hours, 0),
            lastSets: sets
        )
    }

    /// Gewichtete Sätze pro Kalenderwoche, älteste zuerst; die letzte ist die laufende Woche.
    static func weeklySets(for muscle: Muscle, logs: [SessionLog], weeks: Int, now: Date, calendar: Calendar = .gym) -> [WeekSets] {
        let currentStart = calendar.startOfWeek(for: now)
        return (0..<max(weeks, 1)).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentStart),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let sets = logs
                .filter { $0.date >= start && $0.date < end && $0.date <= now }
                .reduce(0) { $0 + ($1.muscleSets[muscle] ?? 0) }
            return WeekSets(weekStart: start, sets: sets)
        }
    }

    /// Empfohlener Bereich für Muskelaufbau: 10–20 Sätze pro Woche.
    static let recommendedWeeklySets: ClosedRange<Double> = 10...20
}
