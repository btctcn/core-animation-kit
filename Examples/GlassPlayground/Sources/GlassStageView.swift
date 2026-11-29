import UIKit
import GlassKit

/// Hosts the moving backdrop and one or two glass panes: the GlassKit
/// reconstruction and, on iOS 26+, the native `UIGlassEffect` for a
/// side-by-side comparison.
final class GlassStageView: UIView {

    let backdrop = BackdropView()
    let glass = GlassView()

    private var nativeContainer: UIVisualEffectView?
    private let ourLabel = UILabel()
    private let nativeLabel = UILabel()
    private let contentLabel = UILabel()

    var style = GlassStyle() {
        didSet {
            guard style != oldValue else { return }
            glass.style = style
            setNeedsLayout()
        }
    }

    var isPaused = true {
        didSet { backdrop.isPaused = isPaused }
    }

    var showNative = false {
        didSet { rebuildNative() }
    }

    var hideGlass = false {
        didSet {
            glass.isHidden = hideGlass
            nativeContainer?.isHidden = hideGlass
            setNeedsLayout()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true

        addSubview(backdrop)
        glass.backgroundSource = backdrop
        addSubview(glass)

        contentLabel.text = "GlassKit"
        contentLabel.font = .systemFont(ofSize: 22, weight: .bold)
        contentLabel.textColor = .white
        contentLabel.textAlignment = .center
        contentLabel.layer.shadowColor = UIColor.black.cgColor
        contentLabel.layer.shadowRadius = 4
        contentLabel.layer.shadowOpacity = 0.4
        glass.setContent(contentLabel)

        for label in [ourLabel, nativeLabel] {
            label.font = .systemFont(ofSize: 11, weight: .semibold)
            label.textColor = .white.withAlphaComponent(0.85)
            label.textAlignment = .center
            addSubview(label)
        }
        ourLabel.text = "GlassKit"

        rebuildNative()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.frame = bounds
        let sideBySide = showNative && nativeContainer != nil
        if sideBySide {
            let gap: CGFloat = 14
            let inset: CGFloat = 14
            let labelHeight: CGFloat = 18
            let height = min(190, bounds.height * 0.5)
            let width = (bounds.width - 2 * inset - gap) / 2
            let y = (bounds.height - height) / 2
            glass.frame = CGRect(x: inset, y: y, width: width, height: height)
            nativeContainer?.frame = CGRect(x: inset + width + gap, y: y, width: width, height: height)
            ourLabel.frame = CGRect(x: inset, y: y + height + 6, width: width, height: labelHeight)
            nativeLabel.frame = CGRect(
                x: inset + width + gap,
                y: y + height + 6,
                width: width,
                height: labelHeight
            )
            nativeLabel.isHidden = false
        } else {
            let size = CGSize(width: min(320, bounds.width - 40), height: 190)
            glass.frame = CGRect(
                x: (bounds.width - size.width) / 2,
                y: (bounds.height - size.height) / 2,
                width: size.width,
                height: size.height
            )
            nativeContainer?.frame = .zero
            ourLabel.frame = .zero
            nativeLabel.isHidden = true
        }
        nativeContainer?.layer.cornerRadius = style.cornerRadius
        CATransaction.commit()
    }

    private func rebuildNative() {
        nativeContainer?.removeFromSuperview()
        nativeContainer = nil
        guard showNative else { setNeedsLayout(); return }

        if #available(iOS 26.0, *) {
            let container = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
            container.layer.cornerRadius = style.cornerRadius
            container.layer.cornerCurve = .continuous
            container.clipsToBounds = true
            let label = UILabel()
            label.text = "UIGlassEffect"
            label.font = .systemFont(ofSize: 22, weight: .bold)
            label.textColor = .white
            label.textAlignment = .center
            label.translatesAutoresizingMaskIntoConstraints = false
            container.contentView.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: container.contentView.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: container.contentView.centerYAnchor),
            ])
            addSubview(container)
            nativeContainer = container
            nativeLabel.text = "native UIGlassEffect (iOS 26+)"
        } else {
            nativeLabel.text = "native glass unavailable on this OS"
        }
        setNeedsLayout()
    }
}
