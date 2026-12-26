# 03 · Awesome GameDev Agent Skills Extract (v9 Clean-Slate)

### Godot 4.8 Chinese-Realism Interactive Narrative — Stage 2–4 Engineering & Craft Distillation

- **Deployed skill root (authoritative):** `/home/dianrobot/pkson/.agents/skills/` (24 curated skills copied from `awesome-gamedev-agent-skills` v3.1.0, Godot 4.8 verified 2026-12-16; mirrored at `.claude/skills/`). Upstream `.skills_ref/awesome-gamedev-agent-skills/` is gitignored provenance only.
- **Target project:** **`《给明天留一份》` (Save Some for Tomorrow)** — brand-new Godot `4.8.stable` project at `/home/dianrobot/pkson/game/` (`res://`), 2.5D CanvasItem multi-plane diorama (`SceneStage25D`, 6 scenes / 24 plates, 16 tactile physical props, 6 CanvasItem shaders), `gl_compatibility` runtime default + RTX 3070 Vulkan CI capture, 12–18 min full run + 3.5–4.5 min shared-engine showcase slice.
- **Canonical authority:** Bound by `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` and `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`. All retired v8 concepts (`《字不听话》`, `unruly_words/`, word tiles, sentence rails, 3D desk, four-quadrant desk, 22-node / 18-level scope) are permanently excluded.
- **Audience:** Stage 2 architecture/narrative/assets, Stage 3 integration/art/audio/feel/UI, Stage 4 performance/accessibility/export/QA.

---

## 1. Deployed Skill Inventory (24 Awesome-GameDev Skills in `.agents/skills/`)

Every path below is an exact, verified deployed path relative to `/home/dianrobot/pkson/`. Companion `references/` live inside each deployed folder (`<skill_dir>/references/...`).

### 1.1 Narrative, State, Endings, and Saves (3 deployed)

| Skill | Deployed `SKILL.md` Path | Key References / Assets | Stage 2–4 Role in 《给明天留一份》 |
|---|---|---|---|
| `dialogue-systems` | `.agents/skills/dialogue-systems/SKILL.md` | `references/runner.md`, `references/ink-and-yarn.md` | Data-driven branching graph, single external variable store (`StoryRuntime`), transition-only state writes, sandboxed condition evaluation, string-ID keys, BFS graph validation. |
| `visual-novel` | `.agents/skills/visual-novel/SKILL.md` | `references/script-and-flow.md` | Route/ending reachability walks, exact-beat save/load, backlog with voice replay, persistent seen-line store, `RichTextLabel` anti-jump `VC_CHARS_AFTER_SHAPING` reveal. |
| `save-systems` | `.agents/skills/save-systems/SKILL.md` | `references/versioning-and-migration.md` | Plain-JSON `WarmthLedgerState` snapshots in `user://`, schema version + permanent migration chain, atomic `.tmp` + `.bak` rename, corruption fallback, hard-delete wipe, round-trip headless test. |

### 1.2 Godot 4.8 Runtime, Verification & Export (11 deployed)

