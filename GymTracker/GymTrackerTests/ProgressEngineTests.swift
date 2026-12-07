import XCTest
@testable import GymTracker

final class ProgressEngineTests: XCTestCase {
    private let calendar = Calendar.gym

    private var now: Date {
        var components = DateComponents()
        components.year = 2026; components.month = 6; components.day = 18; components.hour = 12
        return calendar.date(from: components)!
    }

    private func daysAgo(_ days: Int, hour: Int = 18) -> Date {
        let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    private func bench(_ kg: Double, _ reps: Int) -> SetLog {
        SetLog(key: "bench", name: "Bankdrücken", weightKg: kg, reps: reps, primary: [.chest], secondary: [.triceps])
    }

    private func pullup(_ reps: Int) -> SetLog {
        SetLog(key: "pullup", name: "Klimmzüge", weightKg: 0, reps: reps, primary: [.lats], secondary: [.biceps])
    }

    // MARK: Übungsverlauf

    func testHistoryMarksRecordsAndBestValues() throws {
        let logs = [
            SessionLog(date: daysAgo(40), name: "A", sets: [bench(60, 10), bench(60, 9), pullup(6)]),
            SessionLog(date: daysAgo(30), name: "A", sets: [bench(70, 5), pullup(8)]),          // 1RM 81,7 > 80 → Rekord
            SessionLog(date: daysAgo(20), name: "A", sets: [bench(65, 8), pullup(7)]),          // 1RM 82,3 → Rekord
            SessionLog(date: daysAgo(10), name: "A", sets: [bench(80, 1), bench(60, 12)])        // 1RM 84 (60×12) → Rekord
        ]
        let histories = ExerciseHistoryEngine.histories(logs)
        XCTAssertEqual(histories.map(\.key), ["bench", "pullup"], "zuletzt trainierte zuerst")

        let benchHistory = try XCTUnwrap(histories.first { $0.key == "bench" })
        XCTAssertEqual(benchHistory.kind, .weighted)
        XCTAssertEqual(benchHistory.days.count, 4)
        XCTAssertEqual(benchHistory.days.map(\.isRecord), [false, true, true, true])
        XCTAssertEqual(benchHistory.heaviestDay?.topWeight, 80)
        XCTAssertEqual(benchHistory.bestE1RMDay?.bestE1RM ?? 0, 84, accuracy: 0.01)
        XCTAssertEqual(benchHistory.mostRepsDay?.maxReps, 12)
        XCTAssertEqual(benchHistory.totalSets, 6)
        XCTAssertEqual(benchHistory.bestText, "60 kg × 12")

        let pullHistory = try XCTUnwrap(histories.first { $0.key == "pullup" })
        XCTAssertEqual(pullHistory.kind, .bodyweight)
        XCTAssertEqual(pullHistory.mainMetric, .reps)
        XCTAssertEqual(pullHistory.days.map(\.isRecord), [false, true, false])
        XCTAssertEqual(ExerciseMetric.available(for: pullHistory.kind), [.reps])
    }

    func testChangeComparesFirstAndLastFourWeeks() throws {
        let logs = (0..<10).map { week in
            SessionLog(date: daysAgo(70 - week * 7), name: "A", sets: [bench(60 + Double(week) * 2.5, 1)])
        }
        let history = try XCTUnwrap(ExerciseHistoryEngine.history(for: "bench", logs: logs))
        // Erste 4 Wochen: bestes 1RM 67,5 (Woche 3); letzte 4 Wochen: 82,5.
        XCTAssertEqual(history.change ?? 0, 15, accuracy: 0.01)

        let short = [SessionLog(date: daysAgo(3), name: "A", sets: [bench(60, 5)])]
        XCTAssertNil(ExerciseHistoryEngine.history(for: "bench", logs: short)?.change)
    }

    func testRecentRecordsAreNewestFirstWithGain() {
        let logs = [
            SessionLog(date: daysAgo(30), name: "A", sets: [bench(60, 1), pullup(5)]),
            SessionLog(date: daysAgo(21), name: "B", sets: [pullup(7)]),
            SessionLog(date: daysAgo(20), name: "A", sets: [bench(62.5, 1)]),
            SessionLog(date: daysAgo(5), name: "A", sets: [bench(65, 1)])
        ]
        let histories = ExerciseHistoryEngine.histories(logs)
        let events = ExerciseHistoryEngine.recentRecords(histories, since: daysAgo(25))
        XCTAssertEqual(events.map(\.history.key), ["bench", "bench", "pullup"])
        XCTAssertEqual(events.first?.gain ?? 0, 2.5, accuracy: 0.01)
        XCTAssertEqual(events.last?.gain ?? 0, 2, accuracy: 0.01)
    }

    func testHistoryRangeFiltersDays() throws {
        let logs = [
            SessionLog(date: daysAgo(200), name: "A", sets: [bench(50, 5)]),
            SessionLog(date: daysAgo(100), name: "A", sets: [bench(55, 5)]),
            SessionLog(date: daysAgo(10), name: "A", sets: [bench(60, 5)])
        ]
        let history = try XCTUnwrap(ExerciseHistoryEngine.history(for: "bench", logs: logs))
        XCTAssertEqual(history.days(in: .months3, now: now).count, 1)
        XCTAssertEqual(history.days(in: .months6, now: now).count, 2)
        XCTAssertEqual(history.days(in: .all, now: now).count, 3)
    }

    // MARK: Körperwerte

    func testBodyTrendSmoothsAndMeasuresChange() throws {
        // 40 Tage, jeden 2. Tag gewogen: Trend +0,05 kg/Tag, abwechselnd ±0,5 Schwankung.
        let values: [(date: Date, value: Double)] = stride(from: 40, through: 0, by: -2).enumerated().map { index, day in
            (date: daysAgo(day, hour: 7), value: 75 + Double(40 - day) * 0.05 + (index % 2 == 0 ? 0.5 : -0.5))
        }
        let points = BodyTrend.points(values)
        XCTAssertEqual(points.count, 21)
        // Durchschnitt schwankt deutlich weniger als die Rohwerte.
        let rawJumps = zip(points, points.dropFirst()).map { abs($1.value - $0.value) }.max() ?? 0
        let avgJumps = zip(points, points.dropFirst()).map { abs($1.average - $0.average) }.max() ?? 0
        XCTAssertLessThan(avgJumps, rawJumps / 2)

        let change = try XCTUnwrap(BodyTrend.change(points, days: 30))
        XCTAssertEqual(change, 1.5, accuracy: 0.4)
        let rate = try XCTUnwrap(BodyTrend.weeklyRate(points))
        XCTAssertEqual(rate, 0.35, accuracy: 0.15)

        XCTAssertNil(BodyTrend.change(Array(points.suffix(2))))
    }

    // MARK: Ernährung

    func testNutritionSummaryCountsOnlyLoggedDays() {
        let goals = NutritionGoalsInput(kcal: 2500, protein: 150, carbs: 300, fat: 70, waterMl: 3000)
        let all: [DayNutrition] = [
            DayNutrition(day: calendar.startOfDay(for: daysAgo(1)), kcal: 2450, protein: 160, waterMl: 3200, carbs: 300, fat: 70),
            DayNutrition(day: calendar.startOfDay(for: daysAgo(2)), kcal: 3000, protein: 120, waterMl: 2000, carbs: 380, fat: 90),
            DayNutrition(day: calendar.startOfDay(for: daysAgo(3)), kcal: 0, protein: 0, waterMl: 3000),
            DayNutrition(day: calendar.startOfDay(for: daysAgo(20)), kcal: 2500, protein: 150, waterMl: 3000)
        ]
        let days = NutritionHistory.days(all, lastDays: 7, now: now)
        XCTAssertEqual(days.count, 3)
        let summary = NutritionHistory.summary(days, totalDays: 7, goals: goals)
        XCTAssertEqual(summary.loggedDays, 2)
        XCTAssertEqual(summary.avgKcal, 2725, accuracy: 0.01)
        XCTAssertEqual(summary.kcalHits, 1)
        XCTAssertEqual(summary.proteinHits, 1)
        XCTAssertEqual(summary.waterHits, 2)
        let shares = summary.macroShares
        XCTAssertEqual(shares.protein + shares.carbs + shares.fat, 1, accuracy: 0.001)
    }

    func testNutritionWeeksAverageLoggedDays() {
        let monday = calendar.startOfWeek(for: now)
        let lastWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: monday)!
        let all = [
            DayNutrition(day: lastWeek, kcal: 2000, protein: 100, waterMl: 0),
            DayNutrition(day: calendar.date(byAdding: .day, value: 1, to: lastWeek)!, kcal: 3000, protein: 200, waterMl: 0)
        ]
        let weeks = NutritionHistory.weeks(all, count: 3, now: now)
        XCTAssertEqual(weeks.count, 3)
        XCTAssertEqual(weeks.last?.avgKcal ?? 0, 2500, accuracy: 0.01)
        XCTAssertEqual(weeks.last?.loggedDays, 2)
        XCTAssertEqual(weeks.first?.loggedDays, 0)
    }

