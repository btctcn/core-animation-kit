# core-animation-kit

Foundation libraries over a thin, runtime-only layer on top of private Core
Animation. Five products today:

- **PortalKit** — a typed Swift API over the private `_UIPortalView` /
  `CAPortalLayer`: replicate one view's content elsewhere without copying the
  hierarchy or snapshotting every frame.
- **CAFilterKit** — a typed wrapper over the private `CAFilter`
  (`colorMatrix`, `gaussianBlur`, `vibrance`, compositing `plusL`) plus an SDF
  alpha mask for blurred-edge cross-fades.
- **MeshKit** — an ergonomic wrapper over the private `CAMeshTransform`: build a
  `rows × columns` vertex grid from a deformation closure, control subdivision,
  animate it, and apply it to a `CALayer`. Ships ready-made deformers (bulge,
  pinch, wave, cylinder, droplet, fisheye).
- **RefractionMath** — pure CoreGraphics refraction profile for a rounded glass
  edge: bevel height, Snell's law and the inward displacement, with the edge
  anchored at zero for the mesh.
- **GlassKit** — a reconstruction of the iOS 26 "Liquid Glass" material on
  iOS 13+: portal + refraction mesh + edge blur + `colorMatrix` tint +
  chromatic aberration + SDF rim. Research/education; every private use is
  gated and there is an App Store–safe fallback.

All share **CAPrivate**, a package-internal target that owns all
`NSClassFromString` / KVC plumbing so it is not duplicated across libraries.
`CAPrivate` is **not** a product: consumers can only depend on the public
products, `RefractionMath`, or `GlassKit`.

