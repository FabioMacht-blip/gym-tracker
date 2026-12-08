import XCTest
@testable import GymTracker

final class MuscleFoodRatingTests: XCTestCase {
    private func catalog(_ name: String) -> NutrientProfile {
        guard let profile = MuscleFoodRating.catalogProfile(named: name) else {
            XCTFail("\(name) fehlt im Katalog")
            return NutrientProfile(kcal: 0, protein: 0, carbs: 0, fat: 0)
        }
        return profile
    }

    private func rate(_ name: String) -> MuscleRating? { MuscleFoodRating.rate(catalog(name)) }

    func testLeanProteinIsGreat() {
        XCTAssertEqual(rate("Hähnchenbrust (roh)")?.grade, .great)
        XCTAssertEqual(rate("Skyr")?.grade, .great)
        XCTAssertEqual(rate("Magerquark")?.grade, .great)
        XCTAssertEqual(rate("Whey-Protein (Pulver)")?.score, 100)
        XCTAssertNil(rate("Skyr")?.problem)
    }

    func testEggsAndMilkAreGood() {
        XCTAssertEqual(rate("Ei")?.grade, .good)
        XCTAssertEqual(rate("Milch (1,5 %)")?.grade, .good)
    }

    func testCarbSourcesAreOkayWithLowProtein() {
        let rice = rate("Reis (gekocht)")
        XCTAssertEqual(rice?.grade, .okay)
        XCTAssertEqual(rice?.problem, .lowProtein)
        XCTAssertEqual(rate("Banane")?.grade, .okay)
    }

    func testSugaryDrinksAreWeak() {
        let cola = rate("Cola")
        XCTAssertEqual(cola?.grade, .weak)
        XCTAssertEqual(cola?.problem, .sugaryDrink)
        XCTAssertEqual(rate("Orangensaft")?.problem, .sugaryDrink)
    }

    func testSugarAndFatAreWeak() {
        let honey = rate("Honig")
        XCTAssertEqual(honey?.grade, .weak)
        XCTAssertEqual(honey?.problem, .sugar)
        let chocolate = rate("Zartbitterschokolade (70 %)")
        XCTAssertEqual(chocolate?.grade, .weak)
        XCTAssertEqual(chocolate?.problem, .mostlyFat)
    }

    func testChipsAreJunk() {
        let chips = MuscleFoodRating.rate(NutrientProfile(kcal: 536, protein: 6, carbs: 53, fat: 34, name: "Chips"))
        XCTAssertEqual(chips?.grade, .weak)
        XCTAssertEqual(chips?.problem, .junk)
    }

    func testVegetablesAreNotGreatDespiteDensity() {
        // Brokkoli hat viel Protein pro Kalorie, aber wenig pro 100 g.
        XCTAssertEqual(rate("Brokkoli")?.grade, .okay)
    }

    func testCalorieFreeIsNotRated() {
        XCTAssertNil(MuscleFoodRating.rate(NutrientProfile(kcal: 0, protein: 0, carbs: 0, fat: 0, isLiquid: true, name: "Wasser")))
        XCTAssertNil(MuscleFoodRating.rate(NutrientProfile(kcal: 0, protein: 0, carbs: 0, fat: 0, name: "Creatin")))
    }

    func testMissingKcalUsesMacros() {
        let profile = NutrientProfile(kcal: 0, protein: 25, carbs: 0, fat: 1)
        XCTAssertEqual(profile.energy, 109, accuracy: 0.01)
        XCTAssertEqual(MuscleFoodRating.rate(profile)?.grade, .great)
    }

    func testGradeThresholds() {
        XCTAssertEqual(MuscleGrade(score: 100), .great)
        XCTAssertEqual(MuscleGrade(score: 75), .great)
        XCTAssertEqual(MuscleGrade(score: 74), .good)
        XCTAssertEqual(MuscleGrade(score: 60), .good)
        XCTAssertEqual(MuscleGrade(score: 59), .okay)
        XCTAssertEqual(MuscleGrade(score: 25), .okay)
        XCTAssertEqual(MuscleGrade(score: 24), .weak)
    }

    func testCombinedMealRiceWithChickenIsGreat() {
        let combined = NutrientProfile.combine(catalog("Reis (gekocht)"), amount: 250, with: catalog("Hähnchenbrust (gebraten)"), amount: 150)
        XCTAssertEqual(combined.protein, (2.7 * 250 + 31 * 150) / 400, accuracy: 0.01)
        XCTAssertEqual(MuscleFoodRating.rate(combined)?.grade, .great)
    }

    func testNoImprovementsForGoodFood() {
        XCTAssertTrue(MuscleFoodRating.improvements(for: catalog("Skyr"), amount: 150).isEmpty)
        XCTAssertTrue(MuscleFoodRating.improvements(for: catalog("Ei"), amount: 120).isEmpty)
    }

    func testRiceGetsSavoryProteinPartners() {
        let tips = MuscleFoodRating.improvements(for: catalog("Reis (gekocht)"), amount: 250)
        let partners = tips.compactMap { tip -> String? in
            if case .addPartner(let name, _) = tip.kind { return name }
            return nil
        }
        XCTAssertEqual(partners.count, 3)
        XCTAssertFalse(partners.contains("Skyr"))
        XCTAssertTrue(partners.contains("Hähnchenbrust (gebraten)"))
        XCTAssertTrue((tips.first?.combinedGrade ?? .weak) >= .good)
        XCTAssertFalse(tips.contains { if case .smallerPortion = $0.kind { return true } else { return false } })
    }

    func testSweetCerealGetsSweetPartnersAndPortionTip() {
        let muesli = NutrientProfile(kcal: 430, protein: 8, carbs: 65, fat: 14, name: "Schoko-Müsli")
        XCTAssertEqual(MuscleFoodRating.rate(muesli)?.problem, .junk)
        let tips = MuscleFoodRating.improvements(for: muesli, amount: 60)
        XCTAssertTrue(tips.contains { $0.id == "partner-Skyr" })
        XCTAssertTrue(tips.contains { $0.kind == .smallerPortion(30) })
        XCTAssertTrue(tips.contains { $0.id == "tip-swap" })
    }

    func testColaGetsShakeHalfPortionAndZeroTip() {
        let tips = MuscleFoodRating.improvements(for: catalog("Cola"), amount: 330)
        XCTAssertTrue(tips.contains { $0.id == "partner-Whey-Protein (Pulver)" })
        XCTAssertTrue(tips.contains { $0.kind == .smallerPortion(165) })
        XCTAssertTrue(tips.contains { $0.id == "tip-zero" })
    }

    func testPortionText() {
        XCTAssertTrue(MuscleFoodRating.portionText(protein: 32).contains("genug"))
        XCTAssertTrue(MuscleFoodRating.portionText(protein: 6.5).contains("fehlen ca. 14 g"))
    }
}