| Skill | Deployed `SKILL.md` Path | Key References / Scripts | Stage 2–4 Role in 《给明天留一份》 |
|---|---|---|---|
| `godot-gdscript` | `.agents/skills/godot-gdscript/SKILL.md` | `assets/check_scripts_compile.gd`, `references/annotations-and-typing.md` | Strict static typing (`untyped_declaration=2`), no `:=` on Variant returns, 4.7/4.8 breaking changes, coroutine validity guards, whole-project compile gate. |
| `godot-nodes-scenes` | `.agents/skills/godot-nodes-scenes/SKILL.md` | `scripts/check_godot_project.py`, `references/tree-and-instancing.md` | Composition, `instantiate()` + configure before `add_child()`, `%UniqueName`, 3-autoload startup order (`AppSettings`, `AudioStage`, `StoryRuntime`), `.uid` discipline, static reference checker. |
| `godot-signals-groups` | `.agents/skills/godot-signals-groups/SKILL.md` | `references/signal-patterns.md` | Call-down / signal-up decoupling, typed signals, `CONNECT_ONE_SHOT`, `bind()`, dead-connection headless checks, zero global `EventBus` dumping ground. |
| `godot-resources` | `.agents/skills/godot-resources/SKILL.md` | `references/resource-patterns.md` | Typed `Resource` schemas (`ImplicitProfile`, `SceneEventDef`, `DialogueBeat`, `VoiceCue`, `TactilePropAction`, `WarmthLedgerState`), `.tres` outputs, `duplicate_deep(Resource.DEEP_DUPLICATE_ALL)`, read-only `res://`. |
| `godot-ui-control` | `.agents/skills/godot-ui-control/SKILL.md` | `references/layout-and-theming.md` | `Control` anchors/containers under `CanvasLayer`, central `Theme`, `offset_transform_*` (4.7+), Balloon focus (4.8), `Alt+Enter` native fullscreen (4.8), headless multi-size layout test. |
| `godot-animation` | `.agents/skills/godot-animation/SKILL.md` | `assets/test_animation_states.gd`, `references/animation-tree-and-tween.md` | Single owner per property, one-shot `Tween`s killed & snapped to rest on scene switch, `"modulate:a"` sub-property tweening, `pivot_offset_ratio`. |
| `godot-shaders` | `.agents/skills/godot-shaders/SKILL.md` | `references/shading-language.md` | Godot 4.8 `canvas_item` `.gdshader` syntax, `: source_color`, `hint_screen_texture`, `BackBufferCopy` single-glass rule, headless compile check via `get_shader_uniform_list()`. |
| `godot-3d-essentials` | `.agents/skills/godot-3d-essentials/SKILL.md` | `assets/check_3d_scene.gd`, `references/scene-and-environment.md` | Renderer capability matrix (`gl_compatibility` vs `mobile` vs `forward_plus`) and environment/tonemap reference only; runtime stages are 2.5D CanvasItem (`Node2D`/`Sprite2D`), not 3D. |
| `godot-audio` | `.agents/skills/godot-audio/SKILL.md` | `assets/check_audio_buses.gd`, `references/buses-and-effects.md` | 9-bus AUD-4 layout validation, `AudioServer.set_bus_volume_linear()`, mute at 0, polyphony, looping imports, `AudioEffectHardLimiter`, headless bus checker. |
| `godot-gdscript-headless-testing` | `.agents/skills/godot-gdscript-headless-testing/SKILL.md` | — | `SceneTree` runners with explicit failure counts and `quit(1 if failed > 0 else 0)`, no bare `assert()`, mandatory `--import`, log grep for `SCRIPT ERROR|ERROR:|Parse Error:`. |
| `godot-export` | `.agents/skills/godot-export/SKILL.md` | `references/presets-and-cli.md` | Exact 4.8 templates (Linux + Android `arm64-v8a`), CLI `--export-release`, `include_filter` hygiene, `--export-pack` + `--main-pack` smoke run, 4.8 Android template path `res://android/build/dataLib/src/main/`. |

### 1.3 Art, Audio, Feel, UX, Input, Camera, Performance & Loop (10 deployed)

