# Stage 2/3 Anti-Slacking Godot Code Supervision Audit

**Audit ID:** `SUP-S2-GODOT-CODE`  
**Role:** Stage 2/3 Anti-Slacking Code Supervisor (`workbuddy/deepseek-v4.1-flash`)  
**Snapshot timestamp:** `2026-12-26T15:39:15Z` (`2026-12-26 23:39:15 CST`); latest verification `2026-12-26 23:39:51 CST`  
**Engine:** `Godot Engine v4.8.stable.official.6b1d9928d`  
**Repo commit:** `3e2a449f7cb72942b5f827595b4107ae89036b56`  
**Working tree:** dirty/untracked (`git status --porcelain`: 14 entries; `game/`, `shaders/`, `tools/`, `docs/reboot_v9/`, etc. are untracked). Parallel agents edited `game/scripts/`, `scenes/main.tscn`, and `tests/` during this audit (final count: 45 scripts under `game/scripts/`, 53 `.gd` project-wide).  
**Frozen snapshot:** 45 `.gd` files under `game/scripts/` pinned by SHA-256 in Appendix A.  
**Scope:** all implemented scripts under `/home/dianrobot/pkson/game/scripts/`, plus `project.godot`, `default_bus_layout.tres`, `scenes/main.tscn`, `tools/`, `tests/`, and referenced `data/story` / `assets` surfaces.

---

## 1. Verdict Summary

### Binary Verdict: `REJECT`

**Blocks Stage 2/3 advancement immediately.**

The three mandated static checks pass at the final snapshot (`check_scripts_compile.gd`, `check_audio_buses.gd`, `check_godot_project.py`). However, the final snapshot still has **hard-gate and canonical-lock violations** plus **two runtime verification failures**:

- the full E2E test suite **fails deterministically** (`test_full_playthrough_e2e.gd` EXIT=1: `zero .bak residue after atomic save`);
- headless boot leaks the title music OGG playback **deterministically** (`WARNING: 4 ObjectDB instances were leaked`, `ERROR: 2 resources still in use: bgm_rain_night_felt.ogg`);
- legacy bus aliases and silent bus/settings compatibility shims remain (`audio_bus_names.gd:37` is a direct required-grep hit; `app_settings.gd:153-158` keeps `bgm_linear` etc.);
- `family_boundary_locked` voice blocking substitutes and plays a different character's voice instead of refusing/silencing (`audio_stage.gd:843-844,870-878`);
- 5 of 16 canonical interactive props lack authored PNGs and silently render procedural fallback textures; 62 distinct `prop_node_id` strings in story data use non-canonical IDs accepted only through alias shims;
- canonical 9 tactile gestures collapse to 5 enum values; `FLIP_FACE`/`STAMP_PRESS` silently become `TAP_TOUCH`;
- subtitle rendering now wraps to **2 lines** at `>=1.25x` (direct violation of "EXACTLY 1 rendered line at ALL viewports and ALL text scales. Zero 2-line fallback"), still uses `visible_ratio`, and silently truncates >24 chars at normal scale;
- E-01 hard size limits are breached: 19 scripts exceed 600 lines and 24 functions exceed 80 lines.

---

## 2. Required Command Outputs (Exact, Final Snapshot)

### 2.1 Script Compile Check

Command:
```bash
godot --headless --path /home/dianrobot/pkson/game --script /home/dianrobot/pkson/.agents/skills/godot-gdscript/assets/check_scripts_compile.gd
```
Output:
```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

scripts checked: 53, broken: 0
EXIT=0
```
> Concurrency note: during the active parallel edit window, a transient unindented block in `scripts/interaction/tactile_prop_controller.gd:290` briefly caused `scripts checked: 52, broken: 4` at 23:38:33 (breaking `tactile_prop_controller.gd`, `main_scene_controller.gd`, `scene_transition_bridge.gd`, and `tests/unit/scene_transition_bridge_test.gd`). It was fixed by 23:38:50; the final snapshot above is clean.

### 2.2 Audio Bus Layout Check

Command:
```bash
godot --headless --path /home/dianrobot/pkson/game --script /home/dianrobot/pkson/.agents/skills/godot-audio/assets/check_audio_buses.gd
```
Output:
```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

buses in layout: Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI, MicCapture; unknown bus references: 0
EXIT=0
```

### 2.3 Godot Project Integrity Check

Command:
```bash
python3 /home/dianrobot/pkson/.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py /home/dianrobot/pkson/game --json
```
Output:
```json
{
  "tool": "check_godot_project",
  "schema": 1,
  "root": "/home/dianrobot/pkson/game",
  "files_checked": 250,
  "error_count": 0,
  "warning_count": 0,
  "errors": [],
  "warnings": [],
  "truncated": false
}
EXIT=0
```

### 2.4 Required Grep Scan (`game/scripts/`)

