class_name ImplicitSignalTracker
extends RefCounted

## Zero-telemetry-persistence helper mapping Prologue & Act I real-life choices/gestures
## into non-judgmental ImplicitProfile route weights, lenses, low_social_battery,
## and irreversible family_boundary_locked activation.
##
## STRICT PRIVACY: Never records reaction latency, hesitation milliseconds,
## or personality diagnosis labels. All state derives solely from qualitative
## ImplicitProfile flags, lenses, and ethical boundaries.

const ROUTE_CHEN: StringName = &"chen"
const ROUTE_ZHEN: StringName = &"zhen"
const ROUTE_ZHOU: StringName = &"zhou"
const ROUTE_QIAO: StringName = &"qiao"
const ROUTE_GU: StringName = &"gu"
const ROUTE_SELF: StringName = &"self"

const ALL_SIX_ROUTES: Array[StringName] = [
	ROUTE_CHEN,
	ROUTE_ZHEN,
	ROUTE_ZHOU,
	ROUTE_QIAO,
	ROUTE_GU,
	ROUTE_SELF,
]

const BOUNDARY_FAMILY_PREARMED: StringName = &"family_prearmed"
const BOUNDARY_FAMILY_LOCKED: StringName = &"family_boundary_locked"

const CONTACT_HOME: StringName = &"home_thread"
const CONTACT_LAOZHOU: StringName = &"neighbor_laozhou"
const CONTACT_GUNING: StringName = &"peer_guning"


## Unified entry point for Prologue and Act I real-life choice/gesture IDs.
## Mutates only qualitative fields on ImplicitProfile and returns updated route weights.
func record_signal(
	profile: ImplicitProfile,
	signal_id: StringName,
	context: Dictionary = {}
) -> Dictionary[StringName, float]:
	if profile == null or signal_id == &"":
		return compute_route_weights(profile)

	var is_home_contact: bool = bool(context.get("is_home_contact", false))
	if _try_record_bus_gesture(profile, signal_id):
		return compute_route_weights(profile)
	if _try_record_store_gesture(profile, signal_id):
		return compute_route_weights(profile)
	if _try_record_voice_gesture(profile, signal_id, is_home_contact):
		return compute_route_weights(profile)
	if _try_record_thermos_gesture(profile, signal_id):
		return compute_route_weights(profile)
	if _try_record_act1_gesture(profile, signal_id, is_home_contact):
		return compute_route_weights(profile)
	return compute_route_weights(profile)


## P0_BUS: wet seat gestures (pad with tissue & sit / stand by door / move greens bag).
func record_bus_gesture(profile: ImplicitProfile, signal_id: StringName) -> Dictionary[StringName, float]:
	if profile != null:
		_try_record_bus_gesture(profile, signal_id)
	return compute_route_weights(profile)


## P0_STORE: convenience store gestures (warm riceball / cold to-go / extra hot drink / stool / glass).
func record_store_gesture(profile: ImplicitProfile, signal_id: StringName) -> Dictionary[StringName, float]:
	if profile != null:
		_try_record_store_gesture(profile, signal_id)
	return compute_route_weights(profile)


## P0_VOICE: 12-second voice message gestures (listen / pause at 3s / preview only / flip phone down).
func record_voice_gesture(
	profile: ImplicitProfile,
	signal_id: StringName,
	is_home_contact: bool = false
) -> Dictionary[StringName, float]:
	if profile != null:
		_try_record_voice_gesture(profile, signal_id, is_home_contact)
	return compute_route_weights(profile)


## P0_DOOR: thermos bag gestures (take in / plan repay / leave or read note / wait / leave outside).
func record_thermos_gesture(profile: ImplicitProfile, signal_id: StringName) -> Dictionary[StringName, float]:
	if profile != null:
		_try_record_thermos_gesture(profile, signal_id)
	return compute_route_weights(profile)