| Skill | Deployed `SKILL.md` Path | Key References / Scripts | Stage 2–4 Role in 《给明天留一份》 |
|---|---|---|---|
| `audio-design` | `.agents/skills/audio-design/SKILL.md` | `references/adaptive-music.md` | 9-bus mix graph, squared slider→dB curve, `Voice_Close` sidechain ducking on `Music`/`Ambience`/`Voice_Diegetic`, `-24/-18 LUFS` & `≤ -1.0 dBTP` (`ffmpeg ebur128`), `AudioStreamSynchronized`, Foley variation. |
| `game-visuals` | `.agents/skills/game-visuals/SKILL.md` | `references/renderers.md`, `references/looks.md` | Translates contemporary Chinese cinema lighting (rainy convenience store glow, warm desk lamp, tangerine dusk, morning sun) into renderer-safe layered atmosphere without over-blooming. |
| `create-game-assets` | `.agents/skills/create-game-assets/SKILL.md` | `scripts/asset_report.py`, `scripts/build_preview_sheet.py`, `references/*` | Style-anchored 24-plate & 16-prop production, straight-alpha decontaminated edges, `--require-alpha` QA gate, contact sheet verification, provenance records. |
| `shader-programming` | `.agents/skills/shader-programming/SKILL.md` | `references/effects.md` | Endpoint-verified math for `rain_window_25d`, `condensation_wipe`, `warm_steam_rise`, `light_shaft_25d`, `diegetic_warm_rim`, `film_vignette_grain_2d`; safe `smoothstep` ordering; zero glyph blur. |
| `game-ui-ux` | `.agents/skills/game-ui-ux/SKILL.md` | `references/layout-and-flow.md` | Minimal cinema HUD (≤12% art target), screen stack, `focus_behavior_recursive` modal traps, Android safe-area insets, WCAG AAA body `>=7.0:1` / UI `>=4.5:1`, event-driven UI. |
| `game-feel` | `.agents/skills/game-feel/SKILL.md` | `references/feedback-recipes.md` | Restrained tactile feedback (`small` tier for daily objects, zero arcade bounce/camera shake), real-time decay, `reduced_motion` & `reduce_flashing` accessibility compliance. |
| `camera-systems` | `.agents/skills/camera-systems/SKILL.md` | `references/follow-and-framing.md` | Frame-rate-independent 2.5D diorama parallax smoothing (`1 - exp(-8.0 * dt)`), strict drag-time freeze, zero nausea/drift, view clamping within 5% bleed margin. |
| `input-systems` | `.agents/skills/input-systems/SKILL.md` | `references/buffering-and-accessibility.md` | Unified `InputMap` actions across desktop mouse/keyboard/gamepad and Android touch; zero raw key reads; tap-replaces-drag accessibility equivalents; headless binding audit. |
| `performance-optimization` | `.agents/skills/performance-optimization/SKILL.md` | `references/profiling-and-budgets.md` | Measure-first 60 FPS frame budgets (desktop ≤80 scene draw calls / ≤160 MiB; Android ≤50 / ≤80 MiB), zero per-frame allocations, shader warmup, clean shutdown (0 ObjectDB/resource leaks). |
| `game-loop` | `.agents/skills/game-loop/SKILL.md` | `references/*` | Playable-first iterative vertical slice → live RTX 3070 observation → refine loop. |

### 1.4 Deliberately Excluded (Not Installed in `.agents/skills/`)

- **Other engines:** Unity, Unreal, Web (Phaser/PixiJS/three.js), Roblox, Bevy, Ebitengine, Defold, LÖVE, pygame, and multi-engine `router`.
- **Unused Godot subsystems:** `godot-csharp` (standard GDScript 4.8 binary), `godot-multiplayer`, `godot-tilemap`, `godot-2d-movement`, `godot-physics` (2.5D CanvasItem uses `Area2D`/polygon hit-testing, no 3D Jolt rigid bodies).
- **Non-narrative disciplines & genres:** `level-design`, `game-ai`, `ai-behavior-trees-utility-ai`, `procedural-gen`, `physics-tuning`, `platformer`, `roguelike`, `rpg`, `fps-shooter`, `tower-defense`, `card-game`, `survival-crafting`, `puzzle`.

---

## 2. High-Impact Patterns for Stage 2–4

### 2.1 Narrative State Machine, Single Store & Reachability

**Deployed skills:** `.agents/skills/dialogue-systems/SKILL.md`, `.agents/skills/visual-novel/SKILL.md`.

- Model beats as typed JSON → `.tres` data (`SceneEventDef`, `DialogueBeat`, `BeatChoice`, `BranchRule`); never build a bespoke scripting language and never call `eval()` on data expressions.
- All user-facing prose lives in `game/data/story/strings/{zh_cn,story_zh_cn}.json` keyed by stable string IDs (zero hardcoded Chinese literals in `.gd` or `.tscn`).
- **One state owner (`StoryRuntime`)**: holds the sole mutable `WarmthLedgerState` + `ImplicitProfile`. UI and stage receive `duplicate_deep()` snapshots and send commands through `MainDirector` only.
- **Revisit-safe transitions**: apply narrative mutations on transitions (choice commit or prop action completion), never on revisitable display nodes. Silence, refusal, flipping the phone down, and not sending are first-class transitions, never failure states.
- **Zero-jump single-line subtitle reveal (Godot 4.8)**:
  ```gdscript
  label.text = localized_line
  label.visible_characters = 0
  label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
  ```
  Always enforce single-line rendering (≤22 CJK target / ≤24 strict 1.0x cap / ≤16 at ≥1.25x, ≤90% safe width, ≥1.0 s, ≤9 glyphs/s, ≥10 s no-duplicate window).
