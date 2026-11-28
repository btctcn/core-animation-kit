#if canImport(UIKit)
import XCTest
import UIKit
import PortalKit

final class PortalViewTests: XCTestCase {

    private func privatePortalInstance(in portal: PortalView) -> UIView? {
        portal.subviews.first { NSStringFromClass(type(of: $0)) == "_UIPortalView" }
    }

    @MainActor
    func testAvailabilityMatchesClassLookup() {
        XCTAssertEqual(PortalView.isAvailable, NSClassFromString("_UIPortalView") != nil)
    }

    @MainActor
    func testKVCPropertiesRoundTrip() throws {
        try XCTSkipUnless(PortalView.isAvailable, "private _UIPortalView is unavailable")
        let portal = PortalView()
        portal.matchesPosition = true
        portal.matchesTransform = true
        portal.matchesAlpha = true
        portal.hidesSourceView = true
        portal.allowsHitTesting = true
        portal.allowsBackdropGroups = true
        portal.forwardsClientHitTestingToSourceView = true

        XCTAssertTrue(portal.matchesPosition)
        XCTAssertTrue(portal.forwardsClientHitTestingToSourceView)

        let instance = try XCTUnwrap(privatePortalInstance(in: portal))
        XCTAssertEqual(instance.value(forKey: "matchesPosition") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "matchesTransform") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "matchesAlpha") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "hidesSourceView") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "allowsHitTesting") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "allowsBackdropGroups") as? Bool, true)
        XCTAssertEqual(instance.value(forKey: "forwardsClientHitTestingToSourceView") as? Bool, true)
    }

    @MainActor
    func testSourceIsAttachedAndBound() throws {
        try XCTSkipUnless(PortalView.isAvailable, "private _UIPortalView is unavailable")
        let source = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 40))
        source.backgroundColor = .red
        let portal = PortalView(sourceView: source)
        XCTAssertTrue(source.superview === portal, "detached source is attached transparently")
        XCTAssertEqual(source.alpha, 0)

        let instance = try XCTUnwrap(privatePortalInstance(in: portal))
        XCTAssertTrue(instance.value(forKey: "sourceView") as? UIView === source)
    }

    @MainActor
    func testSafeModeUsesSnapshotAndNoPrivateClass() {
        let source = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 40))
        source.backgroundColor = .systemBlue
        let portal = PortalView(
            sourceView: source,
            configuration: PortalConfiguration(usesPrivateAPIs: false)
        )
        portal.frame = CGRect(x: 0, y: 0, width: 80, height: 40)
        XCTAssertNil(privatePortalInstance(in: portal), "safe mode must not create _UIPortalView")
        XCTAssertFalse(portal.subviews.isEmpty, "a snapshot overlay is present")
    }

    @MainActor
    func testSafeModeNeverResolvesPrivateSourceBinding() {
        let portal = PortalView(configuration: PortalConfiguration(usesPrivateAPIs: false))
        XCTAssertNil(privatePortalInstance(in: portal))
        XCTAssertTrue(portal.usesPrivateAPIs == false)
    }

    @MainActor
    func testSwitchingModesRebuildsBackingView() throws {
        try XCTSkipUnless(PortalView.isAvailable, "private _UIPortalView is unavailable")
        let portal = PortalView()
        XCTAssertNotNil(privatePortalInstance(in: portal))
        portal.usesPrivateAPIs = false
        XCTAssertNil(privatePortalInstance(in: portal))
        portal.usesPrivateAPIs = true
        XCTAssertNotNil(privatePortalInstance(in: portal))
    }

    @MainActor
    func testAVPlayerLayerDirtyMarkerToggle() {
        let source = UIView()
        XCTAssertFalse(AVPlayerLayerSupport.isEnabled(in: source))
        XCTAssertTrue(AVPlayerLayerSupport.enable(in: source))
        XCTAssertTrue(AVPlayerLayerSupport.isEnabled(in: source))
        AVPlayerLayerSupport.disable(in: source)
        XCTAssertFalse(AVPlayerLayerSupport.isEnabled(in: source))
    }
}
#endif
