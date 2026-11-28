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

## QuartzCore's glass shaders (default.metallib of QuartzCore, macOS 26.7.2; AIR metadata read with llvm-dis)
The render server draws `glassBackground` with `CA::OGL::GlassBackgroundFilter::render` and these functions (variants `_lpf` / `_lph`: float / half precision):
* `sdf_filter_vert_lpf`: vertex inputs position (float4, location 0), sdf_uv (float2, 1), src_uv (float2, 2); buffer 2 `mvp_matrix` (float4x4), buffer 3 `texmat` (unused); outputs position, sdf_uv, src_uv.
* `glass_background_sdf_lpf` (and `_no_bleed`, and non-SDF `glass_background_lpf`): texture 3 `source_texture` (the backdrop, sampled with a constant sampler), buffer 1 a 320-byte struct = `SdfFragmentUniforms sdf` (48 bytes: float4 arg, tr, arg2) + `GlassBackgroundUniforms glass` (272 bytes), buffer 6 `edr_scale` (float).
* `GlassBackgroundUniforms`: float4 displacement_mat @0; floats inner_refraction_amount @16, inner_refraction_inv_height @20, outer_refraction_amount @24, outer_refraction_inv_height @28, refraction_threshold0/1 @32/36, blur_radius @40, edge_bleed_blur_radius @44, edge_bleed_amount @48, edge_bleed_inv_height @52, shadow_amount @56, shadow_inv_height @60; float2 shadow_offset @64; shadow_blur_radius @72, shadow_inv_radius @76; half4 face_cm0..2 @80/88/96, bleed_cm0..2 @104/112/120, shadow_cm0..2 @128/136/144; shadow_contribution @152, shadow_face_opacity @156, blur_alpha0..3 @160..172, blur_dist0..3 @176..188, edge_bleed_dist0/1 @192/196, edge_bleed_opacity @200, face_opacity @204; float2 bleed_darken @208; shadow_dist_offset @216, shadow_opacity @220, refraction_opacity @224, holding_tone_opacity @228, sdr_shadow_dist0/1 @232/236, clamp_limit @240, ... (to 272).
* Also `sdf_gen_field_lpf`, `sdf_gen_gradients_lpf` (the SDF of a shape), `glass_foreground_sdf_lpf`, the blur family (`downsample_blur_*`, `narrow_blur_*`, `variable_blur_*`).
Next: decompile `GlassBackgroundFilter::render` for how the filter's values become these uniforms, then run the functions from WindowServer through pear-metal-helper.