- **Mandatory static + headless validation**: run BFS graph reachability across all canonical tracks (`U`, `W`, `S`, `F-A`, `F-B`, `F-C` + `family_boundary_locked` + 6 exits) to prove 0 unreachable nodes, 0 dead ends, 0 undeclared vars, and 0 parental-reconciliation leaks when `family_boundary_locked == true`.

### 2.2 Save Systems, Privacy & Atomic Hard Delete

**Deployed skill:** `.agents/skills/save-systems/SKILL.md`.

- Persist **plain JSON data** (`user://warmth_ledger.json`, schema version integer stamped from v1) — never serialize `Node`/`Resource` objects, never use `var_to_str()` / object-enabled `get_var()`, never write under `res://`.
- **Atomic write (`LedgerStore`, M04)**: write `.tmp` → `close()` → rename existing to `.bak` → `DirAccess.rename_absolute(tmp, path)`. Storage commits **before** `StoryRuntime` emits `ledger_updated`.
- **Godot JSON float trap**: JSON parses all numbers as `float` (`1` → `1.0`). Explicitly cast integer fields (`version`, `state_epoch`, indices) with `int()` on load and compare field-by-field in round-trip tests.
- **Privacy & Hard-Delete Contract**: persist zero `model_inference` diagnostic labels; keep settings (`user://settings.json`) isolated from run state; hard-delete atomically bumps `state_epoch`, wipes in-memory buffers, rolls back prop state, deletes primary + `.bak` + `.tmp`, and leaves zero residual personal text.

### 2.3 Restrained Chinese-Realism Tactile Feel (Zero Word-Tiles, Zero Arcade Juice)

**Deployed skill:** `.agents/skills/game-feel/SKILL.md`.

- Daily physical props (`prop_01..prop_16` in `art/05_props_and_shaders_spec.md`) use **small-tier** tactile feedback only: zero camera shake, zero `Engine.time_scale` hit-stop, 0–4 subtle particles (e.g., steam curl, drip bead), gentle press settle (`scale = (1.03, 0.97)` over `0.08 s` on visual child only, `TRANS_BACK`/`EASE_OUT` return in `0.18 s` snapped strictly to rest).
- **Never** touch `Engine.time_scale` for prop feedback; audio, rain ambience, and input remain continuous.
- **Accessibility**: `reduced_motion = true` stops parallax, cloth sway, steam curl, rain fall, rim breathing, and stepped grain while keeping all prop state transitions and wipe results intact; `reduce_flashing = true` caps warm tint shift ≤8% luminance (WCAG 2.3.1).

### 2.4 2.5D CanvasItem Shader Discipline (Vulkan Mobile + `gl_compatibility` Parity)

**Deployed skills:** `.agents/skills/shader-programming/SKILL.md`, `.agents/skills/godot-shaders/SKILL.md`, `.agents/skills/game-visuals/SKILL.md`.

- Every shader in `game/shaders/` MUST declare `shader_type canvas_item;` (no `spatial`, no `NORMAL`/`VIEW`/`ALBEDO`/`EMISSION`). The 6 verified compiled shaders are: `res://shaders/cinema_warm_grade.gdshader`, `res://shaders/condensation_wipe.gdshader`, `res://shaders/diegetic_warm_rim.gdshader`, `res://shaders/rain_window_25d.gdshader`, `res://shaders/sunbeam_dust_25d.gdshader`, `res://shaders/warm_steam_rise.gdshader` — all using `uniform bool reduced_motion = false;` (never `motion_enabled`).
- **Single screen-read rule**: at most ONE `BackBufferCopy` (`copy_mode = RECT`) tightly enclosing the glass pane; `res://shaders/condensation_wipe.gdshader` (`uniform sampler2D screen_tex : hint_screen_texture`) is the ONLY shader allowed to read screen texture.
- Annotate all color uniforms with `: source_color`; guard `smoothstep(e0, e1, x)` with `e0 < e1`; never wrap `TIME` awkwardly (respect 3600 s rollover); never blur or apply chromatic aberration over subtitles/UI.
- **Headless compile check**: `load()` compiles shaders lazily; force compilation by calling `shader.get_shader_uniform_list()` across all `.gdshader` files and grep for `SHADER ERROR|Shader compilation failed`.

