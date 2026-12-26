class_name LedgerMoment
extends Resource

@export var moment_id: StringName = &""
@export var event_id: StringName = &""
@export var pillar: NarrativeTypes.EmotionalPillar = NarrativeTypes.EmotionalPillar.SELF_LOVE
@export var day_index: int = 1
@export var scene_title: String = ""
@export var memory_key: StringName = &""
## Grounded, non-preachy everyday physical memory.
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
		"memory_key": String(memory_key),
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
	m.memory_key = StringName(String(data.get("memory_key", "")))
	m.concrete_detail = String(data.get("concrete_detail", ""))
	m.stage_id = StringName(String(data.get("stage_id", "")))
	m.bound_prop_id = StringName(String(data.get("bound_prop_id", "")))
	m.voice_echo_cue_id = StringName(String(data.get("voice_echo_cue_id", "")))
	m.removable = bool(data.get("removable", true))
	return m
