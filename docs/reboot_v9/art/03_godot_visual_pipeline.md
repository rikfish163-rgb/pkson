# 03 · Godot 4.8 Visual Pipeline — Warm Chinese-Realism Cinema

## [DIAGNOSIS]

**The visual bottleneck is art direction and finished image production, not 3D rendering power.** The current project has useful PBR props, HDRIs, editorial illustrations, and effects, but no finished, separated, contemporary Chinese room plates. Adding more real-time geometry will not supply the specific wall wear, soft fabric folds, porcelain translucency, hand-placed objects, and composed pools of light that make a domestic frame memorable.

The aesthetic target is **warm painterly realism with photographic observation and hand-authored simplification**: Florence's intimate staging, A Space for the Unbound's layered depth, 烟火's culturally specific atmosphere, but brighter and more materially tactile. It must not become sepia concept art, flat visual-novel wallpaper, primitive 3D, or a shader demo.

The existing `title_hero_art.png` is a useful material/composition proof, not the final target: its wooden word blocks belong to the retired design, and its all-over illustrated treatment needs more selective realistic detail and quieter color. The existing five-act moodboard proves the color progression but its empty, centered window/desk layout is too generic for final scenes.

## Decision: commit to Option B

**Build a 2.5D Cinematic Painterly-Realist Multi-Plane Diorama, authored in high-resolution Chinese-realism layers and composited as native Godot CanvasItems.** Add real-time lighting accents, local refraction, steam, dust, and tactile props only where they improve an already finished illustration.

- **Renderer:** keep `gl_compatibility` on Linux and Android; preserve the current 1280×720 landscape project, `canvas_items` stretch, and `expand` aspect behavior.
- **No runtime 3D room:** no `WorldEnvironment`, HDRI, `Camera3D`, SSAO, real-time GI, or PBR room assembly in the cinematic scene.
- **Depth authority:** one `DioramaRig` owns pointer/touch parallax and layer transforms. Gameplay hit areas follow the same transforms; they are not positioned in unrelated screen coordinates.
- **Lighting authority:** one `SceneLook` resource supplies time-of-day color, light masks, beam intensity, rain/fog parameters, and exposure compensation. Do not run an independent mood state on every prop.
- **Acceptance before scale:** produce one title/desk hero shot at final quality, then derive every other shot from its material, line, color, and edge-treatment rules.

This is a deliberate reboot rendering architecture, not a request to wrap the old 3D desk in more effects.

## [ALTERNATIVE_PIVOT] and architecture comparison

**Option C is the genuine alternative pivot:** build a simple Blender layout once, camera-project the artwork onto shallow 3D cards, and derive parallax/occlusion from that calibrated camera. It removes manual per-layer translation tuning and makes 3D picking straightforward. The hard tradeoff is that every shot inherits projection registration, hidden-surface repair, depth ordering, and restricted camera movement; it also tempts the team to solve art problems with more geometry. For this reboot, that extra failure surface costs more than the small amount of rigging it saves. Choose B and spend that effort on the actual image.

| Criterion | A · Full 3D rooms | **B · 2.5D multi-plane diorama — selected** | C · 3D-projected parallax planes |
| --- | --- | --- | --- |
| Highest reachable look | Strong with bespoke modeling, materials, lighting, and extensive paint-over | **Very high: every frame can receive illustration-grade art direction** | Very high while the camera stays inside its calibration volume |
| What makes or breaks it | Model quality, bevels, PBR consistency, GI, shadow filtering, dense prop authorship | **Composition, cutout quality, painted lighting, sparse convincing motion** | Projection calibration, hidden-surface coverage, camera limits |
| Main failure mode | Sparse/plastic asset-store room; shader and lighting work consumes the art schedule | Puppet-like sliding cardboard, repeated edges, AI-inconsistent objects, excessive float | Parallax exposes unpainted areas; projected layers swim or detach under movement |
| Production speed | Slowest: model/UV/texture/light/iterate each shot | **Fastest: one master image → separation → local VFX; reuse a camera/mood rig** | Slow for this team: Blender scene, projection baking, depth/occlusion repair |
| Camera freedom | Highest | **Small, intentional push/drift; no free orbit** | Moderate, but every additional angle needs validation |
| Interaction | Natural 3D picking, costly animated prop states | **Independent alpha-cut props, tweens/mesh deformation, authored states** | World-space picking is convenient but projection/hit registration is more complex |
| Android cost | Geometry, PBR samples, shadows, overdraw, render-target cost | **Mostly textured sprites; one bounded screen read; small local particles** | Similar art cost plus 3D render state and projection complexity |
| Existing asset fit | Good for isolated props; weak for finished rooms | **Excellent fit for existing editorial PNGs and 2D UI direction** | Useful later if an optional 3D hero prop truly needs rotation |
| Verdict | Reject as the main scene renderer | **Commit** | Reject as the baseline; retain only as a future optional close-up tool |