## Act I room gestures (lamp, phone, TV, papers, watch, wash bowl, meal, tangerine, save for tomorrow).
func record_act1_gesture(
	profile: ImplicitProfile,
	signal_id: StringName,
	is_home_contact: bool = false
) -> Dictionary[StringName, float]:
	if profile != null:
		_try_record_act1_gesture(profile, signal_id, is_home_contact)
	return compute_route_weights(profile)


## Resolves which contact naturally sends the P0_VOICE message from P0_BUS + P0_STORE context.
## Never returns home_thread if family_boundary_locked is already active.
func resolve_voice_contact(profile: ImplicitProfile) -> StringName:
	if profile == null:
		return CONTACT_GUNING
	if profile.has_flag(&"store_extra_drink") and profile.has_flag(&"bus_moved_greens"):
		return CONTACT_GUNING
	var home_context: bool = (
		(profile.has_flag(&"touched_single_key") or profile.has_flag(&"looked_veg_bag"))
		and profile.has_flag(&"store_kept_cold")
	)
	if home_context and not profile.family_boundary_locked:
		return CONTACT_HOME
	if profile.has_flag(&"bus_sat_self") and not profile.has_flag(&"store_extra_drink"):
		return CONTACT_LAOZHOU
	return CONTACT_GUNING


## Prologue end settlement (after P0_DOOR 5.0s steam hold, silent, zero UI summary).
## Activates low_social_battery from combined quiet cues and irreversibly locks
## family_boundary_locked when Prologue §5.2 conditions are met.
func settle_prologue(profile: ImplicitProfile) -> Dictionary[StringName, float]:
	if profile == null:
		return compute_route_weights(null)

	if _should_enable_low_social_battery(profile):
		profile.low_social_battery = true

	evaluate_family_boundary_lock(profile)
	return compute_route_weights(profile)


## Deterministic Prologue §5.2 / Act I settlement for irreversible family_boundary_locked.
## Locks only when home contact was pre-armed AND the player flipped the phone or never listened.
func evaluate_family_boundary_lock(profile: ImplicitProfile) -> bool:
	if profile == null:
		return false
	if profile.family_boundary_locked:
		return true
	var prearmed: bool = (
		profile.has_boundary(BOUNDARY_FAMILY_PREARMED)
		or profile.has_flag(BOUNDARY_FAMILY_PREARMED)
	)
	var home_contact: bool = (
		profile.has_flag(&"voice_contact_home")
		or profile.has_flag(&"family_tension_signal")
	)
	var avoided_voice: bool = (
		profile.has_flag(&"voice_flipped")
		or profile.has_flag(&"phone_face_down")
		or not profile.has_flag(&"voice_listened")
	)
	if prearmed and home_contact and avoided_voice:
		return activate_family_boundary(profile)
	return false


## Irreversible activation of family_boundary_locked (cannot be unset once true).
func activate_family_boundary(profile: ImplicitProfile) -> bool:
	if profile == null:
		return false
	profile.lock_family_boundary()
	return profile.family_boundary_locked


