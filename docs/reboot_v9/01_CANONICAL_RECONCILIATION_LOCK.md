# 01 · Canonical Reconciliation Lock (Stage 1 → Stage 2 Single Source of Truth)

> **Status**: **BINDING CONTRACT** — Effective 2026-12-26 for all Stage 2–4 departments (Product, Narrative, Art, Audio, Godot Engineering, QA, Supervision).  
> **Scope**: Closes every cross-document contradiction flagged by the Stage 1 & Stage 2 Entry Supervision Audits (`SUP-3` Product/UX, `SUP-4` Narrative, `SUP-5` Art, `SUP-6` Audio, `SUP-7` Skills/Tech/QA, `SUP-8` Wave 1B Scripts, and **`SUP-10` Stage 2 Specs Alignment**).  
> **Precedence Rule**: Wherever ANY earlier Stage 1A/1B draft or module spec conflicts with this document, **this lock + the verified compiled code in `/home/dianrobot/pkson/game/` win unconditionally**.

---

## 0. Authority Hierarchy, Live Baseline & Deployed Skills Lock

1. **Document & Code Precedence (Highest → Lowest)**:
   1. `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` *(this lock — binding conflict resolver & unified Stage 2 ID table)*
   2. Verified compiled baseline in `/home/dianrobot/pkson/game/` (`project.godot`, `default_bus_layout.tres`, `scripts/domain/*.gd`, `shaders/*.gdshader`, `data/audio/voice_manifest.json`)
   3. `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md` *(creative & ethical charter, amended where refined below)*
   4. Wave 1B production sheets (`tech/01`, `art/04`, `art/05`, `audio/04`, `scripts/00..04`) — **superseded on any ID/path/uniform conflict resolved in §7 below**
   5. Stage 1A drafts (`product/01..04`, `ux/01`, `narrative/00..02`, `art/00..03`, `audio/00..02`, `research/01`, `tech/00`, `qa/00`) — **historical context only where conflicting**
2. **Sole Production Godot Project Root**: **`/home/dianrobot/pkson/game/`** (`res://`, `Godot 4.8.stable.official.6b1d9928d`, standard GDScript, `config_version=5`, `config/name="给明天留一份"`).
   - Repo-root `project.godot` (`scenes/desk_showcase.tscn`, `scripts/desk_showcase.gd`, `scripts/main.gd`) and `unruly_words/` are **retired legacy archives** — NEVER imported into `game/`, NEVER used as `--path`, NEVER copied for copy/shaders/code.
   - Permitted inherited artifacts into `game/` ONLY: full CJK+Cantonese font (`game/assets/fonts/lxgw_wenkai.ttf` + `OFL.txt`, 46,926 glyphs / 20,992 CJK), atomic `.tmp → rename_absolute` save pattern, normalized OGG assets converted from `assets/audio/voices/` (raw 24 kHz WAV masters stay outside `res://`), and curated non-legacy ambience/Foley OGGs.
3. **Sole Deployed Skills & Agents Authority (Closes `SUP-7` R1, R2, R8)**:
   - Skills: **`/home/dianrobot/pkson/.agents/skills/`** (**41 physical copies**, 0 symlinks; mirrored at `.claude/skills/` via relative symlinks).
   - Role Agents: **`/home/dianrobot/pkson/.claude/agents/`** (**19 YAML-validated files**).
   - `.skills_ref/` is gitignored provenance only — zero Stage 2 scripts, gates, or docs may depend on `.skills_ref/`.

---

## 1. Canonical Title, Clean-Slate Ban & Interaction Lock

*(Closes `SUP-3` F-01, F-02; `SUP-4` F1; `SUP-7` R1, R9)*

1. **Canonical Title**: **《给明天留一份》** (**Save Some for Tomorrow**).
   - Supersedes every active 《字不听话》 reference (`product/03:1`, `ux/01:28`, legacy drafts).
   - **Title Screen Lock**: Full-bleed `scene_00_title_warm_window` + clean title **《给明天留一份》** + ONLY **「进入」** / **「继续」** (when a save exists) + minimal top-right mute/subtitle toggle. Extra tagline `"有些话，慢慢说。"` (`ux/01:28`) is **REMOVED**.
2. **Permanent Zero-Tolerance Kill-List (IR-09 Enforcement)**:
   - Banned from ALL code, copy, IDs, UI, and mechanics: 《字不听话》, `WordBoard`, `三笔短笺`, `六关`, `LVL_*`, `INT_01`/`INT_02`, `N0`, 18-level scope, single-desk 4-quadrant model (`QUAD_DESK/WINDOW/KITCHEN_CORNER/SHELF`), dark walnut desk, banker's lamp, European mirror, plastic mini-fridge, white character tiles, red cursor, legacy root `scripts/desk_showcase.gd:614` copy.
   - Closed word-tile loopholes: sentence strikeout (`product/01:68`) **DELETED**; character dragging onto notes (`product/04:131`) **DELETED**; detached 3-pill core word UI (`ux/01:68-75`) **DELETED as core mechanic**.
3. **Canonical Core Interaction Grammar**:
   - **`看见 → 触碰 → 停留 → 安放`** executed directly on the **16 physical contemporary Chinese props** (`prop_tissue_pack` .. `prop_fold_seal`, see §7.2) via 9 tactile gestures (`TAP_TOUCH`, `HOLD_WARMTH`, `DRAG_WIPE`, `DRAG_MOVE`, `SLIDE_OPEN`, `ROTATE_DIAL`, `PEEL_DRAG`, `FLIP_FACE`, `STAMP_PRESS`), each with a 1-click/keyboard/gamepad accessibility equivalent.
   - **Silence & Refusal Parity**: not opening a voice note, stopping halfway, flipping the phone face-down, pausing, or refusing contact are first-class legal transitions with zero penalty SFX, zero hidden scores, and equal dignity.
   - **Choice Action Pills**: ONLY at authored response beats, max **≤ 3 pills**, **3–8 CJK chars** (`BeatChoice.MIN_CHOICE_CHARS = 3`, `MAX_CHOICE_CHARS = 8`, emergency hard ceiling `12` in `game/scripts/domain/beat_choice.gd`; Act III `"嗯"` is a single explicit 1-char scripted exception). Rendered in `ChoicePills`, **NEVER** routed through `SubtitleBar`.

