import UIKit
import PortalKit

/// Hero transition driven frame by frame.
///
/// The hero view (a `PortalView` mirroring the full-size destination image, or
/// a classic snapshot of the small source view) is laid out at the big frame
/// and moved/scaled into the small frame with a layer transform. A transform
/// keeps the portal content composited by the render server — the fine dot
/// grid of the live image stays sharp, unlike an upscaled snapshot bitmap.
final class HeroAnimator: NSObject, UIViewControllerAnimatedTransitioning {

    enum Direction {
        case push, pop
    }

    let mode: HeroMode
    let direction: Direction
    private let usesPrivateAPIs: Bool
    private let duration: TimeInterval
    private let freezeProgress: CGFloat?

    private var heroView: UIView?
    private var portal: PortalView?
    private weak var toView: UIView?
    private weak var fromView: UIView?
    private weak var fromSource: HeroTransitionSource?
    private weak var toSource: HeroTransitionSource?
    private weak var sourceHero: UIImageView?
    private weak var targetHero: UIImageView?
    private var bigFrame: CGRect = .zero
    private var smallFrame: CGRect = .zero
    private var context: UIViewControllerContextTransitioning?
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var hasFinished = false

    init(
        mode: HeroMode,
        direction: Direction,
        usesPrivateAPIs: Bool,
        duration: TimeInterval,
        freezeProgress: CGFloat?
    ) {
        self.mode = mode
        self.direction = direction
        self.usesPrivateAPIs = usesPrivateAPIs
        self.duration = duration
        self.freezeProgress = freezeProgress
    }

    func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval {
        freezeProgress == nil ? duration : 0.01
    }

    func animateTransition(using context: UIViewControllerContextTransitioning) {
        self.context = context
        let container = context.containerView
        guard let fromVC = context.viewController(forKey: .from),
              let toVC = context.viewController(forKey: .to)
        else {
            context.completeTransition(false)
            return
        }
        let fromView = context.view(forKey: .from) ?? fromVC.view!
        let toView = context.view(forKey: .to) ?? toVC.view!
        self.fromView = fromView
        self.toView = toView

        if direction == .push {
            container.addSubview(toView)
        } else {
            container.insertSubview(toView, belowSubview: fromView)
        }
        toView.frame = container.bounds
        toView.layoutIfNeeded()

        fromSource = fromVC as? HeroTransitionSource
        toSource = toVC as? HeroTransitionSource
        let fromHero = fromSource?.activeHeroImageView
        let toHero = toSource?.activeHeroImageView

        // The big frame is the full-size hero (destination on push, source on
        // pop); the small frame is the thumbnail.
        let bigHero = direction == .push ? toHero : fromHero
        let smallHero = direction == .push ? fromHero : toHero
        guard let bigHero, let smallHero else {
            finishWithoutAnimation(context: context)
            return
        }
        sourceHero = direction == .push ? smallHero : bigHero
        targetHero = bigHero

        bigFrame = bigHero.convert(bigHero.bounds, to: container)
        smallFrame = smallHero.convert(smallHero.bounds, to: container)

        let hero: UIView
        if mode == .portal {
            let portal = PortalView(
                sourceView: bigHero,
                configuration: PortalConfiguration(
                    usesPrivateAPIs: usesPrivateAPIs,
                    matchesPosition: false,
                    matchesTransform: false,
                    matchesAlpha: false
                )
            )
            portal.clipsToBounds = true
            portal.backgroundColor = .clear
            portal.layer.cornerCurve = .continuous
            self.portal = portal
            hero = portal
        } else {
            // Classic hero: freeze the source view into a bitmap. The snapshot
            // must be taken from the current screen (true defers until after
            // the next update, by which time the source is already hidden).
            hero = sourceHero?.snapshotView(afterScreenUpdates: false) ?? UIView()
        }
        hero.frame = bigFrame
        hero.isUserInteractionEnabled = false
        heroView = hero
        container.addSubview(hero)

        // Hide the real content while the hero view stands in for it. The
        // screen chrome is faded instead of the whole view, so the portal
        // source never sits under an alpha-0 ancestor.
        bigHero.alpha = 0
        smallHero.alpha = direction == .push ? 0 : 1
        if direction == .push {
            toSource?.setHeroChromeAlpha(0)
        } else {
            fromSource?.setHeroChromeAlpha(1)
        }

        if let freezeProgress {
            apply(progress: freezeProgress)
            // Deliberately not completing: the demo holds the mid-transition
            // frame for a deterministic screenshot.
        } else {
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            displayLink = link
            startTime = CACurrentMediaTime()
            apply(progress: 0)
        }
    }

    @objc private func tick() {
        guard displayLink != nil else { return }
        let elapsed = CACurrentMediaTime() - startTime
        let progress = min(max(elapsed / duration, 0), 1)
        apply(progress: CGFloat(progress))
        if progress >= 1 {
            finish()
        }
    }

    private func apply(progress: CGFloat) {
        let t = progress * progress * (3 - 2 * progress)
        let scale: CGFloat
        let delta: CGPoint
        switch direction {
        case .push:
            scale = lerp(smallFrame.width / bigFrame.width, 1, t)
            delta = CGPoint(
                x: lerp(smallFrame.midX - bigFrame.midX, 0, t),
                y: lerp(smallFrame.midY - bigFrame.midY, 0, t)
            )
        case .pop:
            scale = lerp(1, smallFrame.width / bigFrame.width, t)
            delta = CGPoint(
                x: lerp(0, smallFrame.midX - bigFrame.midX, t),
                y: lerp(0, smallFrame.midY - bigFrame.midY, t)
            )
        }

        heroView?.transform = CGAffineTransform(translationX: delta.x, y: delta.y)
            .scaledBy(x: scale, y: scale)
        // Keep the visual corner radius constant while the view scales.
        heroView?.layer.cornerRadius = lerp(16, 22, t) / max(scale, 0.001)

        if direction == .push {
            toSource?.setHeroChromeAlpha(t)
        } else {
            fromSource?.setHeroChromeAlpha(1 - t)
        }
    }

    private func finish() {
        guard !hasFinished else { return }
        hasFinished = true
        displayLink?.invalidate()
        displayLink = nil
        heroView?.removeFromSuperview()
        sourceHero?.alpha = 1
        targetHero?.alpha = 1
        fromSource?.setHeroChromeAlpha(1)
        toSource?.setHeroChromeAlpha(1)
        context?.completeTransition(true)
    }

    private func finishWithoutAnimation(context: UIViewControllerContextTransitioning) {
        fromSource?.setHeroChromeAlpha(1)
        toSource?.setHeroChromeAlpha(1)
        context.completeTransition(true)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }
}
