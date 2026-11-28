import CoreGraphics
import Foundation
import QuartzCore
import CAPrivate

/// Ergonomic wrapper over the private `CAMeshTransform`.
///
/// Build a mesh from a `rows × columns` grid and a deformation closure, then
/// assign it to `CALayer.meshTransform`. Everything degrades to `nil` when the
/// private class is unavailable, and nothing private is touched unless
/// `usesPrivateAPIs` is `true`.
public struct MeshTransform {

    /// The underlying private `CAMeshTransform`.
    let raw: NSObject

    /// Gate for the private object. Set to `false` to make an assignment to
    /// `CALayer.meshTransform` a no-op (the layer stays flat), matching the
    /// App Store–safe path used elsewhere in the kit.
    public var usesPrivateAPIs: Bool

    init(raw: NSObject, usesPrivateAPIs: Bool = true) {
        self.raw = raw
        self.usesPrivateAPIs = usesPrivateAPIs
    }

    /// Whether `CAMeshTransform` resolves on this OS.
    public static var isAvailable: Bool { CAMeshBridge.isAvailable }

    /// To-mode: move the geometry and let the content stretch along with it.
    ///
    /// `deform` receives and returns normalized layer coordinates in `0...1`
    /// (`y` grows downward, like `anchorPoint`). It may leave the unit square
    /// to stretch content outward.
    public static func deformingGeometry(
        rows: Int,
        columns: Int,
        depthNormalization: String = "none",
        _ deform: (_ normalized: CGPoint) -> CGPoint
    ) -> MeshTransform? {
        make(rows: rows, columns: columns, mode: .geometry,
             depthNormalization: depthNormalization, deform: deform)
    }

    /// From-mode: keep the outline in place and slide the content inside it
    /// (a refraction / "window" effect). The layer's visible shape is
    /// unchanged; only what each vertex samples moves.
    public static func deformingContent(
        rows: Int,
        columns: Int,
        depthNormalization: String = "none",
        _ deform: (_ normalized: CGPoint) -> CGPoint
    ) -> MeshTransform? {
        make(rows: rows, columns: columns, mode: .content,
             depthNormalization: depthNormalization, deform: deform)
    }

    /// Returns a copy with `subdivisionSteps` applied:
    /// `0` is the flat diagonal split, `1`–`2` smooth the surface, `-1` lets
    /// the render server choose. Returns `nil` if the mutable path is missing.
    public func withSubdivision(_ steps: Int) -> MeshTransform? {
        guard usesPrivateAPIs,
              let copy = CAMeshBridge.copyWithSubdivision(raw, steps: steps)
        else { return nil }
        return MeshTransform(raw: copy, usesPrivateAPIs: true)
    }

    /// The private object, for future glass/refraction consumers (GlassKit).
    @_spi(MeshKitInternal)
    public var rawMeshObject: Any? { raw }

    private static func make(
        rows: Int,
        columns: Int,
        mode: MeshBuilder.Mode,
        depthNormalization: String,
        deform: (CGPoint) -> CGPoint
    ) -> MeshTransform? {
        guard isAvailable,
              let grid = MeshBuilder.grid(rows: rows, columns: columns, mode: mode, deform: deform),
              let raw = CAMeshBridge.makeTransform(
                  vertices: grid.vertices,
                  faces: grid.faces,
                  depthNormalization: depthNormalization
              )
        else { return nil }
        return MeshTransform(raw: raw)
    }
}

public extension CALayer {

    /// The layer's private `meshTransform`, set and read through KVC.
    ///
    /// Assigning a `MeshTransform` whose `usesPrivateAPIs` is `false` clears
    /// any mesh instead of touching the private object.
    var meshTransform: MeshTransform? {
        get {
            guard KVCAccess.canGet(self, "meshTransform"),
                  let object = KVCAccess.get(self, "meshTransform") as? NSObject
            else { return nil }
            return MeshTransform(raw: object)
        }
        set {
            let value: NSObject? = (newValue?.usesPrivateAPIs == true) ? newValue?.raw : nil
            writeMeshTransform(value, on: self)
        }
    }
}

/// `CALayer` answers `setMeshTransform:`, but fall back to a KVC force-set when
/// a future OS only exposes the KVC accessor. Never force-set a key the layer
/// does not know at all — that would raise an uncatchable exception.
private func writeMeshTransform(_ value: NSObject?, on layer: CALayer) {
    if KVCAccess.set(layer, "meshTransform", value) { return }
    guard KVCAccess.canGet(layer, "meshTransform") else { return }
    KVCAccess.forceSet(layer, "meshTransform", value)
}
