# Stage 2–3 Godot Module Ownership Map — 《给明天留一份》

> **Status**: Contract-freeze specification for Stage 2–3 implementation  
> **Owner**: `godot-lead`  
> **Project root**: `/home/dianrobot/pkson/game/` (`res://`)  
> **Engine**: `Godot 4.8.stable.official.6b1d9928d`, GDScript only  
> **Module count**: **14 disjoint Godot modules**  
> **Scope rule**: This document allocates future implementation paths. It creates no runtime code.

---

## 1. Frozen Architectural Decisions

1. **Clean slate only.** `/home/dianrobot/pkson/game/` is a brand-new Godot 4.8 project. No script, scene, shader, autoload, data format, identifier, or asset from the retired word-tile game is copied or referenced. Permitted inherited artifacts are only: the renamed CJK font/license (`lxgw_wenkai.ttf` + `OFL.txt`), the atomic `.tmp → rename_absolute` save *pattern*, and the curated 532-voice source corpus (raw WAV masters stay outside `res://`).
2. **CanvasItem 2.5D diorama is the only scene architecture.** `art/03_godot_visual_pipeline.md` and charter `SceneStage25D` (4-layer Z parallax) supersede the earlier 3D stage sketch in `tech/00_GODOT_DATA_SCHEMAS_AND_ARCH.md`. Runtime uses `Node2D` / `Sprite2D` / `Area2D`. There is no `Camera3D`, `WorldEnvironment`, 3D room, 3D picking, GLB hero set, or Jolt physics. Desktop and Android default to `gl_compatibility`. RTX 3070 Vulkan is the required CI capture path via `--rendering-driver vulkan`; that override does not introduce a second scene architecture.
3. **Exactly three autoloads**, in this order: `AppSettings`, `AudioStage`, `StoryRuntime`. They never cache stage/UI nodes. There is no global `EventBus`. `MainDirector` is the sole composition root and lives on `res://scenes/main.tscn`.
4. **One authoritative state.** `StoryRuntime` owns the only mutable `WarmthLedgerState`. UI, stage, and interaction receive `duplicate_deep()` snapshots and issue commands only through `MainDirector`. `state_epoch` is monotonic. Storage commits **before** `ledger_updated` is published.
5. **One physical interaction owner.** `TactilePropController` computes gesture progress. It never mutates profile, ledger, narrative position, or audio. `StoryRuntime` alone commits authored consequences. Voice transport is owned by `VoiceNotePlayer`; `WeChatVoiceBar` only renders `VoiceNoteViewState` and emits requests.
6. **AUD-4 bus names are the only legal runtime bus identifiers.** Canonical source: `docs/reboot_v9/audio/04_full_voice_production_sheet.md` §3. Forbidden aliases: `BGM`, `Foley`, `Voice`, `VoiceClose`, `VoiceRoom`, `VoiceStreet`, `MusicDuck` as a player target for non-music, and any direct send to `Master`.
7. **Data boundaries.** Authored JSON is the transport format. Typed `.tres` files are generated outputs. JSON and string tables validate once at load. Every user-facing string uses a key in `data/story/strings/*.json`.
8. **Typed GDScript everywhere.** `untyped_declaration=2`. All public declarations, signals, locals, arrays, and dictionaries are typed. No `:=` from Variant. Generated `.tscn` files are outputs of M13 only. No runtime scene generation.
9. **Silence, no-mic, reduced-motion, tap-replaces-drag, and `family_boundary_locked` are first-class paths.** Microphone PCM is analyzed in RAM and discarded; never persisted or uploaded.
10. **Subtitle / choice caps for first merge.** Preferred subtitle ≤ 22 CJK glyphs; hard cap **24** at `font_scale == 1.0` and **16** at `font_scale >= 1.25`; one rendered line; choice labels **3–8** CJK glyphs; at most 3 pills. `DialogueBeat.MAX_SUBTITLE_CHARS` and `BeatChoice.MAX_CHOICE_CHARS` are compile-time constants matching these hard caps so validators and UI share one number.

### 1.1 Dependency direction

```text
schema ← domain ← autoload
   ↑        ↑         ↑
   └──── data loaders ┘
schema ← audio / stage / interaction / ui ← MainDirector
schema + data contracts ← builders
all public contracts ← tests / QA

Forbidden:
  domain → autoload
  schema → Node
  audio → StoryRuntime / UI
  stage → interaction
  interaction → StoryRuntime / AudioStage / UI
  UI → StoryRuntime / AudioStage
  builder → runtime autoload identifiers
```

### 1.2 First-merge compile contract

M02 schemas/DTOs, M01 project/settings/bus layout, M04 `LedgerStore` API, M03 graph/`StoryRuntime` API, M05 audio API, M09 widget API stubs, and M06 stage API stubs land first. M13 then generates every `.tscn`. M14 boots them. A later module must compile against the signatures in §4 with **zero** parse errors, **zero** `untyped_declaration` errors, and **zero** unknown-bus references. Cross-module API edits are serialized M01–M05 tickets, never incidental patches.

---

## 2. Complete New Project Directory Tree

`[G]` = generated; one builder is the only writer. `Mxx` = exclusive owner in §3. `.import` / `.uid` sidecars stay beside their source and are not separately authored. `game/` starts empty of any outside project. Raw WAV masters, art sources, capture evidence, `.godot/`, and build products stay outside `res://`.

