import CoreGraphics
import Foundation

/// CPU finite-difference simulation of water surface height.
///
/// Explicit Verlet integrator with two previous states and a fixed `1/240 s`
/// step. The CFL coefficient is `r² = (c·dt/dx)² = 0.25` (the 2D stability
/// limit is 0.5), so the surface never explodes; with 4 pt cells that is a
/// wave speed of `0.5·dx/dt = 480 pt/s`. Velocity damping decays the rings,
/// and a sponge band along the edges absorbs outgoing waves instead of
/// reflecting them.
///
/// The grid always has an **odd** number of samples on each axis, and the
/// sponge depends only on the distance to the nearest edge, so a central
/// impulse stays exactly mirror-symmetric about the centre sample. That is
/// what `tools/verify_ripple.py` checks in the dumped height fields.
final class WaveSimulation {

    /// Fixed simulation step. Rendering interpolates between steps, so the
    /// water moves identically on 60 and 120 Hz displays.
    static let stepSeconds: CFTimeInterval = 1.0 / 240.0

    let sampleWidth: Int
    let sampleHeight: Int
    let stepPoints: CGFloat

    /// The simulated area in points (`(samples − 1) · stepPoints`).
    var domainSize: CGSize {
        CGSize(
            width: CGFloat(sampleWidth - 1) * stepPoints,
            height: CGFloat(sampleHeight - 1) * stepPoints
        )
    }

    /// Sample index used for the deterministic central drop.
    var centerSample: (x: Int, y: Int) { (sampleWidth / 2, sampleHeight / 2) }

    /// The central drop's position in points.
    var centerPoint: CGPoint {
        CGPoint(
            x: CGFloat(sampleWidth / 2) * stepPoints,
            y: CGFloat(sampleHeight / 2) * stepPoints
        )
    }

    /// Wave speed implied by the CFL coefficient and the cell size, in pt/s.
    var waveSpeed: CGFloat { 0.5 * stepPoints / CGFloat(Self.stepSeconds) }

    private var previous: [Float]
    private var current: [Float]
    private var next: [Float]
    private var interpolated: [Float]
    private let sponge: [Float]

    /// Width of the absorbing band, in samples.
    let edgeBand: Int

    // (c·dt/dx)². 0.25 is comfortably inside the 2D CFL limit of 0.5.
    private let c2: Float = 0.25
    // Velocity damping per step (~1 s time constant at 240 Hz).
    private let damping: Float = 0.996

    /// Number of samples for a length, forced odd so the centre is a sample.
    static func sampleCount(for length: CGFloat, step: CGFloat) -> Int {
        guard length > 0, step > 0 else { return 3 }
        var intervals = Int((length / step).rounded())
        intervals -= intervals % 2          // even intervals → odd samples
        intervals = max(intervals, 2)
        return intervals + 1
    }

    init(sampleWidth: Int, sampleHeight: Int, stepPoints: CGFloat, edgeBand: Int = 10) {
        precondition(sampleWidth >= 5 && sampleHeight >= 5)
        self.sampleWidth = sampleWidth
        self.sampleHeight = sampleHeight
        self.stepPoints = stepPoints

        let count = sampleWidth * sampleHeight
        previous = [Float](repeating: 0, count: count)
        current = [Float](repeating: 0, count: count)
        next = [Float](repeating: 0, count: count)
        interpolated = [Float](repeating: 0, count: count)

        // Absorbing sponge: 1 in the interior, down to 0.88 at the edge. Kept
        // narrow so an early ring stays circular before it reaches the band;
        // the distance-to-edge form keeps it symmetric about the centre.
        let band = max(2, min(edgeBand, min(sampleWidth, sampleHeight) / 4))
        self.edgeBand = band
        var sponge = [Float](repeating: 1, count: count)
        for y in 0..<sampleHeight {
            for x in 0..<sampleWidth {
                let distance = min(x, sampleWidth - 1 - x, y, sampleHeight - 1 - y)
                if distance < band {
                    let t = Float(distance) / Float(band)
                    sponge[y * sampleWidth + x] = 0.88 + 0.12 * t
                }
            }
        }
        self.sponge = sponge
    }

    // MARK: - Drive

    /// Adds a smooth cosine bump to both stored states, so the initial
    /// velocity is zero: a drop that is released, not pushed.
    func addImpulse(atSample point: (x: Int, y: Int), amplitude: Float = 1, radius: Int = 2) {
        let r = max(radius, 1)
        for dy in -r...r {
            let y = point.y + dy
            guard y >= 1, y < sampleHeight - 1 else { continue }
            for dx in -r...r {
                let x = point.x + dx
                guard x >= 1, x < sampleWidth - 1 else { continue }
                let distance = (Float(dx * dx + dy * dy)).squareRoot() / Float(r)
                guard distance <= 1 else { continue }
                let weight = 0.5 * (1 + cos(Float.pi * distance))
                let value = amplitude * weight
                let i = y * sampleWidth + x
                current[i] += value
                previous[i] += value
            }
        }
    }

