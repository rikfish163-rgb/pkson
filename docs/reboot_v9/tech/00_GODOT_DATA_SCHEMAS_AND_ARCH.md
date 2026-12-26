# Godot 4.8 Clean-Slate Architecture & Core Data Schemas (`reboot_v9`)

> **Status**: Foundational Tech Specification (Stage 1)  
> **Owner**: `godot-lead`  
> **Engine Pin (Empirical)**: `Godot Engine v4.8.stable.official.6b1d9928d` (`/home/dianrobot/.local/bin/godot`), `config_version=5`, `4.8.stable` export templates installed for Linux, Windows Desktop, and Android.  
> **Schema Verification (Empirical)**: All 10 GDScript schema classes in §2 were compiled and smoke-tested under `godot 4.8.stable` with `untyped_declaration=2` and `unsafe_*=1` (`0` parse/type warnings, `WarmthLedgerState` JSON round-trip & hard-delete prop rollback passed).  
> **Design Philosophy**: Foundational Thinking (core data shapes first, deep simple modules, zero defensive bloat, **zero word-tile baggage** from `unruly_words/`).

---

## 1. Empirical Toolchain Audit & Clean-Slate Project Topology

### 1.1 Verified Local Environment (Measured on 2026-12-26)

| Check | Measured Result | Architectural Impact |
|---|---|---|
| Godot Binary | `4.8.stable.official.6b1d9928d` (`config_version=5`) | GDScript 2.0 static typing, typed `Dictionary[K, V]`, `Resource.duplicate_deep()`, `AudioStreamWAV.load_from_file()`, `AudioStreamOggVorbis.load_from_file()`, `AudioStreamMicrophone`, `AudioEffectCapture`, `AreaLight3D`, Jolt 3D physics default all **empirically verified `true`** via headless probe. |
| Export Templates | `~/.local/share/godot/export_templates/4.8.stable/` present | Verified binaries for `linux_release.x86_64`, `windows_release_x86_64.exe`, `android_debug.apk`, `android_release.apk`. |
| Real Voice Corpus | `assets/audio/voices/manifest.json` — **532 real human WAVs** (123.57 MB, 24 kHz 16-bit mono PCM, -18.5 dBFS RMS, 7 tiers: child → elderly + Cantonese, CC0/Apache-2.0) | Must transcode curated cast selections to OGG Vorbis (64–96 kbps) inside the new Godot project so Android APK stays lean (~10–18 MB audio vs 124 MB raw WAV). |
| Bundled CJK Font | `unruly_words/assets/fonts/PaperDesk.ttf` (1.89 MB, **LXGW WenKai / 霞鹜文楷**, SIL OFL 1.1) | Warm, literary, commercial-safe Chinese font already proven with `allow_system_fallback=false` (zero Android tofu glyphs). Reuse cleanly under a neutral name `lxgw_wenkai.ttf`. |
| Existing Godot Roots | Root `/home/dianrobot/pkson/project.godot` (early 3D desk proto) and `/home/dianrobot/pkson/unruly_words/project.godot` (legacy v8 word-tile game) | Neither should be mutated for `reboot_v9`. |

### 1.2 Project Location Decision: Dedicated `game/` Project Folder

Create a **brand-new Godot 4.8 project at `/home/dianrobot/pkson/game/`** (leaving `unruly_words/` untouched as read-only archive and keeping repo-root `docs/`, `tools/`, `build/`, `.skills_ref/`, and raw 124 MB WAV masters outside `res://`):

```text
/home/dianrobot/pkson/game/
├── project.godot                   # Clean Godot 4.8 config (config_version=5)
├── export_presets.cfg              # Linux x86_64, Windows x86_64, Android arm64 + emulator x86_64
├── default_bus_layout.tres         # 8-bus warm cinema mix + muted MicCapture bus
├── assets/                         # ONLY runtime-loaded assets (zero raw drafts / .blend / .gdignore)
│   ├── audio/
│   │   ├── voices/                 # Curated OGG Vorbis real voices + voice_cast_index.json
│   │   ├── ambience/               # Looping rain, street, kitchen, dawn beds (OGG)
│   │   ├── foley/                  # Grounded everyday tactile SFX (ceramic, kettle, cloth, rain-glass)
│   │   └── music/                  # Subtle warm acoustic stems (felt piano, guitar, cello)
│   ├── fonts/
│   │   ├── lxgw_wenkai.ttf         # Primary narrative/dialogue/ledger font (SIL OFL 1.1)
│   │   └── OFL.txt                 # License bundled in export
│   ├── stages/                     # 2.5D painterly-realist layers & hero GLB props
│   └── shaders/                    # Rain-glass, steam, warm-lamp bloom, soft paper vignette
├── data/                           # Authored .tres Resource files (SceneEventDef, StoryManifest)
│   ├── events/
│   └── story_manifest.tres
├── scenes/
│   ├── main.tscn                   # Thin boot shell: StageHost + CinemaHUD + SceneLocal Services
│   ├── stages/                     # Modular 2.5D/3D Chinese-realism stage scenes (.tscn)
│   └── ui/                         # Cinema subtitle bar, quiet choice cluster, tactile ring, ledger book
├── scripts/
│   ├── schema/                     # Pure typed Resource data shapes (§2)
│   ├── domain/                     # Pure RefCounted engines (0 SceneTree deps; headless testable)
│   ├── autoload/                   # Exactly 3 lean autoloads (§3)
│   ├── stage/                      # StageController, CameraRig, InteractableProp, AtmosphereController
│   ├── audio/                      # VoiceCastResolver, MicInputMonitor, MicFrameSource
│   └── ui/                         # CinemaHUD, QuietChoiceView, WarmthLedgerView
├── tools/                          # Build-time SceneTree scene builders & parse_check.gd (excluded from export)
└── tests/                          # Deterministic headless unit/branch/audio/contract suites (excluded from export)
```

**Why `game/` beats reusing root or `unruly_words/`:**
- Godot's importer scans everything under `res://`. Placing `project.godot` in `game/` guarantees `.skills_ref/`, raw 124 MB WAVs, Blender sources, and `unruly_words/` never pollute `.godot/` caches or exports.
- Guarantees zero accidental `preload()` or autoload leakage from word-tile code.

### 1.3 Reuse vs. Clean Rebuild Audit (`unruly_words/` → `game/`)

| Legacy Component | Verdict | Rationale |
|---|---|---|
| `assets/fonts/PaperDesk.ttf` + `OFL.txt` | **REUSE (rename to `lxgw_wenkai.ttf`)** | Ideal warm Chinese-realism editorial typography; SIL OFL 1.1; `allow_system_fallback=false` already proven. |
| `export_presets.cfg` structure (Linux / Windows / Android arm64 + x86_64) | **REUSE PATTERN, REWRITE CLEAN** | Preserve verified `embed_pck=true`, `arm64-v8a`, `permissions/internet=false`; update package ID (`com.pkson.warmstory`), `include_filter`/`exclude_filter`, and add optional `permissions/record_audio=true` for opt-in mic. |
| `StateLedgerDomain` atomic `.tmp → rename_absolute` + corrupt quarantine | **REUSE PATTERN ONLY** | Excellent crash-safe persistence and `FORBIDDEN_KEYS` privacy invariant (`hesitation_ms` never saved). Completely replace v8 word-tile JSON schema with `WarmthLedgerState`. |
| `LifecycleGuard` & `RenderTierManager` | **REUSE SLIMMED (~50 LOC each)** | Clean deterministic quit flush (kill tweens/timers, flush saves) and `LOW`/`MID`/`HIGH` particle/MSAA budgets. Drop `SubViewport` tile-baking management. |
| `default_bus_layout.tres` & `AudioDirector` | **REBUILD CLEAN** | Old `Voice` bus slapped a 300–3400 Hz telephone bandpass on *every* voice and only played 1 radio weather clip. Rebuild around natural multi-age real voices (`VoiceClose`/`VoiceRoom`/`VoiceStreet`), consistent casting, and muted `MicCapture`. |
| `EventBus` (14 flat signals + 3 bridges) | **RETIRE** | Over-engineered bridge duplication. Replace with direct typed signals on the 3 autoloads + local parent-child signals. |
| `app_root_v8.gd` (70 KB), `input_router.gd` (523 LOC word-slash FSM), `soul_ledger.gd` (legacy `SoulJournal`), `token_algebra.gd`, `tile_texture_baker.gd` | **100% RETIRE** | Deeply coupled to word-tile slashing, marquee, dragging, and `struck_text`/`kept_text`. Zero lines carried forward. |

