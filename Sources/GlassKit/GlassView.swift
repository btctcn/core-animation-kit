#if canImport(UIKit)
import UIKit
import QuartzCore
import PortalKit
import CAFilterKit
import MeshKit
import RefractionMath

/// A reconstruction of the iOS 26 "Liquid Glass" material on iOS 13+.
///
/// The backdrop is replicated through a `PortalView` that is deliberately
/// wider than the glass shape, warped by a `MeshKit` from-mode mesh (the
/// refraction profile from `RefractionMath`), blurred at the edge with
/// `BackdropBlur`, graded with a private `colorMatrix`, and finished with an
/// SDF rim. This is research/education code: every private use is gated by
/// `GlassStyle.usesPrivateAPIs`, and the App Store–safe path is a system blur
/// plus a tinted shape.
///
/// The view paints over the backdrop; it is not interactive by default.
/// Place controls outside it, or set `isUserInteractionEnabled` yourself.
@MainActor
public final class GlassView: UIView {

    /// Whether the private pieces (portal, mesh, CAFilter, backdrop layer)
    /// resolve on this OS.
    public static var isAvailable: Bool {
        PortalView.isAvailable
            && MeshTransform.isAvailable
            && LayerFilter.isAvailable
            && BackdropBlur.isAvailable
    }

    /// Rebuilds the effect stack when it changes.
    public var style: GlassStyle {
        didSet {
            guard style != oldValue else { return }
            rebuild()
        }
    }

    /// The view whose backdrop is replicated, refracted and blurred. It must
    /// already sit behind the glass in the hierarchy for `matchesPosition` to
    /// line the portal up with the window (the intended setup). Without a
    /// source the glass is a plain (blurred) tinted pane.
    public var backgroundSource: UIView? {
        didSet {
            guard backgroundSource !== oldValue else { return }
            rebuild()
        }
    }

    /// The view layered inside the glass, above the effects.
    public private(set) var contentView: UIView?

    // MARK: Internals

    private let safeEffectView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let safeTintView = UIView()
    private let backdropView = UIView()
    private let blurHost = UIView()
    private let rimHost = UIView()

    private var channelViews: [UIView] = []
    private var portals: [PortalView] = []
    private var blurLayers: [CALayer] = []
    private var rimLayer: CALayer?

    private let gridStep: CGFloat = 4
    private static let aberrationScales: [CGFloat] = [1.08, 1.0, 0.92]

    private var usesPrivatePath: Bool {
        style.usesPrivateAPIs
    }

    // MARK: Init

