import UIKit
import PortalKit
import MeshKit

/// Live readouts shown in the chrome and logged by the demo.
struct RippleStats: Equatable {
    var fps: Double = 0
    var stepMs: Double = 0
    var meshMs: Double = 0
    var vertices: Int = 0
    var portalAvailable = false
    var meshAvailable = false
    var mic = "off"
}

/// Assembles the effect: a floor portal warped by a refraction mesh, a light
/// layer warped by a second mesh, and an unwarped ring overlay on top.
///
/// The wave simulation runs at a fixed 1/240 s step; rendering interpolates
/// between steps, so the water looks the same at 60 and 120 Hz. Meshes are
/// rebuilt once per displayed frame, not per simulation step.
final class RippleView: UIView {

    // MARK: Settings

    /// `k` in `from = to + k·slope`, in points.
    var refractionStrength: CGFloat = 60 { didSet { needsRender = true } }
    /// `gain` in `from = centre − gain·slope`, in texture units.
    var lightGain: CGFloat = 6 { didSet { needsRender = true } }
    var isPaused = false { didSet { needsRender = true } }
    var safeMode = false {
        didSet {
            guard safeMode != oldValue else { return }
            applySafeMode()
            needsRender = true
        }
    }

    var onStats: ((RippleStats) -> Void)?

    // MARK: Launch options

    private let impulseOnLaunch = LaunchOptions.bool("impulse", default: false)
    private let dumpEnabled = LaunchOptions.bool("dump", default: false)
    private let deterministicFrames: Int? = LaunchOptions.has("frames")
        ? LaunchOptions.int("frames", default: 0)
        : nil
    private let autoDropEnabled = LaunchOptions.bool("autodrop", default: true)

    // MARK: Views

    private let floorSource: FloorView
    private let portal: PortalView
    private let lightLayer = CALayer()
    private let rings = RippleRingsView()

    // MARK: Simulation / rendering

    private var simulation: WaveSimulation?
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var accumulator: CFTimeInterval = 0
    private var simTime: CFTimeInterval = 0
    private var lastSize: CGSize = .zero
    private var needsRender = true
    private var deterministicRan = false
    private var lastAutoDrop: CFTimeInterval = 0
    private var autoDropIndex = 0

    // MARK: Audio

    private var audio: AudioInput?
    private var lastMicImpulse: CFTimeInterval = 0
    private var micStatus = "off"

    // MARK: Stats

    private var framesSinceStats = 0
    private var statsWindowStart: CFTimeInterval = 0
    private var fps: Double = 0
    private var stepMs: Double = 0
    private var meshMs: Double = 0
    private var vertexCount = 0

    // MARK: Init

    override init(frame: CGRect) {
        let floor = FloorView()
        floorSource = floor
        portal = PortalView(
            sourceView: floor,
            configuration: PortalConfiguration(usesPrivateAPIs: true, matchesPosition: true)
        )
        super.init(frame: frame)

        backgroundColor = .black
        clipsToBounds = true

        // PortalView attaches a detached source itself at alpha 0, so the
        // floor is shown only through the portal.
        addSubview(portal)

        lightLayer.contents = LightTexture.makeImage()
        lightLayer.contentsGravity = .resize
        lightLayer.isHidden = true
        layer.addSublayer(lightLayer)

        addSubview(rings)

        applySafeMode()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout & lifetime

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = self.bounds
        floorSource.frame = CGRect(origin: .zero, size: bounds.size)
        portal.frame = bounds
        lightLayer.frame = bounds
        rings.frame = bounds
        CATransaction.commit()

        buildSimulationIfNeeded(for: bounds.size)
        if let frames = deterministicFrames, !deterministicRan, simulation != nil {
            runDeterministic(steps: frames)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            stopLink()
        } else if deterministicFrames == nil {
            startLink()
        }
    }

    // MARK: - Simulation lifecycle

    private func buildSimulationIfNeeded(for size: CGSize) {
        guard size.width > 1, size.height > 1, size != lastSize else { return }
        lastSize = size

        let step: CGFloat = 4
        let width = WaveSimulation.sampleCount(for: size.width, step: step)
        let height = WaveSimulation.sampleCount(for: size.height, step: step)
        let simulation = WaveSimulation(sampleWidth: width, sampleHeight: height, stepPoints: step)
        self.simulation = simulation
        rings.waveSpeed = simulation.waveSpeed
        rings.reset()

        accumulator = 0
        simTime = 0
        lastAutoDrop = 0
        autoDropIndex = 0
        deterministicRan = false

        if impulseOnLaunch {
            simulation.addImpulse(atSample: simulation.centerSample, amplitude: 10, radius: 3)
            rings.addImpulse(at: simulation.centerPoint, time: 0)
        }
        needsRender = true
    }