```text
/home/dianrobot/pkson/game/
├── project.godot                              # M01
├── export_presets.cfg                         # M01
├── default_bus_layout.tres                    # M01  (AUD-4 bus tree)
├── README.md                                  # M01
├── icon.svg                                   # M01
├── assets/
│   ├── audio/
│   │   ├── voices/                            # M05  curated OGG + voice_cast_index.json
│   │   ├── ambience/                          # M05
│   │   ├── sfx/                               # M05  tactile foley (AUD-4 name)
│   │   └── music/                             # M05  stems routed to MusicDuck
│   ├── fonts/
│   │   ├── lxgw_wenkai.ttf                    # M01
│   │   └── OFL.txt                            # M01
│   └── cinema/                                # M06  final runtime images/masks only
│       ├── shared/                            # noise, paper, icons
│       └── <stage_id>/
│           ├── 00_far.png
│           ├── 01_mid.png
│           ├── 02_hero.png
│           ├── 03_foreground.png
│           ├── 03_<prop>[_<state>|_shadow].png
│           ├── 06_<light>_mask.png
│           └── scene_layers.json
├── data/
│   ├── story/
│   │   ├── schema/                            # M12  versioned JSON Schemas
│   │   ├── events/                            # M12  authored <event_id>.json
│   │   ├── story_manifest.json                # M12
│   │   ├── stages/                            # M12  <stage_id>.json layer manifests
│   │   └── strings/
│   │       ├── zh_cn.json                     # M12  UI strings
│   │       └── story_zh_cn.json               # M12  line / choice / memory keys
│   ├── audio/
│   │   ├── voice_cast_index.json              # M12  packaged runtime copy
│   │   ├── audio_cues.json                    # M12
│   │   └── string_audio_links.json            # M12
│   ├── events/                                # M12 [G]  typed <event_id>.tres
│   └── story_manifest.tres                    # M12 [G]
├── scenes/
│   ├── main.tscn                              # M13 [G]  sole main scene
│   ├── stages/                                # M13 [G]
│   │   ├── scene_stage_25d.tscn
│   │   └── <stage_id>.tscn
│   ├── props/                                 # M13 [G]  tactile prop shells
│   └── ui/                                    # M13 [G]
│       ├── cinema_hud.tscn
│       ├── title_screen.tscn
│       ├── subtitle_bar.tscn
│       ├── choice_pills.tscn
│       ├── wechat_voice_bar.tscn
│       ├── keepsake_journal.tscn
│       └── quiet_pause_settings.tscn
├── scripts/
│   ├── schema/                                # M02
│   │   ├── narrative_types.gd
│   │   ├── implicit_profile.gd
│   │   ├── voice_cue.gd
│   │   ├── beat_choice.gd
│   │   ├── dialogue_beat.gd
│   │   ├── tactile_prop_action.gd
│   │   ├── branch_rule.gd
│   │   ├── scene_event_def.gd
│   │   ├── ledger_moment.gd
│   │   ├── warmth_ledger_state.gd
│   │   ├── story_manifest.gd
│   │   ├── scene_layer_def.gd
│   │   ├── scene_stage_def.gd
│   │   ├── gesture_sample.gd
│   │   ├── voice_note_view_state.gd
│   │   ├── audio_bus_names.gd
│   │   └── qa_control_state.gd
│   ├── domain/                                # M02 except ledger_store.gd (M04)
│   │   ├── implicit_profile_engine.gd         # M02
│   │   ├── interaction_gate.gd                # M02
│   │   ├── content_contract_validator.gd      # M02
│   │   ├── story_json_loader.gd               # M12
│   │   ├── audio_json_loader.gd               # M12
│   │   └── ledger_store.gd                    # M04
│   ├── core/                                  # M03
│   │   ├── branch_router.gd
│   │   ├── story_graph_engine.gd
│   │   └── main_director.gd
│   ├── autoload/
│   │   ├── app_settings.gd                    # M01
│   │   ├── audio_stage.gd                     # M05
│   │   └── story_runtime.gd                   # M03
│   ├── audio/                                 # M05
│   │   ├── voice_cast_resolver.gd
│   │   ├── voice_note_player.gd
│   │   ├── mic_input_monitor.gd
│   │   └── mic_envelope_analyzer.gd
│   ├── stage/                                 # M06
│   │   ├── scene_stage_25d.gd
│   │   ├── diorama_rig.gd
│   │   ├── scene_light_rig.gd
│   │   └── transition_controller.gd
│   ├── interaction/                           # M07
│   │   ├── tactile_prop_controller.gd
│   │   ├── gesture_normalizer.gd
│   │   └── gesture_driver.gd
│   ├── ui/
│   │   ├── cinema_hud.gd                      # M09
│   │   ├── ui_string_resolver.gd              # M12
│   │   ├── title_screen.gd                    # M10
│   │   ├── subtitle_bar.gd                    # M10
│   │   ├── choice_pills.gd                    # M10
│   │   ├── wechat_voice_bar.gd                # M11
│   │   ├── keepsake_journal.gd                # M11
│   │   ├── quiet_pause_settings.gd            # M11
│   │   └── qa_layout_probe.gd                 # M14
│   └── platform/
│       ├── lifecycle_guard.gd                 # M01
│       └── render_tier_manager.gd             # M01
├── shaders/                                   # M08  exactly six CanvasItem shaders
│   ├── canvas_atmos_film_vignette_grain.gdshader
│   ├── canvas_glass_rain_condensation.gdshader
│   ├── canvas_atmos_warm_steam.gdshader
│   ├── canvas_light_shaft.gdshader
│   ├── canvas_prop_response.gdshader
│   └── canvas_surface_paper_fiber.gdshader
├── tools/
│   ├── build_scenes.gd                        # M13
│   ├── parse_check.gd                         # M13
│   ├── scene_builders/                        # M13
│   │   ├── scene_packager.gd
│   │   ├── build_main.gd
│   │   ├── build_stages.gd
│   │   ├── build_props.gd
│   │   ├── build_cinema_hud.gd
│   │   └── build_ui.gd
│   └── qa/                                    # M14
│       ├── run_qa_gates.sh
│       ├── check_narrative_copy.py
│       ├── check_audio_integrity.py
│       ├── audit_live_audio_mix.py
│       ├── verify_branch_graph.py
│       ├── audit_visual_polish.py
│       └── verify_clean_exports.sh
└── tests/
    ├── run_all.gd                             # M14
    ├── qa_test_support.gd                     # M14
    ├── unit/
    │   ├── profile_and_schema_test.gd         # M02
    │   ├── branch_router_test.gd              # M03
    │   ├── ledger_store_test.gd               # M04
    │   ├── voice_cast_and_mic_test.gd         # M05
    │   ├── gesture_parity_test.gd             # M07
    │   ├── data_loader_test.gd                # M12
    │   └── ui_binding_test.gd                 # M09
    └── qa/
        ├── verify_branch_reachability.gd      # M14
        ├── verify_live_audio.gd               # M14
        ├── playtest_v9_live_gpu.gd            # M14
        └── capture_vertical_slice.gd          # M14
```

### 2.1 `project.godot` freeze (M01)

```ini
config_version=5

[application]
config/name="给明天留一份"
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")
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

[input_devices]
pointing/emulate_mouse_from_touch=true

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
environment/defaults/default_clear_color=Color(0.11, 0.10, 0.10, 1)
```

No `[physics] 3d/physics_engine` entry. No Jolt. Font import: `allow_system_fallback=false`.

### 2.2 AUD-4 bus tree freeze (M01 writes the `.tres`; M05 is the only runtime consumer)

```text
Master (bus 0)
├─ Music (bus 1)
│  └─ MusicDuck (bus 2)          # all music players route here
├─ Ambience (bus 3)
├─ SFX (bus 4)
├─ Voice_Close (bus 5)
├─ Voice_Diegetic (bus 6)
├─ UI (bus 7)
└─ MicCapture (bus 8, mute=true)
```

| Bus | Send | Base dB | Effects | Runtime rule |
|---|---|---:|---|---|
| `Master` | — | `0.0` | `AudioEffectHardLimiter` ceiling `-1.0 dB` | No player routes here |
| `Music` | `Master` | `-8.0` | Compressor sidechain=`Voice_Close` | User music slider; not a player target |
| `MusicDuck` | `Music` | `0.0` | none | All music players; script silence-window tween only |
| `Ambience` | `Master` | `-10.0` | Compressor sidechain=`Voice_Close` | Rain / room / kettle / dawn wind |
| `SFX` | `Master` | `-2.0` | none | Tactile foley |
| `Voice_Close` | `Master` | `-1.5` | HPF `75 Hz` | WeChat notes, intimate spoken beats; sidechain key |
| `Voice_Diegetic` | `Master` | `-3.0` | HPF `140 Hz` + compressor sidechain=`Voice_Close` | Radio, corridor, street, overheard |
| `UI` | `Master` | `-6.0` | none | Soft paper / click |
| `MicCapture` | `Master` | `0.0` | `AudioEffectCapture` `0.25 s`; **mute=true forever** | Mic only; never unmuted |