Command:
```bash
grep -rnE "TODO|FIXME|pass[[:space:]]*#?[[:space:]]*stub|WordBoard|字不听话|\bBGM\b|VoiceClose|VoiceRoom" game/scripts/
```
Output:
```text
game/scripts/domain/audio_bus_names.gd:37:	if bus_name == VOICE_CLOSE or bus_name == &"VoiceClose" or bus_name == &"VoiceRoom" or bus_name == &"Voice":
GREP_EXIT=0
```
**Result:** legacy bus aliases `VoiceClose` / `VoiceRoom` (plus `Voice` and `VoiceStreet` on lines 37–39) remain in the runtime canonicalization function. No `TODO`, `FIXME`, `pass # stub`, `WordBoard`, or `字不听话` hits in `game/scripts/`.

### 2.5 Master Audio Routing Scan

Command:
```bash
grep -rnE "AudioBusNames\.MASTER|&\"Master\"|\.bus[[:space:]]*=[[:space:]]*.*Master" game/scripts/
```
Result: references are `_set_bus_linear(...)` and `p.bus == AudioBusNames.MASTER` audit checks only; no `AudioStreamPlayer` is assigned to `Master`, and `MicCapture` remains muted in the 9-bus layout.

### 2.6 Headless Test Suite (Final Snapshot)

Commands:
```bash
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/test_audio_and_zero_mic.gd
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/test_domain_and_routing.gd
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/unit/domain_smoke_test.gd
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/unit/scene_transition_bridge_test.gd
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/test_full_playthrough_e2e.gd
```
Results:
```text
tests/test_audio_and_zero_mic.gd: PASS — assertions_passed=117, assertions_failed=0, EXIT=0
tests/test_domain_and_routing.gd: PASS — assertions_passed=145, assertions_failed=0, EXIT=0
tests/unit/domain_smoke_test.gd: DOMAIN_SMOKE passed=52 failed=0, EXIT=0
tests/unit/scene_transition_bridge_test.gd: SCENE_TRANSITION_BRIDGE_TEST passed=18 failed=0, EXIT=0
tests/test_full_playthrough_e2e.gd: FAIL — 1 failed case (`test_warmth_ledger_save_reload_and_atomic_hard_delete_e2e`, 37 passed / 1 failed), failures: ["zero .bak residue after atomic save"], playthrough_count=9, EXIT=1
```

### 2.7 Headless Main Scene Boot

Command:
```bash
godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --quit-after 10
```
Output (reproduced 5/5 times at the final snapshot):
```text
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

WARNING: 4 ObjectDB instances were leaked at exit (run with `--verbose` for details).
   at: cleanup (core/object/object.cpp:2609)
ERROR: 2 resources still in use at exit (run with `--verbose` for details).
   at: clear (core/io/resource.cpp:822)
EXIT=0
```
Verbose leak detail:
```text
Leaked instance: AudioStreamPlaybackOggVorbis
Leaked instance: OggPacketSequencePlayback
Leaked instance: OggPacketSequence
Leaked instance: AudioStreamOggVorbis
Resource still in use: res://assets/audio/music/bgm_rain_night_felt.ogg::OggPacketSequence
Resource still in use: res://assets/audio/music/bgm_rain_night_felt.ogg (AudioStreamOggVorbis)
```

---

## 3. Findings (Line-Cited, Reachable Impact)

### BLOCKER-01 — Legacy bus aliases and silent bus/settings compatibility shims remain
- `game/scripts/domain/audio_bus_names.gd:36-40`: `canonicalize_voice_bus()` accepts `VoiceClose`, `VoiceRoom`, `Voice`, and `VoiceStreet` and maps them to canonical voice buses, despite line 4 stating "No legacy aliases are valid at runtime."
- `game/scripts/domain/voice_cue.gd:17-20`: any invalid/legacy bus (including `Master` or `BGM`) is silently coerced to `Voice_Close` by the setter.
- `game/scripts/audio/voice_note_player.gd:441-445`: `_resolve_safe_voice_bus()` silently returns `VOICE_CLOSE` for any non-canonical bus.
- `game/scripts/audio/audio_stage.gd:324-326`: invalid bus silently falls back to `VOICE_CLOSE`.
- `game/scripts/core/app_settings.gd:151-160`: unpublished compatibility shims for `subtitles_enabled`, `bgm_linear` (forbidden `BGM` alias), and `elder_font_scale`.
- **Impact / trigger:** constructing a `VoiceCue` with `bus_name = &"Master"` or `&"VoiceClose"`, or patching settings with `{"bgm_linear": 0.5}`, is silently accepted/rerouted instead of failing fast. Violates `01_CANONICAL_RECONCILIATION_LOCK.md` §5.1 ("Forbidden legacy aliases: `BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`") and E-01 ("zero unpublished compatibility shims, catch-all fallback behavior").

