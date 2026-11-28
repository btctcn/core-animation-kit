import QuartzCore

/// Helpers for animating `CALayer.meshTransform`.
public enum MeshAnimation {

    /// A keyframe animation over a sequence of meshes.
    ///
    /// All frames must share the same topology (`rows × columns`) — Core
    /// Animation interpolates vertex positions, not the grid shape. Build them
    /// with the same `rows`/`columns` and vary only the deformation.
    ///
    /// Frames whose `usesPrivateAPIs` is `false` carry no private object and
    /// are dropped; if that leaves no frames the animation is empty.
    public static func keyframes(
        _ frames: [MeshTransform],
        duration: CFTimeInterval
    ) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "meshTransform")
        animation.values = frames
            .filter { $0.usesPrivateAPIs }
            .map { $0.raw as Any }
        animation.duration = duration
        animation.calculationMode = .linear
        return animation
    }
}
