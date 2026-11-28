import UIKit
import PortalKit

/// The stage: a live video source plus up to two miniatures. The portal
/// miniature mirrors the source live; the snapshot miniature is the safe-mode
/// fallback and therefore frozen at capture time.
final class PiPStageView: UIView {

    var mode: PiPMode = .both {
        didSet { guard mode != oldValue else { return }; applyMode() }
    }

    var sourceKind: PiPSourceKind = .frames {
        didSet { guard sourceKind != oldValue else { return }; rebuildSource() }
    }

    var workaround = true {
        didSet { guard workaround != oldValue else { return }; applyWorkaround() }
    }

    var isPaused = false {
        didSet { sourceView?.isPaused = isPaused }
    }

    var dumpLabel: String?

    private let sourceStage = UIView()
    private let portalCard = MiniCardView(title: "PORTAL — live", usesPrivateAPIs: true)
    private let snapshotCard = MiniCardView(title: "SNAPSHOT — frozen", usesPrivateAPIs: false)
    private var sourceView: VideoSourceView?
    private var movieURL: URL?
    private var didDump = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.07, alpha: 1)

        sourceStage.backgroundColor = UIColor(white: 0.08, alpha: 1)
        sourceStage.layer.cornerRadius = 18
        sourceStage.layer.cornerCurve = .continuous
        sourceStage.clipsToBounds = true
        addSubview(sourceStage)

        addSubview(portalCard)
        addSubview(snapshotCard)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Build

    func start() {
        rebuildSource()
    }

    private func rebuildSource() {
        sourceView?.removeFromSuperview()

        let source: VideoSourceView
        switch sourceKind {
        case .frames:
            source = FrameVideoView()
        case .player:
            source = PlayerLayerVideoView()
        }
        sourceStage.addSubview(source)
        sourceView = source
        source.isPaused = isPaused
        if movieURL == nil {
            movieURL = PiPMovieFactory.writeMovie()
        }
        if let movieURL {
            source.load(movieURL)
        }
        portalCard.portal.sourceView = source
        snapshotCard.portal.sourceView = source
        applyWorkaround()
        applyMode()
        setNeedsLayout()
    }

    private func applyMode() {
        portalCard.isHidden = mode == .snapshot
        snapshotCard.isHidden = mode == .portal
        setNeedsLayout()
        if mode != .portal {
            scheduleSnapshotRefresh()
        }
    }

    /// The safe-mode fallback captures the source once. On launch the video
    /// layer may not have drawn its first frame yet, so re-capture after a
    /// moment (and whenever the snapshot becomes visible again).
    private func scheduleSnapshotRefresh() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self, !self.snapshotCard.isHidden else { return }
            self.snapshotCard.refreshSnapshot()
        }
    }

    private func applyWorkaround() {
        guard sourceKind == .player, let sourceView else { return }
        if workaround {
            AVPlayerLayerSupport.enable(in: sourceView)
        } else {
            AVPlayerLayerSupport.disable(in: sourceView)
        }
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let size = bounds.size
        let sourceSize = CGSize(width: min(size.width - 40, 360), height: min(size.width - 40, 360) * 9 / 16)
        sourceStage.frame = CGRect(
            x: (size.width - sourceSize.width) / 2,
            y: size.height * 0.42,
            width: sourceSize.width,
            height: sourceSize.height
        )
        sourceView?.frame = sourceStage.bounds

        let cardSize = CGSize(width: 160, height: 118)
        let top = max(safeAreaInsets.top, 58) + 8
        switch mode {
        case .both:
            portalCard.frame = CGRect(x: (size.width - cardSize.width * 2 - 16) / 2, y: top, width: cardSize.width, height: cardSize.height)
            snapshotCard.frame = CGRect(x: portalCard.frame.maxX + 16, y: top, width: cardSize.width, height: cardSize.height)
        case .portal:
            portalCard.frame = CGRect(x: (size.width - cardSize.width) / 2, y: top, width: cardSize.width, height: cardSize.height)
        case .snapshot:
            snapshotCard.frame = CGRect(x: (size.width - cardSize.width) / 2, y: top, width: cardSize.width, height: cardSize.height)
        }

        CATransaction.commit()

        if dumpLabel != nil, !didDump, sourceView != nil {
            didDump = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                self?.dumpProbe()
            }
        }
    }

    // MARK: - Probe

    private func dumpProbe() {
        guard let window, let label = dumpLabel else { return }
        let screen = window.bounds
        var minis: [String: Any] = [:]
        if !portalCard.isHidden {
            let rect = portalCard.portalRect
            minis["portal"] = ["rect": [rect.minX, rect.minY, rect.width, rect.height], "private": true]
        }
        if !snapshotCard.isHidden {
            let rect = snapshotCard.portalRect
            minis["snapshot"] = ["rect": [rect.minX, rect.minY, rect.width, rect.height], "private": false]
        }
        let payload: [String: Any] = [
            "label": label,
            "scale": window.screen.scale,
            "screen": [screen.width, screen.height],
            "mode": mode.rawValue,
            "source": sourceKind.rawValue,
            "workaround": workaround,
            "portalAvailable": PortalView.isAvailable,
            "minis": minis,
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let url = directory.appendingPathComponent("pip_probe_\(label).json")
            try data.write(to: url)
            print("[PortalPiP] probe written to \(url.path)")
        } catch {
            print("[PortalPiP] probe failed: \(error)")
        }
    }
}

/// Small card: label + portal. The portal keeps a 320×180 bounds and is
/// scaled 0.5, so it shows the whole video instead of cropping it.
final class MiniCardView: UIView {

    let portal = PortalView()
    private let label = UILabel()

    init(title: String, usesPrivateAPIs: Bool) {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.10, alpha: 1)
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        clipsToBounds = true

        label.text = title
        label.textColor = UIColor.white.withAlphaComponent(0.75)
        label.font = .monospacedSystemFont(ofSize: 9, weight: .semibold)
        label.textAlignment = .center
        addSubview(label)

        portal.bounds = CGRect(x: 0, y: 0, width: 320, height: 180)
        portal.clipsToBounds = true
        portal.layer.cornerRadius = 12
        portal.configuration = PortalConfiguration(
            usesPrivateAPIs: usesPrivateAPIs,
            matchesPosition: false,
            matchesTransform: false,
            matchesAlpha: false
        )
        portal.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        portal.isUserInteractionEnabled = false
        addSubview(portal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        label.frame = CGRect(x: 0, y: bounds.height - 26, width: bounds.width, height: 18)
        portal.center = CGPoint(x: bounds.midX, y: bounds.width * 9 / 32 + 4)
        CATransaction.commit()
    }

    /// Forces PortalKit's fallback to re-render its static snapshot.
    func refreshSnapshot() {
        let current = portal.sourceView
        portal.sourceView = nil
        portal.sourceView = current
    }

    /// Visual rect of the mini in window coordinates, transform included.
    var portalRect: CGRect {
        portal.convert(portal.bounds, to: nil)
    }
}