`VoiceCue.bus_name` may be only `&"Voice_Close"` or `&"Voice_Diegetic"`. Default: `&"Voice_Close"`. Mapping from older docs is load-time only and never stored:

| Incoming alias (reject at runtime after load) | Canonical AUD-4 bus |
|---|---|
| `VoiceClose`, `VoiceRoom`, `Voice` | `Voice_Close` |
| `VoiceStreet`, `Voice_Diegetic` | `Voice_Diegetic` |

`StoryJsonLoader` rewrites aliases while building `.tres` and emits a load error if any other bus string appears.

### 2.3 `main.tscn` tree freeze (M13 generates; M03 `MainDirector` is the root script)

```text
Main (Node) [main_director.gd]
├── LifecycleGuard (Node) [lifecycle_guard.gd]
├── RenderTierManager (Node) [render_tier_manager.gd]
├── StageHost (Node2D)
│   └── SceneStage25D (instance of res://scenes/stages/scene_stage_25d.tscn)
├── TactilePropController (Node) [tactile_prop_controller.gd]
└── CinemaHUD (CanvasLayer) [cinema_hud.gd]
    ├── TitleScreen
    ├── SubtitleBar
    ├── ChoicePills
    ├── WeChatVoiceBar
    ├── KeepsakeJournal
    └── QuietPauseSettings
```

`SceneStage25D` internal tree (M06 scripts, M13 packs):

```text
SceneStage25D (Node2D) [scene_stage_25d.gd]
├── DioramaRig (Node2D) [diorama_rig.gd]
│   └── ArtRoot (Node2D)
│       ├── FarPlate (Sprite2D)            # parallax group 0, 0–1 px
│       ├── MidPlate (Sprite2D)            # group 1, 1–2 px
│       ├── HeroRoot (Node2D)              # group 2, 2–4 px
│       │   └── <prop_id> (Area2D)         # Sprite2D + CollisionPolygon2D
│       ├── ForegroundPlate (Sprite2D)     # group 3, 4–8 px
│       └── LocalAtmosphere (Node2D)
├── LightRig (Node2D) [scene_light_rig.gd]
├── GlassAndWeather (Node2D)
│   ├── BackBufferCopy                     # RECT, before Glass
│   └── Glass (TextureRect)                # canvas_glass_rain_condensation
├── CinemaGrade (CanvasLayer, layer=10)
│   └── GrainVignette (ColorRect)          # mouse_filter = IGNORE
└── TransitionController (Node) [transition_controller.gd]
```

UI `CanvasLayer` is layer 30, always above grain. Design space is 1280×720.

---

## 3. Disjoint Parallel File Ownership Table

**Hard merge rule:** an owner edits only the files listed in its row. No “temporary shared edit”. Generated `.tscn` files are written only by M13; other modules supply builder specs as comments in their own scripts, never by hand-editing `.tscn`.

