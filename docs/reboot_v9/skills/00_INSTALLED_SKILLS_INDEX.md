# Installed Game-Dev Skills Index & Studio Rules (Reboot v9)

> **Purpose**: Canonical map of all curated game-development skills installed in `/home/dianrobot/pkson/.agents/skills/`, mapped to our studio departments, plus extracted non-negotiable **Godot 4.8** and **Narrative Studio** rules for the clean-slate reboot.

---

## 1. Environment & Installation Summary (Verified)

| Item | Verified Value |
| :--- | :--- |
| **Godot Binary** | `/home/dianrobot/.local/bin/godot` → `4.8.stable.official.6b1d9928d` (Standard GDScript build, non-Mono) |
| **Project Baseline** | `config_version=5`, `config/features=PackedStringArray("4.8", ...)` |
| **Install Root** | `/home/dianrobot/pkson/.agents/skills/` (**41** curated skills, copied physically — **0 symlinks**, since Antigravity skips symlinked dirs inside `.agents/skills/`) |
| **Claude/Codex Mirror** | `/home/dianrobot/pkson/.claude/skills/` (**41** relative symlinks → `../../.agents/skills/*`) + `/home/dianrobot/pkson/.claude/agents/` (**19** curated studio role agents copied physically) |
| **Global Collisions** | **0** (intentionally skipped `code-review`, `design-system`, `prototype` from `Claude-Code-Game-Studios` to avoid shadowing global skills) |
| **Reference Exclusion** | `.skills_ref/` added to `/home/dianrobot/pkson/.gitignore` |

### Source Repositories & Curation Policy

1. **`.skills_ref/godogen`** → **2 skills installed** (`engine-guide`, `asset-gen`)
   - Pruned non-Godot engine guides (`babylon.md`, `bevy.md`, `html.md`, `threejs.md`) from `engine-guide/`, retaining `godot-gdscript.md`, `godot.md`, and `setup.md`.
2. **`.skills_ref/awesome-gamedev-agent-skills`** → **24 skills installed** (11 Godot 4.8 GDScript + 11 craft disciplines + `visual-novel` + `game-loop`)
   - Kept flat exact directory names in `.agents/skills/` so internal relative script calls (e.g., `../godot-nodes-scenes/scripts/check_godot_project.py`) work out of the box.
   - Skipped all Unity, Unreal, Web (Phaser/PixiJS/three.js), Roblox, Bevy, Ebitengine, Defold, LÖVE, pygame skills, multi-engine `router`, non-narrative genres (FPS/platformer/roguelike/RPG/TD/card/survival/puzzle), `godot-csharp` (non-Mono binary), `godot-multiplayer`, `godot-tilemap`, `godot-2d-movement`, and `godot-physics`.
3. **`.skills_ref/Claude-Code-Game-Studios`** → **15 skills installed** (Narrative, Art, Audio, UX, QA, Gates, Vertical Slice)
   - Skipped Unity/Unreal specialists, combat/economy/live-ops/store-publish bloat, and the 3 skills colliding with global skills (`code-review`, `design-system`, `prototype`).
   - *Runtime note*: Claude-Code-specific `yaml-helper.sh` inline lines gracefully fall back to defaults in Antigravity; optional upstream agent personas, rules, and templates remain readable under gitignored `.skills_ref/Claude-Code-Game-Studios/.claude/`.

---

## 2. Department-to-Skills Mapping

### A. Product, Direction & Vertical Slice (`coordinator` / `product`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `game-loop` | `.agents/skills/game-loop/SKILL.md` | Playable-first iterative build → playtest → refine loop |
| `vertical-slice` | `.agents/skills/vertical-slice/SKILL.md` | End-to-end playable slice gate proving emotional & technical loop |
| `gate-check` | `.agents/skills/gate-check/SKILL.md` | Formal stage-transition readiness gate (`PASS / CONCERNS / NOT ASSESSED / FAIL`) |
| `playtest-report` | `.agents/skills/playtest-report/SKILL.md` | Structured emotional, pacing, and usability playtest reporting |

