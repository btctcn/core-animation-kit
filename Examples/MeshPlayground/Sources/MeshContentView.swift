import UIKit

/// The content that gets deformed: a checkerboard with a gradient disc, an SF
/// Symbol and a label, all drawn into the layer's backing store so the mesh
/// deforms a single bitmap.
final class MeshContentView: UIView {

    /// Draw a single flat gradient instead of the checkerboard. Diagnostic:
    /// tells content-sampling gaps apart from mesh-triangulation seams.
    var drawsSolid = false {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.06, alpha: 1)
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(), bounds.width > 0, bounds.height > 0 else {
            return
        }

        if drawsSolid {
            drawSolidGradient(in: context)
            return
        }
        drawCheckerboard(in: context)
        drawDisc(in: context)
        drawSymbol()
        drawLabel()
    }

    private func drawSolidGradient(in context: CGContext) {
        let colors = [
            UIColor(red: 0.2, green: 0.8, blue: 1.0, alpha: 1).cgColor,
            UIColor(red: 0.95, green: 0.3, blue: 0.6, alpha: 1).cgColor,
        ] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) else { return }
        context.drawLinearGradient(
            gradient,
            start: .zero,
            end: CGPoint(x: bounds.maxX, y: bounds.maxY),
            options: []
        )
    }

    private func drawCheckerboard(in context: CGContext) {
        let tile: CGFloat = 30
        let columns = Int(ceil(bounds.width / tile))
        let rows = Int(ceil(bounds.height / tile))
        let colors: [UIColor] = [
            UIColor(red: 0.09, green: 0.13, blue: 0.19, alpha: 1),
            UIColor(red: 0.15, green: 0.22, blue: 0.32, alpha: 1),
        ]
        for row in 0..<rows {
            for column in 0..<columns {
                context.setFillColor(colors[(row + column) % 2].cgColor)
                context.fill(CGRect(
                    x: CGFloat(column) * tile,
                    y: CGFloat(row) * tile,
                    width: tile,
                    height: tile
                ))
            }
        }
    }

    private func drawDisc(in context: CGContext) {
        let diameter = min(bounds.width, bounds.height) * 0.62
        let discRect = CGRect(
            x: bounds.midX - diameter / 2,
            y: bounds.midY - diameter / 2,
            width: diameter,
            height: diameter
        )
        let colors = [
            UIColor(red: 0.2, green: 0.85, blue: 1.0, alpha: 1).cgColor,
            UIColor(red: 0.9, green: 0.25, blue: 0.75, alpha: 1).cgColor,
        ] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) else { return }

        context.saveGState()
        context.addEllipse(in: discRect)
        context.clip()
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: discRect.minX, y: discRect.minY),
            end: CGPoint(x: discRect.maxX, y: discRect.maxY),
            options: []
        )
        context.restoreGState()
    }

    private func drawSymbol() {
        let configuration = UIImage.SymbolConfiguration(pointSize: 74, weight: .bold)
        guard let symbol = UIImage(systemName: "sparkles", withConfiguration: configuration)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)
        else { return }
        let size = symbol.size
        symbol.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2 - 18))
    }

    private func drawLabel() {
        let text = "MeshKit" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 34, weight: .heavy),
            .foregroundColor: UIColor.white,
            .kern: 1.5,
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY + 46), withAttributes: attributes)
    }
}