> Technique described by the **Lazy Var** Telegram channel (`@lazy_var`). This
> is an independent clean-room implementation — see [Attribution](#attribution).

## Status

- `CAPrivate` — runtime class resolution, availability checks, guarded KVC
  (`package` access; not exported).
- `PortalKit` — `PortalView` container (never a subclass of the private class),
  KVC-proxied properties, transparent source attach, snapshot / App Store–safe
  mode, SwiftUI modifier, `AVPlayerLayerSupport` dirty-flag helper.
- `CAFilterKit` — `ColorMatrix4x5`, `LayerFilter`
  (`colorMatrix`, `gaussianBlur`, `vibrance`, experimental `variableBlur`),
  `CompositingFilter` (`plusL`, …), `DistanceMask` (rounded-rect SDF),
  `BackdropBlur` (the recommended blur path: `gaussianBlur` on a
  `CABackdropLayer` + alpha mask).
- `MeshKit` — `MeshTransform` (to/from modes, subdivision,
  `@_spi(MeshKitInternal) rawMeshObject`), `CALayer.meshTransform`,
  `MeshAnimation.keyframes`, `MeshDeformer` (bulge / pinch / wave / cylinder /
  droplet / fisheye). CoreAnimation/CoreGraphics only, so it builds and tests on
  macOS.
- `RefractionMath` — `RefractionParameters`, `Refraction.height/slope/angles`,
  `snellOffset` (the article formula) and `offset` (the mesh profile, anchored
  to zero at the silhouette). Pure CoreGraphics; tests on macOS.
- `GlassKit` — `GlassStyle`/`GlassTint`, `GlassView` (padded portal, refraction
  mesh, uniform + edge `BackdropBlur`, `colorMatrix` tint, three-pass
  chromatic aberration with `plusL`, SDF rim), `.glass(_:background:)` SwiftUI
  modifier, safe mode via `UIVisualEffectView`. `PortalKit` gained a
  `replicatedLayer` accessor so effects can attach to the replicated content.

Private API note: the libraries touch `_UIPortalView`, `CAFilter`,
`CABackdropLayer` and `CAMeshTransform`, resolved by name at runtime. Missing
classes degrade to a snapshot / no filter / flat layer instead of crashing.
**For App Store submission set `usesPrivateAPIs = false` / gate every filter on
`isAvailable`**; otherwise the private APIs carry the usual review risk. This is
research/education code, not a drop-in production component.

Deployment: `Package.swift` declares iOS 13 / macOS 13, but the Xcode 27
toolchain builds iOS with a **minimum of iOS 15** — the lower declaration is
honest only on older toolchains.

## Screenshots

All from the iPhone 18 Pro Max / iOS 27.2 simulator.

| `Examples/ChatEffects` — bubble gradient, live portal | Scrolled — the gradient slides under the bubbles |
| --- | --- |
| ![chat](Screenshots/chat-effects/chat_initial.png) | ![chat scrolled](Screenshots/chat-effects/chat_scrolled.png) |

| `Examples/HeroPortal` — portal hero, mid-transition | Classic snapshot hero, mid-transition |
| --- | --- |
| ![hero portal](Screenshots/hero-portal/hero_portal_mid.png) | ![hero snapshot](Screenshots/hero-portal/hero_snapshot_mid.png) |

| `Examples/PortalPiP` — live portal and frozen snapshot miniatures |
| --- |
| ![pip](Screenshots/portal-pip/pip_frames_a.png) |

`Examples/PortalPlayground`:

| Mode | Live portal | App Store–safe (snapshot) |
| --- | --- | --- |
| `matchesPosition = true` — "hole in the wall" | ![hole live](Screenshots/hole_live.png) | ![hole safe](Screenshots/hole_safe.png) |

| PiP (`matchesPosition = false`) | Reflection (`matchesTransform`) |
| --- | --- |
| ![pip](Screenshots/pip.png) | ![mirror](Screenshots/mirror.png) |

| `AVPlayerLayer` through a portal | CAFilterKit (`colorMatrix`, backdrop blur) |
| --- | --- |
| ![video](Screenshots/video.png) | ![filters](Screenshots/filters_on.png) |

`Examples/MeshPlayground` — MeshKit deformers and the safe path:

| Bulge | Cylinder | Fisheye |
| --- | --- | --- |
| ![bulge](Screenshots/mesh-playground/fullscreen-bulge.png) | ![cylinder](Screenshots/mesh-playground/cylinder.png) | ![fisheye](Screenshots/mesh-playground/fullscreen-fisheye.png) |

| From-mode (content inside a fixed outline) | Safe mode (no private API) |
| --- | --- |
| ![from-mode](Screenshots/mesh-playground/from-mode.png) | ![safe](Screenshots/mesh-playground/safe-mode.png) |

`Examples/GlassPlayground` — `GlassKit` over a high-frequency moving backdrop;
on iOS 26+ it sits next to the native `UIGlassEffect`:

| GlassKit (default) | Native `UIGlassEffect` side-by-side |
| --- | --- |
| ![glass](Screenshots/glass-playground/default.png) | ![native](Screenshots/glass-playground/native_side_by_side.png) |

| Refraction off | Refraction exaggerated (`blur 0`, W 30, H 40) |
| --- | --- |
| ![no refraction](Screenshots/glass-playground/refraction_off.png) | ![refraction](Screenshots/glass-playground/refraction_exaggerated.png) |

| Safe mode — system blur, no private API | Raw backdrop (glass hidden) |
| --- | --- |
| ![safe](Screenshots/glass-playground/safe.png) | ![backdrop](Screenshots/glass-playground/backdrop.png) |

At rest the portal and the snapshot render **pixel-identically**, and the mesh
safe path is pixel-identical to no mesh (see
[What is tested](#what-is-tested-what-is-not)).

## Architecture

```
CAPrivate                 internal target (not a product)
  PrivateClass            class names + availability
  PrivateUIView/Layer     runtime factories (alloc/init by name)
  KVCAccess               guarded KVC; forceSet for CAFilter's dictionary KVC

PortalKit                 product
  PortalConfiguration     flags mirroring _UIPortalView
  PortalView              UIView container; private instance pinned to bounds
  SnapshotOverlay         static fallback, captured after layout in a window;
                          hidden sources are drawn layer-by-layer
  AVPlayerLayerSupport    infinite dirty-flag animation helper
  PortalView+SwiftUI      PortalViewRepresentable + .portal(to:)

CAFilterKit               product
  ColorMatrix4x5          4×5, row-major
  LayerFilter             runtime CAFilter factories + apply(to:)
  CompositingFilter       plusL / plusD / sourceOver / multiply
  DistanceMask            rounded-rect signed-distance alpha mask
  BackdropBlur            gaussianBlur on CABackdropLayer + mask (main path)

MeshKit                   product
  MeshBuilder             grid → vertices/faces (pure geometry, macOS-tested)
  CAMeshBridge            runtime CAMeshTransform factory + subdivision
  MeshTransform           to/from modes, gating, CALayer.meshTransform (KVC)
  MeshAnimation           CAKeyframeAnimation over same-topology meshes
  MeshDeformer            bulge / pinch / wave / cylinder / droplet / fisheye

RefractionMath            product
  RefractionParameters    W, H, T₀, p, n₁, n₂
  Refraction              bevel height/slope, incident/refracted angles,
                          Snell offset, rim-anchored mesh offset

GlassKit                  product (UIKit-only, empty on macOS)
  GlassStyle / GlassTint  parameters, the Regular 4×5 matrix
  RefractionField         rounded-rect SDF → inward displacement
  GlassRefraction         from-mode mesh over a padded portal canvas
  GlassRim                SDF alpha image of the contour highlight
  GlassView               the compositor + App Store–safe path
  GlassView+SwiftUI       GlassViewRepresentable, .glass(_:background:)
```

A portal is a **container**: `PortalView` creates an `_UIPortalView` lazily and
pins it to its bounds. Every public property is stored on the container and
pushed into the private instance through KVC; it is never a subclass.

## Usage

### PortalKit (UIKit)

```swift
import PortalKit

let portal = PortalView(sourceView: card)
portal.matchesPosition = true          // "hole in the wall"; false = PiP
portal.hidesSourceView = false
portal.frame = someFrame
view.addSubview(portal)
```

A detached source is attached to the portal at `alpha = 0` and shown only
through it, because `CAPortalLayer` cannot composite a source that is not in
the render tree. A source that already lives in the hierarchy (a full-screen
background for `matchesPosition = true`) is used as is — that is the
"hole in the wall" setup: the portal samples the fragment of the background
that lines up with its window position.

SwiftUI:

```swift
Color.clear
    .frame(width: 160, height: 160)
    .portal(to: sourceView, configuration: .init(matchesPosition: true))
```

Safe mode (static snapshot, no private class touched):

```swift
let portal = PortalView(sourceView: source,
                        configuration: .init(usesPrivateAPIs: false))
```

### PortalKit (AVPlayerLayer)

```swift
AVPlayerLayerSupport.enable(in: videoView)   // dirty-flag each frame
```

See the honest note in [What is tested](#what-is-tested-what-is-not).

### CAFilterKit

```swift
import CAFilterKit

if let sepia = LayerFilter.colorMatrix(.sepia(intensity: 0.9)) {
    sepia.apply(to: layer)
}

// Recommended blur path: backdrop layer + alpha mask.
let mask = DistanceMask.roundedRect(size: size, cornerRadius: 16, feather: 28)
if let blur = BackdropBlur.makeLayer(size: size, radius: 12, mask: mask) {
    layer.addSublayer(blur)
}

CompositingFilter.plusL.apply(to: layer)      // layer.compositingFilter = "plusL"
```

`variableBlur` is provided but marked experimental: on iOS 27 its mask is
interpreted unreliably (pixel-identical output was observed). Prefer
`gaussianBlur` + `DistanceMask`.

### MeshKit

```swift
import MeshKit

// To-mode: move the geometry, the content stretches with it.
let bulge = MeshTransform.deformingGeometry(rows: 16, columns: 16) {
    MeshDeformer.bulge(radius: 0.6, amount: 0.6)($0)
}?.withSubdivision(1)

layer.meshTransform = bulge

// From-mode: fixed outline, content slides inside (refraction-style).
let refract = MeshTransform.deformingContent(rows: 16, columns: 16) {
    MeshDeformer.wave(axis: .horizontal, amplitude: 0.15, frequency: 2.2)($0)
}

// Animate meshes that share the same rows×columns topology.
let frames = (0...24).map { i -> MeshTransform? in
    let pulse = sin(CGFloat(i) / 24 * .pi)
    return MeshTransform.deformingGeometry(rows: 16, columns: 16) {
        MeshDeformer.bulge(radius: 0.5, amount: 0.1 + 0.55 * pulse)($0)
    }
}.compactMap { $0 }
let animation = MeshAnimation.keyframes(frames, duration: 2)
animation.repeatCount = .infinity
layer.add(animation, forKey: "pulse")
```

Coordinates are normalized like `anchorPoint` (`(0,0)` top-left, `(1,1)`
bottom-right). The private `CAMeshVertex` is **40 bytes** —
`{CGPoint from; CAPoint3D to}`, with a 3D destination (`z = 0` in the plane) —
so a 2D `to` misaligns the array and shatters the render. `w` face weights are
left at their default zero. Set `meshTransform.usesPrivateAPIs = false` (or
don't assign a mesh) for the App Store–safe flat path.

### RefractionMath

```swift
import RefractionMath

let parameters = RefractionParameters()          // W 19, H 22, T₀ 49, p 2.7, n 1.5
Refraction.snellOffset(distance: 6, parameters: parameters)  // ≈ 17 pt
Refraction.offset(distance: 6, parameters: parameters)       // same, inside the bevel
Refraction.offset(distance: 0, parameters: parameters)       // 0 — silhouette anchor
```

The article formula has a vertical tangent at the silhouette, so `snellOffset`
tends to a large finite limit there (≈55 pt for the reference parameters).
`offset` is the profile the mesh uses: it equals `snellOffset` from
`rimBlend` (0.5 pt) inward and ramps to 0 on the contour, so the outer mesh
ring never leaves the shape.

### GlassKit

```swift
import GlassKit

let glass = GlassView(style: GlassStyle(), backgroundSource: backdropView)
glass.frame = CGRect(x: 40, y: 80, width: 300, height: 180)
view.addSubview(glass)   // backdropView must sit behind it in the hierarchy

// SwiftUI: the same pane over a backdrop UIView.
background
    .glass(GlassStyle(cornerRadius: 28), background: backdropView)

// App Store–safe: system blur + tint, no private class touched.
var safe = GlassStyle()
safe.usesPrivateAPIs = false
```

A `GlassView` is a visual layer (`isUserInteractionEnabled = false` by
default). The backdrop portal is padded by `GlassStyle.portalPadding` so the
blur kernel never samples empty space at the silhouette. The refraction mesh is
attached to `PortalView.replicatedLayer` — the backing layer that carries the
replicated content. Attaching it to an ancestor (including the `PortalView`
container) does **not** warp the portal; on iOS 27.2 a mesh on the container
layer blanked the whole view (see the negative result below).

## Running the example

```bash
brew install xcodegen
cd Examples/PortalPlayground
xcodegen generate
open PortalPlayground.xcodeproj
```

Modes: Hole, PiP, Mirror, Video, Filters. Toggle **Safe mode** for the
snapshot path, **Freeze animations** for deterministic screenshots. Scripted
launch arguments (read through `UserDefaults`):

```bash
xcrun simctl launch <UDID> com.coreanimationkit.PortalPlayground \
  -mode hole -safe 1 -pause 1
# also: -mode pip|mirror|video|filters, -pan 0.5, -workaround 0, -filters 0
```

### Demo apps

Four standalone XcodeGen apps in `Examples/`, each depending on `../..`:

| Demo | Shows | Launch arguments |
| --- | --- | --- |
| `ChatEffects` | Telegram-style bubble gradient: two hidden full-screen gradients at `alpha = 0`, each bubble is a `PortalView(matchesPosition: true)` — the bubble samples the gradient at its window position and slides over it while scrolling | `-safe 1`, `-scroll <pt>`, `-chrome 0`, `-dump <label>` |
| `HeroPortal` | Hero push/pop with a portal mirroring the full-size destination image (`matchesTransform` not needed — the hero is a view transform animated frame by frame); toggle to a classic snapshot hero | `-mode portal\|snapshot`, `-freeze <0..1>`, `-duration <s>`, `-auto push\|pop`, `-safe 1`, `-chrome 0` |
| `PortalPiP` | Mini-player over a plain frame-decoding video view (no `AVPlayerLayer`) next to the safe-mode snapshot miniature; optional `AVPlayerLayer` source with the dirty-marker toggle | `-mode both\|portal\|snapshot`, `-source frames\|player`, `-workaround 0\|1`, `-chrome 0`, `-dump <label>` |
| `MeshPlayground` | Checkerboard/text/SF-Symbol content under a `MeshTransform`: switch bulge/pinch/wave/cylinder/droplet/fisheye, to/from mode, subdivision 0/1/2/auto, safe mode (flat), and a pulsing-bulge `MeshAnimation` | `-deformer bulge`, `-radius`, `-amount`, `-subdivision`, `-content 0\|1`, `-safe 0\|1`, `-animate 0\|1`, `-rows`, `-chrome 0` |
| `GlassPlayground` | Moving gradient + grid backdrop under `GlassView`: sliders for corner radius, W/H/T₀/p/n/blur; toggles for refraction, chromatic aberration, rim, regular tint, safe mode, and — on iOS 26+ — a side-by-side native `UIGlassEffect` | `-pause 1`, `-refraction 0`, `-aberration 0`, `-rim 0`, `-tint 0`, `-safe 1`, `-native 1`, `-hideglass 1`, `-corner`, `-W`, `-H`, `-T`, `-p`, `-ior`, `-blur`, `-chrome 0` |

```bash
cd Examples/ChatEffects && xcodegen generate && open ChatEffects.xcodeproj
# identical for HeroPortal, PortalPiP, MeshPlayground and GlassPlayground
```

The demos dump a small layout probe to the app's `Documents`; the two scripts
below compare it with simulator screenshots:

```bash
Examples/ChatEffects/tools/verify_probe.py <shot.png> <chat_probe.json>    # bubble colour vs window position
Examples/PortalPiP/tools/verify_pip.py <a.png> <b.png> <pip_probe.json>    # live vs frozen miniature
```

`-freeze` holds the transition at a deterministic progress for a screenshot
(the transition context is intentionally never completed).

## What is tested, what is not

Real runs on Xcode 27.2 / Swift 6.4.2, iOS 27.2 simulator (iPhone 18 Pro Max).

**Unit tests**

- `swift test` (macOS): **53/53** — CAPrivate 4 (KVC round-trip, unknown key
  no-op, class resolution), CAFilterKit 12 (`ColorMatrix4x5` identity/scale/
  sepia/concatenation, `DistanceMask` size/gradient/sign, compositing),
  MeshKit 14 (grid counts, face-index invariants, struct-layout guard, deformer
  topology + finiteness, factory/layer round-trip, safe-mode clear,
  subdivision, keyframes), RefractionMath 10, GlassKit 13
  (`RefractionField`/mesh displacement, rim falloff, style defaults).
- iOS simulator (`xcodebuild test -scheme core-animation-kit-Package`):
  **74/74** — PortalKit 9 (including `replicatedLayer`), MeshKit 14,
  CAPrivate 4, CAFilterKit 14 (including `inputColorMatrix` and `inputRadius`
  actually reaching `CAFilter`), RefractionMath 10, GlassKit 23 (9 view tests:
  three-pass stack, safe path, no-source, rim/tint toggles, mode switching,
  content and corner radius).
- iOS builds: `xcodebuild -scheme
  GlassKit|RefractionMath|MeshKit|PortalKit|CAFilterKit` for the iOS Simulator
  — **BUILD SUCCEEDED**; demo apps — **BUILD SUCCEEDED**.

**Simulator checks (screenshots above)**

- `matchesPosition = true` hole mode: bubbles sample the background gradient and
  scroll across it (live portal and snapshot variants).
- `matchesPosition = false` PiP: over 0.7 s the **live** portal region changed
  in **32.9%** of pixels; the **snapshot** (safe mode) region changed in
  **0.0%** — the intended live-vs-static difference.
- Portal vs snapshot **at rest**: pause both at a deterministic static layout
  and diff the stage — **0 / 1,344,000 pixels differ** (max channel delta 2).
- CAFilterKit: `colorMatrix` sepia visibly applied; with filters on vs off the
  pattern tile differs in **22.6%** of pixels (backdrop blur + tint active).
- `matchesTransform = true` reflection mode renders transformed content through
  the portal.

**Phase C demos (real runs)**

- **ChatEffects, hole-in-the-wall:** 27 probe points inside bubbles match the
  hidden source gradient at the same window point — mean max channel delta
  **0.7/255**, worst **1.2/255** (at rest and after a 300 pt scroll). After
  scrolling, all **8/8** bubbles visible in both frames changed colour
  (Δ 34–71/255): the gradient is anchored to the window, not the bubble, with no
  `contentOffset` bookkeeping.
- **ChatEffects, safe mode:** identical to the portal at rest (0.7/255), but
  after scrolling the mean delta grows to **49/255** — the static snapshot keeps
  its capture-time crop, which is the intended comparison.
- **HeroPortal:** push and pop complete and restore the real views. Frozen at
  45% both modes place the hero at the same geometry; high-frequency edge energy
  in the hero region is **10.02 (portal)** vs **1.08 (upscaled snapshot)** —
  ≈9×, matching the difference visible on the fine dot grid.
- **PortalPiP:** two frames 0.7 s apart — plain-view source: portal **41.0%**
  of miniature pixels changed, snapshot **0.0%**. `AVPlayerLayer` source: portal
  **40.6%** (dirty marker on) / **40.8%** (off), snapshot **0.0%**.
- **Safe-mode fallback fixed:** a hidden (`alpha = 0`) source used to produce a
  blank `snapshotView`; hidden sources are now rendered layer-by-layer, while
  visible sources take a view snapshot (so `AVPlayerLayer` content is captured).
  PortalPlayground still builds and its safe mode renders.

**Phase D — MeshKit (real runs)**

- `CAMeshTransform` **does resolve** on the iOS 27.2 simulator: the factory,
  `CAMutableMeshTransform` subdivision and `CALayer.meshTransform` KVC all
  round-trip, and no MeshKit test skipped.
- **The real `CAMeshVertex` is 40 bytes** — `{CGPoint from; CAPoint3D to}`, a 2D
  source and a **3D** destination — read back from the ObjC type encoding
  (`{CAMeshVertex={CGPoint=dd}{CAPoint3D=ddd}}`). A 2D `to` (32 bytes)
  misaligns every following vertex and produces a shattered render; caught by
  screenshot and now guarded by a struct-layout unit test.
- Safe path is **pixel-identical to no mesh**: stage-only frames,
  **0 / 3,785,760** pixels differ (max channel delta 0).
- Live deformation vs flat: bulge **36.3%**, fisheye **50.0%** of stage pixels
  differ. Animation: two frames 0.6 s apart differ in **15.1%** — the keyframe
  animation runs.
- Every deformer preserves topology (same vertex/face counts) and stays finite;
  subdivision 0 / 1 / auto all render.

**Phase E — GlassKit (real runs)**

- **Spike:** the reference case reproduces the article: `z(6) = 18.66 pt`,
  `θ₁ = 38.8°`, `θ₂ = 24.7°`, `offset(6) = 16.998 pt` (tolerance 0.1);
  `offset` is anchored at 0 on the silhouette and non-increasing from the rim
  blend to the edge width.
- **Mesh placement is load-bearing:** `CAMeshTransform` must go on
  `PortalView.replicatedLayer`. On iOS 27.2 a mesh on the `PortalView`
  container or on a wrapper view did **not** warp the replicated content, and a
  mesh on the container layer **blanked the view white**. The same mesh on the
  replicated layer renders and warps correctly.
- **Tint must be applied once.** Folding the Regular matrix into each
  aberration channel stacked its +0.13 bias three times and washed the glass
  out (panel mean 205/195/153 vs the 141/129/85 backdrop). Applying it once to
  the composite gives 147/136/93.
- **Pixel diffs** (panel crop 960×570 = 547,200 px, AE at 2% fuzz): glass vs
  hidden glass **84.6%**; refraction on/off **10.0%** (**26.6%** with
  exaggerated W 30 / H 40 and blur 0); rim on/off **10.3%**; tint on/off
  **47.8%**; safe vs private **96.5%**; chromatic aberration on/off **0.3%**
  at the default blur (**22.8%** of pixels differ at all with no fuzz; **3.4%**
  at 2% fuzz in the exaggerated case). The aberration diff image is a red/blue
  fringe along the contour and around high-contrast dots, as expected.
- **Safe mode** is a `UIVisualEffectView` plus a tint: it renders with no
  portal/mesh/filter and never crashes (unit test + screenshot).
- **Native comparison:** on the iOS 27.2 simulator the native `UIGlassEffect`
  blurs the whole surface more than the reconstruction and has a thinner rim.
  The side-by-side is qualitative; **no pixel parity is claimed**.

**Not verified / negative results**

- **`AVPlayerLayer` frozen-frame bug did not reproduce on iOS 27.2.** With the
  dirty-flag helper *disabled*, the portal still showed live video (two frames
  0.7 s apart differed in ~31%, same as with the helper enabled). Re-checked in
  `Examples/PortalPiP`: **40.6%** with the marker vs **39.8%** without — within
  noise. The `AVPlayerLayerSupport` helper is provided for OS versions where the
  portal freezes, but its effect is **unverified in this environment** — treat
  the freeze as version-dependent.
- The hero transition is not interactive (no gesture-driven dismissal) and was
  only measured on the simulator; its timing/perf on a device is untested. The
  frame-decoding PiP source is a demo helper, not a production video pipeline.
- `variableBlur`: experimental, unreliable on iOS 27 (see above).
- Only the simulator was used; **no physical devices**, and no iOS 13/16
  matrix. `matchesAlpha = true` is exposed but the demo keeps it off because a
  detached source is attached at `alpha = 0`, which the mirrored alpha would
  inherit.
- **MeshKit performance is not measured.** The ≈290 ns/vertex commit and
  ≈1.2 ms 64×64 rebuild figures are quoted from the article, not reproduced
  here.
- MeshKit `z`/`depthNormalization` is left at the planar default (`z = 0`,
  `"none"`); non-zero depth and other normalization strings are unverified. The
  face `w` weights are left at zero (documented default) and not explored.
- The bundled deformers are simple, self-defined closures; only topology and
  finiteness are asserted — their exact shapes are a design choice, not a port
  of a reference.
- App Store review behavior is not tested (private APIs).
- **GlassKit parity with native Liquid Glass is not pixel-verified.** The
  reconstruction follows the article's model (portal + mesh + `colorMatrix`
  tint + blur + `plusL` aberration + SDF rim), but the native look on the
  simulator is noticeably blurrier and has a subtler rim; the defaults were
  tuned qualitatively (base blur 0.6×, edge blur 1.4× `blurRadius`).
- The rim is a generated SDF alpha image, **not** the private
  `vibrantColorMatrix` filter named in the article. That filter was not used or
  probed for availability.
- Refraction/aberration/blur/tint performance is **not measured**; the
  playground is a simulator-only visual demo.
- Only iOS 27.2 simulator runs exist: no device runs, no iOS 13/16/26 matrix.
  `GlassKit` declares iOS 13 but the Xcode 27 toolchain builds a minimum of
  iOS 15 (see the deployment note).
- The chromatic-aberration channel scales (1.08 / 1.0 / 0.92) and the rim
  strength are design choices, not fitted to native.
- Mesh subdivision is fixed at 1 with a ≈4 pt grid; other subdivisions and
  grid densities are not evaluated visually.

## Attribution

The techniques are explained by the **Lazy Var** Telegram channel
(`@lazy_var`). This repository reuses no code from existing projects; see
`CONTRIBUTING.md` for the clean-room rule.

## License

MIT — see [LICENSE](LICENSE).
