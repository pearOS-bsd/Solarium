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

## GlassBackgroundFilter::render (decompiled, QuartzCore macOS 26.7.2, 0x7ff80d236774): filter keys -> GlassBackgroundUniforms
The keys are CA atoms (the numbers the commit stream carries for the filter's KeyValues); `(d)` = the default when the key is absent.  SDF path (`emit_sdf_bounds`): the uniforms are written from Context+0x100 (= uniform offset 0).
| uniform (offset) | value |
|---|---|
| displacement_mat (0) | from the transform scale and the source surface size (local_1e8) |
| inner_refraction_amount (16) | key 0x182 (d -150) |
| inner_refraction_inv_height (20) | 1 / key 0x183 (d 60) |
| outer_refraction_amount (24) | key 0x18b (d 100) |
| outer_refraction_inv_height (28) | 1 / key 0x18c (d 50) |
| refraction_threshold0/1 (32/36) | key 0x195 (d -11), key 0x196 (d -3) |
| blur_radius (40) | s * key 0x164 (d 30), s = max transform scale * contents scale * 1.6 |
| edge_bleed_blur_radius (44) | s * get_glass_filter_bleed_blur_radius() |
| edge_bleed_amount (48) / inv_height (52) | key 0x14d (d 400) / 1 / key 0x156 (d 500) |
| shadow_amount (56) / inv_height (60) | key 0x1a1 (d 200) / 1 / key 0x1aa (d 250) |
| shadow_offset (64) | vec2 key 0x1ab (d 0, 10) through the transform, divided by the surface size |
| shadow_blur_radius (72) / inv_radius (76) | s * get_glass_filter_shadow_blur_radius() / 1 / key 0x1ad (d 25) |
| face_cm0..2 (80..) | ColorMatrix::set_ycc_composite(key 0x179 (d 1), key 0x176 (d 0), key 0x178 (d 1), colour key 0x177), as halves |
| bleed_cm0..2 (104..) | set_ycc_composite(key 0x152 (d 1), key 0x14f (d 0), key 0x151 (d 1), colour key 0x150) |
| shadow_cm0..2 (128..) | set_ycc_composite(key 0x1a8 (d 1), key 0x1a5 (d 0), key 0x1a7 (d 1), colour key 0x1a6; its alpha + key 0x19f*(1 - t) when key 0x19f > 0, t from key 0x187 (d 1.2) and the display headroom) |
| shadow_contribution (152) | key 0x1ae (d 1) |
| shadow_face_opacity (156) | the shadow colour's alpha (above) |
| blur_alpha0..3 (160..172) | a = key 0x15f (d 1), b = key 0x160 (d 0.1), c = key 0x161 (d 0.1), d = key 0x162 (d 0.4): a, a-b, b-c, c-d |
| blur_dist0..3 (176..188) | keys 0x15a (d -450), 0x15b (d -3), 0x15c (d -0), 0x15d (d 0) |
| edge_bleed_dist0/1 (192/196) | keys 0x154 (d -400), 0x155 (d -42) |
| edge_bleed_opacity (200), face_opacity (204) | clamp01(key 0x157 (d 0.2)), clamp01(key 0x17a (d 1)) |
| bleed_darken (208) | int key 0x153: nonzero (1, 0), zero (-1, 1) |
| shadow_dist_offset (216) | key 0x1a9 (d -50) |
| shadow_opacity (220) | clamp01(key 0x1ac (d 1)) |
| refraction_opacity (224) | key 0x199 (d 0.75) |
| holding_tone_opacity (228) | int key 0x19d nonzero: 1 - t, else 0 |
| sdr_shadow_dist0/1 (232/236) | keys 0x19b (d -2.5), 0x19c (d -1.5) |
| clamp_limit (240) | powf(...) of the EDR headroom (key 0x166, d 0) |
| (244) | int key 0x167 (1 when a debug default is set) |
| (248) | key 0x19e (d 0.97) |
| (252) | 1.0 |
| (256) | 1 when the blur alphas differ or a refraction amount is nonzero, else 0 |
| (260..271) | 0 |
The SdfFragmentUniforms (48 bytes before them) come from `emit_sdf_bounds` (the layer's SDF shape).  Still to read: `ColorMatrix::set_ycc_composite`, the two `get_glass_filter_*_blur_radius`, `emit_sdf_bounds`.
* `get_glass_filter_bleed_blur_radius`: key 0x157 (d 1) > 0 ? key 0x14e (d 100) * 0.5 : 0.  `get_glass_filter_shadow_blur_radius`: key 0x1ac (d 1) > 0 ? key 0x1a2 (d 25) * 0.5 : 0.
* `ColorMatrix::set_ycc_composite(white, black, saturation, tint)` (decompiled): M = RGBfromYCC * S * C * YCCfromRGB with C: Y' = (white - black) Y + black; S: Cb' = s Cb + (0.5 - 0.5 s), Cr' likewise; YCCfromRGB (BT.709, constant at 0x7ff80d4158b0) rows (0.2126, 0.7152, 0.0722 | 0), (-0.11457, -0.38543, 0.5 | 0.5), (0.5, -0.45415, -0.04585 | 0.5); RGBfromYCC (0x7ff80d415900) rows (1, 0, 1.5748 | -0.7874), (1, -0.18733, -0.46812 | 0.32773), (1, 1.8556, 0 | -0.9278); then every entry * (1 - tint.a) and tint.rgba added to the bias column.
* The shader applies each row as rgb'_k = dot(rgb, cm_k.xyz) + cm_k.w: face_cm_k = (M[k][0], M[k][1], M[k][2], M[k][4]) as halves (the alpha column is not used).
* `emit_sdf_bounds_internal` (decompiled) fills SdfFragmentUniforms: arg = (hx - inset, hy - inset, mode, p6.x) with hx, hy = scale * size / 2 and mode 4 (one radius: supercircle) or 5 (per-corner radii); tr = the 2x2 of the layer's transform normalised by its largest axis (identity: (1, 0, 0, 1)); arg2 = for continuous corners (layer cornerCurve bits & 3): (clamp(2.8915570 - 1.4457785 * 2 hx / (1.528665 R), 0, max), same with hy, 1.528665 R), for circular corners (1, 1, R); R = max(cornerRadius, 0.01) * scale (NaN radius: min(w, h) / 2).

## pearOS against the Mac (2026-11-28)
* Method: our ControlCenter on the Mac over a backdrop window (`imgwin`, a borderless NSImageView at 700, 0), `screencapture`; the Mac's screenshot of the backdrop alone (colour-managed pixels) is shown on pearOS with `wsshow` at the same place, so both draw over identical pixels.  On pearOS WindowServer draws the shapes with `glass_background_sdf_lpf` through the helper.
* Matches: the shapes (supercircle, radius), the refraction at the edges, the colour of the face (white 0.8, black 0.05, saturation 1, tint 0.05 as our variant-9 panel sends them), the rim.
* Lessons: the shapes had to take the painter's geometry (bounds origin, anchor point, flipped parents); `supercircle_sdf` multiplies the radius by 1.528665 itself (arg2.z = R); premultiplied blending or none gives the same (the shader's alpha is 1 inside); sRGB textures are wrong (the shader works on the stored values).
* Still different: the blur.  The shader samples the backdrop with an explicit level and a trilinear sampler (constant sampler word 0x7bff0000084a49: clamp to edge, linear, mip linear); QuartzCore's levels come from its blur pyramid (`variable_blur_downsample*`, `narrow_blur_*`), ours from a 4 x 4 tent: soft blocks where the level changes.  Next: decompile how the render server builds the source of a glassBackground filter (`GlassBackgroundFilter::filter_source_roi`, `source_requirement`, the variable blur passes).
* The blur: the panel's own CABackdropLayer (656 x 964) has `gaussianBlur` (atom 280; key 400 inputRadius 30, key 392 = 1) and `sdrNormalize` (atom 627).  On the Mac the backdrop between the tiles is not blurred (same gradients as the backdrop alone), so that blur only feeds the glass of the container.  With the source blurred first (sigma = radius / 2..4) the pearOS glass is smooth like the Mac's.
* Left (2026-11-28): pearOS is about +25 per channel lighter inside the tiles.  Each tile has a layer with `vibrantColorMatrix` = rgb 0.15, alpha 0 (it adds light); the painter adds all of it, the Mac less: decompile how the render server applies vibrantColorMatrix (backdrop-aware?).  Then the same comparison in light mode (the owner asked for both appearances).
* vibrantColorMatrix (decompiled: `CA::OGL::SW::tex_vibrant_color_matrix`, `render_vibrant_color_matrix`): tmp = M (4x4 + bias) applied to the pixels behind (the backdrop), out = mix(backdrop, tmp, the layer's content); on the GPU path the rows of M are multiplied by the layer's colour (r/a, g/a, b/a, a of the gstate colour).  Each Control Center tile has a 139 x 63 layer, colour (1, 1, 1, 1, 0), cornerRadius 31.5, with M = rgb 0.15, alpha 0.  Our painter adds 0.15 (about +38) over the glass; the Mac's tiles are about +25 darker than ours, so the Mac applies less of it (the colour's fifth component 0, the gstate colour or the surface the filter draws into: to settle by decompiling the shader of the vibrant pass, `vibrant_*_source`, and the layer's colour decoding).

## Light appearance: the backdrop's luma picks the glass style (2026-11-28)
In the light appearance the real panel does not use one style for every control: over the same fractal, 6 controls had `inputFaceColorMatrixWhite 0.95 / Black 0.2 / tint 0.1` (light glass) and 6 had `0.8 / 0.05 / 0.05` (the dark style); over a white backdrop all 12 were light, over a black one 10 were dark (layer dump of our ControlCenter on the Mac VM, `tools/layer-dump`). SwiftUI chooses per control from the luma of the backdrop, which the render server reports:
- **Server** (`CA::OGL::update_backdrop_luma`, QuartzCore 26.7.2, 0x7ff80d3ba916, decompiled): for each `BackdropGroup` whose backdrop tracks luma, the average Rec. 709 luma of the backdrop (`calculate_average_luma`), quantised to 1/64 (`round(l * 64) / 64`), is sent when it changes as **BackdropDidChangeLuma**: MIG simpleroutine **0x9dd9**, 44 bytes: header, NDR, **u64 id**, **f32 luma**, to the client port at `+0x104` of the render `Context` (the second port of CASRegisterClient: `CA::Render::Server::set_client_ports` stores the four ports at +0x100..+0x10c).
- **The id** is the u64 at `+0x10` of the render **BackdropLayer** object: in the commit it is the `vm_size_t` after the Object flags of the BackdropLayer object (type 3), i.e. the CABackdropLayer's address plus `CA::Render::_render_id_slide`, not the layer's own id (`CA::Layer` + slide). WindowServer took the layer id at first and the client found nothing.
- **Client** (`____Z23CABackdropDidChangeLumayf_block_invoke`, 0x7ff80d3c4b0b): `id - _render_id_slide` is looked up in `_all_backdrops` (filled by `-[CABackdropLayer layerDidBecomeVisible:YES]`), then the delegate gets `backdropLayer:didChangeLuma:` (SwiftUI.SDFLayer).
- Observed on the Mac with lldb in our ControlCenter: `_XBackdropDidChangeLuma` messages of 44 bytes, id 0x9dd9; 316 of them during one backdrop change, no other render-server message to the client.

pearOS: `glass_gpu.c` computes the luma of the backdrop under each shape and calls `ws_glass_luma`; `sls_carender.c` writes a type-11 record (pid, id, luma) to carender-stub, which sends 0x9dd9 to the client port it recorded for that pid at CASRegisterClient. Verified with an injected spy: SwiftUI.SDFLayer receives `backdropLayer:didChangeLuma:` with the ids of its CABackdropLayers.
- **Only tracking backdrops**: the BackdropLayer's Object flags carry `tracksLuma` in bit 2 (0x40d for the controls, 0x409 for the Now Playing module); `update_backdrop_luma` takes only render backdrops whose `+0xc & 0x4ff == 0x403` (type 3 with that bit moved to 0x400). The Now Playing glass keeps the light style over a dark backdrop on the Mac (no luma message reached it in the spy log); reporting it too turned it dark.
- **Every sample, not only changes**: the block that sends 0x9dd9 does not compare with the previous value; the server samples each tracked backdrop whose group was rendered again. SwiftUI moves the style a step per message (spring); one message per value made one step (0.95 -> 0.9497). WindowServer now sends at every draw of the shape (a draw happens only when its region was damaged).
- **Order matters (hysteresis)**: a control that first sees the grey desktop (luma 0.14) turns dark and stays dark at 0.36 later; on the Mac the panel opened over the fractal. The comparison starts the backdrop window before ControlCenter (`ccml.sh` `PRE=`).
- **The freeze that hid all of this** was not in the glass: SwiftUI's main thread deadlocked in `MovableLockLock` after the first async render (darwinator psynch gave the render thread's wakes to the main thread; fixed 2026-11-28, `tests/macho-toolchain/condvar`), so no SwiftUI animation on pearOS went past its first frame.

Result 2026-11-28 (pearOS against the Mac, same backdrop pixels, panel opened over it), mean RGB inside each control:

| control | light: Mac | light: pearOS | dark: Mac | dark: pearOS |
|---|---|---|---|---|
| Wi-Fi | 81 42 125 | 84 46 125 | 85 45 129 | 86 48 128 |
| Bluetooth | 50 47 70 | 54 51 72 | 73 70 92 | 73 70 91 |
| Now Playing | 82 79 109 | 82 79 104 | 52 49 80 | 51 48 74 |
| Screen Mirroring | 47 53 90 | 47 51 89 | 48 54 90 | 47 51 89 |
| AirDrop | 99 91 105 | 105 95 111 | 72 64 78 | 75 65 82 |
| Focus | 31 32 40 | 33 34 43 | 42 43 52 | 42 43 52 |
| Display | 89 90 93 | 91 92 95 | 51 52 55 | 52 53 57 |
| Sound | 88 95 99 | 90 96 101 | 50 57 62 | 51 57 63 |

## Shapes, merging and the glass cache (2026-11-28)
* `CA::Render::SDFLayer::SDFLayer(Decoder*)` (decompiled, 0x7ff80d33016e) reads: Object flags, the 0x70 bytes of effect parameters through `Decoder::decode_data` (a vm_size_t length first, then the bytes), i8 effect kind (0..8), i32 smoothness, i32 gaussianRadius, i32 effectOffset (float bits), i8 mergeElements, vm_size_t (the element list), and a `Gradient` when the kind is 3.  WindowServer's decoder read only 0x70 bytes before and lost the rest of the record; `CA_DEBUG_SDF=1` now prints every SDF layer and element.
* Control Center (real stream on pearOS): every tile has its own pair of SDF layers (kinds 1 and 8) with **mergeElements 0 and smoothness 0**; its 12 elements are mode 0, operation 0.  The tiles are never melted into each other on the Mac either, so no smooth union is needed for Control Center.  A view that sets mergeElements with a smoothness (SwiftUI's `GlassEffectContainer` with shapes close together) is the case still to do: the field is built by `sdf_gen_field` / `sdf_gen_gradients` of QuartzCore's metallib.
* The glass cache (WindowServer `src/glass_gpu.c`): the render server draws a backdrop group again only when its generation changed.  WindowServer asks the same of the pixels: it hashes the region the shader reads (shape and margin) and every input (rect, keys, the under matrix, the source blur, the backdrop id).  When both match an earlier draw, it copies that result back and sends no luma message (`update_backdrop_luma` samples only groups that were rendered again).  Measured on lavapipe: 8 cursor moves over the panel take 3.7 s instead of 7.0 s.  `WS_GLASS_CACHE_VERIFY=1` draws anyway and compares: max difference 0 on all 12 tiles.

## The vibrant tile under the glass (2026-11-28)
* `vibrancy_strength_reduction` is inlined in `CA::OGL::prepare_layer_image`, at 0x7ff80d13695e.  It computes no factor: "strength reduction" means it replaces a filter with a cheaper blend.  A layer with exactly one `vibrantColorMatrix` filter, and no compositing filter other than `normalBlendMode`, has that filter replaced by a compositing filter `vibrantColorMatrixSourceOver` (atom 0x2e6).  With `inputBackdropAware` (key 0x14b), the replacement is `backdropAwareVibrantColorMatrixSourceOver` (0x3c), after a `prepare_layers` check.  The dark/light vibrant filters likewise become `vibrant{Dark,Light}SourceOver[Reversed]` (0x2e8/0x2e9/0x2eb/0x2ec).  The filter's keys are copied unchanged.  Evidence (in `prepare_layer_image`):
  * type assignments at 0x7ff80d13735d and 0x7ff80d13852c;
  * `Filter` constructor at 0x7ff80d138588;
  * `prepare_compositing_filter` at 0x7ff80d1385d2.
* The blend (`CA::OGL::SW::tex_vibrant_color_matrix`, 0x7ff80d286c35 -> `tex_color_matrix_4x4_bias` then `tex_mix`, 0x7ff80d28792a): **out = dst + (M·dst − dst) · src.alpha**.  `render_vibrant_color_matrix` (0x7ff80d23e3e1) first scales M's rows by the layer's colour (gstate colour r, g, b, a).
* Control Center's tiles: the vibrant layer has colour white, alpha 1, opacity 1, and M = 0.15 grey with alpha 0 (`CA_DEBUG_VCM=1`).  Until 2026-11-29 WindowServer added it to the glass's backdrop with a stand-in strength K = 0.3; that is replaced by Apple's shader (next section).

## Melted shapes: groups of SDF elements (2026-11-29)
* **Test:** `tools/merge/merge.swift`: two SwiftUI glass circles 8 pt apart in `GlassEffectContainer(spacing: 40)`, over stripes.
  * Build on a Mac: `swiftc -parse-as-library merge.swift -o merge`. Run it with `GAP=` for the distance and `DUMPALL=1` for the whole layer tree.
  * On the Mac, the circles sit in one `CASDFLayer` with smoothness 40 (the container's spacing) and mergeElements 0. Each circle is a `CASDFElementLayer` (union, bounds, radius 50), with a white `vibrantColorMatrix` fill under it. The stripes are 16 plain `CALayer`s with a background colour.
* **Group or inline** (`LayerNode::prepare_sublayers_if_needed`, 0x7ff80d30bc9c): `try_inline_sdf_element_layer` inlines only a layer with exactly one analytic union element; the glass then uses `glass_background_sdf` with analytic uniforms. Anything else is an `SDFElementGroupNode`. `mergeElements` is not the melting: `merge_sdf_element_layers` only snaps the frames of aligned elements together.
* **The group's field** (`LayerNode::apply`): each element's signed distance in device pixels (negative inside), with its gradient in .yz, is drawn into a float surface. The padding (`SDFLayer::sdf_padding`) includes the smoothness. The first element is copied (blend 1); each overlapping element after it is combined with blend 57, `ShaderUtils::sdf_union(src, dst, k)`, with k = max(smoothness, 1e-4). Blend 58 is subtraction.
  * `kk = k * saturate(0.5 - 0.5 * dot(src.g, dst.g))`
  * `h = saturate(0.5 + 0.5 * (dst.d - src.d) / kk)`
  * `d = mix(dst.d, src.d, h) - kk * h * (1 - h)`
  * `g = mix(dst.g, src.g, h)`
  * The software renderer has the same blend as `SW::Blend::Mode<SDFUnion>`, with snorm16 distances.
* **The glass of a group** (`GlassBackgroundFilter::render` without an inline element: pipeline 0x44, `| 2` when bleed <= 0): `variable_blur_vert_lpf` + `glass_background_lpf`.
  * Bindings: `source_texture` (the backdrop) at texture 3, `sdf_texture` (the field) at texture 4, the same 272-byte `GlassBackgroundUniforms` at buffer 1, `edr_scale` at buffer 6, `texmat` as two float4 (one per texcoord).
  * The shader takes its coverage from the field: `saturate(0.5 - d / max(fwidth(d), 1e-4)) * a`.
* **pearOS** (WindowServer):
  * `ca_scene` makes one shape of a CASDFLayer's elements.
  * `glass_gpu` builds the field on the CPU with that formula (RGBA16Float: an RGBA32Float field sampled as 0 on lavapipe) and draws it with Apple's `glass_background_lpf`.
* **The backdrop is in the tree:** the glass reads what the window draws below it. The content painted before the first glassBackground backdrop goes to the window's under surface, and the compositor draws it before the glass.
* **Source blur:** a gaussianBlur backdrop blurs only the screen below the window content, so the source is `under + (1 - under alpha) * blur(screen before under)`.
* **Result:** the neck's top starts 26 px below the circles' top on both the Mac and pearOS. The tint and shadow still differ a little.
* **Gotcha found on the way:** without CoreUI's `DesignLibrary-macOS.bundle`, SwiftUI's system colours (`Color.orange`...) come back clear ("A color was requested from CoreUI but was not found"), and the views are never made. `macdeps/framework-resources.sh` brings the bundle. The lab VM now has SwiftUI's and CoreUI's resources.

## The vibrant fills go over the glass (2026-11-29)
* **Where they are drawn.** SwiftUI's regular glass (`tools/merge`) has one `vibrantColorMatrix` fill per element (a white `CALayer`, M = identity with bias 1 and alpha row 0.17, `inputBackdropAware` = 1, key 0x166 = 1). The fills are children of SwiftUI's `SDFLayer`, and an `SDFPortalLayer` after the `CABackdropLayer` draws them. So they go **over the glass's result**, not into the backdrop the glass reads.
* **The blend** (`UberShader::backdrop_aware_vibrant_color_matrix_sover`, read from the AIR bitcode of QuartzCore's `default.metallib` with `llvm-dis`):
  * `c = backdrop.rgb / max(backdrop.a, eps)`
  * `v = M c + bias` (alpha too)
  * `res = (v.rgb * sat(v.a), sat(v.a)) * src.a`, then an optional clamp to the headroom
  * `out = res + (1 - res.a) * dst`
  * `render_vibrant_color_matrix` (0x7ff80d23e3e1) first scales M by the layer's colour. With `inputBackdropAware` it captures the backdrop in place (pipeline 0x33); without it, pipeline 0x34.
* **Shape.** A fill has the shape of its own layer. In a melted group every element has its own fill, so the neck between two circles has none and stays darker. That is the "dark notch" of the Mac.
* **Control Center.** Each tile has two vibrant layers at the same place:
  * the fill: white, M = grey with alpha 0, which does nothing with this blend;
  * a saturating matrix on a layer without a colour, which is the vibrancy of the tile's symbols and text, not a fill.
* **Result** (`tools/merge`, GAP 8, dark, pearOS against the Mac, 5x5 means at the same points):

| point | Mac | pearOS before | pearOS now |
|---|---|---|---|
| left circle, x 137 | 45 101 142 | 12 89 110 | 43 102 150 |
| left circle, x 112 | 130 93 57 | 99 79 28 | 140 92 49 |
| neck | 63 63 59 | 68 87 66 | 70 68 61 |
| rim | 80 97 106 | 51 84 73 | 85 97 105 |
| 6 px below (shadow) | 1 135 237 | 1 135 236 | 1 135 236 |

* **Open:** Control Center's tiles are now about 6 levels darker than the Mac in dark mode (the old K = 0.3 hid this). The fill is not the cause: with its alpha 0 it does nothing on the Mac either. Something else still lightens the tiles; the SDF layers of effect kind 8 beside the glass are a candidate.
* **Gotcha:** an empty `WSD_NO_UNDER` disabled the under surface (fixed in SkyLight); a test script that passes it empty hid the glass under the window content.

## On the ISO (2026-11-30)
* The ISO's cache disk had no `/System/Library/FeatureFlags`: Solarium was off and no program sent SDF layers (CA_PAINT_DEBUG: 0 SDF elements in every scene).  `macdeps/feature-flags.sh` fills the cache disk; with the flags Control Center, Spotlight and the Dock send their glass.
* Two placement bugs of the window server showed only with the glass: an unbound context was painted over with its client's whole scene (Control Center's panel content on the left of the screen; SkyLight `sls_carender.c`), and a render window fell below its client window when the client ordered it again (the glass covered the content; the render window is now an ordering child).  Spotlight's backdrop and SDF layer keep the anchor-is-zero flag while their extension block says 0.5 0.5: the flag wins (`ca_scene.c`).
* The Dock (`apps/dock-cocoa`) builds the same three layers for its bar (CABackdropLayer with glassBackground, CASDFLayer, CASDFElementLayer).  The values of the real Dock's variant are still to be measured.
* The ISO has no Metal helper: the GL compositor draws its own fitted glass (lighter and more opaque than the Mac's, no "under" content); the software compositor's path costs ~480 ms a frame at 1920 x 977.
