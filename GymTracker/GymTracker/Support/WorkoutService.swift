import Foundation
import Observation
import SwiftData

/// Ergebnis eines abgeschlossenen Trainings für die Zusammenfassung.
struct WorkoutSummary {
    struct Record: Identifiable {
        let id = UUID()
        let exerciseName: String
        let oldText: String
        let newText: String
    }

    var duration: TimeInterval
    var volume: Double
    var sets: Int
    var exercises: Int
    var records: [Record]
    var xp: Int
    var muscleIntensity: [Muscle: Double]
}

/// Startet, führt und beendet Trainings. Alles wird sofort gespeichert,
/// damit nichts verloren geht, wenn die App zwischendurch beendet wird.
@MainActor
enum WorkoutService {
    /// Abgeschlossene Trainings, neueste zuerst.
    static func finishedSessions(_ context: ModelContext) -> [WorkoutSession] {
        let descriptor = FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate, order: .reverse)])
        return ((try? context.fetch(descriptor)) ?? []).filter { $0.endDate != nil }
    }

    static func unfinishedSession(_ context: ModelContext) -> WorkoutSession? {
        let descriptor = FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate, order: .reverse)])
        return ((try? context.fetch(descriptor)) ?? []).first { $0.endDate == nil }
    }

    /// Erledigte Sätze einer Übung aus den letzten Trainings (neueste zuerst, je Training eine Liste).
    static func history(of exercise: Exercise, in sessions: [WorkoutSession], limit: Int = 3) -> [[SetEntry]] {
        var result: [[SetEntry]] = []
        for session in sessions {
            let sets = session.completedSets
                .filter { $0.exercise?.persistentModelID == exercise.persistentModelID }
                .sorted { $0.setNumber < $1.setNumber }
            if !sets.isEmpty { result.append(sets) }
            if result.count >= limit { break }
        }
        return result
    }

    static func suggestion(for exercise: Exercise, repMin: Int, repMax: Int, sessions: [WorkoutSession]) -> SetSuggestion {
        // Deload-Trainings sind bewusst leichter – Vorschläge richten sich nach den normalen Trainings.
        let past = history(of: exercise, in: sessions.filter { !$0.isDeload })
        let last = past.first?.map { Progression.PastSet(weight: $0.weightKg, reps: $0.reps) } ?? []
        var failed = 0
        for sets in past {
            let top = sets.map(\.weightKg).max() ?? 0
            let minReps = sets.filter { $0.weightKg == top }.map(\.reps).min() ?? 0
            if minReps < repMin { failed += 1 } else { break }
        }
        return Progression.suggest(repMin: repMin, repMax: repMax, increment: exercise.equipment.increment,
                                   isTimed: exercise.isTimed, lastSets: last, failedSessions: failed)
    }

    /// Neues Training für einen Plan-Tag mit vorausgefüllten Sätzen.
    /// In einer Deload-Woche: etwa halb so viele Sätze und ca. 10 % weniger Gewicht.
    @discardableResult
    static func start(day: PlanDay, in context: ModelContext, now: Date = AppClock.now, deload: Bool? = nil) -> WorkoutSession {
        let isDeload = deload ?? Deload.isActive(now: now)
        let pastSessions = finishedSessions(context)
        let session = WorkoutSession(startDate: now, planDayName: day.name)
        session.isDeload = isDeload
        context.insert(session)
        var sets: [SetEntry] = []
        for (order, planned) in day.sortedExercises.enumerated() {
            guard let exercise = planned.exercise else { continue }
            let hint = suggestion(for: exercise, repMin: planned.repMin, repMax: planned.repMax, sessions: pastSessions)
            let count = isDeload ? Deload.sets(planned.targetSets) : max(1, planned.targetSets)
            let weight = isDeload ? Deload.weight(hint.weight, increment: exercise.equipment.increment) : hint.weight
            for number in 1...max(1, count) {
                let set = SetEntry(exercise: exercise, setNumber: number, weightKg: weight, reps: hint.reps)
                set.exerciseOrder = order
                set.targetRepMin = planned.repMin
                set.targetRepMax = planned.repMax
                set.restSeconds = planned.restSeconds
                sets.append(set)
            }
        }
        session.sets = sets
        try? context.save()
        return session
    }

    /// Leeres Training ohne Plan.
    @discardableResult
    static func startEmpty(in context: ModelContext, now: Date = AppClock.now) -> WorkoutSession {
        let session = WorkoutSession(startDate: now, planDayName: "Freies Training")
        session.isDeload = Deload.isActive(now: now)
        context.insert(session)
        try? context.save()
        return session
    }

    static func addSet(to session: WorkoutSession, copying template: SetEntry, in context: ModelContext) {
        let siblings = (session.sets ?? []).filter { $0.exerciseOrder == template.exerciseOrder }
        let set = SetEntry(exercise: template.exercise, setNumber: (siblings.map(\.setNumber).max() ?? 0) + 1,
                           weightKg: template.weightKg, reps: template.reps)
        set.exerciseOrder = template.exerciseOrder
        set.targetRepMin = template.targetRepMin
        set.targetRepMax = template.targetRepMax
        set.restSeconds = template.restSeconds
        session.sets = (session.sets ?? []) + [set]
        try? context.save()
    }

    static func addExercise(_ exercise: Exercise, to session: WorkoutSession, in context: ModelContext) {
        let order = ((session.sets ?? []).map(\.exerciseOrder).max() ?? -1) + 1
        let compound = exercise.isCompound
        let repMin = exercise.isTimed ? 30 : (compound ? 8 : 10)
        let repMax = exercise.isTimed ? 60 : (compound ? 10 : 15)
        let hint = suggestion(for: exercise, repMin: repMin, repMax: repMax, sessions: finishedSessions(context))
        var newSets: [SetEntry] = []
        for number in 1...3 {
            let set = SetEntry(exercise: exercise, setNumber: number, weightKg: hint.weight, reps: hint.reps)
            set.exerciseOrder = order
            set.targetRepMin = repMin
            set.targetRepMax = repMax
            set.restSeconds = compound ? 120 : 75
            newSets.append(set)
        }
        session.sets = (session.sets ?? []) + newSets
        try? context.save()
    }

    static func delete(_ set: SetEntry, from session: WorkoutSession, in context: ModelContext) {
        session.sets = (session.sets ?? []).filter { $0.persistentModelID != set.persistentModelID }
        context.delete(set)
        try? context.save()
    }

    static func discard(_ session: WorkoutSession, in context: ModelContext) {
        context.delete(session)
        try? context.save()
    }

    /// Training abschließen: offene Sätze entfernen, Rekorde markieren, XP vergeben.
    static func finish(_ session: WorkoutSession, in context: ModelContext, now: Date = AppClock.now) -> WorkoutSummary {
        let previous = finishedSessions(context).filter { $0.persistentModelID != session.persistentModelID }
        for set in session.sets ?? [] where !set.isDone {
            context.delete(set)
        }
        session.sets = (session.sets ?? []).filter(\.isDone)
        session.endDate = now

        // Rekorde: bestes geschätztes 1RM je Übung gegenüber allen früheren Trainings.
        var records: [WorkoutSummary.Record] = []
        let groups = Dictionary(grouping: session.completedSets) { $0.exerciseOrder }
        for order in groups.keys.sorted() {
            guard let sets = groups[order], let exercise = sets.first?.exercise, !exercise.isTimed else { continue }
            guard let best = sets.max(by: { $0.estimatedOneRepMax < $1.estimatedOneRepMax }), best.estimatedOneRepMax > 0 else { continue }
            let earlier = previous.flatMap(\.completedSets).filter { $0.exercise?.persistentModelID == exercise.persistentModelID }
            guard let oldBest = earlier.max(by: { $0.estimatedOneRepMax < $1.estimatedOneRepMax }), oldBest.estimatedOneRepMax > 0 else { continue }
            if best.estimatedOneRepMax > oldBest.estimatedOneRepMax + 0.01 {
                best.isPersonalRecord = true
                records.append(.init(
                    exerciseName: exercise.name,
                    oldText: "\(Fmt.weight(oldBest.weightKg)) kg × \(oldBest.reps)",
                    newText: "\(Fmt.weight(best.weightKg)) kg × \(best.reps)"
                ))
            }
        }

        let setCount = session.completedSets.count
        let xp = setCount == 0 ? 0 : 50 + setCount * 5 + records.count * 25
        if xp > 0 {
            context.insert(XPEvent(date: now, source: .workout, points: xp))
        }
        try? context.save()

        return WorkoutSummary(
            duration: now.timeIntervalSince(session.startDate),
            volume: session.volume,
            sets: setCount,
            exercises: groups.count,
            records: records,
            xp: xp,
            muscleIntensity: MuscleStats.heatmap(MuscleStats.sets(in: [session]))
        )
    }
}

/// Steuert, welches Training gerade im Vollbild läuft (aus „Heute“ und „Training“ startbar).
@Observable
final class WorkoutCoordinator {
    var presented: WorkoutSession?

    @MainActor
    func start(day: PlanDay, in context: ModelContext) {
        if let running = WorkoutService.unfinishedSession(context) {
            presented = running
            return
        }
        presented = WorkoutService.start(day: day, in: context)
    }

    @MainActor
    func startEmpty(in context: ModelContext) {
        if let running = WorkoutService.unfinishedSession(context) {
            presented = running
            return
        }
        presented = WorkoutService.startEmpty(in: context)
    }

    @MainActor
    func resume(_ session: WorkoutSession) {
        presented = session
    }
}
