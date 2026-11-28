#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit

/// SwiftUI wrapper around `PortalView`. Size it with `.frame`; the portal
/// fills the proposed area.
@available(iOS 13.0, *)
public struct PortalViewRepresentable: UIViewRepresentable {

    public var source: UIView
    public var configuration: PortalConfiguration

    public init(source: UIView, configuration: PortalConfiguration = PortalConfiguration()) {
        self.source = source
        self.configuration = configuration
    }

    @MainActor
    public func makeUIView(context: Context) -> PortalView {
        PortalView(sourceView: source, configuration: configuration)
    }

    @MainActor
    public func updateUIView(_ uiView: PortalView, context: Context) {
        if uiView.configuration != configuration {
            uiView.configuration = configuration
        }
        if uiView.sourceView !== source {
            uiView.sourceView = source
        }
    }
}

@available(iOS 13.0, *)
public extension View {
    /// Draws a live portal onto `source` on top of this view, filling its
    /// frame. Combine with `.frame`/`.aspectRatio` to shape the portal.
    ///
    ///     Color.clear.frame(width: 160, height: 160)
    ///         .portal(to: source, configuration: .init(matchesPosition: true))
    func portal(
        to source: UIView,
        configuration: PortalConfiguration = PortalConfiguration()
    ) -> some View {
        // `overlay(_:alignment:)` is iOS 13; the closure-based `overlay { }`
        // overload is iOS 15, which would break the declared deployment target.
        overlay(PortalViewRepresentable(source: source, configuration: configuration))
    }
}
#endif
