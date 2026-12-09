import UIKit
import XCTest
@testable import GymTracker

final class IllustrationTests: XCTestCase {
    func testAllIllustrationsAreInTheAssetCatalog() {
        for item in Illustration.allCases {
            XCTAssertNotNil(UIImage(named: item.rawValue), item.rawValue)
        }
    }

    func testFoodMapping() {
        let cases: [(String, Illustration)] = [
            ("Skyr", .skyr), ("Magerquark", .skyr), ("Haferflocken", .oats), ("Schoko-Müsli", .muesli),
            ("Hähnchenbrust (gebraten)", .chicken), ("Thunfisch im eigenen Saft", .chicken), ("Reis (gekocht)", .rice),
            ("Vollkornnudeln", .rice), ("Proteinriegel Cookie", .snackBar), ("Whey Protein Vanille", .shake),
            ("Banane", .banana), ("Preiselbeeren", .banana), ("Mineralwasser", .water), ("Eier", .chicken),
            ("Pizza Margherita", .cutlery)
        ]
        for (name, expected) in cases {
            XCTAssertEqual(FoodIllustration.illustration(forName: name), expected, name)
        }
        XCTAssertEqual(FoodIllustration.illustration(forName: "Pulver", isCreatine: true), .creatine)
        XCTAssertNotEqual(FoodIllustration.illustration(forName: "Preiselbeeren"), .rice, "„reis“ nur am Wortanfang")
    }
}
