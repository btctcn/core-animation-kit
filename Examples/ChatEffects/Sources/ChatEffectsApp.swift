import SwiftUI
import PortalKit

@main
struct ChatEffectsApp: App {
    var body: some Scene {
        WindowGroup {
            ChatEffectsRootView()
        }
    }
}

struct ChatEffectsRootView: View {

    private let options: LaunchOptions
    @State private var safeMode: Bool
    @State private var scroll: Double

    init() {
        let options = LaunchOptions()
        self.options = options
        _safeMode = State(initialValue: options.safeMode)
        _scroll = State(initialValue: Double(options.scrollOffset))
    }

    var body: some View {
        ZStack(alignment: .top) {
            ChatScreenRepresentable(
                safeMode: safeMode,
                scrollOffset: scroll,
                options: options
            )
            .ignoresSafeArea()

            if options.chrome {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Bubble gradient").font(.footnote.weight(.semibold))
                        Spacer()
                        Toggle("Safe snapshot", isOn: $safeMode)
                            .labelsHidden()
                    }
                    HStack(spacing: 8) {
                        Text("Scroll").font(.caption.monospaced())
                        Slider(value: $scroll, in: 0...1600)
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
        let mode = safeMode ? "safe snapshot" : "live portal"
        return "\(portal)   \(mode)"
    }
}

struct ChatScreenRepresentable: UIViewControllerRepresentable {

    var safeMode: Bool
    var scrollOffset: Double
    let options: LaunchOptions

    @MainActor
    final class Coordinator {
        var lastAppliedScroll: Double
        init(_ value: Double) { lastAppliedScroll = value }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(scrollOffset)
    }

    func makeUIViewController(context: Context) -> ChatViewController {
        ChatViewController(options: options)
    }

    func updateUIViewController(_ controller: ChatViewController, context: Context) {
        controller.usesPrivateAPIs = !safeMode
        if scrollOffset != context.coordinator.lastAppliedScroll {
            context.coordinator.lastAppliedScroll = scrollOffset
            controller.scroll(to: scrollOffset)
        }
    }
}
