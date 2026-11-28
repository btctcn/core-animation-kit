import XCTest
import CoreGraphics
import QuartzCore
@_spi(MeshKitInternal) import MeshKit

final class MeshTransformTests: XCTestCase {

    func testNonPositiveGridReturnsNil() {
        XCTAssertNil(MeshTransform.deformingGeometry(rows: 0, columns: 2) { $0 })
        XCTAssertNil(MeshTransform.deformingGeometry(rows: 2, columns: -1) { $0 })
        XCTAssertNil(MeshTransform.deformingContent(rows: 0, columns: 0) { $0 })
    }

    func testFactoryBuildsAndLayerRoundTrips() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        let mesh = try XCTUnwrap(MeshTransform.deformingGeometry(rows: 4, columns: 4) { $0 })
        XCTAssertNotNil(mesh.rawMeshObject)

        let layer = CALayer()
        layer.meshTransform = mesh
        XCTAssertNotNil(layer.meshTransform)

        layer.meshTransform = nil
        XCTAssertNil(layer.meshTransform)
    }

    func testContentModeBuilds() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        let shift: (CGPoint) -> CGPoint = { CGPoint(x: $0.x + 0.05, y: $0.y) }
        let mesh = try XCTUnwrap(MeshTransform.deformingContent(rows: 3, columns: 3, shift))
        XCTAssertNotNil(mesh.rawMeshObject)
    }

    func testSafeModeAssignmentClearsTheMesh() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        var mesh = try XCTUnwrap(MeshTransform.deformingGeometry(rows: 3, columns: 3) { $0 })
        let layer = CALayer()
        layer.meshTransform = mesh
        XCTAssertNotNil(layer.meshTransform)

        mesh.usesPrivateAPIs = false
        layer.meshTransform = mesh
        XCTAssertNil(layer.meshTransform, "a gated-off mesh must not touch the private object")
    }

    func testSubdivisionKeepsAValidObjectOrReportsUnavailable() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        let mesh = try XCTUnwrap(MeshTransform.deformingGeometry(rows: 4, columns: 4) { $0 })
        guard let subdivided = mesh.withSubdivision(1) else {
            throw XCTSkip("CAMutableMeshTransform subdivision path is unavailable on this OS")
        }
        XCTAssertNotNil(subdivided.rawMeshObject)

        let object = subdivided.rawMeshObject as? NSObject
        XCTAssertEqual(object?.value(forKey: "vertexCount") as? Int, 25)
        XCTAssertEqual(object?.value(forKey: "subdivisionSteps") as? Int, 1)
    }

    func testKeyframesCarryOneValuePerPrivateFrame() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        let identity = try XCTUnwrap(MeshTransform.deformingGeometry(rows: 2, columns: 2) { $0 })
        let bulged = try XCTUnwrap(
            MeshTransform.deformingGeometry(rows: 2, columns: 2, MeshDeformer.bulge(radius: 0.6, amount: 0.3))
        )
        let animation = MeshAnimation.keyframes([identity, bulged], duration: 1.5)

        XCTAssertEqual(animation.keyPath, "meshTransform")
        XCTAssertEqual(animation.values?.count, 2)
        XCTAssertEqual(animation.duration, 1.5)
    }
}
