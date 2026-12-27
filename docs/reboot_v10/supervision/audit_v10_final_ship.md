# 《给明天留一份》 v10.0 Director's Cut — Final Ship Audit

**VERDICT: REJECT**

**Audit date (UTC):** 2026-12-27T02:23:32Z  
**Repository HEAD:** `c67c07894c39b9d59870a6cf24cd240fcd7e2bff`  
**Working tree:** dirty (`18` tracked modifications, `61` untracked entries); no clean release identity  
**Runtime:** Godot `4.8.stable.official.6b1d9928d`; Linux `6.8.0-163-generic x86_64`; X11 gallery metadata

## Gate Summary

| Gate | Verdict | Measured result |
|---|---|---|
| 1. Narrative & World | **REJECT** | `74` blockers; `1,054` narrative units; `2,179` subtitles with max `22`; `697` choices with lengths `3..8`; word-card runtime regressions `0`; family boundary irreversibility suites pass |
| 2. 3D Blender GLBs | **REJECT** | `53/53` valid glTF 2.0 and unique, but `2/53` exceed `10,000` triangles: `11,876` and `12,388` |
| 3. Audio & Disclosures | **PASS** | `325/325` OGGs decoded; `0` WAV; `7/7` age/Cantonese groups; `9` canonical buses defined, `7` used, `0` invalid/legacy; disclosures cover all `62` F5-TTS clips |
| 4. 3-Repo Skills | **REJECT** | `9/10` gates pass; audio-bus hygiene fails with `2` unknown `Voice` bus references |
| 5. Scenes, Props & RTX Gallery | **REJECT** | `10/10` scenes; `45` props; `24/24` live 1280x720 RTX 3070 frames and `24` unique hashes; strict visual audit passes only `21/24`; gallery evidence lacks explicit Vulkan renderer, UTC capture time, and per-frame hashes in the manifest |

## Detailed Evidence

### 1. Narrative & World — REJECT

Command:

```text
python3 /home/dianrobot/pkson/tools/v10/validate_v10_world.py --require-all
```

Exit code: `1`

Measured output:

- `[V10_WORLD FAIL]`: `157` files validated (`84/84` expected, `0` pending, `73` extra), `74` blockers, `0` warnings.
- Authored units: `1,054` total (`>= 1,000` required): routes `435`, vignettes `120`, deep conversations `140`, epilogue `144`, encounters `131`, interludes `84`.
- Hotspots: `111`; tiers: `333`; maximum anchor `y`: `0.75`.
- Subtitles: `2,179`; maximum visible length: `22` Unicode characters (`<= 22` required).
- Choice labels: `697`; observed lengths: `3..8` (`3..8` required).
- Blocker breakdown: `SCHEMA_MISMATCH=23`, `MISSING_REQUIRED_FIELD=25`, `EMPTY_HOTSPOTS=11`, `EMPTY_RITUALS=9`, `UNHANDLED_FAMILY_BOUNDARY_BEAT=3`, `EMPTY_EPILOGUE_BEATS=3`.
- Concrete boundary failures remain in `game/data/story/epilogue/ending_03_zhou_dry_umbrella.json` at `ep_zhou_05`, `ep_zhou_06`, and `ep_zhou_16`: each has `family_boundary_safe=false` without `boundary_alt_text`, `boundary_alt_thought`, or `boundary_skip=true`.

Word-card and ambient-only regression checks:

- Godot `test_v10_zero_wordcard_regression.gd`: `131/131` assertions pass across `295` files (`res://data` 172, `res://scenes` 1, `res://scripts` 122); `0` filename/content regressions.
- Reachable/player-facing production scan: `0` `FusionWordCard`, `FusionActDirector`, `WordBoard`, `字不听话`, or `ambient_beds_only` behavior.
- The only literal static hits are two entries in the schema's own denylist metadata at `game/data/story/story_schema_contract.json:198-199`; they are not runtime or player-visible content.