---

## 2. Canonical Subtitle, Copy, Accessibility & Input Lock

*(Closes `SUP-3` F-03, F-05, F-06, F-07; `SUP-4` F2; `SUP-5` C4, C5; `SUP-6` RISK-01; `SUP-7` R4; `SUP-8` Gate 1)*

### 2.1 Single Subtitle & Text Authority Contract (IR-03 Compliance)

Supersedes all conflicting rules (`product/03:337-338` default OFF / 2 lines, `ux/01:111` 34 chars / 2-line elder fallback, `narrative/00:155` 2 lines, `art/00:225,303` 26 chars / 2 lines, `research/01:137,157` 2 lines, `qa/00:139` >36 fail). Matches live `game/scripts/domain/dialogue_beat.gd` constants verbatim:

| Parameter | Locked Canonical Rule | Live Code Constant / Gate |
| :--- | :--- | :--- |
| **Default state** | **ON** by default at boot; **1-click toggleable** (`subtitle_toggle`) | Mandatory |
| **Rendered lines** | **EXACTLY 1 rendered line** at ALL viewports and ALL text scales (`1.0x` and `>=1.25x`). **Zero 2-line fallback.** | Hard `REJECT` on wrap |
| **Length budget (1.0x)** | **Authoring target `<= 22` CJK chars**; **strict rubric gate `<= 24` CJK chars**; **absolute schema hard cap `<= 28` CJK chars** *(emergency non-wrapping exception ONLY if single-line `<= 90%` safe width; 100% of authored v9 lines target `<= 22` & pass `<= 24`)* | `DialogueBeat.MAX_SUBTITLE_CHARS = 24`, `MAX_SUBTITLE_CHARS_HARD = 28` |
| **Large-text budget (`>=1.25x`)** | **`<= 16` CJK chars** per cue (or authored short-split variant) with **zero wrap, zero clip, zero auto-shrink**, `<= 90%` safe width | `DialogueBeat.MAX_SUBTITLE_CHARS_LARGE = 16` |
| **Timing & dedup** | Duration `>= 1.0 s`; reading speed `<= 9` glyphs/sec; sync `<= 100 ms`; max **1 active authored cue**; zero identical normalized cue within **10 s**; **ZERO verbatim duplication of static on-screen text or visible lighting actions** (`SUP-8` Gate 1) | Hard `REJECT` |
| **Silent breathing ratio** | **25%–35%** of total playable duration is text-free visual/acoustic breathing silence | Hard gate |
| **Typewriter API** | `RichTextLabel.visible_characters` + `TextServer.VC_CHARS_AFTER_SHAPING` | Mandatory |
| **Tutorial banners & HUD** | **ZERO** persistent tutorial banners, task lists, or stacked HUD blocks; HUD occlusion **`<= 12%`** art target (`<= 16%` cinematic hard cap) | Hard `REJECT` |

### 2.2 Accessibility Contrast, HUD Placement & Input Matrix

1. **WCAG Contrast Floor (Box-Accurate Worst-Case Pixel Measurement)**:
   - Body / dialogue subtitles: **`>= 7.0:1`** (AAA — supersedes `4.5:1` in `ux/01` & `art/00`).
   - UI controls / auxiliary labels / choice pills: **`>= 4.5:1`**.
   - Large title text: **`>= 3.0:1`**.
   - Subtitle scrim alpha: **`>= 0.80`** on dusk/morning plates (supersedes `0.62` in `art/00:244`); readable text labels NEVER drop to `0.16–0.22` opacity (`ux/01:35,42` fixed — low opacity applies to ornament only).
2. **Closed UX Layout Decision (`ux/01:101-103`)**:
   - Minimal utility cluster (`Pause / Keepsake Journal` + `Subtitle Toggle` + `Mute`) is locked to the **top-right safe-area corner**, inset via `DisplayServer.get_display_safe_area()` on Android, always keyboard/gamepad/touch focusable.
3. **Frozen Input Matrix (`SUP-3` F-07)**:
   - Supported platforms: **Desktop (Linux / Windows: Mouse + Keyboard + Gamepad)** and **Android (Touch)** routed through unified Godot `InputMap` intent actions (`interact`, `secondary_refuse`, `voice_hold`, `subtitle_toggle`, `pause_menu`, `ui_up/down/left/right/accept/cancel`). Zero raw `KEY_*` reads in gameplay scripts; every drag/peel/rotate/hold gesture has a 1:1 non-drag equivalent.

---

## 3. Canonical Narrative Scope, 4-Pillar Spine & Safety Lock

*(Closes `SUP-3` F-04, F-08; `SUP-4` F1, F3, F4, F5, anti-cringe/stage/gender; `SUP-8` F-01, F-03, F-09)*

1. **Frozen Scope & Runtime**:
   - **Full v9.0 Run**: **12–18 minutes**, spanning **Friday 21:47 → Monday morning**.
   - **Shared-Engine P0 Showcase Slice**: **3.5–4.5 minutes** (same `StoryRuntime` / `SceneStage25D` engine).
   - Supersedes `5–8 min`, `45–75 min`, `Day 1–25`, `22 nodes`, and `18 levels`.