### BLOCKER-02 — `family_boundary_locked` substitutes and plays a different character's voice
- `game/scripts/audio/audio_stage.gd:843-844`: when a cue is blocked by `family_boundary_locked`, `_resolve_voice_cue()` sets `entry = _pick_safe_warmth_fallback(dialect, cast_seed)`.
- `game/scripts/audio/audio_stage.gd:870-878`: fallback selects `chen_apo`, `azhen`, `zhoushu`, `xiaogu` (or `cantonese_auntie`/`cantonese_uncle`) and returns that character's real audio stream.
- `game/tests/test_audio_and_zero_mic.gd:416-427`: the test only asserts `vn_state.cue_id != &"anchor_home_voice_f"`; it passes because the substituted clip uses the fallback character's cue ID (e.g., `anchor_azhen` for `cast_seed=104729`), not because playback was refused.
- **Impact / trigger:** with `family_boundary_locked=true`, requesting `home_voice_f`/`home_voice_m` plays a stranger's real voice clip (cross-character reuse) instead of silence/refusal. Violates lock §3.4 ("`home_voice_f`/`home_voice_m` structurally excluded"), §5.2 ("ZERO cross-character ref reuse"), and IR-05.

### BLOCKER-03 — Canonical 16-prop contract violated; 5 props hidden behind procedural fallbacks, 62 data IDs use alias shims
- `game/scripts/interaction/prop_visual_states.gd:60-95` and `:107-112`: `PROP_ALIASES` maps 30+ non-canonical IDs onto the canonical 16, including semantically different props (`prop_freezer_door -> prop_fog_glass`, `prop_garlic -> prop_tangerine`, `prop_old_tv -> prop_radio`, `prop_kettle -> prop_thermos`, `prop_store_glass -> prop_fog_glass`).
- `game/scripts/interaction/prop_visual_states.gd:666-686` and `:761`: `resolve_state_texture()` falls back to `get_or_build_fallback_texture()` / `_paint_fallback_prop()` (procedural silhouette generator) whenever an authored PNG is missing.
- `game/scripts/stage/scene_atmosphere_presets.gd:68-86`: also accepts legacy aliases (`prop_store_glass`, `prop_hall_switch`, `prop_porridge_bag`, `prop_hot_bowl`, etc.).
- `game/scripts/core/main_scene_controller.gd:454`, `game/scripts/core/scene_transition_bridge.gd:30`, `game/scripts/audio/foley_and_ambience_director.gd:103`: production wiring still uses non-canonical `prop_store_glass`.
- `game/scripts/core/story_runtime.gd:1299-1303`: loads raw `prop_node_id` directly; `game/data/story/` contains **0** `canonical_prop_id` entries, **62** distinct `prop_node_id` values, and 50+ non-canonical values.
- **Asset evidence (`game/assets/props/`):** 5 of the 16 canonical props have **no PNG at all** — `prop_tissue_pack`, `prop_fog_glass`, `prop_rain_window`, `prop_voice_lamp`, `prop_thermos` — yet all five are placed in live scenes (`scene_atmosphere_presets.gd:142,192,194,252,307,363,418`). Five additional canonical props exist only under non-canonical filenames (`prop_hot_mug.png`, `prop_envelope_stamp.png`, `prop_steaming_bowl.png`, `prop_porridge_bag.png`, `prop_veggie_bag.png`).
- **Impact / trigger:** launching `scenes/main.tscn` and entering scenes 00–05 renders procedural silhouette fallbacks for tissue pack, fogged glass, rain window, voice lamp, and thermos instead of authored art; story actions using legacy IDs silently execute/render as another prop. Violates lock §7.2 ("ALL interactive prop scripts, `TactilePropAction.prop_node_id`, and `game/assets/props/<prop_id>*.png` MUST use ONLY these exact 16 canonical `prop_id`s"), §7.4, §1.3 ("hiding a missing required input behind fallback geometry"), and IR-01/IR-10.

### BLOCKER-04 — Canonical 9 tactile gestures collapsed to 5; `FLIP_FACE`/`STAMP_PRESS` silently degrade to `TAP_TOUCH`
- `game/scripts/domain/narrative_types.gd:60-66`: `GestureKind` defines only `TAP_TOUCH`, `HOLD_WARMTH`, `DRAG_WIPE`, `SLIDE_OPEN`, `VOICE_OR_HOLD`. Missing: `DRAG_MOVE`, `ROTATE_DIAL`, `PEEL_DRAG`, `FLIP_FACE`, `STAMP_PRESS`.
- `game/scripts/core/story_runtime.gd:1453-1468`: `_parse_gesture_kind()` maps `DRAG_MOVE`, `PEEL_DRAG`, `ROTATE_DIAL` to `DRAG_WIPE`, and any unknown value (including `FLIP_FACE` and `STAMP_PRESS`) to `TAP_TOUCH`.
- **Impact / trigger:** loading an action requesting `FLIP_FACE` (phone), `STAMP_PRESS` (`prop_fold_seal`), `ROTATE_DIAL` (radio), `PEEL_DRAG` (tangerine), or `DRAG_MOVE` (veg bag) executes as tap or wipe instead; authored gesture and accessibility parity are lost. Violates lock §1.3 / §7.2 and E-01.

