# Stage 2/3 Anti-Slacking Audit — Shaders & Art Assets

**Audit date (UTC):** 2026-12-26T15:31:13Z  
**Repository:** `/home/dianrobot/pkson`  
**Commit:** `3e2a449f7cb72942b5f827595b4107ae89036b56` (working tree dirty/untracked; evidence is bound to the on-disk snapshot, not a clean commit)  
**Godot:** `4.8.stable.official.6b1d9928d`  
**Scope:** all six `game/shaders/*.gdshader` files and all PNGs under `game/assets/scenes/` and `game/assets/props/`  
**Authority:** `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` §4 and §7.1–§7.4; `art/04_scene_plates_asset_spec.md`; `art/05_props_and_shaders_spec.md`

## [VERDICT]

**Subsystem result:**

- Shaders: **PASS** — 6/6 files are `shader_type canvas_item;`, match the canonical uniform API, contain zero executable spatial builtins, and compile/render with zero `SHADER ERROR` on both Godot 4.8 backends using the RTX 3070.
- Art assets: **REJECT / UNPROVEN** — `game/assets/scenes/` and `game/assets/props/` contain **0 PNG files**. Required scene plates and all 16 canonical props are absent, so `asset_report.py` and luminance measurement have zero inputs and every pixel gate is unmeasured.

**Binary Verdict: `REJECT`**

The shader foundation is real and passes. The art deliverable is not present, so Stage 2/3 cannot advance. `PASS_WITH_FIXES` is not justified because the required assets are missing inputs and all luminance gates are `NOT MEASURED`, not merely defects in delivered files.

## [FINDINGS / CHANGES]

### BLOCKER-01 — All scene plates and props are missing

- `game/assets/scenes/`: **0 files / 0 PNGs**.
- `game/assets/props/`: **0 files / 0 PNGs**.
- Missing scene composites: **6/6**.
- Missing canonical scene split plates: **24/24** (`00_far`, `01_mid`, `02_hero`, `03_foreground` for all six scenes).
- Missing canonical prop base PNGs: **16/16**.
- Missing art/05 prop state/variant PNGs: **69/69** (67 prop-prefixed assets plus `prop_veg_leaf_overlay_512.png` and `prop_seal_stamp_256.png`; exact spec inventory counted 69 unique `prop_*.png` names).
- **Real impact:** with no scene plate, `game/scripts/stage/scene_stage_25d.gd:837` falls back to `_create_warm_fallback_plate()` (`game/scripts/stage/scene_stage_25d.gd:1367`), producing a 160×90 generated gradient instead of the required 1920×1080 plate or 24 split layers. With no prop texture, `game/scripts/stage/scene_stage_25d.gd:995` hides the prop visual. The player therefore sees fallback gradients and invisible prop visuals rather than the required 2.5D art.
- **Luminance impact:** `lum_mean`, `dark_pixel_ratio`, and `oversat_px` have **0 measured values** for `scene_00`–`scene_05` and props. No asset can be credited with passing the luminance gates because no PNG exists.

### BLOCKER-02 — PNG tool and luminance checks had zero inputs

- `asset_report.py` invocations: **0** (`png_count = 0`; the script requires at least one file argument, so there was nothing to inspect).
- Python luminance checks executed: **0**.
- Required thresholds remain unverified: `lum_mean ∈ [0.18, 0.70]`, `dark_pixel_ratio <= 0.15`, `oversat_px <= 0.03`.
- Evidence: `docs/reboot_v9/supervision/evidence/s2_art_shaders/asset_inventory.json`.

### PASS-01 — All six shaders satisfy the canonical source contract

All six `.gdshader` files start with exactly `shader_type canvas_item;`. A comment-stripped scan found **0** occurrences of spatial-only builtins (`NORMAL`, `VIEW`, `ALBEDO`, `EMISSION`, `ROUGHNESS`, `METALLIC`, `TANGENT`, `BINORMAL`, world/view/projection matrices, `CAMERA_*`, `NODE_POSITION_*`, `DEPTH_TEXTURE`, `LIGHT`, `POSITION`). Only `condensation_wipe.gdshader` declares `hint_screen_texture`; there are **0** `hint_depth_texture`/normal-roughness hints.

| Shader | First line | Canonical uniforms | `reduced_motion = false` | Spatial builtins | `hint_screen_texture` |
| --- | --- | --- | ---: | ---: | ---: |
| `game/shaders/cinema_warm_grade.gdshader` | `shader_type canvas_item;` | 8/8 exact | Yes | 0 | No |
| `game/shaders/condensation_wipe.gdshader` | `shader_type canvas_item;` | 11/11 exact (incl. `screen_tex`, `wipe_mask`) | Yes | 0 | **Yes (sole)** |
| `game/shaders/diegetic_warm_rim.gdshader` | `shader_type canvas_item;` | 7/7 exact | Yes | 0 | No |
| `game/shaders/rain_window_25d.gdshader` | `shader_type canvas_item;` | 9/9 exact | Yes | 0 | No |
| `game/shaders/sunbeam_dust_25d.gdshader` | `shader_type canvas_item;` | 9/9 exact | Yes | 0 | No |
| `game/shaders/warm_steam_rise.gdshader` | `shader_type canvas_item;` | 8/8 exact | Yes | 0 | No |