    /// One integrator step. O(samples), allocation-free. Uses unsafe buffers
    /// so the inner loop has no bounds checks even in a debug build.
    func step() {
        let w = sampleWidth
        let rows = sampleHeight
        let c2 = self.c2
        let damping = self.damping
        next.withUnsafeMutableBufferPointer { out in
            current.withUnsafeBufferPointer { cur in
                previous.withUnsafeBufferPointer { prev in
                    sponge.withUnsafeBufferPointer { absorb in
                        for y in 1..<rows - 1 {
                            let row = y * w
                            for x in 1..<w - 1 {
                                let i = row + x
                                let laplacian = cur[i - 1] + cur[i + 1]
                                    + cur[i - w] + cur[i + w]
                                    - 4 * cur[i]
                                let velocity = (cur[i] - prev[i]) * damping
                                    + c2 * laplacian
                                out[i] = (cur[i] + velocity) * absorb[i]
                            }
                        }
                        // Reflecting edges; the sponge already removed most
                        // of the energy.
                        let lastRow = (rows - 1) * w
                        for x in 0..<w {
                            out[x] = cur[x]
                            out[lastRow + x] = cur[lastRow + x]
                        }
                        for y in 1..<rows - 1 {
                            out[y * w] = cur[y * w]
                            out[y * w + w - 1] = cur[y * w + w - 1]
                        }
                    }
                }
            }
        }
        swap(&previous, &current)
        swap(&current, &next)
    }

    // MARK: - Rendering helpers

    /// Slope of the interpolated height field at every sample, in height
    /// units per point: `∂h/∂x`, `∂h/∂y`.
    private(set) var slopeX: [Float] = []
    private(set) var slopeY: [Float] = []

    /// Fills the slope grids from the field at `t` (`0...1` between the last
    /// two integrator states). Call once per displayed frame.
    func updateSlopes(at t: Float) {
        let tt = min(max(t, 0), 1)
        let count = current.count
        if slopeX.count != count {
            slopeX = [Float](repeating: 0, count: count)
            slopeY = [Float](repeating: 0, count: count)
        }
        interpolated.withUnsafeMutableBufferPointer { interp in
            current.withUnsafeBufferPointer { cur in
                previous.withUnsafeBufferPointer { prev in
                    for i in 0..<count {
                        interp[i] = prev[i] + (cur[i] - prev[i]) * tt
                    }
                }
            }
        }

        let w = sampleWidth
        let rows = sampleHeight
        let inverse = 1 / (2 * Float(stepPoints))
        slopeX.withUnsafeMutableBufferPointer { sx in
            slopeY.withUnsafeMutableBufferPointer { sy in
                interpolated.withUnsafeBufferPointer { interp in
                    for y in 0..<rows {
                        let row = y * w
                        for x in 0..<w {
                            let i = row + x
                            if x == 0 || x == w - 1 || y == 0 || y == rows - 1 {
                                sx[i] = 0
                                sy[i] = 0
                            } else {
                                sx[i] = (interp[i + 1] - interp[i - 1]) * inverse
                                sy[i] = (interp[i + w] - interp[i - w]) * inverse
                            }
                        }
                    }
                }
            }
        }
    }

    /// Bilinearly samples the slope grids at a point normalized to the domain.
    func sampleSlope(normalized: CGPoint) -> CGPoint {
        guard slopeX.count == sampleWidth * sampleHeight else { return .zero }
        let gx = min(max(Float(normalized.x), 0), 1) * Float(sampleWidth - 1)
        let gy = min(max(Float(normalized.y), 0), 1) * Float(sampleHeight - 1)
        let x0 = min(Int(gx), sampleWidth - 1)
        let y0 = min(Int(gy), sampleHeight - 1)
        let x1 = min(x0 + 1, sampleWidth - 1)
        let y1 = min(y0 + 1, sampleHeight - 1)
        let fx = gx - Float(x0)
        let fy = gy - Float(y0)
        let i00 = y0 * sampleWidth + x0
        let i10 = y0 * sampleWidth + x1
        let i01 = y1 * sampleWidth + x0
        let i11 = y1 * sampleWidth + x1
        let sx = (slopeX[i00] * (1 - fx) + slopeX[i10] * fx) * (1 - fy)
            + (slopeX[i01] * (1 - fx) + slopeX[i11] * fx) * fy
        let sy = (slopeY[i00] * (1 - fx) + slopeY[i10] * fx) * (1 - fy)
            + (slopeY[i01] * (1 - fx) + slopeY[i11] * fx) * fy
        return CGPoint(x: CGFloat(sx), y: CGFloat(sy))
    }

    // MARK: - Diagnostics

    func maxAbs() -> Float {
        var peak: Float = 0
        for value in current { peak = max(peak, abs(value)) }
        return peak
    }

    func energy() -> Float {
        var sum: Float = 0
        for value in current { sum += value * value }
        return sum
    }

    /// The current height field as rows, for the deterministic `-dump` run.
    func currentRows(decimals: Int = 6) -> [[Double]] {
        let scale = pow(10.0, Double(decimals))
        var rows: [[Double]] = []
        rows.reserveCapacity(sampleHeight)
        for y in 0..<sampleHeight {
            var row = [Double]()
            row.reserveCapacity(sampleWidth)
            for x in 0..<sampleWidth {
                let value = current[y * sampleWidth + x]
                row.append((Double(value) * scale).rounded() / scale)
            }
            rows.append(row)
        }
        return rows
    }
}
