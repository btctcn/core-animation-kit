import UIKit

/// Expanding ring outlines drawn **above** the water. The layer is never put
/// under a mesh, so the rings stay crisp while the floor underneath warps.
final class RippleRingsView: UIView {

    struct Impulse {
        var center: CGPoint
        var start: CFTimeInterval
        var amplitude: CGFloat
    }

    var waveSpeed: CGFloat = 480
    var lifetime: CFTimeInterval = 2.0

    private(set) var impulses: [Impulse] = []
    private var time: CFTimeInterval = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func addImpulse(at center: CGPoint, time: CFTimeInterval, amplitude: CGFloat = 1) {
        impulses.append(Impulse(center: center, start: time, amplitude: amplitude))
        setNeedsDisplay()
    }

    func reset() {
        impulses.removeAll()
        time = 0
        setNeedsDisplay()
    }

    func update(time: CFTimeInterval) {
        self.time = time
        impulses.removeAll { time - $0.start > lifetime }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.setLineWidth(1.2)

        for impulse in impulses {
            let age = time - impulse.start
            guard age >= 0, age <= lifetime else { continue }
            let fade = CGFloat(1 - age / lifetime)
            let radius = waveSpeed * CGFloat(age)
            // A three-stroke band reads as a wave crest rather than a hairline.
            for ring in 0..<3 {
                let r = radius - CGFloat(ring) * 2.5
                guard r > 0 else { continue }
                let alpha = 0.80 * fade * fade * impulse.amplitude * (1 - CGFloat(ring) * 0.28)
                context.setStrokeColor(UIColor(red: 0.72, green: 0.92, blue: 1.0, alpha: alpha).cgColor)
                context.strokeEllipse(
                    in: CGRect(x: impulse.center.x - r, y: impulse.center.y - r, width: 2 * r, height: 2 * r)
                )
            }
        }
    }
}