---

## 2. Core Typed GDScript Data Schemas (Foundational Layer)

All 6 core schemas live in `res://scripts/schema/` as strictly typed Godot 4.8 `Resource` subclasses (one `class_name` per file, zero Node dependencies, safe `_init()` defaults, explicit `duplicate_deep()` when instancing runtime state from authored `.tres` assets).

### Shared Enums (`res://scripts/schema/narrative_types.gd`)

```gdscript
class_name NarrativeTypes
extends RefCounted

## The 4-pillar emotional progression of the reboot.
enum EmotionalPillar {
	SELF_LOVE = 0,        # 爱自己
	UNDERSTAND_LOVE = 1,  # 理解爱
	BEING_LOVED = 2,      # 被人爱
	LOVE_OTHERS = 3,      # 爱别人
}

## Implicit primary narrative track sensed from opening S1-S3 micro-events (zero forms).
## Aligned with narrative/00_EMOTIONAL_ARCHITECTURE.md §7.1 (Tracks U / W / S / F).
enum PrimaryTrack {
	UNSET = 0,
	CAMPUS = 1,          # Track U: 大学生 / 校园轻社交与成长
	WORKPLACE = 2,       # Track W: 职场青年 / 效率反噬与身体停机
	SOLO_URBAN = 3,      # Track S: 独居人群 / 城市孤岛与活人回响
	FAMILY_INTIMATE = 4, # Track F: 亲密与代际（F-A / F-B / F-C 由透镜与边界锁分流）
}

## Quiet coping / self-erasure pattern sensed organically during Act I.
enum SelfErasurePattern {
	UNSET = 0,
	OVER_FUNCTIONING = 1, # 过度承担 / 嘴硬扛着
	SHUTDOWN = 2,         # 低电量退缩 / 停机
	SILENCE_ACHE = 3,     # 咽回委屈 / 沉默失语
}

## Shared-engine run mode (100% identical graph & stage scenes; zero fake demo forks).
enum RunMode {
	FULL_RUN = 0,        # 12–18 min 完整四支柱流程
	SHOWCASE_SLICE = 1,  # 3.5–4.5 min 同源精粹路演流
}

## Regional vocal affinity for casting real human voices naturally.
enum DialectAffinity {
	MANDARIN = 0,         # 标准普通话 / 北方自然口音
	SOUTHERN_SOFT = 1,    # 南方柔和普通话 / 闽台江浙语感
	CANTONESE = 2,        # 粤语 / 广府生活声景
}

## Grounded contemporary Chinese-realism lighting palettes (warmth progression).
enum LightingMood {
	RAIN_NIGHT = 0,       # 冷雨蓝灰 + 远处暖窗点光
	CONVENIENCE_NEON = 1, # 深夜便利店荧光暖白 + 玻璃雨反光
	WARM_LAMP = 2,        # 室内台灯 2700K 琥珀暖光
	STEAM_DUSK = 3,       # 傍晚厨房油烟机暖黄 + 夕照余晖
	MORNING_SUN = 4,      # 晴朗晨光斜照 + 窗台绿意
}

## Delivery style for a single dialogue beat.
enum DeliveryMode {
	SPOKEN_VOICE = 0,     # 主对话：真实人声 + 极简克制字幕
	AMBIENT_OVERHEARD = 1,# 环境旁听：街巷/电台/邻家真声，仅低干扰浮现
	QUIET_THOUGHT = 2,    # 轻声内心独白：低音量近麦或留白文字
	PROP_NOTE = 3,        # 物件便签/短信/小票上的真实生活短句
}

## Everyday physical gesture kinds (ZERO word-tile verbs).
enum GestureKind {
	TAP_TOUCH = 0,        # 轻触（开关台灯、接过热茶、翻开便签）
	HOLD_WARMTH = 1,      # 长按停留（捧住热碗、陪坐片刻、深呼吸）
	DRAG_WIPE = 2,        # 轻擦/轻推（擦散雨窗雾气、推开半掩门帘）
	SLIDE_OPEN = 3,       # 掀开/拉开（揭开沸腾锅盖、拉开晨光窗帘）
	VOICE_OR_HOLD = 4,    # 轻声开口/吹气/哼唱 —— 与长按 100% 平权等效
}
```

---

### 2.1 `ImplicitProfile` (`res://scripts/schema/implicit_profile.gd`)

Replaces all opening questionnaires with quiet, reversible organic sensing. Stores **only** narrative branch weights and explicit ethical boundaries — **never** hesitation timers, retry counts, or clinical labels.

