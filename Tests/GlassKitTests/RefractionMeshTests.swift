import XCTest
import CoreGraphics
import MeshKit
import RefractionMath
@testable import GlassKit

final class RefractionMeshTests: XCTestCase {

    private let shapeSize = CGSize(width: 120, height: 80)
    private let cornerRadius: CGFloat = 16

    private func field(scale: CGFloat = 1) -> RefractionField {
        RefractionField(
            parameters: .reference,
            shapeSize: shapeSize,
            cornerRadius: cornerRadius,
            offsetScale: scale
        )
    }

    func testSixPointsFromTheLeftEdgeShiftsInwardByTheReferenceOffset() {
        let displacement = field().displacement(at: CGPoint(x: 6, y: 40))
        XCTAssertEqual(
            displacement.x,
            Refraction.offset(distance: 6, parameters: .reference),
            accuracy: 0.1
        )
        XCTAssertEqual(displacement.y, 0, accuracy: 0.05)
    }

    func testDisplacementPointsTowardsTheCentreOnEveryEdge() {
        let field = field()
        // Left, right, top, bottom, six points inside the contour.
        let probes: [(CGPoint, CGVector)] = [
            (CGPoint(x: 6, y: 40), CGVector(dx: 1, dy: 0)),
            (CGPoint(x: 114, y: 40), CGVector(dx: -1, dy: 0)),
            (CGPoint(x: 60, y: 6), CGVector(dx: 0, dy: 1)),
            (CGPoint(x: 60, y: 74), CGVector(dx: 0, dy: -1)),
        ]
        for (point, direction) in probes {
            let displacement = field.displacement(at: point)
            let alongEdgeNormal = displacement.x * direction.dx + displacement.y * direction.dy
            let acrossEdge = displacement.x * -direction.dy + displacement.y * direction.dx
            XCTAssertGreaterThan(alongEdgeNormal, 1, "must move inward at \(point)")
            XCTAssertEqual(acrossEdge, 0, accuracy: 0.05, "must not slide along the edge at \(point)")
        }
    }

    func testCentreAndOutsideDoNotMove() {
        XCTAssertEqual(field().displacement(at: CGPoint(x: 60, y: 40)), .zero)
        XCTAssertEqual(field().displacement(at: CGPoint(x: -4, y: 40)), .zero)
        XCTAssertEqual(field().displacement(at: CGPoint(x: 127, y: 40)), .zero)
    }

    func testOffsetScaleScalesTheShift() {
        let normal = field().displacement(at: CGPoint(x: 6, y: 40)).x
        let stronger = field(scale: 1.25).displacement(at: CGPoint(x: 6, y: 40)).x
        XCTAssertEqual(stronger, normal * 1.25, accuracy: 0.01)
    }

    func testMeshSamplesTheExpectedFromPoint() throws {
        try XCTSkipUnless(MeshTransform.isAvailable, "CAMeshTransform is unavailable on this OS")

        let padding = GlassStyle().portalPadding
        let canvas = CGSize(
            width: shapeSize.width + 2 * padding,
            height: shapeSize.height + 2 * padding
        )
        let mesh = GlassRefraction.mesh(
            field: field(),
            canvasSize: canvas,
            shapeOrigin: CGPoint(x: padding, y: padding),
            rows: 24,
            columns: 24
        )
        XCTAssertNotNil(mesh)

        // A vertex six points inside the left edge samples a point deeper
        // inside by the reference offset, and its y stays put.
        let normalized = CGPoint(
            x: (padding + 6) / canvas.width,
            y: (padding + 40) / canvas.height
        )
        let from = GlassRefraction.deformedNormalizedPoint(
            normalized,
            field: field(),
            canvasSize: canvas,
            shapeOrigin: CGPoint(x: padding, y: padding)
        )
        let fromPoint = CGPoint(x: from.x * canvas.width, y: from.y * canvas.height)
        XCTAssertEqual(
            fromPoint.x - (padding + 6),
            Refraction.offset(distance: 6, parameters: .reference),
            accuracy: 0.1
        )
        XCTAssertEqual(fromPoint.y - (padding + 40), 0, accuracy: 0.05)
    }

    func testMeshIsNilForAnEmptyCanvas() {
        XCTAssertNil(
            GlassRefraction.mesh(
                field: field(),
                canvasSize: .zero,
                shapeOrigin: .zero
            )
        )
    }

    func testRimIsBrightestOnTheContourAndFadesInward() {
        let size = CGSize(width: 100, height: 60)
        let band: CGFloat = 8
        let contour = GlassRim.alpha(
            at: CGPoint(x: 50, y: 0.5),
            size: size,
            cornerRadius: 12,
            band: band
        )
        let inward = GlassRim.alpha(
            at: CGPoint(x: 50, y: 6),
            size: size,
            cornerRadius: 12,
            band: band
        )
        let centre = GlassRim.alpha(
            at: CGPoint(x: 50, y: 30),
            size: size,
            cornerRadius: 12,
            band: band
        )
        let outside = GlassRim.alpha(
            at: CGPoint(x: 50, y: -2),
            size: size,
            cornerRadius: 12,
            band: band
        )
        XCTAssertGreaterThan(contour, 0)
        XCTAssertGreaterThan(contour, inward)
        XCTAssertEqual(centre, 0)
        XCTAssertEqual(outside, 0)
    }

    func testRimFadesTowardTheVerticalSides() {
        let size = CGSize(width: 100, height: 60)
        let top = GlassRim.alpha(at: CGPoint(x: 50, y: 0.5), size: size, cornerRadius: 12, band: 8)
        let left = GlassRim.alpha(at: CGPoint(x: 0.5, y: 30), size: size, cornerRadius: 12, band: 8)
        XCTAssertGreaterThan(top, left)
    }

    func testRimImageRejectsADegenerateSize() {
        XCTAssertNil(GlassRim.image(size: .zero, cornerRadius: 0, band: 4))
        XCTAssertNotNil(GlassRim.image(size: CGSize(width: 40, height: 20), cornerRadius: 6, band: 4))
    }
}