Family-boundary irreversibility:

- `domain_smoke_test.gd`: `52/52` pass; direct setter and reload cannot clear `family_boundary_locked`.
- `test_save_and_export_integrity.gd`: `96/96` pass; save/reload preserves the lock.
- `test_full_playthrough_e2e.gd`: `175/175` assertions pass across `9` playthroughs, including `test_family_boundary_locked_e2e` at `20/20`.

### 2. 3D Blender GLBs — REJECT

Required command:

```text
python3 /home/dianrobot/pkson/tools/v10/audit_v10_glbs.py --strict-expected
```

Exit code: `0` under the script's default `150,000`-triangle budget. Script result: `53/53` passed, `0` failed, `0` pending; total size `17,898.07 KB`; total triangles `279,088`.

Independent GLB validation against the task's stricter `<= 10,000` triangles/model bar:

- `53` GLB files, `53` unique SHA-256 hashes.
- `53/53` have a valid `glTF` binary header, glTF version `2`, complete declared length, valid UTF-8 JSON chunk, and `asset.version == "2.0"`.
- Maximum triangles: `12,388`.
- Violations: `2/53`:
  - `folded_umbrella_3d.glb`: `11,876` triangles.
  - `veggie_tote_3d.glb`: `12,388` triangles.

The supplied audit script's default triangle budget is `150,000`, so its PASS does not satisfy the requested `10,000`-triangle ceiling.

### 3. Audio & Disclosures — PASS

Required command:

```text
python3 /home/dianrobot/pkson/tools/v10/verify_v10_voice_coverage.py
```

Exit code: `0`

- JSON scanned: `164` (`data/audio=7`, `data/v10=157`, parse errors `0`).
- OGG references: `1,297`; broken references `0`; disk coverage `325/325`; zero-byte OGGs `0`.
- Raw WAVs in `game/`: `0`; runtime WAV references: `0`.
- Canonical AUD-4 layout: `9` buses present (`Master`, `Music`, `MusicDuck`, `Ambience`, `SFX`, `Voice_Close`, `Voice_Diegetic`, `UI`, `MicCapture`); `7` referenced in current JSON; invalid bus references `0`; legacy bus references `0`.
- Age/Cantonese coverage: `7/7` (`01_child=19`, `02_teen=61`, `03_young_adult=109`, `04_adult=148`, `05_middle_aged=120`, `06_elderly=90`, `07_cantonese=101`).

Full decode audit:

```text
python3 /home/dianrobot/pkson/tools/v10/audit_v10_audio_all.py --require-all-v10
```

Exit code: `0`

- Manifests: `6/6`; entries: `325`; decoded: `325/325`; unaudited: `0`.
- Raw WAVs: `0`; silent files: `0`; clipped files: `0`; maximum true peak: `-1.6 dBTP`.
- Upstream source WAVs verified: `295`; age groups: `7/7`; blockers: `0`; warnings: `0`.

Disclosure files present and non-empty:

- `game/AI_DISCLOSURE.md`
- `game/ASSETS_LICENSES.md`
- `game/LICENSE`

Manifest/disclosure agreement:

- Base F5-TTS: `26` clips (`hero_lines_manifest.json`), disclosed in `AI_DISCLOSURE.md` and `ASSETS_LICENSES.md`.
- v10 F5-TTS: `36` clips (`v10_hero_lines_manifest.json`), disclosed in `AI_DISCLOSURE.md` and `ASSETS_LICENSES.md`.
- Total AI/TTS-derived clips explicitly disclosed: `62/62`.
- Production audio legacy-token scan: `0` runtime legacy bus tokens; the only static legacy names occur in the schema's forbidden-token metadata.

### 4. 3-Repo Skills — REJECT

Required command:

```text
python3 /home/dianrobot/pkson/tools/v10/audit_3repo_skills_v10.py
```