### What Option B must not become

- Not one generated image with a rain filter: each scene needs intentional separation, occlusion, and at least one tactile foreground object.
- Not six equally strong parallax layers: depth is subordinate to composition. Most frames need only 3–6 visible depth groups.
- Not real-time relighting of an arbitrary illustration: broad shading, contact shadows, material color, and atmospheric perspective are painted into the art.
- Not an always-on post-process stack: no full-screen blur, chromatic aberration, depth of field, CRT, bloom imitation, or animated grain over Chinese text.
- Not unrestricted AI assembly: generation supplies authored material, while human-directed selection, repaint, layer separation, and integration determine the final frame.

**[OPEN_DECISIONS] Historical art-license rule:** `docs/game_design_v8/modules/11_art_direction_color_script.md` contains a prior no-AI-final-art restriction. This document specifies the requested reboot v9 image-generation workflow and should not be silently treated as compatible with that old packaging rule. The reboot owner must explicitly record the supersession and disclose generated assets; the images still require original direction and final integration rather than unedited generator output. This does not block the renderer choice: the same B architecture supports hand-painted or CC0 layered plates.

## 2. Final image language

### Composition and material hierarchy

1. **A lived-in frame, not a room inventory.** Each shot has one primary warm/cool relationship, one narrative object, and one quiet area for text or gesture.
2. **Light has a source.** Lamp, window, reflected wall light, and practical appliance light must agree in direction and color. No universal orange overlay.
3. **Material detail is selective.** Porcelain rims, brushed steel, paper fibers, water rings, cotton weave, old grout, and softened plastic edges receive detail. Large surfaces remain restful.
4. **Warmth is not darkness.** Preserve luminous warm highlights and colored shadows. Avoid black-brown wall boxes and crushed blue nights.
5. **Painterly means designed edges.** Soft distant foliage and fabric transitions; crisp interaction contours and nearby ceramic/metal accents. Avoid uniform airbrush softness and indiscriminate outline strokes.
6. **Contemporary China is observed, not symbol-stacked.** Use current appliances, QR stand, delivery packaging, tiled sill, old calendar, drying rack, modest balcony, family thermos, and maintenance marks where narratively appropriate. Do not add lanterns, calligraphy scrolls, faux-historic furniture, or random red ornaments as cultural shorthand.

### Motion discipline

- Default parallax at 1280×720: **far 0–1 px, architecture 1–2 px, hero 2–4 px, foreground 4–8 px**; use a 3% image bleed to prevent exposed edges.
- Use exponential smoothing: `value = lerp(value, target, 1.0 - exp(-8.0 * delta))`. Do not use frame-dependent `lerp(value, target, delta * k)`.
- Freeze parallax during drag and close inspection; pointer mapping must remain stable while a gesture owns an object.
- Steam rises slowly with uneven density; cloth/curtain deformation stays below 4–6 px at 720p. Avoid sinusoidal motion shared by every object.
- Reduced-motion mode sets parallax and idle deformation to zero, stops grain time variation, and retains only necessary local state transitions.

## 3. Exact Godot 4.8 scene contract

Use GDScript in the existing project. The following is the target node tree; names and ordering are part of the integration contract.

