import Foundation
import SwiftData

/// Eigene Pläne verwalten: anlegen, aktivieren (= auf „Heute“ zeigen), duplizieren, löschen,
/// ein Training als Plan speichern. Es ist immer höchstens ein Plan aktiv.
@MainActor
enum PlanLibrary {
    static func allPlans(_ context: ModelContext) -> [WorkoutPlan] {
        let descriptor = FetchDescriptor<WorkoutPlan>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Macht den Plan zum aktiven Plan, alle anderen werden inaktiv (bleiben aber gespeichert).
    static func activate(_ plan: WorkoutPlan, in context: ModelContext) {
        for other in allPlans(context) where other.persistentModelID != plan.persistentModelID {
            other.isActive = false
        }
        plan.isActive = true
        try? context.save()
    }

    /// Neuer leerer Plan mit einem flexiblen Trainingstag. Wird aktiv, damit er sofort auf „Heute“ erscheint.
    @discardableResult
    static func createPlan(named name: String, activate shouldActivate: Bool = true, in context: ModelContext) -> WorkoutPlan {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let plan = WorkoutPlan(name: trimmed.isEmpty ? "Mein Plan" : trimmed)
        context.insert(plan)
        plan.days = [PlanDay(name: dayName(index: 0), weekdays: [], order: 0)]
        if shouldActivate {
            activate(plan, in: context)
        } else {
            try? context.save()
        }
        return plan
    }

    /// „Training A“, „Training B“ …
    static func dayName(index: Int) -> String {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        return "Training \(letters[index % letters.count])"
    }

    @discardableResult
    static func addDay(to plan: WorkoutPlan, in context: ModelContext) -> PlanDay {
        let days = plan.sortedDays
        var index = days.count
        while days.contains(where: { $0.name == dayName(index: index) }) { index += 1 }
        let day = PlanDay(name: dayName(index: index), weekdays: [], order: (days.map(\.order).max() ?? -1) + 1)
        plan.days = (plan.days ?? []) + [day]
        try? context.save()
        return day
    }

    static func deleteDay(_ day: PlanDay, from plan: WorkoutPlan, in context: ModelContext) {
        plan.days = (plan.days ?? []).filter { $0.persistentModelID != day.persistentModelID }
        context.delete(day)
        for (index, item) in plan.sortedDays.enumerated() { item.order = index }
        try? context.save()
    }

    @discardableResult
    static func duplicate(_ plan: WorkoutPlan, in context: ModelContext) -> WorkoutPlan {
        let copy = WorkoutPlan(name: "\(plan.name) (Kopie)")
        context.insert(copy)
        copy.days = plan.sortedDays.map { day in
            let newDay = PlanDay(name: day.name, weekdays: day.weekdays, order: day.order)
            newDay.exercises = day.sortedExercises.compactMap { planned in
                guard let exercise = planned.exercise else { return nil }
                return PlannedExercise(exercise: exercise, targetSets: planned.targetSets, repMin: planned.repMin,
                                       repMax: planned.repMax, restSeconds: planned.restSeconds, order: planned.order)
            }
            return newDay
        }
        try? context.save()
        return copy
    }

    /// Löscht den Plan. War er aktiv, wird der neueste übrige Plan aktiv.
    static func delete(_ plan: WorkoutPlan, in context: ModelContext) {
        let wasActive = plan.isActive
        context.delete(plan)
        try? context.save()
        if wasActive, let next = allPlans(context).first {
            activate(next, in: context)
        }
    }

    /// Ein absolviertes Training als neuen Plan (ein flexibler Tag) speichern – zum Wiederholen.
    @discardableResult
    static func savePlan(from session: WorkoutSession, name: String? = nil, in context: ModelContext) -> WorkoutPlan? {
        let groups = Dictionary(grouping: session.completedSets.filter { $0.exercise != nil }) { $0.exerciseOrder }
            .sorted { $0.key < $1.key }
        guard !groups.isEmpty else { return nil }
        let title = (name ?? session.planDayName).trimmingCharacters(in: .whitespaces)
        let plan = WorkoutPlan(name: title.isEmpty ? "Mein Training" : title)
        context.insert(plan)
        let day = PlanDay(name: title.isEmpty ? dayName(index: 0) : title, weekdays: [], order: 0)
        var seen: Set<PersistentIdentifier> = []
        var items: [PlannedExercise] = []
        for (_, sets) in groups {
            guard let first = sets.first, let exercise = first.exercise, !seen.contains(exercise.persistentModelID) else { continue }
            seen.insert(exercise.persistentModelID)
            let reps = sets.map(\.reps)
            let repMin = first.targetRepMin > 0 ? first.targetRepMin : (reps.min() ?? 8)
            let repMax = max(first.targetRepMax > 0 ? first.targetRepMax : (reps.max() ?? 12), repMin)
            items.append(PlannedExercise(exercise: exercise, targetSets: sets.count, repMin: repMin, repMax: repMax,
                                         restSeconds: first.restSeconds, order: items.count))
        }
        day.exercises = items
        plan.days = [day]
        try? context.save()
        return plan
    }
}
