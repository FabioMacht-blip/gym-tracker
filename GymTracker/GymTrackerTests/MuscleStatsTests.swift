import SwiftData
import XCTest
@testable import GymTracker

@MainActor
final class MuscleStatsTests: XCTestCase {
    func testHeatIntensityScale() {
        XCTAssertEqual(MuscleStats.heatIntensity(sets: 0), 0)
        XCTAssertEqual(MuscleStats.heatIntensity(sets: 10), 1, accuracy: 0.0001)
        XCTAssertEqual(MuscleStats.heatIntensity(sets: 25), 1, accuracy: 0.0001)
        XCTAssertGreaterThan(MuscleStats.heatIntensity(sets: 1), 0.25)
        XCTAssertLessThan(MuscleStats.heatIntensity(sets: 4), MuscleStats.heatIntensity(sets: 8))
    }

    func testMuscleLevelGrowsAndCaps() {
        XCTAssertEqual(MuscleStats.muscleLevel(totalSets: 0), 0)
        XCTAssertGreaterThanOrEqual(MuscleStats.muscleLevel(totalSets: 1), 1)
        XCTAssertLessThan(MuscleStats.muscleLevel(totalSets: 50), MuscleStats.muscleLevel(totalSets: 500))
        XCTAssertEqual(MuscleStats.muscleLevel(totalSets: 1_000_000), 50)
    }

    func testMostNeglectedPicksLowest() {
        var weekly: [Muscle: Double] = [:]
        for muscle in Muscle.allCases { weekly[muscle] = 8 }
        weekly[.hamstrings] = 2
        XCTAssertEqual(MuscleStats.mostNeglected(weekly)?.muscle, .hamstrings)
        XCTAssertEqual(MuscleStats.mostNeglected(weekly)?.sets, 2)
    }

    func testSetsWeightPrimaryAndSecondary() throws {
        let container = DataStore.makeContainer(inMemory: true)
        let context = container.mainContext

        let bench = Exercise(key: "bench", name: "Bankdrücken", equipment: .barbell)
        context.insert(bench)
        bench.muscles = [ExerciseMuscle(muscle: .chest, role: .primary), ExerciseMuscle(muscle: .triceps, role: .secondary)]

        let session = WorkoutSession(startDate: .now, planDayName: "Oberkörper")
        context.insert(session)
        let done1 = SetEntry(exercise: bench, setNumber: 1, weightKg: 60, reps: 8)
        done1.isDone = true
        let done2 = SetEntry(exercise: bench, setNumber: 2, weightKg: 60, reps: 8)
        done2.isDone = true
        let open = SetEntry(exercise: bench, setNumber: 3, weightKg: 60, reps: 8)
        session.sets = [done1, done2, open]
        try context.save()

        let sets = MuscleStats.sets(in: [session])
        XCTAssertEqual(sets[.chest] ?? 0, 2, accuracy: 0.0001)
        XCTAssertEqual(sets[.triceps] ?? 0, 1, accuracy: 0.0001)
        XCTAssertNil(sets[.quads])
    }

    func testMuscleGroupsCoverAllMuscles() {
        let covered = Set(MuscleGroup.allCases.flatMap(\.muscles))
        XCTAssertEqual(covered, Set(Muscle.allCases))
    }
}
