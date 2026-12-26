class_name BranchRouter
extends RefCounted

## Pure deterministic narrative branch router & irreversible ethical safety filter.
## Routes across all 6 emotional tracks and 6 relational postures over ImplicitProfile,
## and hard-blocks any is_family_reconcile_prompt event/beat once family_boundary_locked is true.
## Zero Node / SceneTree / Autoload dependencies.

const TRACK_U: StringName = &"track_u_campus"
const TRACK_W: StringName = &"track_w_workplace"
const TRACK_S: StringName = &"track_s_solo_urban"
const TRACK_FA: StringName = &"track_fa_intimacy"
const TRACK_FB: StringName = &"track_fb_family_safe"
const TRACK_FC: StringName = &"track_fc_family_boundary"

const ALL_SIX_TRACKS: Array[StringName] = [
	TRACK_U,
	TRACK_W,
	TRACK_S,
	TRACK_FA,
	TRACK_FB,
	TRACK_FC,
]

const ROUTE_CHEN: StringName = &"chen"
const ROUTE_ZHEN: StringName = &"zhen"
const ROUTE_ZHOU: StringName = &"zhou"
const ROUTE_QIAO: StringName = &"qiao"
const ROUTE_GU: StringName = &"gu"
const ROUTE_SELF: StringName = &"self"
const ROUTE_FAMILY_LOCK: StringName = &"T6_FAMILY_LOCK"

const ALL_SIX_ROUTES: Array[StringName] = [
	ROUTE_CHEN,
	ROUTE_ZHEN,
	ROUTE_ZHOU,
	ROUTE_QIAO,
	ROUTE_GU,
	ROUTE_SELF,
]

const EXIT_BOUNDARY_SELF: StringName = &"EXIT_BOUNDARY_SELF"
const EXIT_QUIET_KEEP: StringName = &"EXIT_QUIET_KEEP"
const EXIT_WARM_PEER: StringName = &"EXIT_WARM_PEER"
const EXIT_WARM_NEIGHBOR: StringName = &"EXIT_WARM_NEIGHBOR"
const EXIT_WARM_INTIMATE: StringName = &"EXIT_WARM_INTIMATE"
const EXIT_WARM_FAMILY_SAFE: StringName = &"EXIT_WARM_FAMILY_SAFE"

const BLOCKED_FAMILY_VOICE_KEYS: Array[StringName] = [
	&"mother",
	&"father",
	&"home_voice_f",
	&"home_voice_m",
	&"home_thread",
	&"parents",
]

var _events_by_id: Dictionary[StringName, SceneEventDef] = {}


func configure_events(events_by_id: Dictionary) -> void:
	_events_by_id.clear()
	for raw_k: Variant in events_by_id.keys():
		var val: Variant = events_by_id[raw_k]
		if val is SceneEventDef:
			_events_by_id[StringName(String(raw_k))] = val as SceneEventDef


## Frozen M03 signature: deterministic priority-descending evaluation with stable authored tie-break.
func select_next(event: SceneEventDef, state: WarmthLedgerState) -> StringName:
	if event == null or event.next_rules.is_empty():
		return &""
	var sorted_rules: Array[BranchRule] = _stable_sort_rules(event.next_rules)
	for rule: BranchRule in sorted_rules:
		if matches(rule, state):
			return rule.next_event_id
	return &""