### B. Narrative & Localization (`narrative-lead`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `team-narrative` | `.agents/skills/team-narrative/SKILL.md` | End-to-end narrative production pipeline & `ND-CONSISTENCY` review |
| `dialogue-systems` | `.agents/skills/dialogue-systems/SKILL.md` | Branching dialogue graphs, state variables, revisit-safe transitions, graph validation |
| `visual-novel` | `.agents/skills/visual-novel/SKILL.md` | Route/ending reachability walks, exact-beat save/load, backlog voice replay, anti-jump text reveal |
| `consistency-check` | `.agents/skills/consistency-check/SKILL.md` | Cross-document contradiction & entity registry checks |
| `localize` | `.agents/skills/localize/SKILL.md` | String-ID discipline, zero hardcoded prose, subtitle/dialogue headroom & cultural review |

### C. Art, Visual Atmosphere & Asset Production (`art-lead`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `art-bible` | `.agents/skills/art-bible/SKILL.md` | 9-section visual identity bible (`art-director`, `ux-designer`, `technical-artist` lenses) |
| `asset-spec` | `.agents/skills/asset-spec/SKILL.md` | Per-asset visual specs and anchored AI generation prompts |
| `asset-audit` | `.agents/skills/asset-audit/SKILL.md` | Asset naming conventions, size/memory budgets, orphan/missing reference audit |
| `create-game-assets` | `.agents/skills/create-game-assets/SKILL.md` | Style-family consistency, provenance manifest, raster alpha/size QA scripts |
| `game-visuals` | `.agents/skills/game-visuals/SKILL.md` | Warm cinema lighting, rain reflections, window bounce light, renderer-fit atmosphere |
| `asset-gen` | `.agents/skills/asset-gen/SKILL.md` | Headless Blender `bpy`, local/paid image/3D/audio generation + slicing/looping scripts |
| `shader-programming` | `.agents/skills/shader-programming/SKILL.md` | Dissolve, fresnel rim, vignette, atmospheric post-processing shader math |
| `godot-shaders` | `.agents/skills/godot-shaders/SKILL.md` | Godot 4.8 `.gdshader` (`canvas_item`/`spatial`), `source_color`, headless compile check |
| `godot-3d-essentials` | `.agents/skills/godot-3d-essentials/SKILL.md` | `Camera3D`, lights, `WorldEnvironment` (AgX), materials, renderer parity, headless 3D check |
| `godot-animation` | `.agents/skills/godot-animation/SKILL.md` | `AnimationPlayer`, `AnimationTree`, `Tween`, 4.7+ `offset_transform_*`, state test |
| `camera-systems` | `.agents/skills/camera-systems/SKILL.md` | Cinematic framing, deadzone/bounds, smooth camera transitions |

### D. Voice & Audio (`voice-audio-lead`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `team-audio` | `.agents/skills/team-audio/SKILL.md` | Audio direction → sound specs → bus/ducking implementation → mix QA |
| `audio-design` | `.agents/skills/audio-design/SKILL.md` | Bus graph, dB slider curve, voice-keyed music ducking, `-24/-18 LUFS` loudness, `ebur128` metering |
| `godot-audio` | `.agents/skills/godot-audio/SKILL.md` | `AudioStreamPlayer`, `AudioServer` linear helpers, polyphony, headless bus check (`check_audio_buses.gd`) |
| `asset-gen` *(helper)* | `.agents/skills/asset-gen/scripts/loop_audio.py` | Seamless ambience loop preparation |

