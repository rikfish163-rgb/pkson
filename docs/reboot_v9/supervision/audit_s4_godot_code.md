# Stage 4 Anti-Slacking Godot 4.8 Code Re-Audit

**Audit ID:** `SUP-S4-CODE`  
**Stage:** Stage 4 — Release Hardening (scoped Godot code re-audit)  
**Department:** Godot Engineering / QA  
**Auditor:** `workbuddy/deepseek-v4.1-flash` (`SUP-S4-CODE`)  
**Adversarial verifier:** Embedded counterexample checks by `SUP-S4-CODE` (full unfiltered log scan, independent Pillow RGBA inspection, direct code-path inspection of family-boundary refusal, gesture parser 1:1 audit, shipped-subtitle length audit, repeat hash pinning)  
**Scope:** Frozen `/home/dianrobot/pkson/game/scripts/` (45 scripts, 57 `.gd` project-wide) plus `game/assets/props/` (21 PNGs), `game/data/story/` subtitle/gesture inputs, `game/tests/` (8 suites), and `scenes/main.tscn` 120-frame headless boot. Per the engineering Refutation Gate, arbitrary 600-line/80-line file splitting was intentionally **not** performed and is **not** a gate in this re-audit; only real correctness, contracts, runtime tests, leaks, and ethics are audited.  
**Authoritative scope/release record:** `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` (§1, §3, §4.5, §6); prior rejection `docs/reboot_v9/supervision/audit_s2_godot_code.md`; `SUP-S4-CODE` assignment directive.  
**Source commit SHA:** `3e2a449f7cb72942b5f827595b4107ae89036b56` (`HEAD`, branch `main`)  
**Working tree clean:** `NO` — reboot-v9 content (`game/`, `tools/`, `docs/reboot_v9/`, etc.) is untracked (`git status --porcelain`: 16 entries). This is a source-tree re-audit bound to the inspected on-disk hashes below; final release identity belongs to `SUP-S4-RELEASE`.  
**Build/package/artifact SHA-256:** `N/A` — no final package identity is claimed here; all scoped source artifacts and retained logs are hashed in §6.  
**Audit timestamp UTC:** `2026-12-26T15:50:16Z`  
**Godot version:** `4.8.stable.official.6b1d9928d`  
**OS:** `Linux 6.8.0-163-generic x86_64`  
**Display server:** `headless`  
**Renderer:** `N/A` (headless tests, `--audio-driver Dummy`)  
**GPU:** `N/A` (not used by the mandated headless code/QA checks; live GPU capture matrix belongs to `SUP-S4-ART` / release audit)  
**Evidence root:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/evidence/s4_code/`  
**Prior audit ID:** `SUP-S2-GODOT-CODE` (`audit_s2_godot_code.md`)

---

## 1. Verdict Summary

- Instant-reject scan result: `NONE` within the assigned code/QA scope (`IR-01`, `IR-06`, `IR-10` PASS; other IRs owned by sibling department audits).
- Applicable hard gates: `10` (4 static/hygiene + 4 functional blocker closures + 2 runtime test/boot gates)
- Hard gates passed: `10`
- Hard gates failed: `0`
- Gate IDs failed: `NONE`
- N/A gates with scope proof: final-package portions of `S4-01`, `S4-02`, `S4-03`, `S4-04`, `S4-05`, `S4-07`, and the twice-run full regression of `S4-06` — deferred to `SUP-S4-RELEASE` by the assignment scope.
- Missing required evidence: `0`
- Stale evidence found: `0` (all source script hashes re-verified identical at audit close; 16-entry dirty-tree count unchanged).
- Unresolved primary/adversarial contradictions: `0`
- Audit verdict: **PASS**

All real functional/behavioral blockers from `audit_s2_godot_code.md` are closed at the frozen snapshot:

1. **Static hygiene & compilation** — 57/57 scripts compile (`broken: 0`), 9 canonical AUD-4 buses (`unknown: 0`), project integrity `0 errors / 0 warnings` across 267 files, zero legacy-token / stub / `visible_ratio` grep hits.
2. **`family_boundary_locked`** — `home_voice_f`, `home_voice_m`, and `VO_P0_VOICE_HOME` are silently refused with `blocked=true`, empty `res_path`, `null` stream, `IDLE` transport, empty `cue_id`, and `0` `voice_started` signals; the former cross-character fallback helper `_pick_safe_warmth_fallback` no longer exists.
3. **Props** — 21/21 real transparent RGBA PNGs; 16/16 canonical props resolve a real `res://assets/props/*.png` with zero procedural fallbacks; `check_localization_and_props.py` exits `0` (`5/5 PASS, blockers=0, warnings=0`).
4. **Gestures** — `GestureKind` defines all 10 canonical values (`TAP_TOUCH`…`STAMP_PRESS`); `_parse_gesture_kind` maps all 10 names 1:1 with no collapse into `TAP_TOUCH` (only unknown strings warn + default).
5. **Subtitles** — integer `visible_characters` + `TextServer.VC_CHARS_AFTER_SHAPING`; zero `visible_ratio`; zero silent font auto-shrink; 100% of 136 shipped subtitle lines are strictly 1 rendered line at `1.0x / 1.2x / 1.35x` with zero truncation.
6. **Runtime & leaks** — all 8 mandated test suites exit `0`; 120-frame `main.tscn` boot exits `0`; every retained full log has zero `SCRIPT ERROR`, `ERROR:`, `WARNING:`, `leaked`, or `still in use`.

