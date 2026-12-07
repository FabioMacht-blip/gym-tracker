import XCTest
@testable import GymTracker

final class PlateauDetectorTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_780_000_000)

    private func daysAgo(_ days: Int) -> Date { now.addingTimeInterval(-Double(days) * 86_400) }

    private func bench(_ kg: Double, _ reps: Int) -> SetLog {
        SetLog(key: "bench", name: "Bankdrücken", weightKg: kg, reps: reps, primary: [.chest])
    }

    private func history(_ sets: [SetLog], startDaysAgo: Int = 30, every: Int = 4) throws -> ExerciseHistory {
        let logs = sets.enumerated().map { index, set in
            SessionLog(date: daysAgo(startDaysAgo - index * every), name: "A", sets: [set])
        }
        return try XCTUnwrap(ExerciseHistoryEngine.histories(logs).first)
    }

    func testProgressingExerciseHasNoInsight() throws {
        let h = try history([bench(60, 8), bench(62.5, 8), bench(65, 8), bench(67.5, 8), bench(70, 8)])
        XCTAssertNil(PlateauDetector.insight(for: h, now: now))
    }

    func testStalledAfterThreeSessionsWithoutRecord() throws {
        let h = try history([bench(60, 8), bench(65, 8), bench(65, 8), bench(65, 7), bench(65, 8)])
        let insight = try XCTUnwrap(PlateauDetector.insight(for: h, now: now))
        XCTAssertEqual(insight.kind, .stalled)
        XCTAssertEqual(insight.sessionsSinceBest, 3)
        XCTAssertFalse(insight.advice.isEmpty)
    }

    func testDecliningWhenClearlyBelowBest() throws {
        let h = try history([bench(60, 8), bench(70, 8), bench(62.5, 6), bench(60, 6), bench(60, 5)])
        XCTAssertEqual(PlateauDetector.insight(for: h, now: now)?.kind, .declining)
    }

    func testNeedsEnoughSessionsAndRecentTraining() throws {
        let short = try history([bench(60, 8), bench(60, 8), bench(60, 8), bench(60, 8)])
        XCTAssertNil(PlateauDetector.insight(for: short, now: now), "zu wenige Trainings")
        let old = try history([bench(60, 8), bench(65, 8), bench(65, 8), bench(65, 7), bench(65, 8)], startDaysAgo: 80)
        XCTAssertNil(PlateauDetector.insight(for: old, now: now), "seit Wochen nicht trainiert")
    }

    func testDecliningSortsFirst() throws {
        let stalled = try history([bench(60, 8), bench(65, 8), bench(65, 8), bench(65, 7), bench(65, 8)])
        var declining = try history([bench(60, 8), bench(70, 8), bench(62.5, 6), bench(60, 6), bench(60, 5)])
        declining.key = "squat"
        let list = PlateauDetector.insights([stalled, declining], now: now)
        XCTAssertEqual(list.map(\.id), ["squat", "bench"])
    }

    func testHealthCheckProgressRating() {
        var input = HealthCheckInput()
        XCTAssertNil(HealthCheck.progressRating(input), "ohne genug Trainings keine Bewertung")
        input.stalledExercises = 0
        XCTAssertEqual(HealthCheck.progressRating(input)?.status, .good)
        input.stalledExercises = 1
        XCTAssertEqual(HealthCheck.progressRating(input)?.status, .ok)
        input.decliningExercises = 1
        XCTAssertEqual(HealthCheck.progressRating(input)?.status, .attention)
    }
}
