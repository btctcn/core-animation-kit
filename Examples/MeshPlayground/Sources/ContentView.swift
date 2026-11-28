import SwiftUI
import MeshKit

struct ContentView: View {

    @State private var deformer: MeshStageView.DeformerKind = .bulge
    @State private var contentMode = false
    @State private var safeMode = false
    @State private var animate = false
    @State private var radius: Double = 0.5
    @State private var amount: Double = 0.45
    @State private var subdivision: Int = 1
    @State private var solid = false
    @State private var rows: Int = 16
    @State private var showChrome = true

    /// Launch arguments for scripted screenshots, e.g.
    /// `simctl launch … -deformer fisheye -safe 0 -animate 0 -radius 0.6 -amount 0.5`.
    init() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "deformer"),
           let parsed = MeshStageView.DeformerKind(rawValue: raw) {
            _deformer = State(initialValue: parsed)
        }
        if defaults.object(forKey: "content") != nil { _contentMode = State(initialValue: defaults.bool(forKey: "content")) }
        if defaults.object(forKey: "safe") != nil { _safeMode = State(initialValue: defaults.bool(forKey: "safe")) }
        if defaults.object(forKey: "animate") != nil { _animate = State(initialValue: defaults.bool(forKey: "animate")) }
        if defaults.object(forKey: "radius") != nil { _radius = State(initialValue: defaults.double(forKey: "radius")) }
        if defaults.object(forKey: "amount") != nil { _amount = State(initialValue: defaults.double(forKey: "amount")) }
        if defaults.object(forKey: "subdivision") != nil { _subdivision = State(initialValue: defaults.integer(forKey: "subdivision")) }
        if defaults.object(forKey: "solid") != nil { _solid = State(initialValue: defaults.bool(forKey: "solid")) }
        if defaults.object(forKey: "rows") != nil { _rows = State(initialValue: defaults.integer(forKey: "rows")) }
        if defaults.object(forKey: "chrome") != nil { _showChrome = State(initialValue: defaults.bool(forKey: "chrome")) }
    }

    private var subdivisions: [Int] { [-1, 0, 1, 2] }

    var body: some View {
        VStack(spacing: 12) {
            if showChrome {
                Picker("Deformer", selection: $deformer) {
                    ForEach(MeshStageView.DeformerKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
            }

            MeshStageRepresentable(
                deformer: deformer,
                contentMode: contentMode,
                usesPrivateAPIs: !safeMode,
                isAnimating: animate,
                radius: CGFloat(radius),
                amount: CGFloat(amount),
                subdivision: subdivision,
                rows: rows,
                drawsSolid: solid
            )
            .frame(maxWidth: .infinity, maxHeight: showChrome ? 360 : .infinity)
            .clipShape(RoundedRectangle(cornerRadius: showChrome ? 22 : 0))
            .overlay(
                RoundedRectangle(cornerRadius: showChrome ? 22 : 0)
                    .stroke(Color.white.opacity(showChrome ? 0.2 : 0), lineWidth: 1)
            )

            if showChrome {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("From-mode — deform content inside a fixed outline", isOn: $contentMode)
                        Toggle("Safe mode — no private API, flat layer", isOn: $safeMode)
                        Toggle("Pulsing bulge animation", isOn: $animate)

                        labeledSlider("Radius / length", value: $radius, range: 0.1...0.9)
                        labeledSlider("Amount / frequency", value: $amount, range: -0.8...0.8)

                        HStack {
                            Text("Subdivision")
                            Spacer()
                            Picker("Subdivision", selection: $subdivision) {
                                ForEach(subdivisions, id: \.self) { steps in
                                    Text(steps < 0 ? "Auto" : "\(steps)").tag(steps)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }

                        Text(statusLine)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
            }
        }
        .padding(16)
        .background(Color(white: 0.06).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func labeledSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title): \(String(format: "%.2f", value.wrappedValue))")
                .font(.caption.monospaced())
            Slider(value: value, in: range)
        }
    }

    private var statusLine: String {
        let availability = MeshTransform.isAvailable ? "CAMeshTransform ✓" : "CAMeshTransform ✗"
        let state = safeMode ? "safe (flat)" : "live mesh"
        let mode = contentMode ? "from" : "to"
        return "\(availability)   \(state)   mode=\(mode)   subdiv=\(subdivision)"
    }
}

struct MeshStageRepresentable: UIViewRepresentable {
    var deformer: MeshStageView.DeformerKind
    var contentMode: Bool
    var usesPrivateAPIs: Bool
    var isAnimating: Bool
    var radius: CGFloat
    var amount: CGFloat
    var subdivision: Int
    var rows: Int
    var drawsSolid: Bool

    func makeUIView(context: Context) -> MeshStageView {
        let view = MeshStageView()
        update(view)
        return view
    }

    func updateUIView(_ uiView: MeshStageView, context: Context) {
        update(uiView)
    }

    private func update(_ view: MeshStageView) {
        view.deformer = deformer
        view.usesContentMode = contentMode
        view.usesPrivateAPIs = usesPrivateAPIs
        view.isAnimating = isAnimating
        view.radius = radius
        view.amount = amount
        view.subdivision = subdivision
        view.rows = rows
        view.drawsSolid = drawsSolid
    }
}