2. **Authoritative 5-Script / 4-Pillar Progression (Zero Collapsing of 理解爱 & 被人爱)**:
   - `00_prologue` (`00_prologue_huidao_dengxia.md`) → Quiet 90s Implicit Sensing → `scene_01_rain_commute_store`
   - `01_act1` (`01_act1_love_self.md`) → **Pillar 1: 爱自己** → `scene_02_apt_night_desk`
   - `02_act2` (`02_act2_understand_love.md`) → **Pillar 2: 理解爱** → `scene_03_hallway_outage_awning`
   - `03_act3` (`03_act3_being_loved.md`) → **Pillar 3: 被人爱** → `scene_04_dusk_doorway_kitchen`
   - `04_act4` (`04_act4_love_others_finale.md`) → **Pillar 4: 爱别人** + 22s silent montage + `WarmthLedger` + equal-dignity exits → `scene_05_morning_open_window`
3. **Canonical Track & Branch Crosswalk**:
   - `NarrativeTypes.PrimaryTrack`: `CAMPUS` (`U` / Line B) | `WORKPLACE` (`W` / Line A) | `SOLO_URBAN` (`S` / Line C) | `FAMILY_INTIMATE` (`F`, sub-routes `F_A_INTIMACY` = `T-A`, `F_B_SAFE_FAMILY` = `T-B` / `C1`, `F_C_BOUNDARY` = `T-C` / `C2`).
   - Modifiers: `intimacy_lens: bool`, `ai_fatigue_lens: bool`, **`family_boundary_locked: bool`** (irreversible setter in `game/scripts/domain/implicit_profile.gd`), 6 mirror characters (`chen_apo`, `azhen`, `zhoushu`, `qiaoqiao`, `pengge`, `xiaogu`), 6 equal-dignity exits (including `EXIT_BOUNDARY_SELF` and `EXIT_QUIET_KEEP`).
   - `game/data/story/chapters.json` + `story_schema_contract.json` own the exact countable denominator of all events, branches, beats, P-01 acceptance rows, and a 70-row classification ledger (`realized_beat` / `background_texture` / `explicitly_excluded`).
4. **Hard Safety, Anti-Cringe & Neutrality Locks**:
   - **Row 66/67 Humiliation Protection (`SUP-4` F3)**: Rows 66–67 (`扫兴与贬低 / 羞辱`) are **REMOVED from default `T-B` / `F-B`**, routed to `family_boundary_locked = true` (`C2`) by default; raw insult NEVER displayed as a normal beat. Default `F-B` covers ONLY non-abusive clumsy/economic care (Rows 59–62, 68).
   - **Irreversible `family_boundary_locked` (`SUP-8` F-01)**: Once `true`, ZERO parental reconciliation prompts, ZERO `"回家"` journal text (`04:780` banned), ZERO reference to unhandled family voice messages (`04:794` excluded), and `home_voice_f`/`home_voice_m` structurally excluded from Act III/IV warmth pools.
   - **Gender & Age Neutrality**: Supersede default `"她"` (`narrative/01`); keep player protagonist gender-neutral unless explicitly signaled; clearly represent playable perspective as contemporary adult/youth/elder-relatable with **7-band multi-age real-human NPC/ambient cast**.
   - **Anti-Cringe Purge**: Delete aphorism `"有些门，今天不推开也没关系。屋里已经够暖和了。"` (`narrative/00:122`); tag analytical notes `NON_SHIPPABLE_ANALYSIS`; zero chicken soup, zero therapy labels, zero moral scoring.

---

## 4. Canonical 6-Scene / 24-Plate Art, CanvasItem 2.5D & Luminance Lock

*(Closes `SUP-5` C1–C7, §3.2, §5, §8; `SUP-7` R6)*

1. **Frozen 6-Scene / 24-Plate Art Denominator**: Exactly 6 scenes (`scene_00_title_warm_window` .. `scene_05_morning_open_window`, §7.1), each 4 depth layers (`00_far`, `01_mid`, `02_hero`, `03_foreground` = **24 plates**; Stage 2 vertical slice boots composite plates under `game/assets/scenes/<scene_id>.png` and upgrades cleanly to 4-layer splits under `game/assets/scenes/<scene_id>/00_far..03_foreground.png`), plus **16 tactile props** (§7.2). Standalone `env_hospital_vending`, `env_market_morning`, and afternoon `env_balcony_rain` plate sets are **CUT from v9.0**.
2. **100% 2.5D CanvasItem Stage (`SceneStage25D`)**: `Node2D` / `Sprite2D` / `Area2D` ONLY — **NO `Camera3D`, NO `WorldEnvironment`, NO 3D GLB hero desk, NO Jolt physics**.
   - Renderer: Desktop `mobile` Vulkan (`game/project.godot` verified) + Android `gl_compatibility` fallback; ALL 6 shaders under `res://shaders/*.gdshader` are single-source `shader_type canvas_item;` verified zero-error on BOTH backends. Hardware RTX 3070 CI capture runs `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver vulkan --path game ...`; CPU `llvmpipe` is **FORBIDDEN**.
   - Legacy `unruly_words/shaders/{warm_steam,rain_window,light_shaft,mirror_fog,wax_seal_imprint}.gdshader` are `spatial` and **RETIRED**.