    private func runDeterministic(steps: Int) {
        guard let simulation, !deterministicRan else { return }
        deterministicRan = true

        // 0.2 s and 0.4 s stay inside the pre-reflection window (the ring
        // radius is ~96 and ~192 pt vs a ~220 pt half-width), so the
        // propagation check is not confused by edge bounces.
        let dumpSteps: Set<Int> = [1, 48, 96, 168]
        var dumpedFrames: [(Int, [[Double]])] = []

        if steps > 0 {
            for index in 1...steps {
                simulation.step()
                simTime += WaveSimulation.stepSeconds
                if dumpEnabled && dumpSteps.contains(index) {
                    dumpedFrames.append((index, simulation.currentRows()))
                }
            }
        }
        // Show the newest state, not the interpolated one behind it.
        accumulator = WaveSimulation.stepSeconds
        render()
        if dumpEnabled {
            writeDump(dumpedFrames)
        }
    }

    // MARK: - Display link

    private func startLink() {
        guard link == nil else { return }
        let displayLink = CADisplayLink(target: self, selector: #selector(tick(_:)))
        if #available(iOS 15.0, *) {
            displayLink.preferredFrameRateRange = CAFrameRateRange(
                minimum: 30, maximum: 120, preferred: 120
            )
        }
        displayLink.add(to: .main, forMode: .common)
        link = displayLink
        lastTimestamp = nil
        statsWindowStart = CACurrentMediaTime()
        framesSinceStats = 0
    }

    private func stopLink() {
        link?.invalidate()
        link = nil
        lastTimestamp = nil
    }

    @objc private func tick(_ displayLink: CADisplayLink) {
        let now = displayLink.timestamp
        let dt = lastTimestamp.map { min(max(now - $0, 0), 0.1) } ?? 0
        lastTimestamp = now

        var steps = 0
        if !isPaused, let simulation {
            accumulator += dt
            let measureStart = CACurrentMediaTime()
            let maximumStepsPerFrame = 8
            while accumulator >= WaveSimulation.stepSeconds && steps < maximumStepsPerFrame {
                simulation.step()
                accumulator -= WaveSimulation.stepSeconds
                simTime += WaveSimulation.stepSeconds
                steps += 1
            }
            // If the device cannot keep up with 240 Hz, drop the backlog rather
            // than spiralling into ever-larger catch-up frames. The water then
            // runs in slow motion instead of freezing.
            if accumulator >= WaveSimulation.stepSeconds {
                accumulator = WaveSimulation.stepSeconds * 0.999
            }
            if steps > 0 {
                let elapsed = CACurrentMediaTime() - measureStart
                stepMs = elapsed * 1000 / Double(steps)
                needsRender = true
                autoDropIfDue()
            }
        }

        if needsRender {
            render()
        }
        updateStats(dt)
    }

    private func autoDropIfDue() {
        guard autoDropEnabled, simulation != nil else { return }
        guard simTime - lastAutoDrop >= 2.2 else { return }
        lastAutoDrop = simTime
        let spots = [
            CGPoint(x: 0.5, y: 0.5),
            CGPoint(x: 0.32, y: 0.36),
            CGPoint(x: 0.68, y: 0.64),
            CGPoint(x: 0.5, y: 0.2),
        ]
        let spot = spots[autoDropIndex % spots.count]
        autoDropIndex += 1
        impulse(
            at: CGPoint(x: bounds.width * spot.x, y: bounds.height * spot.y),
            amplitude: 10
        )
    }

    // MARK: - Rendering

    private func render() {
        needsRender = false
        guard let simulation else { return }

        let fraction = Float(min(max(accumulator / WaveSimulation.stepSeconds, 0), 1))
        simulation.updateSlopes(at: fraction)
        rings.update(time: simTime)

        guard !safeMode, MeshTransform.isAvailable, let replicated = portal.replicatedLayer else {
            portal.replicatedLayer?.meshTransform = nil
            lightLayer.meshTransform = nil
            lightLayer.isHidden = true
            return
        }

        let start = CACurrentMediaTime()
        let resolution = RefractionMesh.gridResolution(for: bounds.size)
        if let mesh = RefractionMesh.make(
            simulation: simulation,
            canvasSize: bounds.size,
            columns: resolution,
            rows: resolution,
            strength: refractionStrength
        ) {
            replicated.meshTransform = mesh
            vertexCount = (resolution + 1) * (resolution + 1)
        }
        if let light = LightMesh.make(simulation: simulation, gain: lightGain) {
            lightLayer.meshTransform = light
        }
        lightLayer.isHidden = false
        meshMs = (CACurrentMediaTime() - start) * 1000
    }