## Pure deterministic computation of the 6 non-judgmental route weights
## (chen, zhen, zhou, qiao, gu, self) directly from ImplicitProfile state.
func compute_route_weights(profile: ImplicitProfile) -> Dictionary[StringName, float]:
	var weights: Dictionary[StringName, float] = {
		ROUTE_CHEN: 0.0,
		ROUTE_ZHEN: 0.0,
		ROUTE_ZHOU: 0.0,
		ROUTE_QIAO: 0.0,
		ROUTE_GU: 0.0,
		ROUTE_SELF: 0.0,
	}
	if profile == null:
		return weights

	# P0_BUS wet seat gestures.
	if profile.has_flag(&"bus_sat_self"):
		weights[ROUTE_CHEN] += 0.1
		weights[ROUTE_ZHEN] += 0.2
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"bus_kept_distance"):
		weights[ROUTE_CHEN] += 0.2
		weights[ROUTE_ZHEN] += 0.6
		weights[ROUTE_ZHOU] += 0.2
		weights[ROUTE_GU] += 0.1
	if profile.has_flag(&"bus_moved_greens"):
		weights[ROUTE_QIAO] += 0.6
		weights[ROUTE_GU] += 0.1

	# P0_STORE warm vs cold vs extra drink gestures.
	if profile.has_flag(&"store_ate_warm_now"):
		weights[ROUTE_ZHEN] += 0.1
		weights[ROUTE_GU] += 0.3
	if profile.has_flag(&"store_kept_cold"):
		weights[ROUTE_CHEN] += 0.3
		weights[ROUTE_ZHEN] += 0.5
		weights[ROUTE_ZHOU] += 0.2
		weights[ROUTE_GU] += 0.1
	if profile.has_flag(&"store_extra_drink"):
		weights[ROUTE_CHEN] += 0.2
		weights[ROUTE_ZHOU] += 0.1
		weights[ROUTE_QIAO] += 0.7
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"store_sat_stool"):
		weights[ROUTE_GU] += 0.4
		weights[ROUTE_ZHEN] += 0.2

	# P0_VOICE listen vs pause vs preview vs flip gestures.
	if profile.has_flag(&"voice_listened"):
		weights[ROUTE_ZHOU] = maxf(0.0, float(weights[ROUTE_ZHOU]) - 0.1)
	if profile.has_flag(&"voice_paused_at_3s"):
		weights[ROUTE_ZHOU] += 0.7
	if profile.has_flag(&"voice_preview_only"):
		weights[ROUTE_ZHOU] += 0.6
		weights[ROUTE_ZHEN] += 0.2
	if profile.has_flag(&"voice_flipped"):
		weights[ROUTE_ZHEN] += 0.8
		weights[ROUTE_GU] += 0.3

	# P0_DOOR thermos gestures (take / plan-repay / note / wait / leave).
	if profile.has_flag(&"door_took_bag"):
		weights[ROUTE_CHEN] += 0.2
		if profile.has_flag(&"store_extra_drink"):
			weights[ROUTE_QIAO] += 0.2
	if profile.has_flag(&"door_planned_repay"):
		weights[ROUTE_CHEN] += 0.8
	if profile.has_flag(&"door_left_note"):
		weights[ROUTE_ZHOU] += 0.5
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"door_waited"):
		weights[ROUTE_ZHEN] += 0.4
		weights[ROUTE_ZHOU] += 0.3
		weights[ROUTE_GU] += 0.3
	if profile.has_flag(&"door_left_bag"):
		weights[ROUTE_CHEN] += 0.6
		weights[ROUTE_ZHEN] += 0.3

	# Act I room soft-drift gestures.
	if profile.has_flag(&"phone_face_down"):
		weights[ROUTE_ZHEN] += 0.5
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"lamp_on"):
		weights[ROUTE_GU] += 0.2
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"tv_bed_vol2"):
		weights[ROUTE_ZHEN] += 0.6
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"papers_pushed_aside"):
		weights[ROUTE_CHEN] += 0.3
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"watch_in_drawer"):
		weights[ROUTE_ZHEN] += 0.3
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"washed_other_bowl"):
		weights[ROUTE_QIAO] += 0.7
		weights[ROUTE_CHEN] += 0.2
	if profile.has_flag(&"meal_water"):
		weights[ROUTE_ZHEN] += 0.2
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"meal_porridge"):
		weights[ROUTE_CHEN] += 0.2
		weights[ROUTE_QIAO] += 0.2
	if profile.has_flag(&"meal_noodle"):
		weights[ROUTE_GU] += 0.3
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"tangerine_whole_peel"):
		weights[ROUTE_ZHOU] += 0.3
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"tangerine_torn"):
		weights[ROUTE_CHEN] += 0.2
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"tangerine_untouched"):
		weights[ROUTE_ZHEN] += 0.3
	if profile.has_flag(&"save_tomorrow_freezer"):
		weights[ROUTE_CHEN] += 0.2
		weights[ROUTE_SELF] += 0.3
	if profile.has_flag(&"save_tomorrow_box"):
		weights[ROUTE_QIAO] += 0.3
		weights[ROUTE_GU] += 0.2
	if profile.has_flag(&"save_tomorrow_none"):
		weights[ROUTE_ZHEN] += 0.2
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"save_note_cup"):
		weights[ROUTE_ZHOU] += 0.3
		weights[ROUTE_SELF] += 0.2
	if profile.has_flag(&"save_note_sill"):
		weights[ROUTE_GU] += 0.3
	if profile.has_flag(&"save_note_skipped"):
		weights[ROUTE_ZHEN] += 0.2

	# Cross-cutting lenses, battery, and irreversible boundary overlay.
	if profile.low_social_battery:
		weights[ROUTE_ZHEN] += 0.6
	if profile.lens_intimacy:
		weights[ROUTE_GU] += 0.5
	if profile.lens_ai_fatigue:
		weights[ROUTE_CHEN] += 0.4
		weights[ROUTE_GU] += 0.3
	if profile.family_boundary_locked:
		weights[ROUTE_SELF] += 1.5

	return weights


