# Reboot v9 Stage 4 Anti-Slacking Art & Props Re-Audit

**Audit ID:** SUP-S4-ART  
**Audit timestamp (UTC):** 2026-12-26T15:40:22Z  
**Repository:** `/home/dianrobot/pkson`  
**Source commit:** `3e2a449f7cb72942b5f827595b4107ae89036b56`  
**Working tree:** DIRTY / untracked reboot-v9 content; this audit is bound to the inspected on-disk hashes below and does not claim a frozen release commit.  
**Godot:** `4.8.stable.official.6b1d9928d`  
**Tools:** Python 3.12.7, Pillow 10.4.0  
**Scope:** Six scene plates under `game/assets/scenes/`, 16 transparent props under `game/assets/props/`, `game/assets/icon.png`, their import sidecars, and six CanvasItem shaders under `game/shaders/`.  
**Prior audit:** `docs/reboot_v9/supervision/audit_s2_art_shaders.md` (art assets `REJECT` because 0 scene PNGs and 0 prop PNGs existed).

## [VERDICT]

**PASS**

All requested checks passed at the inspected snapshot:

- Scene plates: **6/6 PASS** (`1280x720`, RGB, zero asset-report problems, zero strict visual-audit warnings).
- Scene luminance/visual series: **6/6 PASS**: `dark_pixel_ratio = 0.0000`, `oversat_px = 0.0000`, `magenta_px = 0.0000`, `hud_ratio = 0.0000`; luminance range `0.2475–0.6170`.
- Props: **16/16 PASS** (`256x256`, RGBA, genuine transparent alpha, zero asset-report problems).
- Icon: **1/1 PASS** (`512x512`, RGB, 47,754 colors, valid project reference).
- Import metadata: **23/23 sidecars valid** (6 scene + 16 prop + 1 icon), with matching `source_file` and existing imported `.ctex` destinations.
- Shaders: **6/6 PASS** (`shader_type canvas_item;`, `reduced_motion` present and used, exactly **1** `hint_screen_texture` reader total).
- Failed gates, warnings, missing files, or unmeasured required inputs in this scoped audit: **0**.

Prior Stage 2 blockers are cleared: the scene and prop PNG denominators are no longer empty, and both machine auditors now run on non-empty asset sets.

## [FINDINGS / CHANGES]

No game files or assets were modified by this audit. Temporary machine reports and contact sheets were written under `/tmp/sup_s4_art/`; only this audit record was added under `docs/reboot_v9/supervision/`.

### 1. Scene Plates

Commands executed from `/home/dianrobot/pkson`:

```bash
python3 .agents/skills/create-game-assets/scripts/asset_report.py \
  game/assets/scenes/*.png --expect-size 1280x720 --json

python3 tools/reboot_v9/qa/check_visual_captures.py \
  --dir game/assets/scenes \
  --out-sheet /tmp/sup_s4_art/scenes_contact_sheet.png \
  --json /tmp/sup_s4_art/scenes_visual_report.json \
  --strict
```

Both commands exited `0` with empty stderr. `asset_report.py` reported `ok: true`, **6/6** files in `1280x720` RGB mode, each with `>65535` colors and `problems: []`. The strict visual auditor reported:

```text
[G4 PASS] frames=6 pass=6 fix=0 reject=0 global_blockers=0
```

| Scene plate | `lum_mean` | `dark_pixel_ratio` | `oversat_px` | Warmth index | Progression |
| --- | ---: | ---: | ---: | ---: | --- |
| `scene_00_title_warm_window.png` | 0.2780 | 0.0000 | 0.0000 | +0.1213 | PASS |
| `scene_01_rain_commute_store.png` | 0.2485 | 0.0000 | 0.0000 | -0.0176 | PASS; prologue |
| `scene_02_apt_night_desk.png` | 0.2661 | 0.0000 | 0.0000 | +0.1325 | PASS |
| `scene_03_hallway_outage_awning.png` | 0.2475 | 0.0000 | 0.0000 | +0.0256 | PASS |
| `scene_04_dusk_doorway_kitchen.png` | 0.3993 | 0.0000 | 0.0000 | +0.2894 | PASS |
| `scene_05_morning_open_window.png` | 0.6170 | 0.0000 | 0.0000 | +0.1830 | PASS; finale |

