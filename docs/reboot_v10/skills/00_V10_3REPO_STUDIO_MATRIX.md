# 00 · 《给明天留一份》 v10.0 Director's Cut — 3-Repo Skills & 100-Seat Studio Matrix

- **Author**: `@skills-architect`
- **Roster Baseline**: `docs/reboot_v10/00_STUDIO_100_AGENT_ROSTER.md` (Seats `001–100`)
- **Engine Baseline**: `/home/dianrobot/.local/bin/godot` (`4.8.stable.official.6b1d9928d`, standard GDScript)
- **Verification Status**: **`41 / 41` skills verified on disk** (`.agents/skills/*/SKILL.md`), **`41 / 41` symlinks valid** (`.claude/skills/*`), **`19 / 19` studio role agents verified on disk** (`.claude/agents/*.md`), **`9 / 9` bundled scripts verified on disk**.

---

## 1. Deployed 3-Repo Infrastructure (Live Disk Audit)

| Source Repository | Deployed Count | Install Location | Role in v10.0 Mega Studio |
| :--- | :---: | :--- | :--- |
| **`awesome-gamedev-agent-skills`** | **24** | `/home/dianrobot/pkson/.agents/skills/` | Core Godot 4.8 GDScript, 3D (`godot-3d-essentials`), Audio (`godot-audio`, `audio-design`), Shaders, UI/UX, Input, Save, Performance, Export, Headless Testing, Narrative/VN craft |
| **`godogen`** | **2** | `/home/dianrobot/pkson/.agents/skills/` | `engine-guide` (build-time `SceneTree` builders, Movie Maker capture) + `asset-gen` (headless Blender `bpy` `.glb` pipeline, `grid_slice.py`, `loop_audio.py`) |
| **`Claude-Code-Game-Studios`** | **15** + **19** roles | `.agents/skills/` + `.claude/agents/` | Studio production pipelines (`team-narrative`, `team-audio`, `art-bible`, `asset-spec`, `asset-audit`, `ux-design`, `ux-review`, `qa-plan`, `smoke-check`, `consistency-check`, `gate-check`, `test-evidence-review`, `playtest-report`, `localize`, `vertical-slice`) + 19 specialized `.claude/agents/*.md` personas |
| **Claude/Codex Mirror** | **41** symlinks | `/home/dianrobot/pkson/.claude/skills/` | Relative symlinks (`../../.agents/skills/<name>`) resolving cleanly to all 41 physical skill directories |

---

## 2. 100-Seat Studio Allocation → 41 Skills & 19 Role Agents Matrix

Every seat in `docs/reboot_v10/00_STUDIO_100_AGENT_ROSTER.md` maps deterministically to deployed `.agents/skills/` and `.claude/agents/` files with zero unmapped seats:

| Seats | Department & Agents | Mapped `.agents/skills/` (Verified) | Mapped `.claude/agents/` Roles | Bundled Tools & Exclusive v10 Scope |
| :---: | :--- | :--- | :--- | :--- |
| **001–004** | **Product & Experience**<br>`PM-V10-1..4` | `game-loop`, `game-ui-ux`, `ux-design`, `vertical-slice` | `creative-director.md`, `producer.md`, `game-designer.md`, `ux-designer.md` | `docs/reboot_v10/product/01..04_*.md` (Autonomous interaction space, guidance, cherry-pick spec) |
| **005–010** | **6-Route Lead Writers**<br>`route-w-1..6` | `team-narrative`, `dialogue-systems`, `visual-novel` | `narrative-director.md`, `writer.md` | `game/data/v10/routes/route_{chen,zhen,zhou,qiao,gu,self}_expanded.json` (65–80 beats each, `<=22` char subs, `family_boundary_safe` parity) |
| **011–020** | **Free-Roam World & Object Writers**<br>`roam-w-1..10` | `team-narrative`, `dialogue-systems`, `localize` | `world-builder.md`, `writer.md` | `game/data/v10/explore/scene_0{0..9}_free_roam.json` (10 scenes, 100+ 3-tier domestic inspections) |
| **021–028** | **WeChat Chat & Radio Writers**<br>`comm-w-1..8` | `dialogue-systems`, `team-narrative`, `team-audio`, `localize` | `writer.md`, `narrative-director.md`, `audio-director.md` | `game/data/v10/phone/*.json`, `game/data/v10/radio/*.json` (WeChat threads, Moments, 5 FM channels, ambient micro-events) |
| **029–044** | **Parallel Blender 4.5.18 3D Modelers**<br>`glb-m-1..8`, `GLB-M-9..16` | `asset-gen`, `godot-3d-essentials`, `create-game-assets` | `technical-artist.md`, `art-director.md` | `tools/v10/blender/build_*.py` → `game/assets/models/v10/*.glb` (`check_3d_scene.gd`, normalized `+Y` up PBR `.glb`) |
| **045–052** | **2D Painterly Art & Scene Expansion**<br>`art-lead`, `art-v10-1..7` | `art-bible`, `asset-spec`, `create-game-assets`, `asset-audit`, `game-visuals`, `asset-gen` | `art-director.md`, `technical-artist.md` | `asset_report.py`, `build_preview_sheet.py`, `grid_slice.py` → `scene_0{6..9}_*.png`, `props/v10/*.png`, `keepsakes/v10/*.png`, `assets/ui/v10/*.png` |
| **053–062** | **Real Voice, Radio, F5-TTS & Foley**<br>`voice-audio-lead`, `audio-eng`, `aud-v10-1..8` | `team-audio`, `audio-design`, `godot-audio`, `asset-gen` | `audio-director.md`, `sound-designer.md` | `check_audio_buses.gd`, `loop_audio.py` → `voices/radio_and_life/*.ogg`, `voices/v10_lines/*.ogg`, `data/audio/v10_*.json`, `v10_audio_bridge.gd` |
| **063–080** | **Godot 4.8 Autonomous Systems & UI Eng**<br>`godot-lead`, `story-engine`, `stage-builder`, `prop-builder`, `ui-cinema`, `ui-keepsake`, `ENG-V10-1..12` | `engine-guide`, `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources`, `godot-3d-essentials`, `godot-animation`, `godot-ui-control`, `godot-shaders`, `shader-programming`, `game-feel`, `camera-systems`, `input-systems`, `save-systems` | `godot-specialist.md`, `godot-gdscript-specialist.md`, `godot-shader-specialist.md`, `gameplay-programmer.md`, `systems-designer.md`, `ui-programmer.md` | `check_godot_project.py`, `check_scripts_compile.gd`, `check_3d_scene.gd`, `test_animation_states.gd` → `game/scripts/v10/*.gd`, `game/scenes/main.tscn` |
| **081–090** | **Automated QA, 3D Audit & RTX 3070 Capture**<br>`qa-director`, `skills-architect`, `qa-v10-1..8` | `godot-gdscript-headless-testing`, `qa-plan`, `smoke-check`, `performance-optimization`, `godot-export` | `qa-lead.md`, `qa-tester.md` | `tools/v10/run_v10_master_gates.sh`, `game/tests/v10/*.gd`, `validate_v10_world.py`, 24-frame gallery, demo video, 3-platform exports |
| **091–100** | **Independent Anti-Slacking Audit & Final PM**<br>`SUP-V10-1..8`, `PM-V10-FINAL-1..2` | `consistency-check`, `gate-check`, `test-evidence-review`, `ux-review`, `playtest-report` | `producer.md`, `qa-lead.md`, `ux-designer.md`, `creative-director.md` | `docs/reboot_v10/supervision/audit_v10_*.md`, `docs/reboot_v10/product/05_PM_V10_FINAL_SIGNOFF.md` |

---

## 3. Complete Coverage Check (All 41 Skills & All 19 Studio Agents)

### A. All 41 Deployed Skills (`.agents/skills/<name>/SKILL.md`)
- **`godogen` (2/2)**: `asset-gen`, `engine-guide`
- **`awesome-gamedev-agent-skills` (24/24)**: `audio-design`, `camera-systems`, `create-game-assets`, `dialogue-systems`, `game-feel`, `game-loop`, `game-ui-ux`, `game-visuals`, `godot-3d-essentials`, `godot-animation`, `godot-audio`, `godot-export`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-nodes-scenes`, `godot-resources`, `godot-shaders`, `godot-signals-groups`, `godot-ui-control`, `input-systems`, `performance-optimization`, `save-systems`, `shader-programming`, `visual-novel`
- **`Claude-Code-Game-Studios` (15/15)**: `art-bible`, `asset-audit`, `asset-spec`, `consistency-check`, `gate-check`, `localize`, `playtest-report`, `qa-plan`, `smoke-check`, `team-audio`, `team-narrative`, `test-evidence-review`, `ux-design`, `ux-review`, `vertical-slice`

### B. All 19 Deployed Studio Role Agents (`.claude/agents/<role>.md`)
- **Direction & Design (4)**: `creative-director.md`, `producer.md`, `game-designer.md`, `systems-designer.md`
- **Narrative (3)**: `narrative-director.md`, `writer.md`, `world-builder.md`
- **Art, Audio & UX (6)**: `art-director.md`, `technical-artist.md`, `ux-designer.md`, `audio-director.md`, `sound-designer.md`, `ui-programmer.md`
- **Engineering & QA (6)**: `godot-specialist.md`, `godot-gdscript-specialist.md`, `godot-shader-specialist.md`, `gameplay-programmer.md`, `qa-lead.md`, `qa-tester.md`

### C. Bundled Executable Verification Scripts (All 9 Verified Present)
1. `.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py`
2. `.agents/skills/godot-gdscript/assets/check_scripts_compile.gd`
3. `.agents/skills/godot-audio/assets/check_audio_buses.gd`
4. `.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd` *(invoked in v10 for `SubViewport` / 3D workbench `.glb` scenes)*
5. `.agents/skills/godot-animation/assets/test_animation_states.gd`
6. `.agents/skills/create-game-assets/scripts/asset_report.py`
7. `.agents/skills/create-game-assets/scripts/build_preview_sheet.py`
8. `.agents/skills/asset-gen/scripts/loop_audio.py`
9. `.agents/skills/asset-gen/scripts/grid_slice.py`