### E. UI/UX & Tactile Interaction (`art-lead` + `godot-lead`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `ux-design` | `.agents/skills/ux-design/SKILL.md` | Screen/flow/HUD specs anchored to player emotional journey |
| `ux-review` | `.agents/skills/ux-review/SKILL.md` | Readability, focus flow, accessibility, and zero-clutter UX gate |
| `game-ui-ux` | `.agents/skills/game-ui-ux/SKILL.md` | Screen stack, Android/desktop safe-area insets, WCAG contrast/size, event-driven HUD |
| `godot-ui-control` | `.agents/skills/godot-ui-control/SKILL.md` | `Control` anchors/containers, `Theme`, focus wiring, headless multi-size layout test |
| `game-feel` | `.agents/skills/game-feel/SKILL.md` | Eased tactile prop feedback, subtle breathing motion, reduce-motion/flash accessibility |
| `input-systems` | `.agents/skills/input-systems/SKILL.md` | Intent-named `InputMap` actions (mouse/touch/keyboard/gamepad), zero raw key reads, binding audit |

### F. Godot 4.8 Engineering & Tech (`godot-lead`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `engine-guide` | `.agents/skills/engine-guide/SKILL.md` | Godot 4.8 build-time `SceneTree` builders, silent-failure quirks, deterministic Movie Maker capture |
| `godot-gdscript` | `.agents/skills/godot-gdscript/SKILL.md` | GDScript 2.0 static typing, 4.7/4.8 breaking changes, whole-project compile check |
| `godot-nodes-scenes` | `.agents/skills/godot-nodes-scenes/SKILL.md` | Scene composition, autoload lifecycle, `.uid` safety, static project checker |
| `godot-signals-groups` | `.agents/skills/godot-signals-groups/SKILL.md` | Call-down/signal-up decoupling, typed Callables, event bus, dead-connection checks |
| `godot-resources` | `.agents/skills/godot-resources/SKILL.md` | Typed `Resource` schemas, `.tres`, `duplicate_deep()`, threaded loading |
| `save-systems` | `.agents/skills/save-systems/SKILL.md` | Plain-JSON saves in `user://`, schema versioning/migrations, atomic `.tmp` + `.bak` writes |
| `performance-optimization` | `.agents/skills/performance-optimization/SKILL.md` | Measure-first CPU/GPU profiling, draw call & VRAM budgets (Linux & Android) |
| `godot-export` | `.agents/skills/godot-export/SKILL.md` | CLI exports (Linux/Windows/Android), 4.8 template paths, `--export-pack` + `--main-pack` smoke check |

### G. QA & Automated Verification (`qa-director`)
| Skill | Path | Primary Use |
| :--- | :--- | :--- |
| `godot-gdscript-headless-testing` | `.agents/skills/godot-gdscript-headless-testing/SKILL.md` | `SceneTree` headless runner with real non-zero exit codes, log error grepping |
| `qa-plan` | `.agents/skills/qa-plan/SKILL.md` | Shift-left QA matrix by story type (Logic / Integration / Visual-Feel / UI / Config-Data) |
| `smoke-check` | `.agents/skills/smoke-check/SKILL.md` | Critical-path automated + launch smoke gate prior to manual/visual QA |
| `test-evidence-review` | `.agents/skills/test-evidence-review/SKILL.md` | Anti-slacking verification audit of assertions and retained screenshot evidence |

