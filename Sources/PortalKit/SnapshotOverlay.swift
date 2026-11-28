#if canImport(UIKit)
import UIKit
import QuartzCore

/// Static stand-in used when private APIs are off or unavailable.
///
/// `snapshotView(afterScreenUpdates:)` returns a still copy, so the overlay is
/// not live — that is the documented trade-off of the App Store–safe mode.
/// Capture is deferred until the source is actually in a window with a
/// non-zero size; capturing during the first (zero-sized) layout would yield a
/// blank snapshot.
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

    func update(source: UIView, matchesPosition: Bool, in container: UIView) {
        self.source = source
        self.matchesPosition = matchesPosition
        snapshot?.removeFromSuperview()
        snapshot = nil
        captureIfPossible(in: container)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if snapshot == nil, let container = superview {
            captureIfPossible(in: container)
        }
        layoutSnapshot()
    }

    private func captureIfPossible(in container: UIView) {
        guard snapshot == nil,
              let source,
              bounds.width > 0, bounds.height > 0,
              source.bounds.width > 0, source.bounds.height > 0,
              source.window != nil
        else { return }

        // A detached source has to be in a hierarchy to render; it is normally
        // kept at alpha 0, so raise it just for the capture and restore it.
        let hadSuperview = source.superview != nil
        let savedAlpha = source.alpha
        withoutAnimations {
            source.alpha = 1
            if !hadSuperview {
                container.insertSubview(source, at: 0)
            }
        }
        container.layoutIfNeeded()

        let captured = source.snapshotView(afterScreenUpdates: true)
        withoutAnimations { source.alpha = savedAlpha }

        guard let captured else { return }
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