### 2.5 Nine-Bus Audio Mixing, Real-Human Voice & Loudness

**Deployed skills:** `.agents/skills/audio-design/SKILL.md`, `.agents/skills/godot-audio/SKILL.md`.

- **Exact 9-bus AUD-4 tree (`game/default_bus_layout.tres`)**:
  `Master` ← `Music` ← `MusicDuck`, plus `Ambience`, `SFX`, `Voice_Close`, `Voice_Diegetic`, `UI`, `MicCapture` (`mute = true` permanently). Zero players routed directly to `Master`. Forbidden aliases: `BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`.
- **Master protection**: `AudioEffectHardLimiter` (`ceiling = -1.0 dB`, never deprecated `AudioEffectLimiter`).
- **Slider curve**: square 0..1 (`gain * gain`), apply `AudioServer.set_bus_volume_linear()`, and explicitly call `set_bus_mute(idx, gain <= 0.0)` to prevent `-inf dB`.
- **Sidechain ducking**: `Voice_Close` keys `AudioEffectCompressor` on `Music` (`-28 dB`, `4:1`, `attack_us = 800`, `release_ms = 420`), `Ambience` (`-28 dB`, `2.5:1`, `1200 us`, `650 ms`), and `Voice_Diegetic` (`-30 dB`, `6:1`, `1200 us`, `450 ms`). Scripted quiet-window fades tween `MusicDuck` (`0 → -12 dB`), preserving user slider gain on `Music`.
- **Loudness & verification**: `-18 LUFS` `Voice_Close` OGGs, `-24 LUFS` `Voice_Diegetic` OGGs; session mix `-24 LUFS ±2` desktop / `-18 LUFS ±2` mobile, `<= -1.0 dBTP` via `ffmpeg -af ebur128=peak=true`; verify bus wiring with `.agents/skills/godot-audio/assets/check_audio_buses.gd`.
- **Zero-mic parity**: `MicCapture` analyzes RMS energy in RAM via `AudioEffectCapture` and discards frames immediately (zero disk write, zero upload); every mic beat has a 1:1 tactile/muted equivalent.

### 2.6 Godot 4.8 Best Practices, Verification & Export

**Deployed skills:** `.agents/skills/godot-gdscript/SKILL.md`, `.agents/skills/godot-nodes-scenes/SKILL.md`, `.agents/skills/godot-gdscript-headless-testing/SKILL.md`, `.agents/skills/godot-export/SKILL.md`.

- **Godot 4.8 specifics**:
  - `untyped_declaration=2`; use `absf`/`clampf`/`maxi`/`lerpf` instead of Variant `abs`/`clamp`/`max`/`lerp`.
  - 4.8 script cannot inherit its own inner class; `ClassDB.can_instantiate()` ignores global `class_name` scripts (use `ProjectSettings.get_global_class_list()`); 4.7+ overrides inherit parent return types & packed-array element writes skip setters.
  - 4.8 UI: Balloon auto-focus is default; `Alt+Enter` natively triggers `ui_toggle_fullscreen`; Container child animation uses 4.7+ `offset_transform_*`; Movie Maker resolution comes from `window_width_override`/`window_height_override`, NOT `--resolution`.
  - 4.8 Android custom templates moved to `res://android/build/dataLib/src/main/`.
  - `rg --glob "*.gd"` only (never `--type gdscript`).
- **Mandatory Stage 2–4 verification chain (run against `/home/dianrobot/pkson/game/` ONLY)**:
  ```bash
  timeout 60 godot --headless --path game --import
  python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py game --json
  timeout 60 godot --headless --path game --script .agents/skills/godot-gdscript/assets/check_scripts_compile.gd
  timeout 60 godot --headless --path game --script .agents/skills/godot-audio/assets/check_audio_buses.gd
  timeout 120 godot --headless --path game --script res://tests/test_runner.gd
  ```