| ID | Exclusive files | Deliverable |
|---|---|---|
| **M01 · Project Bootstrap, AUD-4 Buses & AppSettings** | `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `README.md`, `icon.svg`, `assets/fonts/*`, `scripts/autoload/app_settings.gd`, `scripts/platform/*` | Boot config, AUD-4 bus layout, persisted settings, lifecycle/render tier. |
| **M02 · Domain Types & ImplicitProfile** | `scripts/schema/*`, `scripts/domain/implicit_profile_engine.gd`, `scripts/domain/interaction_gate.gd`, `scripts/domain/content_contract_validator.gd`, `tests/unit/profile_and_schema_test.gd` | Foundational Resources + DTOs, organic profile accumulation, irreversible boundary lock, unified hold/mic gate, copy-cap validator. Zero Node / SceneTree deps. |
| **M03 · StoryRuntime & BranchRouter** | `scripts/core/*`, `scripts/autoload/story_runtime.gd`, `tests/unit/branch_router_test.gd` | Pure graph/priority routing, sole composition root `MainDirector`, narrative command surface. Calls M04 `LedgerStore`; never writes save files itself. |
| **M04 · WarmthLedger & Atomic Save** | `scripts/domain/ledger_store.gd`, `tests/unit/ledger_store_test.gd` | Atomic `.tmp → rename_absolute`, corrupt quarantine, memory-only mode, `FORBIDDEN_TELEMETRY_KEYS` rejection, zero-residue `remove_moment` prop rollback. |
| **M05 · AudioStage 6-Bus, VoiceNotePlayer & Mic Presence** | `scripts/autoload/audio_stage.gd`, `scripts/audio/*`, `assets/audio/**/*`, `tests/unit/voice_cast_and_mic_test.gd` | AUD-4 routing, deterministic casting, WeChat transport, ambience/music/SFX, lazy opt-in local mic, Dummy-driver timing. Never owns narrative progression. |
| **M06 · SceneStage25D Multi-Plane Camera/Parallax** | `scripts/stage/*`, `assets/cinema/**/*` | Four-plane `DioramaRig`, 2D virtual camera, one look authority, prop registration, one-snapshot transitions. No interaction routing, no HUD. |
| **M07 · TactilePropController Gestures** | `scripts/interaction/*`, `tests/unit/gesture_parity_test.gd` | Wipe / pour / peel / hold / place / flip; mouse+touch+keyboard parity; no narrative mutation. |
| **M08 · Six CanvasItem Shaders** | `shaders/*` (exactly the six files in §2) | Compatibility-safe bounded effects; one glass pass; no gameplay state. |
| **M09 · CinemaHUD Composition** | `scripts/ui/cinema_hud.gd`, `tests/unit/ui_binding_test.gd` | HUD signal fan-out, stable QA groups, widget show/hide. Never contains widget internals. |
| **M10 · Title, Single-Line Subtitle & ChoicePills** | `scripts/ui/title_screen.gd`, `scripts/ui/subtitle_bar.gd`, `scripts/ui/choice_pills.gd` | Title enter/continue; one replacing subtitle; ≤3 action pills. |
| **M11 · WeChatVoiceBar, KeepsakeJournal & QuietPauseSettings** | `scripts/ui/wechat_voice_bar.gd`, `scripts/ui/keepsake_journal.gd`, `scripts/ui/quiet_pause_settings.gd` | Voice-note card, keepsake list, pause/settings sheet. Emit requests only. |
| **M12 · JSON Story & String Tables** | `data/story/**/*`, `data/audio/*`, `data/events/*`, `data/story_manifest.tres`, `scripts/domain/story_json_loader.gd`, `scripts/domain/audio_json_loader.gd`, `scripts/ui/ui_string_resolver.gd`, `tests/unit/data_loader_test.gd` | Validate JSON once, rewrite bus aliases, emit typed `.tres` via M13 helpers, resolve every visible string. |
| **M13 · Build-Time SceneTree Builders (godogen)** | `tools/build_scenes.gd`, `tools/parse_check.gd`, `tools/scene_builders/*` | Sole writer of every generated `.tscn`. Owner chain, pack-count check, script-before-export, local transforms, leaf-before-parent. No runtime logic. |
| **M14 · Headless + RTX 3070 Vulkan QA Suite** | `tests/run_all.gd`, `tests/qa_test_support.gd`, `tests/qa/*`, `tools/qa/*`, `scripts/ui/qa_layout_probe.gd` | Public-API tests, branch reachability, real mixed PCM, real `main.tscn` RTX 3070 frames, export checks. No product-code workaround for a failing gate. |

M10 and M11 do not own `.tscn` files; M13 generates those scenes from the widget `class_name` contracts. M09 instantiates the generated widgets; it does not reimplement them.

---

## 4. Frozen Interface Signatures

These are the only cross-module public calls and signals. Implementations may add private helpers. Foundational Resource fields remain those in `00_GODOT_DATA_SCHEMAS_AND_ARCH.md` §2, with the bus-name and character-cap freezes in §1. Snapshot returns are `duplicate_deep()` copies.

Every `class_name` below is globally unique. Autoload scripts use the autoload node name as the global identifier; they still declare `class_name` matching that name so typed references compile after `--import`.

### 4.1 M02 — schemas, DTOs, profile engine

Foundational enums in `narrative_types.gd` stay unchanged. Add:

```gdscript
# res://scripts/schema/narrative_types.gd  (additions only)
enum GestureVerb { WIPE, POUR, PEEL, HOLD, PLACE, FLIP }
enum GesturePhase { BEGAN, CHANGED, ENDED, CANCELLED }
enum VoiceTransport { IDLE, PLAYING, PAUSED, FINISHED }
enum QAMode { NONE, SMOKE, CAPTURE }
```

```gdscript
# res://scripts/schema/audio_bus_names.gd
class_name AudioBusNames
extends RefCounted

const MASTER: StringName = &"Master"
const MUSIC: StringName = &"Music"
const MUSIC_DUCK: StringName = &"MusicDuck"
const AMBIENCE: StringName = &"Ambience"
const SFX: StringName = &"SFX"
const VOICE_CLOSE: StringName = &"Voice_Close"
const VOICE_DIEGETIC: StringName = &"Voice_Diegetic"
const UI: StringName = &"UI"
const MIC_CAPTURE: StringName = &"MicCapture"

static func is_voice_bus(bus_name: StringName) -> bool:
	return bus_name == VOICE_CLOSE or bus_name == VOICE_DIEGETIC

static func canonicalize_voice_bus(bus_name: StringName) -> StringName:
	if bus_name == VOICE_CLOSE or bus_name == &"VoiceClose" or bus_name == &"VoiceRoom" or bus_name == &"Voice":
		return VOICE_CLOSE
	if bus_name == VOICE_DIEGETIC or bus_name == &"VoiceStreet":
		return VOICE_DIEGETIC
	return &""
```

```gdscript
# res://scripts/schema/voice_cue.gd  — bus field freeze
@export var bus_name: StringName = AudioBusNames.VOICE_CLOSE
```

```gdscript
# res://scripts/schema/dialogue_beat.gd
const MAX_SUBTITLE_CHARS: int = 24
const MAX_SUBTITLE_CHARS_LARGE: int = 16

# res://scripts/schema/beat_choice.gd
const MIN_CHOICE_CHARS: int = 3
const MAX_CHOICE_CHARS: int = 8
```

```gdscript
# res://scripts/schema/gesture_sample.gd
class_name GestureSample
extends Resource

@export var sequence_id: int = 0
@export var source_id: int = 0
@export var phase: NarrativeTypes.GesturePhase = NarrativeTypes.GesturePhase.BEGAN
@export var position: Vector2 = Vector2.ZERO
@export var previous_position: Vector2 = Vector2.ZERO
@export var delta_sec: float = 0.0
@export var pressure: float = 1.0
```

```gdscript
# res://scripts/schema/voice_note_view_state.gd
class_name VoiceNoteViewState
extends Resource

@export var cue_id: StringName = &""
@export var transport: NarrativeTypes.VoiceTransport = NarrativeTypes.VoiceTransport.IDLE
@export var position_sec: float = 0.0
@export var duration_sec: float = 0.0
@export var waveform: PackedFloat32Array = PackedFloat32Array()
@export var elapsed_label_key: StringName = &"voice_elapsed"
```

```gdscript
# res://scripts/schema/qa_control_state.gd
class_name QAControlState
extends Resource

@export var control_id: StringName = &""
@export var group_id: StringName = &""
@export var text_key: StringName = &""
@export var rendered_text: String = ""
@export var global_rect: Rect2 = Rect2()
@export var line_count: int = 0
@export var visible_line_count: int = 0
@export var interactive: bool = false
```

```gdscript
# res://scripts/schema/story_manifest.gd
class_name StoryManifest
extends Resource

@export var schema_version: int = 1
@export var start_event_id: StringName = &""
@export var finale_event_id: StringName = &""
@export var events: Array[SceneEventDef] = []
```

```gdscript
# res://scripts/domain/implicit_profile_engine.gd
class_name ImplicitProfileEngine
extends RefCounted

signal profile_updated(profile: ImplicitProfile)

func reset(seed_value: int = 104729) -> void
func apply_choice(choice: BeatChoice) -> void
func apply_action(action: TactilePropAction) -> void
func snapshot() -> ImplicitProfile
```

```gdscript
# res://scripts/domain/interaction_gate.gd
class_name InteractionGate
extends RefCounted

signal progress_changed(progress: float)
signal completed()

func configure(threshold_db: float, sustain_sec: float, hold_fallback_sec: float) -> void
func submit_hold(delta_sec: float, held: bool) -> void
func submit_mic(level_db: float, active_sec: float) -> void
func reset() -> void
```

```gdscript
# res://scripts/domain/content_contract_validator.gd
class_name ContentContractValidator
extends RefCounted

func validate_manifest(manifest: StoryManifest) -> Array[String]
func validate_event(event: SceneEventDef) -> Array[String]
```

`StoryRuntime` applies a choice/action exactly once. Gesture cancel emits no consequence. `InteractionGate.completed` is one-shot until `reset()`. Hold and microphone feed the same gate.

`ImplicitProfile` methods stay exactly as in the Stage 1 schema: `apply_pillar_delta`, `add_track_weight`, `lock_family_boundary`, `set_flag`, `set_boundary`, `has_flag`, `has_boundary`, `to_dict`, `from_dict`.

### 4.2 M03 — BranchRouter, StoryGraphEngine, StoryRuntime, MainDirector

```gdscript
# res://scripts/core/branch_router.gd
class_name BranchRouter
extends RefCounted

func select_next(event: SceneEventDef, state: WarmthLedgerState) -> StringName
func matches(rule: BranchRule, state: WarmthLedgerState) -> bool
```

```gdscript
# res://scripts/core/story_graph_engine.gd
class_name StoryGraphEngine
extends RefCounted

func configure(manifest: StoryManifest) -> void
func start(run_mode: NarrativeTypes.RunMode) -> SceneEventDef
func event(event_id: StringName) -> SceneEventDef
func playable_beats(event: SceneEventDef, profile: ImplicitProfile) -> Array[DialogueBeat]
func next_event(current: SceneEventDef, state: WarmthLedgerState) -> SceneEventDef
func can_finish(event: SceneEventDef, completed_actions: Array[StringName]) -> bool
```

```gdscript
# res://scripts/autoload/story_runtime.gd
# Autoload name: StoryRuntime
class_name StoryRuntime
extends Node

signal event_entered(event: SceneEventDef)
signal beat_started(beat: DialogueBeat)
signal tactile_resolved(action: TactilePropAction)
signal ledger_updated(state: WarmthLedgerState)
signal journey_ended(state: WarmthLedgerState)

func configure(manifest: StoryManifest, store: LedgerStore) -> void
func start_new(run_mode: NarrativeTypes.RunMode, cast_seed: int = 104729) -> void
func continue_saved(slot_id: StringName = &"slot_1") -> bool
func has_save(slot_id: StringName = &"slot_1") -> bool
func snapshot() -> WarmthLedgerState
func submit_choice(choice_id: StringName) -> void
func submit_prop_action(action_id: StringName) -> void
func submit_voice_response(beat_id: StringName) -> void
func advance_beat() -> void
func finish_current_event() -> void
func delete_moment(moment_id: StringName) -> void
func prepare_shutdown() -> void
```

```gdscript
# res://scripts/core/main_director.gd
class_name MainDirector
extends Node

signal shutdown_completed()

func bootstrap() -> void
func prepare_shutdown() -> void
func run_smoke_test(shot_path: String) -> void
func run_qa_mode(mode: NarrativeTypes.QAMode, options: Dictionary) -> void
```

`BranchRouter` sorts a copied rule list by descending `priority`; authored array order is the stable tie-break. Empty or unmatched rules are a content error. `family_boundary_locked == true` hard-blocks any `SceneEventDef.is_family_reconcile_prompt`. `MainDirector` handles `--smoke-test`, `--smoke-shot <absolute-path>`, `--memory-only`, `--force-mic-unavailable`, `--font-scale <float>`. It never puts narrative rules in UI or stage code.

`submit_*` resolves IDs against the active event, asks M04 to save, then emits. Repeated IDs are idempotent inside the active beat/event.

### 4.3 M04 — LedgerStore

```gdscript
# res://scripts/domain/ledger_store.gd
class_name LedgerStore
extends RefCounted

func configure(base_dir: String, memory_only: bool) -> void
func has_save(slot_id: StringName) -> bool
func load_state(slot_id: StringName) -> WarmthLedgerState
func save_state(state: WarmthLedgerState) -> Error
func delete_save(slot_id: StringName) -> Error
func export_notes(slot_id: StringName) -> Error
```

Save path: write `<slot>.json.tmp`, then `DirAccess.rename_absolute` onto `<slot>.json`. Power-loss recovery reads a leftover `.tmp` only if the primary file is missing or corrupt; corrupt files are quarantined as `<slot>.json.corrupt.<unix>`. Memory-only tests never touch `user://`. Save JSON recursively rejects `WarmthLedgerState.FORBIDDEN_TELEMETRY_KEYS`. `delete_moment` on `StoryRuntime` calls `WarmthLedgerState.remove_moment()` then `LedgerStore.save_state()` before `ledger_updated`.

### 4.4 M01 — AppSettings

```gdscript
# res://scripts/autoload/app_settings.gd
# Autoload name: AppSettings
class_name AppSettings
extends Node

signal settings_updated(snapshot: Dictionary)

func snapshot() -> Dictionary
func apply_patch(patch: Dictionary) -> void
func prepare_shutdown() -> void
```

Frozen snapshot keys (absent patch keys mean unchanged):

```text
master_linear: float     # 0..1, squared before AudioServer
music_linear: float
ambience_linear: float
sfx_linear: float
voice_linear: float      # scales Voice_Close and Voice_Diegetic, keep 1.5 dB gap
ui_linear: float
mic_enabled: bool
mic_forced_unavailable: bool
tap_replace_drag: bool
reduced_motion: bool
captions_enabled: bool
font_scale: float        # clamp 1.0..1.35
render_tier_override: int
fullscreen: bool
```

Slider `0.0` calls `AudioServer.set_bus_mute(idx, true)`; never write `-inf` dB. `mic_forced_unavailable` overrides opt-in for QA without erasing the saved preference. Settings persist to `user://settings.json`, separate from story slots.

### 4.5 M05 — AudioStage, VoiceNotePlayer, microphone

```gdscript
# res://scripts/audio/voice_cast_resolver.gd
class_name VoiceCastResolver
extends RefCounted

func configure(cast_index: Dictionary) -> void
func resolve(cue: VoiceCue, dialect: NarrativeTypes.DialectAffinity, cast_seed: int) -> AudioStream
func resolved_path(cue: VoiceCue, dialect: NarrativeTypes.DialectAffinity, cast_seed: int) -> String
```

```gdscript
# res://scripts/audio/voice_note_player.gd
class_name VoiceNotePlayer
extends Node

signal state_changed(state: VoiceNoteViewState)

func play(cue: VoiceCue, dialect: NarrativeTypes.DialectAffinity, cast_seed: int) -> void
func pause() -> void
func resume() -> void
func replay() -> void
func seek_and_hold(position_sec: float) -> void
func stop() -> void
func state() -> VoiceNoteViewState
```

```gdscript
# res://scripts/audio/mic_envelope_analyzer.gd
class_name MicEnvelopeAnalyzer
extends RefCounted

func configure(threshold_db: float, sustain_sec: float) -> void
func process_frames(frames: PackedVector2Array, delta_sec: float) -> void
func level_db() -> float
func active_sec() -> float
func reset() -> void
```

```gdscript
# res://scripts/audio/mic_input_monitor.gd
class_name MicInputMonitor
extends Node

signal presence_updated(level_db: float, active_sec: float)

func configure(enabled: bool, forced_unavailable: bool, threshold_db: float, sustain_sec: float) -> void
func stop_and_release() -> void
```

```gdscript
# res://scripts/autoload/audio_stage.gd
# Autoload name: AudioStage
class_name AudioStage
extends Node

signal voice_started(cue: VoiceCue, duration_sec: float)
signal voice_finished(cue_id: StringName)
signal voice_state_changed(state: VoiceNoteViewState)
signal mic_presence_updated(level_db: float, active_sec: float)

func configure(cast_index: Dictionary, audio_cues: Dictionary) -> void
func apply_settings(snapshot: Dictionary) -> void
func play_voice(cue: VoiceCue, dialect: NarrativeTypes.DialectAffinity, cast_seed: int) -> void
func pause_voice() -> void
func resume_voice() -> void
func replay_voice() -> void
func hold_voice_at(position_sec: float) -> void
func stop_voice() -> void
func play_sfx(sfx_id: StringName) -> void
func play_ui(sfx_id: StringName) -> void
func set_scene_sound(ambience_id: StringName, stem_level: int) -> void
func begin_silence_window(duration_sec: float) -> void
func configure_mic(action: TactilePropAction) -> void
func configure_mic_for_beat(beat: DialogueBeat) -> void
func stop_mic() -> void
func prepare_shutdown() -> void
```

Routing rules:

- WeChat / intimate spoken beats → `VoiceNotePlayer` on `Voice_Close`.
- Radio, corridor, street, overheard → `Voice_Diegetic`.
- Tactile foley → `SFX`. Music stems → `MusicDuck`. UI clicks → `UI`. Ambience beds → `Ambience`.
- No `AudioStreamPlayer.bus = "Master"`.
- New cue fades the previous over `60 ms`. `Voice_Close` is the sidechain key for `Music`, `Ambience`, and `Voice_Diegetic`.
- `begin_silence_window` tweens `MusicDuck` to `-12 dB` over `250 ms` for `2.5–4.0 s`, then back over `400 ms`.
- Hold-to-listen: press → `pause_voice` / `hold_voice_at`; release → `resume_voice`. UI never creates an `AudioStreamPlayer`.
- Dummy driver still emits `voice_started` / `voice_finished` from stream duration and monotonic frames.
- Mic: instantiate `AudioStreamMicrophone` only when `mic_enabled` and driver ≠ `"Dummy"` and not `mic_forced_unavailable`. Capture bus stays muted. Frames discarded every 50 ms.

### 4.6 M06 — SceneStage25D, DioramaRig, transitions

```gdscript
# res://scripts/schema/scene_layer_def.gd
class_name SceneLayerDef
extends Resource

@export var layer_id: StringName = &""
@export var texture_path: String = ""
@export var design_rect: Rect2 = Rect2()
@export var pivot: Vector2 = Vector2.ZERO
@export var parallax_group: int = 0 # 0 far, 1 mid, 2 hero, 3 foreground
@export var z_order: int = 0
@export var hit_polygon: PackedVector2Array = PackedVector2Array()
@export var prop_id: StringName = &""
@export var state_paths: Dictionary[StringName, String] = {}
@export var mask_path: String = ""
```

```gdscript
# res://scripts/schema/scene_stage_def.gd
class_name SceneStageDef
extends Resource

@export var stage_id: StringName = &""
@export var layers: Array[SceneLayerDef] = []
@export var camera_cues: Dictionary[StringName, Transform2D] = {}
@export var look_parameters: Dictionary = {}
```

```gdscript
# res://scripts/stage/diorama_rig.gd
class_name DioramaRig
extends Node2D

func set_pointer_normal(normalized_position: Vector2) -> void
func set_reduced_motion(enabled: bool) -> void
func freeze_for_gesture(frozen: bool) -> void
func set_camera_pose(pose: Transform2D, immediate: bool = false) -> void
func art_root() -> Node2D
```

```gdscript
# res://scripts/stage/scene_light_rig.gd
class_name SceneLightRig
extends Node2D

func apply_look(mood: NarrativeTypes.LightingMood, parameters: Dictionary) -> void
func set_reduced_motion(enabled: bool) -> void
```

```gdscript
# res://scripts/stage/scene_stage_25d.gd
class_name SceneStage25D
extends Node2D

signal prop_ready(prop_id: StringName, hit_area: Area2D, visual: CanvasItem)
signal transition_finished()

func load_stage(definition: SceneStageDef, saved_states: Dictionary[StringName, StringName]) -> void
func set_camera_cue(cue_id: StringName, immediate: bool = false) -> void
func apply_stage_cue(cue_id: StringName) -> void
func set_prop_state(prop_id: StringName, state_name: StringName) -> void
func set_interaction_enabled(enabled: bool) -> void
func transition_to(next: SceneStageDef, next_states: Dictionary[StringName, StringName], reduced_motion: bool) -> void
func prepare_shutdown() -> void
```

```gdscript
# res://scripts/stage/transition_controller.gd
class_name TransitionController
extends Node

signal finished()

func play(from_root: Node2D, to_root: Node2D, reduced_motion: bool) -> void
func cancel_and_finish() -> void
```

Four parallax groups only. Max drift at 1280×720: `1 / 2 / 4 / 8` px. Smoothing: `value = lerp(value, target, 1.0 - exp(-8.0 * delta))`. 3% overscan. Hit polygons are children of `ArtRoot`. Parallax freezes while a gesture owns a prop. Transitions use one outgoing snapshot; zero dual live SubViewports. Stage never emits narrative completion.

### 4.7 M07 — TactilePropController

```gdscript
# res://scripts/interaction/gesture_normalizer.gd
class_name GestureNormalizer
extends RefCounted

func pointer_sample(event: InputEvent, art_root: Node2D) -> GestureSample
func accessibility_sample(prop_id: StringName, phase: NarrativeTypes.GesturePhase, delta_sec: float) -> GestureSample
```

```gdscript
# res://scripts/interaction/gesture_driver.gd
class_name GestureDriver
extends RefCounted

signal progress_changed(action_id: StringName, progress: float)
signal completed(action_id: StringName)
signal cancelled(action_id: StringName)

func begin(action: TactilePropAction, sample: GestureSample) -> void
func update(sample: GestureSample) -> void
func cancel() -> void
```

```gdscript
# res://scripts/interaction/tactile_prop_controller.gd
class_name TactilePropController
extends Node

signal action_progressed(action_id: StringName, progress: float)
signal action_completed(action_id: StringName)
signal action_cancelled(action_id: StringName)
signal hint_requested(action: TactilePropAction)

func bind_stage(stage: SceneStage25D) -> void
func configure_actions(actions: Array[TactilePropAction]) -> void
func set_accessibility(tap_replace_drag: bool, reduced_motion: bool) -> void
func set_enabled(enabled: bool) -> void
func submit_hold(action_id: StringName, delta_sec: float, held: bool) -> void
func submit_mic(level_db: float, active_sec: float) -> void
func cancel_active() -> void
func prepare_shutdown() -> void
```

Verb map: `DRAG_WIPE → WIPE`, `SLIDE_OPEN → PEEL`, `TAP_TOUCH → PLACE` or `FLIP` as authored, `HOLD_WARMTH → HOLD`, `VOICE_OR_HOLD → HOLD` through `InteractionGate`. `POUR` is a directed drag. Mouse and touch share `GestureSample`. First active source owns the sequence. `tap_replace_drag` completes through the same `action_completed` signal. Emulated mouse-after-touch must not double-submit. Touch padding `+16 px`; Android edge guard `24 px`.

### 4.8 M09 / M10 / M11 — Cinema UI

```gdscript
# res://scripts/ui/cinema_hud.gd
class_name CinemaHUD
extends CanvasLayer

signal advance_requested()
signal choice_requested(choice_id: StringName)
signal voice_play_requested()
signal voice_pause_requested()
signal voice_resume_requested()
signal voice_replay_requested()
signal voice_hold_requested(position_sec: float)
signal start_requested()
signal continue_requested()
signal journal_delete_requested(moment_id: StringName)
signal journal_echo_requested(cue_id: StringName)
signal settings_patch_requested(patch: Dictionary)
signal pause_changed(paused: bool)

func show_title(can_continue: bool) -> void
func show_event(event: SceneEventDef) -> void
func show_beat(beat: DialogueBeat, resolved_text: String) -> void
func clear_subtitle() -> void
func show_choices(choices: Array[BeatChoice], resolved_labels: Array[String]) -> void
func hide_choices() -> void
func show_voice(state: VoiceNoteViewState) -> void
func update_voice(state: VoiceNoteViewState) -> void
func hide_voice() -> void
func show_journal(state: WarmthLedgerState, resolved_moments: Array[String]) -> void
func show_settings(snapshot: Dictionary) -> void
func apply_settings(snapshot: Dictionary) -> void
func qa_controls() -> Array[QAControlState]
```

```gdscript
# res://scripts/ui/title_screen.gd
class_name TitleScreen
extends Control

signal start_requested()
signal continue_requested()

func render(can_continue: bool, title_text: String, enter_text: String, continue_text: String) -> void
```

```gdscript
# res://scripts/ui/subtitle_bar.gd
class_name SubtitleBar
extends Control

func show_line(resolved_text: String, speaker_text: String, reduced_motion: bool) -> void
func clear(reduced_motion: bool) -> void
```

```gdscript
# res://scripts/ui/choice_pills.gd
class_name ChoicePills
extends Control

signal choice_requested(choice_id: StringName)

func present(choices: Array[BeatChoice], resolved_labels: Array[String], reduced_motion: bool) -> void
func dismiss(reduced_motion: bool) -> void
```

```gdscript
# res://scripts/ui/wechat_voice_bar.gd
class_name WeChatVoiceBar
extends Control

signal play_requested()
signal pause_requested()
signal resume_requested()
signal replay_requested()
signal hold_requested(position_sec: float)

func render(state: VoiceNoteViewState, reduced_motion: bool) -> void
```

```gdscript
# res://scripts/ui/keepsake_journal.gd
class_name KeepsakeJournal
extends Control

signal close_requested()
signal delete_requested(moment_id: StringName)
signal echo_requested(cue_id: StringName)

func render(state: WarmthLedgerState, resolved_moments: Array[String]) -> void
```

```gdscript
# res://scripts/ui/quiet_pause_settings.gd
class_name QuietPauseSettings
extends Control

signal close_requested()
signal patch_requested(patch: Dictionary)

func render(snapshot: Dictionary) -> void
```

HUD registers visible controls in groups `qa_subtitle`, `qa_choice`, `qa_modal`, `qa_hud`. Decorative Controls use `MOUSE_FILTER_IGNORE`. Subtitles replace; they never enqueue. At most one subtitle, at most three pills, zero persistent tutorial. Title shows only the warm frame, 《给明天留一份》, 「进入」, and 「继续」 when a save exists. `RichTextLabel` revealers set `visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING`.

### 4.9 M12 — JSON loaders and string resolution

```gdscript
# res://scripts/domain/story_json_loader.gd
class_name StoryJsonLoader
extends RefCounted

func load_manifest(json_path: String) -> StoryManifest
func load_event(json_path: String) -> SceneEventDef
func load_stage_definition(json_path: String) -> SceneStageDef
func export_resources(manifest: StoryManifest, output_dir: String) -> Error
```

```gdscript
# res://scripts/domain/audio_json_loader.gd
class_name AudioJsonLoader
extends RefCounted

func load_cast_index(json_path: String) -> Dictionary
func load_audio_cues(json_path: String) -> Dictionary
```

```gdscript
# res://scripts/ui/ui_string_resolver.gd
class_name UIStringResolver
extends RefCounted

func configure(tables: Array[Dictionary]) -> void
func text(key: StringName) -> String
func event_text(event: SceneEventDef, beat: DialogueBeat) -> String
func choice_text(choice: BeatChoice) -> String
func moment_text(moment: LedgerMoment) -> String
```

Authored JSON uses `line_key`, `choice_key`, `memory_key`. Generation copies resolved Chinese into `line_text`, `label_text`, `ledger_memory_text` so Resource validators can count glyphs; runtime display still goes through `UIStringResolver`. Missing/duplicate keys, unknown enums, invalid UTF-8, non-finite numbers, path traversal, or illegal bus names fail with file/key context. No fallback that renders the raw key. `AudioJsonLoader` top-level keys: `voices`, `roles`, `characters`, `ambience`, `sfx`, `music`.

### 4.10 M08 — six CanvasItem shaders

All six files begin with `shader_type canvas_item;`. Stage builds materials. Shaders do not load resources or emit gameplay signals.

| File | Required uniforms / constraints |
|---|---|
| `canvas_atmos_film_vignette_grain.gdshader` | `vignette_strength: hint_range(0.0, 0.16)`, `grain_amount: hint_range(0.0, 0.012)`, `motion_enabled: bool`, `grain_seed: float`; zero neighbor/screen samples; UI excluded |
| `canvas_glass_rain_condensation.gdshader` | `screen_texture: hint_screen_texture, filter_linear_mipmap, repeat_disable`, `wipe_mask: filter_linear, repeat_disable`, `rain_amount: hint_range(0.0, 1.0)`, `refraction_px: hint_range(0.0, 4.0)`, `fog_amount: hint_range(0.0, 1.0)`; one bounded glass-rect screen read |
| `canvas_atmos_warm_steam.gdshader` | `steam_amount: float`, `steam_tint: source_color`, `motion_enabled: bool`; ≤2 local emitters, 2–3 noise octaves |
| `canvas_light_shaft.gdshader` | `beam_mask: sampler2D`, `beam_strength: float`, `beam_tint: source_color`, `motion_enabled: bool`; authored mask only |
| `canvas_prop_response.gdshader` | `response_mask: sampler2D`, `response_amount: float`, `response_tint: source_color`; one highlighted prop |
| `canvas_surface_paper_fiber.gdshader` | `fiber_tex: sampler2D`, `fiber_strength: float`; static tile, no screen read |

### 4.11 M13 — godogen SceneTree builders

```gdscript
# res://tools/build_scenes.gd
# extends SceneTree
# No autoload identifiers. Run:
#   godot --headless --path game --script res://tools/build_scenes.gd

func _initialize() -> void
func build_all() -> Error
func pack_and_save(root: Node, path: String) -> Error
func set_owner_recursive(node: Node, scene_root: Node) -> void
func count_nodes(node: Node) -> int
```

```gdscript
# res://tools/parse_check.gd
# extends SceneTree
func _initialize() -> void
```

Build order: schema/data resources → prop leaves → six UI leaves → stage leaves → `CinemaHUD` → `main.tscn`. Use `load()`, never `preload()`, for scenes generated later in the same run. `set_script()` before `@export` assignment. Recurse owners only when `scene_file_path` is empty. After pack, `instantiate()` and require exact node-count equality before `ResourceSaver.save()`. Any save/count/path error exits non-zero. Builders never call `look_at()` or read `global_position`.

### 4.12 M14 — QA entrypoints

```gdscript
# Every SceneTree test/capture runner
func _initialize() -> void
func run() -> void
func write_report(path: String, gate_id: String, verdict: String, metrics: Dictionary) -> Error
```

Canonical invocations (always wrap Godot in `timeout`; grep logs; require `assertions_passed >= 1` and `assertions_failed == 0`):

```bash
timeout 120 godot --headless --path game --import
timeout 60 godot --headless --path game --script res://tools/parse_check.gd
timeout 60 godot --headless --path game --script res://../.agents/skills/godot-gdscript/assets/check_scripts_compile.gd
timeout 60 godot --headless --path game --script res://../.agents/skills/godot-audio/assets/check_audio_buses.gd
timeout 90 godot --headless --path game --script res://tests/run_all.gd

VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
xvfb-run -a -s "-screen 0 1280x720x24" \
timeout 180 godot --path game --rendering-driver vulkan --audio-driver Dummy \
  --script res://tests/qa/playtest_v9_live_gpu.gd -- \
  --out-dir ../build/reboot_v9/qa/gallery --stage S3

VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/nvidia_icd.json \
xvfb-run -a -s "-screen 0 1280x720x24" \
timeout 180 godot --path game --rendering-driver vulkan \
  --write-movie ../build/reboot_v9/qa/audio_probe/frame.png \
  --fixed-fps 30 --quit-after 900 \
  --script res://tests/qa/verify_live_audio.gd
```

GPU runners assert non-headless, NVIDIA adapter, non-`llvmpipe`/`lavapipe`, exact 1280×720, and boot real `res://scenes/main.tscn`. Live audio logs must name AUD-4 buses (`Voice_Close` / `Voice_Diegetic` / `Ambience` / `SFX`), never legacy `Voice`. `--headless` and Xvfb+OpenGL3 (`llvmpipe`) are forbidden for visual gates. Reports use envelope `pkson.reboot_v9.qa_gate_report.v1` with `git_head_sha`, `git_dirty`, UTC time, command, artifacts. Required Stage 2–3 verdicts are binary `PASS` / `FAIL`.

`check_audio_buses.gd` must see only AUD-4 names. Any remaining `BGM` / `Foley` / `VoiceClose` / `VoiceRoom` / `VoiceStreet` string in `game/` is a first-merge fail.

---

## 5. Integration Signal Flow and Timing Invariants

```text
TitleScreen.start_requested / continue_requested
  → CinemaHUD → MainDirector → StoryRuntime.start_new / continue_saved

StoryRuntime.event_entered
  → MainDirector → SceneStage25D.load_stage
                 → TactilePropController.configure_actions
                 → AudioStage.set_scene_sound
                 → CinemaHUD.show_event

StoryRuntime.beat_started
  → MainDirector → AudioStage.play_voice          # bus from VoiceCue.bus_name
                 → SceneStage25D.set_camera_cue / apply_stage_cue
                 → CinemaHUD.show_beat / show_choices / show_voice

AudioStage.voice_state_changed → MainDirector → CinemaHUD.update_voice
AudioStage.voice_finished      → MainDirector → StoryRuntime.advance_beat
                                 # linear voice-backed beats only

CinemaHUD.choice_requested → MainDirector → StoryRuntime.submit_choice
TactilePropController.action_completed → MainDirector → StoryRuntime.submit_prop_action
StoryRuntime.tactile_resolved → MainDirector → SceneStage25D.set_prop_state
                                             → AudioStage.play_sfx
StoryRuntime.ledger_updated → MainDirector → CinemaHUD snapshot projection

AudioStage.mic_presence_updated
  → MainDirector → TactilePropController.submit_mic
                 → or StoryRuntime.submit_voice_response(beat_id)

CinemaHUD.settings_patch_requested → MainDirector → AppSettings.apply_patch
AppSettings.settings_updated → MainDirector → AudioStage.apply_settings
                                            → DioramaRig.set_reduced_motion
                                            → CinemaHUD.apply_settings
                                            → TactilePropController.set_accessibility
```

1. `StoryRuntime.configure(manifest, store)` runs before `start_new` / `continue_saved`. M01 injects `LedgerStore`; M12 supplies the manifest.
2. Entering an event binds actions before enabling input. Saved prop states apply before `prop_ready` registration completes.
3. `voice_finished` advances only a linear voice-backed beat. It never auto-selects a choice, never completes a tactile action, and never skips required silence. Pausing voice cannot advance the beat.
4. Mic-capable beats connect presence to the same one-shot `InteractionGate`. Completion calls `submit_voice_response(beat_id)` exactly once. Hold/tap remains available with zero error popup when the mic is absent.
5. Transitions disable interaction first and re-enable only after `transition_finished` and new-action binding. `MainDirector` resolves action IDs only against the active event.
6. Every node with timers, tweens, audio, or mic implements idempotent `prepare_shutdown()`, reached from `MainDirector` and the three autoloads.
7. Rendering and input share 1280×720 logical coordinates. QA reads live `Control.global_rect`, line counts, groups, and overlap.

---

## 6. Merge and Acceptance Contract

- **First merge:** M02 schemas/DTOs, M01 project/AUD-4 buses/settings, M04 ledger API, M03 graph/`StoryRuntime` API, M05 audio API, M09–M11 widget stubs, M06 stage stubs. M13 generates scene shells. M14 boots them.
- **Compile gate:** `check_scripts_compile.gd` reports `broken: 0`. `check_audio_buses.gd` reports `unknown bus references: 0`. `untyped_declaration` remains Error.
- **No integration conflicts:** M03 owns orchestration; M13 owns generated scenes; M09 owns HUD fan-out. Module owners do not patch another module to make their branch compile.
- **Unit isolation:** domain tests instantiate `RefCounted` classes directly. Node tests instantiate generated scenes through public `render` / `configure` and capture signals.
- **Stage 2 exit:** clean import/parse, autoload count exactly 3, 14-module path audit, RTX 3070 Vulkan boot of `main.tscn`, schema round-trip, irreversible `family_boundary_locked`, deterministic cast resolution, atomic save + memory-only proof, zero forbidden legacy identifiers.
- **Stage 3 exit:** vertical slice passes public-API profile/branch/ledger/input tests, no-mic parity, real mixed-audio proof on AUD-4 buses, RTX gallery/layout checks, Linux/Android export smoke. Process exit `0` alone is never a pass.

---

**Deliverable:** `/home/dianrobot/pkson/docs/reboot_v9/tech/01_stage2_godot_module_map.md`  
**Module count:** **14**
