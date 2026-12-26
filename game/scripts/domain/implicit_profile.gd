class_name ImplicitProfile
extends Resource

const BOUNDARY_FAMILY_LOCKED: StringName = &"family_boundary_locked"

@export var primary_track: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
@export var dialect_affinity: NarrativeTypes.DialectAffinity = NarrativeTypes.DialectAffinity.MANDARIN
@export var self_erasure_pattern: NarrativeTypes.SelfErasurePattern = NarrativeTypes.SelfErasurePattern.UNSET

## Cross-cutting emotional lenses from S1-S3 and Act I choices.
@export var lens_intimacy: bool = false
@export var lens_ai_fatigue: bool = false
@export var low_social_battery: bool = false

## Irreversible ethical safety lock: once true, cannot be cleared by code or load merge.
## Hard-blocks all forced family reconciliation / guilt events and opens EXIT_BOUNDARY_SELF.
@export var family_boundary_locked: bool = false:
	set(value):
		if _family_boundary_locked:
			return
		if value:
			_family_boundary_locked = true
			if not safety_boundaries.has(BOUNDARY_FAMILY_LOCKED):
				safety_boundaries.append(BOUNDARY_FAMILY_LOCKED)
	get:
		return _family_boundary_locked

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

## Qualitative story flags set by choices or tactile prop actions.
@export var active_flags: Array[StringName] = []

## Hard ethical boundaries (e.g. &"family_boundary_locked", &"keep_quiet_space").
@export var safety_boundaries: Array[StringName] = []

## Deterministic run seed used to lock voice actor casting for the playthrough.
@export var cast_seed: int = 104729

var _family_boundary_locked: bool = false


func apply_pillar_delta(pillar: NarrativeTypes.EmotionalPillar, delta: float) -> void:
	var key: int = int(pillar)
	var cur: float = float(pillar_resonance.get(key, 0.0))
	pillar_resonance[key] = clampf(cur + delta, 0.0, 1.0)


func add_track_weight(track: NarrativeTypes.PrimaryTrack, weight: float) -> void:
	if track == NarrativeTypes.PrimaryTrack.UNSET or weight <= 0.0:
		return
	var key: int = int(track)
	track_weights[key] = clampf(float(track_weights.get(key, 0.0)) + weight, 0.0, 10.0)
	_recompute_primary_track()


func lock_family_boundary() -> void:
	family_boundary_locked = true
	set_boundary(BOUNDARY_FAMILY_LOCKED)


func set_flag(flag: StringName) -> void:
	if flag != &"" and not active_flags.has(flag):
		active_flags.append(flag)


func set_boundary(boundary: StringName) -> void:
	if boundary != &"" and not safety_boundaries.has(boundary):
		safety_boundaries.append(boundary)
	if boundary == BOUNDARY_FAMILY_LOCKED:
		family_boundary_locked = true


func has_flag(flag: StringName) -> bool:
	return active_flags.has(flag)


func has_boundary(boundary: StringName) -> bool:
	if boundary == BOUNDARY_FAMILY_LOCKED and _family_boundary_locked:
		return true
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
	if _family_boundary_locked and not bounds_out.has(String(BOUNDARY_FAMILY_LOCKED)):
		bounds_out.append(String(BOUNDARY_FAMILY_LOCKED))
	return {
		"primary_track": int(primary_track),
		"dialect_affinity": int(dialect_affinity),
		"self_erasure_pattern": int(self_erasure_pattern),
		"lens_intimacy": lens_intimacy,
		"lens_ai_fatigue": lens_ai_fatigue,
		"low_social_battery": low_social_battery,
		"family_boundary_locked": _family_boundary_locked,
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
	if bool(data.get("family_boundary_locked", false)):
		p.lock_family_boundary()
	return p
