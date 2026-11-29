import UIKit

/// A high-frequency, colourful backdrop: a gradient plus a fine grid and dots
/// that make the edge refraction easy to see.
final class BackdropView: UIView {

    private let gradient = CAGradientLayer()
    private let pattern = CALayer()

    var isPaused = true {
        didSet {
            guard isPaused != oldValue else { return }
            rebuildPattern()
            applyAnimations()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        gradient.colors = [
            UIColor.systemIndigo.cgColor,
            UIColor.systemTeal.cgColor,
            UIColor.systemOrange.cgColor,
            UIColor.systemPink.cgColor,
            UIColor.systemYellow.cgColor,
        ]
        gradient.locations = [0, 0.3, 0.55, 0.8, 1]
        gradient.startPoint = CGPoint(x: 0.05, y: 0.1)
        gradient.endPoint = CGPoint(x: 0.95, y: 0.9)
        layer.addSublayer(gradient)

        pattern.contentsGravity = .resize
        layer.addSublayer(pattern)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        pattern.frame = bounds.insetBy(dx: -80, dy: -80)
        CATransaction.commit()
        if pattern.contents == nil {
            rebuildPattern()
        }
        applyAnimations()
    }

    private func rebuildPattern() {
        guard bounds.width > 1, bounds.height > 1 else { return }
        pattern.contents = Self.makePattern(size: bounds.size).cgImage
    }

    private static func makePattern(size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.black.withAlphaComponent(0.22).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            let step: CGFloat = 26
            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.55).cgColor)
            cg.setLineWidth(1)
            var x: CGFloat = 0
            while x <= size.width {
                cg.move(to: CGPoint(x: x, y: 0))
                cg.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                cg.move(to: CGPoint(x: 0, y: y))
                cg.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            cg.strokePath()

            let colors: [UIColor] = [.systemRed, .systemGreen, .systemBlue, .white, .systemPurple]
            for row in 0..<12 {
                for column in 0..<10 {
                    let radius = (row + column) % 3 == 0 ? 7.0 : 3.5
                    let center = CGPoint(
                        x: CGFloat(column) * 52 + 18,
                        y: CGFloat(row) * 68 + 24
                    )
                    let color = colors[(row * 3 + column) % colors.count]
                    cg.setFillColor(color.withAlphaComponent(0.95).cgColor)
                    cg.fillEllipse(in: CGRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    ))
                }
            }
        }
    }

    private func applyAnimations() {
        gradient.removeAllAnimations()
        pattern.removeAllAnimations()
        guard !isPaused else { return }

        let shift = CABasicAnimation(keyPath: "transform.translation.x")
        shift.fromValue = -60
        shift.toValue = 60
        shift.duration = 4
        shift.autoreverses = true
        shift.repeatCount = .infinity
        shift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pattern.add(shift, forKey: "shift.x")

        let drift = CABasicAnimation(keyPath: "transform.translation.y")
        drift.fromValue = -30
        drift.toValue = 30
        drift.duration = 6
        drift.autoreverses = true
        drift.repeatCount = .infinity
        drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pattern.add(drift, forKey: "shift.y")

        let start = CABasicAnimation(keyPath: "startPoint")
        start.fromValue = CGPoint(x: 0.05, y: 0.1)
        start.toValue = CGPoint(x: 0.35, y: 0.6)
        start.duration = 7
        start.autoreverses = true
        start.repeatCount = .infinity
        gradient.add(start, forKey: "start")

        let end = CABasicAnimation(keyPath: "endPoint")
        end.fromValue = CGPoint(x: 0.95, y: 0.9)
        end.toValue = CGPoint(x: 0.6, y: 0.35)
        end.duration = 7
        end.autoreverses = true
        end.repeatCount = .infinity
        gradient.add(end, forKey: "end")
    }
}