### BLOCKER-05 — Subtitle renderer wraps to 2 lines at large scale and still uses `visible_ratio` / silent truncation
- `game/scripts/ui/minimal_subtitle_bar.gd:366-377`: when a line exceeds width at large scale, it calls `_split_balanced_two_lines()`.
- `game/scripts/ui/minimal_subtitle_bar.gd:400-407`: explicitly wraps into a "2-line ceiling" at `>=1.25x` (`_split_balanced_two_lines`), directly violating the single-line lock.
- `game/scripts/ui/minimal_subtitle_bar.gd:403-404`: at normal scale, cues longer than 24 chars are silently cut with `substr(0, 24)` instead of failing/reporting the authoring budget.
- `game/scripts/ui/minimal_subtitle_bar.gd:337` (and `191/196/322/327/438`): typewriter animation uses `visible_ratio` instead of the mandated `RichTextLabel.visible_characters` + `TextServer.VC_CHARS_AFTER_SHAPING` API.
- **Impact / trigger:** at `>=1.25x` text scale, a long cue renders as 2 lines — a hard `REJECT` under lock §2.1 ("EXACTLY 1 rendered line at ALL viewports and ALL text scales (`1.0x` and `>=1.25x`). Zero 2-line fallback") and IR-03 ("two or more rendered subtitle lines for one cue"). At 1.0x, >24-char cues are silently truncated instead of rejected. Caps (24/16) are now enforced via `get_scale_char_cap()` (`:209-210`), but the single-line invariant is broken.

### BLOCKER-06 — E2E `.bak` assertion fails and headless boot leaks title music OGG playback (E-02 / E-04)
- `game/scripts/domain/warmth_ledger.gd:177-182`: every save with `rotate_backup=true` copies the previous primary save to `slot_1.json.bak` before atomic `.tmp -> primary` rename.
- `game/tests/test_full_playthrough_e2e.gd:527`: asserts `not FileAccess.file_exists(bak_file_path)` ("zero .bak residue after atomic save"); this now fails deterministically (EXIT=1, 1 failed of 38 assertions in that case). Meanwhile `tests/unit/domain_smoke_test.gd:128-129` was changed to assert `.bak` is created on rotation, creating contradictory acceptance contracts (IR-10 test-integrity risk).
- `game/scripts/audio/foley_and_ambience_director.gd:548-559` and `:659-671`: shutdown/stop paths call `p.stop()` only `if p.playing:`; under the Dummy/headless driver this leaves `bgm_rain_night_felt.ogg` playback active, so `main.tscn --quit-after 10` exits with `WARNING: 4 ObjectDB instances were leaked` and `ERROR: 2 resources still in use` on 5/5 runs.
- **Impact / trigger:** running the mandatory E2E suite is red; running headless boot produces error/warning leak messages on every run. Violates E-02 ("every command exits 0; zero ERROR/WARNING/ObjectDB/Resource still in use") and E-04 ("tracked tweens/resources/audio/players are released; no leaked player/resource remains").

### BLOCKER-07 — E-01 hard script/function size limits breached (19 scripts > 600 lines; 24 functions > 80 lines)
Scripts over 600 lines (exact line counts at snapshot):
| Lines | File |
| ---: | --- |
| 1657 | `scripts/stage/scene_stage_25d.gd` |
| 1488 | `scripts/core/story_runtime.gd` |
| 1297 | `scripts/core/main_scene_controller.gd` |
| 1190 | `scripts/audio/audio_stage.gd` |
| 1107 | `scripts/ui/finale_montage_view.gd` |
| 1067 | `scripts/interaction/tactile_prop_controller.gd` |
| 1065 | `scripts/interaction/tactile_prop.gd` |
| 1033 | `scripts/interaction/prop_visual_states.gd` |
| 988 | `scripts/ui/warm_keepsake_journal.gd` |
| 973 | `scripts/ui/wechat_voice_bar.gd` |
| 972 | `scripts/stage/window_weather_rig.gd` |
| 947 | `scripts/ui/quiet_pause_menu.gd` |
| 904 | `scripts/core/scene_transition_bridge.gd` |
| 859 | `scripts/ui/voice_whisper_prompt.gd` |
| 778 | `scripts/ui/title_screen.gd` |
| 754 | `scripts/core/branch_router.gd` |
| 692 | `scripts/ui/keepsake_card_exporter.gd` |
| 689 | `scripts/audio/foley_and_ambience_director.gd` |
| 660 | `scripts/ui/cinema_hud_coordinator.gd` |

