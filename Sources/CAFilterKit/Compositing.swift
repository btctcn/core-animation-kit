import QuartzCore

/// Names of private compositing filters installed through
/// `CALayer.compositingFilter`.
///
/// `plusL` is the additive "lighten" blend used to stack the three colour
/// channels of a chromatic-aberration effect.
public enum CompositingFilter: String, Sendable, CaseIterable {
    case plusL = "plusL"
    case plusD = "plusD"
    case sourceOver = "sourceOver"
    case multiply = "multiply"

    public func apply(to layer: CALayer) {
        layer.compositingFilter = rawValue
    }

    public static func clear(from layer: CALayer) {
        layer.compositingFilter = nil
    }
}
