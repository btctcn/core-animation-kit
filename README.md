# core-animation-kit

Foundation libraries over a thin, runtime-only layer on top of private Core
Animation. Two products today:

- **PortalKit** — a typed Swift API over the private `_UIPortalView` /
  `CAPortalLayer`: replicate one view's content elsewhere without copying the
  hierarchy or snapshotting every frame.
- **CAFilterKit** — a typed wrapper over the private `CAFilter`
  (`colorMatrix`, `gaussianBlur`, `vibrance`, compositing `plusL`) plus an SDF
  alpha mask for blurred-edge cross-fades.

Both share **CAPrivate**, a package-internal target that owns all
`NSClassFromString` / KVC plumbing so it is not duplicated across libraries.
`CAPrivate` is **not** a product: consumers can only depend on `PortalKit` /
`CAFilterKit`.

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

Private API note: the libraries touch `_UIPortalView`, `CAFilter` and
`CABackdropLayer`, resolved by name at runtime. Missing classes degrade to a
snapshot / no filter instead of crashing. **For App Store submission set
`usesPrivateAPIs = false` / gate every filter on `isAvailable`**; otherwise the
private APIs carry the usual review risk. This is research/education code, not
a drop-in production component.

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

At rest the portal and the snapshot render **pixel-identically** (see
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

Three standalone XcodeGen apps in `Examples/`, each depending on `../..`:

| Demo | Shows | Launch arguments |
| --- | --- | --- |
| `ChatEffects` | Telegram-style bubble gradient: two hidden full-screen gradients at `alpha = 0`, each bubble is a `PortalView(matchesPosition: true)` — the bubble samples the gradient at its window position and slides over it while scrolling | `-safe 1`, `-scroll <pt>`, `-chrome 0`, `-dump <label>` |
| `HeroPortal` | Hero push/pop with a portal mirroring the full-size destination image (`matchesTransform` not needed — the hero is a view transform animated frame by frame); toggle to a classic snapshot hero | `-mode portal\|snapshot`, `-freeze <0..1>`, `-duration <s>`, `-auto push\|pop`, `-safe 1`, `-chrome 0` |
| `PortalPiP` | Mini-player over a plain frame-decoding video view (no `AVPlayerLayer`) next to the safe-mode snapshot miniature; optional `AVPlayerLayer` source with the dirty-marker toggle | `-mode both\|portal\|snapshot`, `-source frames\|player`, `-workaround 0\|1`, `-chrome 0`, `-dump <label>` |

```bash
cd Examples/ChatEffects && xcodegen generate && open ChatEffects.xcodeproj
# identical for HeroPortal and PortalPiP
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

- `swift test` (macOS): **14/14** — CAPrivate KVC round-trip (bool/object,
  unknown key no-op, class resolution), `ColorMatrix4x5` identity/scale/sepia,
  `DistanceMask` size/gradient/sign, compositing filter assignment.
- iOS simulator (`xcodebuild test -scheme core-animation-kit-Package`):
  **24/24** — PortalKit 8 (availability, KVC round-trip written *into*
  `_UIPortalView`, source attach + binding, safe mode creates no private view,
  safe mode captures a hidden source, mode switching rebuilds, AV dirty
  marker), CAPrivate 4, CAFilterKit 12
  (including `inputColorMatrix` and `inputRadius` actually reaching `CAFilter`).
- iOS builds: `xcodebuild -scheme PortalKit` and `-scheme CAFilterKit` for the
  iOS Simulator — **BUILD SUCCEEDED**; demo app — **BUILD SUCCEEDED**.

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
- App Store review behavior is not tested (private APIs).

## Attribution

The techniques are explained by the **Lazy Var** Telegram channel
(`@lazy_var`). This repository reuses no code from existing projects; see
`CONTRIBUTING.md` for the clean-room rule.

## License

MIT — see [LICENSE](LICENSE).