## Returns the leading route(s), preserving ties for Act I soft drift (Prologue §5.1).
func get_top_routes(profile: ImplicitProfile) -> Array[StringName]:
	var weights: Dictionary[StringName, float] = compute_route_weights(profile)
	var best_score: float = -1.0
	for route_id: StringName in ALL_SIX_ROUTES:
		var score: float = float(weights.get(route_id, 0.0))
		if score > best_score:
			best_score = score
	var winners: Array[StringName] = []
	if best_score <= 0.0:
		return winners
	for route_id: StringName in ALL_SIX_ROUTES:
		var score: float = float(weights.get(route_id, 0.0))
		if is_equal_approx(score, best_score):
			winners.append(route_id)
	return winners


## Deterministic single leading route (falls back to chen when all weights are zero).
func get_primary_route(profile: ImplicitProfile) -> StringName:
	var winners: Array[StringName] = get_top_routes(profile)
	if winners.is_empty():
		return ROUTE_CHEN
	return winners[0]


func _try_record_bus_gesture(profile: ImplicitProfile, signal_id: StringName) -> bool:
	match String(signal_id):
		"sit_self", "bus_sat_self", "P0_1_04_SIT", "p0_bus_tissue_sit":
			profile.set_flag(&"bus_sat_self")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.SOLO_URBAN, 0.3)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"stand_door", "kept_distance", "bus_kept_distance", "P0_1_04_STAND", "p0_bus_stand_door":
			profile.set_flag(&"bus_kept_distance")
			profile.set_flag(&"low_social_battery_candidate")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 0.2)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, 0.04)
			return true
		"move_greens", "bus_moved_greens", "P0_1_04_BAG", "p0_bus_move_greens":
			profile.set_flag(&"bus_moved_greens")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, 0.2)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.LOVE_OTHERS, 0.08)
			return true
		_:
			return false


func _try_record_store_gesture(profile: ImplicitProfile, signal_id: StringName) -> bool:
	match String(signal_id):
		"warm", "heat_eat", "store_ate_warm_now", "P0_2_03_HEAT", "p0_store_heat_eat":
			profile.set_flag(&"store_ate_warm_now")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.SOLO_URBAN, 0.2)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.12)
			return true
		"cold", "cold_go", "store_kept_cold", "P0_2_03_COLD", "p0_store_cold_go":
			profile.set_flag(&"store_kept_cold")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 0.3)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.04)
			return true
		"extra_drink", "store_extra_drink", "P0_2_03_DRINK", "p0_store_extra_drink":
			profile.set_flag(&"store_extra_drink")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.FAMILY_INTIMATE, 0.2)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.LOVE_OTHERS, 0.06)
			return true
		"sat_stool", "store_sat_stool":
			profile.set_flag(&"store_sat_stool")
			return true
		"wipe_glass", "store_wiped_glass", "p0_store_wipe_glass":
			profile.set_flag(&"store_wiped_glass")
			return true
		_:
			return false


