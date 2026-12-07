import Foundation
import SwiftData

/// Eingaben für den automatischen Trainingsplan.
struct PlanInput: Equatable {
    var goal: FitnessGoal = .muscleGain
    var experience: Experience = .beginner
    var setup: TrainingSetup = .gym
    /// Trainingstage (ISO 1 = Mo … 7 = So), 2–6 Tage.
    var weekdays: [Int] = [1, 3, 5]
    var minutes: Int = 60

    static func defaultWeekdays(count: Int) -> [Int] {
        switch count {
        case ...2: [1, 4]
        case 3: [1, 3, 5]
        case 4: [1, 2, 4, 5]
        case 5: [1, 2, 3, 5, 6]
        default: [1, 2, 3, 4, 5, 6]
        }
    }
}

/// Plan als reine Daten (testbar, vor dem Speichern als Vorschau nutzbar).
struct PlanBlueprint: Equatable {
    struct Item: Equatable {
        var key: String
        var sets: Int
        var repMin: Int
        var repMax: Int
        var rest: Int
    }

    struct Day: Equatable {
        var name: String
        var weekdays: [Int]
        var items: [Item]

        var estimatedMinutes: Int {
            let seconds = items.reduce(0) { $0 + $1.sets * (45 + $1.rest) }
            return Int((Double(seconds) / 60).rounded())
        }
    }

    var name: String
    var days: [Day]
}

/// Erstellt aus den Angaben einen sinnvollen Plan (Split je nach Tagen, Übungen je nach Ausrüstung).
enum PlanGenerator {
    struct Slot {
        let pattern: MovementPattern
        var variant = 0
    }

    private typealias Template = (name: String, slots: [Slot])

    private static func s(_ pattern: MovementPattern, _ variant: Int = 0) -> Slot { Slot(pattern: pattern, variant: variant) }

    private static let fullBodyA: Template = ("Ganzkörper A", [s(.squat), s(.horizontalPush), s(.verticalPull), s(.hinge), s(.lateralRaise), s(.biceps), s(.core)])
    private static let fullBodyB: Template = ("Ganzkörper B", [s(.hinge, 1), s(.verticalPush), s(.horizontalPull), s(.lunge), s(.triceps), s(.legCurl), s(.core, 1)])
    private static let fullBodyC: Template = ("Ganzkörper C", [s(.squat, 1), s(.inclinePush), s(.horizontalPull, 1), s(.glute), s(.rearDelt), s(.biceps, 1), s(.calf)])
    private static let upperA: Template = ("Oberkörper A", [s(.horizontalPush), s(.horizontalPull), s(.verticalPush), s(.verticalPull), s(.lateralRaise), s(.triceps), s(.biceps)])
    private static let lowerA: Template = ("Unterkörper A", [s(.squat), s(.hinge), s(.kneeExtension), s(.legCurl), s(.calf), s(.core)])
    private static let upperB: Template = ("Oberkörper B", [s(.inclinePush), s(.verticalPull, 1), s(.horizontalPull, 1), s(.chestFly), s(.rearDelt), s(.biceps, 1), s(.triceps, 1)])
    private static let lowerB: Template = ("Unterkörper B", [s(.hinge, 1), s(.lunge), s(.squat, 1), s(.legCurl, 1), s(.glute), s(.calf, 1), s(.core, 1)])
    private static let push: Template = ("Push", [s(.horizontalPush), s(.inclinePush), s(.verticalPush), s(.lateralRaise), s(.chestFly), s(.triceps), s(.triceps, 1)])
    private static let pull: Template = ("Pull", [s(.verticalPull), s(.horizontalPull), s(.horizontalPull, 1), s(.rearDelt), s(.biceps), s(.biceps, 1), s(.core)])
    private static let legs: Template = ("Beine", [s(.squat), s(.hinge), s(.lunge), s(.kneeExtension), s(.legCurl), s(.calf), s(.core, 1)])
    private static let push2: Template = ("Push 2", [s(.inclinePush, 1), s(.horizontalPush, 1), s(.verticalPush, 1), s(.lateralRaise, 1), s(.chestFly, 1), s(.triceps, 2)])
    private static let pull2: Template = ("Pull 2", [s(.verticalPull, 1), s(.horizontalPull, 2), s(.pullover), s(.rearDelt, 1), s(.biceps, 2), s(.shrug)])
    private static let legs2: Template = ("Beine 2", [s(.hinge, 1), s(.squat, 1), s(.glute), s(.legCurl, 1), s(.adductor), s(.calf, 1), s(.core, 2)])