3. **Single Authoritative Luminance, Palette & Resolution Lock (Closes `SUP-5` C1–C7)**:
   - Linearized WCAG relative luminance `L = 0.2126 R_lin + 0.7152 G_lin + 0.0722 B_lin`:
     - **Night scenes (`scene_00`..`scene_03`)**: **`lum_mean >= 0.18` hard floor** *(target `0.22–0.38`)*; cool shadow area **`<= 45%`** (midtones `40–45%`, warm practical `10–15%`).
     - **Dusk / Day scenes (`scene_04`, `scene_05`)**: **`lum_mean <= 0.68` hard ceiling** *(target `0.36–0.65`)*; monotonic `lum_p50` warmth progression `scene_01 → scene_05`.
     - **Universal gates**: **`dark_pixel_ratio (L < 0.005) <= 15%`**, **`oversat_px (HSV S > 0.85 & V >= 0.25) <= 3%`**, high-sat red (`S > 0.70`) `<= 6%` area, zero contiguous central near-black (`L < 0.04`) > 30%, zero `#000000` / `#FFFFFF` fills.
     - **Shadow Swatch Floor (Closes C1)**: Every painted shadow swatch MUST satisfy **`RGB >= (32, 42, 54)` (`L >= 0.025`)** — amending `art/01` & `art/04` by replacing banned `#101E2E`, `#15242D`, `#17232B`, `#1B2A38` with `#23333D` / `#22323C` / `#263445`.
   - **Resolution, Bleed & Budgets (Closes C6–C7)**: Design space `1280×720`; master `2560×1440`; opaque static plate `1920×1080`; moving/parallax alpha plate **`2112×1188`** (5% bleed/edge, origin `(-64, -36)`). Performance budgets locked to `art/03 §7`: Desktop 60 FPS @1080p, `<= 80` scene draw calls (`<= 120` w/ UI), `<= 96` particles, `<= 160 MiB` textures; Android 60/30 FPS @720p, `<= 50` scene draw calls, `<= 48` particles, `<= 80 MiB` textures.
4. **Complete Disposition of Previously Unclassified Legacy Assets (Closes `SUP-5` §3.2)**:
   - Actual HDRIs (`belfast_sunset_puresky_1k.hdr`, `kloofendal_misty_morning_puresky_1k.hdr`, `cayley_interior_1k.hdr`): **ARCHIVE / UNUSED in 2.5D runtime**.
   - **RETIRED / EXCLUDED from `game/`**: `soul_journal.glb` (+ 3 textures), root `assets/models/{cardboard_box_01,potted_plant_02,tea_set_01}`, `unruly_words/assets/sfx/{click,page_flip,printer,scratch}.wav`, `wax_seal_imprint.gdshader`, duplicate `unruly_words/assets/textures/pbr/*`, `_raw/*`.

---

## 5. Canonical 9-Bus Audio Architecture, 532 Real-Voice Policy & Zero-Mic Lock

*(Closes `SUP-6` BLOCKER-01..03, RISK-01..04; `SUP-3` F-09; `SUP-7` R5; `SUP-8` F-02, F-03, F-09)*

1. **Frozen 9 Audio Buses (`game/default_bus_layout.tres` & `game/scripts/domain/audio_bus_names.gd` — VERIFIED 0 UNKNOWN REFS)**:
   `0: Master` (`AudioEffectHardLimiter -1.0 dB`) · `1: Music` (`→ Master`, sidechain=`Voice_Close`) · `2: MusicDuck` (`→ Music`, all music players target `MusicDuck`, scripted `2.5–4.0 s` quiet-window `-12 dB` tween) · `3: Ambience` (`→ Master`, sidechain=`Voice_Close`) · `4: SFX` (`→ Master`) · `5: Voice_Close` (`→ Master`, HPF `75 Hz`, sidechain key source) · `6: Voice_Diegetic` (`→ Master`, HPF `140 Hz` + sidechain=`Voice_Close`) · `7: UI` (`→ Master`) · `8: MicCapture` (`→ Master`, `AudioEffectCapture 0.25 s`, **`mute = true` PERMANENTLY**).
   - **Forbidden legacy aliases**: `BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`, direct send to `Master`, and stale "6-Bus" title label (`tech/01:346` → corrected to **9-Bus AUD-4**).
   - **Slider Law & Loudness**: square `0..1` (`gain * gain`), apply `set_bus_volume_linear()`, mute explicitly at `0`; `Voice_Close` OGGs `-18 LUFS`, `Voice_Diegetic` OGGs `-24 LUFS`, session mix `-24 LUFS ±2` desktop / `-18 LUFS ±2` mobile, `<= -1.0 dBTP` (`ffmpeg ebur128`).
2. **Authoritative 532 Real-Human Voice Policy (Resolves `SUP-6` BLOCKER-01..02 & RISK-02..04)**:
   - Verified corpus: 532/532 unique 24 kHz 16-bit mono WAVs (`215 Apache-2.0` + `317 CC0 1.0`; `S_hero=306`, `A_clean=133`, `B_ambient=93`) outside `res://`; runtime ships 24 kHz mono Vorbis 80 kbps OGGs under `game/assets/audio/voices/{anchors,beds,direct}/` indexed by sole runtime manifest **`res://data/audio/voice_manifest.json`** (carrying per-file SHA-256, source `voice_id`, license, and canonical `bus_name`).
   - **Three-Tier Real-Human Voice Strategy**:
     1. **35 Real-Human Ambient Beds (`Voice_Diegetic`)**: 5 verified WAVs per folder across all 7 folders (`01_child`..`07_cantonese`), low-intelligibility lived-in bed ONLY — **NEVER used as subtitled plot dialogue** (`SUP-8` F-03).
     2. **Direct Real-Human Warm Clips**: verified natural utterances from `voice_cast_index.json`, **EXCLUDING** `teen_male_007` (IR-02 aphorism banned from direct play) and raw duplicated `elderly_female_002` as direct dialogue (`SUP-6` RISK-03).
     3. **Bespoke Authored Dialogue via Zero-Shot Voice Cloning (F5-TTS / local open-weight zero-shot) STRICTLY anchored to the 14 unique locked real-human CC0/Apache-2.0 reference WAVs (`audio/04` §1.2)**: ZERO generic/robotic stock AI TTS, ZERO invented extra branch IDs (`chen_apo_yue`/`azhen_yue` banned per `SUP-8` F-09 — Cantonese elder uses locked `cantonese_auntie`/`cantonese_uncle`), ZERO cross-character ref reuse (`yue_female_003` never reused across two characters), `micro_pitch_variance = 0.0`, and `elderly_female_002.wav` trimmed to one clean non-duplicated clause (`早已知道必有相似之處。`) for `chen_apo` prompt.
