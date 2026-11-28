import XCTest
import CoreGraphics
@testable import MeshKit

final class MeshBuilderTests: XCTestCase {

    /// The private ObjC encodings are `{CAMeshVertex={CGPoint}{CAPoint3D}}` (40
    /// bytes) and `{CAMeshFace=[4I][4f]}` (32 bytes). A 2D `to` shifts every
    /// vertex and shatters the render.
    func testStructLayoutMatchesObjCEncoding() {
        XCTAssertEqual(MemoryLayout<MeshPoint3D>.size, 24)
        XCTAssertEqual(MemoryLayout<MeshVertex>.size, 40)
        XCTAssertEqual(MemoryLayout<MeshVertex>.stride, 40)
        XCTAssertEqual(MemoryLayout<MeshFace>.size, 32)
        XCTAssertEqual(MemoryLayout<MeshFace>.stride, 32)
    }

    func testGridVertexAndFaceCounts() throws {
        for (rows, columns) in [(1, 1), (2, 3), (4, 4), (5, 2)] {
            let grid = try XCTUnwrap(
                MeshBuilder.grid(rows: rows, columns: columns, mode: .geometry) { $0 }
            )
            XCTAssertEqual(grid.rows, rows)
            XCTAssertEqual(grid.columns, columns)
            XCTAssertEqual(grid.vertices.count, (rows + 1) * (columns + 1))
            XCTAssertEqual(grid.faces.count, rows * columns)
        }
    }

    func testFaceIndicesAreInRangeAndDistinct() throws {
        let grid = try XCTUnwrap(MeshBuilder.grid(rows: 3, columns: 4, mode: .geometry) { $0 })
        let vertexCount = UInt32(grid.vertices.count)
        for face in grid.faces {
            let indices = [face.indices.0, face.indices.1, face.indices.2, face.indices.3]
            for index in indices {
                XCTAssertLessThan(index, vertexCount)
            }
            XCTAssertEqual(Set(indices).count, 4, "a quad must reference four distinct vertices")
            XCTAssertEqual(face.w.0, 0)
            XCTAssertEqual(face.w.1, 0)
            XCTAssertEqual(face.w.2, 0)
            XCTAssertEqual(face.w.3, 0)
        }
    }

    func testGeometryModeStartsFromTheNormalizedGrid() throws {
        let grid = try XCTUnwrap(MeshBuilder.grid(rows: 2, columns: 2, mode: .geometry) { $0 })
        for vertex in grid.vertices {
            XCTAssertTrue((0...1).contains(vertex.from.x))
            XCTAssertTrue((0...1).contains(vertex.from.y))
            XCTAssertEqual(vertex.from.x, vertex.to.x, accuracy: 1e-12)
            XCTAssertEqual(vertex.from.y, vertex.to.y, accuracy: 1e-12)
            XCTAssertEqual(vertex.to.z, 0)
        }
    }

    func testContentModeKeepsTheContourInPlace() throws {
        let shift: (CGPoint) -> CGPoint = { CGPoint(x: $0.x + 0.1, y: $0.y) }
        let grid = try XCTUnwrap(MeshBuilder.grid(rows: 2, columns: 2, mode: .content, deform: shift))
        for vertex in grid.vertices {
            XCTAssertTrue((0...1).contains(vertex.to.x))
            XCTAssertTrue((0...1).contains(vertex.to.y))
            XCTAssertEqual(vertex.from.x, vertex.to.x + 0.1, accuracy: 1e-12)
        }
    }

    func testNonPositiveGridReturnsNil() {
        XCTAssertNil(MeshBuilder.grid(rows: 0, columns: 3, mode: .geometry) { $0 })
        XCTAssertNil(MeshBuilder.grid(rows: 3, columns: 0, mode: .geometry) { $0 })
        XCTAssertNil(MeshBuilder.grid(rows: -1, columns: 2, mode: .geometry) { $0 })
    }
}