### Bundled Executable Verification Scripts Ready to Use (All Smoke-Tested `rc=0`)
| Tool | Exact Path | Verified Smoke Invocation & Result |
| :--- | :--- | :--- |
| Static Godot project checker | `.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py` | `python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py <proj> --json` (`rc=0`, JSON schema v1) |
| Whole-project GDScript compiler | `.agents/skills/godot-gdscript/assets/check_scripts_compile.gd` | `timeout 30 godot --headless --path <proj> --script .agents/skills/godot-gdscript/assets/check_scripts_compile.gd` (`rc=0`, `scripts checked: 1, broken: 0`) |
| Audio bus wiring checker | `.agents/skills/godot-audio/assets/check_audio_buses.gd` | `timeout 30 godot --headless --path <proj> --script .agents/skills/godot-audio/assets/check_audio_buses.gd` (`rc=0`, `unknown bus references: 0`) |
| 3D scene sanity checker | `.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd` | `timeout 30 godot --headless --path <proj> --script .agents/skills/godot-3d-essentials/assets/check_3d_scene.gd -- res://<scene>.tscn` |
| Animation state checker | `.agents/skills/godot-animation/assets/test_animation_states.gd` | Copy to `res://tests/` and run under `godot --headless --script` |
| Raster asset QA gate | `.agents/skills/create-game-assets/scripts/asset_report.py` | `python3 .agents/skills/create-game-assets/scripts/asset_report.py <img> --expect-size WxH --require-alpha --json` (`rc=0`, `"ok": true`) |
| Contact sheet builder | `.agents/skills/create-game-assets/scripts/build_preview_sheet.py` | `python3 .agents/skills/create-game-assets/scripts/build_preview_sheet.py <imgs...> --out <sheet.png> --columns 4 --cell-size 192` (`rc=0`, PNG written) |
| Seamless audio loop cutter | `.agents/skills/asset-gen/scripts/loop_audio.py` | `python3 .agents/skills/asset-gen/scripts/loop_audio.py <in.wav> -o <out.wav> --length <s>` (or `--bpm <bpm> --bars <n>`) (`rc=0`, `"ok": true`, crossfaded WAV written) |
| Sprite-kit grid slicer | `.agents/skills/asset-gen/scripts/grid_slice.py` | `python3 .agents/skills/asset-gen/scripts/grid_slice.py <kit.png> -o <dir> --grid 2x2 --names "a,b,c,d"` (`rc=0`, `"ok": true`, 4 PNGs sliced) |

### Deployed Studio Role Agents (`/home/dianrobot/pkson/.claude/agents/`, 19 agents)
All 19 role personas from `Claude-Code-Game-Studios` are deployed and YAML-validated in `/home/dianrobot/pkson/.claude/agents/`:
- **Direction & Production**: `creative-director.md`, `producer.md`, `game-designer.md`, `systems-designer.md`
- **Narrative**: `narrative-director.md`, `writer.md`, `world-builder.md`
- **Art & UX**: `art-director.md`, `technical-artist.md`, `ux-designer.md`
- **Audio**: `audio-director.md`, `sound-designer.md`
- **Godot 4.8 Engineering**: `godot-specialist.md`, `godot-gdscript-specialist.md`, `godot-shader-specialist.md`, `ui-programmer.md`, `gameplay-programmer.md`
- **QA**: `qa-lead.md`, `qa-tester.md`

Mirrored skills for Claude Code/Codex auto-discovery: `/home/dianrobot/pkson/.claude/skills/<41 skills>` → `../../.agents/skills/<name>`.

---

## 3. Complete Installed Skills Manifest (41 Skills)