3. **Zero-Mic Privacy & Exact Parity Lock (`SUP-3` F-09, `SUP-6` BLOCKER-03)**:
   - `MicCapture` analyzes RAM-only RMS/breath energy via `AudioEffectCapture` and discards frames immediately — **ZERO recording persistence, ZERO replay of player mic audio, ZERO upload**.
   - Every mic-capable beat declares a 1:1 non-mic tactile/muted equivalent (`voice_hold` / `HOLD_WARMTH` / `TAP_TOUCH` / quiet-wait) + 1:1 visual semantic cue producing identical story state, verified under `force_mic_unavailable = true`.

---

## 6. Canonical Gate Verdict, Stage Map & QA Governance Lock

*(Closes `SUP-7` B1–B3, R3, R7, R10, R11)*

1. **Canonical Gate Verdict Vocabulary (`PASS` / `PASS_WITH_FIXES` / `REJECT`)**:
   - **`PASS`**: all applicable hard gates passed on real, current-commit inspected evidence with 0 instant-reject patterns and 0 missing inputs. Advances stage.
   - **`PASS_WITH_FIXES`**: foundation verified real, named blocking fixes remain; **BLOCKS stage advancement** until fixed and re-audited.
   - **`REJECT`**: hard failure, instant-reject (`IR-01`..`IR-10`), stale/unverified claim, or `NOT ASSESSED`/`UNPROVEN`; **BLOCKS immediately**.
   - **Zero silent `CONCERNS` skip; zero `WARN` pass.**
2. **Unified Stage Mapping (`SUP-7` R10)**: `Stage 1A/1B` (= QA S1/S2 Foundation & Lock) → `Stage 2` (= QA S3/S4 Core Build & Vertical Slice) → `Stage 3` (= QA S4/S5 Full Integration & Polish) → `Stage 4` (= QA S6 Hardening & Clean Exports).
3. **Mandatory QA Regex & Clean-Path Rules (`SUP-7` R7, R11)**:
   - Escape literal brackets in QA G1.4 leak regex as `\[To be designed\]` (never unescaped `[To be designed]`).
   - Run all Godot gates exclusively with `--path /home/dianrobot/pkson/game` (zero nested `project.godot` under `game/`).

---

## 7. Unified Canonical Stage 2 ID, Path, Prop & Shader Lookup Table (Closes `SUP-10`)

> **Mandatory binding contract for `@godot-lead`, `@stage-builder`, `@prop-builder`, `@audio-eng`, `@ui-cinema`, `@ui-keepsake`, `@story-engine`, `@narrative-lead`, `@art-lead`, and `@qa-director`.** Every Stage 2 script, JSON manifest, and scene builder MUST bind strictly to the exact IDs, paths, and uniforms below.

### 7.1 Canonical Visual `scene_id` ↔ Audio Zone Crosswalk (6 Scenes = 24 Plates)

Unifies `stage_id` / `scene_id` (standardized JSON key: **`scene_id`**; `stage_id` accepted as identical string value in Godot classes) and resolves all 7 audio soundscape zones (`prologue_home` is **DELETED**; `breakfast_street` is bound as Act IV morning-street ambience layer inside `scene_05_morning_open_window`):

| Canonical `scene_id` | Narrative Slot | Runtime Visual Path (`game/`) | Mapped Audio Bed Zone(s) (`Voice_Diegetic`) | Active `Ambience` Loop |
| :--- | :--- | :--- | :--- | :--- |
| `scene_00_title_warm_window` | Title Screen | `res://assets/scenes/scene_00_title_warm_window.png` *(split: `..._window/00_far..03_foreground.png`)* | `balcony` *(low-gain distant rain bed, optional)* | `rain_night_loop.ogg` |
| `scene_01_rain_commute_store` | `00_prologue` (Bus + 24h Store) | `res://assets/scenes/scene_01_rain_commute_store.png` | `prologue_bus` *(Phase A bus)* → `convenience_store` *(Phase B store)* | `rain_night_loop.ogg` |
| `scene_02_apt_night_desk` | `01_act1` (Fri 23:47 Rental Desk) | `res://assets/scenes/scene_02_apt_night_desk.png` | `balcony` *(muffled rain/neighbor outside aluminum window)* | `rain_night_loop.ogg` + `room_warm_loop.ogg` |
| `scene_03_hallway_outage_awning` | `02_act2` (Sat Outage Hallway + A-Zhen Awning) | `res://assets/scenes/scene_03_hallway_outage_awning.png` | `hallway` *(Phase A stairwell)* → `awning` *(Phase B congee stall)* | `rain_night_loop.ogg` |
| `scene_04_dusk_doorway_kitchen` | `03_act3` (Sun Dusk Doorway + Kitchen) | `res://assets/scenes/scene_04_dusk_doorway_kitchen.png` | `hallway` *(door threshold)* → `breakfast_street` *(warm distant dusk/street kitchen bed)* | `room_warm_loop.ogg` |
| `scene_05_morning_open_window` | `04_act4` & Finale (Mon Open Window) | `res://assets/scenes/scene_05_morning_open_window.png` | `morning` *(primary)* + `breakfast_street` *(early downstairs fade-in)* | `morning_breeze_loop.ogg` |