Functions over 80 lines:
```text
340 @90   scripts/stage/scene_atmosphere_presets.gd::get_preset
292 @282  scripts/ui/quiet_pause_menu.gd::_ensure_built
217 @346  scripts/ui/warm_keepsake_journal.gd::_ensure_built
215 @761  scripts/interaction/prop_visual_states.gd::_paint_fallback_prop
182 @722  scripts/stage/scene_stage_25d.gd::_ensure_stage_tree
157 @496  scripts/interaction/prop_visual_states.gd::compute_life_cue
146 @438  scripts/ui/finale_montage_view.gd::_ensure_built
144 @343  scripts/ui/wechat_voice_bar.gd::_build_tree
142 @269  scripts/ui/title_screen.gd::_build_tree
142 @170  scripts/core/implicit_signal_tracker.gd::compute_route_weights
118 @273  scripts/audio/voice_line_catalog.gd::resolve_voice_entry
112 @354  scripts/core/branch_router.gd::compute_route_scores
110 @197  scripts/ui/keepsake_card_exporter.gd::export_card_result
109 @430  scripts/stage/scene_atmosphere_presets.gd::evaluate_live_pulse
107 @389  scripts/interaction/prop_visual_states.gd::get_prop_traits
107 @459  scripts/core/implicit_signal_tracker.gd::_try_record_act1_gesture
98  @185  scripts/stage/window_weather_rig.gd::configure_for_stage
96  @662  scripts/ui/warm_keepsake_journal.gd::_build_moment_row
96  @287  scripts/stage/lighting_director.gd::_preset_for_mood
93  @584  scripts/ui/finale_montage_view.gd::_build_phrase_tray
93  @88   scripts/stage/lighting_director.gd::apply_look
92  @223  scripts/stage/scene_stage_25d.gd::set_prop_anchor_positions
87  @942  scripts/stage/scene_stage_25d.gd::_setup_shaders
83  @285  scripts/interaction/prop_visual_states.gd::state_for_progress
```
**Impact:** exceeds E-01's Stage 2 hard limits ("no production script exceeds 600 lines and no production function exceeds 80 lines" / Stage 2 requires "zero script/function hard-limit breaches"). Temporary exceptions may only be listed in the audit and must be gone by Stage 4; Stage 2 cannot pass as-is.

### RISK-01 — InputMap actions added, but 3 required intent actions are unused
- Fixed since initial audit: `project.godot:40-93` now defines `interact`, `secondary_refuse`, `voice_hold`, `subtitle_toggle`, `pause_menu`, and `choice_1..3` (including gamepad buttons), and raw `KEY_*` reads were removed from scripts (`main_scene_controller.gd:114-134,1224-1237`; `choice_pills.gd:221-230`; `wechat_voice_bar.gd:528-535`).
- Remaining gap: `secondary_refuse`, `subtitle_toggle`, and `pause_menu` have **0 usages** in `game/scripts/`; e.g., `quiet_pause_menu.gd:120` still toggles only on `ui_cancel` instead of `pause_menu`, and no script listens to `subtitle_toggle` or `secondary_refuse`.
- **Impact / trigger:** a gamepad user pressing the mapped `subtitle_toggle` (Y) or `pause_menu` (Start) button gets no response; `secondary_refuse` (B/Q) is not wired to refusal paths. Violates lock §2.2 intent-action routing.

### RISK-02 — Top-right pause control idle opacity 0.20 violates readable control contrast
- `game/scripts/ui/quiet_pause_menu.gd:18`: `CORNER_IDLE_ALPHA = 0.20`.
- `game/scripts/ui/quiet_pause_menu.gd:301` and `673`: `_corner_button.modulate.a` is set to `CORNER_IDLE_ALPHA` at rest.
- **Impact / trigger:** on bright morning/dusk scenes, the only pause control is nearly invisible at 20% alpha, inside the banned `0.16–0.22` range for readable controls (lock §2.2, WCAG UI controls >= 4.5:1). Low opacity is only allowed for ornament, not an interactive pause control.

### RISK-03 — Silent fallback/false-positive on invalid boundary data (E-01 fail-fast)
- `game/scripts/stage/scene_atmosphere_presets.gd:48-64`: `canonical_stage_id()` returns `STAGE_TITLE` for any unknown input (`_ : return STAGE_TITLE`); an invalid stage ID silently loads the title scene instead of reporting a contract error.
- `game/scripts/audio/audio_stage.gd:604`: `"mic_bus_muted": AudioServer.is_bus_mute(mic_idx) if mic_idx >= 0 else true` reports `true` if the `MicCapture` bus is missing, producing a false-safe audit result.
- **Impact / trigger:** a missing/misnamed stage or `MicCapture` bus is silently masked during routing/QA instead of failing fast.

### RISK-04 — Hard-coded `P0_DOOR` event branch inside StoryRuntime (E-01)
- `game/scripts/core/story_runtime.gd:677`: `if _current_event.event_id == &"P0_DOOR" or String(_current_event.event_id).to_lower() == "p0_door":` triggers `evaluate_prologue_family_lock()`.
- **Impact:** narrative behavior for a specific authored event ID is hard-coded in the runtime instead of data-driven via `BranchRule`/event metadata, violating E-01 ("no hard-coded level-index business branch").

