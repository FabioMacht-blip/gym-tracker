import XCTest
@testable import GymTracker

final class BodyProgressTests: XCTestCase {
    private let calendar = Calendar.gym
    private lazy var now: Date = calendar.date(from: DateComponents(year: 2026, month: 6, day: 20, hour: 12))!

    private func monthStart(_ monthsAgo: Int) -> Date {
        let current = calendar.dateInterval(of: .month, for: now)!.start
        return calendar.date(byAdding: .month, value: -monthsAgo, to: current)!
    }

    private func day(_ monthsAgo: Int, _ day: Int) -> Date {
        calendar.date(byAdding: .day, value: day - 1, to: monthStart(monthsAgo))!.addingTimeInterval(9 * 3600)
    }

    /// Ein Gewicht pro Monat (Index 0 = vor 5 Monaten … 5 = dieser Monat).
    private func samples(_ weights: [Double], bodyFat: [Double?] = []) -> [BodySample] {
        weights.enumerated().map { index, weight in
            BodySample(
                date: day(weights.count - 1 - index, 5),
                weightKg: weight,
                bodyFatPercent: index < bodyFat.count ? bodyFat[index] : nil
            )
        }
    }

    /// `perMonth` Trainings je Monat mit Brust-Sätzen.
    private func sessions(perMonth: Int, months: Int = 6, muscle: Muscle = .chest) -> [SessionLog] {
        (0..<months).flatMap { monthsAgo in
            (0..<perMonth).map { index in
                SessionLog(date: day(monthsAgo, 1 + index), name: "A", sets: Array(repeating: SetLog(
                    key: "x", name: "Übung", weightKg: 60, reps: 8, primary: [muscle]
                ), count: 4))
            }
        }
    }

    private func input(
        _ weights: [Double], bodyFat: [Double?] = [], workouts: Int = 16, sex: Sex = .male,
        experience: Experience = .intermediate, height: Double? = 180, age: Int? = 30
    ) -> BodyProgressInput {
        BodyProgressInput(
            samples: samples(weights, bodyFat: bodyFat),
            sessions: sessions(perMonth: workouts),
            heightCm: height,
            age: age,
            sex: sex,
            experience: experience,
            now: now
        )
    }

    // MARK: Formeln

    func testDeurenbergFormula() {
        // BMI 24,69 → 1,2·24,69 + 0,23·30 − 10,8 − 5,4 ≈ 20,3 %
        let bf = BodyProgressEngine.deurenberg(weightKg: 80, heightCm: 180, age: 30, sex: .male)
        XCTAssertEqual(bf, 20.33, accuracy: 0.05)
        let female = BodyProgressEngine.deurenberg(weightKg: 80, heightCm: 180, age: 30, sex: .female)
        XCTAssertEqual(female - bf, 10.8, accuracy: 0.001)
    }

    func testFillInterpolatesGaps() {
        XCTAssertEqual(BodyProgressEngine.fill([nil, 70, nil, 74, nil]), [70, 70, 72, 74, 74])
    }

    func testNoWeightNoReport() {
        let empty = BodyProgressInput(samples: [], sessions: [], heightCm: 180, age: 30, sex: .male, experience: .beginner, now: now)
        XCTAssertNil(BodyProgressEngine.report(empty))
    }

    // MARK: Realistische Grenzen

    func testFastGainIsMostlyFat() throws {
        // +3 kg pro Monat ist viel mehr, als Muskeln schaffen.
        let report = try XCTUnwrap(BodyProgressEngine.report(input([75, 78, 81, 84, 87, 90])))
        let history = report.history
        XCTAssertEqual(history.count, 6)
        for (previous, month) in zip(history, history.dropFirst()) {
            let leanGain = month.leanKg - previous.leanKg
            XCTAssertLessThanOrEqual(leanGain, previous.weightKg * 0.0075 + 0.0001)
            XCTAssertTrue(month.leanLimited)
            XCTAssertGreaterThan(month.fatKg - previous.fatKg, 2)
        }
        XCTAssertGreaterThan(history.last!.bodyFatPercent, history.first!.bodyFatPercent + 8)
    }

    func testBeginnerGainsFasterThanAdvanced() throws {
        let weights = [75.0, 76.5, 78, 79.5, 81, 82.5]
        let beginner = try XCTUnwrap(BodyProgressEngine.report(input(weights, experience: .beginner)))
        let advanced = try XCTUnwrap(BodyProgressEngine.report(input(weights, experience: .advanced)))
        let gainBeginner = beginner.current!.leanKg - beginner.first!.leanKg
        let gainAdvanced = advanced.current!.leanKg - advanced.first!.leanKg
        XCTAssertGreaterThan(gainBeginner, gainAdvanced * 2.5)
        XCTAssertLessThan(gainBeginner, 5 * 82.5 * 0.0125 + 0.01)
    }

    func testWomenGainHalf() throws {
        let weights = [60.0, 62, 64, 66, 68, 70]
        let male = try XCTUnwrap(BodyProgressEngine.report(input(weights, sex: .male)))
        let female = try XCTUnwrap(BodyProgressEngine.report(input(weights, sex: .female)))
        let gainMale = male.current!.leanKg - male.first!.leanKg
        let gainFemale = female.current!.leanKg - female.first!.leanKg
        XCTAssertEqual(gainFemale, gainMale / 2, accuracy: 0.05)
    }

