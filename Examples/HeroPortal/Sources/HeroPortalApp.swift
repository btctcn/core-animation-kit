import SwiftUI
import PortalKit

@main
struct HeroPortalApp: App {
    var body: some Scene {
        WindowGroup {
            HeroPortalRootView()
        }
    }
}

struct HeroPortalRootView: View {

    private let options: HeroLaunchOptions
    @State private var mode: HeroMode

    init() {
        let options = HeroLaunchOptions()
        self.options = options
        _mode = State(initialValue: options.mode)
    }

    var body: some View {
        ZStack(alignment: .top) {
            HeroNavigationHost(mode: mode, options: options)
                .ignoresSafeArea()

            if options.chrome {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Hero transition").font(.footnote.weight(.semibold))
                        Spacer()
                        Picker("Mode", selection: $mode) {
                            Text("Portal").tag(HeroMode.portal)
                            Text("Snapshot").tag(HeroMode.snapshot)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 180)
                    }
                    Text(statusLine)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 12)
                .padding(.top, 10)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var statusLine: String {
        let portal = PortalView.isAvailable ? "_UIPortalView ✓" : "_UIPortalView ✗"
        let modeName = mode == .portal ? "live portal" : "snapshot hero"
        return "\(portal)   \(modeName)   duration \(String(format: "%.2f", options.duration))s"
    }
}

struct HeroNavigationHost: UIViewControllerRepresentable {

    var mode: HeroMode
    let options: HeroLaunchOptions

    @MainActor
    final class Coordinator: NSObject, UINavigationControllerDelegate {

        var mode: HeroMode
        let options: HeroLaunchOptions
        private var freezeArmed: Bool
        var retainedAnimator: HeroAnimator?

        init(mode: HeroMode, options: HeroLaunchOptions) {
            self.mode = mode
            self.options = options
            self.freezeArmed = options.freezeProgress != nil
        }

        func navigationController(
            _ navigationController: UINavigationController,
            animationControllerFor operation: UINavigationController.Operation,
            from fromVC: UIViewController,
            to toVC: UIViewController
        ) -> UIViewControllerAnimatedTransitioning? {
            let direction: HeroAnimator.Direction = operation == .push ? .push : .pop
            let freeze = freezeArmed ? options.freezeProgress : nil
            freezeArmed = false
            let animator = HeroAnimator(
                mode: mode,
                direction: direction,
                usesPrivateAPIs: !options.safeMode,
                duration: options.duration,
                freezeProgress: freeze
            )
            // Kept alive when a frozen demo frame never completes the context.
            retainedAnimator = animator
            return animator
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(mode: mode, options: options)
    }

    func makeUIViewController(context: Context) -> UINavigationController {
        let navigation = UINavigationController(
            rootViewController: GalleryViewController(options: options)
        )
        navigation.setNavigationBarHidden(true, animated: false)
        navigation.delegate = context.coordinator
        return navigation
    }

    func updateUIViewController(_ navigation: UINavigationController, context: Context) {
        context.coordinator.mode = mode
    }
}
