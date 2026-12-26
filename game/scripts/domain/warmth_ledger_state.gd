class_name WarmthLedgerState
extends Resource

const SCHEMA_VERSION: int = 1
const FORBIDDEN_TELEMETRY_KEYS: PackedStringArray = [
	"hesitation_ms",
	"drag_back_count",
	"retry_count",
	"nudge_tier",
	"mic_raw_pcm",
	"model_inference",
	"ai_diagnosis",
	"love_bar_fill",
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
@export var journey_completed: bool = false


func _init() -> void:
	if profile == null:
		profile = ImplicitProfile.new()


func record_moment(moment: LedgerMoment) -> void:
	if moment == null or moment.moment_id == &"":
		return
	var copy: LedgerMoment = moment.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as LedgerMoment
	for i: int in range(moments.size()):
		if moments[i].moment_id == copy.moment_id:
			moments[i] = copy
			state_epoch += 1
			return
	moments.append(copy)
	state_epoch += 1


## Hard-delete a memory with zero residue: removes moment and reverts its bound stage prop.
## Returns the reverted "<stage_id>:<prop_node_id>" key, or &"" if no prop was reverted.
func remove_moment(moment_id: StringName) -> StringName:
	for i: int in range(moments.size()):
		if moments[i].moment_id == moment_id and moments[i].removable:
			var removed: LedgerMoment = moments[i]
			moments.remove_at(i)
			var prop_key: StringName = make_prop_key(removed.stage_id, removed.bound_prop_id)
			if prop_key != &"" and stage_prop_states.has(prop_key):
				stage_prop_states.erase(prop_key)
			state_epoch += 1
			return prop_key
	return &""


func has_moment(moment_id: StringName) -> bool:
	for m: LedgerMoment in moments:
		if m.moment_id == moment_id:
			return true
	return false


func set_prop_state(stage_id: StringName, prop_id: StringName, state_name: StringName) -> void:
	var key: StringName = make_prop_key(stage_id, prop_id)
	if key != &"":
		stage_prop_states[key] = state_name
		state_epoch += 1


func get_prop_state(stage_id: StringName, prop_id: StringName) -> StringName:
	var key: StringName = make_prop_key(stage_id, prop_id)
	if stage_prop_states.has(key):
		return stage_prop_states[key]
	return &"default"


static func make_prop_key(stage_id: StringName, prop_id: StringName) -> StringName:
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
	s.profile = ImplicitProfile.from_dict(p_raw as Dictionary if p_raw is Dictionary else {})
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
