// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "core-animation-kit",
    platforms: [
        .iOS(.v13),
        .macOS(.v13),
    ],
    products: [
        // Consumers pick only what they need, e.g.:
        //   .product(name: "PortalKit", package: "core-animation-kit")
        .library(name: "PortalKit", targets: ["PortalKit"]),
        .library(name: "CAFilterKit", targets: ["CAFilterKit"]),
        .library(name: "MeshKit", targets: ["MeshKit"]),
        .library(name: "RefractionMath", targets: ["RefractionMath"]),
        .library(name: "GlassKit", targets: ["GlassKit"]),
    ],
    targets: [
        // Shared, package-internal runtime access to private Core Animation /
        // UIKit classes. Deliberately NOT a product: only the libraries in this
        // package link it, so the private-class plumbing is not duplicated.
        .target(name: "CAPrivate"),

        // UIKit-only; compiles to an empty module on macOS so `swift test`
        // still builds the whole package on a Mac.
        .target(name: "PortalKit", dependencies: ["CAPrivate"]),

        // CoreGraphics/QuartzCore only, so it builds and tests on macOS too.
        .target(name: "CAFilterKit", dependencies: ["CAPrivate"]),

        // CoreAnimation/CoreGraphics only (no UIKit), so it builds and tests
        // on macOS. Wraps the private CAMeshTransform.
        .target(name: "MeshKit", dependencies: ["CAPrivate"]),

        // Pure CoreGraphics: the glass refraction profile (bevel height,
        // Snell's law, edge displacement). No UIKit, so it tests on macOS.
        .target(name: "RefractionMath"),

        // The Liquid Glass backport: portal + mesh + CAFilter on top of the
        // three libraries above. UIKit-only; empty on macOS.
        .target(
            name: "GlassKit",
            dependencies: ["CAPrivate", "PortalKit", "CAFilterKit", "MeshKit", "RefractionMath"]
        ),

        .testTarget(name: "CAPrivateTests", dependencies: ["CAPrivate"]),
        .testTarget(name: "PortalKitTests", dependencies: ["PortalKit"]),
        .testTarget(name: "CAFilterKitTests", dependencies: ["CAFilterKit"]),
        .testTarget(name: "MeshKitTests", dependencies: ["MeshKit"]),
        .testTarget(name: "RefractionMathTests", dependencies: ["RefractionMath"]),
        .testTarget(name: "GlassKitTests", dependencies: ["GlassKit"]),
    ]
)