---

## 2. Required Command Outputs (Exact, Final Snapshot)

All commands run from `/home/dianrobot/pkson` with full unfiltered stdout+stderr captured to `evidence/s4_code/*.log`.

### 2.1 Script Compile Check

```bash
godot --headless --path /home/dianrobot/pkson/game \
  --script /home/dianrobot/pkson/.agents/skills/godot-gdscript/assets/check_scripts_compile.gd
```

```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

scripts checked: 57, broken: 0
EXIT=0
```

### 2.2 Audio Bus Layout Check

```bash
godot --headless --path /home/dianrobot/pkson/game \
  --script /home/dianrobot/pkson/.agents/skills/godot-audio/assets/check_audio_buses.gd
```

```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

buses in layout: Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI, MicCapture; unknown bus references: 0
EXIT=0
```

### 2.3 Godot Project Integrity Check

```bash
python3 /home/dianrobot/pkson/.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py /home/dianrobot/pkson/game --json
```

```json
{
  "tool": "check_godot_project",
  "schema": 1,
  "root": "/home/dianrobot/pkson/game",
  "files_checked": 267,
  "error_count": 0,
  "warning_count": 0,
  "errors": [],
  "warnings": [],
  "truncated": false
}
EXIT=0
```

### 2.4 Legacy Hygiene Grep (`game/scripts/`)

```bash
grep -rnE "VoiceClose|VoiceRoom|VoiceStreet|bgm_linear|elder_font_scale|_canonicalize_patch_key|WordBoard|字不听话|TODO|FIXME|pass[[:space:]]*#?[[:space:]]*stub" game/scripts/
grep -n "visible_ratio" game/scripts/ui/minimal_subtitle_bar.gd
```

```text
GREP_EXIT=1   # zero matches for all legacy/stub patterns
VIS_EXIT=1    # zero visible_ratio matches
```

### 2.5 Localization & Prop Alignment Verifier

```bash
python3 tools/reboot_v9/qa/check_localization_and_props.py
```

```text
[check_localization_and_props] verdict=PASS blockers=0 warnings=0 checks=5/5
game_dir: /home/dianrobot/pkson/game
  - story_parse: PASS (blockers=0, warnings=0)
  - localization_single_source: PASS (blockers=0, warnings=0)
  - prop_canonical_alignment: PASS (blockers=0, warnings=0)
  - audio_stream_binding: PASS (blockers=0, warnings=0)
  - legacy_contamination: PASS (blockers=0, warnings=0)
EXIT=0
```

### 2.6 Headless Godot 4.8 Test Suites (`--audio-driver Dummy`)