### RISK-05 — Scene/title fallback plate generators remain as silent missing-asset masks
- `game/scripts/stage/scene_stage_25d.gd:1065-1066` and `1492`: if a scene plate is missing, `_create_warm_fallback_plate()` synthesizes a 160×90 gradient image instead of reporting missing required art.
- `game/scripts/ui/title_screen.gd:270` and `704`: `_KeyArtFallbackBackdrop` procedurally draws a fake rainy-window backdrop when `scene_00_title_warm_window.png` is missing.
- **Impact / trigger:** all 6 scene plates currently exist (`game/assets/scenes/scene_00..05.png`), so this is not triggered at this snapshot; however, removing/corrupting any plate silently produces fake placeholder frames instead of a clean error, violating §1.3 and IR-01/IR-10.

### RISK-06 — Finale exit IDs overwrite the 6 canonical equal-dignity exit IDs
- `game/scripts/ui/finale_montage_view.gd:32-33`, `314`, `1044`: the finale UI only emits `EXIT_STAY_HERE` and `EXIT_TAKE_PHRASE`.
- `game/scripts/core/story_runtime.gd:358-361`: `record_keepsake_exit(exit_id)` overwrites `_state.completed_exit_id` with those UI-specific IDs, replacing the canonical exits produced by `BranchRouter.allowed_exits()` (`EXIT_BOUNDARY_SELF`, `EXIT_QUIET_KEEP`, `EXIT_WARM_NEIGHBOR`, `EXIT_WARM_PEER`, `EXIT_WARM_INTIMATE`, `EXIT_WARM_FAMILY_SAFE`).
- **Impact:** recorded ending/exit IDs do not match the canonical 6-exit contract (§3.3); downstream ledger/report/route checks keyed on canonical exit IDs lose the actual equal-dignity exit. Trigger: complete the finale and choose either exit button.

---

## 4. Canonical Gate Results

| Gate | Result | Basis |
| --- | --- | --- |
| IR-01 Placeholder / Fake Content | **FAIL** | Procedural fallback textures for 5 missing canonical prop PNGs (`prop_visual_states.gd:666-686,761`); synthetic title/stage fallback backdrops (`title_screen.gd:270,704`; `scene_stage_25d.gd:1065-1066,1492`). |
| IR-03 Subtitle budget / single line | **FAIL** | Large-scale 2-line wrap (`minimal_subtitle_bar.gd:366-377,400-407`); `visible_ratio` instead of `visible_characters` (`:337`); silent 24-char truncation (`:403-404`). |
| IR-05 Missing / reused / fake audio | **FAIL** | `family_boundary_locked` substitutes another character's anchor voice (`audio_stage.gd:843-844,870-878`). |
| IR-06 Stubbed production functions | **PASS** | No `pass # stub`, `not implemented`, or empty production bodies found. |
| IR-07 Unverified / dropped Godot scenes | **PARTIAL / RISK** | All 6 scene plates exist and load; `scenes/main.tscn` boots; but 5 of 16 canonical interactive props lack authored PNGs and rely on fallback textures. |
| IR-10 Test fabrication / suppression | **FAIL** | Contradictory `.bak` contracts between `warmth_ledger.gd:177-182`, `tests/test_full_playthrough_e2e.gd:527`, and `tests/unit/domain_smoke_test.gd:128-129`; untracked `game/` tree has no commit-pinned build identity; legacy bus/prop alias shims remain; family-boundary test passes while fallback voice plays. |
| E-01 Modular typed GDScript, no bloat | **FAIL** | Legacy bus/settings/prop shims; procedural fallbacks; hard-coded `P0_DOOR`; 9 gestures collapsed; 19 scripts > 600 lines; 24 functions > 80 lines. |
| E-02 Zero-error, zero-warning verification | **FAIL** | Three static checks pass, but `test_full_playthrough_e2e.gd` exits 1 (`zero .bak residue after atomic save`) and headless boot emits `WARNING: 4 ObjectDB instances were leaked` + `ERROR: 2 resources still in use` 5/5 runs. |
| E-03 Scene integrity | **FAIL / RISK** | 6 scene plates exist and `main.tscn` mounts Stage 3 modules; 5 canonical interactive props lack PNGs and silently fall back; non-canonical `prop_store_glass` remains in production wiring (`main_scene_controller.gd:454`, `scene_transition_bridge.gd:30`, `foley_and_ambience_director.gd:103`). |
| E-04 Lifecycle / save / restart | **FAIL** | E2E `.bak` residue failure; headless boot leaks `bgm_rain_night_felt.ogg` OggVorbis playback at exit. |
| E-05 Build / release portability | **NOT ASSESSED** | No export/packaging verification was in this audit's command scope. |

---

## 5. Evidence Integrity & Concurrency Note