Exit code: `1`

- Result: `9/10` gates pass, `1` blocker, `1` warning.
- Passing gates: `skills_infrastructure`, `typed_gdscript_and_compile`, `scenetree_builders_and_nodes`, `headless_testing_coverage`, `asset_hygiene_zero_raw_temp`, `save_safety_and_privacy`, `input_and_ui_hygiene`, `shaders_and_3d_essentials`, `visual_gates_and_export`.
- Failing gate: `audio_bus_hygiene` (`1` blocker).
- Exact blocker: `check_audio_buses.gd` found `2` unknown audio bus references named `Voice`:
  - `res://tests/v10/test_v10_main_boot_and_trays.gd:187`
  - `res://tests/v10/test_v10_main_boot_and_trays.gd:512`
- Warning: `23` raw `KEY_*` reads remain in `game/scripts/`.

### 5. Scenes, Props & RTX 3070 Gallery — REJECT

2D asset audit:

```text
python3 tools/v10/audit_v10_2d_art_all.py
```

Exit code: `0`

- Total PNGs audited: `74`; blockers `0`; warnings `0`.
- Scenes: `10/10`; props: `45` (`21` core + `24` v10); keepsakes: `9`; UI icons: `9/9`; launcher icon: `1/1`.
- Source scene calibration: all `10/10` are `1280x720`; `dark_pixel_ratio=0.0` and `oversat_pixel_ratio=0.0` for every scene.

Gallery inventory and independent measurement:

- `build/v10/gallery/` contains `24` PNGs and `24/24` manifest shots marked `v10_status=live`; `fallback_pending_shots=0`; `pending_artifacts_count=0`; `assertions_passed=105/105`; `failures=0`.
- Scene coverage: `10/10` distinct scene shots (`scene_00` through `scene_09`).
- Resolution: `24/24` are `1280x720`.
- File integrity: `24/24` exist; independently computed SHA-256 values produce `24` unique hashes and `0` duplicates.
- GPU metadata: adapter `NVIDIA GeForce RTX 3070`, vendor `NVIDIA`, display server `X11`, GPU API version `1.4.312`.
- HUD overlap: `0` frames with pairwise HUD overlap (`G4_HUD_OVERLAP = 0`).
- Dark-void regressions: `0`; maximum dark-pixel fraction is `0.1113%` (`09_scene_08_midnight_kitchen_corner.png`), well below a dark-void failure threshold. Three live frames contain a nonzero dark-pixel fraction; all ten source scene plates remain at exactly `0.0%`.

Strict visual audit:

```text
python3 tools/reboot_v9/qa/check_visual_captures.py --dir build/v10/gallery --require-gpu-manifest --strict
```

Exit code: `1`

- Result: `21/24` pass, `3/24` reject, `0` global blockers, `0` HUD-overlap frames.
- `13_wechat_phone_drawer_threads.png`: mean luminance `0.1694` is below `0.18`; HUD occlusion `23.1%` exceeds `16%`.
- `14_wechat_phone_boundary_safe.png`: mean luminance `0.1694` is below `0.18`; HUD occlusion `23.1%` exceeds `16%`.
- `16_scene_map_10_rooms_drawer.png`: HUD occlusion `38.0%` exceeds `16%`.

Gallery evidence gaps:

- `gallery_manifest.json` contains `0` per-frame hash fields, so its required hash metadata is incomplete even though independent hashing finds 24 distinct files.
- `gpu_capture_manifest.json` records the RTX 3070 adapter and API version but no explicit Vulkan renderer string or UTC capture timestamp; no retained full capture log is present under `build/v10/gallery/`.

## Release Identity Gate

The working tree is not clean (`18` tracked modifications and `61` untracked entries). Therefore the release cannot satisfy the rubric's clean-working-tree and frozen-release-identity requirements, even where individual runtime checks pass.

## Final Verdict

**VERDICT: REJECT**
