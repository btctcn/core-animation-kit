import UIKit

/// The "floor" the water lies on. It is the portal's source: added to the
/// stage at `alpha = 0` so it is only visible through the portal (or captured
/// into the safe-mode snapshot). Deliberately high-contrast — a grid, discs and
/// type — so the refraction in the water is easy to see.
final class FloorView: UIView {

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        backgroundColor = UIColor(red: 0.05, green: 0.10, blue: 0.18, alpha: 1)
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let width = bounds.width
        let height = bounds.height
        guard width > 0, height > 0 else { return }

        let colors = [
            UIColor(red: 0.07, green: 0.14, blue: 0.26, alpha: 1).cgColor,
            UIColor(red: 0.02, green: 0.05, blue: 0.11, alpha: 1).cgColor,
        ] as CFArray
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) {
            context.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: 0, y: height),
                options: []
            )
        }

        // Fine grid.
        context.setLineWidth(1)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.08).cgColor)
        let fine: CGFloat = 26
        var x: CGFloat = 0
        while x <= width {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: height))
            x += fine
        }
        var y: CGFloat = 0
        while y <= height {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: width, y: y))
            y += fine
        }
        context.strokePath()

        // Major grid every fourth line.
        context.setLineWidth(1.4)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.16).cgColor)
        let major = fine * 4
        x = 0
        while x <= width {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: height))
            x += major
        }
        y = 0
        while y <= height {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: width, y: y))
            y += major
        }
        context.strokePath()

        // Coloured discs at fixed fractional positions.
        let discs: [(CGPoint, CGFloat, UIColor)] = [
            (CGPoint(x: 0.18, y: 0.16), 0.09, UIColor(red: 1.0, green: 0.55, blue: 0.22, alpha: 0.85)),
            (CGPoint(x: 0.82, y: 0.24), 0.13, UIColor(red: 0.25, green: 0.85, blue: 0.95, alpha: 0.8)),
            (CGPoint(x: 0.72, y: 0.72), 0.10, UIColor(red: 0.95, green: 0.35, blue: 0.62, alpha: 0.8)),
            (CGPoint(x: 0.26, y: 0.84), 0.07, UIColor(red: 0.55, green: 0.95, blue: 0.55, alpha: 0.8)),
        ]
        let minSide = min(width, height)
        for (center, radius, color) in discs {
            let r = minSide * radius
            let rect = CGRect(
                x: center.x * width - r,
                y: center.y * height - r,
                width: 2 * r,
                height: 2 * r
            )
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: rect)
            context.setLineWidth(3)
            context.setStrokeColor(UIColor.white.withAlphaComponent(0.55).cgColor)
            context.strokeEllipse(in: rect.insetBy(dx: 2, dy: 2))
        }

        // Diagonal stripes near the bottom.
        context.saveGState()
        context.setLineWidth(8)
        context.setStrokeColor(UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 0.18).cgColor)
        let stripeY = height * 0.90
        var sx = -height
        while sx < width {
            context.move(to: CGPoint(x: sx, y: height))
            context.addLine(to: CGPoint(x: sx + height * 0.12, y: stripeY))
            sx += 26
        }
        context.strokePath()
        context.restoreGState()

        // Watermark.
        let text = "RIPPLE FLOOR" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: minSide * 0.11, weight: .bold),
            .foregroundColor: UIColor.white.withAlphaComponent(0.10),
            .kern: 2,
        ]
        let textSize = text.size(withAttributes: attributes)
        text.draw(
            at: CGPoint(x: (width - textSize.width) / 2, y: height * 0.47),
            withAttributes: attributes
        )
    }
}
