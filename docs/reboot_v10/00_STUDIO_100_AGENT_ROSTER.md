# 《给明天留一份》 v10.0 Director's Cut — 100-Seat Game Studio Roster

- **Mainline Locked**: Keep `main` (`《给明天留一份》` 6-route implicit-profiling contemporary Chinese-realism narrative + 532-voice multi-age/Cantonese corpus + tactile domestic objects). **STRICT BAN** on reverting to word-cards/strikethrough puzzles or silencing real voices.
- **Three Deployed Skill Repos Enforced**:
  1. `awesome-gamedev-agent-skills` (24 skills in `.agents/skills/`)
  2. `godogen` (2 skills in `.agents/skills/`)
  3. `Claude-Code-Game-Studios` (15 skills in `.agents/skills/` + 19 studio role agents in `.claude/agents/`)
- **Core v10.0 Upgrades**:
  - **100× Content & Dialogue Depth**: 1,000+ rich literary beats across 6 routes, 10 scenes, 100+ free-roam object inspections (3 tiers each), 4 multi-turn WeChat conversation modules, and 4 tuneable late-night radio channels.
  - **Autonomous Player Interaction Space (自主交互空间)**: Free-roam room exploration inside every act (`FreeRoamDirector`), toggleable WeChat smartphone drawer (`WeChatPhonePanel`), vintage battery radio tuner (`LateNightRadioPanel`), real-time 3D `SubViewport` keepsake workbench (`Keepsake3DWorkbench`), poetic morning gesture-ribbon replay (`GestureMemoryRibbon`), and zero-clutter diegetic guidance (`DiegeticGuidanceOverlay`).
  - **Parallel Blender 4.5.18 3D Modeling**: 16 handcrafted, normalized, textured PBR `.glb` domestic keepsakes & desk props under `game/assets/models/v10/` + 4 new painted contemporary Chinese scenes (`scene_06..scene_09`).
  - **Expanded Real Voice Pack**: 120+ additional real WAVs from `assets/audio/voices/` packaged as OGG + 40+ new bespoke RTX 3070 F5-TTS lines (closing every `SUP-S4-STORY` voice reuse finding).

## Master 100-Seat Allocation (Strict Single-File Ownership, Continuous Backfill)

| Seats | Department | Agent IDs | Skill Repo Alignment | Exclusive Output Scope |
| :--- | :--- | :--- | :--- | :--- |
| **001–004** | Product & Experience (`codex/gpt-6.3-astra`) | `PM-V10-1..4` | `game-loop`, `game-ui-ux`, `ux-design` | `docs/reboot_v10/product/01..04_*.md` |
| **005–010** | 6-Route Lead Writers | `route-w-1..6` | `team-narrative`, `dialogue-systems`, `visual-novel` | `game/data/v10/routes/route_{chen,zhen,zhou,qiao,gu,self}_expanded.json` |
| **011–020** | Free-Roam World & Object Writers | `roam-w-1..10` | `team-narrative`, `dialogue-systems`, `localize` | `game/data/v10/explore/scene_0{0..9}_free_roam.json` |
| **021–028** | WeChat Chat & Radio Broadcast Writers | `comm-w-1..8` | `dialogue-systems`, `team-narrative`, `team-audio` | `game/data/v10/phone/*.json`, `game/data/v10/radio/*.json` |
| **029–044** | Parallel Blender 4.5.18 3D Modelers | `glb-m-1..8`, `GLB-M-9..16` | `asset-gen`, `godot-3d-essentials`, `create-game-assets` | `tools/v10/blender/build_*.py` → `game/assets/models/v10/*.glb` |
| **045–052** | 2D Painterly Art & Scene Expansion | `art-lead`, `art-v10-1..7` | `art-bible`, `asset-spec`, `create-game-assets`, `asset-audit` | `game/assets/scenes/scene_0{6..9}_*.png`, `game/assets/props/v10/*.png`, `game/assets/keepsakes/v10/*.png` |
| **053–062** | Real Voice, Radio Corpus, F5-TTS & Foley | `voice-audio-lead`, `audio-eng`, `aud-v10-1..8` | `team-audio`, `audio-design`, `godot-audio` | `game/assets/audio/voices/radio_and_life/*.ogg`, `game/assets/audio/voices/v10_lines/*.ogg`, `game/data/audio/v10_*.json` |
| **063–080** | Godot 4.8 Autonomous Systems & UI Eng | `godot-lead`, `story-engine`, `stage-builder`, `prop-builder`, `ui-cinema`, `ui-keepsake`, `ENG-V10-1..12` | `engine-guide`, `godot-gdscript`, `godot-nodes-scenes`, `godot-3d-essentials`, `godot-ui-control`, `godot-shaders`, `game-feel`, `camera-systems`, `input-systems`, `save-systems` | `game/scripts/v10/*.gd`, `game/scenes/main.tscn`, cherry-picked UI/shader polish |
| **081–090** | Automated QA, 3D Audit & RTX 3070 Capture | `qa-director`, `skills-architect`, `qa-v10-1..8` | `godot-gdscript-headless-testing`, `qa-plan`, `smoke-check`, `performance-optimization`, `godot-export` | `game/tests/v10/*.gd`, `tools/v10/validate_v10_world.py`, 24-frame gallery, demo video, 3-platform releases |
| **091–100** | Independent Anti-Slacking Audit & Final PM | `SUP-V10-1..8` (`auto/deepseek-v4.1-flash`), `PM-V10-FINAL-1..2` (`codex/gpt-6.3-astra`) | `consistency-check`, `gate-check`, `test-evidence-review`, `ux-review`, `playtest-report` | `docs/reboot_v10/supervision/audit_v10_*.md`, `docs/reboot_v10/product/05_PM_V10_FINAL_SIGNOFF.md` |