| # | Skill Name | Source Repo | Department | Installed Path |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `art-bible` | `Claude-Code-Game-Studios` | Art | `.agents/skills/art-bible/SKILL.md` |
| 2 | `asset-audit` | `Claude-Code-Game-Studios` | Art | `.agents/skills/asset-audit/SKILL.md` |
| 3 | `asset-gen` | `godogen` | Art / Audio | `.agents/skills/asset-gen/SKILL.md` |
| 4 | `asset-spec` | `Claude-Code-Game-Studios` | Art | `.agents/skills/asset-spec/SKILL.md` |
| 5 | `audio-design` | `awesome-gamedev-agent-skills` | Audio | `.agents/skills/audio-design/SKILL.md` |
| 6 | `camera-systems` | `awesome-gamedev-agent-skills` | Art / Tech | `.agents/skills/camera-systems/SKILL.md` |
| 7 | `consistency-check` | `Claude-Code-Game-Studios` | Narrative | `.agents/skills/consistency-check/SKILL.md` |
| 8 | `create-game-assets` | `awesome-gamedev-agent-skills` | Art | `.agents/skills/create-game-assets/SKILL.md` |
| 9 | `dialogue-systems` | `awesome-gamedev-agent-skills` | Narrative / Tech | `.agents/skills/dialogue-systems/SKILL.md` |
| 10 | `engine-guide` | `godogen` *(Godot pruned)* | Tech | `.agents/skills/engine-guide/SKILL.md` |
| 11 | `game-feel` | `awesome-gamedev-agent-skills` | UX / Tech | `.agents/skills/game-feel/SKILL.md` |
| 12 | `game-loop` | `awesome-gamedev-agent-skills` | Product | `.agents/skills/game-loop/SKILL.md` |
| 13 | `game-ui-ux` | `awesome-gamedev-agent-skills` | UX | `.agents/skills/game-ui-ux/SKILL.md` |
| 14 | `game-visuals` | `awesome-gamedev-agent-skills` | Art | `.agents/skills/game-visuals/SKILL.md` |
| 15 | `gate-check` | `Claude-Code-Game-Studios` | Product / QA | `.agents/skills/gate-check/SKILL.md` |
| 16 | `godot-3d-essentials` | `awesome-gamedev-agent-skills` | Art / Tech | `.agents/skills/godot-3d-essentials/SKILL.md` |
| 17 | `godot-animation` | `awesome-gamedev-agent-skills` | Art / Tech | `.agents/skills/godot-animation/SKILL.md` |
| 18 | `godot-audio` | `awesome-gamedev-agent-skills` | Audio / Tech | `.agents/skills/godot-audio/SKILL.md` |
| 19 | `godot-export` | `awesome-gamedev-agent-skills` | Tech / QA | `.agents/skills/godot-export/SKILL.md` |
| 20 | `godot-gdscript` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/godot-gdscript/SKILL.md` |
| 21 | `godot-gdscript-headless-testing` | `awesome-gamedev-agent-skills` | QA / Tech | `.agents/skills/godot-gdscript-headless-testing/SKILL.md` |
| 22 | `godot-nodes-scenes` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/godot-nodes-scenes/SKILL.md` |
| 23 | `godot-resources` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/godot-resources/SKILL.md` |
| 24 | `godot-shaders` | `awesome-gamedev-agent-skills` | Art / Tech | `.agents/skills/godot-shaders/SKILL.md` |
| 25 | `godot-signals-groups` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/godot-signals-groups/SKILL.md` |
| 26 | `godot-ui-control` | `awesome-gamedev-agent-skills` | UX / Tech | `.agents/skills/godot-ui-control/SKILL.md` |
| 27 | `input-systems` | `awesome-gamedev-agent-skills` | UX / Tech | `.agents/skills/input-systems/SKILL.md` |
| 28 | `localize` | `Claude-Code-Game-Studios` | Narrative | `.agents/skills/localize/SKILL.md` |
| 29 | `performance-optimization` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/performance-optimization/SKILL.md` |
| 30 | `playtest-report` | `Claude-Code-Game-Studios` | Product / QA | `.agents/skills/playtest-report/SKILL.md` |
| 31 | `qa-plan` | `Claude-Code-Game-Studios` | QA | `.agents/skills/qa-plan/SKILL.md` |
| 32 | `save-systems` | `awesome-gamedev-agent-skills` | Tech | `.agents/skills/save-systems/SKILL.md` |
| 33 | `shader-programming` | `awesome-gamedev-agent-skills` | Art / Tech | `.agents/skills/shader-programming/SKILL.md` |
| 34 | `smoke-check` | `Claude-Code-Game-Studios` | QA | `.agents/skills/smoke-check/SKILL.md` |
| 35 | `team-audio` | `Claude-Code-Game-Studios` | Audio | `.agents/skills/team-audio/SKILL.md` |
| 36 | `team-narrative` | `Claude-Code-Game-Studios` | Narrative | `.agents/skills/team-narrative/SKILL.md` |
| 37 | `test-evidence-review` | `Claude-Code-Game-Studios` | QA | `.agents/skills/test-evidence-review/SKILL.md` |
| 38 | `ux-design` | `Claude-Code-Game-Studios` | UX | `.agents/skills/ux-design/SKILL.md` |
| 39 | `ux-review` | `Claude-Code-Game-Studios` | UX | `.agents/skills/ux-review/SKILL.md` |
| 40 | `vertical-slice` | `Claude-Code-Game-Studios` | Product / QA | `.agents/skills/vertical-slice/SKILL.md` |
| 41 | `visual-novel` | `awesome-gamedev-agent-skills` | Narrative | `.agents/skills/visual-novel/SKILL.md` |

---

## 4. Extracted Godot 4.8 Studio Rules (Non-Negotiable)

### 4.1 GDScript 2.0 & Godot 4.8 Language Rules
1. **Strict static typing everywhere**: annotate all variables, parameters, return types, typed arrays (`Array[T]`), and typed dictionaries (`Dictionary[K, V]`). Never use `:=` on Variant returns (`Dictionary.get()`, `load().instantiate()`, `abs`/`min`/`max`/`clamp`); use explicit annotations or typed math (`absf`, `clampf`, `maxi`, `lerpf`).
2. **Godot 4.7/4.8 breaking-change traps**:
   - **4.8**: A script cannot inherit from one of its own inner classes (move shared base classes into their own `.gd` file).
   - **4.8**: `ClassDB.can_instantiate()` ignores global `class_name` script classes — discover custom resources via `ProjectSettings.get_global_class_list()`.
   - **4.8**: `Node3D` no longer calls `_enter_world()` / `_exit_world()` — handle `NOTIFICATION_ENTER_WORLD` / `NOTIFICATION_EXIT_WORLD` in `_notification()`.
   - **4.7+**: Method overrides inherit parent return types (every code path must return a value); assigning one element of a packed array property (`arr[0] = v`) no longer triggers the property setter (reassign the whole array).
3. **Coroutine safety**: After every `await`, guard `if not is_inside_tree(): return` (a freed node/signal emitter silently drops the coroutine without error); use `SceneTreeTimer` (`get_tree().create_timer()`) for delays.
4. **Tooling quirk**: Never run `rg --type gdscript` (ripgrep maps `.gd` to GAP and errors); always use `rg --glob "*.gd"`.
5. **Architecture discipline**: Composition over inheritance (max 3 levels); call down via methods, signal up via typed signals (`sig.connect(callable)` — never 3.x string form); connect in `_ready()`, never `_process()`; keep autoloads strictly to global stateless/service hubs (`EventBus`, `AudioManager`, `SaveManager`, `GameState`) with zero references to scene-specific nodes.

### 4.2 Scene, Resource, Save & `.uid` Safety
1. **Import & compile gate**: On fresh checkouts or after adding/renaming `class_name` or assets, run `godot --headless --path <proj> --import` first. Never rely on `--check-only` alone for scripts using autoloads; run `.agents/skills/godot-gdscript/assets/check_scripts_compile.gd` and `.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py`.
2. **Build-time scene builders (`godogen`)**:
   - Walk descendants setting `child.owner = root`, but **never recurse into instantiated `.tscn`/GLB nodes** (`scene_file_path != ""`) or meshes inline into 100MB+ `.tscn` files.
   - Validate `PackedScene.pack(root)` by instantiating and comparing node counts before `ResourceSaver.save()`.
   - Attach scripts (`set_script()`) *before* assigning `@export` properties; never call `look_at()`/`global_*` on out-of-tree builder nodes.
3. **Safe hand edits (`.tscn`, `.tres`, `.uid`)**: Never alter `format=`, never reuse `[ext_resource]`/`[sub_resource]` IDs, never copy `unique_id=` (4.6+), never invent `uid://` strings, and always move/commit `.uid` sidecars with their scripts/shaders.
4. **Shared `Resource` vs Save data**: `load()` caches shared references — call `duplicate(true)` or `duplicate_deep(Resource.DEEP_DUPLICATE_ALL)` before mutating per-instance state. Static data JSON lives in `snake_case` filenames (`[system]_[name].json`) and `snake_case` keys. Runtime player saves live ONLY in `user://` (never `res://`) as versioned plain JSON (never serialized objects), written atomically via `.tmp` + `.bak` rename, with `int()` coercion on loaded JSON numbers.

