import XCTest
import CoreGraphics
import RefractionMath

final class RefractionMathTests: XCTestCase {

    private let reference = RefractionParameters.reference

    // MARK: - Reference case (Lazy Var, msg_id 13)

    /// W = 19, H = 22, T₀ = 49, d = 6, p = 2.7, n₁ = 1, n₂ = 1.5
    /// → z ≈ 18.7, θ₁ ≈ 39°, θ₂ ≈ 25°, offset ≈ 17 pt.
    func testReferenceCase() {
        XCTAssertEqual(Refraction.bevelHeight(distance: 6, parameters: reference), 18.66, accuracy: 0.1)

        let theta1 = Refraction.incidentAngle(distance: 6, parameters: reference)
        XCTAssertEqual(theta1 * 180 / .pi, 38.8, accuracy: 1)

        let theta2 = Refraction.refractedAngle(incidentAngle: theta1, parameters: reference)
        XCTAssertEqual(theta2 * 180 / .pi, 24.7, accuracy: 1)

        XCTAssertEqual(Refraction.snellOffset(distance: 6, parameters: reference), 17.0, accuracy: 0.1)
        XCTAssertEqual(Refraction.offset(distance: 6, parameters: reference), 17.0, accuracy: 0.1)
    }

    func testBevelHeightSpansTheEdge() {
        XCTAssertEqual(Refraction.bevelHeight(distance: 0, parameters: reference), 0)
        XCTAssertEqual(Refraction.bevelHeight(distance: -3, parameters: reference), 0)
        XCTAssertEqual(Refraction.bevelHeight(distance: 19, parameters: reference), 22)
        XCTAssertEqual(Refraction.bevelHeight(distance: 40, parameters: reference), 22, accuracy: 0.0001)
    }

    // MARK: - Silhouette anchor

    func testOffsetIsZeroOnTheSilhouette() {
        XCTAssertEqual(Refraction.offset(distance: 0, parameters: reference), 0)
        XCTAssertEqual(Refraction.offset(distance: -1, parameters: reference), 0)
        XCTAssertEqual(Refraction.offset(distance: 19, parameters: reference), 0)
        XCTAssertEqual(Refraction.offset(distance: 30, parameters: reference), 0)
    }

    func testRimBlendOnlyTouchesTheOutermostFractionOfAPoint() {
        let blend = Refraction.defaultRimBlend
        XCTAssertEqual(
            Refraction.offset(distance: blend, parameters: reference),
            Refraction.snellOffset(distance: blend, parameters: reference),
            accuracy: 1e-9
        )
        // Inside the blend the displacement is smaller than the raw formula.
        XCTAssertLessThan(
            Refraction.offset(distance: 0.1, parameters: reference),
            Refraction.snellOffset(distance: 0.1, parameters: reference)
        )
        // The reference point is far outside the blend and unaffected.
        XCTAssertEqual(
            Refraction.offset(distance: 6, parameters: reference),
            Refraction.snellOffset(distance: 6, parameters: reference),
            accuracy: 1e-9
        )
    }

    // MARK: - Shape of the profile

    func testOffsetIsFiniteAtBothEdges() {
        for distance in [CGFloat(-5), 0, 0.0001, 9.5, 18.999, 19, 25] {
            XCTAssertTrue(
                Refraction.offset(distance: distance, parameters: reference).isFinite,
                "offset(\(distance)) must be finite"
            )
        }
        // The unmodified formula is finite too, including its vertical-tangent
        // limit at the silhouette.
        XCTAssertTrue(Refraction.snellOffset(distance: 0, parameters: reference).isFinite)
        XCTAssertEqual(
            Refraction.snellOffset(distance: 0, parameters: reference),
            54.78,
            accuracy: 0.2
        )
    }

    func testOffsetDecreasesFromTheEdgeInward() {
        var previous = Refraction.offset(
            distance: Refraction.defaultRimBlend,
            parameters: reference
        )
        var distance = Refraction.defaultRimBlend
        while distance < reference.edgeWidth {
            distance += 0.01
            let next = Refraction.offset(distance: distance, parameters: reference)
            XCTAssertLessThanOrEqual(next, previous + 1e-9, "not monotone at d = \(distance)")
            previous = next
        }
    }

    func testOffsetIsStrongestNearTheEdge() {
        let near = Refraction.offset(distance: 2, parameters: reference)
        let middle = Refraction.offset(distance: 8, parameters: reference)
        let deep = Refraction.offset(distance: 14, parameters: reference)
        XCTAssertGreaterThan(near, middle)
        XCTAssertGreaterThan(middle, deep)
        XCTAssertGreaterThan(deep, 0)
    }

    // MARK: - Degenerate input

    func testUnusableParametersReturnZero() {
        var broken = reference
        broken.edgeWidth = 0
        XCTAssertEqual(Refraction.offset(distance: 5, parameters: broken), 0)
        XCTAssertEqual(Refraction.snellOffset(distance: 5, parameters: broken), 0)

        broken = reference
        broken.falloffPower = 0
        XCTAssertEqual(Refraction.offset(distance: 5, parameters: broken), 0)

        broken = reference
        broken.glassIOR = 0
        XCTAssertEqual(Refraction.offset(distance: 5, parameters: broken), 0)
    }

    func testTotalInternalReflectionClampsToGrazing() {
        var dense = reference
        dense.incidentMediumIOR = 2
        dense.glassIOR = 1
        let theta2 = Refraction.refractedAngle(incidentAngle: 1.0, parameters: dense)
        XCTAssertEqual(theta2, .pi / 2, accuracy: 1e-9)
        XCTAssertTrue(Refraction.snellOffset(distance: 3, parameters: dense).isFinite)
    }

    func testStrongerIORShiftsFurther() {
        var strong = reference
        strong.glassIOR = 1.8
        XCTAssertGreaterThan(
            Refraction.snellOffset(distance: 6, parameters: strong),
            Refraction.snellOffset(distance: 6, parameters: reference)
        )
    }
}