- **2.5D Audio Panning Rule (Resolves `SUP-10` §7)**: Because `SceneStage25D` is 2.5D CanvasItem (`Node2D`), `AudioStage` plays the 35 pre-baked spatialized OGG beds via `AudioStreamPlayer` / `AudioStreamPlayer2D` on `Voice_Diegetic` (no `AudioStreamPlayer3D` / `Area3D` required; spatial LPF/early-reflection cues are already baked in the OGGs per `audio/04` §2.3).

### 7.2 Canonical 16 Interactive `prop_id` Registry & Complete 30-Anchor Crosswalk

ALL interactive prop scripts, `TactilePropAction.prop_node_id`, and `game/assets/props/<prop_id>*.png` MUST use ONLY these exact **16 canonical `prop_id`s** (display labels from `art/04` are mapped cleanly; non-interactive ambient details are explicitly tagged `ENV_DECOR`, NEVER registered as `prop_id`):

| # | Canonical `prop_id` | Primary `scene_id`(s) | Primary Gesture | Bound Shader (`res://shaders/`) | Absorbed `art/04` Display Anchor Aliases |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 01 | `prop_tissue_pack` | `scene_01_rain_commute_store` | `DRAG_WIPE` → `TAP_TOUCH` | `diegetic_warm_rim.gdshader` | *(bus wet-seat opening prop; added to `scene_01` bus left `(0.18, 0.72)`)* |
| 02 | `prop_veg_bag` | `scene_01_rain_commute_store` | `DRAG_MOVE` | `diegetic_warm_rim.gdshader` | *(replaces `Folded umbrella` slot `(0.16, 0.63)` as prologue tactile prop; umbrella becomes `ENV_DECOR`)* |
| 03 | `prop_fog_glass` | `scene_01_rain_commute_store` | `DRAG_WIPE` | `condensation_wipe.gdshader` + `rain_window_25d.gdshader` | `Fogged food-case glass` `(0.52, 0.45)` |
| 04 | `prop_riceball` | `scene_01_rain_commute_store` | `TAP_TOUCH` | `warm_steam_rise.gdshader` + `diegetic_warm_rim.gdshader` | *(placed inside warmed food-case shelf `(0.48, 0.56)`)* |
| 05 | `prop_phone` | `scene_01` / `scene_02_apt_night_desk` / `scene_03` / `scene_04` | `HOLD_WARMTH` / `FLIP_FACE` | `diegetic_warm_rim.gdshader` | `Face-down phone` (`scene_02` `(0.64, 0.63)`); persistent handheld/table voice-note carrier across Acts |
| 06 | `prop_rain_window` | `scene_00` / `scene_02_apt_night_desk` / `scene_05_morning_open_window` | `DRAG_WIPE` / `SLIDE_OPEN` | `rain_window_25d.gdshader` + `condensation_wipe.gdshader` | `Window glass` (`scene_00` `(0.47, 0.35)`), `Window handle` (`scene_02` `(0.21, 0.44)`, `scene_05` `(0.24, 0.42)`). *(Note: `scene_01` bus window is `ENV_DECOR` rain shader surface, not `prop_rain_window`.)* |
| 07 | `prop_voice_lamp` | `scene_03_hallway_outage_awning` | `TAP_TOUCH` | `diegetic_warm_rim.gdshader` | Replaces `Door-under light` `(0.30, 0.69)` as stairwell voice-lamp switch (`(0.30, 0.24)`) + door-under glow feedback |
| 08 | `prop_warm_bag` | `scene_03_hallway_outage_awning` / `scene_04_dusk_doorway_kitchen` | `HOLD_WARMTH` / `DRAG_MOVE` | `warm_steam_rise.gdshader` + `diegetic_warm_rim.gdshader` | `Insulated food bag` (`scene_04` `(0.73, 0.61)`) + `Door handle` `(0.68, 0.52)` unified as one door-handle-and-bag pickup |
| 09 | `prop_calendar_note` | `scene_00` / `scene_02_apt_night_desk` / `scene_04` / `scene_05` | `SLIDE_OPEN` | `diegetic_warm_rim.gdshader` | `Paper note` (`scene_00` `(0.66, 0.57)`), `Folded note` (`scene_02` `(0.58, 0.70)`, `scene_05` `(0.64, 0.68)`) |
| 10 | `prop_hot_cup` | `scene_01` / `scene_02` / `scene_04` / `scene_05` | `HOLD_WARMTH` | `warm_steam_rise.gdshader` + `diegetic_warm_rim.gdshader` | `Hot paper cup` (`scene_01` `(0.43, 0.62)`, state variant `paper`) & ceramic warm mug (`scene_02`/`04`/`05`, state variant `ceramic`) |
| 11 | `prop_noodle_bowl` | `scene_00` / `scene_02_apt_night_desk` / `scene_03` / `scene_04` | `HOLD_WARMTH` | `warm_steam_rise.gdshader` + `diegetic_warm_rim.gdshader` | `Noodle bowl` (`scene_00` `(0.53, 0.63)`), `Hot bowl` (`scene_02` `(0.47, 0.58)`), congee bowl/pot (`scene_03` `(0.72, 0.49)`, `scene_04` `(0.34, 0.47)`) |
| 12 | `prop_tangerine` | `scene_02_apt_night_desk` / `scene_04_dusk_doorway_kitchen` | `PEEL_DRAG` | `diegetic_warm_rim.gdshader` | `Tangerine` (`scene_04` `(0.81, 0.69)`); also placed on `scene_02` desk corner `(0.38, 0.66)` |
| 13 | `prop_radio` | `scene_02_apt_night_desk` | `ROTATE_DIAL` | `diegetic_warm_rim.gdshader` | Added on `scene_02` windowsill right `(0.31, 0.54)` |
| 14 | `prop_desk_lamp` | `scene_00` / `scene_02_apt_night_desk` | `TAP_TOUCH` | `diegetic_warm_rim.gdshader` | `Lamp switch` (`scene_00` `(0.35, 0.44)`, `scene_02` `(0.78, 0.53)`) |
| 15 | `prop_thermos` | `scene_04_dusk_doorway_kitchen` | `TAP_TOUCH` | `warm_steam_rise.gdshader` + `diegetic_warm_rim.gdshader` | `Floral thermos` (`scene_04` `(0.55, 0.52)`) |
| 16 | `prop_fold_seal` | `scene_05_morning_open_window` | `SLIDE_OPEN` + `STAMP_PRESS` | `diegetic_warm_rim.gdshader` | Anchored at `scene_05` keepsake desk `(0.56, 0.67)` (unifies `keepsake dish` + finale folding seal) |

