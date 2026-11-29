import CoreGraphics
import CAFilterKit

/// The light band along the glass contour.
///
/// Generated as a white, alpha-modulated image from the rounded rect's signed
/// distance: strongest on the silhouette, fading inward over `band` points.
/// The band is brighter along the top and bottom edges and fades towards the
/// vertical sides, as described in the article. Pure CoreGraphics, so it is
/// testable on macOS.
enum GlassRim {

    /// Peak alpha of the rim at the contour.
    static let maxAlpha: CGFloat = 0.5

    static func alpha(
        at point: CGPoint,
        size: CGSize,
        cornerRadius: CGFloat,
        band: CGFloat
    ) -> CGFloat {
        let distance = -DistanceMask.signedDistance(
            x: point.x,
            y: point.y,
            width: size.width,
            height: size.height,
            radius: cornerRadius
        )
        guard distance >= 0, distance < band, band > 0, size.height > 0 else { return 0 }
        let falloff = 1 - distance / band
        let vertical = abs(2 * point.y / size.height - 1)
        let sideFactor = 0.25 + 0.75 * vertical * vertical
        return maxAlpha * falloff * falloff * sideFactor
    }

    static func image(
        size: CGSize,
        cornerRadius: CGFloat,
        band: CGFloat,
        scale: CGFloat = 2
    ) -> CGImage? {
        let pixelWidth = Int((size.width * scale).rounded())
        let pixelHeight = Int((size.height * scale).rounded())
        guard pixelWidth > 1, pixelHeight > 1, band > 0 else { return nil }

        let pixelSize = CGSize(width: CGFloat(pixelWidth), height: CGFloat(pixelHeight))
        let radius = min(max(cornerRadius * scale, 0), min(pixelSize.width, pixelSize.height) / 2)
        var pixels = [UInt8](repeating: 0, count: pixelWidth * pixelHeight * 4)

        for y in 0..<pixelHeight {
            for x in 0..<pixelWidth {
                let value = alpha(
                    at: CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5),
                    size: pixelSize,
                    cornerRadius: radius,
                    band: band * scale
                )
                // White premultiplied by the alpha.
                let channel = UInt8((min(max(value, 0), 1) * 255).rounded())
                let index = (y * pixelWidth + x) * 4
                pixels[index] = channel
                pixels[index + 1] = channel
                pixels[index + 2] = channel
                pixels[index + 3] = channel
            }
        }

        return pixels.withUnsafeMutableBytes { buffer -> CGImage? in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: pixelWidth * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return context.makeImage()
        }
    }
}
