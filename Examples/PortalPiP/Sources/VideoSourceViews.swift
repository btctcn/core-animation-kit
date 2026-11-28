import UIKit
import AVFoundation
import CoreImage
import QuartzCore

/// Common base: the stage only needs loading and pausing.
class VideoSourceView: UIView {

    private var paused = false

    var isPaused: Bool {
        get { paused }
        set {
            paused = newValue
            applyPaused()
        }
    }

    func load(_ url: URL) {}
    func applyPaused() {}
}

/// The "ordinary" source: decoded frames are copied into a plain CALayer's
/// contents. No `AVPlayerLayer`, no private classes — exactly the kind of live
/// view a portal replicates without any workaround.
final class FrameVideoView: VideoSourceView {

    // No AVPlayerLooper here: the looper plays copies of the template item,
    // and the video output attached to the template would not receive frames.
    private let player = AVPlayer()
    private weak var loopObserver: AVPlayerItem?
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
    ])
    private let contentLayer = CALayer()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private var displayLink: CADisplayLink?
    private var hasLoaded = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        contentLayer.contentsGravity = .resizeAspect
        layer.addSublayer(contentLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        contentLayer.frame = bounds
    }

    override func load(_ url: URL) {
        hasLoaded = true
        let item = AVPlayerItem(url: url)
        item.add(output)
        player.replaceCurrentItem(with: item)
        player.isMuted = true
        loopObserver = item
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(loop),
            name: .AVPlayerItemDidPlayToEndTime,
            object: item
        )
        player.play()
        startDisplayLink()
    }

    @objc private func loop() {
        player.seek(to: .zero)
        player.play()
    }

    override func applyPaused() {
        if isPaused || !hasLoaded {
            player.pause()
        } else {
            player.play()
        }
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func step() {
        let time = player.currentTime()
        guard output.hasNewPixelBuffer(forItemTime: time),
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil)
        else { return }

        let image = CIImage(cvPixelBuffer: buffer)
        guard let cgImage = ciContext.createCGImage(image, from: image.extent) else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contentLayer.contents = cgImage
        CATransaction.commit()
    }
}

/// The problematic source: contents swap through an IOSurface while the layer
/// tree stays unchanged. Kept for the dirty-marker experiment.
final class PlayerLayerVideoView: VideoSourceView {

    private let player = AVQueuePlayer()
    private let playerLayer = AVPlayerLayer()
    private var looper: AVPlayerLooper?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        playerLayer.videoGravity = .resizeAspect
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

    override func load(_ url: URL) {
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.isMuted = true
        playerLayer.player = player
        player.play()
    }

    override func applyPaused() {
        isPaused ? player.pause() : player.play()
    }
}

/// Self-contained looping movie: moving bars over a gradient, generated once.
enum PiPMovieFactory {

    static func writeMovie(
        size: CGSize = CGSize(width: 320, height: 180),
        seconds: Double = 2.5,
        fps: Int = 30
    ) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("portal-pip-\(Int(size.width))x\(Int(size.height)).mov")
        if FileManager.default.fileExists(atPath: url.path) { return url }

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
        context.translateBy(x: 0, y: height)
        context.scaleBy(x: 1, y: -1)

        let progress = CGFloat(frame) / CGFloat(total)
        let colors = [
            UIColor(red: 0.08, green: 0.22, blue: 0.50, alpha: 1).cgColor,
            UIColor(red: 0.68, green: 0.20, blue: 0.48, alpha: 1).cgColor,
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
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
                x: travel - 24,
                y: height * CGFloat(0.2 + 0.18 * Double(index)),
                width: 48,
                height: height * 0.36
            )
            context.setFillColor(palette[index].withAlphaComponent(0.92).cgColor)
            context.fill(rect)
        }

        // A frame counter makes the motion unmistakable in screenshots.
        let label = "\(frame)" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: height * 0.22, weight: .bold),
            .foregroundColor: UIColor.white,
        ]
        UIGraphicsPushContext(context)
        label.draw(at: CGPoint(x: 8, y: 6), withAttributes: attributes)
        UIGraphicsPopContext()
    }
}
