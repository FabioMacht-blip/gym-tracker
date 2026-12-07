import Foundation
import SceneKit

/// Echtes Anatomie-Modell (BodyParts3D, vereinfacht) aus `Resources/Anatomy.dat`.
///
/// Die Datei wird mit `tools/anatomy/build.py` aus den Original-STL-Dateien erzeugt.
/// Format (little endian, raw-deflate-komprimiert):
/// `ANAT` · UInt16 Version · UInt16 Gruppen, je Gruppe:
/// UInt8 Namenslänge, Name (UTF-8), UInt32 Punkte, UInt32 Dreiecke,
/// Float32[3·Punkte] Positionen (Meter, y oben, +z vorne), Int8[4·Punkte] Normalen,
/// UInt16- (bei < 65 536 Punkten) bzw. UInt32-Indizes.
struct AnatomyModel {
    struct Group {
        let name: String
        let vertexCount: Int
        let triangleCount: Int
        let positions: Data
        let normals: Data
        let indices: Data
        let bytesPerIndex: Int

        /// Muskelregion der App oder `nil` für Haut, Knochen und übrige Muskeln.
        var muscle: Muscle? { Muscle(rawValue: name) }

        func makeGeometry() -> SCNGeometry {
            let vertexSource = SCNGeometrySource(
                data: positions, semantic: .vertex, vectorCount: vertexCount,
                usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                dataOffset: 0, dataStride: 12
            )
            let normalSource = SCNGeometrySource(
                data: normals, semantic: .normal, vectorCount: vertexCount,
                usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4,
                dataOffset: 0, dataStride: 12
            )
            let element = SCNGeometryElement(
                data: indices, primitiveType: .triangles,
                primitiveCount: triangleCount, bytesPerIndex: bytesPerIndex
            )
            return SCNGeometry(sources: [vertexSource, normalSource], elements: [element])
        }
    }

    enum LoadError: Error {
        case missingResource, decompression, format(String)
    }

    let groups: [Group]

    var triangleCount: Int { groups.reduce(0) { $0 + $1.triangleCount } }

    /// Einmal geladenes Modell der App (thread-sicher, lazy).
    static let shared: AnatomyModel? = try? AnatomyModel.load()

    static func load(bundle: Bundle = .main) throws -> AnatomyModel {
        guard let url = bundle.url(forResource: "Anatomy", withExtension: "dat") else {
            throw LoadError.missingResource
        }
        let compressed = try Data(contentsOf: url)
        return try AnatomyModel(compressed: compressed)
    }

    init(compressed: Data) throws {
        guard let raw = try? (compressed as NSData).decompressed(using: .zlib) as Data else {
            throw LoadError.decompression
        }
        try self.init(raw: raw)
    }

    init(raw data: Data) throws {
        var reader = Reader(data: data)
        guard try reader.bytes(4) == Data("ANAT".utf8) else { throw LoadError.format("Kennung") }
        let version: UInt16 = try reader.read()
        guard version == 1 else { throw LoadError.format("Version \(version)") }
        let count: UInt16 = try reader.read()

        var groups: [Group] = []
        for _ in 0 ..< Int(count) {
            let nameLength: UInt8 = try reader.read()
            let nameData = try reader.bytes(Int(nameLength))
            guard let name = String(data: nameData, encoding: .utf8) else {
                throw LoadError.format("Name")
            }
            let rawVertexCount: UInt32 = try reader.read()
            let rawTriangleCount: UInt32 = try reader.read()
            let vertexCount = Int(rawVertexCount)
            let triangleCount = Int(rawTriangleCount)
            let positions = try reader.bytes(vertexCount * 12)
            let packedNormals = try reader.bytes(vertexCount * 4)
            let bytesPerIndex = vertexCount < 65_536 ? 2 : 4
            let indices = try reader.bytes(triangleCount * 3 * bytesPerIndex)

            // Normalen liegen als Int8 vor; SceneKit bekommt sie als Float32.
            var normals = [Float](repeating: 0, count: vertexCount * 3)
            packedNormals.withUnsafeBytes { buffer in
                let bytes = buffer.bindMemory(to: Int8.self)
                for vertex in 0 ..< vertexCount {
                    for axis in 0 ..< 3 {
                        normals[vertex * 3 + axis] = Float(bytes[vertex * 4 + axis]) / 127
                    }
                }
            }
            groups.append(Group(
                name: name,
                vertexCount: vertexCount,
                triangleCount: triangleCount,
                positions: positions,
                normals: normals.withUnsafeBufferPointer { Data(buffer: $0) },
                indices: indices,
                bytesPerIndex: bytesPerIndex
            ))
        }
        guard reader.isAtEnd else { throw LoadError.format("Restdaten") }
        self.groups = groups
    }

    private struct Reader {
        let data: Data
        var offset = 0

        var isAtEnd: Bool { offset == data.count }

        mutating func bytes(_ count: Int) throws -> Data {
            guard count >= 0, offset + count <= data.count else { throw LoadError.format("zu kurz") }
            let start = data.startIndex + offset
            offset += count
            return data.subdata(in: start ..< start + count)
        }

        mutating func read<T: FixedWidthInteger>() throws -> T {
            let chunk = try bytes(MemoryLayout<T>.size)
            return T(littleEndian: chunk.withUnsafeBytes { $0.loadUnaligned(as: T.self) })
        }
    }
}

/// Quellenangabe für das Anatomie-Modell (CC BY-SA 2.1 JP verlangt Nennung).
enum AnatomyCredits {
    static let short = "3D-Anatomie: BodyParts3D © 2008 DBCLS, CC BY-SA 2.1 JP"
    static let full = """
    3D-Körpermodell: BodyParts3D, Copyright © 2008 Life Science Integrated Database Center (DBCLS), \
    lizenziert unter CC BY-SA 2.1 Japan (creativecommons.org/licenses/by-sa/2.1/jp). \
    Für die App vereinfacht, zu Muskelregionen zusammengefasst und eingefärbt; \
    das veränderte Modell steht unter derselben Lizenz.
    """
}
