#if canImport(UIKit)
import UIKit

/// Configuration for a `PortalView`.
///
/// The booleans mirror the properties of the private `_UIPortalView`. They are
/// written through KVC only when `usesPrivateAPIs` is `true`; the resident
/// values are always readable from `PortalView`.
public struct PortalConfiguration: Sendable, Equatable {

    /// Whether private UIKit/Core Animation classes may be touched. `false`
    /// selects the App Store–safe mode: the portal degrades to a static
    /// snapshot and no private class is resolved.
    public var usesPrivateAPIs: Bool

    /// Show the fragment of the source that lines up with the portal's
    /// position in window coordinates (`true`) instead of the source from its
    /// origin (`false`). `true` produces the "hole in the wall" effect.
    public var matchesPosition: Bool

    /// Mirror the source layer's transform into the portal.
    public var matchesTransform: Bool

    /// Mirror the source layer's opacity into the portal.
    public var matchesAlpha: Bool

    /// Hide the original source while the portal shows it.
    public var hidesSourceView: Bool

    /// Let the portal take part in hit testing.
    public var allowsHitTesting: Bool

    /// Let the portal participate in backdrop groups.
    public var allowsBackdropGroups: Bool

    /// Forward client hit testing to the source view.
    public var forwardsClientHitTestingToSourceView: Bool

    public init(
        usesPrivateAPIs: Bool = true,
        matchesPosition: Bool = false,
        matchesTransform: Bool = false,
        matchesAlpha: Bool = false,
        hidesSourceView: Bool = false,
        allowsHitTesting: Bool = false,
        allowsBackdropGroups: Bool = false,
        forwardsClientHitTestingToSourceView: Bool = false
    ) {
        self.usesPrivateAPIs = usesPrivateAPIs
        self.matchesPosition = matchesPosition
        self.matchesTransform = matchesTransform
        self.matchesAlpha = matchesAlpha
        self.hidesSourceView = hidesSourceView
        self.allowsHitTesting = allowsHitTesting
        self.allowsBackdropGroups = allowsBackdropGroups
        self.forwardsClientHitTestingToSourceView = forwardsClientHitTestingToSourceView
    }
}
#endif