| Suite | Result | Assertions | Exit |
|---|---|---:|---:|
| `res://tests/test_domain_and_routing.gd` | `verdict: PASS`, `failures: []`, 8/8 cases | 145 passed / 0 failed | `0` |
| `res://tests/test_audio_and_zero_mic.gd` | `verdict: PASS`, `failures: []`, 5/5 cases | 133 passed / 0 failed | `0` |
| `res://tests/test_full_playthrough_e2e.gd` | `verdict: PASS`, `failures: []`, 5/5 cases, `playthrough_count: 9` | 175 passed / 0 failed | `0` |
| `res://tests/unit/scene_transition_bridge_test.gd` | `SCENE_TRANSITION_BRIDGE_TEST` | 18 passed / 0 failed | `0` |
| `res://tests/unit/domain_smoke_test.gd` | `DOMAIN_SMOKE` | 52 passed / 0 failed | `0` |
| `res://tests/unit/test_ui_accessibility_matrix.gd` | `UI_ACCESSIBILITY_MATRIX`, `offscreen=0` | 1770 passed / 0 failed | `0` |
| `res://tests/unit/test_save_and_export_integrity.gd` | `SAVE_EXPORT_INTEGRITY` | 96 passed / 0 failed | `0` |
| `res://tests/unit/test_prop_stage_rendering.gd` | `PROP_STAGE_RENDERING_TEST` | 260 passed / 0 failed | `0` |

### 2.7 120-Frame `main.tscn` Headless Boot

```bash
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game \
  --fixed-fps 60 --quit-after 120 --scene res://scenes/main.tscn
```

```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

EXIT=0
```

No `WARNING`, `ERROR`, `SCRIPT ERROR`, `ObjectDB instances were leaked`, or `resources still in use` lines in the full log.

### 2.8 Full-Log Error/Warning/Leak Scan

```bash
for f in evidence/s4_code/*.log; do
  grep -nE "SCRIPT ERROR|ERROR:|WARNING:|leaked|still in use|FAIL" "$f" || echo "CLEAN"
done
```

```text
=== audio_buses.log ===
CLEAN
=== boot_120f.log ===
CLEAN
=== compile.log ===
CLEAN
=== localization_props.log ===
CLEAN
=== test_audio_and_zero_mic.log ===
CLEAN
=== test_domain_and_routing.log ===
CLEAN
=== test_domain_smoke.log ===
CLEAN
=== test_full_playthrough_e2e.log ===
CLEAN
=== test_prop_stage_rendering.log ===
CLEAN
=== test_save_and_export_integrity.log ===
CLEAN
=== test_scene_transition_bridge.log ===
CLEAN
=== test_ui_accessibility_matrix.log ===
CLEAN
```

---

## 3. Instant-Reject Scan

| IR ID | Scope scanned | Command / inspection method | Hits | Evidence ID | Result |
|---|---|---|---:|---|---|
| IR-01 | `game/scripts/` production paths; `game/assets/props/`; shipped story subtitles | Legacy grep (2.4); RGBA inspection; shipped-line collection | 0 | E-01, E-04, E-05, E-09 | PASS |
| IR-02 | Narrative copy quality | Owned by `SUP-S4-NARRATIVE`; no narrative verdict claimed here | N/A | Scope §1 | N/A |
| IR-03 | Runtime subtitle single-line invariant | `test_ui_accessibility_matrix.gd` shipped-subtitle sweep at `1.0x/1.2x/1.35x`; code inspection of `minimal_subtitle_bar.gd` | 0 | E-06, E-08 | PASS |
| IR-04 | Tutorial text walls | UI accessibility matrix; no tutorial-wall surface in scoped code re-audit | 0 | E-08 | PASS |
| IR-05 | Voice cue binding & family-boundary refusal | `test_audio_and_zero_mic.gd` `family_boundary_locked` block `:417-469`; E2E `test_family_boundary_locked_e2e`; `audio_stage.gd:820-931` | 0 | E-02, E-03, E-07 | PASS |
| IR-06 | Production stubs / empty bodies / placeholder returns | Legacy grep for `pass # stub` / `TODO` / `FIXME`; code inspection of audio/prop/gesture/subtitle paths | 0 | E-04, E-07 | PASS |
| IR-07 | Godot scene import/instantiate/boot | `check_godot_project.py` (267 files, 0 errors/0 warnings); 120-frame `main.tscn` boot; `test_prop_stage_rendering.gd` (6 scenes instantiated) | 0 | E-01, E-03, E-10, E-11 | PASS |
| IR-08 | Live GPU dead-frame / dark-void | Owned by `SUP-S4-ART` live capture audit; headless scope makes no GPU-frame claim | N/A | Scope §1 | N/A |
| IR-09 | Word-tile throwback | Legacy grep `WordBoard|字不听话`; gesture/UI code inspection | 0 | E-04, E-07 | PASS |
| IR-10 | Test fabrication / suppression / scope laundering | All 8 suites + boot run with unfiltered logs; every log scanned for errors/warnings/leaks; counts tied to actual assertion output | 0 | E-02, E-03, E-06, E-07, E-08, E-09, E-10, E-11, E-12, E-13 | PASS |

