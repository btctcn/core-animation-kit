#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit

/// SwiftUI host for `GlassView`. Size it with `.frame`; the glass fills the
/// proposed area.
@available(iOS 13.0, *)
public struct GlassViewRepresentable: UIViewRepresentable {

    public var style: GlassStyle
    public var backgroundSource: UIView?

    public init(style: GlassStyle, backgroundSource: UIView? = nil) {
        self.style = style
        self.backgroundSource = backgroundSource
    }

    @MainActor
    public func makeUIView(context: Context) -> GlassView {
        GlassView(style: style, backgroundSource: backgroundSource)
    }

    @MainActor
    public func updateUIView(_ uiView: GlassView, context: Context) {
        if uiView.style != style {
            uiView.style = style
        }
        if uiView.backgroundSource !== backgroundSource {
            uiView.backgroundSource = backgroundSource
        }
    }
}

@available(iOS 13.0, *)
public extension View {
    /// Draws a pane of glass over this view. Pass the `UIView` that renders
    /// the backdrop for live refraction; without one the glass is a blurred,
    /// tinted pane.
    ///
    ///     background
    ///         .glass(GlassStyle(), background: backgroundView)
    func glass(_ style: GlassStyle = GlassStyle(), background: UIView? = nil) -> some View {
        overlay(GlassViewRepresentable(style: style, backgroundSource: background))
    }
}
#endif