    // MARK: Muskeln

    func testRecoveryDependsOnTimeAndVolume() {
        let heavy = SessionLog(date: now.addingTimeInterval(-36 * 3600), name: "A",
                               sets: Array(repeating: bench(80, 8), count: 10))
        let status = MuscleInsights.recovery(for: .chest, logs: [heavy], now: now)
        // Brust: 72 h × 1,25 (10 Sätze) = 90 h → nach 36 h 40 %.
        XCTAssertEqual(status.fraction, 0.4, accuracy: 0.01)
        XCTAssertEqual(status.hoursLeft, 54, accuracy: 0.5)
        XCTAssertEqual(status.title, "Erholt sich")

        // Trizeps nur sekundär: 10 × 0,5 = 5 Sätze → 48 h; nach 36 h 75 %.
        let triceps = MuscleInsights.recovery(for: .triceps, logs: [heavy], now: now)
        XCTAssertEqual(triceps.fraction, 0.75, accuracy: 0.01)
        XCTAssertEqual(triceps.title, "Fast erholt")

        let untouched = MuscleInsights.recovery(for: .calves, logs: [heavy], now: now)
        XCTAssertNil(untouched.hoursSince)
        XCTAssertEqual(untouched.fraction, 1)

        let old = SessionLog(date: now.addingTimeInterval(-5 * 86_400), name: "A", sets: [bench(80, 8)])
        XCTAssertEqual(MuscleInsights.recovery(for: .chest, logs: [old], now: now).title, "Erholt")
    }

    func testWeeklySetsPerMuscle() {
        let monday = calendar.startOfWeek(for: now)
        let logs = [
            SessionLog(date: monday.addingTimeInterval(3600 * 18), name: "A", sets: [bench(60, 8), bench(60, 8)]),
            SessionLog(date: monday.addingTimeInterval(-86_400 * 3), name: "A", sets: [bench(60, 8)])
        ]
        let weeks = MuscleInsights.weeklySets(for: .chest, logs: logs, weeks: 3, now: now)
        XCTAssertEqual(weeks.map(\.sets), [0, 1, 2])
        XCTAssertEqual(MuscleInsights.weeklySets(for: .triceps, logs: logs, weeks: 1, now: now).first?.sets, 1)
    }
}
