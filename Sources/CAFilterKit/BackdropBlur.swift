import CoreGraphics
import QuartzCore
import CAPrivate

/// The reliable blur path: a private `CABackdropLayer` carrying a
/// `gaussianBlur` `CAFilter`, optionally masked by an alpha image from
/// `DistanceMask`.
///
/// Note: variableBlur was unreliable on iOS 27, so this combo is the main
/// approach rather than a fallback.
public enum BackdropBlur {

    public static var isAvailable: Bool {
        PrivateLayer.isAvailable(PrivateClass.backdropLayer) && LayerFilter.isAvailable
    }

    /// Creates a backdrop layer of `size` blurred by `radius`. When `mask` is
    /// provided the blur is shown only where the mask's alpha is non-zero.
    public static func makeLayer(size: CGSize, radius: CGFloat, mask: CGImage? = nil) -> CALayer? {
        guard radius > 0,
              let backdrop = PrivateLayer.make(PrivateClass.backdropLayer),
              let blur = LayerFilter.gaussianBlur(radius: radius)
        else { return nil }

        backdrop.frame = CGRect(origin: .zero, size: size)
        backdrop.filters = [blur.raw]

        if let mask {
            let maskLayer = CALayer()
            maskLayer.frame = backdrop.bounds
            maskLayer.contents = mask
            maskLayer.contentsGravity = .resize
            backdrop.mask = maskLayer
        }
        return backdrop
    }
}