    private func updateStats(_ dt: CFTimeInterval) {
        framesSinceStats += 1
        let now = CACurrentMediaTime()
        let elapsed = now - statsWindowStart
        guard elapsed >= 0.5 else { return }

        fps = Double(framesSinceStats) / elapsed
        framesSinceStats = 0
        statsWindowStart = now

        let stats = RippleStats(
            fps: fps,
            stepMs: stepMs,
            meshMs: meshMs,
            vertices: vertexCount,
            portalAvailable: PortalView.isAvailable,
            meshAvailable: MeshTransform.isAvailable,
            mic: micStatus
        )
        onStats?(stats)

        NSLog(
            "RIPPLE_PERF fps=%.1f stepMs=%.3f meshMs=%.3f verts=%d t=%.2f portal=%@ mesh=%@ paused=%d safe=%d",
            fps,
            stepMs,
            meshMs,
            vertexCount,
            simTime,
            PortalView.isAvailable ? "yes" : "no",
            MeshTransform.isAvailable ? "yes" : "no",
            isPaused ? 1 : 0,
            safeMode ? 1 : 0
        )
    }

    // MARK: - Impulses

    func impulse(at point: CGPoint? = nil, amplitude: Float = 10) {
        guard let simulation else { return }
        let position = point ?? simulation.centerPoint
        let sample = (
            x: min(max(Int((position.x / simulation.stepPoints).rounded()), 1), simulation.sampleWidth - 2),
            y: min(max(Int((position.y / simulation.stepPoints).rounded()), 1), simulation.sampleHeight - 2)
        )
        simulation.addImpulse(atSample: sample, amplitude: amplitude, radius: 3)
        let actual = CGPoint(
            x: CGFloat(sample.x) * simulation.stepPoints,
            y: CGFloat(sample.y) * simulation.stepPoints
        )
        rings.addImpulse(at: actual, time: simTime)
        needsRender = true
    }

    // MARK: - Safe mode

    private func applySafeMode() {
        portal.configuration.usesPrivateAPIs = !safeMode
        if safeMode {
            portal.replicatedLayer?.meshTransform = nil
            lightLayer.meshTransform = nil
            lightLayer.isHidden = true
        }
    }

    // MARK: - Microphone

    func setMic(enabled: Bool) {
        if enabled {
            if audio == nil {
                let input = AudioInput()
                input.onLevel = { [weak self] level in
                    self?.handleMicLevel(level)
                }
                input.onStatus = { [weak self] status in
                    self?.micStatus = status.rawValue
                }
                audio = input
            }
            audio?.start()
        } else {
            guard audio != nil else { return }
            audio?.stop()
            audio = nil
            micStatus = "off"
        }
    }

    private func handleMicLevel(_ level: Float) {
        guard audio != nil, let simulation else { return }
        guard level > 0.05 else { return }
        guard simTime - lastMicImpulse > 0.25 else { return }
        lastMicImpulse = simTime
        let amplitude = Float(min(max(CGFloat(level) * 80, 3), 12))
        let sample = simulation.centerSample
        simulation.addImpulse(atSample: sample, amplitude: amplitude, radius: 3)
        rings.addImpulse(at: simulation.centerPoint, time: simTime)
        needsRender = true
    }

    // MARK: - Dump

    private func writeDump(_ frames: [(Int, [[Double]])]) {
        guard let simulation else { return }
        let payload: [String: Any] = [
            "version": 1,
            "stepSeconds": WaveSimulation.stepSeconds,
            "stepPoints": Double(simulation.stepPoints),
            "sampleWidth": simulation.sampleWidth,
            "sampleHeight": simulation.sampleHeight,
            "centerX": simulation.centerSample.x,
            "centerY": simulation.centerSample.y,
            "edgeBand": simulation.edgeBand,
            "waveSpeed": Double(simulation.waveSpeed),
            "frames": frames.map { step, heights in
                [
                    "step": step,
                    "time": Double(step) * WaveSimulation.stepSeconds,
                    "heights": heights,
                ] as [String: Any]
            },
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [])
            let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let url = directory.appendingPathComponent("ripple_dump.json")
            try data.write(to: url)
            NSLog("RIPPLE_DUMP wrote %@ frames=%d", url.path, frames.count)
        } catch {
            NSLog("RIPPLE_DUMP failed: %@", error.localizedDescription)
        }
    }
}
