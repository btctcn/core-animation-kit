import XCTest
import CoreGraphics
@testable import MeshKit

final class MeshDeformerTests: XCTestCase {

    private var deformers: [(name: String, deform: (CGPoint) -> CGPoint)] {
        [
            ("bulge", MeshDeformer.bulge(radius: 0.5, amount: 0.4)),
            ("pinch", MeshDeformer.pinch(radius: 0.5, amount: 0.4)),
            ("wave", MeshDeformer.wave(axis: .horizontal, amplitude: 0.1, frequency: 2)),
            ("waveVertical", MeshDeformer.wave(axis: .vertical, amplitude: 0.1, frequency: 2)),
            ("cylinder", MeshDeformer.cylinder(radius: 0.35, angle: 1.2)),
            ("droplet", MeshDeformer.droplet(radius: 0.5, amount: 0.5)),
            ("fisheye", MeshDeformer.fisheye(amount: 0.5)),
        ]
    }

    func testDeformersPreserveTopologyAndStayFinite() throws {
        let rows = 6, columns = 5
        let baseline = try XCTUnwrap(MeshBuilder.grid(rows: rows, columns: columns, mode: .geometry) { $0 })

        for deformer in deformers {
            let grid = try XCTUnwrap(
                MeshBuilder.grid(rows: rows, columns: columns, mode: .geometry, deform: deformer.deform),
                deformer.name
            )
            XCTAssertEqual(grid.vertices.count, baseline.vertices.count, deformer.name)
            XCTAssertEqual(grid.faces.count, baseline.faces.count, deformer.name)
            for vertex in grid.vertices {
                XCTAssertTrue(vertex.from.x.isFinite && vertex.from.y.isFinite, deformer.name)
                XCTAssertTrue(
                    vertex.to.x.isFinite && vertex.to.y.isFinite && vertex.to.z.isFinite,
                    deformer.name
                )
            }
        }
    }

    func testDeformersActuallyMoveAtLeastOneVertex() throws {
        let rows = 8, columns = 8
        for deformer in deformers {
            let grid = try XCTUnwrap(
                MeshBuilder.grid(rows: rows, columns: columns, mode: .geometry, deform: deformer.deform),
                deformer.name
            )
            let maxDelta = grid.vertices.map { max(abs($0.from.x - $0.to.x), abs($0.from.y - $0.to.y)) }.max() ?? 0
            XCTAssertGreaterThan(maxDelta, 1e-4, "\(deformer.name) should move some vertex")
        }
    }
}