```text
SceneCinema (Node2D) [scene_cinema.gd]
├── DioramaRig (Node2D) [diorama_rig.gd]
│   └── ArtRoot (Node2D)
│       ├── FarPlate (Sprite2D)                 # opaque sky/exterior, oversized 3%
│       ├── RoomPlate (Sprite2D)                # opaque walls/floor/window backing
│       ├── Architecture (Sprite2D)             # alpha: window/railing/sill/large furniture
│       ├── HeroObjects (Node2D)
│       │   ├── Bowl (DiegeticProp)             # Sprite2D + Area2D + CollisionPolygon2D
│       │   │   └── SteamSocket (Marker2D)
│       │   ├── Lamp (DiegeticProp)
│       │   ├── Phone (DiegeticProp)
│       │   └── PaperNote (DiegeticProp)
│       ├── MidOccluders (Sprite2D)             # alpha: table edge, cloth, plant groups
│       ├── LocalAtmosphere (Node2D)
│       │   ├── Steam (Sprite2D)                # warm_steam_2d, one per active emitter
│       │   ├── Dust (GPUParticles2D)           # normal emission; no trails/SDF collision
│       │   └── CurtainOrSheet (MeshInstance2D) # only when mesh deformation is needed
│       ├── Foreground (Sprite2D)               # alpha: near doorframe/table/prop framing
│       └── InteractionFx (Node2D)              # local glints/ripples, never global flashes
├── LightRig (Node2D) [scene_light_rig.gd]
│   ├── AmbientTint (CanvasModulate)            # subtle global multiplication only
│   ├── WindowLight (PointLight2D)              # optional accent, no shadows by default
│   ├── LampLight (PointLight2D)                # optional accent; normal maps on hero props
│   ├── Sunbeam (TextureRect)                   # authored shaft mask + light_shaft_2d
│   └── DappledLight (TextureRect)              # optional authored light/shadow mask
├── GlassAndWeather (Node2D)
│   ├── BackBufferCopy                          # RECT limited to glass, copy BEFORE Glass
│   └── Glass (TextureRect)                     # rain_glass_2d + condensation_2d
├── CinemaGrade (CanvasLayer) [layer = 10]
│   └── GrainVignette (ColorRect)               # film_vignette_grain; mouse_filter = IGNORE
├── DiegeticPaper (CanvasLayer) [layer = 20]
│   └── PaperInteractionHost (Control)          # dynamic writing; follows its prop transform
└── CinemaUI (CanvasLayer) [layer = 30]
    ├── SubtitleHost (Control)
    ├── ChoiceHost (Control)
    └── PauseMemoryButton (Control)
```

### Required implementation rules

- `SceneCinema` owns the active scene definition and swaps asset bundles; `DioramaRig` owns only visual motion; `SceneLightRig` owns only look parameters; interaction scripts own game state.
- Sprites use `texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`; centered, stable pivots are stored in the layer manifest. Avoid per-frame scale changes for parallax.
- Use `Sprite2D` for art layers and `TextureRect` only for rect-based local masks/full-frame passes. Set `mouse_filter = MOUSE_FILTER_IGNORE` on decorative Controls.
- Hit polygons cover the authored object, not its entire transparent rectangle. For drag operations, sample input in the same transformed coordinate space as `ArtRoot`.
- Each movable prop owns its contact shadow and state variants (`cold`, `hot`, `opened`, etc.); hidden states are not drawn. Never move a prop away while leaving its painted shadow in `RoomPlate`.
- `CanvasModulate` should normally remain near white (`RGB ≥ 0.78`). Large brightness changes belong in alternate light masks/plates, not in a global dark multiply.
- Use `CanvasItemMaterial.LIGHT_MODE_UNSHADED` for already lit background/foreground plates and atmospheric overlays. Use lit materials plus `CanvasTexture.normal_texture` only on selected hero props; blanket 2D normal mapping will create a pasted-on relief look.
- Prefer authored soft contact shadows. Enable `Light2D.shadow_enabled` only if a real moving occlusion requires it, and never enable it for every sprite.
- `BackBufferCopy.copy_mode` must be **rect**, tightly covering the glass. It appears before `Glass` in tree order. No other node reads the screen texture.
- The grain/vignette layer contains no screen-texture sampling, no blur, and no text. UI always renders above it.
- A transition uses one static old-frame snapshot and an object-edge wipe. Do not maintain two continuously rendered full-scene SubViewports.

## 4. Shader list and rendering limits

