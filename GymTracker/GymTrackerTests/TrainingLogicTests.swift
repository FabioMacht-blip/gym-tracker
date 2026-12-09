import XCTest
@testable import GymTracker

final class TrainingLogicTests: XCTestCase {
    // MARK: Bibliothek

    func testLibraryKeysAreUniqueAndLarge() {
        let keys = ExerciseLibrary.all.map(\.key)
        XCTAssertEqual(Set(keys).count, keys.count)
        XCTAssertGreaterThanOrEqual(keys.count, 180)
    }

    func testExtendedExercisesStayOutOfGenerator() {
        let extended = Set(ExerciseLibrary.extended.map(\.key))
        for pattern in MovementPattern.allCases {
            let keys = ExerciseLibrary.candidates(for: pattern, equipment: Set(Equipment.allCases)).map(\.key)
            XCTAssertTrue(extended.isDisjoint(with: keys), "\(pattern)")
        }
        for key in extended { XCTAssertNotNil(ExerciseLibrary.byKey[key], key) }
    }

    func testEveryMuscleHasExercises() {
        let covered = Set(ExerciseLibrary.all.flatMap(\.primary))
        XCTAssertEqual(covered, Set(Muscle.allCases))
    }

    // MARK: Plan-Generator

    func testSplitDependsOnDays() {
        XCTAssertEqual(PlanGenerator.generate(PlanInput(weekdays: [1, 4])).days.count, 2)
        XCTAssertEqual(PlanGenerator.generate(PlanInput(weekdays: [1, 3, 5])).name, "Ganzkörper 3×")
        let four = PlanGenerator.generate(PlanInput(weekdays: [1, 2, 4, 5]))
        XCTAssertEqual(four.days.map(\.name), ["Oberkörper A", "Unterkörper A", "Oberkörper B", "Unterkörper B"])
        XCTAssertEqual(four.days.map(\.weekdays), [[1], [2], [4], [5]])
        XCTAssertEqual(PlanGenerator.generate(PlanInput(weekdays: [1, 2, 3, 4, 5, 6])).days.count, 6)
    }

    func testBodyweightPlanUsesOnlyBodyweightExercises() {
        for count in 2...6 {
            let input = PlanInput(setup: .bodyweight, weekdays: Array(1...count), minutes: 90)
            let plan = PlanGenerator.generate(input)
            for day in plan.days {
                XCTAssertGreaterThanOrEqual(day.items.count, 3, "\(day.name) hat zu wenige Übungen")
                for item in day.items {
                    let equipment = ExerciseLibrary.byKey[item.key]?.equipment
                    XCTAssertTrue(equipment == .bodyweight || equipment == .band, "\(item.key) braucht Geräte")
                }
            }
        }
    }

    func testNoDuplicateExercisesWithinDay() {
        for setup in TrainingSetup.allCases {
            let plan = PlanGenerator.generate(PlanInput(setup: setup, weekdays: [1, 2, 3, 4, 5, 6], minutes: 90))
            for day in plan.days {
                let keys = day.items.map(\.key)
                XCTAssertEqual(Set(keys).count, keys.count, "Doppelte Übung in \(day.name) (\(setup))")
            }
        }
    }

    func testShorterSessionsHaveFewerExercises() {
        let long = PlanGenerator.generate(PlanInput(weekdays: [1, 3, 5], minutes: 90))
        let short = PlanGenerator.generate(PlanInput(weekdays: [1, 3, 5], minutes: 30))
        XCTAssertLessThan(short.days[0].items.count, long.days[0].items.count)
        XCTAssertGreaterThanOrEqual(short.days[0].items.count, 3)
    }

    func testAdvancedGetsMoreSetsThanBeginner() {
        let beginner = PlanGenerator.generate(PlanInput(experience: .beginner, weekdays: [1, 4], minutes: 90))
        let advanced = PlanGenerator.generate(PlanInput(experience: .advanced, weekdays: [1, 4], minutes: 90))
        XCTAssertLessThan(beginner.days[0].items[0].sets, advanced.days[0].items[0].sets)
    }

    // MARK: Progression

    func testIncreaseWeightWhenAllSetsHitTop() {
        let last = [Progression.PastSet(weight: 60, reps: 10), .init(weight: 60, reps: 10), .init(weight: 60, reps: 10)]
        let hint = Progression.suggest(repMin: 8, repMax: 10, increment: 2.5, lastSets: last)
        XCTAssertEqual(hint.kind, .increaseWeight)
        XCTAssertEqual(hint.weight, 62.5)
        XCTAssertEqual(hint.reps, 8)
    }

    func testAddRepsWhenInRange() {
        let last = [Progression.PastSet(weight: 60, reps: 10), .init(weight: 60, reps: 9), .init(weight: 60, reps: 8)]
        let hint = Progression.suggest(repMin: 8, repMax: 10, increment: 2.5, lastSets: last)
        XCTAssertEqual(hint.kind, .addReps)
        XCTAssertEqual(hint.weight, 60)
        XCTAssertEqual(hint.reps, 9)
    }

    func testHoldAndDeloadWhenMissingBottom() {
        let last = [Progression.PastSet(weight: 80, reps: 6), .init(weight: 80, reps: 5)]
        XCTAssertEqual(Progression.suggest(repMin: 8, repMax: 10, increment: 2.5, lastSets: last).kind, .hold)
        let deload = Progression.suggest(repMin: 8, repMax: 10, increment: 2.5, lastSets: last, failedSessions: 2)
        XCTAssertEqual(deload.kind, .deload)
        XCTAssertEqual(deload.weight, 72.5)
    }

    func testFirstTimeAndBodyweight() {
        XCTAssertEqual(Progression.suggest(repMin: 8, repMax: 12, increment: 2.5, lastSets: []).kind, .firstTime)
        let bodyweight = Progression.suggest(repMin: 8, repMax: 15, increment: 0,
                                             lastSets: [.init(weight: 0, reps: 15), .init(weight: 0, reps: 15)])
        XCTAssertEqual(bodyweight.kind, .addReps)
        XCTAssertEqual(bodyweight.reps, 17)
    }

    func testEstimatedOneRepMax() {
        let set = SetEntry(exercise: nil, setNumber: 1, weightKg: 100, reps: 5)
        XCTAssertEqual(set.estimatedOneRepMax, 116.67, accuracy: 0.01)
        XCTAssertEqual(SetEntry(exercise: nil, setNumber: 1, weightKg: 100, reps: 1).estimatedOneRepMax, 100)
    }
}