Progression check: `scene_05` versus `scene_01` passed with `lum_delta = +0.3685` and `warmth_delta = +0.2006`. Every plate also passed the dead/monochrome and broken-shader magenta checks; global warnings and blockers were both `0`.

All six original scene PNGs were opened and inspected directly. Observable content:

- `scene_00`: rain-streaked apartment window, residential high-rises, warm desk lamp, noodle bowl, chopsticks, pothos, and an unlettered note.
- `scene_01`: wet commute/storefront view with handrail and umbrella, green awning, lit food counter, steamer, and red plastic stool.
- `scene_02`: night apartment desk with rainy high-rises, warm lamp pool, hot bowl, phone, notebook, and plant.
- `scene_03`: old residential stairwell and pipes beside a rain-dark lane, canopy stall, steamer, AC units, and red stools.
- `scene_04`: domestic kitchen doorway at dusk, range-hood light, tiled wall, gas-stove cookware, thermos flask, hanging bag, and citrus.
- `scene_05`: bright open window and balcony with laundry, pothos, mug, framed photo, and an unlettered note.

Visual hard-reject scan result: **0/6** baked-in text/letters, **0/6** dark black voids, **0/6** cyberpunk neon treatments, **0/6** word-tile compositions. The plates show contemporary Chinese domestic/street specificity, material wear, warm/cool relational lighting, foreground/midground/background depth, and distinct time-of-day states. The filenames printed in the contact sheet are compositor labels and are not pixel content of the source plates.

### 2. Transparent Props

Command executed from `/home/dianrobot/pkson`:

```bash
python3 .agents/skills/create-game-assets/scripts/asset_report.py \
  game/assets/props/*.png --expect-size 256x256 --require-alpha --json
```

Exit code `0`, empty stderr, `ok: true`, **16/16** files passing:

- Format/mode: PNG, RGBA for **16/16**.
- Dimensions: `256x256` for **16/16**.
- Color count range: `6,669–22,188` colors across the set.
- Alpha extrema: `alpha_min = 0`, `alpha_max = 255` for **16/16**.
- Transparent-pixel coverage: `30,750–52,705` pixels per prop (`55.159%–80.421%`).
- Fully transparent pixels: `30,750–48,137` per prop.
- Outer-border proof: every pixel on the four image edges has alpha `0` for **16/16**; all four corners are alpha `0`. Content bounds are inset at least 18 px on every side.
- Asset-report `problems`: **0**.

The `game/assets/props/*.png` originals therefore contain genuine alpha cutouts, not opaque white boxes, baked checkerboards, or rectangular backgrounds. `build/reboot_v9/art_props_contact_sheet.png` was inspected directly and shows all **16/16** props as coherent cutouts: calendar note, desk lamp, envelope, mug, two phone states, porridge bag, radio, red stool, riceball, steaming bowl, sunset photo, peeled and whole tangerine, umbrella, and veggie bag. The checkerboard visible in the preview sheet is the sheet compositor backdrop; the source PNG border-alpha measurement above proves it is not baked into the assets.

### 3. Icon And Project Reference

Command executed from `/home/dianrobot/pkson`:

```bash
python3 .agents/skills/create-game-assets/scripts/asset_report.py \
  game/assets/icon.png --expect-size 512x512 --json
```

Result: exit `0`, `ok: true`, PNG RGB, `512x512`, `475,634` bytes, `47,754` colors, fully opaque (`alpha_min = alpha_max = 255`), `problems: []`.

Direct visual inspection: authored warm window/mug motif consistent with the project art, with readable silhouette and no baked text, dark void, neon, or word-tile styling.

Target Godot project reference: `game/project.godot:12` contains

