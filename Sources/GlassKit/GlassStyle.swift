import CoreGraphics
import CAFilterKit
import RefractionMath

/// Colour grading of the glass. The `regular` matrix is the one from the
/// Lazy Var article (iOS 27), kept as the default look; it boosts saturation,
/// lifts the shadows and dampens bright highlights so white content behind the
/// glass does not blow out.
public enum GlassTint: Sendable, Equatable {

    /// No colour matrix at all.
    case none

    /// The article's Regular matrix.
    case regular

    /// A caller-provided 4×5 matrix.
    case custom(ColorMatrix4x5)

    public var matrix: ColorMatrix4x5? {
        switch self {
        case .none:
            return nil
        case .regular:
            return Self.regularMatrix
        case let .custom(matrix):
            return matrix
        }
    }

    ///     R'   1.03  -0.25  -0.03   0   0.13
    ///     G'  -0.07   0.85  -0.03   0   0.13
    ///     B'  -0.07  -0.25   1.08   0   0.13
    ///     A'  -0.15  -0.52  -0.05  1.27  0
    public static let regularMatrix = ColorMatrix4x5(rows: [
        [1.03, -0.25, -0.03, 0, 0.13],
        [-0.07, 0.85, -0.03, 0, 0.13],
        [-0.07, -0.25, 1.08, 0, 0.13],
        [-0.15, -0.52, -0.05, 1.27, 0],
    ])
}

/// Everything `GlassView` needs to draw a pane of glass.
public struct GlassStyle: Sendable, Equatable {

    /// Rounded-rectangle radius of the glass shape.
    public var cornerRadius: CGFloat

    /// Pane thickness `T₀`.
    public var thickness: CGFloat

    /// Bevel width `W` — how far the refraction reaches from the edge.
    public var edgeWidth: CGFloat

    /// Bevel height `H`.
    public var edgeHeight: CGFloat

    /// Falloff power `p` (≈2.7 matches native glass).
    public var falloffPower: CGFloat

    /// Glass index of refraction `n₂`.
    public var ior: CGFloat

    /// Radius of the gaussian blur. 0 disables the blur.
    public var blurRadius: CGFloat

    /// Warp the backdrop with the refraction mesh. `false` keeps the portal
    /// flat, which isolates the tint/blur/rim for comparison.
    public var refraction: Bool

    /// Colour grading applied to the refracted backdrop.
    public var tint: GlassTint

    /// Split the refraction into R/G/B passes with `plusL`, producing a
    /// coloured fringe where the three offsets diverge.
    public var chromaticAberration: Bool

    /// Draw a light rim along the contour.
    public var rimHighlight: Bool

    /// `false` selects the App Store–safe path: no portal, mesh or private
    /// `CAFilter` is touched; the glass becomes a system blur plus a tint.
    public var usesPrivateAPIs: Bool

    public init(
        cornerRadius: CGFloat = 24,
        thickness: CGFloat = 49,
        edgeWidth: CGFloat = 19,
        edgeHeight: CGFloat = 22,
        falloffPower: CGFloat = 2.7,
        ior: CGFloat = 1.5,
        blurRadius: CGFloat = 12,
        refraction: Bool = true,
        tint: GlassTint = .regular,
        chromaticAberration: Bool = true,
        rimHighlight: Bool = true,
        usesPrivateAPIs: Bool = true
    ) {
        self.cornerRadius = cornerRadius
        self.thickness = thickness
        self.edgeWidth = edgeWidth
        self.edgeHeight = edgeHeight
        self.falloffPower = falloffPower
        self.ior = ior
        self.blurRadius = blurRadius
        self.refraction = refraction
        self.tint = tint
        self.chromaticAberration = chromaticAberration
        self.rimHighlight = rimHighlight
        self.usesPrivateAPIs = usesPrivateAPIs
    }

    /// The subset of the style the refraction math needs.
    public var refractionParameters: RefractionParameters {
        RefractionParameters(
            thickness: thickness,
            edgeWidth: edgeWidth,
            edgeHeight: edgeHeight,
            falloffPower: falloffPower,
            glassIOR: ior
        )
    }

    /// How far the backdrop portal overhangs the glass shape. The blur kernel
    /// at the silhouette must only see real content, so the portal is inflated
    /// by at least the blur radius and the widest possible refraction.
    public var portalPadding: CGFloat {
        let maxOffset = Refraction.snellOffset(distance: 0, parameters: refractionParameters)
        return ceil(max(blurRadius + 8, maxOffset + 8, edgeWidth * 2))
    }
}
