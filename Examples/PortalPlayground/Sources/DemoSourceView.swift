import UIKit

/// A lively source view used as the thing a portal replicates: a gradient,
/// a grid and drifting blobs. Pausing sets the backing layer's speed to zero,
/// which freezes every descendant animation so screenshots are deterministic.
final class DemoSourceView: UIView {

    private let gradient = CAGradientLayer()
    private let grid = CAShapeLayer()
    private var blobs: [UIView] = []
    private let inner = UIView()
    private let label = UILabel()
    private var startedAnimations = false

    /// Pausing removes the animations instead of freezing time, so the source
    /// lands on a deterministic static layout (model values) — which lets the
    /// portal and the snapshot be compared pixel for pixel.
    var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            if isPaused {
                blobs.forEach { $0.layer.removeAllAnimations() }
                layer.removeAllAnimations()
            } else if startedAnimations {
                startAnimations()
            }
        }
    }

    /// Moves the visible content inside the fixed source frame (used to show
    /// the visible-area control of a PiP portal).
    var contentOffset: CGPoint = .zero {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            inner.frame.origin = CGPoint(x: -contentOffset.x, y: -contentOffset.y)
            CATransaction.commit()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true

        gradient.colors = [
            UIColor(red: 0.16, green: 0.11, blue: 0.42, alpha: 1).cgColor,
            UIColor(red: 0.36, green: 0.13, blue: 0.55, alpha: 1).cgColor,
            UIColor(red: 0.86, green: 0.27, blue: 0.46, alpha: 1).cgColor,
            UIColor(red: 0.98, green: 0.63, blue: 0.26, alpha: 1).cgColor,
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        layer.addSublayer(gradient)

        grid.strokeColor = UIColor.white.withAlphaComponent(0.14).cgColor
        grid.lineWidth = 1
        grid.fillColor = UIColor.clear.cgColor
        layer.addSublayer(grid)

        addSubview(inner)

        let blobColors: [UIColor] = [
            .systemTeal, .systemPink, .systemYellow, .systemGreen,
        ]
        for index in 0..<4 {
            let blob = UIView()
            blob.backgroundColor = blobColors[index].withAlphaComponent(0.55)
            blob.layer.cornerRadius = 26
            inner.addSubview(blob)
            blobs.append(blob)
        }

        label.text = "SOURCE"
        label.textColor = .white
        label.font = .systemFont(ofSize: 12, weight: .heavy)
        label.textAlignment = .center
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowRadius = 3
        label.layer.shadowOpacity = 0.5
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Layout must not depend on animation time: the demo may freeze the
        // enclosing layer (`layer.speed == 0`), which would otherwise leave
        // implicit frame animations stuck at their start value.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        inner.frame = CGRect(origin: inner.frame.origin, size: bounds.size)
        grid.frame = bounds
        grid.path = gridPath().cgPath
        label.frame = CGRect(x: 0, y: bounds.height - 24, width: bounds.width, height: 16)

        for (index, blob) in blobs.enumerated() {
            let size: CGFloat = index == 0 ? 70 : 48
            blob.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            blob.layer.cornerRadius = size / 2
            blob.center = CGPoint(
                x: bounds.width * (index % 2 == 0 ? 0.25 : 0.75),
                y: bounds.height * (index < 2 ? 0.3 : 0.7)
            )
        }
        CATransaction.commit()

        if !startedAnimations, bounds.width > 0, bounds.height > 0 {
            startedAnimations = true
            if !isPaused { startAnimations() }
        }
    }

    private func gridPath() -> UIBezierPath {
        let path = UIBezierPath()
        let step: CGFloat = 32
        var x: CGFloat = 0
        while x <= bounds.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: bounds.height)); x += step }
        var y: CGFloat = 0
        while y <= bounds.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: bounds.width, y: y)); y += step }
        return path
    }

    private func startAnimations() {
        for (index, blob) in blobs.enumerated() where blob.layer.animation(forKey: "drift") == nil {
            let target = CGPoint(
                x: bounds.width * (index % 2 == 0 ? 0.72 : 0.3),
                y: bounds.height * (index < 2 ? 0.65 : 0.35)
            )
            let animation = CABasicAnimation(keyPath: "position")
            animation.fromValue = blob.layer.position
            animation.toValue = target
            animation.duration = 2.2 + Double(index) * 0.65
            animation.autoreverses = true
            animation.repeatCount = .infinity
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            blob.layer.add(animation, forKey: "drift")
        }
    }
}