Canonical uniform sets verified verbatim:

- `cinema_warm_grade`: `vignette_strength`, `grain_amount`, `warm_lift`, `warm_tint`, `center_safe_radius`, `exposure`, `reduced_motion`, `grade_enabled`
- `condensation_wipe`: `screen_tex`, `wipe_mask`, `glass_mask`, `fog_amount`, `fog_color`, `clear_lod`, `refraction_px`, `rain_amount`, `edge_gain`, `breath`, `reduced_motion`
- `diegetic_warm_rim`: `response_mask`, `response_amount`, `response_tint`, `rim_power`, `warm_fill`, `breath`, `reduced_motion`
- `rain_window_25d`: `rain_amount`, `fog_amount`, `time_scale`, `wind_tilt`, `drop_scale`, `highlight_gain`, `tint_color`, `glass_mask`, `reduced_motion`
- `sunbeam_dust_25d`: `beam_mask`, `beam_tint`, `beam_strength`, `dust_amount`, `dust_speed`, `modulate_amp`, `night_cap`, `light_phase`, `reduced_motion`
- `warm_steam_rise`: `steam_amount`, `rise_speed`, `curl_amp`, `steam_tint`, `noise_tex`, `octaves`, `soft_edge`, `reduced_motion`

`motion_enabled` appears **0 times** across all six files. `reduced_motion` is declared as `bool = false` in every file. The canonical polarity lock is preserved.

### PASS-02 — Godot 4.8 hardware compile/render results on both backends

The six shaders were copied into a temporary Godot 4.8 project, instantiated on six rendered `TextureRect` nodes with all sampler uniforms supplied, rendered for three frames plus `frame_post_draw`, and exited cleanly.

| Backend | Device / driver | Exit | `SHADER ERROR` / compilation failures | Standalone `ERROR:` | Render marker |
| --- | --- | ---: | ---: | ---: | --- |
| Mobile / Vulkan | NVIDIA GeForce RTX 3070; Vulkan 1.4.312 Forward Mobile | 0 | 0 | 0 | `SHADER_AUDIT_RENDER_OK` |
| Compatibility / OpenGL | NVIDIA GeForce RTX 3070; OpenGL 3.3 NVIDIA 580.196.07 | 0 | 0 | 0 | `SHADER_AUDIT_RENDER_OK` |

Full logs:

- `docs/reboot_v9/supervision/evidence/s2_art_shaders/vulkan_mobile.log` (174 lines; 0 error/warning lines)
- `docs/reboot_v9/supervision/evidence/s2_art_shaders/opengl_compatibility.log` (70 lines; 0 error/warning lines)

Exact reproduction commands:

```bash
cp game/shaders/*.gdshader /tmp/shader_audit/shaders/
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
  xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --audio-driver Dummy --rendering-method mobile --rendering-driver vulkan \
  --path /tmp/shader_audit --verbose

__GLX_VENDOR_LIBRARY_NAME=nvidia LIBGL_ALWAYS_SOFTWARE=0 \
  xvfb-run -a -s "-screen 0 1280x720x24 +extension GLX +render -noreset" \
  godot --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3 \
  --path /tmp/shader_audit --verbose
```

Note: `get_shader_uniform_list()` returns the ten externally settable material uniforms for `condensation_wipe`; `screen_tex` is present at source line 7 as `hint_screen_texture` and is engine-bound by the renderer, so the runtime list omits it. Source contract verification confirms all 11 canonical uniform names are present.

## Missing Scene Plates (6/6 missing)

Minimum Stage 2/3 composite paths under `game/assets/scenes/`:

```text
game/assets/scenes/scene_00_title_warm_window.png       MISSING
game/assets/scenes/scene_01_rain_commute_store.png      MISSING
game/assets/scenes/scene_02_apt_night_desk.png          MISSING
game/assets/scenes/scene_03_hallway_outage_awning.png   MISSING
game/assets/scenes/scene_04_dusk_doorway_kitchen.png    MISSING
game/assets/scenes/scene_05_morning_open_window.png     MISSING
```

Canonical four-layer upgrade set under each `game/assets/scenes/<scene_id>/` (**24/24 missing**):