```gdscript
class_name ImplicitProfile
extends Resource

@export var primary_track: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var dialect_affinity: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN
@export var self_erasure_pattern: NarrativeTypes.SelfErasurePattern = NarrativeTypes.SelfErasurePattern.UNSET

## Cross-cutting emotional lenses from S1-S3 and Act I choices (aligned with 00_EMOTIONAL_ARCHITECTURE.md).
@export var lens_intimacy: bool = false
@export var lens_ai_fatigue: bool = false
@export var low_social_battery: bool = false

## Irreversible ethical safety lock: once true, StoryGraphEngine hard-blocks all forced
## family reconciliation / guilt events and opens EXIT_BOUNDARY_SELF as an equal primary exit.
@export var family_boundary_locked: bool = false

## Soft resonance weights per EmotionalPillar (int enum -> float in [0.0, 1.0]).
## Used purely to select resonant scenes/variants; NEVER rendered as a score bar.
@export var pillar_resonance: Dictionary[int, float] = {
	NarrativeTypes.EmotionalPillar.SELF_LOVE: 0.0,
	NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE: 0.0,
	NarrativeTypes.EmotionalPillar.BEING_LOVED: 0.0,
	NarrativeTypes.EmotionalPillar.LOVE_OTHERS: 0.0,
}

## Soft evidence weights per PrimaryTrack (int enum -> float) from S1-S3 + Act I soft drift.
@export var track_weights: Dictionary[int, float] = {}

## Qualitative story flags set by choices or tactile prop actions (e.g. &"ate_warm_noodles").
@export var active_flags: Array[StringName] = []

## Hard ethical boundaries (e.g. &"family_boundary_locked", &"keep_quiet_space").
@export var safety_boundaries: Array[StringName] = []

## Deterministic run seed used to lock voice actor casting for the playthrough.
@export var cast_seed: int = 104729


func apply_pillar_delta(pillar: NarrativeTypes.EmotionalPillar, delta: float) -> void:
	var cur: float = float(pillar_resonance.get(int(pillar), 0.0))
	pillar_resonance[int(pillar)] = clampf(cur + delta, 0.0, 1.0)


func add_track_weight(track: NarrativeTypes.PrimaryTrack, weight: float) -> void:
	if track == NarrativeTypes.PrimaryTrack.UNSET:
		return
	var key: int = int(track)
	track_weights[key] = clampf(float(track_weights.get(key, 0.0)) + weight, 0.0, 10.0)
	_recompute_primary_track()


func lock_family_boundary() -> void:
	family_boundary_locked = true
	set_boundary(&"family_boundary_locked")


func set_flag(flag: StringName) -> void:
	if flag != &"" and not active_flags.has(flag):
		active_flags.append(flag)


func set_boundary(boundary: StringName) -> void:
	if boundary != &"" and not safety_boundaries.has(boundary):
		safety_boundaries.append(boundary)
	if boundary == &"family_boundary_locked":
		family_boundary_locked = true


func has_flag(flag: StringName) -> bool:
	return active_flags.has(flag)


func has_boundary(boundary: StringName) -> bool:
	return safety_boundaries.has(boundary)


func _recompute_primary_track() -> void:
	var best_track: NarrativeTypes.PrimaryTrack = primary_track
	var best_score: float = -1.0
	for k: int in track_weights.keys():
		var score: float = float(track_weights[k])
		if score > best_score:
			best_score = score
			best_track = k as NarrativeTypes.PrimaryTrack
	if best_score > 0.0:
		primary_track = best_track


func to_dict() -> Dictionary[String, Variant]:
	var flags_out: Array[String] = []
	for f: StringName in active_flags:
		flags_out.append(String(f))
	var bounds_out: Array[String] = []
	for b: StringName in safety_boundaries:
		bounds_out.append(String(b))
	return {
		"primary_track": int(primary_track),
		"dialect_affinity": int(dialect_affinity),
		"self_erasure_pattern": int(self_erasure_pattern),
		"lens_intimacy": lens_intimacy,
		"lens_ai_fatigue": lens_ai_fatigue,
		"low_social_battery": low_social_battery,
		"family_boundary_locked": family_boundary_locked,
		"pillar_resonance": pillar_resonance.duplicate(),
		"track_weights": track_weights.duplicate(),
		"active_flags": flags_out,
		"safety_boundaries": bounds_out,
		"cast_seed": cast_seed,
	}


static func from_dict(data: Dictionary) -> ImplicitProfile:
	var p := ImplicitProfile.new()
	p.primary_track = int(data.get("primary_track", 0)) as NarrativeTypes.PrimaryTrack
	p.dialect_affinity = int(data.get("dialect_affinity", 0)) as NarrativeTypes.DialectAffinity
	p.self_erasure_pattern = int(data.get("self_erasure_pattern", 0)) as NarrativeTypes.SelfErasurePattern
	p.lens_intimacy = bool(data.get("lens_intimacy", false))
	p.lens_ai_fatigue = bool(data.get("lens_ai_fatigue", false))
	p.low_social_battery = bool(data.get("low_social_battery", false))
	p.family_boundary_locked = bool(data.get("family_boundary_locked", false))
	p.cast_seed = int(data.get("cast_seed", 104729))
	var pr: Variant = data.get("pillar_resonance", {})
	if pr is Dictionary:
		for k: Variant in (pr as Dictionary).keys():
			p.pillar_resonance[int(k)] = clampf(float((pr as Dictionary)[k]), 0.0, 1.0)
	var tw: Variant = data.get("track_weights", {})
	if tw is Dictionary:
		for k: Variant in (tw as Dictionary).keys():
			p.track_weights[int(k)] = clampf(float((tw as Dictionary)[k]), 0.0, 10.0)
	var af: Variant = data.get("active_flags", [])
	if af is Array:
		for f: Variant in af:
			p.set_flag(StringName(String(f)))
	var sb: Variant = data.get("safety_boundaries", [])
	if sb is Array:
		for b: Variant in sb:
			p.set_boundary(StringName(String(b)))
	if p.family_boundary_locked:
		p.set_boundary(&"family_boundary_locked")
	return p
```

---

### 2.2 `VoiceCue` (`res://scripts/schema/voice_cue.gd`)

Binds a narrative beat to the verified real human voice pool (`voice_cast_index.json`) with realistic spatial acoustics instead of telephone-bandpass compression.

```gdscript
class_name VoiceCue
extends Resource

@export var cue_id: StringName = &""

## Logical casting pool from docs/reboot_v9/audio/voice_cast_index.json
## e.g. &"tired_young_worker", &"warm_elder", &"cantonese_elder", &"gentle_peer", &"child", &"street_radio"
@export var role_pool: StringName = &""

## Optional explicit res:// path to an imported real voice OGG/WAV.
## When empty, VoiceCastResolver resolves deterministically from (role_pool, dialect_affinity, cast_seed).
@export var stream_path: String = ""

## Stable speaker key within a run (e.g. &"auntie_noodle", &"self_past") so one person keeps one human voice.
@export var character_voice_key: StringName = &""

## Acoustic placement bus: &"VoiceClose" (intimate), &"VoiceRoom" (indoors), &"VoiceStreet" (ambient/distant).
@export var bus_name: StringName = &"VoiceRoom"

@export_range(-24.0, 6.0, 0.5) var volume_db: float = -2.0
## Strictly narrow human-natural pitch range to avoid uncanny chipmunk/robot artifacts.
@export_range(0.97, 1.03, 0.01) var pitch_scale: float = 1.0
@export_range(-18.0, 0.0, 0.5) var duck_bgm_db: float = -7.0
@export_range(-18.0, 0.0, 0.5) var duck_ambience_db: float = -4.0

## Accessibility cue ONLY for non-speech / off-screen ambient voice context (leave empty when subtitle already carries line).
@export var accessibility_caption: String = ""
```

---

### 2.3 `DialogueBeat` & `BeatChoice` (`res://scripts/schema/dialogue_beat.gd` & `beat_choice.gd`)

Models a single cinematic beat. Structurally enforces anti-subtitle-bloat (`MAX_SUBTITLE_CHARS = 28`) and supports equal-dignity quiet replies, silence, and optional voice-or-tap moments.

```gdscript
# res://scripts/schema/beat_choice.gd
class_name BeatChoice
extends Resource

const MAX_CHOICE_CHARS: int = 12

@export var choice_id: StringName = &""
## Concise natural Chinese reply or quiet action (contract: <= 12 CJK chars).
@export var label_text: String = ""
## True for silence / stepping back / leaving space — always equal dignity, zero penalty.
@export var is_quiet_option: bool = false

## Optional soft profile updates (no questionnaires, no fail states).
@export var track_nudge: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var track_weight: float = 0.0
@export var dialect_nudge: int = -1 # -1 = unchanged, else NarrativeTypes.DialectAffinity
@export var erasure_pattern_nudge: NarrativeTypes.SelfErasurePattern = NarrativeTypes.SelfErasurePattern.UNSET
@export var sets_lens_intimacy: bool = false
@export var sets_lens_ai_fatigue: bool = false
@export var sets_low_social_battery: bool = false
@export var locks_family_boundary: bool = false
@export var pillar_deltas: Dictionary[int, float] = {}
@export var sets_flags: Array[StringName] = []
@export var sets_boundaries: Array[StringName] = []

## Optional jump inside the same SceneEventDef (empty = continue sequentially).
@export var jump_to_beat_id: StringName = &""
```

