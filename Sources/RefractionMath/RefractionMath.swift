import CoreGraphics
import Foundation

/// Shape parameters of the glass bevel, in points.
///
/// The bevel is a convex slope of width `edgeWidth` and height `edgeHeight` on
/// a pane of thickness `thickness`. The defaults reproduce the reference case
/// from the Lazy Var article (W = 19, H = 22, T₀ = 49, p = 2.7, n = 1.5).
public struct RefractionParameters: Sendable, Equatable {

    /// Pane thickness `T₀`.
    public var thickness: CGFloat

    /// Bevel width `W` — how far the refraction reaches from the silhouette.
    public var edgeWidth: CGFloat

    /// Bevel height `H`.
    public var edgeHeight: CGFloat

    /// Falloff power `p`: small pulls the shift deep inside, large pins it to
    /// the edge (2 = ellipse arc, 4 = squircle, ≈2.7 matches native glass).
    public var falloffPower: CGFloat

    /// Index of refraction of the glass `n₂`.
    public var glassIOR: CGFloat

    /// Index of refraction of the medium the light comes from `n₁` (air = 1).
    public var incidentMediumIOR: CGFloat

    public init(
        thickness: CGFloat = 49,
        edgeWidth: CGFloat = 19,
        edgeHeight: CGFloat = 22,
        falloffPower: CGFloat = 2.7,
        glassIOR: CGFloat = 1.5,
        incidentMediumIOR: CGFloat = 1
    ) {
        self.thickness = thickness
        self.edgeWidth = edgeWidth
        self.edgeHeight = edgeHeight
        self.falloffPower = falloffPower
        self.glassIOR = glassIOR
        self.incidentMediumIOR = incidentMediumIOR
    }

    public static let reference = RefractionParameters()

    /// Parameters that produce no meaningful bevel: every computation returns 0.
    var isUsable: Bool {
        thickness >= 0 && edgeWidth > 0 && edgeHeight >= 0 && falloffPower > 0
            && glassIOR > 0 && incidentMediumIOR > 0
    }
}

/// The refraction profile of a rounded glass edge, in points.
///
/// `distance` is the inward distance `d` from the silhouette: 0 on the
/// contour, `edgeWidth` at the inner end of the bevel, negative outside.
///
/// The profile follows the article:
///
///     z(d)      = H · (1 − (1 − d/W)^p)^(1/p)
///     θ₁        = atan(z'(d))                  (light falls from above)
///     n₁ sin θ₁ = n₂ sin θ₂
///     offset(d) = (T₀ + z(d)) · tan(θ₁ − θ₂)
///
/// Two entry points are exposed:
///
/// - `snellOffset` is the formula as written. Its slope is vertical at the
///   silhouette, so the displacement there is a large but finite limit
///   (≈ 55 pt for the reference parameters), not zero.
/// - `offset` is the profile used by the mesh. The silhouette ring is
///   anchored to zero over a sub-point `rimBlend`, so the mesh boundary never
///   samples away from the contour; beyond that blend it equals `snellOffset`.
///   It is non-increasing from `rimBlend` to `edgeWidth` (and zero past it).
public enum Refraction {

    /// Rounded-rect profile height at `distance` from the edge.
    public static func bevelHeight(
        distance: CGFloat,
        parameters: RefractionParameters
    ) -> CGFloat {
        guard parameters.isUsable, parameters.edgeHeight > 0 else { return 0 }
        guard distance > 0 else { return 0 }
        guard distance < parameters.edgeWidth else { return parameters.edgeHeight }
        let u = 1 - distance / parameters.edgeWidth
        let base = 1 - pow(u, parameters.falloffPower)
        guard base > 0 else { return 0 }
        return parameters.edgeHeight * pow(base, 1 / parameters.falloffPower)
    }

    /// Slope `dz/dd` of the bevel. `.infinity` at the silhouette, 0 past the
    /// inner end of the bevel.
    public static func bevelSlope(
        distance: CGFloat,
        parameters: RefractionParameters
    ) -> CGFloat {
        guard parameters.isUsable else { return 0 }
        guard distance > 0 else { return .infinity }
        guard distance < parameters.edgeWidth else { return 0 }
        let u = 1 - distance / parameters.edgeWidth
        let base = 1 - pow(u, parameters.falloffPower)
        guard base > 0 else { return .infinity }
        return (parameters.edgeHeight / parameters.edgeWidth)
            * pow(u, parameters.falloffPower - 1)
            * pow(base, 1 / parameters.falloffPower - 1)
    }

    /// Incident angle `θ₁` in radians: the slope angle, since light falls
    /// straight down. π/2 at the silhouette.
    public static func incidentAngle(
        distance: CGFloat,
        parameters: RefractionParameters
    ) -> CGFloat {
        atan(bevelSlope(distance: distance, parameters: parameters))
    }

    /// Refracted angle `θ₂` in radians from Snell's law. Total internal
    /// reflection (no refracted ray) returns π/2.
    public static func refractedAngle(
        incidentAngle: CGFloat,
        parameters: RefractionParameters
    ) -> CGFloat {
        guard parameters.isUsable else { return incidentAngle }
        let sine = parameters.incidentMediumIOR / parameters.glassIOR * sin(incidentAngle)
        guard sine < 1 else { return .pi / 2 }
        return asin(sine)
    }

    /// The article formula, unmodified. Finite everywhere; a large limit at
    /// the silhouette because the bevel's tangent is vertical there.
    public static func snellOffset(
        distance: CGFloat,
        parameters: RefractionParameters
    ) -> CGFloat {
        guard parameters.isUsable else { return 0 }
        guard distance < parameters.edgeWidth else { return 0 }
        let theta1 = incidentAngle(distance: distance, parameters: parameters)
        let theta2 = refractedAngle(incidentAngle: theta1, parameters: parameters)
        let localThickness = parameters.thickness
            + bevelHeight(distance: max(distance, 0), parameters: parameters)
        return localThickness * tan(theta1 - theta2)
    }

    /// Default width of the silhouette anchor, in points.
    public static let defaultRimBlend: CGFloat = 0.5

    /// Mesh displacement at `distance` from the edge, inward.
    ///
    /// Equals `snellOffset` from `rimBlend` inward; ramps smoothly to 0 at the
    /// silhouette so the outer mesh ring stays on the contour. Zero outside
    /// the bevel.
    public static func offset(
        distance: CGFloat,
        parameters: RefractionParameters,
        rimBlend: CGFloat = defaultRimBlend
    ) -> CGFloat {
        guard parameters.isUsable, distance > 0, distance < parameters.edgeWidth else { return 0 }
        let raw = snellOffset(distance: distance, parameters: parameters)
        let blend = min(max(rimBlend, 0), parameters.edgeWidth)
        guard blend > 0, distance < blend else { return raw }
        let t = distance / blend
        return raw * t * t * (3 - 2 * t)
    }
}