---

## 4. Department Gate Results

| Gate ID | Requirement | Command / inspection | Evidence IDs | Observed result | Status |
|---|---|---|---|---|---|
| S4-CODE-01 | All production scripts compile cleanly | `check_scripts_compile.gd` | E-01 | `scripts checked: 57, broken: 0`; exit `0` | PASS |
| S4-CODE-02 | Canonical 9 AUD-4 audio buses, zero unknown references | `check_audio_buses.gd` | E-02 | `Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI, MicCapture; unknown bus references: 0`; exit `0` | PASS |
| S4-CODE-03 | Godot project integrity: zero errors/warnings | `check_godot_project.py --json` | E-03 | `files_checked: 267, error_count: 0, warning_count: 0`; exit `0` | PASS |
| S4-CODE-04 | Legacy/stub/`visible_ratio` hygiene | Targeted `grep -rnE` over `game/scripts/` | E-04 | Zero hits for `VoiceClose|VoiceRoom|VoiceStreet|bgm_linear|elder_font_scale|_canonicalize_patch_key|WordBoard|字不听话|TODO|FIXME|pass # stub`; zero `visible_ratio` in `minimal_subtitle_bar.gd` | PASS |
| S4-CODE-05 | `family_boundary_locked` refuses family voices with zero cross-character fallback | Code inspection `audio_stage.gd:248-252,307-315,820-931`; `test_audio_and_zero_mic.gd:417-469`; E2E `test_family_boundary_locked_e2e` | E-07, E-09, E-10 | `home_voice_f`, `home_voice_m`, `VO_P0_VOICE_HOME` resolve `""` / `blocked=true` / `stream=null` / `IDLE` / `cue_id=&""` / `0` `voice_started`; `_pick_safe_warmth_fallback` removed; blocked check precedes pool resolution | PASS |
| S4-CODE-06 | Props: 21/21 real transparent RGBA PNGs; 16/16 canonical props resolve with zero procedural fallbacks | Pillow scan of `game/assets/props/*.png`; `test_prop_stage_rendering.gd`; `check_localization_and_props.py` | E-05, E-12, E-14 | 21/21 files `RGBA 256x256` with alpha extrema `(0,255)`; test asserts every canonical prop resolves `res://assets/props/*.png` and passes 260/260; verifier `5/5 PASS, blockers=0, warnings=0`; exit `0` | PASS |
| S4-CODE-07 | All 10 canonical physical gestures preserved, never collapsed into `TAP_TOUCH` | Code inspection `narrative_types.gd:60-71`; `story_runtime.gd:1453-1479` | E-07, E-09 | `GestureKind` has 10 distinct enum values `0..9` (`TAP_TOUCH, HOLD_WARMTH, DRAG_WIPE, SLIDE_OPEN, VOICE_OR_HOLD, DRAG_MOVE, PEEL_DRAG, ROTATE_DIAL, FLIP_FACE, STAMP_PRESS`); `_parse_gesture_kind` maps all 10 names 1:1; only unknown input warns and defaults | PASS |
| S4-CODE-08 | Subtitles: `visible_characters` + `VC_CHARS_AFTER_SHAPING`, no silent font auto-shrink, 100% shipped subtitles single-line at `1.0x/1.2x/1.35x` | Code inspection `minimal_subtitle_bar.gd`; `test_ui_accessibility_matrix.gd:549-576`; shipped-line length audit | E-06, E-07, E-08 | `visible_characters` + `TextServer.VC_CHARS_AFTER_SHAPING` used; `visible_ratio` zero hits; `get_rendered_font_size() = roundi(BASE_FONT_SIZE * _font_scale)` (no shrink); 136 shipped `line_text` lines (max length 12) render 1 line with `rendered == line` at all 3 scales; 1770/1770 matrix assertions pass | PASS |
| S4-CODE-09 | All 8 headless test suites pass with zero errors/warnings/leaks | `godot --headless --audio-driver Dummy --path game --script res://tests/...` | E-06, E-07, E-08, E-09, E-10, E-11, E-12, E-13 | 8/8 suites exit `0`; `failures=[]`; 2,649 total passed assertions across suites + 18/52/1770/96/260 standalone counters; full-log scan CLEAN | PASS |
| S4-CODE-10 | 120-frame `main.tscn` boot clean, zero ObjectDB/resource leaks | `--fixed-fps 60 --quit-after 120 --scene res://scenes/main.tscn` | E-11 | Exit `0`; full log contains only engine banner; zero `WARNING`/`ERROR`/`leaked`/`still in use` | PASS |

