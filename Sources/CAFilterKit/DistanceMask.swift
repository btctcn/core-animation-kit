import CoreGraphics
import Foundation

/// Alpha masks for the blur cross-fade: a blurred copy is shown through an
/// alpha gradient so it fades into the sharp content.
///
/// The functions are pure CoreGraphics so they build and test on macOS.
public enum DistanceMask {

    /// White mask whose alpha is `1` at the rounded-rect edge and fades to `0`
    /// over `feather` points towards the centre. Outside the shape alpha is 0.
    public static func roundedRect(
        size: CGSize,
        cornerRadius: CGFloat,
        feather: CGFloat,
        scale: CGFloat = 1
    ) -> CGImage? {
        let pixelWidth = Int((size.width * scale).rounded())
        let pixelHeight = Int((size.height * scale).rounded())
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }

        let radius = min(max(cornerRadius * scale, 0), CGFloat(min(pixelWidth, pixelHeight)) / 2)
        let featherPixels = max(feather * scale, 0.0001)
        let width = CGFloat(pixelWidth)
        let height = CGFloat(pixelHeight)

        var pixels = [UInt8](repeating: 0, count: pixelWidth * pixelHeight * 4)
        for y in 0..<pixelHeight {
            for x in 0..<pixelWidth {
                let signed = signedDistance(
                    x: CGFloat(x) + 0.5,
                    y: CGFloat(y) + 0.5,
                    width: width,
                    height: height,
                    radius: radius
                )
                // Inward distance from the edge: 1 at the edge, 0 at `feather`.
                let insideDistance = -signed
                let alpha = signed < 0
                    ? max(0, min(1, 1 - insideDistance / featherPixels))
                    : 0
                let value = UInt8((alpha * 255).rounded())
                let index = (y * pixelWidth + x) * 4
                pixels[index] = 255
                pixels[index + 1] = 255
                pixels[index + 2] = 255
                pixels[index + 3] = value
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

    /// Signed distance to a rounded rectangle: negative inside.
    public static func signedDistance(
        x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat
    ) -> CGFloat {
        let centerX = width / 2
        let centerY = height / 2
        let qx = abs(x - centerX) - (centerX - radius)
        let qy = abs(y - centerY) - (centerY - radius)
        let outside = hypot(max(qx, 0), max(qy, 0))
        let inside = min(max(qx, qy), 0)
        return outside + inside - radius
    }
}
