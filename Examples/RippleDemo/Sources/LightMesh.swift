import CoreGraphics
import Foundation
import MeshKit
import UIKit

/// A 128 px "how water looks at each tilt" texture: transparent in the centre,
/// a warm highlight towards the light (top-left), a cool shadow away from it.
///
/// It is sampled through a from-mode mesh: flat water samples the centre
/// (invisible); a slope slides the sample out towards the warm or cool band,
/// so light appears exactly on the sloped parts of the surface.
enum LightTexture {

    static let pixelSize = 128

    static func makeImage() -> CGImage? {
        let size = pixelSize
        var data = [UInt8](repeating: 0, count: size * size * 4)
        // Light direction on screen (y grows downward): top-left.
        let lightX = -0.62, lightY = -0.78

        for y in 0..<size {
            for x in 0..<size {
                let nx = Double(x) / Double(size - 1) * 2 - 1
                let ny = Double(y) / Double(size - 1) * 2 - 1
                let radius = (nx * nx + ny * ny).squareRoot()
                let direction = radius > 1e-6 ? (nx * lightX + ny * lightY) / radius : 0
                let t = (direction + 1) / 2           // 0 away, 1 towards light

                let red = 0.42 + (1.00 - 0.42) * t     // cool blue → warm cream
                let green = 0.62 + (0.90 - 0.62) * t
                let blue = 1.00 + (0.55 - 1.00) * t

                let alpha = smoothstep(0.04, 0.22, radius)
                    * (1 - smoothstep(0.82, 1.0, radius))

                let i = (y * size + x) * 4
                data[i] = UInt8((red * alpha * 255).rounded())
                data[i + 1] = UInt8((green * alpha * 255).rounded())
                data[i + 2] = UInt8((blue * alpha * 255).rounded())
                data[i + 3] = UInt8((alpha * 255).rounded())
            }
        }

        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(
            width: size,
            height: size,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// The light layer's from-mode mesh: `from = centre − gain · slope`.
enum LightMesh {

    static func make(
        simulation: WaveSimulation,
        gain: CGFloat,
        columns: Int = 64,
        rows: Int = 64,
        subdivision: Int = 1
    ) -> MeshTransform? {
        let transform = MeshTransform.deformingContent(rows: rows, columns: columns) { normalized in
            let slope = simulation.sampleSlope(normalized: normalized)
            return CGPoint(
                x: 0.5 - gain * slope.x,
                y: 0.5 - gain * slope.y
            )
        }
        guard let transform, subdivision >= 0 else { return transform }
        return transform.withSubdivision(subdivision) ?? transform
    }
}
