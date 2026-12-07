import XCTest
@testable import GymTracker

final class MotivationTests: XCTestCase {
    private let calendar = Calendar.gym

    /// Donnerstag einer festen Woche, 12 Uhr.
    private var now: Date {
        var components = DateComponents()
        components.year = 2026; components.month = 6; components.day = 18; components.hour = 12
        return calendar.date(from: components)!
    }

    private func record(weeksAgo: Int, day: Int, volume: Double = 5000, records: Int = 0, hour: Int = 18, minutes: Double = 60) -> WorkoutRecord {
        let monday = calendar.startOfWeek(for: now)
        let weekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: monday)!
        let date = calendar.date(byAdding: .day, value: day, to: weekStart)!
        let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date)!
        return WorkoutRecord(start: start, end: start.addingTimeInterval(minutes * 60), volume: volume, sets: 15,
                             records: records, muscleSets: [.chest: 6, .lats: 6], exerciseSets: ["Bankdrücken": 5])
    }

    private func weeks(_ range: ClosedRange<Int>, perWeek: Int) -> [WorkoutRecord] {
        range.flatMap { weeksAgo in (0..<perWeek).map { record(weeksAgo: weeksAgo, day: $0) } }
    }

    // MARK: Serie

    func testStreakCountsCompletedWeeks() {
        let input = MotivationInput(now: now, records: weeks(1...5, perWeek: 3), weeklyGoal: 3)
        let streak = StreakEngine.status(input)
        XCTAssertEqual(streak.current, 5)
        XCTAssertEqual(streak.best, 5)
        XCTAssertTrue(streak.isAtRisk)
        XCTAssertEqual(streak.remainingThisWeek, 3)
        XCTAssertEqual(streak.daysLeftThisWeek, 4)
    }

    func testCurrentWeekExtendsStreakOnceGoalReached() {
        let records = weeks(1...2, perWeek: 2) + [record(weeksAgo: 0, day: 0), record(weeksAgo: 0, day: 1)]
        let streak = StreakEngine.status(MotivationInput(now: now, records: records, weeklyGoal: 2))
        XCTAssertEqual(streak.current, 3)
        XCTAssertFalse(streak.isAtRisk)
    }

    func testJokerSavesMissedWeek() {
        // 4 Wochen geschafft (→ 2 Joker), zwei verpasst (beide Joker retten), 2 geschafft
        let records = weeks(5...8, perWeek: 2) + weeks(1...2, perWeek: 2) + [record(weeksAgo: 4, day: 0)]
        let streak = StreakEngine.status(MotivationInput(now: now, records: records, weeklyGoal: 2))
        XCTAssertEqual(streak.current, 6, "Joker-Wochen zählen nicht, brechen die Serie aber nicht")
        XCTAssertEqual(streak.weeks.filter { $0.state == .joker }.count, 2)
        XCTAssertEqual(streak.jokers, 0)
    }

    func testStreakBreaksWithoutJoker() {
        let records = weeks(6...7, perWeek: 2) + weeks(1...2, perWeek: 2)
        let streak = StreakEngine.status(MotivationInput(now: now, records: records, weeklyGoal: 2))
        XCTAssertEqual(streak.current, 2)
        XCTAssertEqual(streak.best, 2)
    }

    func testJokerEarnedEveryFourWeeks() {
        let streak = StreakEngine.status(MotivationInput(now: now, records: weeks(1...8, perWeek: 1), weeklyGoal: 1))
        XCTAssertEqual(streak.jokers, StreakStatus.maxJokers)
    }

    // MARK: Abzeichen

    func testMilestoneBadges() {
        let records = weeks(1...10, perWeek: 3)
        let input = MotivationInput(now: now, records: records, weeklyGoal: 3)
        let badges = BadgeEngine.evaluate(input, streak: StreakEngine.status(input))
        let byID = Dictionary(uniqueKeysWithValues: badges.map { ($0.id, $0) })
        XCTAssertNotNil(byID["workouts-1"]?.earnedAt)
        XCTAssertNotNil(byID["workouts-25"]?.earnedAt)
        XCTAssertNil(byID["workouts-50"]?.earnedAt)
        XCTAssertEqual(byID["workouts-50"]?.progress ?? 0, 0.6, accuracy: 0.001)
        XCTAssertNotNil(byID["volume-100"]?.earnedAt, "30 × 5 t = 150 t")
        XCTAssertNotNil(byID["streak-8"]?.earnedAt)
        XCTAssertNil(byID["streak-12"]?.earnedAt)
        XCTAssertNotNil(byID["perfect-week"]?.earnedAt)
    }

    func testHabitAndRecordBadges() {
        var records = weeks(1...2, perWeek: 2)
        records += (0..<5).map { record(weeksAgo: 3, day: $0, hour: 6) }
        records.append(record(weeksAgo: 4, day: 0, records: 3, minutes: 95))
        let input = MotivationInput(now: now, records: records, weeklyGoal: 2)
        let badges = BadgeEngine.evaluate(input, streak: StreakEngine.status(input))
        let earned = Set(badges.filter(\.isEarned).map(\.id))
        XCTAssertTrue(earned.contains("early-bird"))
        XCTAssertTrue(earned.contains("record-day"))
        XCTAssertTrue(earned.contains("records-1"))
        XCTAssertTrue(earned.contains("marathon"))
        XCTAssertFalse(earned.contains("night-owl"))
    }

    func testNutritionStreakBadge() {
        let today = calendar.startOfDay(for: now)
        let days = (1...8).map { offset in
            DayNutrition(day: calendar.date(byAdding: .day, value: -offset, to: today)!, kcal: 2500, protein: 170, waterMl: 1000)
        }
        let input = MotivationInput(now: now, records: [], weeklyGoal: 3, proteinGoal: 160, waterGoalMl: 3000, nutrition: days)
        let badges = BadgeEngine.evaluate(input, streak: StreakEngine.status(input))
        XCTAssertTrue(badges.first { $0.id == "protein-7" }?.isEarned ?? false)
        XCTAssertFalse(badges.first { $0.id == "water-7" }?.isEarned ?? true)
    }

    // MARK: Challenge, Trends, Rückblick

    func testChallengeWithoutHistoryUsesWeeklyGoal() {
        let challenge = ChallengeEngine.challenge(for: now, input: MotivationInput(now: now, records: [], weeklyGoal: 3))
        XCTAssertEqual(challenge.kind, .workouts)
        XCTAssertEqual(challenge.target, 12)
        XCTAssertFalse(challenge.isCompleted)
    }

    func testChallengeIsTenPercentAboveRecentMonths() {
        let input = MotivationInput(now: now, records: weeks(1...16, perWeek: 3), weeklyGoal: 3)
        let challenge = ChallengeEngine.challenge(for: now, input: input)
        XCTAssertGreaterThan(challenge.target, 0)
        XCTAssertLessThanOrEqual(challenge.fraction, 1)
    }

    func testTrendsNeedFourWeeks() {
        XCTAssertTrue(TrendEngine.trends(MotivationInput(now: now, records: weeks(1...2, perWeek: 3), weeklyGoal: 3)).isEmpty)
        let trends = TrendEngine.trends(MotivationInput(now: now, records: weeks(1...20, perWeek: 3), weeklyGoal: 3))
        XCTAssertEqual(trends.count, 4)
        XCTAssertTrue(trends.allSatisfy(\.isUp), "Gleichmäßiges Training = kein Abwärtstrend")
    }

    func testRecapSummarizesMonth() {
        let input = MotivationInput(now: now, records: weeks(1...12, perWeek: 3), weeklyGoal: 3)
        let previous = calendar.date(byAdding: .month, value: -1, to: now)!
        let recap = RecapEngine.recap(for: previous, input: input)
        XCTAssertNotNil(recap)
        XCTAssertGreaterThan(recap?.workouts ?? 0, 8)
        XCTAssertEqual(recap?.favoriteExercise?.name, "Bankdrücken")
        XCTAssertFalse(RecapEngine.availableMonths(input).isEmpty)
    }

    func testVolumeComparison() {
        XCTAssertEqual(VolumeComparison.text(for: 12_000), "So viel wie 2 Elefanten")
        XCTAssertNil(VolumeComparison.text(for: 10))
    }
}