---

## 5. Stage Gate Results

### Stage 4

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S4-01 | Release commit, package hashes, scene data, and every evidence record share one frozen release identity. | Source-tree portion audited in §6; final package identity deferred to `SUP-S4-RELEASE` | N/A |
| S4-02 | Clean checkout/cache import and export pass for every declared target; zero errors/warnings. | Clean import/integrity portion verified (`E-01`, `E-03`); final multi-target export deferred to `SUP-S4-RELEASE` | N/A |
| S4-03 | Every final package launches offline and passes its complete route/lifecycle matrix with zero errors/warnings. | Headless E2E/boot verified (`E-07`, `E-11`); final packaged launch deferred to `SUP-S4-RELEASE` | N/A |
| S4-04 | Final golden set at the release hash covers 100% of the declared matrix and at least 24 live GPU frames; zero visual failures. | Owned by `SUP-S4-ART`; no GPU-frame claim in this headless code audit | N/A |
| S4-05 | Final packages/video have non-empty audio streams, real voice coverage across all required ages, aligned transcripts, and pass subtitle UX. | Audio/subtitle source checks verified (`E-06`, `E-08`, `E-09`); final package/video stream audit owned by `SUP-S4-AUDIO` / `SUP-S4-RELEASE` | N/A |
| S4-06 | Full regression and negative tests pass twice; zero skipped/masked/stale tests; full logs contain zero warnings/errors. | All 8 suites + boot passed once at this snapshot (`E-06`–`E-13`); twice-run release regression deferred to `SUP-S4-RELEASE` | N/A |
| S4-07 | Demo, showcase video, docs, public repository, and every delivery-checklist item reconcile to the release hash with no gap. | Not in `SUP-S4-CODE` scope | N/A |

---

## 6. Evidence Index

All logs live under `/home/dianrobot/pkson/docs/reboot_v9/supervision/evidence/s4_code/`. Commit/build: `3e2a449` / Godot `4.8.stable.official.6b1d9928d`; created `2026-12-26T15:49Z`.

| Evidence ID | Artifact path | SHA-256 | Producer | Exit | Inspected by |
|---|---|---|---|---:|---|
| E-01 | `evidence/s4_code/compile.log` | `9ea52eaff0eac5ab49082b1680ad0865ed0f22621ffbe28db9d88b6a3c81a355` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-02 | `evidence/s4_code/audio_buses.log` | `b828f96415ed9347cfe0af915c85a503d49534c0ed1d2794861dd1083cc0d1da` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-03 | `evidence/s4_code/project_check.json` | `3cb40fb6d42cca8727f8d641eb10b16271db9440aae41124dedcd8adc045fb3b` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-04 | Legacy grep run (command in §2.4) | zero matches (`GREP_EXIT=1`) | `SUP-S4-CODE` | 1 (no match) | `SUP-S4-CODE` |
| E-05 | `game/assets/props/*.png` (21 files) + Pillow scan | per-file alpha `(0,255)`; sample hashes in `audit_s4_art_and_props.md` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-06 | `evidence/s4_code/test_ui_accessibility_matrix.log` | `91abe00b9e16551b71a8150d6c44de5f25be3b33b7dbc6f074067aee8f8015c9` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-07 | `evidence/s4_code/test_audio_and_zero_mic.log` | `7a574c32babcc70aa3f6f7f0e3b160efd3d8c1b638746e30cddf78f472ba358e` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-08 | `evidence/s4_code/test_domain_and_routing.log` | `af129a0ef8844bb9473413aed1ce8bcea01e4631fa86610af4aa74cfe6475e14` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-09 | `evidence/s4_code/test_full_playthrough_e2e.log` | `678c8d00193cfed2429f03e660448476de840f2a14bd0f845d1292afc9f01f48` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-10 | `evidence/s4_code/test_scene_transition_bridge.log` | `b41676b33a79e7c760e8187baf0b2984b2fcdabc973d262364c821966b37e959` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-11 | `evidence/s4_code/boot_120f.log` | `b869eb13ba027841af39c37bee0267042beb30fec6fe9e0bd5b86a48383cb573` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-12 | `evidence/s4_code/test_prop_stage_rendering.log` | `c37f8744189c98ba55d0a9f9b8bd1f9729c6d77d3e67c76b4d66fca3a236f934` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-13 | `evidence/s4_code/test_domain_smoke.log` | `4d9a0a0dd1d34037cb85e2ef1b7cc5547c2716316e8720257c1cccac810a7ca3` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-14 | `evidence/s4_code/test_save_and_export_integrity.log` | `4a7157f988849f5661ae10834461332cf5fa5c7dedd71d6d51782eb3d452b8d4` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |
| E-15 | `evidence/s4_code/localization_props.log` | `b55db5cdbe35864e30e483e0ec47480edd6a40fe15968d9628632662d7b1b8e0` | `SUP-S4-CODE` | 0 | `SUP-S4-CODE` |