- **Tree is not commit-pinned for `game/`:** `git rev-parse HEAD` is `3e2a449f7cb72942b5f827595b4107ae89036b56`, but `game/`, `shaders/`, `tools/`, and `docs/reboot_v9/` are untracked (`??`). Per rubric §1.2 / §1.3 and IR-10, a clean/untracked working tree cannot be labeled a clean commit-pinned build; this report pins the exact script snapshot via SHA-256 (Appendix A).
- **Concurrent edit window:** parallel agents edited scripts throughout the audit (`23:31:26–23:39:09 CST`); script count grew from 34 to 45 under `game/scripts/` (53 `.gd` project-wide). A transient parse error appeared at 23:38:33 and was fixed at 23:38:50. The snapshot timestamp for all command outputs above is `2026-12-26 23:39:15 CST`.
- **No source/assets/scenes were modified by this audit.** Only this report file was created.
- **Current asset inventory at snapshot:**
  - `game/assets/scenes/`: 6 canonical scene PNGs (`scene_00_title_warm_window.png` … `scene_05_morning_open_window.png`), imported and loaded on boot.
  - `game/assets/props/`: 16 PNGs (including 3 `ENV_DECOR` files `prop_red_stool.png`, `prop_sunset_photo.png`, `prop_umbrella.png`); missing authored PNGs for `prop_tissue_pack`, `prop_fog_glass`, `prop_rain_window`, `prop_voice_lamp`, `prop_thermos`; 5 canonical props exist only under non-canonical filenames.
- **Green tests do not clear the blockers:** `test_audio_and_zero_mic.gd` does not detect the family-boundary voice substitution (it only checks cue ID inequality), and no test enforces the 16-prop-only/no-fallback rule, the 9-gesture enum, full InputMap action wiring, or subtitle single-line enforcement at large text scale.
- **Fixes observed during audit (for transparency):** raw `KEY_*` reads were replaced with InputMap actions (`project.godot:40-93`); subtitle auto-shrink/ellipsis was removed and 24/16 caps added (but 2-line wrap introduced); `scene_03`/`scene_04` audio bed mapping corrected to `hallway` / `amb_rain_night` / `amb_room_warm` (`audio_stage.gd:45-47,67-69`); `scenes/main.tscn` now mounts the Stage 3 modules; `scene_transition_bridge_test.gd` comment-stripping fix passes.
- **Post-snapshot delta (`23:40:15–23:40:56 CST`, not part of the pinned runs above):** `scripts/audio/foley_and_ambience_director.gd:561-571` was updated to call `p.stop()` unconditionally before `p.stream = null`, which should clear the deterministic boot OGG leak on re-verification; `scenes/main.tscn` and new tests `tests/unit/test_prop_stage_rendering.gd` / `tests/unit/test_ui_accessibility_matrix.gd` were added/changed. Core blockers were re-checked at `23:40:56 CST` and remain present in `audio_bus_names.gd:37`, `app_settings.gd:155`, `audio_stage.gd:843-844,870-878`, `story_runtime.gd:1461`, `minimal_subtitle_bar.gd:368,400-402`, `warmth_ledger.gd:179-182`, and `main_scene_controller.gd:454` / `scene_transition_bridge.gd:30`.

---

## Appendix A — Script SHA-256 Manifest (`game/scripts/**/*.gd`, 45 files)