- **Live hardware-GPU capture (RTX 3070, never `--headless`, never `llvmpipe`)**:
  ```bash
  VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
    xvfb-run -a -s "-screen 0 1280x720x24" \
    timeout 120 godot --audio-driver Dummy --rendering-driver vulkan --path game ...
  ```
- Always inspect full logs for `SCRIPT ERROR|ERROR:|Parse Error:|ObjectDB instances were leaked|resources still in use at exit` — exit code 0 alone never proves a clean Godot run.

---

## 3. Stage 2–4 Skill Adoption Map (Deployed `.agents/skills/` Only)

| Stage | Deployed Skills Loaded First | Concrete Outputs / Binary Gates |
|---|---|---|
| **Stage 2 — Baseline, Data, Art Plates & Vertical Slice** | `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources`, `dialogue-systems`, `visual-novel`, `save-systems`, `create-game-assets`, `game-visuals`, `shader-programming`, `godot-shaders`, `audio-design`, `godot-audio`, `godot-gdscript-headless-testing`, `game-loop` | Clean `game/` boot (3 autoloads, 9 buses, 0 leaks); 14-module compile `broken=0`; 24 plates + 16 props + 6 `canvas_item` shaders passing `asset_report.py` + RTX 3070 capture; 532-voice OGGs + SHA-256 `audio_cues.json`; QA probe harness with red-before-green negative tests. |
| **Stage 3 — Full 4-Act Integration, UX & Polish** | `game-ui-ux`, `godot-ui-control`, `godot-animation`, `game-feel`, `camera-systems`, `input-systems`, `visual-novel`, `audio-design`, `godot-audio`, `game-visuals` | Complete 5-script playthrough (`00_prologue`..`04_act4`), all tracks + `family_boundary_locked` + 6 exits verified via BFS & headless sweep; 1-line subtitle + WCAG ≥7.0:1/≥4.5:1 verified at 1.0x & 1.25x+; zero-mic parity & `ebur128` loudness verified; reduced-motion + tap-replaces-drag verified. |
| **Stage 4 — Hardening, Profiling & Clean Export** | `performance-optimization`, `godot-export`, `godot-gdscript-headless-testing`, `save-systems`, `input-systems`, `game-ui-ux` | Desktop 60 FPS (≤80 draw calls / ≤160 MiB) & Android budget (≤50 / ≤80 MiB); `--export-pack` + `--main-pack` smoke test; Linux + Android (`arm64-v8a`, `INTERNET=false`) clean release exports verified with `apksigner`/`aapt2` & `SHA256SUMS.txt`. |

---

## 4. Non-Negotiable Anti-Pattern Checklist

1. **Zero legacy contamination**: never copy or reference `unruly_words/`, repo-root `scripts/desk_showcase.gd`, word-tile blocks, or `spatial` 3D shaders inside `game/`.
2. **Zero dual state**: `StoryRuntime` owns `WarmthLedgerState`; UI never owns or mutates game state directly.
3. **Zero unsafe saves**: plain JSON in `user://` only; atomic `.tmp` + `.bak`; `int()` cast loaded numbers; hard-delete cleans `.bak`/`.tmp` and bumps `state_epoch`.
4. **Zero silent audio mistakes**: never leave a player on `Master`, never pass `0..1` to `set_bus_volume_db`, never write `-inf` (mute at 0), never unmute `MicCapture`, never use deprecated `AudioEffectLimiter`.
5. **Zero shader regressions**: `shader_type canvas_item;` only; max 1 `BackBufferCopy`; never blur text; always use `: source_color`.
6. **Zero subtitle/UX bloat**: never wrap subtitles to 2 lines, never route choices through the subtitle bar, never show tutorial banners, never use `opacity < readable contrast` on interactive labels.
7. **Zero fake passes**: never trust Godot exit code 0 without log grep, never treat `llvmpipe` or `--headless` as GPU visual proof, never ship without verified red-before-green QA gates.