### 4.3 UI, Visuals, Shaders & Real-Human Audio (Godot 4.8)
1. **UI & Accessibility**:
   - Build UI from `Control` nodes under `CanvasLayer` with `canvas_items` + `expand`; use `set_anchors_and_offsets_preset()`; set `MOUSE_FILTER_IGNORE` on decorative panels; animate Container children via 4.7+ `offset_transform_enabled = true` + `offset_transform_*`.
   - Typewriter/subtitle reveals MUST use `RichTextLabel.visible_characters` with `visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING` so characters never jump mid-line.
   - **4.8 UI defaults**: Balloon auto-focus (`gui/common/auto_focus_strategy`) is on by default, and `Alt+Enter` maps natively to `ui_toggle_fullscreen` (do not duplicate handlers).
   - UI never owns game state; trap modal focus with `focus_behavior_recursive` / `mouse_behavior_recursive`; inset critical controls using `DisplayServer.get_display_safe_area()`.
2. **2.5D CanvasItem Visuals & Shaders (Canonical Lock)**:
   - Runtime stages are **100% 2.5D CanvasItem (`Node2D`/`Sprite2D`/`Area2D`)** (desktop Vulkan Mobile + Android `gl_compatibility` fallback; NO `Camera3D` / `WorldEnvironment` / 3D GLB hero desk in `game/`).
   - Shaders (`res://shaders/*.gdshader`): `shader_type canvas_item;` ONLY (`cinema_warm_grade`, `condensation_wipe`, `diegetic_warm_rim`, `rain_window_25d`, `sunbeam_dust_25d`, `warm_steam_rise`; all use `uniform bool reduced_motion = false;`); annotate color uniforms with `: source_color`; max 1 `BackBufferCopy` (`RECT`, glass only, sole `hint_screen_texture` reader is `condensation_wipe.gdshader` via `screen_tex`); force headless shader compilation via `shader.get_shader_uniform_list()` (since `load()` is lazy).