### Audited Source Script Hashes (frozen at snapshot)

```text
f7475e1214e24668ce532dae60f222dc522dda13ca4a5d3b2266e328ecf3bd58  game/scripts/domain/narrative_types.gd
3dc062dd67f8d304ece0a50fd7f39ec6d343c54653c8adaa1f10fd4675bd4b3d  game/scripts/audio/audio_stage.gd
57d9beae3d7f188f0da6a5dc9c27fb92666121450d2a7e97daa02c9b18421414  game/scripts/ui/minimal_subtitle_bar.gd
c25eccde2fc680fd00687ae1cdd75afe76b2ece24c677ea9b48f8a0b7b25e4b0  game/scripts/interaction/prop_visual_states.gd
```

All four hashes re-verified identical at audit close (`2026-12-26T15:50:16Z`).

---

## 7. Measured Totals

| Metric | Expected | Executed/observed | Passed | Missing | Evidence ID |
|---|---:|---:|---:|---:|---|
| Production scripts compiled | 57 | 57 | 57 | 0 | E-01 |
| Canonical AUD-4 audio buses | 9 | 9 | 9 | 0 | E-02 |
| Unknown bus references | 0 | 0 | 0 | 0 | E-02 |
| Godot project files checked | 267 | 267 | 267 | 0 | E-03 |
| Legacy/stub/`visible_ratio` grep hits | 0 | 0 | 0 | 0 | E-04 |
| Canonical interactive props | 16 | 16 | 16 | 0 | E-05, E-12 |
| Landed transparent RGBA prop PNGs | 21 | 21 | 21 | 0 | E-05, E-12 |
| Canonical gestures preserved | 10 | 10 | 10 | 0 | E-07, E-08 |
| Shipped subtitle lines (`beats_*.json`) | 136 | 136 | 136 × 3 scales = 408 | 0 | E-06 |
| Headless test suites | 8 | 8 | 8 | 0 | E-06–E-10, E-12–E-14 |
| E2E playthrough routes | 9 | 9 | 9 | 0 | E-09 |
| Headless main-scene frames | 120 | 120 | 120 (clean exit) | 0 | E-11 |
| Logs with errors/warnings/leaks | 0 | 0 | 0 | 0 | §2.8 scan |

---

## 8. Qualitative Review

### Primary Findings

- Static gate is fully green: 57/57 scripts compile, 9/9 canonical buses, 267 files with 0 errors/0 warnings, and zero legacy/stub/`visible_ratio` tokens.
- The Stage 2 family-boundary blocker is structurally closed, not test-patched: `_is_cue_blocked_by_family_boundary` returns `blocked=true` before any pool resolution (`audio_stage.gd:843-850`), `_resolve_from_pool` filters blocked entries (`:925-931`), and the old `_pick_safe_warmth_fallback` substitution path is gone. Tests assert empty resolution, `IDLE` transport, empty `cue_id`, and `0` `voice_started` for both `home_voice_f` and `home_voice_m` plus `VO_P0_VOICE_HOME`.
- Prop blocker is closed empirically: all 21 PNGs are real `256x256` RGBA with genuine alpha cutouts, every one of the 16 canonical prop IDs resolves an authored `res://assets/props/*.png` path, and `test_prop_stage_rendering.gd` verifies 6 scenes + live state swaps with 260/260 assertions.
- Gesture preservation is verified at the enum and parser layers: all 10 canonical gestures are distinct enum values, `_parse_gesture_kind` has explicit 1:1 cases for each, and no gesture is coerced to `TAP_TOUCH` except genuinely unknown strings (which emit a warning).
- Subtitle rendering now uses integer `visible_characters` with `VC_CHARS_AFTER_SHAPING`, never `visible_ratio`, never shrinks the user-selected font size, and all 136 shipped subtitle lines (max 12 chars) render exactly 1 line at `1.0x/1.2x/1.35x` with `rendered == authored`.
- Every runtime log (8 suites + 120-frame boot) exits `0` and is free of `SCRIPT ERROR`, `ERROR:`, `WARNING:`, `leaked`, and `still in use`.

