# 02 · Claude-Code-Game-Studios (CCGS) Studio SOP — v9 Deployed Roster Edition

> **Prepared / Reconciled**: 2026-12-26  
> **Canonical Lock**: Bound by `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` & `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`  
> **Deployed Runtime Authority**: `/home/dianrobot/pkson/.agents/skills/` (**41 skills**, mirrored at `.claude/skills/`) and `/home/dianrobot/pkson/.claude/agents/` (**19 role agents**).  
> **Upstream Provenance (Reference-Only, Gitignored)**: `.skills_ref/Claude-Code-Game-Studios/` (full 49-agent / 75-skill upstream template is **NOT** operationally loaded in Stage 2–4; all Stage 2–4 assignments MUST reference ONLY the 19 deployed agents and 41 deployed skills below).

---

## 0. Scope, Deployed Roster & Project Root Contract

We **adopt CCGS mechanisms (ownership boundaries, evidence contracts, director lenses, run-and-observe discipline) without importing unused ceremony**.

### 0.1 Exact Deployed Role Agents (19 files in `/home/dianrobot/pkson/.claude/agents/`)

| Department | Deployed Role Agents (`.claude/agents/<name>.md`) | Consolidated Responsibilities (Absorbing Uninstalled Upstream Roles) |
| :--- | :--- | :--- |
| **Direction & Production (4)** | `creative-director`, `producer`, `game-designer`, `systems-designer` | Creative vision/pillars, scope/waves/milestones/release coordination (absorbs `release-manager`), core loops & emotional contracts, state/branch/tuning matrices (absorbs `level-designer` spatial pacing where needed). |
| **Narrative (3)** | `narrative-director`, `writer`, `world-builder` | 4-pillar story arcs, voice profiles, `ND-CONSISTENCY`, dialogue scripts, canon ledger, localization key hygiene (absorbs `localization-lead` via deployed `localize` skill). |
| **Art, Tech Art & UX (3)** | `art-director`, `technical-artist`, `ux-designer` | Art bible, 6-scene / 24-plate visual direction, 16 tactile props, 2.5D pipeline & VRAM/draw-call budgets, minimal cinema UX, WCAG AAA/AA & reduced-motion accessibility (absorbs `accessibility-specialist` via `ux-review` + `game-ui-ux`). |
| **Audio & Voice (2)** | `audio-director`, `sound-designer` | 532-voice corpus casting, 9-bus AUD-4 mix architecture, `-24/-18 LUFS` loudness, voice-keyed ducking, zero-mic parity, tactile Foley specs. |
| **Godot 4.8 Engineering (5)** | `godot-specialist`, `godot-gdscript-specialist`, `godot-shader-specialist`, `ui-programmer`, `gameplay-programmer` | Architecture & module ownership (absorbs `technical-director` / `lead-programmer` / `devops-engineer` / `performance-analyst` via deployed `engine-guide`, `godot-export`, `performance-optimization`), strict typed GDScript, 6 `canvas_item` shaders, minimal Control UI, interaction & StoryRuntime implementation. |
| **QA & Verification (2)** | `qa-lead`, `qa-tester` | Shift-left testability, automated harness (`tools/reboot_v9/qa/`), red-before-green negative tests, RTX 3070 live GPU capture audits, playtest reports, export & privacy/security verification. |

> **Hard Rule (Closing Audit R2 & R8)**: Uninstalled upstream CCGS agents (`technical-director`, `lead-programmer`, `accessibility-specialist`, `localization-lead`, `level-designer`, `economy-designer`, `engine-programmer`, `ai-programmer`, `network-programmer`, `tools-programmer`, `devops-engineer`, `performance-analyst`, `security-engineer`, `release-manager`, `community-manager`, `analytics-engineer`, `prototyper`) and uninstalled CCGS skills (`sprint-plan`, `dev-story`, `create-architecture`, `team-ui`, `team-polish`, `regression-suite`, `code-review`, `design-system`, `prototype`, etc.) are **upstream reference-only** and MUST NOT be invoked as executable commands in Stage 2–4.

### 0.2 Exact Deployed CCGS Skills (15 of 41 in `.agents/skills/` & `.claude/skills/`)

- **Product / Gates / Slice (3)**: `gate-check`, `vertical-slice`, `playtest-report`
- **Narrative & i18n (3)**: `team-narrative`, `consistency-check`, `localize`
- **Art & Assets (3)**: `art-bible`, `asset-spec`, `asset-audit`
- **Audio (1)**: `team-audio`
- **UX (2)**: `ux-design`, `ux-review`
- **QA (3)**: `qa-plan`, `smoke-check`, `test-evidence-review`

