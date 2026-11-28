import Foundation
import ObjectiveC.runtime
import QuartzCore
import CAPrivate

/// Runtime bridge to the private `CAMeshTransform` / `CAMutableMeshTransform`.
///
/// The class and its factory are resolved by name and called through a
/// C-convention function pointer, so nothing private is linked and a missing
/// class degrades to `nil` instead of failing.
enum CAMeshBridge {

    /// `+ meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:`.
    ///
    /// The two array arguments are passed as raw pointers: a pointer to a Swift
    /// struct is not an Objective-C-representable type in a `@convention(c)`
    /// signature. The structs match the ObjC encodings exactly:
    /// `CAMeshVertex = {CGPoint from, CAPoint3D to}` (40 bytes) and
    /// `CAMeshFace = {UInt32 indices[4], Float w[4]}` (32 bytes), so the pointer
    /// is valid for the callee.
    private typealias Factory = @convention(c) (
        AnyObject, Selector,
        UInt, UnsafeRawPointer?,
        UInt, UnsafeRawPointer?,
        NSString
    ) -> AnyObject?

    private static let factorySelector = NSSelectorFromString(
        "meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:"
    )
    private static let subdivisionKey = "subdivisionSteps"

    static var resolvedClass: NSObject.Type? {
        NSClassFromString(PrivateClass.meshTransform) as? NSObject.Type
    }

    /// Whether `CAMeshTransform` resolves and answers the vertex/face factory.
    static var isAvailable: Bool {
        guard let type = resolvedClass else { return false }
        return type.responds(to: factorySelector)
    }

    static func makeTransform(
        vertices: [MeshVertex],
        faces: [MeshFace],
        depthNormalization: String
    ) -> NSObject? {
        guard isAvailable,
              !vertices.isEmpty,
              !faces.isEmpty,
              let type = resolvedClass,
              let method = class_getClassMethod(type, factorySelector)
        else { return nil }

        let factory = unsafeBitCast(method_getImplementation(method), to: Factory.self)
        let object: AnyObject? = vertices.withUnsafeBytes { vertexBytes in
            faces.withUnsafeBytes { faceBytes in
                factory(
                    type,
                    factorySelector,
                    UInt(vertices.count),
                    vertexBytes.baseAddress,
                    UInt(faces.count),
                    faceBytes.baseAddress,
                    depthNormalization as NSString
                )
            }
        }
        return object as? NSObject
    }

    /// Rebuilds the mesh with `subdivisionSteps` set, via
    /// `CAMutableMeshTransform` + `copy`. Returns `nil` if the mutable path is
    /// not present (e.g. an OS that dropped the mutable subclass).
    static func copyWithSubdivision(_ object: NSObject, steps: Int) -> NSObject? {
        guard let mutable = object.mutableCopy() as? NSObject,
              KVCAccess.canGet(mutable, subdivisionKey)
        else { return nil }

        let value = NSNumber(value: steps)
        if !KVCAccess.set(mutable, subdivisionKey, value) {
            // CAMutableMeshTransform declares setSubdivisionSteps:, so the
            // selector-guarded set normally wins; fall back just in case.
            KVCAccess.forceSet(mutable, subdivisionKey, value)
        }
        return (mutable.copy() as? NSObject) ?? mutable
    }
}
