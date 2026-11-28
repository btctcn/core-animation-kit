import CoreGraphics
import Foundation

/// Axis a wave travels along.
public enum MeshAxis: Sendable {
    /// Displacement varies with `x`, shifting points along `y`.
    case horizontal
    /// Displacement varies with `y`, shifting points along `x`.
    case vertical
}

/// Alias kept for the plan's API sketch (`WarpAxisLike`).
public typealias WarpAxisLike = MeshAxis

/// Ready-made deformation closures in normalized layer coordinates.
///
/// Every function takes and returns points in `0...1` (`y` grows downward) and
/// preserves the grid topology, so its output can be fed straight into
/// `MeshTransform` and animated.
public enum MeshDeformer {

    /// Push points radially away from `center` (negative `amount` pulls them in).
    public static func bulge(
        center: CGPoint = CGPoint(x: 0.5, y: 0.5),
        radius: CGFloat,
        amount: CGFloat
    ) -> (CGPoint) -> CGPoint {
        { point in
            let dx = point.x - center.x
            let dy = point.y - center.y
            let distance = (dx * dx + dy * dy).squareRoot()
            guard radius > 0, distance > 0, distance < radius else { return point }
            let falloff = 1 - distance / radius
            let scale = 1 + amount * falloff * falloff
            return CGPoint(x: center.x + dx * scale, y: center.y + dy * scale)
        }
    }

    /// Pull points toward `center` — the inverse of ``bulge``.
    public static func pinch(
        center: CGPoint = CGPoint(x: 0.5, y: 0.5),
        radius: CGFloat,
        amount: CGFloat
    ) -> (CGPoint) -> CGPoint {
        bulge(center: center, radius: radius, amount: -amount)
    }

    /// A sine wave across the layer.
    public static func wave(
        axis: MeshAxis = .horizontal,
        amplitude: CGFloat,
        frequency: CGFloat
    ) -> (CGPoint) -> CGPoint {
        { point in
            let phase = 2 * CGFloat.pi * frequency
            switch axis {
            case .horizontal:
                return CGPoint(x: point.x, y: point.y + amplitude * sin(phase * point.x))
            case .vertical:
                return CGPoint(x: point.x + amplitude * sin(phase * point.y), y: point.y)
            }
        }
    }

    /// Wrap the layer onto a vertical cylinder: a horizontal arc of normalized
    /// `radius`, bent by `angle` radians, with vertical foreshortening at the
    /// poles.
    public static func cylinder(
        radius: CGFloat = 0.35,
        angle: CGFloat = 1.2
    ) -> (CGPoint) -> CGPoint {
        { point in
            let safeRadius = max(radius, 0.0001)
            let half = angle / 2
            let sineHalf = max(sin(half), 0.0001)
            let theta = ((point.x - 0.5) * 2) * half
            let x = 0.5 + 0.5 * safeRadius * sin(theta) / sineHalf
            let y = 0.5 + (point.y - 0.5) * cos(theta)
            return CGPoint(x: x, y: y)
        }
    }

    /// A teardrop pinch: narrows horizontally, strongest away from the base.
    public static func droplet(
        center: CGPoint = CGPoint(x: 0.5, y: 0.5),
        radius: CGFloat,
        amount: CGFloat
    ) -> (CGPoint) -> CGPoint {
        { point in
            let dx = point.x - center.x
            let dy = point.y - center.y
            let distance = (dx * dx + dy * dy).squareRoot()
            guard radius > 0, distance < radius else { return point }
            let falloff = 1 - distance / radius
            let push = amount * falloff * falloff
            // Pinch horizontally more toward the top, leaving the base round.
            let taper = 0.55 + 0.45 * (dy / radius)
            return CGPoint(
                x: point.x - dx * push * taper,
                y: point.y + dy * push * 0.2
            )
        }
    }

    /// Barrel / fisheye distortion: magnifies around `center`, fades by the
    /// squared distance.
    public static func fisheye(
        center: CGPoint = CGPoint(x: 0.5, y: 0.5),
        amount: CGFloat
    ) -> (CGPoint) -> CGPoint {
        { point in
            let dx = point.x - center.x
            let dy = point.y - center.y
            let distance = (dx * dx + dy * dy).squareRoot()
            guard distance > 0 else { return point }
            let clamped = min(distance, 1)
            let scale = 1 + amount * (1 - clamped * clamped)
            return CGPoint(x: center.x + dx * scale, y: center.y + dy * scale)
        }
    }
}
