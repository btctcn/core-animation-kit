#if canImport(UIKit)
import UIKit
import QuartzCore

/// Workaround for `AVPlayerLayer` sources shown through a portal.
///
/// A portal follows the layer tree (transform, opacity, sublayers), but an
/// `AVPlayerLayer` swaps its `contents` through an IOSurface while the tree
/// stays unchanged. The portal therefore composites a frozen frame.
///
/// Adding a tiny, invisible layer with an infinite animation to the source
/// bumps the tree every frame, which makes the render server re-read the
/// player's surface. Call `enable(in:)` on the view that contains the
/// `AVPlayerLayer`; call `disable(in:)` to remove the marker again.
@MainActor
public enum AVPlayerLayerSupport {

    private static let markerName = "core-animation-kit.portal-dirty"

    @discardableResult
    public static func enable(in source: UIView) -> Bool {
        if isEnabled(in: source) { return true }

        let marker = CALayer()
        marker.name = markerName
        marker.bounds = CGRect(x: 0, y: 0, width: 1, height: 1)
        marker.position = .zero

        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.99
        pulse.toValue = 1.0
        pulse.duration = 1.0 / 60.0
        pulse.repeatCount = .infinity
        pulse.isRemovedOnCompletion = false
        marker.add(pulse, forKey: "pulse")

        source.layer.addSublayer(marker)
        return true
    }

    public static func disable(in source: UIView) {
        source.layer.sublayers?
            .filter { $0.name == markerName }
            .forEach { $0.removeFromSuperlayer() }
    }

    public static func isEnabled(in source: UIView) -> Bool {
        source.layer.sublayers?.contains { $0.name == markerName } ?? false
    }
}
#endif