Complemented by **24 deployed `awesome-gamedev-agent-skills`** + **2 deployed `godogen` skills** = **41 deployed skills total** (see `docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md`).

### 0.3 Unified Stage Definitions (Aligned to Supervision Rubric)

| Canonical Stage | Scope | QA Spec Mapping | Exit Requirement |
| :--- | :--- | :--- | :--- |
| **Stage 1A / 1B** | Foundation contracts, reconciliation lock, clean `game/` scaffold + QA probe skeleton with baseline output | QA S1 / S2 | `01_CANONICAL_RECONCILIATION_LOCK.md` frozen; `game/` passes import/compile/bus/RTX-3070 baseline with 0 leaks; QA negative probes fail-red then pass-green; 6-dept audits logged. |
| **Stage 2** | 14-module Godot 4.8 core build, 24 scene plates, 16 props, 6 `canvas_item` shaders, 532-voice OGG pipeline, playable vertical slice | QA S3 / S4 | End-to-end vertical slice playable on RTX 3070 with live GPU captures, real voice playback, zero-mic parity, subtitle/luminance gates passing. |
| **Stage 3** | Full 5-script (`00_prologue`..`04_act4`) narrative integration, all tracks + `family_boundary_locked` + 6 exits, full audio mix & UX polish | QA S4 / S5 | 100% branch reachability + Jaccard distinctness, WCAG AAA/AA @1.0x & 1.25x+, `-24/-18 LUFS` `ebur128`, reduced-motion & tap-replaces-drag passing. |
| **Stage 4** | Hardening, profiling, Linux & Android (`arm64-v8a`, `INTERNET=false`) clean exports, release candidate | QA S6 | 60 FPS desktop & Android budgets met, `--export-pack`/`--main-pack` & standalone binary boot clean, `apksigner`/`aapt2` & `SHA256SUMS.txt` verified. |

---

## 1. Governance, Collaboration & Verdict Semantics

### 1.1 Canonical Gate Verdict Vocabulary (Closing Audit R3)

Superseding upstream CCGS's lenient `CONCERNS`-may-advance rule, ALL operational Stage 1–4 supervision and QA gates use the strict three-state verdict mapped to the Anti-Slacking Rubric binary:

| Verdict | Operational Effect | Rubric Equivalent |
| :--- | :--- | :--- |
| **`PASS`** | Every applicable hard gate passed on real, current-commit inspected evidence with 0 instant-reject patterns and 0 missing inputs. Advances stage. | `PASS` |
| **`PASS_WITH_FIXES`** | Core direction or foundation is verified real, but named blocking fixes remain. **BLOCKS stage advancement** until every listed fix is closed and re-audited. | `FAIL` (until re-audited clean) |
| **`REJECT`** | Fundamental contradiction, instant-reject pattern (`IR-01`..`IR-10`), missing required artifact/probe, stale/unverified evidence, or `NOT ASSESSED` / `UNPROVEN` gap. **BLOCKS immediately.** | `FAIL` |

**Hard rules**:
- **Zero silent `CONCERNS` skip and zero `WARN` pass**: any warning in a required verifier is a blocking failure.
- **`NOT ASSESSED` / `UNPROVEN` is never approval** and automatically prevents `PASS`.
- **Strictest verdict wins** across parallel department audits; never auto-fabricate missing artifacts to manufacture a `PASS`.

### 1.2 Story Type → Required Evidence Contract

| Story / Ticket Type | Mandatory Evidence | Location | Enforcement |
| :--- | :--- | :--- | :--- |
| **Logic** (`schema`, `domain`, `StoryRuntime`, `LedgerStore`) | Passing headless Godot 4.8 unit/integration test (`quit(1 if failed > 0 else 0)`) | `game/tests/unit/` | **BLOCKING** |
| **Integration** (multi-module flow, branching, audio+UI) | Headless integration sweep + log grep (0 `SCRIPT ERROR`/`ERROR:`) | `game/tests/integration/` | **BLOCKING** |
| **Visual / Feel** (plates, props, shaders, lighting) | Live RTX 3070 Vulkan screenshot + luminance/contrast JSON + visual inspection | `build/v9_qa/<stage>/captures/` | **BLOCKING** |
| **UI / Accessibility** (title, subtitle, pills, voice bar, pause) | Live captures at `1280×720` & `1920×1080`, `font_scale=1.0` & `1.25+`, box-accurate WCAG report | `build/v9_qa/<stage>/captures/` | **BLOCKING** |
| **Audio / Voice** (OGGs, buses, ducking, zero-mic) | `check_audio_buses.gd` + decoded PCM/LUFS/peak check + `--write-movie` `frame.wav` + `force_mic_unavailable` test | `build/v9_qa/<stage>/audio/` | **BLOCKING** |
| **Config / Data** (JSON manifests, string tables, `.tres`) | `check_godot_project.py` + JSON schema & BFS reachability validation | `build/v9_qa/<stage>/data/` | **BLOCKING** |

