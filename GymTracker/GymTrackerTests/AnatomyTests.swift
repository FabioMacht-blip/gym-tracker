import SceneKit
import XCTest
@testable import GymTracker

final class AnatomyTests: XCTestCase {
    func testModelLoadsFromBundle() throws {
        let model = try AnatomyModel.load()
        XCTAssertGreaterThan(model.triangleCount, 50_000)
        XCTAssertLessThan(model.triangleCount, 400_000)
    }

    func testEveryMuscleRegionHasGeometry() throws {
        let model = try AnatomyModel.load()
        let names = Set(model.groups.map(\.name))
        for muscle in Muscle.allCases {
            XCTAssertTrue(names.contains(muscle.rawValue), "Keine 3D-Daten für \(muscle.rawValue)")
        }
        XCTAssertTrue(names.contains("bone"))
        XCTAssertTrue(names.contains("skin"))
    }

    func testGeometryIsConsistent() throws {
        let model = try AnatomyModel.load()
        for group in model.groups {
            XCTAssertEqual(group.positions.count, group.vertexCount * 12)
            XCTAssertEqual(group.normals.count, group.vertexCount * 12)
            XCTAssertEqual(group.indices.count, group.triangleCount * 3 * group.bytesPerIndex)
            let geometry = group.makeGeometry()
            XCTAssertEqual(geometry.elements.first?.primitiveCount, group.triangleCount)
        }
    }

    func testRejectsGarbage() {
        XCTAssertThrowsError(try AnatomyModel(raw: Data("XXXX".utf8)))
    }
}