| Scene ID | `00_far.png` | `01_mid.png` | `02_hero.png` | `03_foreground.png` |
| --- | --- | --- | --- | --- |
| `scene_00_title_warm_window` | MISSING | MISSING | MISSING | MISSING |
| `scene_01_rain_commute_store` | MISSING | MISSING | MISSING | MISSING |
| `scene_02_apt_night_desk` | MISSING | MISSING | MISSING | MISSING |
| `scene_03_hallway_outage_awning` | MISSING | MISSING | MISSING | MISSING |
| `scene_04_dusk_doorway_kitchen` | MISSING | MISSING | MISSING | MISSING |
| `scene_05_morning_open_window` | MISSING | MISSING | MISSING | MISSING |

## Missing Props (16/16 canonical base PNGs missing)

Canonical base path under `game/assets/props/`, with the number of additional art/05 state/variant PNGs declared in the production spec:

| # | `prop_id` | Required base PNG | Status | art/05 state/variant PNGs (all missing) |
| :-: | --- | --- | --- | ---: |
| 01 | `prop_tissue_pack` | `game/assets/props/prop_tissue_pack.png` | MISSING | 4 |
| 02 | `prop_veg_bag` | `game/assets/props/prop_veg_bag.png` | MISSING | 3 |
| 03 | `prop_fog_glass` | `game/assets/props/prop_fog_glass.png` | MISSING | 1 |
| 04 | `prop_riceball` | `game/assets/props/prop_riceball.png` | MISSING | 5 |
| 05 | `prop_phone` | `game/assets/props/prop_phone.png` | MISSING | 5 |
| 06 | `prop_rain_window` | `game/assets/props/prop_rain_window.png` | MISSING | 2 |
| 07 | `prop_voice_lamp` | `game/assets/props/prop_voice_lamp.png` | MISSING | 5 |
| 08 | `prop_warm_bag` | `game/assets/props/prop_warm_bag.png` | MISSING | 4 |
| 09 | `prop_calendar_note` | `game/assets/props/prop_calendar_note.png` | MISSING | 4 |
| 10 | `prop_hot_cup` | `game/assets/props/prop_hot_cup.png` | MISSING | 6 |
| 11 | `prop_noodle_bowl` | `game/assets/props/prop_noodle_bowl.png` | MISSING | 6 |
| 12 | `prop_tangerine` | `game/assets/props/prop_tangerine.png` | MISSING | 6 |
| 13 | `prop_radio` | `game/assets/props/prop_radio.png` | MISSING | 5 |
| 14 | `prop_desk_lamp` | `game/assets/props/prop_desk_lamp.png` | MISSING | 3 |
| 15 | `prop_thermos` | `game/assets/props/prop_thermos.png` | MISSING | 3 |
| 16 | `prop_fold_seal` | `game/assets/props/prop_fold_seal.png` | MISSING | 5 |

Full art/05 prop-PNG inventory includes **69/69 missing** unique `prop_*.png` names (the 67 per-prop files above plus `prop_veg_leaf_overlay_512.png` and `prop_seal_stamp_256.png`). At minimum, Stage 3 must close **6 composite scene PNGs (or 24 split plates) + 16 canonical prop base PNGs**; full art/05 closure also requires the stated state/variant PNGs, independent contact shadows, rim masks, and prop canvases/pivots.

## [VERIFIED / GAPS]

**Verified:**

- Source-level scan: 6/6 shader headers, 6/6 exact canonical uniform sets, 0 spatial builtin hits, 0 `motion_enabled`, 0 depth texture hints, 1 sole `hint_screen_texture` in `condensation_wipe.gdshader`.
- Godot 4.8 hardware render compile: Mobile/Vulkan and Compatibility/OpenGL both exited 0 with zero `SHADER ERROR` and zero standalone `ERROR:` lines.
- Asset inventory: both target directories exist and contain 0 PNGs; 6/6 composites, 24/24 split plates, 16/16 canonical prop base PNGs, and 69/69 art/05 prop PNGs are missing.
- Evidence files: `asset_inventory.json`, `vulkan_mobile.log`, `opengl_compatibility.log` under `docs/reboot_v9/supervision/evidence/s2_art_shaders/`.

**Gaps:**

- `asset_report.py` could not be invoked because the PNG set is empty; its dimensions, alpha, color-count, and transparency checks remain unproven for all future assets.
- No luminance measurements exist for any scene plate or prop, so `lum_mean`, `dark_pixel_ratio`, and `oversat_px` gates remain unproven; this is the direct cause of the `REJECT` verdict.
- No live `game/main.tscn` capture was performed; the shader render test was a temporary Godot 4.8 render harness because the real scene assets are absent.
- Working tree is dirty/untracked, so this audit is snapshot-bound and is not commit-clean evidence.

**Required Stage 3 closure:** deliver the six scene plates and all 16 props at their canonical `res://assets/scenes/` and `res://assets/props/` paths, run `asset_report.py` on every PNG, and rerun the Python luminance gate with `lum_mean ∈ [0.18, 0.70]`, `dark_pixel_ratio <= 15%`, and `oversat_px <= 3%` before re-audit.
