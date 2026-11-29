#if canImport(UIKit)
import UIKit
import CAPrivate

/// A Swift view that replicates another view's content through the private
/// `_UIPortalView` / `CAPortalLayer`, without copying the hierarchy or
/// snapshotting every frame.
///
/// `PortalView` is a **container**, never a subclass of the private class: it
/// creates an `_UIPortalView` lazily and pins it to its bounds. Every portal
/// property lives on the container and is proxied to the private instance
/// through KVC.
///
/// The source view must be part of the render tree — the portal composites a
/// layer that the render server has to see. When the source has no superview
/// it is attached to the container at `alpha = 0` and shown only through the
/// portal. A source that already lives in the hierarchy (for example a
/// full-screen gradient behind the screen) is used as is, which is what the
/// "hole in the wall" (`matchesPosition = true`) mode needs.
@MainActor
public final class PortalView: UIView {

    /// Whether the private `_UIPortalView` class resolves on this OS.
    public static var isAvailable: Bool {
        PrivateUIView.isAvailable(PrivateClass.portalView)
    }

    /// The portal configuration. Changing `usesPrivateAPIs` rebuilds the
    /// backing view (portal ↔ snapshot); other changes are pushed through KVC.
    public var configuration: PortalConfiguration {
        didSet {
            guard configuration != oldValue else { return }
            if configuration.usesPrivateAPIs != oldValue.usesPrivateAPIs {
                rebuild()
            } else {
                applyConfiguration()
            }
        }
    }

    /// The view whose content is replicated. Keep it alive for the lifetime of
    /// the portal.
    public var sourceView: UIView? {
        didSet {
            guard sourceView !== oldValue else { return }
            prepareSource()
            bindSource()
            rebuildSnapshot()
        }
    }

    /// The backing layer of the private `_UIPortalView` instance.
    ///
    /// The replicated content is composited by the render server into this
    /// layer, so effects that must warp the content itself (a `CAMeshTransform`
    /// for refraction) have to be attached here rather than to an ancestor.
    /// `nil` in the App Store–safe path and when the class is unavailable.
    public var replicatedLayer: CALayer? {
        portal?.layer
    }

    // MARK: Proxied properties

    public var usesPrivateAPIs: Bool {
        get { configuration.usesPrivateAPIs }
        set { configuration.usesPrivateAPIs = newValue }
    }

    public var matchesPosition: Bool {
        get { configuration.matchesPosition }
        set { configuration.matchesPosition = newValue }
    }

    public var matchesTransform: Bool {
        get { configuration.matchesTransform }
        set { configuration.matchesTransform = newValue }
    }

    public var matchesAlpha: Bool {
        get { configuration.matchesAlpha }
        set { configuration.matchesAlpha = newValue }
    }

    public var hidesSourceView: Bool {
        get { configuration.hidesSourceView }
        set { configuration.hidesSourceView = newValue }
    }

    public var allowsHitTesting: Bool {
        get { configuration.allowsHitTesting }
        set { configuration.allowsHitTesting = newValue }
    }

    public var allowsBackdropGroups: Bool {
        get { configuration.allowsBackdropGroups }
        set { configuration.allowsBackdropGroups = newValue }
    }

    public var forwardsClientHitTestingToSourceView: Bool {
        get { configuration.forwardsClientHitTestingToSourceView }
        set { configuration.forwardsClientHitTestingToSourceView = newValue }
    }

    // MARK: Internals

    private var portal: UIView?
    private var snapshotOverlay: SnapshotOverlay?
    private weak var attachedSource: UIView?

    public init(sourceView: UIView? = nil, configuration: PortalConfiguration = PortalConfiguration()) {
        self.configuration = configuration
        self.sourceView = sourceView
        super.init(frame: .zero)
        backgroundColor = .clear
        clipsToBounds = true
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        // The portal may sit inside a paused layer (`layer.speed == 0`);
        // implicit animations would otherwise freeze these frames at zero.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        portal?.frame = bounds
        snapshotOverlay?.frame = bounds
        CATransaction.commit()
        snapshotOverlay?.setNeedsLayout()
    }

    // MARK: - Building

    private func rebuild() {
        portal?.removeFromSuperview()
        portal = nil
        snapshotOverlay?.removeFromSuperview()
        snapshotOverlay = nil

        if configuration.usesPrivateAPIs,
           let instance = PrivateUIView.make(PrivateClass.portalView) {
            instance.backgroundColor = .clear
            instance.frame = bounds
            instance.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            insertSubview(instance, aboveSubview: attachedSource ?? self)
            portal = instance
        } else {
            let overlay = SnapshotOverlay()
            overlay.frame = bounds
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(overlay)
            snapshotOverlay = overlay
        }

        prepareSource()
        applyConfiguration()
        bindSource()
        rebuildSnapshot()
    }

    /// A portal (and a snapshot) can only replicate a source that is part of
    /// the render tree. A detached source is attached at `alpha = 0` and shown
    /// only through the portal; a source already in a hierarchy is untouched.
    private func prepareSource() {
        guard let source = sourceView else { return }
        if attachedSource !== source {
            attachedSource = source
        }
        guard source.superview == nil else { return }
        source.alpha = 0
        source.frame = CGRect(origin: .zero, size: source.bounds.size)
        insertSubview(source, at: 0)
    }

    private func applyConfiguration() {
        guard let portal else { return }
        KVCAccess.setBool(portal, "matchesPosition", configuration.matchesPosition)
        KVCAccess.setBool(portal, "matchesTransform", configuration.matchesTransform)
        KVCAccess.setBool(portal, "matchesAlpha", configuration.matchesAlpha)
        KVCAccess.setBool(portal, "hidesSourceView", configuration.hidesSourceView)
        KVCAccess.setBool(portal, "allowsHitTesting", configuration.allowsHitTesting)
        KVCAccess.setBool(portal, "allowsBackdropGroups", configuration.allowsBackdropGroups)
        KVCAccess.setBool(
            portal,
            "forwardsClientHitTestingToSourceView",
            configuration.forwardsClientHitTestingToSourceView
        )
    }

    private func bindSource() {
        guard let portal, let source = sourceView else { return }
        KVCAccess.set(portal, "sourceView", source)
    }

    private func rebuildSnapshot() {
        guard let overlay = snapshotOverlay, let source = sourceView else { return }
        overlay.update(source: source, matchesPosition: configuration.matchesPosition)
    }
}
#endif
