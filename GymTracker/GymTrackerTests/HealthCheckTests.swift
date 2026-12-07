import SwiftData
import XCTest
@testable import GymTracker

final class HealthCheckTests: XCTestCase {
    private func input(weight: Double = 80, height: Double = 180) -> HealthCheckInput {
        HealthCheckInput(age: 30, sex: .male, heightCm: height, weightKg: weight)
    }

    func testBMICategories() {
        XCTAssertEqual(HealthCheck.bmi(weightKg: 80, heightCm: 180), 24.69, accuracy: 0.01)
        XCTAssertEqual(HealthCheck.bmiRating(input(weight: 80))?.status, .good)
        XCTAssertEqual(HealthCheck.bmiRating(input(weight: 90))?.status, .ok)        // 27,8
        XCTAssertEqual(HealthCheck.bmiRating(input(weight: 110))?.status, .attention) // 34
        XCTAssertEqual(HealthCheck.bmiRating(input(weight: 58))?.status, .ok)        // 17,9
        XCTAssertNil(HealthCheck.bmiRating(HealthCheckInput()))
    }

    func testMuscularBMIIsNotPenalizedWithLowBodyFat() {
        var muscular = input(weight: 92)
        muscular.bodyFatPercent = 12
        XCTAssertEqual(HealthCheck.bmiRating(muscular)?.status, .good)
    }

    func testBloodPressureCategories() {
        func status(_ sys: Int, _ dia: Int) -> RatingStatus? {
            var value = input()
            value.systolic = sys
            value.diastolic = dia
            return HealthCheck.bloodPressureRating(value)?.status
        }
        XCTAssertEqual(status(115, 75), .good)       // optimal
        XCTAssertEqual(status(125, 82), .good)       // normal
        XCTAssertEqual(status(135, 86), .ok)         // hoch-normal
        XCTAssertEqual(status(145, 85), .attention)  // Hypertonie Grad 1
        XCTAssertEqual(status(125, 95), .attention)  // diastolisch erhöht
        XCTAssertEqual(status(85, 55), .ok)          // niedrig
        XCTAssertNil(status(0, 80))
    }

    func testRestingPulseAndWaist() {
        var value = input()
        value.restingHeartRate = 55
        XCTAssertEqual(HealthCheck.restingPulseRating(value)?.status, .good)
        value.restingHeartRate = 105
        XCTAssertEqual(HealthCheck.restingPulseRating(value)?.status, .attention)
        value.waistCm = 85     // 0,47
        XCTAssertEqual(HealthCheck.waistRating(value)?.status, .good)
        value.waistCm = 100    // 0,56
        XCTAssertEqual(HealthCheck.waistRating(value)?.status, .ok)
    }

    func testWeightTrendDependsOnGoal() {
        var value = input()
        value.weightRatePerWeek = -0.5  // −0,6 %/Woche
        value.goal = .fatLoss
        XCTAssertEqual(HealthCheck.weightTrendRating(value)?.status, .good)
        value.goal = .muscleGain
        XCTAssertEqual(HealthCheck.weightTrendRating(value)?.status, .attention)
        value.weightRatePerWeek = 0.2
        XCTAssertEqual(HealthCheck.weightTrendRating(value)?.status, .good)
    }

    func testNutritionNeedsThreeDaysAndComparesToGoals() {
        var value = input()
        value.currentGoals = NutritionGoals(calories: 2800, protein: 160, carbs: 330, fat: 80, waterMl: 2750)
        value.nutrition = NutritionSummary(loggedDays: 2, totalDays: 14, avgKcal: 2800, avgProtein: 160, avgCarbs: 300,
                                           avgFat: 80, avgWaterMl: 2750, kcalHits: 2, proteinHits: 2, waterHits: 2)
        XCTAssertTrue(HealthCheck.nutritionRatings(value).isEmpty)

        value.nutrition?.loggedDays = 10
        value.nutrition?.avgProtein = 100   // 62 % → Hinweis
        value.nutrition?.avgKcal = 2700     // −3,6 % → gut
        let ratings = Dictionary(uniqueKeysWithValues: HealthCheck.nutritionRatings(value).map { ($0.id, $0.status) })
        XCTAssertEqual(ratings["kcal"], .good)
        XCTAssertEqual(ratings["protein"], .attention)
        XCTAssertEqual(ratings["water"], .good)
    }

    func testRecommendedGoalsAndDifference() throws {
        let value = input()
        let recommended = try XCTUnwrap(HealthCheck.recommendedGoals(value))
        XCTAssertEqual(recommended, NutritionGoals.calculate(weightKg: 80, heightCm: 180, age: 30, sex: .male,
                                                             activity: .moderate, goal: .muscleGain))
        XCTAssertFalse(HealthCheck.goalsDiffer(current: recommended, recommended: recommended))
        var current = recommended
        current.protein = Int(Double(recommended.protein) * 0.8)
        XCTAssertTrue(HealthCheck.goalsDiffer(current: current, recommended: recommended))
        // Standardwerte eines neuen Profils weichen fast immer ab → Vorschlag wird angeboten.
        let defaults = NutritionGoals(calories: 2600, protein: 150, carbs: 300, fat: 75, waterMl: 3000)
        XCTAssertTrue(HealthCheck.goalsDiffer(current: defaults, recommended: recommended))
    }

    func testReportScoreAndMissing() {
        var value = input()
        value.systolic = 118
        value.diastolic = 76
        let report = HealthCheck.evaluate(value)
        XCTAssertEqual(report.score, 100)
        XCTAssertTrue(report.missing.contains("Bauchumfang"))
        XCTAssertTrue(report.missing.contains("Ruhepuls"))
        XCTAssertFalse(report.missing.contains("Blutdruck"))
        XCTAssertNil(HealthCheck.evaluate(HealthCheckInput()).score)

        value.restingHeartRate = 110
        let mixed = HealthCheck.evaluate(value)
        XCTAssertEqual(mixed.score, Int(((100.0 + 100 + 30) / 3).rounded()))
        XCTAssertEqual(mixed.topHints.first?.id, "pulse")
    }

    @MainActor
    func testInputFromStoredData() throws {
        let container = DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let now = Date()
        let profile = UserProfile()
        profile.birthDate = Calendar.gym.date(byAdding: .year, value: -30, to: now)
        profile.heightCm = 180
        profile.sex = .male
        context.insert(profile)
        let old = BodyMeasurement(date: now.addingTimeInterval(-10 * 86_400), weightKg: 82)
        old.systolic = 130
        old.diastolic = 85
        context.insert(old)
        context.insert(BodyMeasurement(date: now.addingTimeInterval(-86_400), weightKg: 80))

        let input = HealthCheckInput.make(profile: profile, measurements: [old], meals: [], water: [], sessions: [], now: now)
        XCTAssertEqual(input.age, 30)
        XCTAssertEqual(input.weightKg, 82)
        XCTAssertEqual(input.systolic, 130)

        let all = try context.fetch(FetchDescriptor<BodyMeasurement>())
        let latest = HealthCheckInput.make(profile: profile, measurements: all, meals: [], water: [], sessions: [], now: now)
        XCTAssertEqual(latest.weightKg, 80, "neuestes Gewicht")
        XCTAssertEqual(latest.diastolic, 85, "Blutdruck aus älterer Messung, wenn neuere keinen hat")
        XCTAssertNil(latest.workoutsPerWeek)
    }
}