Compatibility supports `hint_screen_texture` and `textureLod`; it does **not** provide 2D HDR, normal/roughness screen buffers, or compute shaders. Therefore the look must be authored in LDR with bounded color operations. Compatibility is not a reason to simulate volumetrics with many stacked transparent quads.

| Shader / component | Type and target | Required behavior | Mobile ceiling |
| --- | --- | --- | --- |
| `film_vignette_grain_2d.gdshader` | `canvas_item`, full-frame `ColorRect` | Adapt existing `film_vignette_grain.gdshader`; vignette ≤ 0.16, grain amplitude ≤ 0.012, 24 fps stepped hash; no neighbor samples | Static grain tile or off on low tier; UI excluded |
| `rain_glass_2d.gdshader` | `canvas_item`, glass rect only | Port drop cells from `rain_window.gdshader`; use one `hint_screen_texture` sample with LOD 1–2 plus 1–2 sharp drop samples. Distort by **2–4 px at 720p**, fade outside glass | Same single bounded copy; no multi-tap Gaussian blur |
| `condensation_2d.gdshader` | `canvas_item`, same glass component | R8 wipe mask: 1 = fog, 0 = clear; sample `screen_texture` behind cleared areas; edge highlights follow wipe gradient; gradual re-fog is gameplay-driven | 512×288 mask; update only while wiping/re-fogging |
| `warm_steam_2d.gdshader` | `canvas_item`, small local sprite | Port `warm_steam.gdshader` without `NORMAL`/`VIEW`; 2–3 noise octaves, two scrolling noise fields, soft UV envelope | ≤ 2 steam sprites, each ≤ 160×256 logical px |
| `light_shaft_2d.gdshader` | `canvas_item`, authored beam mask | Port `light_shaft.gdshader` without Fresnel/3D view terms; multiply an authored shape mask by 3–5% slow modulation; clamp alpha | One beam; off when it adds no readable form |
| `prop_response_2d.gdshader` | `canvas_item`, interactive prop | Local rim/warmth using authored mask; press/hover only; no pulsing all objects | One highlighted prop at a time |
| `paper_fiber_2d.gdshader` | `canvas_item`, paper surface | Reuse `paper_cotton_tile.png`; subtle multiply, dynamic ink rendered above it | Static tile; no screen read |
| `cloth_breath_2d.gdshader` | `canvas_item` vertex deformation or a small authored mesh | Weighted low-amplitude motion; keep attachment points fixed; no full-scene UV warp | 8×12 mesh maximum; disable in reduced motion |

### Refraction and condensation contract

- Glass is a **local layer**, not a full-screen distortion pass. The exterior/room behind it is already painted; refraction reads the pixels behind that glass rect.
- `uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;` and `textureLod(screen_texture, SCREEN_UV + offset, lod)` are valid in Compatibility. One shared back-buffer copy serves the glass effects.
- Never call screen reading from both independent rain and fog nodes. Combine them or make `condensation_2d` the final glass pass with rain parameters supplied to it.
- The wipe mask is an `Image`/`ImageTexture` or a small dedicated mask Viewport updated on input, not a full-resolution texture upload every idle frame. A 24–32 px soft brush at 720p is sufficient.
- No actual volumetric fog, screen-space GI, depth reconstruction, full-scene DOF, or compute particle simulation. “Volumetric” sunbeams are authored masks with restrained animated density; this is a visual technique, not a physical simulation.

## 5. Layered image asset specification

### Resolution and framing