### 1.3 Concurrency & Ownership Discipline

1. **One owner per file/module**: enforce the 14 disjoint Godot modules (`docs/reboot_v9/tech/01_stage2_godot_module_map.md` M01–M14). Never let two parallel seats edit the same `.gd`, `.tscn`, or JSON manifest.
2. **One authoritative state source**: `StoryRuntime` owns `WarmthLedgerState`; `voice_cast_index.json` + `audio_cues.json` own audio metadata; `scene_layers.json` owns 2.5D coordinates; `01_CANONICAL_RECONCILIATION_LOCK.md` owns cross-department contracts.
3. **Return contract for every worker**: report `(1) exact paths written, (2) <=5-bullet decision summary, (3) exact verification commands & outputs, (4) any BLOCKED items`.
4. **Fail fast, zero defensive bloat**: no silent catches, no retry/clamp bandaids masking contract bugs, no legacy compatibility shims.

---

## 2. Concrete Godot 4.8 Engineering & Verification Standards

All code targets **`/home/dianrobot/pkson/game/`** on **`Godot 4.8.stable.official.6b1d9928d`** (pure GDScript):

1. **GDScript 2.0**: `untyped_declaration=2`; static types on every var/param/return/signal/`Array[T]`/`Dictionary[K, V]`; no `:=` on Variant returns; `snake_case` files matching `PascalCase` `class_name`; call down, signal up; connect signals in `_ready()`, never `_process()`; `rg --glob "*.gd"` only.
2. **Scenes & `.uid`**: Generated `.tscn` files owned exclusively by M13 builders (`engine-guide/godot-gdscript.md` owner-chain + node-count verification); if hand-editing, never alter `format=`, never reuse IDs, never copy `unique_id=` (4.6+), never invent `uid://`, always commit `.uid` sidecars.
3. **2.5D CanvasItem Shaders**: `shader_type canvas_item;` ONLY under `res://shaders/` (`cinema_warm_grade`, `condensation_wipe`, `diegetic_warm_rim`, `rain_window_25d`, `sunbeam_dust_25d`, `warm_steam_rise`, all using `reduced_motion`); `: source_color` on all colors; max 1 `BackBufferCopy` (`RECT`, glass only); must compile cleanly under both Vulkan Mobile and `gl_compatibility` (`0` warnings/errors, `0` magenta frames).
4. **Minimal Cinema UI**: `Control` under `CanvasLayer`, `canvas_items` + `expand`, 1-line subtitles default ON (`<=22` target / `<=24` @1.0x / `<=16` @1.25x+), body contrast `>=7.0:1`, UI `>=4.5:1`, choice pills `3–8` chars separate from subtitle channel, zero hardcoded strings, full mouse/keyboard/gamepad/touch support.
5. **Testing & Live Observation Commands (Run from `/home/dianrobot/pkson/`)**:
   ```bash
   # Static & headless gates (must exit 0 with 0 SCRIPT ERROR / ERROR / leaks)
   timeout 60 godot --headless --path game --import
   python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py game --json
   timeout 60 godot --headless --path game --script .agents/skills/godot-gdscript/assets/check_scripts_compile.gd
   timeout 60 godot --headless --path game --script .agents/skills/godot-audio/assets/check_audio_buses.gd
   timeout 120 godot --headless --path game --script res://tests/test_runner.gd

   # Hardware RTX 3070 Vulkan live capture (never --headless, never llvmpipe)
   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
     xvfb-run -a -s "-screen 0 1280x720x24" \
     timeout 120 godot --audio-driver Dummy --rendering-driver vulkan --path game ...
   ```
   A parse check is not a run; a headless run is never visual evidence; every regression test must be watched failing red before trusting green.

---

## 3. Exact Deployed Department-to-Skill Matrix (19 Agents × 41 Skills)

