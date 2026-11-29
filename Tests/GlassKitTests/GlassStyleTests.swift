import XCTest
import CoreGraphics
import CAFilterKit
import RefractionMath
@testable import GlassKit

final class GlassStyleTests: XCTestCase {

    func testDefaultsMatchTheReferenceParameters() {
        let parameters = GlassStyle().refractionParameters
        XCTAssertEqual(parameters, RefractionParameters.reference)
    }

    func testRegularMatrixMatchesTheArticle() {
        let matrix = GlassTint.regularMatrix
        XCTAssertEqual(matrix.values, [
            1.03, -0.25, -0.03, 0, 0.13,
            -0.07, 0.85, -0.03, 0, 0.13,
            -0.07, -0.25, 1.08, 0, 0.13,
            -0.15, -0.52, -0.05, 1.27, 0,
        ])
        XCTAssertEqual(GlassTint.regular.matrix, matrix)
        XCTAssertNil(GlassTint.none.matrix)
    }

    func testPortalPaddingCoversBlurAndRefraction() {
        let style = GlassStyle()
        XCTAssertGreaterThan(style.portalPadding, style.blurRadius)
        XCTAssertGreaterThanOrEqual(style.portalPadding, style.edgeWidth)
        XCTAssertGreaterThanOrEqual(
            style.portalPadding,
            Refraction.snellOffset(
                distance: 0,
                parameters: style.refractionParameters
            )
        )
    }

    func testStyleIsSendableValueType() {
        let style = GlassStyle(cornerRadius: 12, usesPrivateAPIs: false)
        XCTAssertFalse(style.usesPrivateAPIs)
        XCTAssertEqual(style.cornerRadius, 12)
    }
}
