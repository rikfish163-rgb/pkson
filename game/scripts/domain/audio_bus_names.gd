class_name AudioBusNames
extends RefCounted

## Canonical AUD-4 9-bus identifiers. No legacy aliases are valid at runtime.
const MASTER: StringName = &"Master"
const MUSIC: StringName = &"Music"
const MUSIC_DUCK: StringName = &"MusicDuck"
const AMBIENCE: StringName = &"Ambience"
const SFX: StringName = &"SFX"
const VOICE_CLOSE: StringName = &"Voice_Close"
const VOICE_DIEGETIC: StringName = &"Voice_Diegetic"
const UI: StringName = &"UI"
const MIC_CAPTURE: StringName = &"MicCapture"

const ALL_BUSES: Array[StringName] = [
	MASTER,
	MUSIC,
	MUSIC_DUCK,
	AMBIENCE,
	SFX,
	VOICE_CLOSE,
	VOICE_DIEGETIC,
	UI,
	MIC_CAPTURE,
]


static func is_voice_bus(bus_name: StringName) -> bool:
	return bus_name == VOICE_CLOSE or bus_name == VOICE_DIEGETIC


static func is_known_bus(bus_name: StringName) -> bool:
	return ALL_BUSES.has(bus_name)


static func canonicalize_voice_bus(bus_name: StringName) -> StringName:
	if bus_name == VOICE_CLOSE:
		return VOICE_CLOSE
	if bus_name == VOICE_DIEGETIC:
		return VOICE_DIEGETIC
	return &""