```ini
config/icon="res://assets/icon.png"
```

so the `application/config/icon` reference resolves to the inspected file. `game/assets/icon.png.import` is present and validates `source_file="res://assets/icon.png"` with its `.ctex` destination present.

### 4. Import Sidecars

Validated across all scoped raster assets:

| Asset group | PNGs | `.png.import` sidecars | Valid source/type/destination | Imported `.ctex` present |
| --- | ---: | ---: | ---: | ---: |
| Scenes | 6 | 6 | 6/6 | 6/6 |
| Props | 16 | 16 | 16/16 | 16/16 |
| Icon | 1 | 1 | 1/1 | 1/1 |
| **Total** | **23** | **23** | **23/23** | **23/23** |

Every sidecar declares `importer="texture"`, `type="CompressedTexture2D"`, a matching `res://assets/...` source path, and a destination `.ctex` that exists under `game/.godot/imported/`.

### 5. Shaders

Source checks on all `game/shaders/*.gdshader` files:

| Shader | First code line | `reduced_motion` | `hint_screen_texture` | `hint_depth_texture` |
| --- | --- | ---: | ---: | ---: |
| `cinema_warm_grade.gdshader` | `shader_type canvas_item;` | Present + used | 0 | 0 |
| `condensation_wipe.gdshader` | `shader_type canvas_item;` | Present + used | **1 (sole reader)** | 0 |
| `diegetic_warm_rim.gdshader` | `shader_type canvas_item;` | Present + used | 0 | 0 |
| `rain_window_25d.gdshader` | `shader_type canvas_item;` | Present + used | 0 | 0 |
| `sunbeam_dust_25d.gdshader` | `shader_type canvas_item;` | Present + used | 0 | 0 |
| `warm_steam_rise.gdshader` | `shader_type canvas_item;` | Present + used | 0 | 0 |
| **Totals** | **6/6 canvas_item** | **6/6** | **1 total** | **0 total** |

`condensation_wipe.gdshader:7` is the single `hint_screen_texture` reader. No `motion_enabled` polarity or extra screen-texture reader appears in the six shader sources.

## [VERIFIED / GAPS]

Verified directly:

- Ran both mandated machine checks without suppressing output: scene `asset_report.py` exit `0`; strict `check_visual_captures.py` exit `0`; prop `asset_report.py` exit `0`; icon `asset_report.py` exit `0`.
- Inspected all six original scene plates directly and the generated scene contact sheet; inspected the prop contact sheet directly; inspected the icon directly.
- Measured alpha numerically for all 16 props, including edge/corner alpha and transparent-pixel coverage.
- Verified all 23 scoped PNG import sidecars and their `.ctex` destinations.
- Verified the icon reference in `game/project.godot` and the complete shader source contract.
- Confirmed no game files or assets were edited by this audit.

Scope boundary: this sub-audit verifies the requested art/prop/icon/sidecar/shader source deliverables. It does not claim a new hardware-GPU runtime capture or a release-wide frozen-commit sign-off; those are outside this kickoff's bar.

## Evidence Hashes

