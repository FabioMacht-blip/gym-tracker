import Foundation
import SwiftData

@Model
final class Exercise {
    /// Stabiler Schlüssel für vorinstallierte Übungen (z. B. "bench_press").
    var key: String = ""
    var name: String = ""
    var equipmentRaw: String = Equipment.other.rawValue
    var instructions: String = ""
    var isCompound: Bool = true
    var isCustom: Bool = false
    /// Zeitübung (z. B. Unterarmstütz): „Wiederholungen“ sind Sekunden.
    var isTimed: Bool = false
    /// Eigene Notiz, z. B. „Sitz Stufe 4, Griff eng“ – erscheint bei jedem Training.
    var userNote: String = ""

    @Relationship(deleteRule: .cascade, inverse: \ExerciseMuscle.exercise)
    var muscles: [ExerciseMuscle]? = []

    init(key: String, name: String, equipment: Equipment, isCompound: Bool = true, instructions: String = "", isCustom: Bool = false) {
        self.key = key
        self.name = name
        self.equipmentRaw = equipment.rawValue
        self.isCompound = isCompound
        self.instructions = instructions
        self.isCustom = isCustom
    }

    var equipment: Equipment { Equipment(rawValue: equipmentRaw) ?? .other }

    var primaryMuscles: [Muscle] {
        (muscles ?? []).filter { $0.role == .primary }.map(\.muscle)
    }

    var secondaryMuscles: [Muscle] {
        (muscles ?? []).filter { $0.role == .secondary }.map(\.muscle)
    }
}

@Model
final class ExerciseMuscle {
    var muscleRaw: String = Muscle.chest.rawValue
    var roleRaw: String = MuscleRole.primary.rawValue
    var exercise: Exercise?

    init(muscle: Muscle, role: MuscleRole) {
        self.muscleRaw = muscle.rawValue
        self.roleRaw = role.rawValue
    }

    var muscle: Muscle { Muscle(rawValue: muscleRaw) ?? .chest }
    var role: MuscleRole { MuscleRole(rawValue: roleRaw) ?? .primary }
}

@Model
final class WorkoutPlan {
    var name: String = ""
    var isActive: Bool = false
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \PlanDay.plan)
    var days: [PlanDay]? = []

    init(name: String, isActive: Bool = false) {
        self.name = name
        self.isActive = isActive
    }

    var sortedDays: [PlanDay] {
        (days ?? []).sorted { $0.order < $1.order }
    }

    /// Der Plan-Tag für einen Wochentag (1 = Montag … 7 = Sonntag).
    func day(forWeekday weekday: Int) -> PlanDay? {
        sortedDays.first { $0.weekdays.contains(weekday) }
    }
}

@Model
final class PlanDay {
    var name: String = ""
    /// Wochentage im ISO-Format: 1 = Montag … 7 = Sonntag.
    var weekdays: [Int] = []
    var order: Int = 0
    var plan: WorkoutPlan?

    @Relationship(deleteRule: .cascade, inverse: \PlannedExercise.day)
    var exercises: [PlannedExercise]? = []

    init(name: String, weekdays: [Int], order: Int) {
        self.name = name
        self.weekdays = weekdays
        self.order = order
    }

    var sortedExercises: [PlannedExercise] {
        (exercises ?? []).sorted { $0.order < $1.order }
    }

    var totalSets: Int {
        sortedExercises.reduce(0) { $0 + $1.targetSets }
    }

    /// Grobe Dauer: pro Satz ca. 45 s Arbeit plus Pause.
    var estimatedMinutes: Int {
        let seconds = sortedExercises.reduce(0) { $0 + $1.targetSets * (45 + $1.restSeconds) }
        return max(1, Int((Double(seconds) / 60).rounded()))
    }

    /// Alle Zielmuskeln (primär zuerst), ohne Duplikate.
    var targetMuscles: [Muscle] {
        var result: [Muscle] = []
        for planned in sortedExercises {
            for muscle in planned.exercise?.primaryMuscles ?? [] where !result.contains(muscle) {
                result.append(muscle)
            }
        }
        return result
    }
}

@Model
final class PlannedExercise {
    var exercise: Exercise?
    var targetSets: Int = 3
    var repMin: Int = 8
    var repMax: Int = 12
    var restSeconds: Int = 120
    var order: Int = 0
    var day: PlanDay?

    init(exercise: Exercise, targetSets: Int, repMin: Int, repMax: Int, restSeconds: Int, order: Int) {
        self.exercise = exercise
        self.targetSets = targetSets
        self.repMin = repMin
        self.repMax = repMax
        self.restSeconds = restSeconds
        self.order = order
    }

    var repRangeText: String {
        let range = repMin == repMax ? "\(repMin)" : "\(repMin)–\(repMax)"
        return exercise?.isTimed == true ? "\(range) s" : range
    }
}

@Model
final class WorkoutSession {
    var startDate: Date = Date()
    var endDate: Date?
    /// Name des Plan-Tags zum Zeitpunkt des Trainings (bleibt erhalten, auch wenn der Plan geändert wird).
    var planDayName: String = ""
    var note: String = ""
    /// UUID des Workouts in Apple Health, falls verknüpft.
    var healthWorkoutID: String?
    var averageHeartRate: Double?
    var maxHeartRate: Double?
    var activeCalories: Double?
    /// Training aus einer Deload-Woche (leichter) – zählt nicht für Gewichtsvorschläge und Stillstand.
    var isDeload: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.session)
    var sets: [SetEntry]? = []

    init(startDate: Date = .now, planDayName: String) {
        self.startDate = startDate
        self.planDayName = planDayName
    }

    var completedSets: [SetEntry] {
        (sets ?? []).filter(\.isDone)
    }

    /// Volumen = Summe aus Gewicht × Wiederholungen aller erledigten Sätze.
    var volume: Double {
        completedSets.reduce(0) { $0 + $1.volume }
    }

    var duration: TimeInterval? {
        endDate.map { $0.timeIntervalSince(startDate) }
    }
}

@Model
final class SetEntry {
    var session: WorkoutSession?
    var exercise: Exercise?
    var setNumber: Int = 1
    var weightKg: Double = 0
    var reps: Int = 0
    var rpe: Double?
    var note: String = ""
    var isDone: Bool = false
    var isPersonalRecord: Bool = false
    var completedAt: Date?
    /// Reihenfolge der Übung im Training.
    var exerciseOrder: Int = 0
    var targetRepMin: Int = 8
    var targetRepMax: Int = 12
    var restSeconds: Int = 90

    init(exercise: Exercise?, setNumber: Int, weightKg: Double, reps: Int) {
        self.exercise = exercise
        self.setNumber = setNumber
        self.weightKg = weightKg
        self.reps = reps
    }

    var volume: Double { (exercise?.isTimed == true) ? 0 : weightKg * Double(reps) }

    /// Geschätztes 1-Wiederholungs-Maximum (Epley), Grundlage für Rekorde.
    var estimatedOneRepMax: Double {
        guard reps > 0, weightKg > 0 else { return 0 }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }
}

/// Lebenslanger Fortschritt pro Muskelregion (Overall-Map).
@Model
final class MuscleProgress {
    var muscleRaw: String = Muscle.chest.rawValue
    var cumulativeSets: Double = 0
    var cumulativeVolume: Double = 0
    var unlockedAt: Date?

    init(muscle: Muscle) {
        self.muscleRaw = muscle.rawValue
    }

    var muscle: Muscle { Muscle(rawValue: muscleRaw) ?? .chest }
}
