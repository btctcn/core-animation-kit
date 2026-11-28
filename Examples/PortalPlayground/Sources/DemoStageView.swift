import UIKit
import PortalKit

/// Hosts one demo mode at a time. Portals are rebuilt when the mode or the
/// configuration changes; pause freezes the whole subtree's animations.
final class DemoStageView: UIView {

    enum Mode: String, CaseIterable {
        case hole, pip, mirror, video, filters
    }

    var mode: Mode = .hole {
        didSet { guard mode != oldValue else { return }; rebuild() }
    }

    var configuration = PortalConfiguration() {
        didSet { guard configuration != oldValue else { return }; rebuild() }
    }

    var isPaused = false {
        didSet { guard isPaused != oldValue else { return }; applyPause() }
    }

    var pan: CGFloat = 0 {
        didSet { pipSource?.contentOffset = CGPoint(x: pan * 120, y: pan * 80) }
    }

    var videoWorkaround = true {
        didSet { guard videoWorkaround != oldValue else { return }; applyWorkaround() }
    }

    var filtersEnabled = true {
        didSet { filtersView?.filtersEnabled = filtersEnabled }
    }

    private let container = UIView()
    private var wall: DemoSourceView?
    private var pipSource: DemoSourceView?
    private var mirrorSource: DemoSourceView?
    private var videoSource: VideoSourceView?
    private var filtersView: FilterDemoView?
    private var portals: [PortalView] = []
    private var videoURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        addSubview(container)
        container.clipsToBounds = true
        rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        container.frame = bounds
        layoutCurrentMode()
        CATransaction.commit()
        applyPause()
    }

    // MARK: - Building

    private func rebuild() {
        portals.forEach { $0.removeFromSuperview() }
        portals.removeAll()
        container.subviews.forEach { $0.removeFromSuperview() }
        wall = nil
        pipSource = nil
        mirrorSource = nil
        videoSource = nil
        filtersView = nil

        switch mode {
        case .hole: buildHole()
        case .pip: buildPiP()
        case .mirror: buildMirror()
        case .video: buildVideo()
        case .filters: buildFilters()
        }

        applyPause()
        applyWorkaround()
        setNeedsLayout()
    }

    private func portalConfiguration(
        matchesPosition: Bool,
        matchesTransform: Bool = false,
        matchesAlpha: Bool = false
    ) -> PortalConfiguration {
        var config = configuration
        config.matchesPosition = matchesPosition
        config.matchesTransform = matchesTransform
        config.matchesAlpha = matchesAlpha
        return config
    }

    private func style(_ portal: PortalView, radius: CGFloat) {
        portal.layer.cornerRadius = radius
        portal.clipsToBounds = true
        portal.layer.borderWidth = 2
        portal.layer.borderColor = UIColor.white.withAlphaComponent(0.75).cgColor
    }

    private func buildHole() {
        let wall = DemoSourceView()
        wall.isPaused = isPaused
        container.addSubview(wall)
        self.wall = wall

        for _ in 0..<3 {
            let portal = PortalView(
                sourceView: wall,
                configuration: portalConfiguration(matchesPosition: true)
            )
            style(portal, radius: 24)
            container.addSubview(portal)
            portals.append(portal)
        }
    }

    private func buildPiP() {
        let source = DemoSourceView()
        source.isPaused = isPaused
        source.contentOffset = CGPoint(x: pan * 120, y: pan * 80)
        pipSource = source

        let portal = PortalView(
            sourceView: source,
            configuration: portalConfiguration(matchesPosition: false)
        )
        style(portal, radius: 22)
        container.addSubview(portal)
        portals = [portal]
    }

    private func buildMirror() {
        let source = DemoSourceView()
        source.isPaused = isPaused
        mirrorSource = source

        let portal = PortalView(
            sourceView: source,
            // matchesAlpha stays off: a detached source is attached at alpha 0,
            // and mirroring that alpha would make the portal invisible.
            configuration: portalConfiguration(
                matchesPosition: false,
                matchesTransform: true,
                matchesAlpha: false
            )
        )
        style(portal, radius: 22)
        container.addSubview(portal)
        portals = [portal]

        let rotate = CABasicAnimation(keyPath: "transform.rotation.z")
        rotate.fromValue = -0.4
        rotate.toValue = 0.4
        rotate.duration = 2.6
        rotate.autoreverses = true
        rotate.repeatCount = .infinity
        source.layer.add(rotate, forKey: "mirror.rotation")

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.65
        scale.toValue = 1.0
        scale.duration = 1.8
        scale.autoreverses = true
        scale.repeatCount = .infinity
        source.layer.add(scale, forKey: "mirror.scale")
    }

    private func buildVideo() {
        let video = VideoSourceView()
        video.isPaused = isPaused
        videoSource = video

        let portal = PortalView(
            sourceView: video,
            configuration: portalConfiguration(matchesPosition: false)
        )
        style(portal, radius: 18)
        container.addSubview(portal)
        portals = [portal]

        if videoURL == nil {
            videoURL = PlayerVideoFactory.writeMovie()
        }
        if let videoURL {
            video.load(videoURL)
        }
    }

    private func buildFilters() {
        let view = FilterDemoView()
        view.filtersEnabled = filtersEnabled
        filtersView = view
        container.addSubview(view)
    }

    // MARK: - Layout

    private func layoutCurrentMode() {
        let size = container.bounds.size
        guard size.width > 0, size.height > 0 else { return }

        switch mode {
        case .hole:
            wall?.frame = container.bounds
            let bubble = CGSize(width: min(150, size.width * 0.42), height: 84)
            let anchors: [(CGFloat, CGFloat)] = [(0.30, 0.30), (0.68, 0.54), (0.42, 0.78)]
            for (index, portal) in portals.enumerated() where index < anchors.count {
                portal.frame = CGRect(
                    x: size.width * anchors[index].0 - bubble.width / 2,
                    y: size.height * anchors[index].1 - bubble.height / 2,
                    width: bubble.width,
                    height: bubble.height
                )
            }

        case .pip:
            let portalSize = CGSize(width: 180, height: 130)
            portals.first?.frame = CGRect(
                x: (size.width - portalSize.width) / 2,
                y: (size.height - portalSize.height) / 2,
                width: portalSize.width,
                height: portalSize.height
            )
            pipSource?.frame = CGRect(
                origin: .zero,
                size: CGSize(width: portalSize.width * 1.6, height: portalSize.height * 1.6)
            )

        case .mirror:
            let portalSize = CGSize(width: size.width * 0.72, height: size.height * 0.6)
            portals.first?.frame = CGRect(
                x: (size.width - portalSize.width) / 2,
                y: (size.height - portalSize.height) / 2,
                width: portalSize.width,
                height: portalSize.height
            )
            mirrorSource?.frame = CGRect(origin: .zero, size: portalSize)

        case .video:
            let width = size.width - 32
            let portalSize = CGSize(width: width, height: width * 9 / 16)
            portals.first?.frame = CGRect(
                x: (size.width - portalSize.width) / 2,
                y: (size.height - portalSize.height) / 2,
                width: portalSize.width,
                height: portalSize.height
            )
            videoSource?.frame = CGRect(origin: .zero, size: portalSize)

        case .filters:
            filtersView?.frame = container.bounds.insetBy(dx: 10, dy: 10)
        }
    }

    private func applyPause() {
        wall?.isPaused = isPaused
        pipSource?.isPaused = isPaused
        mirrorSource?.isPaused = isPaused
        videoSource?.isPaused = isPaused
    }

    private func applyWorkaround() {
        guard mode == .video, let videoSource else { return }
        if videoWorkaround {
            AVPlayerLayerSupport.enable(in: videoSource)
        } else {
            AVPlayerLayerSupport.disable(in: videoSource)
        }
    }
}
