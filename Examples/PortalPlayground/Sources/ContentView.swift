import SwiftUI
import PortalKit
import CAFilterKit

struct ContentView: View {

    @State private var mode: DemoStageView.Mode = .hole
    @State private var safeMode = false
    @State private var paused = false
    @State private var pan: Double = 0
    @State private var workaround = true
    @State private var filtersOn = true

    /// Launch arguments for scripted screenshots, e.g.
    /// `simctl launch … com.coreanimationkit.PortalPlayground -mode hole -pause 1 -safe 1`.
    init() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "mode"),
           let parsed = DemoStageView.Mode(rawValue: raw) {
            _mode = State(initialValue: parsed)
        }
        if defaults.object(forKey: "safe") != nil { _safeMode = State(initialValue: defaults.bool(forKey: "safe")) }
        if defaults.object(forKey: "pause") != nil { _paused = State(initialValue: defaults.bool(forKey: "pause")) }
        if defaults.object(forKey: "pan") != nil { _pan = State(initialValue: defaults.double(forKey: "pan")) }
        if defaults.object(forKey: "workaround") != nil { _workaround = State(initialValue: defaults.bool(forKey: "workaround")) }
        if defaults.object(forKey: "filters") != nil { _filtersOn = State(initialValue: defaults.bool(forKey: "filters")) }
    }

    private var configuration: PortalConfiguration {
        PortalConfiguration(usesPrivateAPIs: !safeMode)
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Mode", selection: $mode) {
                ForEach(DemoStageView.Mode.allCases, id: \.self) { item in
                    Text(item.rawValue.capitalized).tag(item)
                }
            }
            .pickerStyle(.segmented)

            DemoStageRepresentable(
                mode: mode,
                configuration: configuration,
                isPaused: paused,
                pan: pan,
                videoWorkaround: workaround,
                filtersEnabled: filtersOn
            )
            .frame(height: 380)
            .clipShape(RoundedRectangle(cornerRadius: 20))

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Safe mode — snapshot, no private API", isOn: $safeMode)
                    Toggle("Freeze animations", isOn: $paused)
                    if mode == .pip {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Visible area: \(String(format: "%.2f", pan))")
                                .font(.caption.monospaced())
                            Slider(value: $pan, in: 0...1)
                        }
                    }
                    if mode == .video {
                        Toggle("AVPlayerLayer workaround", isOn: $workaround)
                    }
                    if mode == .filters {
                        Toggle("CAFilterKit filters", isOn: $filtersOn)
                    }
                    Text(statusLine)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
            }
        }
        .padding(16)
        .background(Color(white: 0.08).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var statusLine: String {
        let portal = PortalView.isAvailable ? "_UIPortalView ✓" : "_UIPortalView ✗"
        let filter = LayerFilter.isAvailable ? "CAFilter ✓" : "CAFilter ✗"
        return "\(portal)   \(filter)"
    }
}

struct DemoStageRepresentable: UIViewRepresentable {
    var mode: DemoStageView.Mode
    var configuration: PortalConfiguration
    var isPaused: Bool
    var pan: Double
    var videoWorkaround: Bool
    var filtersEnabled: Bool

    func makeUIView(context: Context) -> DemoStageView {
        let view = DemoStageView()
        view.mode = mode
        view.configuration = configuration
        view.isPaused = isPaused
        view.pan = CGFloat(pan)
        view.videoWorkaround = videoWorkaround
        view.filtersEnabled = filtersEnabled
        return view
    }

    func updateUIView(_ uiView: DemoStageView, context: Context) {
        uiView.mode = mode
        uiView.configuration = configuration
        uiView.isPaused = isPaused
        uiView.pan = CGFloat(pan)
        uiView.videoWorkaround = videoWorkaround
        uiView.filtersEnabled = filtersEnabled
    }
}
