import CoreGraphics

/// Destination of a mesh vertex. The private `CAPoint3D` is three doubles; the
/// `z` axis is what `depthNormalization` acts on.
struct MeshPoint3D {
    var x: CGFloat
    var y: CGFloat
    var z: CGFloat
}

/// One vertex of the private `CAMeshTransform` layout.
///
/// The real `CAMeshVertex` is `{CGPoint from; CAPoint3D to}` — 40 bytes — so a
/// 2D `to` would misalign every following vertex. `from` is the (2D) content
/// point the vertex samples, `to` is where it is placed in 3D (normalized
/// layer coordinates, `z = 0` in the plane). `(0,0)` is the top-left corner
/// and `(1,1)` the bottom-right, matching `CALayer.anchorPoint`.
struct MeshVertex {
    var from: CGPoint
    var to: MeshPoint3D
}

/// One quad of the private layout. The `w` weights are undocumented; zeros
/// select the default behaviour.
struct MeshFace {
    var indices: (UInt32, UInt32, UInt32, UInt32)
    var w: (Float, Float, Float, Float)
}

/// Builds the regular `rows × columns` grid (quads, row-major vertices) that
/// both modes of `MeshTransform` start from. Pure geometry — no private API —
/// so it is unit tested on macOS.
enum MeshBuilder {

    enum Mode {
        /// Move the geometry; content stretches along with it.
        case geometry
        /// Keep the outline in place; content slides inside it.
        case content
    }

    struct Grid {
        let rows: Int
        let columns: Int
        let vertices: [MeshVertex]
        let faces: [MeshFace]
    }

    /// Builds a grid, or returns `nil` for a non-positive / implausibly large
    /// subdivision.
    static func grid(
        rows: Int,
        columns: Int,
        mode: Mode,
        deform: (CGPoint) -> CGPoint
    ) -> Grid? {
        // Guard against overflow of the `UInt32` face indices and absurd work.
        guard rows > 0, columns > 0, rows <= 2048, columns <= 2048 else { return nil }

        let stride = columns + 1
        var vertices: [MeshVertex] = []
        vertices.reserveCapacity((rows + 1) * stride)

        for row in 0...rows {
            let y = CGFloat(row) / CGFloat(rows)
            for column in 0...columns {
                let x = CGFloat(column) / CGFloat(columns)
                let source = CGPoint(x: x, y: y)
                switch mode {
                case .geometry:
                    let target = deform(source)
                    vertices.append(
                        MeshVertex(from: source, to: MeshPoint3D(x: target.x, y: target.y, z: 0))
                    )
                case .content:
                    vertices.append(
                        MeshVertex(from: deform(source), to: MeshPoint3D(x: source.x, y: source.y, z: 0))
                    )
                }
            }
        }

        var faces: [MeshFace] = []
        faces.reserveCapacity(rows * columns)
        for row in 0..<rows {
            for column in 0..<columns {
                let topLeft = UInt32(row * stride + column)
                let topRight = topLeft + 1
                let bottomRight = UInt32((row + 1) * stride + column + 1)
                let bottomLeft = UInt32((row + 1) * stride + column)
                faces.append(
                    MeshFace(
                        indices: (topLeft, topRight, bottomRight, bottomLeft),
                        w: (0, 0, 0, 0)
                    )
                )
            }
        }

        return Grid(rows: rows, columns: columns, vertices: vertices, faces: faces)
    }
}
