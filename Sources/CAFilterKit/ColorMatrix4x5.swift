import CoreGraphics
import Foundation

/// A 4×5 color matrix used as the input of the private `colorMatrix` CA filter.
///
/// Four rows (R, G, B, A), five columns per row: four multipliers for the
/// input channels followed by a constant bias. Stored row-major (20 values).
public struct ColorMatrix4x5: Equatable, Sendable {

    public static let valueCount = 20

    public var values: [Float]

    public init(values: [Float]) {
        precondition(values.count == Self.valueCount, "ColorMatrix4x5 needs exactly 20 values")
        self.values = values
    }

    public init(rows: [[Float]]) {
        precondition(rows.count == 4 && rows.allSatisfy { $0.count == 5 }, "expected 4 rows of 5 values")
        self.init(values: rows.flatMap { $0 })
    }

    public static let identity = ColorMatrix4x5(rows: [
        [1, 0, 0, 0, 0],
        [0, 1, 0, 0, 0],
        [0, 0, 1, 0, 0],
        [0, 0, 0, 1, 0],
    ])

    public static func scale(red: Float, green: Float, blue: Float, alpha: Float = 1) -> ColorMatrix4x5 {
        ColorMatrix4x5(rows: [
            [red, 0, 0, 0, 0],
            [0, green, 0, 0, 0],
            [0, 0, blue, 0, 0],
            [0, 0, 0, alpha, 0],
        ])
    }

    /// Warm sepia tint; `intensity` in `0...1`.
    public static func sepia(intensity: Float) -> ColorMatrix4x5 {
        let i = min(max(intensity, 0), 1)
        let r = 0.393, g = 0.769, b = 0.189
        let r2 = 0.349, g2 = 0.686, b2 = 0.168
        let r3 = 0.272, g3 = 0.534, b3 = 0.131
        func mix(_ original: Float, _ tinted: Double) -> Float {
            original * (1 - i) + Float(tinted) * i
        }
        return ColorMatrix4x5(rows: [
            [mix(1, r), mix(0, g), mix(0, b), 0, 0],
            [mix(0, r2), mix(1, g2), mix(0, b2), 0, 0],
            [mix(0, r3), mix(0, g3), mix(1, b3), 0, 0],
            [0, 0, 0, 1, 0],
        ])
    }

    /// Applies the matrix to an RGBA tuple in `0...1`; useful for tests and
    /// for previewing a matrix without a GPU.
    public func transform(
        red: Float, green: Float, blue: Float, alpha: Float
    ) -> (red: Float, green: Float, blue: Float, alpha: Float) {
        let input = [red, green, blue, alpha]
        func row(_ index: Int) -> Float {
            let base = index * 5
            var result = values[base + 4]
            for channel in 0..<4 {
                result += values[base + channel] * input[channel]
            }
            return result
        }
        return (row(0), row(1), row(2), row(3))
    }

    /// Bridged representation for `inputColorMatrix` (`NSArray<NSNumber>`).
    public var numbers: [NSNumber] {
        values.map { NSNumber(value: $0) }
    }
}