### Adversarial Findings (counterexamples attempted)

- Attempted to force cross-character playback by calling `_resolve_voice_cue`, `play_voice`, `play_voice_by_id`, and `play_voice_for_beat` with locked family voices: all blocked, transport stays `IDLE`, `cue_id` stays empty, `0` `voice_started` signals (`test_audio_and_zero_mic.gd:417-469`); E2E locked overlay + adversarial home-contact probe confirms `0` `forbidden_family_hits` and `P0_3_04_HOME` never fires.
- Attempted to find a canonical prop resolving to the procedural painter: `test_prop_stage_rendering.gd` asserts `resolve_state_texture_path` begins with `res://assets/props/` and ends `.png` for every canonical ID; independent Pillow scan confirms 21/21 RGBA files with alpha `(0,255)`; `0` failures.
- Attempted to find a shipped subtitle that truncates or wraps at any scale: independent length audit shows 136 lines, max 12 chars, `0` over 16/24; `UI_ACCESSIBILITY_MATRIX` asserts `rendered == line` and `get_visible_line_count() == 1` for all lines at all 3 scales; `1770` assertions, `0` failures.
- Attempted to find a gesture collapse: `_parse_gesture_kind` has 10 explicit match arms returning 10 distinct values; `TAP_TOUCH` is returned only for literal `"TAP_TOUCH"` or unknown values (warning emitted).
- Attempted to hide leaks or warnings: full unfiltered stdout+stderr logs were scanned across all 12 log files; all CLEAN; the 120-frame boot log contains only the Godot banner.

### Non-Blocking Observations (do not change verdict)

- `minimal_subtitle_bar.gd` retains the `_split_balanced_two_lines` helper and the `>=1.25x` two-line fallback branch for out-of-contract strings; with the shipped corpus (max 12 chars, cap 16 at large scale) it is never reached. Similarly `prop_visual_states.gd` retains `PROP_ALIASES` and the procedural fallback painter for unresolved IDs, but 16/16 canonical props resolve real PNGs. These are dead-path safety nets, not reachable player defects at the audited snapshot.
- Shipped story JSON currently exercises the 5 original `gesture_kind` values plus `gesture_verb` (`PEEL`/`FLIP`/etc.); the 5 newer `GestureKind` values (`DRAG_MOVE`, `PEEL_DRAG`, `ROTATE_DIAL`, `FLIP_FACE`, `STAMP_PRESS`) are preserved by the enum/parser but not yet referenced by shipped data. This satisfies the assigned "never collapsed" contract; any future data usage should add controller match arms.
- Arbitrary 600-line/80-line file splitting was intentionally excluded per the engineering Refutation Gate and is not evaluated here.

---

## 9. Failures

`NONE — all applicable gates and scans passed.`

---

## 10. Declaration

- I inspected the listed evidence directly: `YES`
- I executed or independently reproduced the required commands: `YES`
- I verified the commit/build/capture hashes match: `YES` for all scoped source artifacts and logs in §6; no final package hash claim is made, as final packaging belongs to `SUP-S4-RELEASE`.
- I found no uninspected PASS claims: `YES`
- Auditor declaration: `workbuddy/deepseek-v4.1-flash` (`SUP-S4-CODE`), `2026-12-26T15:50:16Z`
- Adversarial declaration: embedded counterexample checks completed by `SUP-S4-CODE`, `2026-12-26T15:50:16Z`
- Final audit verdict: **PASS**

Audit file: `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s4_godot_code.md`  
Binary verdict: **PASS**