```gdscript
# res://scripts/schema/dialogue_beat.gd
class_name DialogueBeat
extends Resource

const MAX_SUBTITLE_CHARS: int = 28

@export var beat_id: StringName = &""
@export var delivery_mode: NarrativeTypes.DeliveryMode = NarrativeTypes.DeliveryMode.SPOKEN_VOICE

## Leave empty for clean filmic subtitles when speaker is visually obvious.
@export var speaker_display: String = ""
## Concise single-breath line (validated <= MAX_SUBTITLE_CHARS in headless QA).
@export var line_text: String = ""

@export var voice_cue: VoiceCue = null
## Cinema pacing holds: pre_hold_sec = establish/breathe silence, post_hold_sec = aftertaste hold.
@export var pre_hold_sec: float = 0.35
@export var post_hold_sec: float = 0.85

## Optional camera cue or subtle stage pose cue triggered when this beat starts.
@export var camera_cue_id: StringName = &""
@export var stage_cue_id: StringName = &""

## Optional gating: beat only plays if all flags present and none of these boundaries are set.
@export var required_flags: Array[StringName] = []
@export var blocked_by_boundaries: Array[StringName] = []

## If non-empty, player may complete this beat by either speaking/humming softly OR tapping/holding.
@export var allow_mic_voice_response: bool = false
@export var mic_fallback_label: String = ""

## Empty = linear beat (advances on voice end / gentle tap). >=2 = quiet choice cluster.
@export var choices: Array[BeatChoice] = []
```

---

### 2.4 `TactilePropAction` (`res://scripts/schema/tactile_prop_action.gd`)

Defines grounded everyday Chinese-realism physical interactions inside a scene stage (wiping rain mist off balcony glass, pouring steaming broth, holding a warm ceramic bowl, switching on a 2700K lamp, blowing softly on hot soup via mic or hold).

```gdscript
class_name TactilePropAction
extends Resource

@export var action_id: StringName = &""
## Must match InteractableProp.prop_node_id in the active SceneStage .tscn.
@export var prop_node_id: StringName = &""
@export var gesture_kind: NarrativeTypes.GestureKind = NarrativeTypes.GestureKind.TAP_TOUCH

## Subtle diegetic cue: icon + <= 4 CJK chars, ONLY shown after idle_hint_delay_sec (zero tutorial banners).
@export var prompt_icon_id: StringName = &"warm_ring"
@export var prompt_short_hint: String = ""
@export_range(4.0, 20.0, 0.5) var idle_hint_delay_sec: float = 12.0

## Gesture completion thresholds (used deterministically in both live play and headless tests).
@export_range(0.0, 5.0, 0.05) var hold_fallback_sec: float = 1.2
@export_range(0.0, 400.0, 4.0) var drag_distance_px: float = 96.0

## Optional mic parity parameters (100% equivalent to hold_fallback_sec when mic is off/absent).
@export var mic_optional: bool = false
@export_range(-55.0, -10.0, 1.0) var mic_energy_threshold_db: float = -34.0
@export_range(0.2, 4.0, 0.05) var mic_sustain_sec: float = 0.9

## Real sensory feedback on the stage.
@export var foley_sfx_id: StringName = &""
@export var stage_state_after: StringName = &""
@export var reaction_beat_id: StringName = &""

## Organic profile & warmth ledger consequences.
@export var track_nudge: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var track_weight: float = 0.0
@export var locks_family_boundary: bool = false
@export var pillar_deltas: Dictionary[int, float] = {}
@export var sets_flags: Array[StringName] = []

## If >= 0 (valid EmotionalPillar), commits a grounded concrete memory to WarmthLedgerState.
@export var ledger_pillar: int = -1
@export var ledger_memory_text: String = ""
@export var ledger_voice_echo_cue_id: StringName = &""
```

---

### 2.5 `SceneEventDef` & `BranchRule` (`res://scripts/schema/scene_event_def.gd` & `branch_rule.gd`)

The self-contained authored scene unit (`.tres`). Contains stage binding, mood, beats, tactile props, and explicit typed branch transitions so an automated reachability validator can traverse the entire story DAG without guessing.

```gdscript
# res://scripts/schema/branch_rule.gd
class_name BranchRule
extends Resource

@export var next_event_id: StringName = &""
@export var priority: int = 0

## Empty = matches any primary track.
@export var match_tracks: Array[NarrativeTypes.PrimaryTrack] = []
@export var require_family_boundary_locked: bool = false
@export var required_flags: Array[StringName] = []
@export var forbidden_flags: Array[StringName] = []
@export var forbidden_boundaries: Array[StringName] = []
## Optional minimum soft resonance on a pillar (pillar int -> min float).
@export var min_pillar_resonance: Dictionary[int, float] = {}
```

```gdscript
# res://scripts/schema/scene_event_def.gd
class_name SceneEventDef
extends Resource

@export var event_id: StringName = &""
@export var display_title: String = ""
@export var pillar: NarrativeTypes.EmotionalPillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
@export_range(1, 30, 1) var day_index: int = 1
@export var time_label: String = "" # e.g. "周日 · 23:10"

## Stage binding: resolves to res://scenes/stages/<stage_id>.tscn
@export var stage_id: StringName = &""
@export var entry_camera_cue_id: StringName = &"cam_wide"
@export var lighting_mood: NarrativeTypes.LightingMood = NarrativeTypes.LightingMood.RAIN_NIGHT
@export var ambience_track_id: StringName = &""
@export var music_stem_level: int = 0 # 0=silence/breath, 1=sparse piano, 2=warm cello/guitar, 3=dawn ensemble

## Eligibility metadata for organic branching & QA reachability audits.
@export var eligibility_tracks: Array[NarrativeTypes.PrimaryTrack] = []
@export var included_in_showcase: bool = true
@export var is_family_reconcile_prompt: bool = false # Hard-blocked whenever profile.family_boundary_locked == true
@export var required_flags: Array[StringName] = []
@export var blocked_by_boundaries: Array[StringName] = []
## Cinema 4-beat framing holds for this scene (3.0–5.0s establish silence; 2.5–4.5s aftertaste hold).
@export_range(0.0, 8.0, 0.25) var establish_hold_sec: float = 3.5
@export_range(0.0, 8.0, 0.25) var aftertaste_hold_sec: float = 3.0

## Authored cinematic beats and grounded tactile prop interactions.
@export var beats: Array[DialogueBeat] = []
@export var tactile_actions: Array[TactilePropAction] = []

## Minimum tactile actions required before the scene can gently close (0 = pure cinema/choice beat).
@export var required_action_ids: Array[StringName] = []

## Evaluated in descending priority order; last rule with empty predicates acts as guaranteed fallback.
@export var next_rules: Array[BranchRule] = []
```

---

### 2.6 `WarmthLedgerState` & `LedgerMoment` (`res://scripts/schema/warmth_ledger_state.gd` & `ledger_moment.gd`)

The **single source of truth** for a player's playthrough. Persists only grounded lived moments, stage prop states, and `ImplicitProfile` — zero numeric affection meters, zero telemetry, full zero-residue hard deletion.

```gdscript
# res://scripts/schema/ledger_moment.gd
class_name LedgerMoment
extends Resource

@export var moment_id: StringName = &""
@export var event_id: StringName = &""
@export var pillar: NarrativeTypes.EmotionalPillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
@export var day_index: int = 1
@export var scene_title: String = ""
## Grounded, non-preachy physical memory (e.g. "把雨窗擦开一条缝，闻到了楼下卤味摊的香气").
@export var concrete_detail: String = ""
@export var stage_id: StringName = &""
@export var bound_prop_id: StringName = &""
@export var voice_echo_cue_id: StringName = &""
@export var removable: bool = true


func to_dict() -> Dictionary[String, Variant]:
	return {
		"moment_id": String(moment_id),
		"event_id": String(event_id),
		"pillar": int(pillar),
		"day_index": day_index,
		"scene_title": scene_title,
		"concrete_detail": concrete_detail,
		"stage_id": String(stage_id),
		"bound_prop_id": String(bound_prop_id),
		"voice_echo_cue_id": String(voice_echo_cue_id),
		"removable": removable,
	}


static func from_dict(data: Dictionary) -> LedgerMoment:
	var m := LedgerMoment.new()
	m.moment_id = StringName(String(data.get("moment_id", "")))
	m.event_id = StringName(String(data.get("event_id", "")))
	m.pillar = int(data.get("pillar", 0)) as NarrativeTypes.EmotionalPillar
	m.day_index = int(data.get("day_index", 1))
	m.scene_title = String(data.get("scene_title", ""))
	m.concrete_detail = String(data.get("concrete_detail", ""))
	m.stage_id = StringName(String(data.get("stage_id", "")))
	m.bound_prop_id = StringName(String(data.get("bound_prop_id", "")))
	m.voice_echo_cue_id = StringName(String(data.get("voice_echo_cue_id", "")))
	m.removable = bool(data.get("removable", true))
	return m
```

