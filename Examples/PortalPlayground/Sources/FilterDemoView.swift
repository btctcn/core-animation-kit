import UIKit
import CAFilterKit

/// Two tiles: a color matrix applied through `CAFilterKit`, and a backdrop
/// blur masked with a distance mask. Both go through the private-filter gate.
final class FilterDemoView: UIView {

    private let leftTile = UIView()
    private let leftGradient = CAGradientLayer()
    private let leftLabel = UILabel()

    private let rightTile = UIView()
    private let rightPattern = UIView()
    private let rightGradient = CAGradientLayer()
    private let rightLabel = UILabel()
    private var blurLayer: CALayer?

    var filtersEnabled = false {
        didSet { guard filtersEnabled != oldValue else { return }; apply() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true

        leftTile.clipsToBounds = true
        leftTile.layer.cornerRadius = 16
        leftGradient.colors = [
            UIColor.systemOrange.cgColor,
            UIColor.systemPink.cgColor,
            UIColor.systemPurple.cgColor,
        ]
        leftGradient.startPoint = CGPoint(x: 0, y: 0)
        leftGradient.endPoint = CGPoint(x: 1, y: 1)
        leftTile.layer.addSublayer(leftGradient)
        leftLabel.text = "colorMatrix"
        configureLabel(leftLabel)
        leftTile.addSubview(leftLabel)
        addSubview(leftTile)

        rightTile.clipsToBounds = true
        rightTile.layer.cornerRadius = 16
        rightTile.backgroundColor = .black
        rightGradient.colors = [
            UIColor.systemIndigo.cgColor,
            UIColor.systemTeal.cgColor,
            UIColor.systemOrange.cgColor,
        ]
        rightGradient.startPoint = CGPoint(x: 0, y: 1)
        rightGradient.endPoint = CGPoint(x: 1, y: 0)
        rightPattern.layer.addSublayer(rightGradient)
        buildPattern()
        rightTile.addSubview(rightPattern)
        rightLabel.text = "backdrop blur"
        configureLabel(rightLabel)
        rightTile.addSubview(rightLabel)
        addSubview(rightTile)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 12
        let tileWidth = (bounds.width - gap) / 2
        leftTile.frame = CGRect(x: 0, y: 0, width: tileWidth, height: bounds.height)
        rightTile.frame = CGRect(x: tileWidth + gap, y: 0, width: tileWidth, height: bounds.height)
        leftGradient.frame = leftTile.bounds
        rightPattern.frame = rightTile.bounds
        rightGradient.frame = rightPattern.bounds
        leftLabel.frame = CGRect(x: 8, y: leftTile.bounds.height - 24, width: tileWidth - 16, height: 18)
        rightLabel.frame = CGRect(x: 8, y: rightTile.bounds.height - 24, width: tileWidth - 16, height: 18)
        apply()
    }

    private func configureLabel(_ label: UILabel) {
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .left
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowRadius = 3
        label.layer.shadowOpacity = 0.6
    }

    private func buildPattern() {
        let colors: [UIColor] = [.systemGreen, .systemBlue, .systemYellow, .systemRed]
        for index in 0..<8 {
            let size: CGFloat = index % 2 == 0 ? 54 : 36
            let dot = UIView()
            dot.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            dot.backgroundColor = colors[index % colors.count].withAlphaComponent(0.85)
            dot.layer.cornerRadius = size / 2
            dot.center = CGPoint(
                x: CGFloat(index % 4) * 46 + 24,
                y: CGFloat(index / 2) * 60 + 30
            )
            rightPattern.addSubview(dot)
        }
    }

    private func apply() {
        leftTile.layer.filters = nil
        blurLayer?.removeFromSuperlayer()
        blurLayer = nil

        guard filtersEnabled, LayerFilter.isAvailable else { return }

        if let sepia = LayerFilter.colorMatrix(.sepia(intensity: 0.9)) {
            sepia.apply(to: leftTile.layer)
        }

        let size = rightTile.bounds.size
        guard size.width > 1, size.height > 1 else { return }
        let mask = DistanceMask.roundedRect(size: size, cornerRadius: 16, feather: 32)
        if let blur = BackdropBlur.makeLayer(size: size, radius: 14, mask: mask) {
            rightTile.layer.addSublayer(blur)
            blurLayer = blur
        }
    }
}