    func testNoTrainingNoMuscleGain() throws {
        let report = try XCTUnwrap(BodyProgressEngine.report(input([80, 80, 80, 80, 80, 80], workouts: 0)))
        XCTAssertEqual(report.current!.leanKg, report.first!.leanKg, accuracy: 0.001)
        XCTAssertEqual(report.current!.leanCapKg, 0)
    }

    func testRecompositionAtStableWeightWithTraining() throws {
        let report = try XCTUnwrap(BodyProgressEngine.report(input([85, 85, 85, 85, 85, 85], experience: .beginner)))
        XCTAssertGreaterThan(report.current!.leanKg, report.first!.leanKg + 1)
        XCTAssertLessThan(report.current!.fatKg, report.first!.fatKg - 1)
    }

    func testWeightLossKeepsMoreLeanWithTraining() throws {
        let weights = [90.0, 88, 86, 84, 82, 80]
        let trained = try XCTUnwrap(BodyProgressEngine.report(input(weights, workouts: 16)))
        let untrained = try XCTUnwrap(BodyProgressEngine.report(input(weights, workouts: 0)))
        let lossTrained = trained.first!.leanKg - trained.current!.leanKg
        let lossUntrained = untrained.first!.leanKg - untrained.current!.leanKg
        XCTAssertEqual(lossTrained, 10 * 0.10, accuracy: 0.01)
        XCTAssertEqual(lossUntrained, 10 * 0.25, accuracy: 0.01)
    }

    func testNaturalFFMILimit() throws {
        // Schon sehr muskulös (FFMI ~24,7) – mehr als ~25 rechnet die App nicht.
        let report = try XCTUnwrap(BodyProgressEngine.report(input(
            [88, 90, 92, 94, 96, 98], bodyFat: [9], experience: .beginner
        )))
        let ffmi = try XCTUnwrap(report.ffmi(report.current!))
        XCTAssertLessThanOrEqual(ffmi, 25.0001)
        XCTAssertEqual(report.startEstimatedWith, .measured)
    }

    func testMeasuredBodyFatIsUsedButClamped() throws {
        // Waage meldet plötzlich 5 kg mehr Magermasse in einem Monat → unrealistisch, wird begrenzt.
        let report = try XCTUnwrap(BodyProgressEngine.report(input(
            [80, 80, 80, 80, 80, 80], bodyFat: [20, 20, 13.75, nil, nil, nil]
        )))
        let months = report.history
        XCTAssertEqual(months[0].bodyFatPercent, 20, accuracy: 0.001)
        XCTAssertEqual(months[1].leanKg, months[0].leanKg, accuracy: 0.001)
        XCTAssertTrue(months[2].leanLimited)
        XCTAssertLessThanOrEqual(months[2].leanKg - months[1].leanKg, 80 * 0.0075 + 0.001)
    }

    func testStartEstimateFallbacks() throws {
        let deurenberg = try XCTUnwrap(BodyProgressEngine.report(input([80, 80, 80, 80, 80, 80])))
        XCTAssertEqual(deurenberg.startEstimatedWith, .deurenberg)
        XCTAssertEqual(deurenberg.first!.bodyFatPercent, 20.33, accuracy: 0.05)
        let typical = try XCTUnwrap(BodyProgressEngine.report(input([80, 80, 80, 80, 80, 80], height: nil)))
        XCTAssertEqual(typical.startEstimatedWith, .typical)
        XCTAssertEqual(typical.first!.bodyFatPercent, 18, accuracy: 0.001)
    }

    // MARK: Prognose

    func testForecastContinuesTrendWithinLimits() throws {
        let report = try XCTUnwrap(BodyProgressEngine.report(input([70, 72, 74, 76, 78, 80])))
        XCTAssertEqual(report.forecast.count, 3)
        XCTAssertTrue(report.forecast.allSatisfy(\.isForecast))
        let first = try XCTUnwrap(report.forecast.first)
        // Trend +2 kg/Monat wird auf 1 % des Gewichts begrenzt.
        XCTAssertEqual(first.weightKg - 80, 0.8, accuracy: 0.001)
        XCTAssertGreaterThan(first.monthStart, report.current!.monthStart)
    }

    // MARK: Form

    func testShapeGrowsTrainedMusclesAndFatLayer() throws {
        let report = try XCTUnwrap(BodyProgressEngine.report(input([75, 76, 77, 78, 79, 80], experience: .beginner)))
        let start = report.first!.shape
        let end = report.current!.shape
        XCTAssertEqual(start.muscleInflate[.chest] ?? 0, 0, accuracy: 0.00001)
        let chest = try XCTUnwrap(end.muscleInflate[.chest])
        let calves = try XCTUnwrap(end.muscleInflate[.calves])
        XCTAssertGreaterThan(chest, 0.001, "trainierte Brust wird sichtbar dicker")
        XCTAssertLessThan(chest, 0.02, "aber nur im Millimeter-Bereich")
        XCTAssertGreaterThan(chest, calves)
        XCTAssertEqual(end.scaled(5).muscleInflate[.chest] ?? 0, chest * 5, accuracy: 0.000001)
        XCTAssertNotEqual(start.key, end.key)

        let heavy = try XCTUnwrap(BodyProgressEngine.report(input([95, 95, 95, 95, 95, 95], workouts: 0, height: 170, age: 45)))
        XCTAssertGreaterThan(heavy.current!.shape.fatInflate, 0.003, "viel Fett → dicke Fettschicht")
    }
}
