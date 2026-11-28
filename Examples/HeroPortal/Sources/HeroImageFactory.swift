import UIKit

/// Full-resolution gallery images. The fine dot grid is deliberate: it shows
/// up as high-frequency detail in the sharpness comparison between a portal
/// hero (live layer) and an upscaled snapshot hero.
@MainActor
enum HeroImageFactory {

    static let aspect: CGFloat = 1.6
    static let pixelSize = CGSize(width: 1600, height: 1000)

    private static var cache: [Int: UIImage] = [:]

    static func image(index: Int) -> UIImage {
        if let cached = cache[index] { return cached }
        let image = render(index: index)
        cache[index] = image
        return image
    }

    private static func render(index: Int) -> UIImage {
        let size = pixelSize
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let ctx = context.cgContext
            let colors = palettes[index % palettes.count]

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors.map(\.cgColor) as CFArray,
                locations: [0, 0.5, 1]
            )
            if let gradient {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }

            for blob in 0..<5 {
                let radius = size.width * (0.10 + CGFloat(blob) * 0.045)
                let center = CGPoint(
                    x: size.width * (0.18 + CGFloat(blob) * 0.17),
                    y: size.height * (blob % 2 == 0 ? 0.30 : 0.72)
                )
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.10).cgColor)
                ctx.fillEllipse(in: CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            }

            // Fine dot grid: the high-frequency content used by the sharpness
            // metric.
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.4).cgColor)
            let pitch: CGFloat = 20
            var y: CGFloat = pitch
            while y < size.height {
                var x: CGFloat = pitch
                while x < size.width {
                    ctx.fillEllipse(in: CGRect(x: x, y: y, width: 3.2, height: 3.2))
                    x += pitch
                }
                y += pitch
            }

            let text = "\(index + 1)" as NSString
            let font = UIFont.systemFont(ofSize: size.height * 0.44, weight: .heavy)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
            ]
            let textSize = text.size(withAttributes: attributes)
            text.draw(
                at: CGPoint(
                    x: (size.width - textSize.width) / 2,
                    y: (size.height - textSize.height) / 2
                ),
                withAttributes: attributes
            )
        }
    }

    private static let palettes: [[UIColor]] = [
        [
            UIColor(red: 0.10, green: 0.18, blue: 0.45, alpha: 1),
            UIColor(red: 0.55, green: 0.20, blue: 0.55, alpha: 1),
            UIColor(red: 0.95, green: 0.42, blue: 0.32, alpha: 1),
        ],
        [
            UIColor(red: 0.04, green: 0.30, blue: 0.32, alpha: 1),
            UIColor(red: 0.10, green: 0.55, blue: 0.55, alpha: 1),
            UIColor(red: 0.45, green: 0.85, blue: 0.70, alpha: 1),
        ],
        [
            UIColor(red: 0.30, green: 0.12, blue: 0.35, alpha: 1),
            UIColor(red: 0.70, green: 0.25, blue: 0.60, alpha: 1),
            UIColor(red: 1.00, green: 0.62, blue: 0.45, alpha: 1),
        ],
        [
            UIColor(red: 0.08, green: 0.20, blue: 0.30, alpha: 1),
            UIColor(red: 0.15, green: 0.42, blue: 0.62, alpha: 1),
            UIColor(red: 0.55, green: 0.75, blue: 0.95, alpha: 1),
        ],
    ]
}