```gdscript
# res://scripts/schema/warmth_ledger_state.gd
class_name WarmthLedgerState
extends Resource

const SCHEMA_VERSION: int = 1
const FORBIDDEN_TELEMETRY_KEYS: PackedStringArray = [
	"hesitation_ms", "retry_count", "nudge_tier", "mic_raw_pcm", "ai_diagnosis",
]

@export var schema_version: int = SCHEMA_VERSION
@export var slot_id: StringName = &"slot_1"
@export var run_mode: NarrativeTypes.RunMode = NarrativeTypes.RunMode.FULL_RUN
@export var state_epoch: int = 1
@export var current_event_id: StringName = &""
@export var current_day: int = 1
@export var profile: ImplicitProfile = null

@export var visited_events: Array[StringName] = []
@export var moments: Array[LedgerMoment] = []

## Persisted physical prop states keyed by "<stage_id>:<prop_node_id>" -> state StringName.
@export var stage_prop_states: Dictionary[StringName, StringName] = {}

## Equal-dignity exit id once closing scene completes (e.g. &"EXIT_BOUNDARY_SELF", &"EXIT_QUIET_KEEP").
@export var completed_exit_id: StringName = &""
## True once the final closing scene is reached (unlocks free-revisit quiet mode).
@export var journey_completed: bool = false


func _init() -> void:
	if profile == null:
		profile = ImplicitProfile.new()


func record_moment(moment: LedgerMoment) -> void:
	for i: int in range(moments.size()):
		if moments[i].moment_id == moment.moment_id:
			moments[i] = moment.duplicate_deep() as LedgerMoment
			state_epoch += 1
			return
	moments.append(moment.duplicate_deep() as LedgerMoment)
	state_epoch += 1


## Hard-delete a memory with zero residue: removes moment and reverts its bound stage prop.
func remove_moment(moment_id: StringName) -> StringName:
	for i: int in range(moments.size()):
		if moments[i].moment_id == moment_id and moments[i].removable:
			var removed: LedgerMoment = moments[i]
			moments.remove_at(i)
			var prop_key: StringName = _make_prop_key(removed.stage_id, removed.bound_prop_id)
			if prop_key != &"" and stage_prop_states.has(prop_key):
				stage_prop_states.erase(prop_key)
			state_epoch += 1
			return prop_key
	return &""


func set_prop_state(stage_id: StringName, prop_id: StringName, state_name: StringName) -> void:
	var key: StringName = _make_prop_key(stage_id, prop_id)
	if key != &"":
		stage_prop_states[key] = state_name
		state_epoch += 1


func get_prop_state(stage_id: StringName, prop_id: StringName) -> StringName:
	var key: StringName = _make_prop_key(stage_id, prop_id)
	return stage_prop_states.get(key, &"default")


static func _make_prop_key(stage_id: StringName, prop_id: StringName) -> StringName:
	if stage_id == &"" or prop_id == &"":
		return &""
	return StringName("%s:%s" % [String(stage_id), String(prop_id)])


func to_dict() -> Dictionary[String, Variant]:
	var visited_out: Array[String] = []
	for e: StringName in visited_events:
		visited_out.append(String(e))
	var moments_out: Array[Dictionary] = []
	for m: LedgerMoment in moments:
		moments_out.append(m.to_dict())
	var props_out: Dictionary[String, String] = {}
	for k: StringName in stage_prop_states.keys():
		props_out[String(k)] = String(stage_prop_states[k])
	return {
		"schema_version": schema_version,
		"slot_id": String(slot_id),
		"run_mode": int(run_mode),
		"state_epoch": state_epoch,
		"current_event_id": String(current_event_id),
		"current_day": current_day,
		"profile": (profile if profile != null else ImplicitProfile.new()).to_dict(),
		"visited_events": visited_out,
		"moments": moments_out,
		"stage_prop_states": props_out,
		"completed_exit_id": String(completed_exit_id),
		"journey_completed": journey_completed,
	}


static func from_dict(data: Dictionary) -> WarmthLedgerState:
	var s := WarmthLedgerState.new()
	s.schema_version = int(data.get("schema_version", SCHEMA_VERSION))
	s.slot_id = StringName(String(data.get("slot_id", "slot_1")))
	s.run_mode = int(data.get("run_mode", 0)) as NarrativeTypes.RunMode
	s.state_epoch = maxi(1, int(data.get("state_epoch", 1)))
	s.current_event_id = StringName(String(data.get("current_event_id", "")))
	s.current_day = clampi(int(data.get("current_day", 1)), 1, 30)
	s.completed_exit_id = StringName(String(data.get("completed_exit_id", "")))
	s.journey_completed = bool(data.get("journey_completed", false))
	var p_raw: Variant = data.get("profile", {})
	s.profile = ImplicitProfile.from_dict(p_raw if p_raw is Dictionary else {})
	var v_raw: Variant = data.get("visited_events", [])
	if v_raw is Array:
		for e: Variant in v_raw:
			s.visited_events.append(StringName(String(e)))
	var m_raw: Variant = data.get("moments", [])
	if m_raw is Array:
		for item: Variant in m_raw:
			if item is Dictionary:
				s.moments.append(LedgerMoment.from_dict(item as Dictionary))
	var ps_raw: Variant = data.get("stage_prop_states", {})
	if ps_raw is Dictionary:
		for k: Variant in (ps_raw as Dictionary).keys():
			s.stage_prop_states[StringName(String(k))] = StringName(String((ps_raw as Dictionary)[k]))
	return s
```

---

## 3. Minimal Autoload & Deep-Module Architecture

Strictly **3 Autoloads** (zero global `EventBus` dumping ground, zero autoload references to scene-tree nodes, zero god-scripts). Every stateful computation lives in a pure `RefCounted` domain class underneath the autoload so it runs headlessly without a scene tree.

```mermaid
flowchart TD
    subgraph Autoloads["Minimal Autoloads (3 Only, Zero Scene Refs)"]
        SR["StoryRuntime<br/>(owns StoryGraphEngine + LedgerStore)"]
        AS["AudioStage<br/>(owns VoiceCastResolver + MicInputMonitor)"]
        AP["AppSettings<br/>(user://settings.json, mic opt-in, accessibility)"]
    end

    subgraph SceneTree["res://scenes/main.tscn (Scene-Local Nodes)"]
        MD["MainDirector<br/>(connects autoload signals -> stage & UI)"]
        LG["LifecycleGuard (child)<br/>(tween/timer teardown & clean quit)"]
        RT["RenderTierManager (child)<br/>(LOW/MID/HIGH budgets)"]
        SH["StageHost (Node3D)<br/>(loads res://scenes/stages/<stage_id>.tscn)"]
        HUD["CinemaHUD (CanvasLayer)<br/>(SubtitleBar + QuietChoices + WarmthLedgerView)"]
    end

    SR -- "typed signals (event_entered, beat_started, ledger_updated)" --> MD
    AS -- "typed signals (voice_finished, mic_level_changed)" --> MD
    AP -- "typed signal (settings_updated)" --> AS
    AP -- "typed signal (settings_updated)" --> RT
    MD -- "call down" --> SH
    MD -- "call down" --> HUD
    SH -- "prop_action_triggered signal up" --> MD
    HUD -- "choice_selected / advance_requested signal up" --> MD
    MD -- "commands" --> SR
    MD -- "commands" --> AS
```