    static func generate(_ input: PlanInput) -> PlanBlueprint {
        let weekdays = Array(Set(input.weekdays)).sorted()
        let count = min(max(weekdays.count, 2), 6)
        let days = weekdays.count >= 2 ? weekdays : PlanInput.defaultWeekdays(count: count)

        let name: String
        let templates: [Template]
        switch count {
        case 2:
            name = "Ganzkörper 2×"
            templates = [fullBodyA, fullBodyB]
        case 3:
            name = "Ganzkörper 3×"
            templates = [fullBodyA, fullBodyB, fullBodyC]
        case 4:
            name = "Ober-/Unterkörper"
            templates = [upperA, lowerA, upperB, lowerB]
        case 5:
            name = "Push/Pull/Beine + OK/UK"
            templates = [push, pull, legs, upperA, lowerB]
        default:
            name = "Push/Pull/Beine 2×"
            templates = [push, pull, legs, push2, pull2, legs2]
        }

        let blueprintDays = templates.enumerated().map { index, template in
            PlanBlueprint.Day(
                name: template.name,
                weekdays: index < days.count ? [days[index]] : [],
                items: items(for: template.slots, input: input)
            )
        }
        return PlanBlueprint(name: name, days: blueprintDays)
    }

    /// Wählt Übungen, legt Sätze/Wiederholungen fest und kürzt auf die gewünschte Dauer.
    static func items(for slots: [Slot], input: PlanInput) -> [PlanBlueprint.Item] {
        let equipment = input.setup.equipment
        var used = Set<String>()
        var result: [PlanBlueprint.Item] = []
        for slot in slots {
            let options = ExerciseLibrary.candidates(for: slot.pattern, equipment: equipment).filter { !used.contains($0.key) }
            guard !options.isEmpty else { continue }
            let definition = options[slot.variant % options.count]
            used.insert(definition.key)
            result.append(item(for: definition, input: input))
        }
        // Auf die Trainingsdauer kürzen (hintere Übungen sind die weniger wichtigen), mindestens 3 Übungen.
        while result.count > 3, minutes(of: result) > input.minutes {
            result.removeLast()
        }
        return result
    }

    static func item(for definition: ExerciseLibrary.Definition, input: PlanInput) -> PlanBlueprint.Item {
        let compound = definition.compound
        let heavy = compound && [.squat, .hinge].contains(definition.pattern) && definition.equipment != .bodyweight

        let sets: Int
        switch input.experience {
        case .beginner: sets = compound ? 3 : 2
        case .intermediate: sets = 3
        case .advanced: sets = compound ? 4 : 3
        }

        var repMin = 8
        var repMax = 12
        if definition.timed {
            repMin = 30
            repMax = 60
        } else if definition.equipment == .bodyweight || definition.equipment == .band {
            repMin = compound ? 8 : 12
            repMax = compound ? 15 : 20
        } else {
            switch (input.goal, compound) {
            case (.fatLoss, true): (repMin, repMax) = (8, 12)
            case (.fatLoss, false): (repMin, repMax) = (12, 15)
            case (_, true): (repMin, repMax) = heavy ? (6, 8) : (8, 10)
            case (_, false): (repMin, repMax) = (10, 15)
            }
        }

        let rest: Int
        if heavy {
            rest = input.experience == .beginner ? 120 : 150
        } else if compound {
            rest = 120
        } else {
            rest = input.goal == .fatLoss ? 60 : 75
        }
        return PlanBlueprint.Item(key: definition.key, sets: sets, repMin: repMin, repMax: repMax, rest: rest)
    }

    static func minutes(of items: [PlanBlueprint.Item]) -> Int {
        // 5 Minuten Aufwärmen + Sätze mit Pausen.
        let seconds = items.reduce(0) { $0 + $1.sets * (45 + $1.rest) }
        return 5 + Int((Double(seconds) / 60).rounded())
    }

    /// Speichert den Plan als aktiven Plan (alte Pläne werden deaktiviert, bleiben aber erhalten).
    @MainActor
    @discardableResult
    static func materialize(_ blueprint: PlanBlueprint, in context: ModelContext) -> WorkoutPlan {
        let exercises = ExerciseLibrary.seed(context)
        let oldPlans = (try? context.fetch(FetchDescriptor<WorkoutPlan>())) ?? []
        for old in oldPlans { old.isActive = false }

        let plan = WorkoutPlan(name: blueprint.name, isActive: true)
        context.insert(plan)
        plan.days = blueprint.days.enumerated().map { index, day in
            let planDay = PlanDay(name: day.name, weekdays: day.weekdays, order: index)
            planDay.exercises = day.items.enumerated().compactMap { order, item in
                guard let exercise = exercises[item.key] else { return nil }
                return PlannedExercise(exercise: exercise, targetSets: item.sets, repMin: item.repMin,
                                       repMax: item.repMax, restSeconds: item.rest, order: order)
            }
            return planDay
        }
        try? context.save()
        return plan
    }
}
