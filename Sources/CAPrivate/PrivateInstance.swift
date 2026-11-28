import Foundation
import QuartzCore

#if canImport(UIKit)
import UIKit

/// Runtime factory for private `UIView` subclasses (e.g. `_UIPortalView`).
/// UI is main-actor bound.
package enum PrivateUIView {

    package static func isAvailable(_ name: String) -> Bool {
        NSClassFromString(name) as? UIView.Type != nil
    }

    @MainActor
    package static func make(_ name: String) -> UIView? {
        guard let type = NSClassFromString(name) as? UIView.Type else { return nil }
        return type.init(frame: .zero)
    }
}
#endif

/// Runtime factory for private `CALayer` subclasses (e.g. `CABackdropLayer`).
package enum PrivateLayer {

    package static func isAvailable(_ name: String) -> Bool {
        NSClassFromString(name) as? CALayer.Type != nil
    }

    package static func make(_ name: String) -> CALayer? {
        guard let type = NSClassFromString(name) as? CALayer.Type else { return nil }
        return type.init()
    }
}
