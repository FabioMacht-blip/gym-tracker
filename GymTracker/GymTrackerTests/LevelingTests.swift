import XCTest
@testable import GymTracker

final class LevelingTests: XCTestCase {
    func testStartsAtLevelOne() {
        XCTAssertEqual(Leveling.level(forXP: 0), 1)
        XCTAssertEqual(Leveling.title(forLevel: 1), "Rookie")
    }

    func testLevelThresholdsGrow() {
        XCTAssertEqual(Leveling.totalXP(forLevel: 2), 150)
        XCTAssertEqual(Leveling.totalXP(forLevel: 3), 350)
        XCTAssertEqual(Leveling.level(forXP: 149), 1)
        XCTAssertEqual(Leveling.level(forXP: 150), 2)
        XCTAssertEqual(Leveling.level(forXP: 349), 2)
        XCTAssertEqual(Leveling.level(forXP: 350), 3)
    }

    func testProgressBetweenLevels() {
        XCTAssertEqual(Leveling.progress(forXP: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(Leveling.progress(forXP: 75), 0.5, accuracy: 0.0001)
        XCTAssertEqual(Leveling.xpToNextLevel(forXP: 100), 50)
    }

    func testLevelIsCapped() {
        XCTAssertEqual(Leveling.level(forXP: 10_000_000), Leveling.maxLevel)
        XCTAssertEqual(Leveling.progress(forXP: 10_000_000), 1)
    }

    func testMilestones() {
        XCTAssertEqual(WorkoutMilestones.next(after: 0), 1)
        XCTAssertEqual(WorkoutMilestones.next(after: 8), 10)
        XCTAssertNil(WorkoutMilestones.next(after: 500))
    }
}