### Responsibilities of the 3 Autoloads

| # | Autoload | Owns | Typed Signals Emitted | Explicitly Does NOT Do |
|---|---|---|---|---|
| 1 | `StoryRuntime` (`res://scripts/autoload/story_runtime.gd`) | Active `WarmthLedgerState`, pure `StoryGraphEngine` (evaluates `BranchRule` & `DialogueBeat` filters), pure `LedgerStore` (atomic `.tmp → rename_absolute` save/recovery + optional `warmth_notes.md` export). | `event_entered(event: SceneEventDef)`, `beat_started(beat: DialogueBeat)`, `tactile_resolved(action: TactilePropAction)`, `ledger_updated(state: WarmthLedgerState)`, `journey_ended(state: WarmthLedgerState)` | Never spawns nodes, never creates tweens, never reads raw input. |
| 2 | `AudioStage` (`res://scripts/autoload/audio_stage.gd`) | 8-bus audio mix, `VoiceCastResolver` (loads `voice_cast_index.json`), 2-player crossfading ambience, 4-stem music fade, 12-slot Foley pool, `MicInputMonitor` (lazy-started only when opt-in enabled & driver != `"Dummy"`). | `voice_started(cue: VoiceCue, duration_sec: float)`, `voice_finished(cue_id: StringName)`, `mic_presence_updated(level_db: float, active_sec: float)` | Never touches narrative state or UI subtitles directly. |
| 3 | `AppSettings` (`res://scripts/autoload/app_settings.gd`) | Persisted preferences (`master_db`, `voice_db`, `bgm_db`, `ambience_db`, `mic_enabled`, `tap_replace_drag`, `reduced_motion`, `captions_enabled`, `render_tier_override`). | `settings_updated(snapshot: Dictionary)` | Never caches scene nodes or viewport handles. |

**Data Flow Rule ("Call Down, Signal Up"):**
- `StageHost` and `CinemaHUD` never call `StoryRuntime` directly if decoupled testing is desired, OR emit typed signals (`prop_completed(action_id)`, `choice_picked(choice_id)`) up to `MainDirector`, which calls `StoryRuntime.submit_choice()` / `StoryRuntime.submit_prop_action()`.
- `StoryRuntime` commits state to `LedgerStore` **before** emitting `ledger_updated` (Commit-Before-Publish invariant carried over cleanly from v8).

---

## 4. 2.5D / 3D Chinese-Realism Scene Stage System

### 4.1 Renderer & Visual Strategy Decision

- **Renderer**: Desktop `renderer/rendering_method="mobile"` (Vulkan — runs natively on hardware RTX 3070 under headless `xvfb-run` with `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json` per `#10`, unlocking AgX tonemapping, pre-tonemap glow, and zero `llvmpipe` fallback) + Android fallback `renderer/rendering_method.mobile="gl_compatibility"` (`textures/vram_compression/import_etc2_astc=true`, `anti_aliasing/quality/msaa_3d=2`).
  - **Why**: Gives Linux RTX 3070 & Windows modern warm cinema rendering and zero-popup hardware Vulkan QA capture, while preserving rock-solid OpenGL ES compatibility on Android arm64 phones and x86_64 emulators.
  - **How we get warm Chinese-realism cinema quality without heavy real-time GI**: Warmth comes from **composition, color script, layered painterly-realist depth plates, and hand-tuned practical lights**, not brute-force raytracing.
  - **UI Text Guardrail (Godot 4.8)**: All `RichTextLabel` subtitle/ledger revealers MUST set `visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING` and animate Container children via Godot 4.7+ `offset_transform_*`.
- **Spatial Architecture ("2.5D Layered Diorama + Grounded 3D Hero Props")**:
  Each everyday Chinese location (`balcony_rain`, `convenience_window`, `steaming_kitchen`, `night_bus_stop`, `warm_dining_table`) is a standalone scene `res://scenes/stages/<stage_id>.tscn`:

```text
StageRoot (Node3D, script: stage_controller.gd)
├── EnvironmentRig (Node3D)
│   ├── WorldEnvironment            # Filmic/ACES tonemap, warm ambient fill, gentle fog depth
│   ├── KeyLight (DirectionalLight3D)# Window moonlight / dusk sun / morning shaft
│   └── PracticalLights (Node3D)    # 2700K desk lamp, stove hood amber, convenience-store warm strip
├── CameraRig (Node3D, script: camera_rig.gd)
│   ├── Camera3D                    # 38–45mm filmic FOV (~34°–40°), clamped subtle breathing parallax
│   └── Cues/                       # Marker3D nodes: cam_wide, cam_table, cam_window, cam_closeup
├── DepthPlates (Node3D)            # Layered painterly-realist 2.5D backdrops (Sprite3D / QuadMesh, alpha-tested/blended)
│   ├── FarCityPlate (Z = -14.0)    # Warm lit apartment blocks across the alley, wet sky gradient
│   ├── MidAlleyPlate (Z = -7.5)    # Rain-washed trees, shop awning, drying balcony silhouettes
│   └── WindowGlass (Z = -2.2)      # Custom .gdshader: animated rain streaks + wipeable condensation mask
├── HeroSet (Node3D)                # Grounded 3D everyday props (.glb instances + primitive Box/Capsule colliders ONLY)
├── InteractiveProps (Node3D)       # Children: InteractableProp (Area3D + CollisionShape3D + diegetic highlight ring)
└── AtmosphereFX (Node3D)           # GPUParticles3D/CPUParticles3D: bowl steam, rain drops, morning dust motes
```

### 4.2 Stage & Asset Contracts (Preventing Silent Godot Failures)

1. **Build-Time Scene Generation & Verification**: Stage `.tscn` files generated or updated via `extends SceneTree` builders (`tools/build_stages.gd`) MUST follow the `godogen` silent-failure guards:
   - Walk `set_owner_recursive(root, root)` skipping any child with a non-empty `scene_file_path` (never inline `.glb` meshes into `.tscn`).
   - Attach `set_script()` **before** setting `@export` properties.
   - Verify `count_nodes(packed.instantiate()) == expected` before `ResourceSaver.save()`.
   - Never call `look_at()` or read `global_position` inside an out-of-tree builder; use local `Transform3D.looking_at()`.
2. **GLB & Mesh Guardrails**:
   - Measure imported `MeshInstance3D` AABB and attach primitive `BoxShape3D` / `CylinderShape3D` / `SphereShape3D` for `Area3D` picking. **Never** use `create_trimesh_shape()` or `create_convex_shape()`.
   - Never rely on `material_override` on GLB-internal nodes inside a saved builder scene (use scene inheritance or runtime bind in `StageController._ready()`).
   - Procedural meshes must call `SurfaceTool.generate_normals()` so they receive warm shadows cleanly.