## Frozen M03 signature: evaluates one typed BranchRule against WarmthLedgerState.
func matches(rule: BranchRule, state: WarmthLedgerState) -> bool:
	if rule == null or rule.next_event_id == &"":
		return false
	var profile: ImplicitProfile = _extract_profile(state)

	if rule.require_family_boundary_locked and not profile.family_boundary_locked:
		return false

	if not rule.match_tracks.is_empty():
		var active_primary: NarrativeTypes.PrimaryTrack = _effective_primary_track(profile)
		if not rule.match_tracks.has(active_primary):
			return false

	if rule.has_meta(&"match_routes"):
		var match_routes_meta: Variant = rule.get_meta(&"match_routes")
		if match_routes_meta is Array and not (match_routes_meta as Array).is_empty():
			var active_route: StringName = resolve_relational_route(profile)
			if not _route_list_matches(match_routes_meta as Array, active_route, profile):
				return false

	for req_flag: StringName in rule.required_flags:
		if not _profile_has_flag_or_token(profile, req_flag):
			return false

	for forb_flag: StringName in rule.forbidden_flags:
		if _profile_has_flag_or_token(profile, forb_flag):
			return false

	for forb_bound: StringName in rule.forbidden_boundaries:
		if _profile_has_boundary(profile, forb_bound):
			return false

	for pillar_key: int in rule.min_pillar_resonance.keys():
		var required_min: float = float(rule.min_pillar_resonance[pillar_key])
		var actual_val: float = float(profile.pillar_resonance.get(pillar_key, 0.0))
		if actual_val < required_min:
			return false

	if _events_by_id.has(rule.next_event_id):
		var target_event: SceneEventDef = _events_by_id[rule.next_event_id]
		if not is_event_allowed(target_event, profile):
			return false

	return true


## Evaluates JSON/Dictionary branch rules using the exact same priority & safety semantics.
func select_next_from_dict_rules(
	rules: Array,
	state: WarmthLedgerState,
	event_dicts_by_id: Dictionary = {}
) -> StringName:
	if rules.is_empty():
		return &""
	var sorted_dicts: Array[Dictionary] = _stable_sort_dict_rules(rules)
	var profile: ImplicitProfile = _extract_profile(state)
	var active_route: StringName = resolve_relational_route(profile)
	var active_track: StringName = resolve_six_track(profile)

	for rule_dict: Dictionary in sorted_dicts:
		var next_id: StringName = StringName(String(rule_dict.get("next_event_id", rule_dict.get("next_id", ""))))
		if next_id == &"":
			continue
		if not _matches_dict_rule(rule_dict, profile, active_route, active_track):
			continue
		if _events_by_id.has(next_id) and not is_event_allowed(_events_by_id[next_id], profile):
			continue
		var next_key_str: String = String(next_id)
		if event_dicts_by_id.has(next_id):
			var target_raw: Variant = event_dicts_by_id[next_id]
			if target_raw is Dictionary and not is_event_dict_allowed(target_raw as Dictionary, profile):
				continue
		elif event_dicts_by_id.has(next_key_str):
			var target_raw_s: Variant = event_dicts_by_id[next_key_str]
			if target_raw_s is Dictionary and not is_event_dict_allowed(target_raw_s as Dictionary, profile):
				continue
		return next_id
	return &""


## Irreversible family_boundary_locked safety filter for SceneEventDef.
func is_event_allowed(event: SceneEventDef, profile: ImplicitProfile) -> bool:
	if event == null:
		return false
	var p: ImplicitProfile = profile if profile != null else ImplicitProfile.new()
	if p.family_boundary_locked and event.is_family_reconcile_prompt:
		return false
	for req_flag: StringName in event.required_flags:
		if not _profile_has_flag_or_token(p, req_flag):
			return false
	for boundary: StringName in event.blocked_by_boundaries:
		if _profile_has_boundary(p, boundary):
			return false
	return true


## Irreversible family_boundary_locked safety filter for JSON event dictionaries.
func is_event_dict_allowed(event_data: Dictionary, profile: ImplicitProfile) -> bool:
	var p: ImplicitProfile = profile if profile != null else ImplicitProfile.new()
	if p.family_boundary_locked and bool(event_data.get("is_family_reconcile_prompt", false)):
		return false
	var req_lock_raw: Variant = event_data.get("require_family_boundary_locked", null)
	if req_lock_raw is bool:
		if bool(req_lock_raw) != p.family_boundary_locked:
			return false
	if not _check_flag_and_boundary_lists(event_data, p):
		return false
	return true


