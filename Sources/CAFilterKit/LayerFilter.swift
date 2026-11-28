import CoreGraphics
import Foundation
import QuartzCore
import CAPrivate

/// Thin wrapper over the private `CAFilter`, created by name at runtime.
///
/// Every factory returns `nil` (instead of crashing) when the private class or
/// a particular filter name is unavailable. Treat all use as gated: callers
/// should combine it with their own App Store–safe switch.
public final class LayerFilter {

    /// The underlying private `CAFilter` instance.
    public let raw: NSObject

    private init(raw: NSObject) {
        self.raw = raw
    }

    /// Whether `CAFilter` resolves and answers `filterWithName:`.
    public static var isAvailable: Bool {
        guard let type = NSClassFromString(PrivateClass.caFilter) as? NSObject.Type else {
            return false
        }
        return type.responds(to: NSSelectorFromString("filterWithName:"))
    }

    /// Whether the given filter name is available on this OS.
    public static func isAvailable(_ name: String) -> Bool {
        make(name) != nil
    }

    /// Builds an arbitrary `CAFilter` by name.
    public static func make(_ name: String) -> LayerFilter? {
        guard let type = NSClassFromString(PrivateClass.caFilter) as? NSObject.Type,
              type.responds(to: NSSelectorFromString("filterWithName:")),
              let object = type.perform(NSSelectorFromString("filterWithName:"), with: name)?
                  .takeUnretainedValue() as? NSObject
        else { return nil }
        return LayerFilter(raw: object)
    }

    /// 4×5 color matrix (tint, channel isolation, sepia, …).
    public static func colorMatrix(_ matrix: ColorMatrix4x5) -> LayerFilter? {
        guard let filter = make("colorMatrix") else { return nil }
        // CAFilter answers KVC directly, without declared property setters.
        KVCAccess.forceSet(filter.raw, "inputColorMatrix", matrix.numbers)
        return filter
    }

    /// Gaussian blur. This is the primary blur path — put it on a
    /// `CABackdropLayer` and modulate coverage with an alpha mask (see
    /// `BackdropBlur`), rather than relying on `variableBlur`.
    public static func gaussianBlur(radius: CGFloat) -> LayerFilter? {
        guard radius > 0, let filter = make("gaussianBlur") else { return nil }
        KVCAccess.forceSet(filter.raw, "inputRadius", NSNumber(value: Double(radius)))
        return filter
    }

    /// Vibrance / saturation boost.
    public static func vibrance(_ amount: CGFloat) -> LayerFilter? {
        guard let filter = make("vibrance") else { return nil }
        KVCAccess.forceSet(filter.raw, "inputAmount", NSNumber(value: Double(amount)))
        return filter
    }

    /// Variable blur by a distance mask.
    ///
    /// - Warning: Experimental. On iOS 27 the mask is interpreted unreliably
    ///   (pixel-identical output was observed in testing). Prefer
    ///   `gaussianBlur` + `BackdropBlur` with an alpha mask.
    public static func variableBlur(mask: CGImage, radius: CGFloat) -> LayerFilter? {
        guard radius > 0, let filter = make("variableBlur") else { return nil }
        KVCAccess.forceSet(filter.raw, "inputRadius", NSNumber(value: Double(radius)))
        KVCAccess.forceSet(filter.raw, "inputMaskImage", mask)
        return filter
    }

    /// Appends the filter to the layer's `filters`.
    public func apply(to layer: CALayer) {
        if let existing = layer.filters {
            layer.filters = existing + [raw]
        } else {
            layer.filters = [raw]
        }
    }

    /// Removes every filter from the layer.
    public static func removeAll(from layer: CALayer) {
        layer.filters = nil
    }
}
