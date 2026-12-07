import XCTest
@testable import GymTracker

final class FoodPhotoTests: XCTestCase {
    // MARK: Nährwerttabelle

    func testParsesGermanLabel() throws {
        let rows = [
            "Nährwerte  pro 100 g  pro Portion (30 g)",
            "Brennwert  1590 kJ / 380 kcal  477 kJ / 114 kcal",
            "Fett  9,0 g  2,7 g",
            "davon gesättigte Fettsäuren  1,8 g  0,5 g",
            "Kohlenhydrate  58 g  17 g",
            "davon Zucker  21 g  6,3 g",
            "Ballaststoffe  6,5 g",
            "Eiweiß  12 g  3,6 g",
            "Salz  0,40 g"
        ]
        let label = try XCTUnwrap(NutritionLabelParser.parse(rows: rows))
        XCTAssertEqual(label.kcal, 380)
        XCTAssertEqual(label.fat, 9)
        XCTAssertEqual(label.carbs, 58)
        XCTAssertEqual(label.protein, 12)
        XCTAssertEqual(label.servingGrams, 30)
        XCTAssertFalse(label.isLiquid)
        XCTAssertFalse(label.kcalFromMacros)
    }

    func testParsesEnglishDrinkLabelWithValuesOnNextRow() throws {
        let rows = [
            "Nutrition per 100 ml",
            "Energy 180 kJ / 42 kcal",
            "Fat",
            "0 g",
            "of which saturates 0 g",
            "Carbohydrate 10.6g",
            "of which sugars 10.6g",
            "Protein 0 g"
        ]
        let label = try XCTUnwrap(NutritionLabelParser.parse(rows: rows))
        XCTAssertEqual(label.kcal, 42)
        XCTAssertEqual(label.carbs ?? 0, 10.6, accuracy: 0.001)
        XCTAssertEqual(label.fat, 0)
        XCTAssertEqual(label.protein, 0)
        XCTAssertTrue(label.isLiquid)
    }

    func testOnlyKilojouleAndMacrosComputesKcal() throws {
        let fromKJ = try XCTUnwrap(NutritionLabelParser.parse(rows: ["Energie 1000 kJ", "Fett 5 g", "Eiweiß 20 g"]))
        XCTAssertEqual(fromKJ.kcal, 239)
        let fromMacros = try XCTUnwrap(NutritionLabelParser.parse(rows: ["Fett 10 g", "Kohlenhydrate 20 g", "Eiweiß 5 g"]))
        XCTAssertEqual(fromMacros.kcal, 190)
        XCTAssertTrue(fromMacros.kcalFromMacros)
    }

    func testRejectsTextThatIsNoLabel() {
        XCTAssertNil(NutritionLabelParser.parse(rows: ["Hafer Riegel", "Mit Schokolade", "Mindestens haltbar bis 12.2027"]))
        XCTAssertNil(NutritionLabelParser.parse(rows: ["Fett 250 g", "Eiweiß 300 g"]), "unmögliche Werte")
    }

    func testGramValueSkipsEnergyAndPercent() {
        XCTAssertEqual(NutritionLabelParser.gramValue(in: " 12 % 3,5 g"), 3.5)
        XCTAssertEqual(NutritionLabelParser.gramValue(in: " <0,5 g"), 0.5)
        XCTAssertEqual(NutritionLabelParser.gramValue(in: " 400 mg"), 0.4)
    }

    func testRowsGroupSeparateCells() {
        let boxes = [
            TextBox(text: "9,0 g", x: 0.6, y: 0.70, width: 0.1, height: 0.04),
            TextBox(text: "Fett", x: 0.1, y: 0.705, width: 0.1, height: 0.04),
            TextBox(text: "Eiweiß", x: 0.1, y: 0.60, width: 0.15, height: 0.04),
            TextBox(text: "12 g", x: 0.6, y: 0.598, width: 0.1, height: 0.04),
            TextBox(text: "Hafer Riegel", x: 0.1, y: 0.85, width: 0.5, height: 0.08)
        ]
        XCTAssertEqual(TextLayout.rows(boxes), ["Hafer Riegel", "Fett  9,0 g", "Eiweiß  12 g"])
        XCTAssertEqual(TextLayout.productName(boxes), "Hafer Riegel")
    }

    // MARK: Bilderkennung

    func testMatcherMapsVisionClasses() {
        let guesses = FoodPhotoMatcher.guesses([
            (identifier: "pizza", confidence: 0.82),
            (identifier: "food", confidence: 0.9),
            (identifier: "green_apple", confidence: 0.3),
            (identifier: "peanut_butter", confidence: 0.2),
            (identifier: "chair", confidence: 0.5),
            (identifier: "banana", confidence: 0.05)
        ])
        XCTAssertEqual(guesses.map(\.name), ["Pizza", "Apfel", "Erdnussbutter"])
        XCTAssertFalse(guesses[0].isCatalog)
        XCTAssertTrue(guesses[1].isCatalog)
        XCTAssertEqual(guesses[0].portionKcal, 266 * 3.5, accuracy: 0.01)
    }

    func testEveryMappingTargetExists() {
        for (identifier, name) in FoodPhotoMatcher.mapping {
            XCTAssertNotNil(FoodPhotoMatcher.food(named: name), "\(identifier) → \(name) fehlt")
        }
        XCTAssertTrue(FoodPhotoMatcher.seesFood([(identifier: "food", confidence: 0.6)]))
        XCTAssertFalse(FoodPhotoMatcher.seesFood([(identifier: "chair", confidence: 0.6)]))
    }

    /// Prüft, welche Zuordnungen Apple Vision wirklich kennt (Ausgabe im Log).
    func testMappingAgainstVisionTaxonomy() throws {
        let known = Set(FoodPhotoAnalyzer.knownClasses())
        try XCTSkipIf(known.isEmpty, "Bildklassen auf diesem Simulator nicht verfügbar")
        let keys = FoodPhotoMatcher.mapping.keys.sorted()
        let found = keys.filter { known.contains($0) }
        let missing = keys.filter { !known.contains($0) }
        print("VISION-KLASSEN gefunden: \(found.count)/\(keys.count); fehlen: \(missing.joined(separator: ", "))")
        let foodLike = known.filter { id in
            ["food", "fruit", "vegetable", "dessert", "dish", "drink", "meat", "bread", "cheese", "cake", "soup", "salad", "pasta", "berry", "nut"]
                .contains { id.contains($0) }
        }.sorted()
        print("VISION-KLASSEN mit Essen: \(foodLike.joined(separator: ", "))")
        XCTAssertGreaterThan(found.count, 0)
    }

    /// Echte Texterkennung auf einem gezeichneten Etikett (wie ein Foto der Verpackung).
    func testRecognizesRenderedLabel() async throws {
        let result = await FoodPhotoAnalyzer.analyze(SampleLabel.image())
        print("OCR-ZEILEN: \(result.rows)")
        try XCTSkipIf(result.rows.isEmpty, "Texterkennung auf diesem Simulator nicht verfügbar")
        let label = try XCTUnwrap(result.label, "Zeilen: \(result.rows)")
        XCTAssertEqual(label.kcal, 380)
        XCTAssertEqual(label.fat ?? 0, 9, accuracy: 0.01)
        XCTAssertEqual(label.carbs ?? 0, 58, accuracy: 0.01)
        XCTAssertEqual(label.protein ?? 0, 12, accuracy: 0.01)
        XCTAssertEqual(label.servingGrams, 45)
        XCTAssertEqual(result.productName, "Hafer Riegel")
    }
}
