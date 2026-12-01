import CoreGraphics
import MeshKit

/// Builds the from-mode mesh that refracts the floor portal by the water slope.
///
/// `from = to + k · slope`: the outline stays put and the sampled floor point
/// slides by the local slope of the water. It is attached to
/// `PortalView.replicatedLayer`, never to the portal container (Phase E).
enum RefractionMesh {

    /// Roughly one vertex every `step` points along the longest side, clamped
    /// like `GlassRefraction.gridResolution` so the per-frame rebuild cost is
    /// bounded.
    static func gridResolution(for size: CGSize, step: CGFloat = 4) -> Int {
        let longest = max(size.width, size.height)
        let count = Int((longest / max(step, 1)).rounded())
        return min(max(count, 8), 96)
    }

    /// - Parameters:
    ///   - strength: `k` in points — how far a unit slope slides the content.
    ///   - canvasSize: the layer the mesh is assigned to (the portal's bounds).
    static func make(
        simulation: WaveSimulation,
        canvasSize: CGSize,
        columns: Int,
        rows: Int,
        strength: CGFloat,
        subdivision: Int = 1
    ) -> MeshTransform? {
        guard canvasSize.width > 0, canvasSize.height > 0, columns > 0, rows > 0 else {
            return nil
        }
        let transform = MeshTransform.deformingContent(rows: rows, columns: columns) { normalized in
            let slope = simulation.sampleSlope(normalized: normalized)
            return CGPoint(
                x: normalized.x + strength * slope.x / canvasSize.width,
                y: normalized.y + strength * slope.y / canvasSize.height
            )
        }
        guard let transform, subdivision >= 0 else { return transform }
        return transform.withSubdivision(subdivision) ?? transform
    }
}