## Irreversible family_boundary_locked safety filter for typed DialogueBeat resources.
func is_beat_allowed(beat: DialogueBeat, profile: ImplicitProfile) -> bool:
	if beat == null:
		return false
	var p: ImplicitProfile = profile if profile != null else ImplicitProfile.new()
	if p.family_boundary_locked:
		if beat.has_meta(&"is_family_reconcile_prompt") and bool(beat.get_meta(&"is_family_reconcile_prompt")):
			return false
		if beat.voice_cue != null and not is_voice_key_allowed(beat.voice_cue.character_voice_key, p):
			return false
		if beat.voice_cue != null and not is_voice_key_allowed(beat.voice_cue.role_pool, p):
			return false
	for req_flag: StringName in beat.required_flags:
		if not _profile_has_flag_or_token(p, req_flag):
			return false
	for boundary: StringName in beat.blocked_by_boundaries:
		if _profile_has_boundary(p, boundary):
			return false
	if beat.has_meta(&"require_family_boundary_locked"):
		var req_lock_meta: Variant = beat.get_meta(&"require_family_boundary_locked")
		if req_lock_meta is bool and bool(req_lock_meta) != p.family_boundary_locked:
			return false
	var active_route: StringName = resolve_relational_route(p)
	if beat.has_meta(&"required_routes"):
		var req_routes_meta: Variant = beat.get_meta(&"required_routes")
		if req_routes_meta is Array and not (req_routes_meta as Array).is_empty():
			if not _route_list_matches(req_routes_meta as Array, active_route, p):
				return false
	if beat.has_meta(&"forbidden_routes"):
		var forb_routes_meta: Variant = beat.get_meta(&"forbidden_routes")
		if forb_routes_meta is Array and not (forb_routes_meta as Array).is_empty():
			if _route_list_matches(forb_routes_meta as Array, active_route, p):
				return false
	return true


## Irreversible family_boundary_locked safety filter + route gating for JSON beat dictionaries.
func is_beat_dict_allowed(
	beat_data: Dictionary,
	profile: ImplicitProfile,
	active_route: StringName = &""
) -> bool:
	var p: ImplicitProfile = profile if profile != null else ImplicitProfile.new()
	if p.family_boundary_locked and bool(beat_data.get("is_family_reconcile_prompt", false)):
		return false
	if p.family_boundary_locked and bool(beat_data.get("requires_family_boundary_unlocked", false)):
		return false

	var req_lock_raw: Variant = beat_data.get("require_family_boundary_locked", null)
	if req_lock_raw is bool and bool(req_lock_raw) != p.family_boundary_locked:
		return false

	if not _check_flag_and_boundary_lists(beat_data, p):
		return false

	var route: StringName = active_route if active_route != &"" else resolve_relational_route(p)

	var req_routes: Variant = beat_data.get("required_routes", [])
	if req_routes is Array and not (req_routes as Array).is_empty():
		if not _route_list_matches(req_routes as Array, route, p):
			return false

	var forb_routes: Variant = beat_data.get("forbidden_routes", [])
	if forb_routes is Array and not (forb_routes as Array).is_empty():
		if _route_list_matches(forb_routes as Array, route, p):
			return false

	var rf_raw: Variant = beat_data.get("route_filter", null)
	if rf_raw is Dictionary:
		var rf: Dictionary = rf_raw as Dictionary
		var match_routes: Variant = rf.get("match_routes", [])
		if match_routes is Array and not (match_routes as Array).is_empty():
			if not _route_list_matches(match_routes as Array, route, p):
				return false
		if not _check_flag_and_boundary_lists(rf, p):
			return false

	if p.family_boundary_locked:
		var vc_raw: Variant = beat_data.get("voice_cue", null)
		if vc_raw is Dictionary:
			var vc: Dictionary = vc_raw as Dictionary
			var ck: StringName = StringName(String(vc.get("character_voice_key", "")))
			var rp: StringName = StringName(String(vc.get("role_pool", "")))
			if not is_voice_key_allowed(ck, p) or not is_voice_key_allowed(rp, p):
				return false
		var vn_raw: Variant = beat_data.get("voice_note", null)
		if vn_raw is Dictionary:
			var vn: Dictionary = vn_raw as Dictionary
			var sb: StringName = StringName(String(vn.get("speaker_branch_id", "")))
			if not is_voice_key_allowed(sb, p):
				return false

	return true