3. **Audio & Real-Voice Mixing (Canonical 9-Bus AUD-4 Layout)**:
   - Route every `AudioStreamPlayer` onto the canonical 9-bus tree (`Master` ← `Music` ← `MusicDuck`, plus `Ambience`, `SFX`, `Voice_Close`, `Voice_Diegetic`, `UI`, `MicCapture` permanently muted) — zero players left on `Master`. Forbidden aliases: `BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`. Verify with `check_audio_buses.gd`.
   - Use `AudioEffectHardLimiter` (`ceiling = -1.0 dB`) on `Master` (never deprecated `AudioEffectLimiter`).
   - Sliders map `0..1` via `gain * gain` + `AudioServer.set_bus_volume_linear()` and **mute at `0`** (preventing `-inf dB` / NaN).
   - Duck `Music`, `Ambience`, and `Voice_Diegetic` under `Voice_Close` via `AudioEffectCompressor` sidechain (`attack_us` is **microseconds** 20–2000; `release_ms` 420–650 ms), and tween `MusicDuck` (`0 → -12 dB`) only for scripted 2.5–4.0 s quiet windows so the player's `Music` slider is never overwritten.
   - Loudness target: `-18 LUFS` `Voice_Close` / `-24 LUFS` `Voice_Diegetic` OGGs; session mix `-24 LUFS (±2)` desktop / `-18 LUFS (±2)` mobile, true peak `≤ -1.0 dBTP` (verify with `ffmpeg -af ebur128=peak=true`). Note 4.7+ `AudioStreamPlayer2D/3D.area_mask` defaults to `0`.

