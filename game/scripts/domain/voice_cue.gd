class_name VoiceCue
extends Resource

@export var cue_id: StringName = &""

## Logical casting pool from voice_manifest.json / voice_cast_index.json.
@export var role_pool: StringName = &""

## Optional explicit res:// path to an imported OGG voice clip.
## When empty, VoiceCastResolver resolves deterministically from (character_voice_key, role_pool, dialect, cast_seed).
@export var stream_path: String = ""

## Stable speaker branch ID (e.g. &"chen_apo", &"azhen", &"zhoushu", &"cantonese_auntie").
@export var character_voice_key: StringName = &""

## Canonical AUD-4 voice bus only: &"Voice_Close" or &"Voice_Diegetic".
@export var bus_name: StringName = AudioBusNames.VOICE_CLOSE:
	set(value):
		var canonical: StringName = AudioBusNames.canonicalize_voice_bus(value)
		_bus_name = canonical if canonical != &"" else AudioBusNames.VOICE_CLOSE
	get:
		return _bus_name

@export_range(-24.0, 6.0, 0.5) var volume_db: float = -1.5
## Keep strictly natural human pitch (no age/gender faking via pitch shift).
@export_range(0.97, 1.03, 0.01) var pitch_scale: float = 1.0
@export_range(-18.0, 0.0, 0.5) var duck_music_db: float = -7.0
@export_range(-18.0, 0.0, 0.5) var duck_ambience_db: float = -4.5

## Accessibility caption ONLY for non-speech / off-screen ambient cues (empty when subtitle already carries line).
@export var accessibility_caption: String = ""

var _bus_name: StringName = AudioBusNames.VOICE_CLOSE


func has_valid_bus() -> bool:
	return AudioBusNames.is_voice_bus(_bus_name)
