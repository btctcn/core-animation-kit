import SwiftUI
import PortalKit

@main
struct PortalPiPApp: App {
    var body: some Scene {
        WindowGroup {
            PiPRootView()
        }
    }
}

struct PiPRootView: View {

    private let options: PiPLaunchOptions
    @State private var mode: PiPMode
    @State private var source: PiPSourceKind
    @State private var workaround: Bool
    @State private var paused = false

    init() {
        let options = PiPLaunchOptions()
        self.options = options
        _mode = State(initialValue: options.mode)
        _source = State(initialValue: options.source)
        _workaround = State(initialValue: options.workaround)
    }

    var body: some View {
        ZStack(alignment: .top) {
            PiPStageRepresentable(
                mode: mode,
                source: source,
                workaround: workaround,
                isPaused: paused,
                dumpLabel: options.dumpLabel
            )
            .ignoresSafeArea()

            if options.chrome {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Picker("Mode", selection: $mode) {
                            Text("Both").tag(PiPMode.both)
                            Text("Portal").tag(PiPMode.portal)
                            Text("Snapshot").tag(PiPMode.snapshot)
                        }
                        .pickerStyle(.segmented)
                    }
                    HStack(spacing: 8) {
                        Picker("Source", selection: $source) {
                            Text("Plain view").tag(PiPSourceKind.frames)
                            Text("AVPlayerLayer").tag(PiPSourceKind.player)
                        }
                        .pickerStyle(.segmented)
                        Toggle("Dirty", isOn: $workaround)
                            .labelsHidden()
                        Toggle("Pause", isOn: $paused)
                            .labelsHidden()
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
        let dirty = source == .player ? (workaround ? "dirty-marker on" : "dirty-marker off") : "no marker needed"
        return "\(portal)   \(dirty)"
    }
}

struct PiPStageRepresentable: UIViewRepresentable {

    var mode: PiPMode
    var source: PiPSourceKind
    var workaround: Bool
    var isPaused: Bool
    var dumpLabel: String?

    func makeUIView(context: Context) -> PiPStageView {
        let stage = PiPStageView()
        stage.mode = mode
        stage.sourceKind = source
        stage.workaround = workaround
        stage.isPaused = isPaused
        stage.dumpLabel = dumpLabel
        stage.start()
        return stage
    }

    func updateUIView(_ stage: PiPStageView, context: Context) {
        stage.mode = mode
        stage.sourceKind = source
        stage.workaround = workaround
        stage.isPaused = isPaused
    }
}