3. **Touch & Accessibility Ergonomics (Desktop + Android)**:
   - Every `InteractableProp` projects its 3D bounding box to screen space with **`+16 px` touch padding** and honors an **`Android 24 px` edge guard** plus `DisplayServer.get_display_safe_area()` for HUD margins.
   - `AppSettings.tap_replace_drag == true` turns every `DRAG_WIPE` / `SLIDE_OPEN` prop into a single gentle tap-and-animate interaction.
   - `AppSettings.reduced_motion == true` disables camera breathing parallax, cuts particle counts to 25% via `RenderTierManager`, and uses cross-fades instead of camera sweeps.
   - Zero `WASD` movement, zero cluttered HUD panels, zero `Engine.time_scale` mutations.

---

## 5. Real-Voice Playback & Optional Microphone Pipeline (Full Zero-Mic Parity)

### 5.1 Warm Cinema Audio Bus Layout (`game/default_bus_layout.tres`)

Replaces `unruly_words`'s harsh telephone filter (300–3400 Hz on all voices) with warm, natural human acoustics plus a strictly muted capture bus:

| Bus Index | Name | Send | Base dB | Effects | Purpose |
|---|---|---|---|---|---|
| 0 | `Master` | — | `0.0` | `AudioEffectLimiter` (`ceiling=-0.3 dB`, `threshold=-1.5 dB`) | Peak protection across all speakers/headphones |
| 1 | `BGM` | `Master` | `-8.0` | — | Subtle acoustic stems (felt piano, warm guitar/cello) |
| 2 | `Ambience` | `Master` | `-10.0` | `AudioEffectLowPassFilter` (dynamic `1800–16000 Hz` for indoors vs open window) | Rain, alley murmur, boiling kettle, dawn wind |
| 3 | `Foley` | `Master` | `-2.0` | `AudioEffectCompressor` (`-14 dB`, `2.2:1`) | Grounded tactile prop Foley (ceramic, cloth, glass) |
| 4 | `VoiceClose` | `Master` | `-2.0` | `AudioEffectHighPassFilter` (`80 Hz` rumble cut only) | Intimate real human voices & inner whispers (full warm spectrum preserved) |
| 5 | `VoiceRoom` | `Master` | `-3.5` | `HPF (90 Hz)` + light `Reverb` (`room_size=0.22`, `damping=0.75`, `wet=0.10`) | Everyday room conversations (kitchen, dining table, balcony) |
| 6 | `VoiceStreet` | `Master` | `-5.0` | `HPF (160 Hz)` + `LPF (6500 Hz)` + `Reverb` (`wet=0.16`) | Overheard street/radio/neighbor human voices |
| 7 | `UI` | `Master` | `-6.0` | — | Subtle paper/soft-click feedback |
| 8 | `MicCapture` | `Master` (**MUTED**) | `0.0` | `AudioEffectCapture` (`buffer_length=0.25s`) | Receives `AudioStreamMicrophone` ONLY when mic opt-in is active; **permanently muted** (`mute=true`) so zero loopback/feedback can ever occur |

### 5.2 Real-Human Multi-Age Voice Playback (`VoiceCastResolver` + `AudioStage`)

1. **Asset Packaging**: The curated voice subset selected in `docs/reboot_v9/audio/voice_cast_index.json` (sourced from the 532 verified 24 kHz mono WAVs) is exported into `game/assets/audio/voices/` as OGG Vorbis (mono, 24 kHz / 48 kHz, ~80 kbps) alongside a runtime `res://assets/audio/voices/voice_cast_index.json` manifest.
2. **Consistent Character Casting**:
   - `VoiceCastResolver` (pure `RefCounted`) loads `voice_cast_index.json` once.
   - Given `(character_voice_key, role_pool, dialect_affinity, cast_seed)`, it hashes deterministically to a verified real human clip/speaker so the same person (e.g., `&"auntie_noodle"`, `&"cantonese_grandpa"`, `&"tired_coworker"`) keeps a consistent voice throughout the entire run, while a new playthrough (`cast_seed` rotated) organically encounters new real voices.
3. **Ducking & Clean Playback**:
   - Dedicated `VoicePlayer (AudioStreamPlayer)` prevents voice overlap; starting a new `VoiceCue` fades out any previous voice in `60 ms`, ducks `BGM` (`duck_bgm_db`) and `Ambience` (`duck_ambience_db`) smoothly over `150 ms`, and restores over `400 ms` on `finished`.
   - In headless or `Dummy` audio driver mode, `AudioStage` still validates stream loadability and emits `voice_started` / `voice_finished` deterministically so narrative sequencing never hangs.

### 5.3 Optional Microphone Pipeline & 100% Zero-Mic Parity

**Design Principle**: Never use brittle speech-to-text (ASR) — it fails on Cantonese, regional Mandarin accents, elders, and shy whispers, turning warmth into tech friction. Instead, use **100% local, zero-recording acoustic presence detection** (speaking softly, humming, blowing warm breath onto soup, or saying "我爱你" aloud).

```mermaid
flowchart LR
    subgraph HardwarePath["Optional Mic Path (Opt-In, Local-Only)"]
        MIC["AudioStreamMicrophone<br/>(created ONLY if mic_enabled & driver!=Dummy)"]
        BUS["Bus 8: MicCapture<br/>(MUTED + AudioEffectCapture)"]
        ANA["MicEnvelopeAnalyzer (RefCounted)<br/>20Hz RMS dBFS + gentle sustain accumulator"]
        MIC --> BUS --> ANA
    end

    subgraph ParityPath["Zero-Mic Parity Path (Always Available)"]
        TOUCH["Hold Touch / Mouse / Spacebar<br/>(same progress bar & warm breathing visual)"]
    end

    ANA -- "progress [0..1], completed" --> GATE["Unified InteractionGate"]
    TOUCH -- "progress [0..1], completed" --> GATE
    GATE --> SR["StoryRuntime.submit_prop_action() / advance_beat()"]
```

**Strict Zero-Mic Parity & Privacy Contract**:
1. **Zero Disk Recording / Zero Network**: `AudioEffectCapture.get_buffer()` frames are averaged in RAM for RMS dBFS and discarded immediately every 50 ms. `permissions/internet=false` in Android export guarantees offline privacy at the OS level.
2. **Project Settings**: Set `audio/driver/enable_input=true` in `project.godot` so platforms expose input capability, and `permissions/record_audio=true` in Android export presets; **never** instantiate `AudioStreamMicrophone` until the player explicitly opts in via a gentle non-intrusive toggle (`AppSettings.mic_enabled = true`) and Android grants runtime permission (`OS.request_permissions()`).
3. **100% Mechanical & Narrative Parity**:
   - Any `TactilePropAction` with `gesture_kind == VOICE_OR_HOLD` or `DialogueBeat` with `allow_mic_voice_response == true` drives the **exact same progress accumulator** from EITHER `mic_rms_db >= mic_energy_threshold_db` OR holding touch/mouse/Spacebar.
   - If the player has no microphone, denies permission, plays on a quiet midnight train, or runs in headless CI (`AudioServer.get_driver_name() == "Dummy"`), the game displays **zero error popups** and shows the warm hold/tap prompt (`"轻按停留片刻"` / `"轻声说，或按住这里"`). Every story branch, ledger moment, and ending is 100% reachable with zero mic.

---

## 6. Deterministic Headless Testability & Verification Gates

Because all core engines extend `RefCounted` and accept injectable clocks/sources, the entire narrative, audio-manifest, mic-envelope, and persistence layer runs deterministically under `godot --headless` in seconds.

### 6.1 Pure Testable Modules (`res://scripts/domain/`)

