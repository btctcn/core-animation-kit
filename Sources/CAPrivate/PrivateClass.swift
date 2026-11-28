import Foundation

/// Names of the private classes used by the kit. Nothing here is linked at
/// build time — the classes are resolved by name so a missing class degrades
/// instead of failing to link.
package enum PrivateClass {
    package static let portalView = "_UIPortalView"
    package static let caFilter = "CAFilter"
    package static let backdropLayer = "CABackdropLayer"
    package static let meshTransform = "CAMeshTransform"
    package static let mutableMeshTransform = "CAMutableMeshTransform"

    package static func isAvailable(_ name: String) -> Bool {
        NSClassFromString(name) != nil
    }

    package static func type(named name: String) -> NSObject.Type? {
        NSClassFromString(name) as? NSObject.Type
    }
}