- **Explicit `ENV_DECOR` (Ambient/Non-Core Visuals — NOT in the 16 `prop_id` registry)**: `Pothos leaf` / `Pothos new leaf`, `Red plastic stool`, `Folded umbrella`, `Awning drip point`, `Stair handrail`, `White cotton cloth`, `Photo frame`. They belong to scene plates / subtle idle ambient shaders and never emit `TactilePropAction` narrative commits.

### 7.3 Canonical 6 Compiled Shaders & Exact Uniform API (Verified on Disk in `game/shaders/`)

Resolves `SUP-10` §4–§5 **100% against the 6 already-compiled, 0-error shaders in `/home/dianrobot/pkson/game/shaders/`**. M08's draft `canvas_*` filenames (`canvas_glass_rain_condensation`, `canvas_surface_paper_fiber`, etc.) and inverted `motion_enabled` uniform are **SUPERSEDED AND RETIRED**.

| # | Exact Compiled Shader Path (`res://shaders/`) | Screen Read | Exact Uniform Names & Polarity (Verified Live) |
| :-: | :--- | :---: | :--- |
| 1 | `res://shaders/cinema_warm_grade.gdshader` | No | `vignette_strength` (`0.08`), `grain_amount` (`0.008`), `warm_lift` (`0.03`), `warm_tint` (`source_color`), `center_safe_radius` (`0.55`), `exposure` (`1.0`), **`reduced_motion`** (`bool=false`), `grade_enabled` (`bool=true`) |
| 2 | `res://shaders/condensation_wipe.gdshader` | **YES (sole `hint_screen_texture`)** | `screen_tex` (`hint_screen_texture`), `wipe_mask`, `glass_mask`, `fog_amount` (`0.82`), `fog_color` (`source_color`), `clear_lod` (`1.0`), `refraction_px` (`2.0`), `rain_amount` (`0.0`), `edge_gain` (`0.28`), `breath` (`0.03`), **`reduced_motion`** (`bool=false`) |
| 3 | `res://shaders/diegetic_warm_rim.gdshader` | No | `response_mask`, `response_amount` (`0.0`), `response_tint` (`source_color`), `rim_power` (`1.4`), `warm_fill` (`0.08`), `breath` (`0.0`), **`reduced_motion`** (`bool=false`) |
| 4 | `res://shaders/rain_window_25d.gdshader` | No | `rain_amount` (`0.72`), `fog_amount` (`0.18`), `time_scale` (`0.55`), `wind_tilt` (`0.08`), `drop_scale` (`1.0`), `highlight_gain` (`0.35`), `tint_color` (`source_color`), `glass_mask`, **`reduced_motion`** (`bool=false`) |
| 5 | `res://shaders/sunbeam_dust_25d.gdshader` | No | `beam_mask`, `beam_tint` (`source_color`), `beam_strength` (`0.16`), `dust_amount` (`0.35`), `dust_speed` (`0.08`), `modulate_amp` (`0.04`), `night_cap` (`0.18`), `light_phase` (`int 0..4`), **`reduced_motion`** (`bool=false`) |
| 6 | `res://shaders/warm_steam_rise.gdshader` | No | `steam_amount` (`0.45`), `rise_speed` (`0.32`), `curl_amp` (`0.10`), `steam_tint` (`source_color`), `noise_tex`, `octaves` (`2..3`), `soft_edge` (`0.22`), **`reduced_motion`** (`bool=false`) |

- **Polarity Lock**: EVERY shader and `SceneStage25D` / `SceneLook` controller uses **`reduced_motion: bool`** (`false` = normal motion, `true` = reduced motion). NEVER write `motion_enabled`.

### 7.4 Canonical Runtime Asset & Manifest Paths (`game/` Disk Truth — Closes `SUP-10` §6–§7)

