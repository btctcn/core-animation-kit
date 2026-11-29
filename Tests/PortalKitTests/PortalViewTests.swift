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
    func testReplicatedLayerIsThePrivatePortalBackingLayer() throws {
        try XCTSkipUnless(PortalView.isAvailable, "private _UIPortalView is unavailable")
        let portal = PortalView()
        let instance = try XCTUnwrap(privatePortalInstance(in: portal))
        XCTAssertTrue(portal.replicatedLayer === instance.layer)

        portal.usesPrivateAPIs = false
        XCTAssertNil(portal.replicatedLayer, "safe mode exposes no private layer")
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

    /// A portal source is often hidden at `alpha = 0`; the safe-mode fallback
    /// must still capture its content instead of a transparent snapshot.
    @MainActor
    func testSafeModeCapturesHiddenSource() throws {
        let source = UIView(frame: CGRect(x: 0, y: 0, width: 40, height: 40))
        source.backgroundColor = .red
        source.alpha = 0

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 160, height: 160))
        let host = UIViewController()
        window.rootViewController = host
        host.loadViewIfNeeded()
        host.view.frame = window.bounds
        host.view.addSubview(source)
        window.makeKeyAndVisible()
        window.layoutIfNeeded()

        let portal = PortalView(
            sourceView: source,
            configuration: PortalConfiguration(usesPrivateAPIs: false)
        )
        portal.frame = CGRect(x: 40, y: 40, width: 40, height: 40)
        host.view.addSubview(portal)
        host.view.layoutIfNeeded()
        portal.layoutIfNeeded()
        portal.subviews.forEach { $0.layoutIfNeeded() }

        let imageView = portal.subviews
            .flatMap(\.subviews)
            .compactMap { $0 as? UIImageView }
            .first
        let image = try XCTUnwrap(imageView?.image, "safe mode must capture the hidden source")
        let center = try XCTUnwrap(centerColor(of: image), "captured image must expose a bitmap")
        XCTAssertGreaterThan(center.0, 0.8, "captured hidden source is red")
        XCTAssertGreaterThan(center.3, 0.8)
    }

    private func centerColor(of image: UIImage) -> (CGFloat, CGFloat, CGFloat, CGFloat)? {
        guard let cgImage = image.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(
            cgImage,
            in: CGRect(
                x: -CGFloat(cgImage.width) / 2,
                y: -CGFloat(cgImage.height) / 2,
                width: CGFloat(cgImage.width),
                height: CGFloat(cgImage.height)
            )
        )
        return (
            CGFloat(pixel[0]) / 255,
            CGFloat(pixel[1]) / 255,
            CGFloat(pixel[2]) / 255,
            CGFloat(pixel[3]) / 255
        )
    }
}
#endif
