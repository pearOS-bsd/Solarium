# The glass of Control Center (macOS 26.7.2, x86_64, GPU Mac VM, 2026-11-28)

Where the material of the real Control Center comes from, so that pearOS' Control Center (`apps/controlcenter-cocoa`) and every other program take it from the same place instead of carrying numbers of their own.

## The real panel (`tools/layer-dump`, injected into `/System/Library/CoreServices/ControlCenter.app`)
* Window `ControlCenterApp.ModuleWindow` (an `NSWindow`), level 22, 656 x 964; content `NSHostingView<_ModuleWindowFrameView>` (SwiftUI).
* Behind the modules: `ControlCenterApp.BentoBackdrop` (the app's own layer) with a `variableBlur` (radius 1.5, mask = a sublayer `mask`, 344 x 506, radius 40, blurred by a `gaussianBlur` of 20).
* The modules: ONE `SwiftUI.SDFLayer` of 304 x 496 (the union of all module shapes: SwiftUI's `GlassEffectContainer`), `CABackdropLayer` with the filter `glassBackground`: InnerRefractionAmount -80, InnerRefractionHeight 20, OuterRefractionAmount 9.996, OuterRefractionHeight 4.998, RefractionOpacity 0.1525, BlurRadius 4, FaceColorMatrixWhite 0.8, Black 0.125, Saturation 1.3, BleedAmount 0, ShadowAmount 75, ShadowHeight 56; labels and glyphs through `vibrantColorMatrix` filters.
* The "Edit Controls" pill: its own `SDFLayer` 94 x 24, radius 12: InnerRefractionAmount -60, Height 7.5, OuterRefractionAmount 1.7136, Height 0.8568, RefractionOpacity 0.1525, BlurRadius 4, Face 0.8 / 0.125 / 1.3.

## The system variant
SwiftUI has private glass variants, `SwiftUI.Material._GlassVariant` (exported getters of the dyld cache's SwiftUI): `regular clear dock appIcons widgets text avplayer facetime controlCenter notificationCenter monogram bubbles sidebar abuttedSidebar inspector focusBorder carplayUltra`, with modifiers `subvariant`, `contentLensing`, `forceSubdued`, `forceScrim`, `excludingShadow`, `boostWhitePoint`, `sharpTinting`, `focusOffset`, `highlightAngle`, `contentHidden` and an `InteractionState` (idle, rollover, pressed, deeplyPressed, disabled).
AppKit's `NSGlassEffectView` exposes the same as private properties: `_variant` (integer), `_subvariant`, `_interactionState`, `_subduedState`, `_scrimState`, `_contentLensing`, `_adaptiveAppearance`, `_groupIdentifier`.

`tools/layer-dump/variant-probe.m` (NSGlassEffectView in a window, dark appearance like the Mac VM):

| size | variant | inner amount / height | refraction opacity | face white / black / sat | blur |
|---|---|---|---|---|---|
| 304 x 496 r 31.5 | 0 (default) | -60 / 20 | 0 | 0.6 / 0.2 / 1 | 4 |
| 304 x 496 r 31.5 | **9** | **-80** / 25 | **0.1525** | 0.8 / 0.05 / 1 | 10 |
| 94 x 24 r 12 | 0 | -19.2 / 6 | 0 | 0.5 / 0.1 / 1 | 2 |
| 94 x 24 r 12 | **9** | **-60 / 7.5** | **0.1525** | 0.8 / 0.05 / 1 | 5 |

Variant 9 is the only one of 0..40 with the real panel's refraction (and its face white 0.8); the pill matches exactly.  **Variant 9 = Control Center.**  Still different from the real panel: face black 0.125 and saturation 1.3, the outer refraction, the blur radius: none of `_contentLensing`, `_adaptiveAppearance`, `_subduedState`, `_scrimState`, `_interactionState`, `style` or the appearance (Aqua, DarkAqua, Vibrant*) gives them; they come from the SwiftUI side (the container and the variant's modifiers): open.  Plain SwiftUI `.glassEffect(.regular)` gives yet other values (-51.2 / 16, face 0.5).

## How pearOS uses it
`apps/controlcenter-cocoa/CCModuleWindow.m`: the panel and the Edit Controls gallery are `NSWindow`s (like the real one) and every glass shape is an `NSGlassEffectView` with `_variant` 9: the numbers come from AppKit / SwiftUI / DesignLibrary / QuartzCore, on the Mac from Apple's, on pearOS from the frameworks that provide `NSGlassEffectView` (the Mac's from the cache today; Solarium's own AppKit side later, which must keep the same variant table).  The program no longer carries a list of glassBackground values (the old `CCGlass.m` was removed).

## Why pearOS drew the pre-Solarium material (2026-11-28)
* The panel on pearOS had a `CABackdropLayer` with two filters (atoms 280, 627: blur and saturation, the old visual-effect material) and no `glassBackground`, no SDF layers.
* Not Metal: our ControlCenter on the Mac with `nometal.dylib` (MTLCreateSystemDefaultDevice nil, MTLCopyAllDevices empty) still has 12 `SDFElementLayer`, `SDFLayer`s and 24 `glassBackground` backdrops (layer dump).  Not the accessibility settings (Reduce Transparency etc. are 0 on both).
* The cause: Solarium is a system feature flag.  `+[AAFeatureFlags isSolariumEnabled]` is 1 on the Mac, 0 on pearOS: the lab VM had no `/System/Library/FeatureFlags` (os_feature_enabled() turns every flag off without it).  `macdeps/feature-flags.sh` copies the owner's Mac's flags (Apple files: cache disk only, never a repository); with them installed the panel sends the Mac's structure: 12 SDF element layers, 13 backdrops, `glassBackground` x12.
* Next: WindowServer renders the SDF glass (QuartzCore's own glass shaders through the Metal helper).