### 4.4 Headless QA, GPU Capture & Export Verification
1. **Exit codes lie unless guarded**: `godot --headless` exits `0` even on `SCRIPT ERROR`, `push_error()`, or failed `assert()`. Every test runner MUST count failures and call `quit(1 if failed > 0 else 0)` (no bare `assert()`), wrap CLI calls in `timeout`, and grep logs for `SCRIPT ERROR|ERROR:|Parse Error:`.
2. **Deterministic GPU capture (4.8)**: Never combine `--headless` with `--write-movie` (aborts). Use `xvfb-run` + hardware Vulkan (`VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json`) or `--rendering-driver opengl3` for Compatibility stills. Set exact output resolution via `window_width_override` / `window_height_override` in `override.cfg` (not `--resolution`, which crops frames in Movie Maker on 4.8).
3. **Anti-slacking verification bar**:
   - Logic/Integration stories require real automated tests; Visual/Feel and UI stories require real rendered screenshots retained and inspected (a parse check is never visual proof).
   - Watch every regression test fail before trusting its pass; `NOT ASSESSED` is never `PASS`.
   - Verify exports via `--export-pack` + `--main-pack` smoke run (catches missing `include_filter` files and illegal `res://` writes). Note 4.8 custom Android templates moved to `res://android/build/dataLib/src/main/`.

---

## 5. Extracted Narrative & Studio Process Rules (Non-Negotiable)

1. **Canon & Voice Consistency**:
   - Maintain a single source of truth for character voice profiles, world rules, and canon levels (`Established / Provisional / Under Review`). Cross-check all scenes against established lore (`ND-CONSISTENCY`); hidden backstories must have documented true answers even if unspoken.
2. **Data-Driven Dialogue & Zero Text Bloat**:
   - Store all player-facing text in localization-ready tables keyed by stable line IDs from day one (zero hardcoded prose in GDScript/UI; named placeholders `{var}` only; leave ~30% UI box headroom).
   - Keep dialogue concise and filmic (upstream hard ceiling ≤120 chars; tighten further to contemporary cinema subtitle pacing per Narrative & QA specs — zero tutorial banners or redundant explanation walls).
   - Every spoken line must be voice-actable with natural contemporary Chinese/Cantonese rhythm and explicit emotional direction.
3. **Meaningful Branching & Reachability Proof**:
   - Put state mutations/costs on **choice transitions** (revisit-safe), never on revisitable nodes.
   - Zero fake merges: every important choice or implicit-profile signal must visibly pay off in at least one later line, stage cue, or voice line.
   - Run automated breadth-first graph reachability walks on every script change to guarantee zero dead ends and 100% reachability of every demographic branch and emotional ending.
   - Support exact-beat save/load (full variable store + beat pointer), persistent seen-line tracking across saves, and a backlog with real-voice replay.
4. **Asset Naming & Provenance Discipline**:
   - Follow `[category]_[name]_[variant]_[size].[ext]` (`env_`, `char_`, `prop_`, `ui_`, `vfx_`, `sfx_`, `vo_`, `bgm_`).
   - Never ship generated art from a prompt result alone: validate alpha (`asset_report.py --require-alpha`), contact sheets (`build_preview_sheet.py`), provenance/license manifest, and in-engine native-resolution framing.
5. **Playable-First & Clean Ownership Boundaries**:
   - Keep pre-code documentation lean and decisive (avoid manufacturing 30+ bureaucracy docs before a playable vertical slice).
   - Respect department boundaries: Narrative owns arcs/voice/ludonarrative harmony; Art owns visual identity/lighting/color script; Audio owns sonic palette/ducking/loudness; Tech owns Godot architecture/schemas/exports; QA owns shift-left testability and evidence gates (never fixes bugs silently or waives visual screenshot checks).
