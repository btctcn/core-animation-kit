import XCTest
import CAFilterKit

final class ColorMatrixTests: XCTestCase {

    func testIdentityPreservesColor() {
        let out = ColorMatrix4x5.identity.transform(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.8)
        XCTAssertEqual(out.red, 0.2, accuracy: 0.0001)
        XCTAssertEqual(out.green, 0.4, accuracy: 0.0001)
        XCTAssertEqual(out.blue, 0.6, accuracy: 0.0001)
        XCTAssertEqual(out.alpha, 0.8, accuracy: 0.0001)
    }

    func testScaleMultipliesChannels() {
        let matrix = ColorMatrix4x5.scale(red: 0.5, green: 1, blue: 0.25)
        let out = matrix.transform(red: 1, green: 0.5, blue: 0.8, alpha: 1)
        XCTAssertEqual(out.red, 0.5, accuracy: 0.0001)
        XCTAssertEqual(out.green, 0.5, accuracy: 0.0001)
        XCTAssertEqual(out.blue, 0.2, accuracy: 0.0001)
    }

    func testSepiaEndpoints() {
        let none = ColorMatrix4x5.sepia(intensity: 0).transform(red: 0.2, green: 0.3, blue: 0.4, alpha: 1)
        XCTAssertEqual(none.red, 0.2, accuracy: 0.0001)
        XCTAssertEqual(none.green, 0.3, accuracy: 0.0001)
        XCTAssertEqual(none.blue, 0.4, accuracy: 0.0001)

        let full = ColorMatrix4x5.sepia(intensity: 1).transform(red: 1, green: 1, blue: 1, alpha: 1)
        XCTAssertEqual(full.red, Float(0.393 + 0.769 + 0.189), accuracy: 0.001)
    }

    func testRowMajorValueCount() {
        XCTAssertEqual(ColorMatrix4x5.identity.values.count, ColorMatrix4x5.valueCount)
        XCTAssertEqual(ColorMatrix4x5.scale(red: 1, green: 1, blue: 1).numbers.count, 20)
    }

    func testConcatenationMatchesSequentialTransforms() {
        let first = ColorMatrix4x5(rows: [
            [1.03, -0.25, -0.03, 0, 0.13],
            [-0.07, 0.85, -0.03, 0, 0.13],
            [-0.07, -0.25, 1.08, 0, 0.13],
            [-0.15, -0.52, -0.05, 1.27, 0],
        ])
        let second = ColorMatrix4x5.scale(red: 0.5, green: 2, blue: 1.25, alpha: 0.9)

        let direct = first.transform(red: 0.4, green: 0.6, blue: 0.2, alpha: 0.8)
        let sequential = second.transform(
            red: direct.red,
            green: direct.green,
            blue: direct.blue,
            alpha: direct.alpha
        )
        let combined = first.concatenating(second).transform(
            red: 0.4, green: 0.6, blue: 0.2, alpha: 0.8
        )

        XCTAssertEqual(combined.red, sequential.red, accuracy: 1e-5)
        XCTAssertEqual(combined.green, sequential.green, accuracy: 1e-5)
        XCTAssertEqual(combined.blue, sequential.blue, accuracy: 1e-5)
        XCTAssertEqual(combined.alpha, sequential.alpha, accuracy: 1e-5)
    }

    func testIdentityIsTheConcatenationUnit() {
        let matrix = ColorMatrix4x5.sepia(intensity: 0.7)
        XCTAssertEqual(ColorMatrix4x5.identity.concatenating(matrix), matrix)
        XCTAssertEqual(matrix.concatenating(.identity), matrix)
    }
}