| Domain | Canonical Runtime Path (`res://`) | Owner | Replaces / Retires |
| :--- | :--- | :--- | :--- |
| **Shaders** | `res://shaders/*.gdshader` (6 files in §7.3) | `godot-shader-specialist` | `res://shaders/v9/`, `canvas_*.gdshader` |
| **Scene Plates** | `res://assets/scenes/<scene_id>.png` *(and optional split `<scene_id>/00_far..03_foreground.png` + `scene_layers.json`)* | `@art-lead` / `@stage-builder` | Dual `data/story/stages/` vs `assets/cinema/` split |
| **Prop Textures** | `res://assets/props/<prop_id>[_<state>\|_shadow\|_rim_mask].png` | `@art-lead` / `@prop-builder` | `03_<prop>.png`, `assets/cinema/props/` |
| **Audio OGGs** | `res://assets/audio/{voices/{anchors,beds,direct},ambient,sfx}/` | `@voice-audio-lead` / `@audio-eng` | `assets/audio/foley/`, `voices/manifests/` |
| **Audio Manifest** | `res://data/audio/voice_manifest.json` *(sole runtime truth: 9 `canonical_buses`, 66 verified voices w/ `bus_name`, `scene_id`, SHA-256, `ambient_assets`, `sfx_assets`, `zero_mic_parity_contract`)* | `@voice-audio-lead` / `@audio-eng` | `voice_cast.json`, `diegetic_bed.json`, `foreground_lines.json`, `intended_bus` |
| **Story Data** | `res://data/story/{chapters.json,strings_zh.json,story_schema_contract.json,beats_*.json}` | `@narrative-lead` / `@story-engine` | `data/story/events/` + `data/story/strings/` split |
| **Domain Scripts** | `res://scripts/domain/*.gd` (14 verified global classes) | `@godot-lead` | `scripts/schema/` draft folder |
| **Autoloads** | `AppSettings` (`scripts/core/app_settings.gd`), `AudioStage` (`scripts/audio/audio_stage.gd`), `StoryRuntime` (`scripts/core/story_runtime.gd`) — **NO conflicting `class_name` on autoload scripts** | `@godot-lead` / `@story-engine` / `@audio-eng` | Legacy stubs in `scripts/autoload/` once core lands; global `EventBus` |

---

## 8. Master Contradiction Closure Ledger (`SUP-3`..`SUP-8` & `SUP-10`)

| Audit & Finding | Prior Contradiction | Binding Resolution | Owner |
| :--- | :--- | :--- | :--- |
| `SUP-3` F-01 | Old title 《字不听话》 + extra tagline | §1.1: **《给明天留一份》** clean title only | `@ui-cinema` / `@qa-director` |
| `SUP-3` F-02 | Sentence strikeout, char drag, 3-pill core UI | §1.2–1.3: All deleted; 16 physical props + 9 gestures; pills ≤3, 3–8 chars | `@prop-builder` / `@ui-cinema` |
| `SUP-3` F-03 / `SUP-4` F2 / `SUP-5` C4 / `SUP-6` RISK-01 / `SUP-7` R4 / `SUP-8` #1 | Subtitle OFF vs ON, 1 vs 2 lines, 22..36 chars, screen text dup | §2.1: **Default ON, 1-click toggle, 1 line always, ≤22 target / ≤24 @1.0x (≤28 non-wrapping cap) / ≤16 @1.25x+, 25–35% silence, zero static-text dup** | `@narrative-lead` / `@ui-cinema` / `@qa-director` |
| `SUP-3` F-04..09 | Single desk vs 5 spaces; duration; 0.20 opacity; open pause icon; 3 input matrices; mic persistence | §2.2, §3.1, §4.1, §5.3: 6 scenes / 24 plates; 12–18 min; ≥7.0:1 / ≥4.5:1; top-right pause; unified Mouse/KB/Gamepad/Touch; RAM-only mic + 1:1 parity | `@ux` / `@ui-cinema` / `@audio-eng` |
| `SUP-4` F1, F3, F4, F5 & `SUP-8` F-01..09 | v8 benchmark; Row 66/67 in T-B; `"回家"` in Act IV; bed WAVs as dialogue; invented `*_yue` refs; default `"她"` | §3.2–3.4 & §5.2: v8 retired; Row 66/67 → default `C2`; `"回家"` banned; beds `Voice_Diegetic` non-subtitled only; strictly 14 locked refs; neutral pronouns | `@narrative-lead` / `@story-engine` |
| `SUP-5` C1–C7, §3.2, §5 | 4 scene lists; `#101E2E` dark floor fail; 60/30/10 math; dual VRAM/bleed; 7 unclassified assets; spatial shaders | §4.1–4.4: 6 scenes / 24 plates, night `lum_mean>=0.18`, day `<=0.68`, `dark<=15%`, `oversat<=3%`, `RGB>=(32,42,54)`, cool `<=45%`, `2112×1188`, `art/03 §7` budgets, all 7 assets disposed, `canvas_item` only | `@art-lead` / `@stage-builder` |
| `SUP-6` BLOCKER-01..03, RISK-01..04 | TTS vs real corpus; missing SHA-256 cue map; `teen_male_007` aphorism & dup `elderly_female_002`; zero-mic probe | §5.1–5.3: 9 AUD-4 buses; 3-tier 532 real-voice policy (35 beds + clean direct + F5-TTS/zero-shot strictly from 14 unique real-human refs w/ trimmed `elderly_female_002`, excluded `teen_male_007`); SHA-256 `voice_manifest.json`; `force_mic_unavailable` probe | `@voice-audio-lead` / `@audio-eng` |
| `SUP-7` B1–B3, R1–R11 | Stale `skills/03`; uninstalled roster in `skills/02`; `.skills_ref/` refs; `CONCERNS` skip; 6 vs 9 buses; unescaped regex; `game/` missing | §0, §5.1, §6 + rewritten `skills/02`, `skills/03`, synced `skills/00`: 41 `.agents/skills/` + 19 `.claude/agents/`; `PASS`/`PASS_WITH_FIXES`/`REJECT`; 9 buses; `\[To be designed\]`; live `game/` scaffold already verified 0 errors (#34) | `@skills-architect` *(closed)* / `@godot-lead` *(closed #34)* / `@qa-director` |
| `SUP-10` §1–§7 | 4 scene vocabularies; 16 props vs 30 labels; `shaders/v9` vs `shaders/canvas_*`; `reduced_motion` vs `motion_enabled`; dual audio/stage manifest paths | §7.1–7.4: Single unified lookup table locked verbatim to compiled `game/shaders/*.gdshader` (`reduced_motion`), `game/scripts/domain/*`, `game/data/audio/voice_manifest.json`, `scene_00`..`scene_05`, and `prop_01`..`prop_16` | All Stage 2 builders |