```text
SCENE PLATES
2f7d7a6679023d71039263fcc73e81bf68a75b989f7d272bda2ff3dc76b9ee5c  game/assets/scenes/scene_00_title_warm_window.png
b153a66a22f8ac670ba5cf251bc9f3d9925e0595028b4c4859e8215332a34839  game/assets/scenes/scene_01_rain_commute_store.png
0eef9880301aedebb3254d91b09f97fcc63d8a2f68ffd052304d126d3461512e  game/assets/scenes/scene_02_apt_night_desk.png
6f3da0246066abe5dc31b5ff565f80592b08021a3c1157bdc3e887fdcd789e24  game/assets/scenes/scene_03_hallway_outage_awning.png
b19fc201b60fa541162157d745ae852f28a146b4137b2be095bb4c4e88f1f88b  game/assets/scenes/scene_04_dusk_doorway_kitchen.png
2446c6fc9a8dfc266874bdae329ed788e68ef69864540d09e8d66b8c4aa2c3bb  game/assets/scenes/scene_05_morning_open_window.png

PROPS
f801b8c553d74e41fa1f5c9ff735db46e2c591b06c92a6c200b694fddad89411  game/assets/props/prop_calendar_note.png
98cf923aea80fe8bc55a7f78e0c759a118c9ce3c02d3dd4499fa704c2a0027e2  game/assets/props/prop_desk_lamp.png
bf2b17ac12b71739d7b6b09a58812f756abf8d1888ed99cfbc051e7220a8b329  game/assets/props/prop_envelope_stamp.png
0bee6914735ed413323cb322378ca9b0039b1984f0a44bd3e06ffcea3449ead5  game/assets/props/prop_hot_mug.png
d52e10d93ff9b44ed86919d354e0328807e1784eb7309fc8694ebe241735e08c  game/assets/props/prop_phone_flipped.png
c6f0dc5cace9f9b639deafb822a187403c0260f579a5cbab701f28cff945a349  game/assets/props/prop_phone_idle.png
953387f90cdbd55ec7334a2663d8e45b9784cb9669d57cf5c0d431dc7fbe072d  game/assets/props/prop_porridge_bag.png
6f0628459a99da6dcb17c7634413dc6ed5e8612ffa8781d63060518abfcc7344  game/assets/props/prop_radio.png
2f5f50705c3cf2a97bdf3e775ba27b96a53d2506a36441210f2b137127020898  game/assets/props/prop_red_stool.png
80d111653293a0dfa71a942dde1068f9fce61341cf8875e84ded85299983e3e3  game/assets/props/prop_riceball.png
4687ff5338efe6bf75ee3126e3c7fd0c092a39828fb192ce686dc43836f3885f  game/assets/props/prop_steaming_bowl.png
e8ee3899ce2f82601c0ffba34a471c4838de4c745e436a39c46b94263b20720a  game/assets/props/prop_sunset_photo.png
b169388c969be32ca761c6c8af924b70805049a27feb215995322b5e75469593  game/assets/props/prop_tangerine_peeled.png
918498cc2483be82de4f3ad6019358e1175967f3557ef850514e3d6cf6028f3a  game/assets/props/prop_tangerine_whole.png
da24e0b7c09efaf4bbf6c75b0afbfe556d08b79ecf0a2958e3a32f163af59feb  game/assets/props/prop_umbrella.png
4c5d1dd83b9ee64a9d4e0426dd63c1798513c9ad67f27a25aec0223662f3d058  game/assets/props/prop_veggie_bag.png

ICON
65c13e4384223c5d997031d6292c58f13833dc15ee651e6388c7350f1bb696b3  game/assets/icon.png

SHADERS
0b859a222f4736d85627f533f0a3f8c5b66e0177a14bd05e524927553bef8ae9  game/shaders/cinema_warm_grade.gdshader
fbecae0a9a11c92919a94bec4e30c8ef1a590863209809e62f888c1339c1fb09  game/shaders/condensation_wipe.gdshader
f749f6a2e45ac4e89e28d838106ee8f2d51e592341f5680f1102b866bde361b0  game/shaders/diegetic_warm_rim.gdshader
151dd56e84532b7f6f15411bc975f7114593bccb86ffade5bc0ab1e9f784b969  game/shaders/rain_window_25d.gdshader
0e6234cb155397228991b227c2559f63f6d19d8b547a13ba839f5b044ec258a0  game/shaders/sunbeam_dust_25d.gdshader
c3749bc51e5a1b8daa11a6370342fd336232c2c26c508e8001a56cc42620448f  game/shaders/warm_steam_rise.gdshader
```

**Final audit artifact:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s4_art_and_props.md`  
**Binary verdict:** `PASS`  
**Evidence counts:** 6/6 scene plates, 16/16 transparent RGBA props, 1/1 icon, 23/23 import sidecars, 6/6 CanvasItem shaders with exactly 1 screen-texture reader, 0 failures, 0 warnings.
