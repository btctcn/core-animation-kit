import SwiftUI
import UIKit
import GlassKit
import PortalKit
import CAFilterKit
import MeshKit

struct ContentView: View {

    @State private var cornerRadius = LaunchOptions.double("corner", default: 28)
    @State private var edgeWidth = LaunchOptions.double("W", default: 19)
    @State private var edgeHeight = LaunchOptions.double("H", default: 22)
    @State private var thickness = LaunchOptions.double("T", default: 49)
    @State private var falloffPower = LaunchOptions.double("p", default: 2.7)
    @State private var ior = LaunchOptions.double("ior", default: 1.5)
    @State private var blurRadius = LaunchOptions.double("blur", default: 12)

    @State private var refraction = LaunchOptions.bool("refraction", default: true)
    @State private var aberration = LaunchOptions.bool("aberration", default: true)
    @State private var rim = LaunchOptions.bool("rim", default: true)
    @State private var tint = LaunchOptions.bool("tint", default: true)
    @State private var safeMode = LaunchOptions.bool("safe", default: false)
    @State private var paused = LaunchOptions.bool("pause", default: false)
    @State private var showNative = LaunchOptions.bool("native", default: false)
    @State private var hideGlass = LaunchOptions.bool("hideglass", default: false)
    @State private var chrome = LaunchOptions.bool("chrome", default: true)

    private var style: GlassStyle {
        GlassStyle(
            cornerRadius: CGFloat(cornerRadius),
            thickness: CGFloat(thickness),
            edgeWidth: CGFloat(edgeWidth),
            edgeHeight: CGFloat(edgeHeight),
            falloffPower: CGFloat(falloffPower),
            ior: CGFloat(ior),
            blurRadius: CGFloat(blurRadius),
            refraction: refraction,
            tint: tint ? .regular : .none,
            chromaticAberration: aberration,
            rimHighlight: rim,
            usesPrivateAPIs: !safeMode
        )
    }

    var body: some View {
        VStack(spacing: 10) {
            GlassStageRepresentable(
                style: style,
                isPaused: paused,
                showNative: showNative,
                hideGlass: hideGlass
            )
            .frame(height: 430)
            .clipShape(RoundedRectangle(cornerRadius: 18))

            if chrome {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Group {
                            slider("Corner radius", $cornerRadius, 0...60)
                            slider("Edge width W", $edgeWidth, 4...60)
                            slider("Edge height H", $edgeHeight, 0...60)
                            slider("Thickness T₀", $thickness, 0...120)
                            slider("Falloff p", $falloffPower, 1...6)
                            slider("IOR n₂", $ior, 1...2.5)
                            slider("Blur", $blurRadius, 0...30)
                        }

                        Toggle("Refraction (mesh)", isOn: $refraction)
                        Toggle("Chromatic aberration", isOn: $aberration)
                        Toggle("Rim highlight", isOn: $rim)
                        Toggle("Regular tint", isOn: $tint)
                        Toggle("Safe mode — no private API", isOn: $safeMode)
                        Toggle("Freeze animations", isOn: $paused)
                        Toggle("Hide glass — show raw backdrop", isOn: $hideGlass)
                        if #available(iOS 26.0, *) {
                            Toggle("Native UIGlassEffect side-by-side", isOn: $showNative)
                        }

                        Text(statusLine)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.06).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func slider(
        _ title: String,
        _ value: Binding<Double>,
        _ range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title): \(String(format: "%.2f", value.wrappedValue))")
                .font(.caption.monospaced())
            Slider(value: value, in: range)
        }
    }

    private var statusLine: String {
        let portal = PortalView.isAvailable ? "portal ✓" : "portal ✗"
        let mesh = MeshTransform.isAvailable ? "mesh ✓" : "mesh ✗"
        let filter = LayerFilter.isAvailable ? "CAFilter ✓" : "CAFilter ✗"
        let blur = BackdropBlur.isAvailable ? "backdrop ✓" : "backdrop ✗"
        let native: String
        if #available(iOS 26.0, *) {
            native = "UIGlassEffect ✓"
        } else {
            native = "UIGlassEffect ✗"
        }
        return "\(portal)  \(mesh)  \(filter)  \(blur)  \(native)"
    }
}

struct GlassStageRepresentable: UIViewRepresentable {
    var style: GlassStyle
    var isPaused: Bool
    var showNative: Bool
    var hideGlass: Bool

    func makeUIView(context: Context) -> GlassStageView {
        let view = GlassStageView()
        view.style = style
        view.isPaused = isPaused
        view.showNative = showNative
        view.hideGlass = hideGlass
        return view
    }

    func updateUIView(_ uiView: GlassStageView, context: Context) {
        uiView.style = style
        uiView.isPaused = isPaused
        uiView.showNative = showNative
        uiView.hideGlass = hideGlass
    }
}
