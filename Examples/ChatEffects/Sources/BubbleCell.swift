import UIKit
import PortalKit

/// One chat message. The bubble body is a `PortalView` with
/// `matchesPosition = true`: it shows the fragment of the hidden full-screen
/// gradient that lines up with the bubble's position in the window.
/// The little tail is a second, masked portal so it continues the gradient.
final class BubbleCell: UICollectionViewCell {

    static let labelFont = UIFont.systemFont(ofSize: 16)
    static let horizontalTextInset: CGFloat = 12
    static let verticalTextInset: CGFloat = 10
    static let tailSize = CGSize(width: 9, height: 10)

    private let bubbleContainer = UIView()
    private let bubbleMask = CAShapeLayer()
    private let portal = PortalView()
    private let label = UILabel()
    private let tailPortal = PortalView()
    private let tailMask = CAShapeLayer()

    private var isOutgoing = false
    private var isFirstInGroup = true
    private var isLastInGroup = true
    private var hasTail = false

    var bubbleFrameInCell: CGRect {
        CGRect(origin: bubbleContainer.frame.origin, size: bubbleContainer.bounds.size)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.clipsToBounds = false
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        bubbleContainer.backgroundColor = .clear
        bubbleContainer.layer.mask = bubbleMask
        contentView.addSubview(bubbleContainer)

        portal.clipsToBounds = true
        portal.isUserInteractionEnabled = false
        bubbleContainer.addSubview(portal)

        label.numberOfLines = 0
        label.font = Self.labelFont
        label.textColor = .white
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.18
        label.layer.shadowRadius = 1
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
        contentView.addSubview(label)

        tailPortal.isUserInteractionEnabled = false
        tailPortal.layer.mask = tailMask
        contentView.addSubview(tailPortal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Sizing

    static func bubbleSize(text: String, maxBubbleWidth: CGFloat) -> CGSize {
        let available = maxBubbleWidth - horizontalTextInset * 2
        let bounds = (text as NSString).boundingRect(
            with: CGSize(width: available, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: labelFont],
            context: nil
        )
        let width = min(maxBubbleWidth, ceil(bounds.width) + horizontalTextInset * 2)
        let height = ceil(bounds.height) + verticalTextInset * 2
        return CGSize(width: width, height: height)
    }

    // MARK: - Configuration

    func configure(
        message: ChatMessage,
        isFirstInGroup: Bool,
        isLastInGroup: Bool,
        source: UIView,
        configuration: PortalConfiguration,
        maxBubbleWidth: CGFloat
    ) {
        self.isOutgoing = message.outgoing
        self.isFirstInGroup = isFirstInGroup
        self.isLastInGroup = isLastInGroup
        self.hasTail = isLastInGroup

        label.text = message.text
        label.textAlignment = .natural

        var portalConfiguration = configuration
        portalConfiguration.matchesPosition = true
        portalConfiguration.hidesSourceView = false

        portal.configuration = portalConfiguration
        portal.sourceView = source
        tailPortal.configuration = portalConfiguration
        tailPortal.sourceView = source
        tailPortal.isHidden = !hasTail

        setNeedsLayout()
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()

        let bubbleSize = Self.bubbleSize(
            text: label.text ?? "",
            maxBubbleWidth: bounds.width - Self.tailSize.width
        )
        let bubbleX = isOutgoing
            ? bounds.width - bubbleSize.width
            : Self.tailSize.width
        bubbleContainer.frame = CGRect(
            x: bubbleX,
            y: 0,
            width: bubbleSize.width,
            height: bubbleSize.height
        )
        portal.frame = bubbleContainer.bounds
        label.frame = bubbleContainer.frame.insetBy(
            dx: Self.horizontalTextInset,
            dy: Self.verticalTextInset
        )

        updateBubbleMask()
        layoutTail()
    }

    private func updateBubbleMask() {
        let full: CGFloat = 18
        let tight: CGFloat = 6
        let radii: (tl: CGFloat, tr: CGFloat, br: CGFloat, bl: CGFloat)
        if isOutgoing {
            radii = (
                tl: full,
                tr: isFirstInGroup ? full : tight,
                br: isLastInGroup ? full : tight,
                bl: full
            )
        } else {
            radii = (
                tl: isFirstInGroup ? full : tight,
                tr: full,
                br: full,
                bl: isLastInGroup ? full : tight
            )
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bubbleMask.frame = bubbleContainer.bounds
        bubbleMask.path = BubbleCell.roundedPath(
            rect: bubbleContainer.bounds,
            topLeft: radii.tl,
            topRight: radii.tr,
            bottomRight: radii.br,
            bottomLeft: radii.bl
        )
        CATransaction.commit()
    }

    private func layoutTail() {
        guard hasTail else { return }
        let size = Self.tailSize
        let frame = CGRect(
            x: isOutgoing ? bubbleContainer.frame.maxX - size.width + 2 : bubbleContainer.frame.minX - 2,
            y: bubbleContainer.frame.maxY - size.height,
            width: size.width,
            height: size.height
        )
        tailPortal.frame = frame

        let path = UIBezierPath()
        if isOutgoing {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
        } else {
            path.move(to: CGPoint(x: size.width, y: 0))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
        }
        path.close()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tailMask.frame = tailPortal.bounds
        tailMask.path = path.cgPath
        CATransaction.commit()
    }

    private static func roundedPath(
        rect: CGRect,
        topLeft: CGFloat,
        topRight: CGFloat,
        bottomRight: CGFloat,
        bottomLeft: CGFloat
    ) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + topLeft, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - topRight, y: rect.minY))
        if topRight > 0 {
            path.addArc(
                center: CGPoint(x: rect.maxX - topRight, y: rect.minY + topRight),
                radius: topRight,
                startAngle: -.pi / 2,
                endAngle: 0,
                clockwise: false
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRight))
        if bottomRight > 0 {
            path.addArc(
                center: CGPoint(x: rect.maxX - bottomRight, y: rect.maxY - bottomRight),
                radius: bottomRight,
                startAngle: 0,
                endAngle: .pi / 2,
                clockwise: false
            )
        }
        path.addLine(to: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY))
        if bottomLeft > 0 {
            path.addArc(
                center: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY - bottomLeft),
                radius: bottomLeft,
                startAngle: .pi / 2,
                endAngle: .pi,
                clockwise: false
            )
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topLeft))
        if topLeft > 0 {
            path.addArc(
                center: CGPoint(x: rect.minX + topLeft, y: rect.minY + topLeft),
                radius: topLeft,
                startAngle: .pi,
                endAngle: 3 * .pi / 2,
                clockwise: false
            )
        }
        path.closeSubpath()
        return path
    }
}