| Module (`RefCounted`) | Injected Dependencies | Deterministic Verification Scope |
|---|---|---|
| `StoryGraphEngine` | `Array[SceneEventDef]` manifest | Evaluates `BranchRule` priority, beat gating, `ImplicitProfile` transitions, and `family_boundary_locked` hard blocks; proves all 6 representative tracks (`U`, `W`, `S`, `F-A`, `F-B`, `F-C`) reach valid equal-dignity exits in both `FULL_RUN` and `SHOWCASE_SLICE` with 0 dead ends and 0 infinite loops. |
| `LedgerStore` | `base_dir: String`, `memory_only: bool` | Verifies atomic `.tmp → rename_absolute`, power-loss `.tmp` recovery, corrupt quarantine, `FORBIDDEN_TELEMETRY_KEYS` rejection, and zero-residue `remove_moment()` prop rollback. |
| `VoiceCastResolver` | Parsed `voice_cast_index.json` dict | Verifies every `VoiceCue.role_pool` / `stream_path` resolves to an existing non-empty audio file and stays actor-consistent for a fixed `cast_seed`. |
| `MicEnvelopeAnalyzer` | Raw `PackedVector2Array` frames (synthetic sine/silence/noise in tests) | Verifies RMS dBFS math, sustain threshold trigger, debounce, and 1:1 equivalence between synthetic mic frames and hold-gesture ticks (`Unified InteractionGate`). |
| `ContentContractValidator` | All `data/events/*.tres` | Enforces `beat.line_text.length() <= 28`, `choice.label_text.length() <= 12`, non-empty `VoiceCue` on `SPOKEN_VOICE` beats, valid `stage_id` & `prop_node_id` bindings, and banned chicken-soup/telemetry checks. |

### 6.2 Mandatory Godot 4.8 CLI Gate Pipeline

Aligned with `godogen` and `Claude-Code-Game-Studios` Godot 4.7/4.8 verified CLI pitfalls (specifically: `--check-only` fails on scripts referencing autoloads, and runtime `SCRIPT ERROR` can exit `0` unless the log is grepped):

```bash
# 1. Refresh .godot class cache & import assets (re-run once if fresh clone exits 139)
timeout 120 godot --headless --path game --import

# 2. Full-project parse & static type check (uses installed skill script from #9 + autoload resolution)
timeout 60 godot --headless --path game -s res://../.agents/skills/godot-gdscript/assets/check_scripts_compile.gd
timeout 60 godot --headless --path game -s res://../.agents/skills/godot-audio/assets/check_audio_buses.gd

# 3. Deterministic headless test runner (schema, branch DAG, audio manifest, mic parity, save/hard-delete, 0 orphans)
timeout 90 godot --headless --path game -s res://tests/run_all.gd 2>&1 | tee build/reboot_v9_headless.log
! grep -E "SCRIPT ERROR|PARSE ERROR|Parse Error:|FAIL:" build/reboot_v9_headless.log

# 4. Deterministic RTX 3070 Vulkan visual + synced audio capture (aligned with #10 QA harness, zero llvmpipe)
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
  godot --path game --rendering-driver vulkan --audio-driver Dummy \
  --write-movie ../build/reboot_v9_capture/frame.png --fixed-fps 30 --quit-after 300 \
  --script res://tests/capture_vertical_slice.gd
```

*(Note on `rg` tooling: `ripgrep` maps `*.gd` under `gap`, not `gdscript`. Always filter GDScript searches with `rg --glob "*.gd"`.)*

---

## 7. Project Settings, Typography & Cross-Platform Export Blueprint

### 7.1 `game/project.godot` Baseline

```ini
config_version=5

[application]
config/name="WarmStory" ; Replaced with final approved Chinese title from narrative-lead
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.8", "Mobile")
config/quit_on_go_back=false

[audio]
buses/default_bus_layout="res://default_bus_layout.tres"
driver/enable_input=true

[autoload]
AppSettings="*res://scripts/autoload/app_settings.gd"
AudioStage="*res://scripts/autoload/audio_stage.gd"
StoryRuntime="*res://scripts/autoload/story_runtime.gd"

[debug]
gdscript/warnings/untyped_declaration=2
gdscript/warnings/unsafe_property_access=1
gdscript/warnings/unsafe_method_access=1
gdscript/warnings/unsafe_cast=1

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
window/handheld/orientation=0

[input_devices]
pointing/emulate_mouse_from_touch=true

[physics]
3d/physics_engine="Jolt Physics"

[rendering]
renderer/rendering_method="mobile"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
anti_aliasing/quality/msaa_3d=2
environment/defaults/default_clear_color=Color(0.11, 0.10, 0.10, 1)
```

*Key intentional settings:*
- `gdscript/warnings/untyped_declaration=2` (Error): turns missing static types into immediate parse failures during Gate 2.
- `environment/defaults/default_clear_color=Color(0.11, 0.10, 0.10, 1)`: warm deep charcoal instead of cold blue-void (`0.09, 0.12, 0.19`).
- `allow_system_fallback=false` on `lxgw_wenkai.ttf.import` with `hinting=3`, `subpixel_positioning=4`, `compress=true` so Chinese text renders razor-sharp on 1080p desktop projectors and Android screens alike.

### 7.2 Export Presets (`game/export_presets.cfg`)

| Preset | Platform | Architecture | Key Options | Output Path |
|---|---|---|---|---|
| `Linux` | Linux | `x86_64` | `binary_format/embed_pck=true`, `texture_format/s3tc_bptc=true` | `../build/reboot_v9/WarmStory.x86_64` |
| `Windows Desktop` | Windows Desktop | `x86_64` | `binary_format/embed_pck=true`, `texture_format/s3tc_bptc=true` | `../build/reboot_v9/WarmStory.exe` |
| `Android` | Android | `arm64-v8a` | `screen/immersive_mode=true`, `permissions/internet=false`, `permissions/record_audio=true` (opt-in runtime prompt only) | `../build/reboot_v9/WarmStory.apk` |
| `Android Emulator` | Android | `x86_64` | Same as Android, `runnable=false` | `../build/reboot_v9/WarmStory-emu.apk` |

All presets share a strict exclusion filter: `tests/*,tools/*,*.blend,*.bak,*.tmp` and include `assets/*,data/*,default_bus_layout.tres`.

---

## 8. Cross-Department Interface Contracts (Handoff Readiness)

To keep Stage 2 implementation cleanly parallelizable across swarm leads:
- **To `narrative-lead`** *(aligned with `00_EMOTIONAL_ARCHITECTURE.md` §7.1)*: Every authored scene maps 1:1 to `SceneEventDef` (with `included_in_showcase`, `establish_hold_sec`, `aftertaste_hold_sec`, `is_family_reconcile_prompt`), every line to `DialogueBeat` (`<= 28` CJK chars), every reply/silence to `BeatChoice` (`<= 12` CJK chars), and all 4 tracks × 2 lenses × `family_boundary_locked` safety valve to `ImplicitProfile` + `BranchRule`.
- **To `art-lead`**: Every Chinese-realism space maps to a `res://scenes/stages/<stage_id>.tscn` with `DepthPlates` + `HeroSet` + `InteractiveProps` (`prop_node_id` matching `TactilePropAction`) and one of the 5 `LightingMood` presets.
- **To `voice-audio-lead`**: `VoiceCastResolver` consumes `docs/reboot_v9/audio/voice_cast_index.json` (packaged into `game/assets/audio/voices/` as OGG Vorbis) keyed by `role_pool` (`StringName`), `age_tier`, and `dialect`, routed into `VoiceClose` / `VoiceRoom` / `VoiceStreet`.
- **To `qa-director`**: Automated gates run directly against `tools/parse_check.gd`, `tests/run_all.gd` (branch reachability, subtitle char caps, audio manifest non-silence, zero-mic parity), and `--write-movie` GPU capture.
