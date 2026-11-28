#if canImport(UIKit)
import UIKit
import QuartzCore

/// Static stand-in used when private APIs are off or unavailable.
///
/// The source is rendered once into an image, so the overlay is not live —
/// that is the documented trade-off of the App Store–safe mode. Capture is
/// deferred until the source is actually in a window with a non-zero size;
/// capturing during the first (zero-sized) layout would yield a blank result.
///
/// A visible source takes a view snapshot; a hidden one (a portal source is
/// often kept at `alpha = 0`, its content meant to be seen only through
/// portals) is drawn with `CALayer.render(in:)`, because a view snapshot of an
/// invisible view comes out blank. `render(in:)` draws the layer tree
/// regardless of the layer's opacity, synchronously.
@MainActor
final class SnapshotOverlay: UIView {

    private var snapshot: UIView?
    private weak var source: UIView?
    private var matchesPosition = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(source: UIView, matchesPosition: Bool) {
        self.source = source
        self.matchesPosition = matchesPosition
        snapshot?.removeFromSuperview()
        snapshot = nil
        captureIfPossible()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if snapshot == nil {
            captureIfPossible()
        }
        layoutSnapshot()
    }

    private func captureIfPossible() {
        guard snapshot == nil,
              let source,
              bounds.width > 0, bounds.height > 0,
              source.bounds.width > 0, source.bounds.height > 0,
              source.window != nil
        else { return }

        // A visible source can be snapshotted directly, which also preserves
        // contents that `render(in:)` cannot draw (e.g. AVPlayerLayer video).
        // A hidden source is drawn layer-by-layer instead: its own opacity must
        // not hide the content, and a view snapshot of an alpha-0 view is blank.
        if source.alpha > 0.01, let viewSnapshot = source.snapshotView(afterScreenUpdates: false) {
            snapshot = viewSnapshot
            addSubview(viewSnapshot)
            layoutSnapshot()
            return
        }

        // There is no window to render from until the source is in a window;
        // `layoutSubviews` retries. The drawn image ignores the source's own
        // opacity, so a hidden (alpha 0) source still yields its content.
        let savedOpacity = source.layer.opacity
        source.layer.opacity = 1
        let image = UIGraphicsImageRenderer(bounds: source.bounds).image { context in
            source.layer.render(in: context.cgContext)
        }
        source.layer.opacity = savedOpacity

        let captured = UIImageView(image: image)
        captured.contentMode = .scaleToFill
        snapshot = captured
        addSubview(captured)
        layoutSnapshot()
    }

    private func layoutSnapshot() {
        guard let snapshot, let source else { return }
        withoutAnimations {
            if matchesPosition, source.window != nil, window != nil {
                // Align with the region the source occupies in window
                // coordinates, reproducing the portal's "hole in the wall".
                snapshot.frame = convert(source.bounds, from: source)
            } else {
                snapshot.frame = CGRect(origin: .zero, size: source.bounds.size)
            }
        }
    }

    private func withoutAnimations(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}
#endif