func _try_record_voice_gesture(
	profile: ImplicitProfile,
	signal_id: StringName,
	is_home_contact: bool
) -> bool:
	var home_active: bool = is_home_contact or profile.has_flag(&"voice_contact_home")
	if is_home_contact:
		profile.set_flag(&"voice_contact_home")

	match String(signal_id):
		"listen", "voice_listened", "P0_3_02_LISTEN", "p0_voice_hold_listen":
			profile.set_flag(&"voice_listened")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, 0.08)
			if not home_active and profile.has_flag(&"store_extra_drink"):
				profile.lens_intimacy = true
			return true
		"pause_3s", "voice_paused_at_3s", "p0_voice_pause_at_3":
			profile.set_flag(&"voice_paused_at_3s")
			if profile.self_erasure_pattern == NarrativeTypes.SelfErasurePattern.UNSET:
				profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.SILENCE_ACHE
			if home_active:
				_prearm_family_boundary(profile)
			return true
		"preview", "preview_only", "voice_preview_only", "P0_3_02_PREVIEW", "p0_voice_preview_only":
			profile.set_flag(&"voice_preview_only")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, 0.04)
			if home_active:
				_prearm_family_boundary(profile)
			return true
		"flip", "flip_down", "voice_flipped", "P0_3_02_FLIP", "p0_voice_flip_down":
			profile.set_flag(&"voice_flipped")
			profile.set_flag(&"low_social_battery_candidate")
			profile.low_social_battery = true
			if profile.self_erasure_pattern == NarrativeTypes.SelfErasurePattern.UNSET:
				profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.SHUTDOWN
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.06)
			if home_active:
				_prearm_family_boundary(profile)
			return true
		_:
			return false


func _try_record_thermos_gesture(profile: ImplicitProfile, signal_id: StringName) -> bool:
	match String(signal_id):
		"take", "take_bag", "door_took_bag", "P0_4_07_TAKE", "p0_door_lift_bag":
			profile.set_flag(&"door_took_bag")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.BEING_LOVED, 0.12)
			return true
		"plan_repay", "repay", "thermos_plan_repay", "door_planned_repay":
			profile.set_flag(&"door_took_bag")
			profile.set_flag(&"door_planned_repay")
			profile.add_track_weight(NarrativeTypes.PrimaryTrack.WORKPLACE, 0.2)
			profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.BEING_LOVED, 0.08)
			return true
		"note", "leave_note", "read_note", "door_left_note", "read_azhen_note", "p0_door_read_note":
			profile.set_flag(&"door_left_note")
			profile.set_flag(&"read_azhen_note")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, 0.08)
			return true
		"wait", "stand", "door_waited", "P0_4_07_STAND", "p0_door_wait_steps":
			profile.set_flag(&"door_waited")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.UNDERSTAND_LOVE, 0.08)
			return true
		"leave", "leave_bag", "door_left_bag", "P0_4_07_LEAVE":
			profile.set_flag(&"door_left_bag")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.BEING_LOVED, 0.04)
			return true
		_:
			return false


