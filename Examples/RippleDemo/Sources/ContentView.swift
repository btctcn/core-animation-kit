import SwiftUI

struct ContentView: View {

    @State private var safeMode = LaunchOptions.bool("safe", default: false)
    @State private var paused = LaunchOptions.bool("paused", default: false)
    @State private var micEnabled = LaunchOptions.bool("mic", default: false)
    @State private var chrome = LaunchOptions.bool("chrome", default: true)
    @State private var refraction = LaunchOptions.double("k", default: 60)
    @State private var lightGain = LaunchOptions.double("light", default: 6)
    @State private var dropToken = 0
    @State private var stats = RippleStats()

    var body: some View {
        ZStack(alignment: .bottom) {
            RippleStageView(
                safeMode: safeMode,
                paused: paused,
                micEnabled: micEnabled,
                refraction: refraction,
                lightGain: lightGain,
                dropToken: dropToken,
                onStats: { stats = $0 }
            )
            .ignoresSafeArea()

            if chrome {
                controls.padding(12)
            }
        }
        .background(Color(white: 0.04).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(status)
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    dropToken += 1
                } label: {
                    Label("Drop", systemImage: "drop.fill")
                }
                .buttonStyle(.borderedProminent)

                Toggle(isOn: $paused) {
                    Text("Pause").font(.caption)
                }
                .fixedSize()

                Toggle(isOn: $micEnabled) {
                    Text("Mic").font(.caption)
                }
                .fixedSize()

                Spacer()
            }

            Toggle("Safe mode — no private API", isOn: $safeMode)
            slider("Refraction k", $refraction, 0...160)
            slider("Light gain", $lightGain, 0...18)
        }
        .font(.footnote)
        .padding(12)
        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 16))
    }

    private func slider(
        _ title: String,
        _ value: Binding<Double>,
        _ range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title): \(String(format: "%.0f", value.wrappedValue))")
                .font(.caption.monospaced())
            Slider(value: value, in: range)
        }
    }

    private var status: String {
        let portal = stats.portalAvailable ? "portal ✓" : "portal ✗"
        let mesh = stats.meshAvailable ? "mesh ✓" : "mesh ✗"
        let perf = String(
            format: "fps %.0f · step %.2f ms · mesh %.2f ms · %d v",
            stats.fps,
            stats.stepMs,
            stats.meshMs,
            stats.vertices
        )
        return "\(perf)\n\(portal)  \(mesh)  mic \(stats.mic)"
    }
}

struct RippleStageView: UIViewRepresentable {

    var safeMode: Bool
    var paused: Bool
    var micEnabled: Bool
    var refraction: Double
    var lightGain: Double
    var dropToken: Int
    var onStats: (RippleStats) -> Void

    final class Coordinator {
        var lastDropToken = 0
        var lastMic = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> RippleView {
        let view = RippleView()
        view.onStats = onStats
        view.safeMode = safeMode
        view.isPaused = paused
        view.refractionStrength = CGFloat(refraction)
        view.lightGain = CGFloat(lightGain)
        view.setMic(enabled: micEnabled)
        context.coordinator.lastDropToken = dropToken
        context.coordinator.lastMic = micEnabled
        return view
    }

    func updateUIView(_ uiView: RippleView, context: Context) {
        uiView.onStats = onStats
        uiView.safeMode = safeMode
        uiView.isPaused = paused
        uiView.refractionStrength = CGFloat(refraction)
        uiView.lightGain = CGFloat(lightGain)

        if context.coordinator.lastMic != micEnabled {
            context.coordinator.lastMic = micEnabled
            uiView.setMic(enabled: micEnabled)
        }
        if context.coordinator.lastDropToken != dropToken {
            context.coordinator.lastDropToken = dropToken
            uiView.impulse()
        }
    }
}