| Asset class | Master / export | Format and color | Notes |
| --- | --- | --- | --- |
| Opaque far/room plates | **2560×1440 master → 1920×1080 runtime** | RGB PNG, sRGB | Standard 1080p export; use 2112×1188 when 10% linear camera drift is needed; composition design space remains 1280×720 |
| Full-frame alpha architecture/foreground | 2560×1440 → 1920×1080 | **Straight-alpha RGBA PNG**, sRGB | Keep original canvas coordinates; export optional tightly cropped atlas regions with pivot metadata |
| Hero prop cutouts | Author at 2× final logical size; crop to alpha bounds | RGBA PNG, sRGB | Usually 256–1024 px on long side; keep all variants at identical pivot/footprint |
| Broad relight masks | 960×540 or 1920×1080 if fine edges are needed | R8 PNG, linear/non-color | Only where real-time light cannot reproduce the desired painted result |
| Hero normal maps | Same cropped size as prop | RGB PNG, OpenGL X+/Y+/Z+ | Optional; smooth shallow relief, not a bevel generator |
| Steam/noise/light masks | 256–512 px, tile only when seamless | R8/RGBA PNG, linear/non-color | Use a tiny authored texture instead of expensive high-octave noise |
| Condensation wipe mask | 512×288 | R8 runtime texture | Persist cleared regions per scene/session if required |
| UI/dynamic text | Vector/runtime rendering | Existing font pipeline | Never bake Chinese dialogue or buttons into generated plates |

**1280×720 is the composition, interaction, screenshot, and performance baseline. 1920×1080 is the normal desktop art presentation.** Mobile uses the same logical 1280×720 coordinates with reduced effects, not a different composition. Source/generation inputs and paint-over PSDs stay outside the runtime asset directory; only final PNGs and manifests are imported.

### Per-shot layer package

```text
res://assets/cinema/<scene_id>/
├── 00_far.png
├── 01_room.png
├── 02_architecture.png
├── 03_<prop>.png                 # separate interactive/animated objects
├── 03_<prop>_<state>.png         # identical canvas anchor and dimensions
├── 03_<prop>_normal.png          # optional
├── 03_<prop>_shadow.png          # separate, soft, and moves with prop
├── 04_mid_occluders.png
├── 05_foreground.png
├── 06_<light>_mask.png           # optional authored light/dapple/shaft mask
└── scene_layers.json
```

`scene_layers.json` records texture path, design-space position/size, pivot, parallax group, z-order, hit polygon, interaction ID, state-variant paths, steam socket, and optional normal/mask paths. All coordinates are in the 1280×720 design space. A scene loader consumes this manifest; scene-specific code must not contain a second set of pixel coordinates.

### Required separation rules

1. Start with a finished composition, not separately generated unrelated objects. Generate/paint the complete room with one lens feel, one light direction, one material vocabulary, and explicit narrative focal point.
2. Paint out every interactive object from the plate beneath it. Extend background texture at least 16–24 runtime pixels around its silhouette; remove baked contact shadows from the room plate.
3. Keep architecture static where possible. Separate only surfaces that need independent movement, weather, relighting, or state change. More layers do not automatically create better depth.
4. Use straight alpha, not premultiplied RGB. Decontaminate edge colors and inspect against both pale wall and dark window backgrounds. Do not erase fine steam, glass, foliage, or fabric into a separate opaque cutout.
5. Recurring objects use the same design and palette across shots. Generate a hero object reference, then use image editing/reference conditioning for state changes; do not regenerate a different bowl/lamp every scene.
6. Handwrite or render Chinese text in Godot after compositing. Generated signage without narrative importance should be abstracted or replaced; no malformed pseudo-Chinese text.
7. Avoid direct image-to-3D conversion for the room. Blender is useful for a camera/layout proxy, object turnaround reference, mask projection, or a special inspectable prop—not as a required intermediate for every layer.

### Generation and finishing workflow

1. **Layout:** make a 1280×720 grayscale composition and mark focal hierarchy, 85% UI breathing space, parallax groups, interaction polygons, and overscan.
2. **Hero image:** use Nano Banana/gflow image generation at the highest available useful resolution. Request contemporary 2026 Chinese domestic realism, soft natural material detail, restrained painterly finish, and the exact palette/time of day. Generate without text, UI, excessive clutter, dramatic orange grading, or isolated toy-like objects.
3. **Art direction pass:** choose one coherent result, correct perspective and culturally specific props, reduce decorative noise, and preserve believable object scale. Paint over anatomical/object/text artifacts; reject a beautiful but wrong composition.
4. **Separation:** use alpha masks and manual cleanup. Inpaint plates under moving objects; export state variants with identical registration. Use PIL/numpy only for mechanical cropping, alpha inspection, resizing, and mask conversion—not as a substitute for visual cleanup.
5. **Godot integration:** bind the manifest, verify all prop anchors/hit polygons, then add only the VFX motivated by the shot. Real-time effects must survive being switched off without making the illustration look unfinished.
6. **Validation:** compare the final frame at 1280×720 and 1920×1080, with pointer at all extremes, in all five lighting moods, and in reduced-motion mode. Inspect on an actual Android device before declaring the look shippable.