func _try_record_act1_gesture(
	profile: ImplicitProfile,
	signal_id: StringName,
	is_home_contact: bool
) -> bool:
	match String(signal_id):
		"phone_face_down", "A1_1_05_PHONE", "a1_flip_phone":
			profile.set_flag(&"phone_face_down")
			profile.low_social_battery = true
			if profile.self_erasure_pattern == NarrativeTypes.SelfErasurePattern.UNSET:
				profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.SHUTDOWN
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.06)
			if is_home_contact or profile.has_boundary(BOUNDARY_FAMILY_PREARMED):
				_prearm_family_boundary(profile)
				evaluate_family_boundary_lock(profile)
			return true
		"lamp_on", "A1_1_05_LAMP", "a1_lamp_on":
			profile.set_flag(&"lamp_on")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.06)
			return true
		"tv_bed_vol2", "A1_1_05_TV", "a1_tv_vol2":
			profile.set_flag(&"tv_bed_vol2")
			profile.low_social_battery = true
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.04)
			return true
		"papers_pushed_aside", "A1_2_03_PUSH", "a1_push_papers":
			profile.set_flag(&"papers_pushed_aside")
			profile.lens_ai_fatigue = true
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.06)
			return true
		"watch_in_drawer", "A1_2_03_WATCH", "a1_remove_watch":
			profile.set_flag(&"watch_in_drawer")
			profile.lens_ai_fatigue = true
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.06)
			return true
		"desk_left_as_is", "A1_2_03_STILL":
			profile.set_flag(&"desk_left_as_is")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.02)
			return true
		"washed_other_bowl", "A1_2_03_WASH":
			profile.set_flag(&"washed_other_bowl")
			profile.self_erasure_pattern = NarrativeTypes.SelfErasurePattern.OVER_FUNCTIONING
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.LOVE_OTHERS, 0.04)
			return true
		"meal_water", "A1_2_05_WATER", "a1_pour_hot_water":
			profile.set_flag(&"meal_water")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"meal_porridge", "A1_2_05_PORRIDGE":
			profile.set_flag(&"meal_porridge")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.10)
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.BEING_LOVED, 0.04)
			return true
		"meal_noodle", "A1_2_05_NOODLE":
			profile.set_flag(&"meal_noodle")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.10)
			return true
		"tangerine_whole_peel", "A1_3_03_SLOW", "a1_peel_tangerine":
			profile.set_flag(&"tangerine_whole_peel")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"tangerine_torn", "A1_3_03_TEAR":
			profile.set_flag(&"tangerine_torn")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"tangerine_untouched", "A1_3_03_HOLD":
			profile.set_flag(&"tangerine_untouched")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.04)
			return true
		"save_tomorrow_freezer", "A1_4_03_FREEZER", "a1_store_freezer":
			profile.set_flag(&"save_tomorrow_freezer")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.10)
			return true
		"save_tomorrow_box", "A1_4_03_BOX":
			profile.set_flag(&"save_tomorrow_box")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.10)
			return true
		"save_tomorrow_none", "A1_4_03_NONE":
			profile.set_flag(&"save_tomorrow_none")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.04)
			return true
		"save_note_cup", "A1_4_04_CUP", "a1_place_note_cup":
			profile.set_flag(&"save_note_cup")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"save_note_sill", "A1_4_04_SILL", "a1_place_note_sill":
			profile.set_flag(&"save_note_sill")
			profile.lens_intimacy = true
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.08)
			return true
		"save_note_skipped", "A1_4_04_SKIP":
			profile.set_flag(&"save_note_skipped")
			profile.apply_pillar_delta(NarrativeTypes.EmotionalPillar.SELF_LOVE, 0.04)
			return true
		"lens_intimacy", "intimacy_cue":
			profile.lens_intimacy = true
			return true
		"lens_ai_fatigue", "ai_fatigue_cue":
			profile.lens_ai_fatigue = true
			return true
		"family_boundary_locked", "family_boundary_opt_in":
			activate_family_boundary(profile)
			return true
		_:
			return false


func _prearm_family_boundary(profile: ImplicitProfile) -> void:
	profile.set_flag(&"family_tension_signal")
	profile.set_boundary(BOUNDARY_FAMILY_PREARMED)


func _should_enable_low_social_battery(profile: ImplicitProfile) -> bool:
	if profile.low_social_battery:
		return true
	if profile.has_flag(&"voice_flipped") or profile.has_flag(&"phone_face_down"):
		return true
	if profile.has_flag(&"low_social_battery_candidate") and (
		profile.has_flag(&"door_waited")
		or profile.has_flag(&"door_left_bag")
		or profile.has_flag(&"voice_preview_only")
	):
		return true
	return false
