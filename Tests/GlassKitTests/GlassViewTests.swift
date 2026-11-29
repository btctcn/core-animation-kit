#if canImport(UIKit)
import XCTest
import UIKit
import PortalKit
import CAFilterKit
import MeshKit
@testable import GlassKit

@MainActor
final class GlassViewTests: XCTestCase {

    private func makeGlass(
        style: GlassStyle = GlassStyle(),
        source: UIView? = UIView()
    ) -> GlassView {
        let glass = GlassView(style: style, backgroundSource: source)
        glass.frame = CGRect(x: 0, y: 0, width: 220, height: 140)
        glass.layoutIfNeeded()
        return glass
    }

    func testDefaultStyleBuildsTheFullStack() {
        let glass = makeGlass()

        if PortalView.isAvailable && LayerFilter.isAvailable {
            XCTAssertEqual(glass.debugPortalCount, 3, "aberration builds three channel passes")
            XCTAssertEqual(glass.debugFilterCount, 4, "three isolations plus one tint")
        } else {
            XCTAssertEqual(glass.debugPortalCount, 0)
            XCTAssertEqual(glass.debugFilterCount, 0)
        }

        if MeshTransform.isAvailable {
            XCTAssertTrue(glass.debugHasRefractionMesh)
        }
        if BackdropBlur.isAvailable {
            XCTAssertEqual(glass.debugBlurLayerCount, 2, "uniform + edge blur")
        }
        XCTAssertEqual(glass.debugRimLayerCount, 1)
        XCTAssertFalse(glass.debugUsesSafePath)
    }

    func testSafePathNeverTouchesThePrivateStack() {
        var style = GlassStyle()
        style.usesPrivateAPIs = false
        let glass = makeGlass(style: style)

        XCTAssertEqual(glass.debugPortalCount, 0)
        XCTAssertEqual(glass.debugFilterCount, 0)
        XCTAssertEqual(glass.debugBlurLayerCount, 0)
        XCTAssertFalse(glass.debugHasRefractionMesh)
        XCTAssertTrue(glass.debugUsesSafePath)
    }

    func testNoAberrationBuildsASinglePass() {
        var style = GlassStyle()
        style.chromaticAberration = false
        let glass = makeGlass(style: style)
        XCTAssertEqual(glass.debugPortalCount, PortalView.isAvailable && LayerFilter.isAvailable ? 1 : 0)
    }

    func testNoSourceDegradesToBlurWithoutPortals() {
        let glass = makeGlass(source: nil)
        XCTAssertEqual(glass.debugPortalCount, 0)
        XCTAssertFalse(glass.debugUsesSafePath)
    }

    func testRimCanBeTurnedOff() {
        var style = GlassStyle()
        style.rimHighlight = false
        let glass = makeGlass(style: style)
        XCTAssertEqual(glass.debugRimLayerCount, 0)
    }

    func testNoTintInstallsNoColorMatrix() {
        var style = GlassStyle()
        style.tint = .none
        style.chromaticAberration = false
        let glass = makeGlass(style: style)
        XCTAssertEqual(glass.debugFilterCount, 0)
    }

    func testAberrationKeepsItsChannelMatricesWithoutATint() {
        var style = GlassStyle()
        style.tint = .none
        let glass = makeGlass(style: style)
        XCTAssertEqual(glass.debugFilterCount, PortalView.isAvailable && LayerFilter.isAvailable ? 3 : 0)
    }

    func testSwitchingBetweenSafeAndPrivateRebuilds() {
        let glass = makeGlass()
        var safe = GlassStyle()
        safe.usesPrivateAPIs = false
        glass.style = safe
        XCTAssertEqual(glass.debugPortalCount, 0)
        XCTAssertTrue(glass.debugUsesSafePath)

        glass.style = GlassStyle()
        XCTAssertEqual(glass.debugPortalCount, PortalView.isAvailable && LayerFilter.isAvailable ? 3 : 0)
        XCTAssertFalse(glass.debugUsesSafePath)
    }

    func testContentSitsInsideTheGlass() {
        let glass = makeGlass()
        let content = UIView()
        glass.setContent(content)
        glass.layoutIfNeeded()
        XCTAssertTrue(content.superview === glass)
        XCTAssertEqual(content.frame, glass.bounds)

        glass.setContent(nil)
        XCTAssertNil(content.superview)
    }

    func testCornerRadiusFollowsTheStyle() {
        var style = GlassStyle()
        style.cornerRadius = 7
        let glass = makeGlass(style: style)
        XCTAssertEqual(glass.layer.cornerRadius, 7)
    }
}
#endif