No image-generation calls are made by this architecture task. Budget and paid-service approval remain separate from the technical plan.

## 6. What to reuse—and what not to port literally

| Existing material | Reboot use |
| --- | --- |
| `editorial_2d/title_hero_art.png` | Composition/material reference only; remove retired word blocks and red key from the reboot scene |
| `editorial_2d/art_bible_moodboard_5acts.png` | Palette/time-of-day reference; do not use its generic room as the final background |
| `paper_cotton_tile.png`, polaroid frames, note doodles, wax seal | Reuse selectively in paper/journal/close-up surfaces |
| `film_vignette_grain.gdshader` | Direct CanvasItem base; lower intensity and keep above art but below UI |
| `rain_window.gdshader` | Algorithm source for `rain_glass_2d`; replace `spatial` outputs/NORMAL/VIEW with CanvasItem equivalents |
| `light_shaft.gdshader` | Color/intensity reference; use an authored 2D shape mask instead of 3D Fresnel |
| `mirror_fog.gdshader` and root `shaders/mirror_fog.gdshader` | Interaction concepts only; unify into local `condensation_2d` instead of retaining 3D PBR outputs |
| `warm_steam.gdshader` | Noise/envelope source for `warm_steam_2d`; remove 3D vertex sway/Fresnel |
| HDRIs and PBR model library | Keep for reference renders or an optional inspectable prop; exclude from normal cinematic scene rendering |
| Legacy `MODEL_SLOTS` 24-GLB contract | Not the scene architecture for reboot v9; replace only with explicit downstream scene/data contract changes |

## 7. Performance and memory budget

These are **engineering caps, not measured claims**. Profile the first hero scene before producing the full asset set.

### Frame and draw budget

| Metric | Linux / RTX 3070 desktop target | Android baseline target |
| --- | --- | --- |
| Presentation | 60 fps at 1920×1080; 1280×720 development baseline | 60 fps at device-selected 1280×720-class output; support a 30 fps quality tier |
| CPU frame | ≤ 4 ms scene/update work; no per-frame image allocation | ≤ 5 ms scene/update work; ≤ 28 ms total on 30 fps tier |
| GPU scene+VFX | ≤ 8 ms at 1080p | ≤ 12 ms at 720p-class output on the chosen test handset |
| Visible static art layers | 4–7 typical, 8 maximum | 3–6 typical, 6 maximum |
| Full-frame alpha layers | ≤ 2 preferred; crop transparent sprites to reduce overdraw | ≤ 1 preferred; aggressively crop/atlas |
| Draw calls / canvas batches | ≤ 80 total scene, ≤ 120 with UI | ≤ 50 total scene, ≤ 80 with UI |
| 2D shadow-casting lights | 0 default, 1 exceptional | 0 |
| Local particles | ≤ 96 live dust/steam/dust-like sprites | ≤ 48; one emitter per effect family |
| Screen reads | One shared, glass-rect back-buffer copy | Same; disable refraction before dropping resolution |
| Expensive full-screen passes | One grain/vignette, no screen sampling | Same; static grain/off on low tier |
| Runtime SubViewports | 0 for normal scene; small mask viewport only if needed | Same |
| Shader noise | Precomputed texture preferred; ≤ 3 octaves for steam | ≤ 2 octaves; no full-frame procedural noise |

### Texture budget

