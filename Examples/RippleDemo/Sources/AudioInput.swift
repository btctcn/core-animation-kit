import AVFoundation
import Foundation

/// Microphone level meter: installs a tap on `AVAudioEngine` and reports the
/// buffer RMS on the main queue. On the simulator the input is often silent or
/// unavailable; the synthetic drop is the primary, verified path.
final class AudioInput: @unchecked Sendable {

    enum Status: String {
        case off, denied, running, unavailable
    }

    private let engine = AVAudioEngine()
    private var running = false

    /// Called on the main queue with the buffer RMS (0...1-ish).
    var onLevel: ((Float) -> Void)?
    var onStatus: ((Status) -> Void)?

    func start() {
        guard !running else { return }
        requestPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.onStatus?(.denied)
                return
            }
            self.begin()
        }
    }

    private func requestPermission(_ completion: @escaping @Sendable (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    private func begin() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true, options: [])

            let input = engine.inputNode
            let format = input.inputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let self else { return }
                let level = Self.rms(of: buffer)
                DispatchQueue.main.async { self.onLevel?(level) }
            }
            engine.prepare()
            try engine.start()
            running = true
            onStatus?(.running)
        } catch {
            running = false
            onStatus?(.unavailable)
        }
    }

    func stop() {
        if running {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            running = false
        }
        onStatus?(.off)
    }

    private static func rms(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<count {
            let value = channel[index]
            sum += value * value
        }
        return (sum / Float(count)).squareRoot()
    }
}