    public init(style: GlassStyle = GlassStyle(), backgroundSource: UIView? = nil) {
        self.style = style
        self.backgroundSource = backgroundSource
        super.init(frame: .zero)
        backgroundColor = .clear
        isUserInteractionEnabled = false

        safeEffectView.isUserInteractionEnabled = false
        safeTintView.isUserInteractionEnabled = false
        safeTintView.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        backdropView.clipsToBounds = false
        backdropView.isUserInteractionEnabled = false
        blurHost.isUserInteractionEnabled = false
        rimHost.isUserInteractionEnabled = false

        addSubview(safeEffectView)
        addSubview(safeTintView)
        addSubview(backdropView)
        addSubview(blurHost)
        addSubview(rimHost)

        applyShape()
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Adds (or removes) the content shown inside the glass. The view is
    /// resized to the glass bounds; it is display-only while the glass itself
    /// is non-interactive.
    public func setContent(_ view: UIView?) {
        contentView?.removeFromSuperview()
        contentView = view
        guard let view else { return }
        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(view)
        setNeedsLayout()
    }

    // MARK: Layout

    public override func layoutSubviews() {
        super.layoutSubviews()
        applyShape()

        let padding = style.portalPadding
        let paddedSize = CGSize(
            width: bounds.width + 2 * padding,
            height: bounds.height + 2 * padding
        )

        safeEffectView.frame = bounds
        safeTintView.frame = bounds
        backdropView.frame = bounds
        blurHost.frame = bounds
        rimHost.frame = bounds
        contentView?.frame = bounds

        for (index, channel) in channelViews.enumerated() {
            channel.frame = bounds.insetBy(dx: -padding, dy: -padding)
            portals[index].frame = channel.bounds
        }

        updateMeshes(paddedSize: paddedSize, padding: padding)
        updateBlur()
        updateRim()
    }

    private func applyShape() {
        layer.cornerRadius = style.cornerRadius
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        safeEffectView.layer.cornerRadius = style.cornerRadius
        safeEffectView.layer.cornerCurve = .continuous
        safeEffectView.clipsToBounds = true
        safeTintView.layer.cornerRadius = style.cornerRadius
        safeTintView.layer.cornerCurve = .continuous
        safeTintView.clipsToBounds = true
    }

    // MARK: - Building

    private func rebuild() {
        channelViews.forEach { $0.removeFromSuperview() }
        channelViews.removeAll()
        portals.removeAll()
        blurLayers.forEach { $0.removeFromSuperlayer() }
        blurLayers.removeAll()
        rimLayer?.removeFromSuperlayer()
        rimLayer = nil

        safeEffectView.isHidden = usesPrivatePath
        safeTintView.isHidden = usesPrivatePath
        backdropView.isHidden = !usesPrivatePath

        if usesPrivatePath {
            buildChannels()
            applyTint()
        }
        setNeedsLayout()
    }

    private func buildChannels() {
        guard let source = backgroundSource,
              PortalView.isAvailable,
              LayerFilter.isAvailable
        else { return }

        let aberration = style.chromaticAberration
        let count = aberration ? 3 : 1
        let isolations: [ColorMatrix4x5?] = aberration
            ? [.redChannel, .greenChannel, .blueChannel]
            : [nil]

        for index in 0..<count {
            let channel = UIView()
            channel.isUserInteractionEnabled = false
            channel.clipsToBounds = false
            // In the aberration path a channel keeps only its colour channel;
            // the tint is applied once to the plusL composite below, not per
            // channel (three biases would stack and wash the glass out).
            if let isolation = isolations[index],
               let filter = LayerFilter.colorMatrix(isolation) {
                channel.layer.filters = [filter.raw]
            }
            if aberration {
                CompositingFilter.plusL.apply(to: channel.layer)
            }

            let portal = PortalView(
                sourceView: source,
                configuration: PortalConfiguration(
                    usesPrivateAPIs: true,
                    matchesPosition: true
                )
            )
            portal.isUserInteractionEnabled = false
            portal.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            channel.addSubview(portal)

            backdropView.addSubview(channel)
            channelViews.append(channel)
            portals.append(portal)
        }
    }

    /// The Regular colour matrix is applied to the whole backdrop composite:
    /// after the three channels are summed by `plusL`, or to the single pass
    /// when aberration is off.
    private func applyTint() {
        backdropView.layer.filters = nil
        guard usesPrivatePath,
              LayerFilter.isAvailable,
              let matrix = style.tint.matrix,
              let filter = LayerFilter.colorMatrix(matrix)
        else { return }
        backdropView.layer.filters = [filter.raw]
    }

    // MARK: - Meshes

    private func updateMeshes(paddedSize: CGSize, padding: CGFloat) {
        guard usesPrivatePath,
              style.refraction,
              !channelViews.isEmpty,
              MeshTransform.isAvailable
        else {
            for portal in portals {
                portal.replicatedLayer?.meshTransform = nil
            }
            return
        }

        let resolution = GlassRefraction.gridResolution(for: bounds.size, step: gridStep)
        let baseField = RefractionField(
            parameters: style.refractionParameters,
            shapeSize: bounds.size,
            cornerRadius: style.cornerRadius
        )

        for (index, portal) in portals.enumerated() {
            var field = baseField
            if portals.count == Self.aberrationScales.count {
                field.offsetScale = Self.aberrationScales[index]
            }
            let mesh = GlassRefraction.mesh(
                field: field,
                canvasSize: paddedSize,
                shapeOrigin: CGPoint(x: padding, y: padding),
                rows: resolution,
                columns: resolution,
                subdivision: 1
            )
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            portal.replicatedLayer?.meshTransform = mesh
            CATransaction.commit()
        }
    }

    // MARK: - Blur

    private func updateBlur() {
        blurLayers.forEach { $0.removeFromSuperlayer() }
        blurLayers.removeAll()
        guard usesPrivatePath, style.blurRadius > 0, bounds.width > 1, bounds.height > 1 else { return }

        // Uniform blur over the whole pane. It is clipped by the view's own
        // rounded mask, and the portal is padded, so the blur never samples
        // empty space at the silhouette. Kept moderate so the refraction near
        // the edge stays readable.
        if let base = BackdropBlur.makeLayer(size: bounds.size, radius: style.blurRadius * 0.6) {
            blurHost.layer.addSublayer(base)
            blurLayers.append(base)
        }

        // Stronger blur along the contour, the way native glass thickens at
        // the edge, via the rounded-rect distance mask.
        let feather = max(style.edgeWidth, style.blurRadius * 1.5)
        let mask = DistanceMask.roundedRect(
            size: bounds.size,
            cornerRadius: style.cornerRadius,
            feather: feather
        )
        if let edge = BackdropBlur.makeLayer(
            size: bounds.size,
            radius: style.blurRadius * 1.4,
            mask: mask
        ) {
            blurHost.layer.addSublayer(edge)
            blurLayers.append(edge)
        }
    }

    // MARK: - Rim

    private func updateRim() {
        rimLayer?.removeFromSuperlayer()
        rimLayer = nil
        guard style.rimHighlight, bounds.width > 2, bounds.height > 2 else { return }

        let scale = max(traitCollection.displayScale, 1)
        guard let image = GlassRim.image(
            size: bounds.size,
            cornerRadius: style.cornerRadius,
            band: max(6, style.edgeWidth * 0.6),
            scale: scale
        ) else { return }

        let layer = CALayer()
        layer.frame = bounds
        layer.contents = image
        layer.contentsGravity = .resize
        rimHost.layer.addSublayer(layer)
        rimLayer = layer
    }

    // MARK: - Test hooks

    /// Number of portal passes currently built (0 in the safe path).
    var debugPortalCount: Int { portals.count }

    /// Whether the App Store–safe stack is on screen.
    var debugUsesSafePath: Bool { !safeEffectView.isHidden }

    /// Whether a refraction mesh reached the first portal's replicated layer.
    var debugHasRefractionMesh: Bool {
        portals.first?.replicatedLayer?.meshTransform != nil
    }

    /// Number of private filters installed: channel isolations plus the tint
    /// on the backdrop composite.
    var debugFilterCount: Int {
        channelViews.reduce(0) { $0 + ($1.layer.filters?.count ?? 0) }
            + (backdropView.layer.filters?.count ?? 0)
    }

    var debugBlurLayerCount: Int { blurHost.layer.sublayers?.count ?? 0 }
    var debugRimLayerCount: Int { rimHost.layer.sublayers?.count ?? 0 }
}

extension ColorMatrix4x5 {
    static let redChannel = ColorMatrix4x5(rows: [
        [1, 0, 0, 0, 0],
        [0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0],
        [0, 0, 0, 1, 0],
    ])
    static let greenChannel = ColorMatrix4x5(rows: [
        [0, 0, 0, 0, 0],
        [0, 1, 0, 0, 0],
        [0, 0, 0, 0, 0],
        [0, 0, 0, 1, 0],
    ])
    static let blueChannel = ColorMatrix4x5(rows: [
        [0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0],
        [0, 0, 1, 0, 0],
        [0, 0, 0, 1, 0],
    ])
}
#endif