| Department | Deployed Role Agents (`.claude/agents/`) | Deployed Skills (`.agents/skills/`) | Primary Stage 2–4 Deliverables |
| :--- | :--- | :--- | :--- |
| **Direction & Product** | `creative-director`, `producer`, `game-designer`, `systems-designer` | `game-loop`, `vertical-slice`, `gate-check`, `playtest-report`, `consistency-check` | Reconciliation lock enforcement, wave scheduling, P0/P1 acceptance matrix, vertical slice & stage sign-offs |
| **Narrative & Localization** | `narrative-director`, `writer`, `world-builder` | `team-narrative`, `dialogue-systems`, `visual-novel`, `consistency-check`, `localize` | Finalized `00_prologue`..`04_act4` scripts, `story_manifest.json`, `story_zh_cn.json`, 70-row ledger, BFS reachability & anti-cringe compliance |
| **Art, 2.5D Plates & Shaders** | `art-director`, `technical-artist`, `godot-shader-specialist` | `art-bible`, `asset-spec`, `asset-audit`, `create-game-assets`, `game-visuals`, `asset-gen`, `shader-programming`, `godot-shaders`, `godot-3d-essentials`, `godot-animation`, `camera-systems` | 6 scenes / 24 plates (`scene_00`..`scene_05`), 16 tactile props, 6 `canvas_item` shaders, `scene_layers.json`, `asset_report.py` & contact sheets |
| **Voice & Audio** | `audio-director`, `sound-designer` | `team-audio`, `audio-design`, `godot-audio`, `asset-gen` (`loop_audio.py`) | 9-bus `default_bus_layout.tres`, 35 ambient beds + 14-branch OGG dialogue + direct clips, `audio_cues.json` (SHA-256), `-24/-18 LUFS` `ebur128`, zero-mic parity |
| **UX & UI Implementation** | `ux-designer`, `ui-programmer` | `ux-design`, `ux-review`, `game-ui-ux`, `godot-ui-control`, `game-feel`, `input-systems` | Minimal title screen, 1-line subtitle bar, 3–8 char choice pills, WeChat voice bar, keepsake journal, quiet pause/settings, WCAG AAA/AA & 1.25x+ verification |
| **Godot 4.8 Engineering** | `godot-specialist`, `godot-gdscript-specialist`, `gameplay-programmer` | `engine-guide`, `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources`, `save-systems`, `performance-optimization`, `godot-export` | Clean `/home/dianrobot/pkson/game/` 14-module architecture (M01–M14), 3 autoloads, M13 scene builders, atomic `LedgerStore`, Linux/Android release exports |
| **QA & Verification** | `qa-lead`, `qa-tester` | `godot-gdscript-headless-testing`, `qa-plan`, `smoke-check`, `test-evidence-review`, `gate-check`, `playtest-report` | `tools/reboot_v9/qa/` & `game/tests/` harness, G1–G5 automated gates, red-before-green negative tests, RTX 3070 live captures, export & checksum proofs |

---

## 4. Stage 2–4 Lean Wave Execution Pattern (Deployed Roles Only)

- **Stage 2 — Baseline, Assets & Vertical Slice**:
  - *Wave 2A (Serialized Foundation)*: `godot-specialist` + `godot-gdscript-specialist` land M01/M02/M04/M05/M03 core contracts in `game/`; `qa-lead` + `qa-tester` land the QA probe skeleton + red-before-green negative tests; `art-director` + `technical-artist` produce hero plates for `scene_00`..`scene_02` and core props; `audio-director` + `sound-designer` produce 9-bus layout + `audio_cues.json` (SHA-256) + vertical-slice OGGs.
  - *Wave 2B (Parallel Slice Integration)*: `gameplay-programmer`, `ui-programmer`, `godot-shader-specialist` wire M06–M13; `qa-lead` executes G1–G4 live RTX 3070 vertical-slice verification (`vertical-slice` + `smoke-check` + `test-evidence-review`).
- **Stage 3 — Full 4-Act Production & Cross-Branch Verification**:
  - Remaining scenes (`scene_03`..`scene_05`, completing 24/24 plates & 16/16 props), full 5-script JSON/string/audio integration, combinatorial BFS + headless branch sweep (all tracks, `family_boundary_locked`, 6 exits), WCAG 1.0x/1.25x+, `ebur128`, zero-mic parity, and `playtest-report`.
- **Stage 4 — Hardening, Profiling & Release Candidate**:
  - `godot-specialist` + `technical-artist` run `performance-optimization` budgets; `godot-specialist` runs `godot-export` (Linux + Android `arm64-v8a`, `INTERNET=false`); `qa-lead` runs full G1–G5 suite + `gate-check` on a clean commit SHA. Any failing check returns `REJECT` or `PASS_WITH_FIXES` — never silent advance.