```text
7fff8eb8afef0ae3522bcdc72b8c9ebf4b7c8c3b8c67bf13746240f5eaf4f0b5  game/scripts/audio/audio_stage.gd
b3c79f1b03c15215ef385711ab3ce7d3a3169afe6992755acd70e71a48cda999  game/scripts/audio/foley_and_ambience_director.gd
2b15df2a75de17edbff67a73784d2b4922d901ac5b1f9e6a33a41f5a43980315  game/scripts/audio/mic_presence_sensor.gd
9ff73e25cb7d496c0c21981f85cbcf9b23d9e8b9e944cd31bae5c3cc55c8fcfd  game/scripts/audio/voice_line_catalog.gd
5d19038eb4cda653991b06fa41a2552a424563d570f6af923104e8b9df49fae6  game/scripts/audio/voice_note_player.gd
556e0c2f68008a9b17f83aaf408c385dcbe19379b2567ff72ebfa307969465af  game/scripts/core/app_settings.gd
327205732b5f6ed1ac4d8cc5efc31012fbc5ab925babbe8986c343367e484315  game/scripts/core/branch_router.gd
3d1ab0554b3ad4bf86d5c4987ba69058d4d5ba39c5b2ea9f2b7e484c7093a925  game/scripts/core/implicit_signal_tracker.gd
b5330b4d453126aa755dea229855ed72aef1ca502733ca3eaf1a565c3d89a7a0  game/scripts/core/main_scene_controller.gd
6dd706466e448dea9f662e8a9c566b7665a01120af6c256ae2460108f3eb586e  game/scripts/core/scene_transition_bridge.gd
e32395c1be488daf1dd2932394a749e208ab11817024a77e39850692591dbf8e  game/scripts/core/story_runtime.gd
e2c277a14a29251e5974865d8411d1795015f62b31d384dcb2147a179f6be161  game/scripts/domain/audio_bus_names.gd
1796fd13cc3a0037105c455201c6ce749a1e611c82b671bdab975f164c4ec70b  game/scripts/domain/beat_choice.gd
f980b2ce495189849bb512d6d0bede534c2dacafd2c4e12b4b47673fc639f889  game/scripts/domain/branch_rule.gd
45ab62cba8902d28e0ac7295e1cffddad859b82f1c7c3797a3f15656af5d61f5  game/scripts/domain/dialogue_beat.gd
13f0b35bd4c1a32ec598422f05e3c1a75f697c2b44c06b723113f6d66db5e7b1  game/scripts/domain/implicit_profile.gd
551bd5a361a5d0d7c874e96ec6a5cbd9cb66c244410ab3e4c72672a5d4e5b42c  game/scripts/domain/ledger_moment.gd
155adba2e3530013a0f37dfbf9e03fd287a7877cc08ee243ac3c5482d8d5baad  game/scripts/domain/narrative_types.gd
352555456182af75867c8d5ff4a28561abe7b00bd32a9e09ad44aacd072158c6  game/scripts/domain/scene_event_def.gd
5f8d82d9d2f20d1c2ac0a075607188815cf4c2b01b571004120d875bd04312ea  game/scripts/domain/story_manifest.gd
78e863a9effb2bc9875139ff404490cb226d2d4cde3c6527380bf7df122d3cea  game/scripts/domain/tactile_prop_action.gd
3fc6f0d5b8ae2b98cde79d608cae65470a402bfe25cf909427d110e843de0bd8  game/scripts/domain/voice_cue.gd
eeca2e9896fda2cf5a73dc921455b7b023c594857cb4ab5e21d7f432e0b459d6  game/scripts/domain/voice_note_view_state.gd
b4ce54d06bfb228e1950583bbff6bc50a80cceba2521e95c945fee7afbe704b9  game/scripts/domain/warmth_ledger.gd
b1e49e3a328521a14ac7fdcd0736204e16e6148da122b31c2ef694f1a48f261c  game/scripts/domain/warmth_ledger_state.gd
7a164b5c5cf02b99cf03df9d90e46545c15254b1481321662004396038498570  game/scripts/interaction/condensation_painter.gd
283d9f269e0100195842d7db7168f27f5627117f1f61cdacb7920b8444edd264  game/scripts/interaction/prop_visual_states.gd
d75f6076c4313073febfb3cd58644f3471a9cf0ce3278e7c0c8d5241596ce25b  game/scripts/interaction/tactile_prop.gd
841fc7d4043fb686172217e3ef37b2312332262eb1d4e40033cc2d4335609f46  game/scripts/interaction/tactile_prop_controller.gd
88a9ee71f9139e19d7277e9bb783b9d2d2f244ea99270a506f513a2e50731ed1  game/scripts/stage/lighting_director.gd
afd167e8ff6e835afc32d3de23e51b10fde6a3623036e484fda1ee6a2526f609  game/scripts/stage/parallax_camera_25d.gd
920a524d9a203f25926f0c8688dd2d3d5a043ce05f3c35563d66d496104ccde3  game/scripts/stage/prop_anchor_layout.gd
a4303dd768c2a02a2ff49f22c03f8e18536a0094d4c6113a8f41480edc508871  game/scripts/stage/scene_atmosphere_presets.gd
236679fd417352a007b78c13c37cc6dd9182d9958586401a41f12257c2520c44  game/scripts/stage/scene_stage_25d.gd
c104e17c1d41005f19b61893ae47755f1a6aaffc595e6e4d00358104b9aabdd5  game/scripts/stage/window_weather_rig.gd
79b1ab15c17f16e826c9bc7f1b0e521040ce8a6ccd61e7271ae654bbfebc4bd6  game/scripts/ui/choice_pills.gd
ed116c71cffc01caeca31e96a51181c62e76ccb4078b9b266f6f80ecb26ce8c2  game/scripts/ui/cinema_hud_coordinator.gd
227e71eedd08341b0249d8c8d0c53cf3f49ecfe146c43093bdbb4cd374fc592f  game/scripts/ui/finale_montage_view.gd
ea26d990175946c28c5c8489118343c0f132c2a473ce5a2ce749502e128ff378  game/scripts/ui/keepsake_card_exporter.gd
ec8dd0f471f1c86c50963bae948a2d4fabd303a5465a7666c93fe3efac4fb53d  game/scripts/ui/minimal_subtitle_bar.gd
907160fd9008c51b2c449943e028269864b8ce877cbe44242fd72972a8e48e52  game/scripts/ui/quiet_pause_menu.gd
2a9566ccfdb57a35e3ac7f202ba78891f064ae21d098619bb71e34fd48d2bad2  game/scripts/ui/title_screen.gd
8f7c2bb15b6b64395a5fd6e921ca7fcee1eb38a7033993711f56c584f7b50244  game/scripts/ui/voice_whisper_prompt.gd
7f8e38432265a77f95ba7e65d7b8e78811d56bb4c6ce1e1244cb283d03614b4d  game/scripts/ui/warm_keepsake_journal.gd
79f548e7d88009b63f3dddec3a8103f59e9c59a0cebb97110aa15005b029a537  game/scripts/ui/wechat_voice_bar.gd
```

---

**File:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s2_godot_code.md`  
**Binary Verdict:** `REJECT`