func filter_playable_beats(beats: Array[DialogueBeat], profile: ImplicitProfile) -> Array[DialogueBeat]:
	var result: Array[DialogueBeat] = []
	for beat: DialogueBeat in beats:
		if is_beat_allowed(beat, profile):
			result.append(beat)
	return result


func filter_playable_beat_dicts(
	beats: Array,
	profile: ImplicitProfile,
	active_route: StringName = &""
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in beats:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			if is_beat_dict_allowed(d, profile, active_route):
				result.append(d)
	return result


func is_voice_key_allowed(voice_key: StringName, profile: ImplicitProfile) -> bool:
	if voice_key == &"" or profile == null or not profile.family_boundary_locked:
		return true
	return not BLOCKED_FAMILY_VOICE_KEYS.has(voice_key)


## Pure deterministic 6-track classifier over ImplicitProfile (U / W / S / F-A / F-B / F-C).
func resolve_six_track(profile: ImplicitProfile) -> StringName:
	if profile == null:
		return TRACK_S
	if profile.family_boundary_locked:
		return TRACK_FC
	var primary: NarrativeTypes.PrimaryTrack = _effective_primary_track(profile)
	if primary == NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE:
		if profile.lens_intimacy:
			return TRACK_FA
		return TRACK_FB
	if profile.lens_intimacy and primary == NarrativeTypes.PrimaryTrack.UNSET:
		return TRACK_FA
	match primary:
		NarrativeTypes.PrimaryTrack.CAMPUS:
			return TRACK_U
		NarrativeTypes.PrimaryTrack.WORKPLACE:
			return TRACK_W
		NarrativeTypes.PrimaryTrack.SOLO_URBAN:
			return TRACK_S
		_:
			return TRACK_S


## Pure deterministic 6-route posture classifier (chen / zhen / zhou / qiao / gu / self)
## aligned with 02_implicit_profiling_prd.md §5 and shooting scripts P0–Act IV.
func resolve_relational_route(profile: ImplicitProfile) -> StringName:
	if profile == null:
		return ROUTE_CHEN
	var scores: Dictionary[StringName, float] = compute_route_scores(profile)
	var best_route: StringName = ROUTE_CHEN
	var best_score: float = -1.0
	for candidate: StringName in ALL_SIX_ROUTES:
		var s: float = float(scores.get(candidate, 0.0))
		if s > best_score:
			best_score = s
			best_route = candidate
	return best_route


func compute_route_scores(profile: ImplicitProfile) -> Dictionary[StringName, float]:
	var scores: Dictionary[StringName, float] = {
		ROUTE_CHEN: 0.0,
		ROUTE_ZHEN: 0.0,
		ROUTE_ZHOU: 0.0,
		ROUTE_QIAO: 0.0,
		ROUTE_GU: 0.0,
		ROUTE_SELF: 0.0,
	}
	if profile == null:
		return scores

	# Explicit route preference flag override (used by Act I–III soft drift and QA tests).
	for route_id: StringName in ALL_SIX_ROUTES:
		if profile.has_flag(StringName("route_" + String(route_id))):
			scores[route_id] += 3.0

	# PrimaryTrack baseline contributions (deterministic, zero randomness).
	var primary: NarrativeTypes.PrimaryTrack = _effective_primary_track(profile)
	match primary:
		NarrativeTypes.PrimaryTrack.WORKPLACE:
			scores[ROUTE_CHEN] += 1.0
			scores[ROUTE_ZHEN] += 0.5
		NarrativeTypes.PrimaryTrack.SOLO_URBAN:
			scores[ROUTE_GU] += 1.0
			scores[ROUTE_ZHOU] += 0.4
		NarrativeTypes.PrimaryTrack.CAMPUS:
			scores[ROUTE_ZHOU] += 0.9
			scores[ROUTE_GU] += 0.6
		NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE:
			if profile.family_boundary_locked:
				scores[ROUTE_SELF] += 2.2
			else:
				scores[ROUTE_QIAO] += 1.0
				scores[ROUTE_CHEN] += 0.3

	# SelfErasurePattern & battery / lens cues.
	match profile.self_erasure_pattern:
		NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING:
			scores[ROUTE_CHEN] += 0.8
			scores[ROUTE_QIAO] += 0.6
		NarrativeTypes.SelfErasurePattern.SHUTDOWN:
			scores[ROUTE_ZHEN] += 1.1
		NarrativeTypes.SelfErasurePattern.SILENCE_ACHE:
			scores[ROUTE_ZHOU] += 1.1

	if profile.low_social_battery:
		scores[ROUTE_ZHEN] += 1.2
	if profile.lens_intimacy:
		scores[ROUTE_GU] += 0.6
	if profile.lens_ai_fatigue:
		scores[ROUTE_CHEN] += 0.4
		scores[ROUTE_GU] += 0.4
	if profile.family_boundary_locked:
		scores[ROUTE_SELF] += 1.5

	# Prologue P0_BUS / P0_STORE / P0_VOICE / P0_DOOR flag increments (00_prologue_huidao_dengxia.md).
	if profile.has_flag(&"bus_sat_self"):
		scores[ROUTE_CHEN] += 0.1
		scores[ROUTE_ZHEN] += 0.2
		scores[ROUTE_GU] += 0.2
	if profile.has_flag(&"bus_kept_distance"):
		scores[ROUTE_CHEN] += 0.2
		scores[ROUTE_ZHEN] += 0.6
		scores[ROUTE_ZHOU] += 0.2
		scores[ROUTE_GU] += 0.1
	if profile.has_flag(&"bus_moved_greens"):
		scores[ROUTE_QIAO] += 0.6
		scores[ROUTE_GU] += 0.1

	if profile.has_flag(&"store_ate_warm_now"):
		scores[ROUTE_ZHEN] += 0.1
		scores[ROUTE_GU] += 0.3
	if profile.has_flag(&"store_kept_cold"):
		scores[ROUTE_CHEN] += 0.3
		scores[ROUTE_ZHEN] += 0.5
		scores[ROUTE_ZHOU] += 0.2
		scores[ROUTE_GU] += 0.1
	if profile.has_flag(&"store_extra_drink"):
		scores[ROUTE_CHEN] += 0.2
		scores[ROUTE_ZHOU] += 0.1
		scores[ROUTE_QIAO] += 0.7
		scores[ROUTE_GU] += 0.2
	if profile.has_flag(&"store_sat_stool"):
		scores[ROUTE_GU] += 0.4
		scores[ROUTE_ZHEN] += 0.2

	if profile.has_flag(&"voice_paused_at_3s"):
		scores[ROUTE_ZHOU] += 0.7
	if profile.has_flag(&"voice_preview_only"):
		scores[ROUTE_ZHOU] += 0.6
		scores[ROUTE_ZHEN] += 0.2
	if profile.has_flag(&"voice_flipped"):
		scores[ROUTE_ZHEN] += 0.8
		scores[ROUTE_GU] += 0.3

	if profile.has_flag(&"door_took_bag"):
		scores[ROUTE_CHEN] += 0.2
		if profile.has_flag(&"store_extra_drink"):
			scores[ROUTE_QIAO] += 0.2
	if profile.has_flag(&"door_waited"):
		scores[ROUTE_ZHEN] += 0.4
		scores[ROUTE_ZHOU] += 0.3
		scores[ROUTE_GU] += 0.3
	if profile.has_flag(&"door_left_bag"):
		scores[ROUTE_CHEN] += 0.6
		scores[ROUTE_ZHEN] += 0.3

	return scores


## Resolves the next beat ID from a JSON beat dict (explicit jump -> next_by_route -> next_beat_id).
func select_next_beat_id(
	current_beat_data: Dictionary,
	profile: ImplicitProfile,
	explicit_jump: StringName = &""
) -> StringName:
	if explicit_jump != &"":
		return explicit_jump
	var route: StringName = resolve_relational_route(profile)
	var by_route_raw: Variant = current_beat_data.get("next_by_route", null)
	if by_route_raw is Dictionary:
		var by_route: Dictionary = by_route_raw as Dictionary
		if profile != null and profile.family_boundary_locked:
			if by_route.has("T6_FAMILY_LOCK"):
				return StringName(String(by_route["T6_FAMILY_LOCK"]))
			if by_route.has("family_boundary_locked"):
				return StringName(String(by_route["family_boundary_locked"]))
		var route_str: String = String(route)
		if by_route.has(route_str):
			return StringName(String(by_route[route_str]))
		var track_alias: String = _route_to_track_code(route)
		if by_route.has(track_alias):
			return StringName(String(by_route[track_alias]))
		if by_route.has("default"):
			return StringName(String(by_route["default"]))
	var direct_next: String = String(current_beat_data.get("next_beat_id", ""))
	return StringName(direct_next)


## Prologue §5.2 deterministic settlement: locks family_boundary_locked only when
## home contact was pre-armed AND player flipped phone or never listened.
func evaluate_prologue_family_lock(profile: ImplicitProfile) -> bool:
	if profile == null:
		return false
	if profile.family_boundary_locked:
		return true
	var prearmed: bool = profile.has_boundary(&"family_prearmed") or profile.has_flag(&"family_prearmed")
	var home_contact: bool = profile.has_flag(&"voice_contact_home") or profile.has_flag(&"family_tension_signal")
	var avoided_voice: bool = profile.has_flag(&"voice_flipped") or not profile.has_flag(&"voice_listened")
	if prearmed and home_contact and avoided_voice:
		profile.lock_family_boundary()
		return true
	return false


## Equal-dignity exits allowed for this profile; EXIT_WARM_FAMILY_SAFE is hard-excluded when locked.
func allowed_exits(profile: ImplicitProfile) -> Array[StringName]:
	var exits: Array[StringName] = [
		EXIT_QUIET_KEEP,
		EXIT_WARM_NEIGHBOR,
		EXIT_WARM_PEER,
	]
	if profile == null:
		return exits
	if profile.family_boundary_locked:
		exits.insert(0, EXIT_BOUNDARY_SELF)
		return exits
	if profile.lens_intimacy:
		exits.append(EXIT_WARM_INTIMATE)
	if _effective_primary_track(profile) == NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE:
		exits.append(EXIT_WARM_FAMILY_SAFE)
	return exits


## Canonicalizes route / track aliases across shooting scripts and JSON files.
static func resolve_route_key(raw_route: String) -> StringName:
	var normalized: String = raw_route.strip_edges()
	match normalized:
		"chen", "T1_HARD_CARRY", "route_owe_fear", "chen_apo":
			return ROUTE_CHEN
		"zhen", "T2_SOCIAL_LOW", "route_low_battery", "azhen":
			return ROUTE_ZHEN
		"zhou", "T3_SLOW_SPEAK", "route_half_sentence", "zhoushu":
			return ROUTE_ZHOU
		"qiao", "T4_CAREGIVER", "route_care_others", "qiaoqiao":
			return ROUTE_QIAO
		"gu", "T5_SUNDAY_EMPTY", "route_evening_empty", "xiaogu", "pengge":
			return ROUTE_GU
		"self", "route_self":
			return ROUTE_SELF
		"T6_FAMILY_LOCK", "route_family_overlay", "family_boundary_locked", "track_fc_family_boundary":
			return ROUTE_FAMILY_LOCK
		_:
			return StringName(normalized)


static func _route_to_track_code(route: StringName) -> String:
	match route:
		ROUTE_CHEN:
			return "T1_HARD_CARRY"
		ROUTE_ZHEN:
			return "T2_SOCIAL_LOW"
		ROUTE_ZHOU:
			return "T3_SLOW_SPEAK"
		ROUTE_QIAO:
			return "T4_CAREGIVER"
		ROUTE_GU:
			return "T5_SUNDAY_EMPTY"
		ROUTE_SELF:
			return "T6_FAMILY_LOCK"
		_:
			return String(route)


func _extract_profile(state: WarmthLedgerState) -> ImplicitProfile:
	if state != null and state.profile != null:
		return state.profile
	return ImplicitProfile.new()


func _effective_primary_track(profile: ImplicitProfile) -> NarrativeTypes.PrimaryTrack:
	if profile.primary_track != NarrativeTypes.PrimaryTrack.UNSET:
		return profile.primary_track
	var order: Array[NarrativeTypes.PrimaryTrack] = [
		NarrativeTypes.PrimaryTrack.CAMPUS,
		NarrativeTypes.PrimaryTrack.WORKPLACE,
		NarrativeTypes.PrimaryTrack.SOLO_URBAN,
		NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE,
	]
	var best_track: NarrativeTypes.PrimaryTrack = NarrativeTypes.PrimaryTrack.UNSET
	var best_weight: float = 0.0
	for track: NarrativeTypes.PrimaryTrack in order:
		var w: float = float(profile.track_weights.get(int(track), 0.0))
		if w > best_weight:
			best_weight = w
			best_track = track
	return best_track


func _profile_has_flag_or_token(profile: ImplicitProfile, token: StringName) -> bool:
	if token == ImplicitProfile.BOUNDARY_FAMILY_LOCKED:
		return profile.family_boundary_locked or profile.has_boundary(token)
	return profile.has_flag(token) or profile.has_boundary(token)


func _profile_has_boundary(profile: ImplicitProfile, boundary: StringName) -> bool:
	if boundary == ImplicitProfile.BOUNDARY_FAMILY_LOCKED and profile.family_boundary_locked:
		return true
	return profile.has_boundary(boundary)


func _check_flag_and_boundary_lists(data: Dictionary, profile: ImplicitProfile) -> bool:
	var req_flags: Variant = data.get("required_flags", [])
	if req_flags is Array:
		for item: Variant in (req_flags as Array):
			var flag_name: StringName = StringName(String(item))
			if flag_name != &"" and not _profile_has_flag_or_token(profile, flag_name):
				return false

	var forb_flags: Variant = data.get("forbidden_flags", [])
	if forb_flags is Array:
		for item: Variant in (forb_flags as Array):
			var flag_name: StringName = StringName(String(item))
			if flag_name != &"" and _profile_has_flag_or_token(profile, flag_name):
				return false

	var blocked: Variant = data.get("blocked_by_boundaries", data.get("forbidden_boundaries", []))
	if blocked is Array:
		for item: Variant in (blocked as Array):
			var bound_name: StringName = StringName(String(item))
			if bound_name != &"" and _profile_has_boundary(profile, bound_name):
				return false
	return true


func _route_list_matches(route_list: Array, active_route: StringName, profile: ImplicitProfile) -> bool:
	var active_six: StringName = resolve_six_track(profile)
	for item: Variant in route_list:
		var raw_str: String = String(item)
		var canonical: StringName = resolve_route_key(raw_str)
		if canonical == ROUTE_FAMILY_LOCK:
			if profile.family_boundary_locked:
				return true
			continue
		if canonical == active_route or StringName(raw_str) == active_six:
			return true
	return false


func _matches_dict_rule(
	rule_dict: Dictionary,
	profile: ImplicitProfile,
	active_route: StringName,
	active_track: StringName
) -> bool:
	if bool(rule_dict.get("require_family_boundary_locked", false)) and not profile.family_boundary_locked:
		return false
	var match_tracks_raw: Variant = rule_dict.get("match_tracks", [])
	if match_tracks_raw is Array and not (match_tracks_raw as Array).is_empty():
		var track_hit: bool = false
		var primary_int: int = int(_effective_primary_track(profile))
		for t: Variant in (match_tracks_raw as Array):
			if t is int and int(t) == primary_int:
				track_hit = true
				break
			var ts: String = String(t)
			if StringName(ts) == active_track or _parse_primary_track_string(ts) == primary_int:
				track_hit = true
				break
		if not track_hit:
			return false

	var match_routes_raw: Variant = rule_dict.get("match_routes", rule_dict.get("routes", []))
	if match_routes_raw is Array and not (match_routes_raw as Array).is_empty():
		if not _route_list_matches(match_routes_raw as Array, active_route, profile):
			return false

	if not _check_flag_and_boundary_lists(rule_dict, profile):
		return false

	var min_res_raw: Variant = rule_dict.get("min_pillar_resonance", {})
	if min_res_raw is Dictionary:
		var min_res: Dictionary = min_res_raw as Dictionary
		for k: Variant in min_res.keys():
			var p_idx: int = _parse_pillar_key(k)
			var req_min: float = float(min_res[k])
			if float(profile.pillar_resonance.get(p_idx, 0.0)) < req_min:
				return false
	return true


func _stable_sort_rules(rules: Array[BranchRule]) -> Array[BranchRule]:
	var copy: Array[BranchRule] = []
	for r: BranchRule in rules:
		copy.append(r)
	# Deterministic stable insertion sort by descending priority.
	for i: int in range(1, copy.size()):
		var cur: BranchRule = copy[i]
		var cur_prio: int = cur.priority if cur != null else -2147483648
		var j: int = i - 1
		while j >= 0:
			var prev: BranchRule = copy[j]
			var prev_prio: int = prev.priority if prev != null else -2147483648
			if prev_prio < cur_prio:
				copy[j + 1] = copy[j]
				j -= 1
			else:
				break
		copy[j + 1] = cur
	return copy


func _stable_sort_dict_rules(rules: Array) -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for item: Variant in rules:
		if item is Dictionary:
			copy.append(item as Dictionary)
	for i: int in range(1, copy.size()):
		var cur: Dictionary = copy[i]
		var cur_prio: int = int(cur.get("priority", 0))
		var j: int = i - 1
		while j >= 0:
			var prev_prio: int = int(copy[j].get("priority", 0))
			if prev_prio < cur_prio:
				copy[j + 1] = copy[j]
				j -= 1
			else:
				break
		copy[j + 1] = cur
	return copy


static func _parse_primary_track_string(name_str: String) -> int:
	match name_str.strip_edges().to_upper():
		"CAMPUS", "U", "TRACK_U":
			return int(NarrativeTypes.PrimaryTrack.CAMPUS)
		"WORKPLACE", "W", "TRACK_W":
			return int(NarrativeTypes.PrimaryTrack.WORKPLACE)
		"SOLO_URBAN", "S", "TRACK_S":
			return int(NarrativeTypes.PrimaryTrack.SOLO_URBAN)
		"FAMILY_INTIMATE", "F", "TRACK_F":
			return int(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE)
		_:
			return -1


static func _parse_pillar_key(raw_key: Variant) -> int:
	if raw_key is int:
		return int(raw_key)
	match String(raw_key).strip_edges().to_upper():
		"SELF_LOVE", "0":
			return int(NarrativeTypes.EmotionalPillar.SELF_LOVE)
		"UNDERSTAND_LOVE", "1":
			return int(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE)
		"BEING_LOVED", "2":
			return int(NarrativeTypes.EmotionalPillar.BEING_LOVED)
		"LOVE_OTHERS", "3":
			return int(NarrativeTypes.EmotionalPillar.LOVE_OTHERS)
		_:
			return 0
