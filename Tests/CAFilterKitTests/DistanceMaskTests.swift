import XCTest
import CoreGraphics
import CAFilterKit

final class DistanceMaskTests: XCTestCase {

    private func alphaSamples(of image: CGImage) -> [UInt8] {
        let width = image.width
        let height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        data.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return data
    }

    private func alpha(_ data: [UInt8], width: Int, x: Int, y: Int) -> UInt8 {
        data[(y * width + x) * 4 + 3]
    }

    func testMaskSizeAndGradient() throws {
        let size = CGSize(width: 100, height: 100)
        let image = try XCTUnwrap(DistanceMask.roundedRect(size: size, cornerRadius: 20, feather: 10))
        XCTAssertEqual(image.width, 100)
        XCTAssertEqual(image.height, 100)

        let data = alphaSamples(of: image)
        let center = alpha(data, width: 100, x: 50, y: 50)
        let edge = alpha(data, width: 100, x: 1, y: 50)
        let corner = alpha(data, width: 100, x: 0, y: 0)

        XCTAssertLessThan(center, 10, "centre should be fully faded to 0")
        XCTAssertGreaterThan(edge, 200, "just inside the edge should be near-opaque")
        XCTAssertEqual(corner, 0, "outside the rounded corner is transparent")
    }

    func testZeroSizeReturnsNil() {
        XCTAssertNil(DistanceMask.roundedRect(size: .zero, cornerRadius: 0, feather: 4))
    }

    func testSignedDistanceSignConvention() {
        let center = DistanceMask.signedDistance(x: 50, y: 50, width: 100, height: 100, radius: 20)
        XCTAssertLessThan(center, 0)
        let outside = DistanceMask.signedDistance(x: -5, y: -5, width: 100, height: 100, radius: 20)
        XCTAssertGreaterThan(outside, 0)
    }
}