- **All 1920×1080 art loaded uncompressed RGBA8:** 7.96 MiB per texture; with mipmaps approximately **10.61 MiB**. Six such textures cost approximately **63.7 MiB**. RGB opaque textures reduce color storage but runtime allocation/compression must be confirmed from the actual import settings.
- **Desktop cap:** ≤ 8 full-frame 1080p textures, ≤ 16 cropped prop/variant textures visible, ≤ **160 MiB** scene texture allocation, ≤ **300 MiB** total scene working-set growth target.
- **Android cap:** ≤ 5 full-frame textures, ≤ 10 visible cropped prop/variant textures, ≤ **80 MiB** scene texture allocation, ≤ **180 MiB** total scene working-set growth target. Use ETC2/ASTC import where alpha quality survives inspection; retain a lossless comparison screenshot because cutout edges can reveal compression artifacts.
- Load one scene bundle plus the next scene's small transition assets; release old scene references after transition. Do not preload every time-of-day full-frame variant.
- Prefer state swaps on cropped props and shared light masks over five complete copies of a room. If an entire relight plate is artistically necessary, load only outgoing/incoming plates during the transition.

### Quality reduction order

1. Disable grain animation, cloth deformation, secondary dust, and nonessential light flicker.
2. Reduce steam/noise resolution and particle amount.
3. Disable glass refraction while retaining readable rain/fog highlights.
4. Reduce optional normal-mapped light accents.
5. Lower 3D-independent 2D render scale only as a last resort; never blur the UI or subtitle layer.

## 8. Production gates and hidden traps

### [HIDDEN_TRAPS]

1. **Parallax can break both the painting and the input.** Moving an alpha cutout reveals the object-shaped hole behind it; moving only visuals makes its hit area lie. Require inpainted underlays, 3% overscan, manifest-owned transforms, shared hit transforms, and frozen parallax during dragging.
2. **Compatibility screen reads and transparency can silently destroy the budget/look.** Multiple independent `hint_screen_texture` users can read incomplete frames or cause unintended copies; large transparent layers multiply bandwidth. Keep exactly one early, rect-bounded `BackBufferCopy`, combine glass effects, and verify actual renderer output on Android.

### Art acceptance gates

- **Gate 1 — Still frame:** with all VFX disabled, the title/desk frame already looks intentional, culturally specific, warmly lit, and materially finished. No primitive geometry or generic brown box is visible.
- **Gate 2 — Motion:** parallax extremes reveal no holes; nothing floats like cardboard; interactive silhouettes remain crisp; reduced motion produces a complete static image.
- **Gate 3 — Interaction:** bowl/lamp/phone/paper respond through their own material, shadow, and state. Hit polygons track visuals at every viewport aspect ratio.
- **Gate 4 — Text:** all text is runtime-rendered above grain and refraction. No Chinese characters are distorted, blurred, or baked into generated art.
- **Gate 5 — Performance:** capture Godot render/CPU timings and texture memory for the exact hero scene on Linux and one named Android handset. Do not infer mobile performance from the RTX 3070.
- **Gate 6 — Reuse:** a second scene is assembled by changing assets/manifest/mood data, not forking the renderer.

### First production slice

Build the **23:47 rainy desk** as the vertical slice: far apartment/rain exterior, room/window backing, window/sill architecture, desk and near occluder, separate steaming bowl, lamp, phone and paper, near foreground, local rain/condensation, lamp accent, dust and final subtle vignette. Then create the lamp, overcast, dusk, and morning looks from the same registered composition. Only after these gates pass should balcony, kitchen, market, and other shots enter batch production.

## Final recommendation

**Choose Option B without a parallel full-3D fallback.** Spend the saved rendering time on finished Chinese-realism plates, meticulous cutout/inpaint work, object-state art, and restrained local motion. Godot's role is deterministic composition, tactile interaction, bounded weather/light effects, and crisp diegetic UI—not real-time room reconstruction.

Do not introduce Option C unless a later close-up demonstrably needs true perspective rotation; use it as a per-prop exception with a separately validated camera and hidden-surface paint, never as a second scene-wide pipeline.

**Deliverable:** `/home/dianrobot/pkson/docs/reboot_v9/art/03_godot_visual_pipeline.md`

**Technical references:** Godot Engine renderer comparison, 2D lights and shadows, screen-reading shaders, custom post-processing, 2D particles, and multiple-resolutions documentation via Context7 (`/godotengine/godot-docs`, queried 2026-12-26). Local inspection: Godot `4.8.stable.official.6b1d9928d`, Blender `4.5.18 LTS`, Pillow `10.4.0`, numpy `1.26.4`, RTX 3070 8192 MiB. Performance figures above are budgets awaiting device profiling, not benchmark results.
