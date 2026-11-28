import UIKit

/// A vertical multi-stop gradient. The same description is used to draw the
/// hidden portal source and to compute the expected colour during pixel
/// verification, so the probe never compares against a different gradient.
struct GradientSpec {

    let colors: [UIColor]

    func color(atFraction t: CGFloat) -> UIColor {
        let clamped = min(max(t, 0), 1)
        let stops = max(colors.count - 1, 1)
        let position = clamped * CGFloat(stops)
        let index = min(Int(position), stops - 1)
        let local = position - CGFloat(index)

        let from = colors[index].rgba
        let to = colors[index + 1].rgba
        return UIColor(
            red: from.0 + (to.0 - from.0) * local,
            green: from.1 + (to.1 - from.1) * local,
            blue: from.2 + (to.2 - from.2) * local,
            alpha: from.3 + (to.3 - from.3) * local
        )
    }

    /// Colour at a point in window coordinates for a source drawn with `frame`.
    func color(atWindowPoint point: CGPoint, frame: CGRect) -> UIColor {
        guard frame.height > 0 else { return colors[0] }
        return color(atFraction: (point.y - frame.minY) / frame.height)
    }

    func jsonValues(frame: CGRect) -> [String: Any] {
        [
            "frame": [frame.minX, frame.minY, frame.width, frame.height],
            "colors": colors.map { color in
                let rgba = color.rgba
                return [rgba.0, rgba.1, rgba.2, rgba.3]
            },
        ]
    }
}

/// The hidden, full-screen source replicated by the bubbles. It lives in the
/// view hierarchy at `alpha = 0` so the render server still sees it.
final class GradientSourceView: UIView {

    let spec: GradientSpec
    private let gradient = CAGradientLayer()

    init(spec: GradientSpec) {
        self.spec = spec
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 0.5, y: 1)
        gradient.colors = spec.colors.map(\.cgColor)
        gradient.locations = (0..<spec.colors.count).map { index in
            NSNumber(value: Double(index) / Double(max(spec.colors.count - 1, 1)))
        }
        layer.addSublayer(gradient)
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
        CATransaction.commit()
    }
}

extension UIColor {
    var rgba: (CGFloat, CGFloat, CGFloat, CGFloat) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue, alpha)
    }
}
