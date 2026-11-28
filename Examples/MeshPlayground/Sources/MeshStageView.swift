import UIKit
import QuartzCore
import MeshKit

/// Hosts the deformable content and applies a `MeshTransform` to its layer.
final class MeshStageView: UIView {

    enum DeformerKind: String, CaseIterable, Identifiable {
        case none, bulge, pinch, wave, cylinder, droplet, fisheye

        var id: String { rawValue }
        var title: String { rawValue.capitalized }
    }

    var deformer: DeformerKind = .bulge {
        didSet { guard deformer != oldValue else { return }; applyMesh() }
    }

    var usesContentMode = false {
        didSet { guard usesContentMode != oldValue else { return }; applyMesh() }
    }

    var usesPrivateAPIs = true {
        didSet { guard usesPrivateAPIs != oldValue else { return }; applyMesh() }
    }

    var radius: CGFloat = 0.5 {
        didSet { guard radius != oldValue else { return }; applyMesh() }
    }

    var amount: CGFloat = 0.45 {
        didSet { guard amount != oldValue else { return }; applyMesh() }
    }

    var subdivision = 1 {
        didSet { guard subdivision != oldValue else { return }; applyMesh() }
    }

    var isAnimating = false {
        didSet { guard isAnimating != oldValue else { return }; applyMesh() }
    }

    var rows = 16 {
        didSet { guard rows != oldValue else { return }; applyMesh() }
    }

    var drawsSolid = false {
        didSet { content.drawsSolid = drawsSolid }
    }

    private var columns: Int { rows }
    private let content = MeshContentView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        addSubview(content)
        applyMesh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        content.frame = bounds
        CATransaction.commit()
    }

    // MARK: - Mesh

    private func deform() -> (CGPoint) -> CGPoint {
        switch deformer {
        case .none:
            return { $0 }
        case .bulge:
            return MeshDeformer.bulge(radius: radius, amount: amount)
        case .pinch:
            return MeshDeformer.pinch(radius: radius, amount: max(0, amount))
        case .wave:
            return MeshDeformer.wave(axis: .horizontal, amplitude: max(0, radius) * 0.3, frequency: 1 + max(0, amount) * 2)
        case .cylinder:
            return MeshDeformer.cylinder(radius: radius, angle: 0.4 + max(0, amount) * 2)
        case .droplet:
            return MeshDeformer.droplet(radius: radius, amount: max(0, amount))
        case .fisheye:
            return MeshDeformer.fisheye(amount: amount)
        }
    }

    private func makeMesh() -> MeshTransform? {
        guard usesPrivateAPIs, deformer != .none, MeshTransform.isAvailable else { return nil }
        let deform = deform()
        var mesh: MeshTransform?
        if usesContentMode {
            mesh = MeshTransform.deformingContent(rows: rows, columns: columns, deform)
        } else {
            mesh = MeshTransform.deformingGeometry(rows: rows, columns: columns, deform)
        }
        if subdivision >= 0 {
            mesh = mesh?.withSubdivision(subdivision) ?? mesh
        }
        return mesh
    }

    private func applyMesh() {
        let layer = content.layer
        layer.removeAnimation(forKey: "mesh.pulse")

        guard let mesh = makeMesh() else {
            layer.meshTransform = nil
            return
        }
        layer.meshTransform = mesh

        if isAnimating {
            startPulse(on: layer)
        }
    }

    /// A pulsing bulge: frames share the grid topology, so Core Animation
    /// interpolates the vertices.
    private func startPulse(on layer: CALayer) {
        let steps = 24
        var frames: [MeshTransform] = []
        for index in 0...steps {
            let phase = CGFloat(index) / CGFloat(steps)
            let pulse = sin(phase * .pi)
            let pulsingAmount = 0.08 + 0.55 * pulse
            if let frame = MeshTransform.deformingGeometry(
                rows: rows,
                columns: columns,
                MeshDeformer.bulge(radius: 0.5, amount: pulsingAmount)
            ) {
                frames.append(frame)
            }
        }
        guard frames.count > 1 else { return }
        let animation = MeshAnimation.keyframes(frames, duration: 2)
        animation.repeatCount = .infinity
        layer.add(animation, forKey: "mesh.pulse")
    }
}
