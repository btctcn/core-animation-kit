# Contributing

## Build & test

```bash
# If xcode-select points at Command Line Tools, select Xcode's toolchain first:
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

# macOS tests: CAPrivate + CAFilterKit + MeshKit + RefractionMath + GlassKit
# (PortalKit and GlassView compile to empty modules on macOS; their tests are
# UIKit-only).
swift test

# iOS builds
xcodebuild -scheme PortalKit -destination 'generic/platform=iOS Simulator' build
xcodebuild -scheme CAFilterKit -destination 'generic/platform=iOS Simulator' build
xcodebuild -scheme MeshKit -destination 'generic/platform=iOS Simulator' build
xcodebuild -scheme RefractionMath -destination 'generic/platform=iOS Simulator' build
xcodebuild -scheme GlassKit -destination 'generic/platform=iOS Simulator' build

# iOS tests (PortalKit KVC round-trip, safe mode, CAFilter inputs) on a
# simulator — pick a booted/available device id from `xcrun simctl list`:
xcodebuild test -scheme core-animation-kit-Package \
  -destination 'platform=iOS Simulator,id=<UDID>'
```

The demo is generated from `Examples/PortalPlayground/project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen); the `.xcodeproj` is not
committed.

## Ground rules

- **Private classes are runtime-only.** `_UIPortalView`, `CAFilter`,
  `CABackdropLayer` are resolved by name through `CAPrivate`; never link a
  private symbol and never add a private header.
- **Every private-API use is gated** by `PortalConfiguration.usesPrivateAPIs`
  (or `LayerFilter.isAvailable` / `BackdropBlur.isAvailable` in CAFilterKit).
  The App Store–safe path must keep working when new effects are added.
- **CAPrivate stays internal.** It is a target, not a product; its API uses
  Swift `package` access, so consumers cannot import it. Public products expose
  only Swift/UIKit types.
- **UIKit code lives behind `#if canImport(UIKit)`** so the package still builds
  and `swift test` runs on macOS.
- **`CAFilter` inputs are KVC, not properties.** It keeps them in a dictionary
  and does not answer `setInput…:` selectors; use `KVCAccess.forceSet` for those
  keys, not the selector-guarded `set`.
- **Blur path:** use `gaussianBlur` on a `CABackdropLayer` with an alpha mask
  (`BackdropBlur` + `DistanceMask`). `variableBlur` was unreliable on iOS 27.
- **Mesh vertex layout is ABI.** The private `CAMeshVertex` is 40 bytes —
  `{CGPoint from; CAPoint3D to}` (2D source, **3D** destination). Keep
  `MeshVertex`/`MeshFace` byte-identical to the ObjC encodings; the
  struct-layout test guards this. A 2D `to` misaligns the array and shatters
  the render.
- **Mesh private use is gated** by `MeshTransform.isAvailable` and the
  instance's `usesPrivateAPIs`; `CALayer.meshTransform` assignment is a no-op in
  the safe path.
- **A portal only warps on `PortalView.replicatedLayer`.** The replicated
  content is composited into the private portal's backing layer; a mesh on the
  `PortalView` container or an ancestor does not reach it, and on iOS 27.2 a
  mesh on the container layer blanked the view. Attach refraction meshes to
  `replicatedLayer` and keep them behind the private-API gate.
- **Apply a tint colour matrix once.** With three chromatic-aberration passes
  summed by `plusL`, folding the matrix into every channel stacks its bias three
  times and washes the glass out; put isolations on the channels and the tint on
  the composite.
- **The mesh boundary is anchored.** Use `Refraction.offset` (zero on the
  silhouette), not `snellOffset` at `d = 0`; the pure formula has a vertical
  tangent there.
- Every piece of pure math (color matrices, distance masks) needs a unit test
  with a worked example; private-API tests skip when the class is unavailable.

## Licensing & attribution

New contributions are MIT and must be original — this is a clean-room
implementation. The techniques are described by the **Lazy Var** Telegram
channel (`@lazy_var`); do not paste code from unlicensed repositories.
