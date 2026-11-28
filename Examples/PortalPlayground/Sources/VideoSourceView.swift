import UIKit
import AVFoundation

/// An `AVPlayerLayer`-backed source. The movie is generated at runtime so the
/// demo is self-contained and offline.
final class VideoSourceView: UIView {

    private let playerLayer = AVPlayerLayer()
    private var queuePlayer: AVQueuePlayer?
    private var looper: AVPlayerLooper?

    var isPaused = false {
        didSet {
            guard let queuePlayer else { return }
            isPaused ? queuePlayer.pause() : queuePlayer.play()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspectFill
        layer.addSublayer(playerLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    func load(_ url: URL) {
        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer()
        looper = AVPlayerLooper(player: player, templateItem: item)
        queuePlayer = player
        player.isMuted = true
        playerLayer.player = player
        player.play()
        if isPaused { player.pause() }
    }
}

/// Writes a short looping H.264 movie with moving bars. Synchronous on the
/// caller's thread; the demo calls it once on first layout.
enum PlayerVideoFactory {

    static func writeMovie(size: CGSize = CGSize(width: 320, height: 180), seconds: Double = 2.5, fps: Int = 30) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("portal-demo-\(Int(size.width))x\(Int(size.height)).mov")
        try? FileManager.default.removeItem(at: url)

        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else { return nil }
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false
        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height),
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: attributes
        )
        guard writer.canAdd(input) else { return nil }
        writer.add(input)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)

        let frames = max(1, Int(seconds * Double(fps)))
        for frame in 0..<frames {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            guard let pool = adaptor.pixelBufferPool else { break }
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
                  let pixelBuffer = buffer
            else { break }
            draw(frame: frame, of: frames, into: pixelBuffer)
            let time = CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps))
            if !adaptor.append(pixelBuffer, withPresentationTime: time) { break }
        }
        input.markAsFinished()

        let semaphore = DispatchSemaphore(value: 0)
        writer.finishWriting { semaphore.signal() }
        semaphore.wait()
        return writer.status == .completed ? url : nil
    }

    private static func draw(frame: Int, of total: Int, into buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let base = CVPixelBufferGetBaseAddress(buffer),
              let context = CGContext(
                  data: base,
                  width: CVPixelBufferGetWidth(buffer),
                  height: CVPixelBufferGetHeight(buffer),
                  bitsPerComponent: 8,
                  bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                      | CGBitmapInfo.byteOrder32Little.rawValue
              )
        else { return }

        let width = CGFloat(CVPixelBufferGetWidth(buffer))
        let height = CGFloat(CVPixelBufferGetHeight(buffer))
        // Flip so the drawing is not upside down in the video.
        context.translateBy(x: 0, y: height)
        context.scaleBy(x: 1, y: -1)

        let progress = CGFloat(frame) / CGFloat(total)
        let colors = [
            UIColor(red: 0.10, green: 0.16, blue: 0.42, alpha: 1).cgColor,
            UIColor(red: 0.60, green: 0.18, blue: 0.45, alpha: 1).cgColor,
        ] as CFArray
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: width, y: height),
                options: []
            )
        }

        let palette: [UIColor] = [.systemYellow, .systemTeal, .systemPink]
        for index in 0..<3 {
            let travel = (progress * width + CGFloat(index) * width / 3)
                .truncatingRemainder(dividingBy: width)
            let rect = CGRect(
                x: travel - 22,
                y: height * CGFloat(0.25 + 0.15 * Double(index)),
                width: 44,
                height: height * 0.34
            )
            context.setFillColor(palette[index].withAlphaComponent(0.9).cgColor)
            context.fill(rect)
        }
    }
}
