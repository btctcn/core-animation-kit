import CoreGraphics
import CAFilterKit
import MeshKit
import RefractionMath

/// The refraction displacement of the glass bevel over a rounded rectangle.
///
/// Coordinates are the glass shape's own points: `(0, 0)` is the shape's
/// top-left corner, `shapeSize` its size. `displacement(at:)` returns the
/// vector the backdrop sample is moved by: inward, away from the nearest
/// contour, by `Refraction.offset` at the inward distance to that contour.
public struct RefractionField: Sendable, Equatable {

    public var parameters: RefractionParameters
    public var shapeSize: CGSize
    public var cornerRadius: CGFloat
    public var rimBlend: CGFloat

    /// Multiplier for the displacement. The chromatic-aberration passes use
    /// slightly different values so the channels diverge at the edge.
    public var offsetScale: CGFloat

    public init(
        parameters: RefractionParameters,
        shapeSize: CGSize,
        cornerRadius: CGFloat,
        rimBlend: CGFloat = Refraction.defaultRimBlend,
        offsetScale: CGFloat = 1
    ) {
        self.parameters = parameters
        self.shapeSize = shapeSize
        self.cornerRadius = cornerRadius
        self.rimBlend = rimBlend
        self.offsetScale = offsetScale
    }

    /// Signed distance to the rounded-rect contour: negative inside.
    public func signedDistance(at point: CGPoint) -> CGFloat {
        DistanceMask.signedDistance(
            x: point.x,
            y: point.y,
            width: shapeSize.width,
            height: shapeSize.height,
            radius: cornerRadius
        )
    }

    /// Distance from the contour, positive inside the shape.
    public func inwardDistance(at point: CGPoint) -> CGFloat {
        -signedDistance(at: point)
    }

    /// Unit normal pointing out of the shape (gradient of the signed distance).
    public func outwardNormal(at point: CGPoint) -> CGPoint {
        let step: CGFloat = 0.5
        let dx = signedDistance(at: CGPoint(x: point.x + step, y: point.y))
            - signedDistance(at: CGPoint(x: point.x - step, y: point.y))
        let dy = signedDistance(at: CGPoint(x: point.x, y: point.y + step))
            - signedDistance(at: CGPoint(x: point.x, y: point.y - step))
        let length = hypot(dx, dy)
        guard length > 1e-9 else { return .zero }
        return CGPoint(x: dx / length, y: dy / length)
    }

    /// Inward displacement at `point`. Zero outside the shape and at the
    /// silhouette (the mesh boundary is anchored).
    public func displacement(at point: CGPoint) -> CGPoint {
        let distance = inwardDistance(at: point)
        guard distance > 0 else { return .zero }
        let amount = Refraction.offset(
            distance: distance,
            parameters: parameters,
            rimBlend: rimBlend
        ) * offsetScale
        guard amount > 0 else { return .zero }
        let normal = outwardNormal(at: point)
        return CGPoint(x: -normal.x * amount, y: -normal.y * amount)
    }
}

/// Builds the `from`-mode mesh that refracts a portal's content inside a fixed
/// rounded-rect outline.
public enum GlassRefraction {

    /// Rows/columns for a shape: roughly one vertex every `step` points,
    /// clamped to a sane range.
    public static func gridResolution(for size: CGSize, step: CGFloat = 4) -> Int {
        let longest = max(size.width, size.height)
        let count = Int((longest / max(step, 1)).rounded())
        return min(max(count, 8), 96)
    }

    /// - Parameters:
    ///   - field: displacement field in glass-shape coordinates.
    ///   - canvasSize: size of the layer the mesh is assigned to (the padded
    ///     portal canvas).
    ///   - shapeOrigin: the glass shape's origin inside that canvas.
    public static func mesh(
        field: RefractionField,
        canvasSize: CGSize,
        shapeOrigin: CGPoint,
        rows: Int? = nil,
        columns: Int? = nil,
        subdivision: Int = 1
    ) -> MeshTransform? {
        guard canvasSize.width > 0, canvasSize.height > 0 else { return nil }
        let rows = rows ?? gridResolution(for: field.shapeSize)
        let columns = columns ?? gridResolution(for: field.shapeSize)
        guard rows > 0, columns > 0 else { return nil }

        let transform = MeshTransform.deformingContent(rows: rows, columns: columns) { normalized in
            deformedNormalizedPoint(
                normalized,
                field: field,
                canvasSize: canvasSize,
                shapeOrigin: shapeOrigin
            )
        }
        guard let transform, subdivision >= 0 else { return transform }
        return transform.withSubdivision(subdivision) ?? transform
    }

    /// The `from` point (normalized to the canvas) the mesh samples for a
    /// vertex at `normalized`. Exposed so the displacement can be asserted
    /// without reading the private mesh's vertex array.
    public static func deformedNormalizedPoint(
        _ normalized: CGPoint,
        field: RefractionField,
        canvasSize: CGSize,
        shapeOrigin: CGPoint
    ) -> CGPoint {
        let point = CGPoint(
            x: normalized.x * canvasSize.width,
            y: normalized.y * canvasSize.height
        )
        let shift = field.displacement(
            at: CGPoint(x: point.x - shapeOrigin.x, y: point.y - shapeOrigin.y)
        )
        return CGPoint(
            x: (point.x + shift.x) / canvasSize.width,
            y: (point.y + shift.y) / canvasSize.height
        )
    }
}
