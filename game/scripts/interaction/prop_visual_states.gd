class_name PropVisualStates
extends RefCounted

## Canonical visual-state registry, texture loader, procedural painterly fallback generator,
## and gesture life-cue calculator for all 16 contemporary Chinese tactile props of 《给明天留一份》.
## Loads transparent PNGs from `res://assets/props/` when present and falls back to warm,
## grounded painterly canvas textures (zero black voids, zero neon, zero baked CJK text).

const PROPS_ASSET_DIR: String = "res://assets/props/"
const V10_PROPS_ASSET_DIR: String = "res://assets/props/v10/"
const FALLBACK_TEX_SIZE: int = 192

## All 16 new v10 transparent RGBA domestic prop PNGs under `res://assets/props/v10/`.
const V10_PROP_PNG_FILES: Dictionary[StringName, String] = {
	&"prop_bus_card": "res://assets/props/v10/prop_bus_card.png",
	&"prop_clothes_pole": "res://assets/props/v10/prop_clothes_pole.png",
	&"prop_garlic_cloves": "res://assets/props/v10/prop_garlic_cloves.png",
	&"prop_ginger_mug": "res://assets/props/v10/prop_ginger_mug.png",
	&"prop_house_keys": "res://assets/props/v10/prop_house_keys.png",
	&"prop_kettle": "res://assets/props/v10/prop_kettle.png",
	&"prop_nightlight": "res://assets/props/v10/prop_nightlight.png",
	&"prop_osmanthus_bookmark": "res://assets/props/v10/prop_osmanthus_bookmark.png",
	&"prop_parcel_box": "res://assets/props/v10/prop_parcel_box.png",
	&"prop_pothos_pot": "res://assets/props/v10/prop_pothos_pot.png",
	&"prop_slippers": "res://assets/props/v10/prop_slippers.png",
	&"prop_steamed_bun": "res://assets/props/v10/prop_steamed_bun.png",
	&"prop_stray_cat": "res://assets/props/v10/prop_stray_cat.png",
	&"prop_watering_can": "res://assets/props/v10/prop_watering_can.png",
	&"prop_wax_stamp_tool": "res://assets/props/v10/prop_wax_stamp_tool.png",
	&"prop_wonton_box": "res://assets/props/v10/prop_wonton_box.png",
}

## All 21 landed transparent RGBA painterly prop PNGs under `res://assets/props/`
## (100% coverage of all 16 canonical props + multi-state & scene-accent variants; 0 fallbacks).
const LANDED_PROP_PNG_FILES: Dictionary[StringName, String] = {
	&"prop_tissue_pack": "res://assets/props/prop_tissue_pack.png",
	&"prop_veggie_bag": "res://assets/props/prop_veggie_bag.png",
	&"prop_fog_glass": "res://assets/props/prop_fog_glass.png",
	&"prop_riceball": "res://assets/props/prop_riceball.png",
	&"prop_phone_idle": "res://assets/props/prop_phone_idle.png",
	&"prop_phone_flipped": "res://assets/props/prop_phone_flipped.png",
	&"prop_rain_window": "res://assets/props/prop_rain_window.png",
	&"prop_voice_lamp": "res://assets/props/prop_voice_lamp.png",
	&"prop_porridge_bag": "res://assets/props/prop_porridge_bag.png",
	&"prop_calendar_note": "res://assets/props/prop_calendar_note.png",
	&"prop_hot_mug": "res://assets/props/prop_hot_mug.png",
	&"prop_steaming_bowl": "res://assets/props/prop_steaming_bowl.png",
	&"prop_tangerine_whole": "res://assets/props/prop_tangerine_whole.png",
	&"prop_tangerine_peeled": "res://assets/props/prop_tangerine_peeled.png",
	&"prop_radio": "res://assets/props/prop_radio.png",
	&"prop_desk_lamp": "res://assets/props/prop_desk_lamp.png",
	&"prop_thermos": "res://assets/props/prop_thermos.png",
	&"prop_envelope_stamp": "res://assets/props/prop_envelope_stamp.png",
	&"prop_red_stool": "res://assets/props/prop_red_stool.png",
	&"prop_umbrella": "res://assets/props/prop_umbrella.png",
	&"prop_sunset_photo": "res://assets/props/prop_sunset_photo.png",
}

## Additional scene-accent / keepsake props backed by landed RGBA PNGs.
const LANDED_SCENE_PROP_IDS: Array[StringName] = [
	&"prop_red_stool",
	&"prop_umbrella",
	&"prop_sunset_photo",
]

const CANONICAL_PROP_IDS: Array[StringName] = [
	&"prop_tissue_pack",
	&"prop_veg_bag",
	&"prop_fog_glass",
	&"prop_riceball",
	&"prop_phone",
	&"prop_rain_window",
	&"prop_voice_lamp",
	&"prop_warm_bag",
	&"prop_calendar_note",
	&"prop_hot_cup",
	&"prop_noodle_bowl",
	&"prop_tangerine",
	&"prop_radio",
	&"prop_desk_lamp",
	&"prop_thermos",
	&"prop_fold_seal",
]

## Bidirectional alias map uniting Stage 3 brief names, 01_CANONICAL_RECONCILIATION_LOCK §7.2,
## art-lead PNG basenames, and story JSON prop_id references onto the 16 canonical props.
const PROP_ALIASES: Dictionary[StringName, StringName] = {
	# Stage 3 brief aliases -> canonical 16
	&"prop_veggie_bag": &"prop_veg_bag",
	&"prop_store_glass": &"prop_fog_glass",
	&"prop_hall_switch": &"prop_voice_lamp",
	&"prop_porridge_bag": &"prop_warm_bag",
	&"prop_hot_bowl": &"prop_noodle_bowl",
	&"prop_envelope_stamp": &"prop_fold_seal",
	# Art-lead PNG & story JSON aliases -> canonical 16 (aligned 100% with beats_*.json)
	&"prop_tangerine_whole": &"prop_tangerine",
	&"prop_tangerine_peeled": &"prop_tangerine",
	&"prop_phone_idle": &"prop_phone",
	&"prop_phone_flipped": &"prop_phone",
	&"prop_greens_bag": &"prop_veg_bag",
	&"prop_freezer_door": &"prop_noodle_bowl",
	&"prop_riceball_cold": &"prop_riceball",
	&"prop_sweet_potato": &"prop_veg_bag",
	&"prop_desk_phone": &"prop_phone",
	&"prop_voice_bar": &"prop_phone",
	&"prop_window_sill": &"prop_rain_window",
	&"prop_stair_well": &"prop_voice_lamp",
	&"prop_drawer_flashlight": &"prop_desk_lamp",
	&"prop_parcel": &"prop_veg_bag",
	&"prop_note": &"prop_calendar_note",
	&"prop_note_paper": &"prop_calendar_note",
	&"prop_red_papers": &"prop_calendar_note",
	&"prop_hot_mug": &"prop_hot_cup",
	&"prop_warm_cup": &"prop_hot_cup",
	&"prop_hot_drink": &"prop_hot_cup",
	&"prop_milk_bottle": &"prop_hot_cup",
	&"prop_steaming_bowl": &"prop_noodle_bowl",
	&"prop_porridge_bowl": &"prop_noodle_bowl",
	&"prop_congee_pot": &"prop_noodle_bowl",
	&"prop_garlic": &"prop_veg_bag",
	&"prop_old_radio": &"prop_radio",
	&"prop_old_tv": &"prop_radio",
	&"prop_stove_candle": &"prop_desk_lamp",
	&"prop_kettle": &"prop_thermos",
	# Scene-local beats_*.json prop_node_id aliases -> canonical 16
	&"awning_windchime": &"prop_rain_window",
	&"balcony_flowerpot": &"prop_rain_window",
	&"chen_wood_door": &"prop_warm_bag",
	&"desk_kettle_cup": &"prop_hot_cup",
	&"desk_paper_and_phone": &"prop_fold_seal",
	&"door_bag": &"prop_warm_bag",
	&"door_bowl_qiao": &"prop_noodle_bowl",
	&"door_bowl_self": &"prop_noodle_bowl",
	&"door_handle": &"prop_warm_bag",
	&"door_tin": &"prop_warm_bag",
	&"door_umbrella": &"prop_rain_window",
	&"dry_window_trace": &"prop_rain_window",
	&"keepsake_slot_any": &"prop_fold_seal",
	&"morning_window_latch": &"prop_rain_window",
	&"note_cup": &"prop_calendar_note",
	&"phone_mic_or_hold": &"prop_phone",
	&"phone_shutter": &"prop_phone",
	&"phone_voice_bar": &"prop_phone",
	&"photo": &"prop_calendar_note",
	&"pickup_slip": &"prop_calendar_note",
	&"prop_chime_sponge": &"prop_rain_window",
	&"prop_door_rail": &"prop_rain_window",
	&"prop_hanger": &"prop_rain_window",
	&"prop_preview_line": &"prop_phone",
	&"prop_stair_step": &"prop_voice_lamp",
	&"prop_stress_watch": &"prop_phone",
	&"qiao_door_mealbox": &"prop_noodle_bowl",
	&"tangerine_peel": &"prop_tangerine",
}

static var _fallback_cache: Dictionary[String, ImageTexture] = {}


static func get_all_canonical_ids() -> Array[StringName]:
	return CANONICAL_PROP_IDS.duplicate()


static func canonicalize_prop_id(prop_id: StringName) -> StringName:
	if CANONICAL_PROP_IDS.has(prop_id):
		return prop_id
	if PROP_ALIASES.has(prop_id):
		return PROP_ALIASES[prop_id]
	return prop_id


static func is_known_prop(prop_id: StringName) -> bool:
	if V10_PROP_PNG_FILES.has(prop_id):
		return true
	var cid: StringName = canonicalize_prop_id(prop_id)
	return CANONICAL_PROP_IDS.has(cid) or LANDED_SCENE_PROP_IDS.has(cid)


static func get_v10_prop_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for k: StringName in V10_PROP_PNG_FILES.keys():
		keys.append(k)
	return keys


static func get_all_37_prop_png_files() -> Dictionary[StringName, String]:
	var merged: Dictionary[StringName, String] = {}
	for k: StringName in LANDED_PROP_PNG_FILES.keys():
		merged[k] = LANDED_PROP_PNG_FILES[k]
	for k: StringName in V10_PROP_PNG_FILES.keys():
		merged[k] = V10_PROP_PNG_FILES[k]
	return merged


static func load_v10_prop_texture(prop_id: StringName) -> Texture2D:
	if not V10_PROP_PNG_FILES.has(prop_id):
		return null
	var path: String = V10_PROP_PNG_FILES[prop_id]
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


static func verify_all_v10_prop_textures() -> Array[String]:
	var missing: Array[String] = []
	for k: StringName in V10_PROP_PNG_FILES.keys():
		var path: String = V10_PROP_PNG_FILES[k]
		var tex: Texture2D = load_v10_prop_texture(k)
		if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
			missing.append(path)
	return missing


static func get_landed_prop_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for k: StringName in LANDED_PROP_PNG_FILES.keys():
		keys.append(k)
	return keys


static func load_landed_prop_texture(asset_key: StringName) -> Texture2D:
	if not LANDED_PROP_PNG_FILES.has(asset_key):
		return null
	var path: String = LANDED_PROP_PNG_FILES[asset_key]
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


## Verifies all 16 landed transparent PNGs exist and load as valid Texture2Ds.
## Returns empty array when 16/16 pass, or list of missing/invalid res:// paths.
static func verify_all_landed_prop_textures() -> Array[String]:
	var missing: Array[String] = []
	for k: StringName in LANDED_PROP_PNG_FILES.keys():
		var path: String = LANDED_PROP_PNG_FILES[k]
		var tex: Texture2D = load_landed_prop_texture(k)
		if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
			missing.append(path)
	return missing


static func get_brief_alias(prop_id: StringName) -> StringName:
	var cid: StringName = canonicalize_prop_id(prop_id)
	match cid:
		&"prop_veg_bag":
			return &"prop_veggie_bag"
		&"prop_fog_glass":
			return &"prop_store_glass"
		&"prop_voice_lamp":
			return &"prop_hall_switch"
		&"prop_warm_bag":
			return &"prop_porridge_bag"
		&"prop_noodle_bowl":
			return &"prop_hot_bowl"
		&"prop_fold_seal":
			return &"prop_envelope_stamp"
	return cid


## Ordered state sequence per canonical prop (matching art/05_props_and_shaders_spec.md §2).
static func get_states(prop_id: StringName) -> Array[StringName]:
	var cid: StringName = canonicalize_prop_id(prop_id)
	match cid:
		&"prop_tissue_pack":
			return [&"closed", &"pulled", &"placed"]
		&"prop_veg_bag":
			return [&"seat", &"held", &"inboard"]
		&"prop_fog_glass":
			return [&"fogged", &"wiping", &"cleared", &"refog"]
		&"prop_riceball":
			return [&"cold", &"case_warm", &"heating", &"hot", &"bagged"]
		&"prop_phone":
			return [&"pocket_dark", &"face_up_unread", &"listening", &"paused", &"face_down"]
		&"prop_rain_window":
			return [&"closed_rain", &"wiped", &"ajar"]
		&"prop_voice_lamp":
			return [&"dark", &"waking", &"on", &"left_on"]
		&"prop_warm_bag":
			return [&"hanging", &"held", &"opened", &"floor", &"indoors"]
		&"prop_calendar_note":
			return [&"tucked", &"lifted", &"open", &"pressed_back"]
		&"prop_hot_cup":
			return [&"empty", &"half", &"full", &"held", &"cooled"]
		&"prop_noodle_bowl":
			return [&"covered", &"hot", &"held", &"eaten", &"cold", &"saved"]
		&"prop_tangerine":
			return [&"whole", &"held", &"half_peel", &"peeled", &"torn", &"wedge_saved"]
		&"prop_radio":
			return [&"off", &"static", &"tuned", &"low"]
		&"prop_desk_lamp":
			return [&"low", &"mid", &"high"]
		&"prop_thermos":
			return [&"closed", &"lid_open", &"pouring", &"empty_light"]
		&"prop_fold_seal":
			return [&"flat", &"folding", &"folded", &"keepsake_in", &"stamped"]
		&"prop_red_stool":
			return [&"resting", &"pulled", &"seated"]
		&"prop_umbrella":
			return [&"wet_folded", &"opened", &"leaning"]
		&"prop_sunset_photo":
			return [&"face_down", &"lifted", &"kept"]
	return [&"default", &"active", &"done"]


static func get_default_state(prop_id: StringName) -> StringName:
	var cid: StringName = canonicalize_prop_id(prop_id)
	match cid:
		&"prop_desk_lamp":
			return &"mid"
		&"prop_phone":
			return &"face_up_unread"
		&"prop_noodle_bowl":
			return &"hot"
		&"prop_hot_cup":
			return &"full"
		&"prop_riceball":
			return &"case_warm"
	var states: Array[StringName] = get_states(cid)
	return states[0] if not states.is_empty() else &"default"


static func get_completed_state(prop_id: StringName, verb: NarrativeTypes.GestureVerb) -> StringName:
	var cid: StringName = canonicalize_prop_id(prop_id)
	match cid:
		&"prop_tissue_pack":
			return &"placed"
		&"prop_veg_bag":
			return &"inboard"
		&"prop_fog_glass":
			return &"cleared"
		&"prop_riceball":
			return &"hot"
		&"prop_phone":
			return &"face_down" if verb == NarrativeTypes.GestureVerb.FLIP else &"listening"
		&"prop_rain_window":
			return &"wiped" if verb == NarrativeTypes.GestureVerb.WIPE else &"ajar"
		&"prop_voice_lamp":
			return &"on"
		&"prop_warm_bag":
			return &"opened"
		&"prop_calendar_note":
			return &"open"
		&"prop_hot_cup":
			return &"held"
		&"prop_noodle_bowl":
			return &"held"
		&"prop_tangerine":
			return &"peeled"
		&"prop_radio":
			return &"tuned"
		&"prop_desk_lamp":
			return &"high"
		&"prop_thermos":
			return &"pouring" if verb == NarrativeTypes.GestureVerb.POUR else &"lid_open"
		&"prop_fold_seal":
			return &"stamped" if verb == NarrativeTypes.GestureVerb.PLACE or verb == NarrativeTypes.GestureVerb.HOLD else &"folded"
		&"prop_red_stool":
			return &"seated"
		&"prop_umbrella":
			return &"leaning"
		&"prop_sunset_photo":
			return &"kept"
	return &"done"


static func get_next_cycle_state(prop_id: StringName, current_state: StringName) -> StringName:
	var states: Array[StringName] = get_states(prop_id)
	if states.is_empty():
		return current_state
	var idx: int = states.find(current_state)
	if idx < 0:
		return states[0]
	return states[(idx + 1) % states.size()]


## Maps continuous gesture progress [0..1] to discrete tactile states (e.g. tangerine peel 0->3).
static func state_for_progress(
	prop_id: StringName,
	progress: float,
	verb: NarrativeTypes.GestureVerb
) -> StringName:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var p: float = clampf(progress, 0.0, 1.0)
	match cid:
		&"prop_tangerine":
			var stage: int = peel_stage_from_progress(p)
			if stage == 0:
				return &"whole"
			if stage == 1:
				return &"held"
			if stage == 2:
				return &"half_peel"
			return &"peeled"
		&"prop_fog_glass":
			if p >= 0.95:
				return &"cleared"
			if p > 0.05:
				return &"wiping"
			return &"fogged"
		&"prop_rain_window":
			if verb == NarrativeTypes.GestureVerb.WIPE:
				return &"wiped" if p >= 0.35 else &"closed_rain"
			return &"ajar" if p >= 0.65 else &"closed_rain"
		&"prop_radio":
			if p >= 0.85:
				return &"tuned"
			if p > 0.08:
				return &"static"
			return &"off"
		&"prop_fold_seal":
			if verb == NarrativeTypes.GestureVerb.HOLD or verb == NarrativeTypes.GestureVerb.PLACE:
				return &"stamped" if p >= 0.85 else &"folded"
			if p >= 0.85:
				return &"folded"
			if p > 0.20:
				return &"folding"
			return &"flat"
		&"prop_calendar_note":
			if p >= 0.85:
				return &"open"
			if p > 0.25:
				return &"lifted"
			return &"tucked"
		&"prop_thermos":
			if verb == NarrativeTypes.GestureVerb.POUR and p > 0.25:
				return &"pouring"
			if p >= 0.85:
				return &"lid_open"
			return &"closed"
		&"prop_warm_bag":
			if p >= 0.85:
				return &"opened"
			if p > 0.20:
				return &"held"
			return &"hanging"
		&"prop_tissue_pack":
			if p >= 0.90:
				return &"placed"
			if p > 0.25:
				return &"pulled"
			return &"closed"
		&"prop_veg_bag":
			if p >= 0.85:
				return &"inboard"
			if p > 0.15:
				return &"held"
			return &"seat"
		&"prop_hot_cup":
			return &"held" if p > 0.25 else &"full"
		&"prop_noodle_bowl":
			return &"held" if p > 0.25 else &"hot"
		&"prop_phone":
			if verb == NarrativeTypes.GestureVerb.FLIP:
				return &"face_down" if p >= 0.50 else &"face_up_unread"
			return &"listening" if p > 0.15 else &"face_up_unread"
	return get_default_state(cid)


## Discrete tangerine peel stage 0 -> 3 (`0=whole`, `1=cracked/held`, `2=half_peel`, `3=peeled`).
static func peel_stage_from_progress(progress: float) -> int:
	var p: float = clampf(progress, 0.0, 1.0)
	if p >= 0.92:
		return 3
	if p >= 0.55:
		return 2
	if p >= 0.20:
		return 1
	return 0


static func supports_warm_steam(prop_id: StringName) -> bool:
	var cid: StringName = canonicalize_prop_id(prop_id)
	return cid == &"prop_noodle_bowl" \
		or cid == &"prop_hot_cup" \
		or cid == &"prop_warm_bag" \
		or cid == &"prop_riceball" \
		or cid == &"prop_thermos"


## Recommended physical traits for configuring a `TactileProp` from its `prop_node_id`.
static func get_prop_traits(prop_id: StringName) -> Dictionary[StringName, Variant]:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var traits: Dictionary[StringName, Variant] = {
		&"weight": 1.0,
		&"preserve_partial": false,
		&"is_rotary_dial": false,
		&"is_stamp_prop": false,
		&"slide_axis": Vector2(0.0, -1.0),
		&"max_drag_offset_px": 36.0,
		&"rim_tint": Color(0.95, 0.71, 0.43, 1.0),
		&"steam_offset": Vector2(0.0, -56.0),
		&"steam_size": Vector2(96.0, 148.0),
		&"default_verb": NarrativeTypes.GestureVerb.HOLD,
	}
	match cid:
		&"prop_tissue_pack":
			traits[&"weight"] = 0.65
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PEEL
		&"prop_veg_bag":
			traits[&"weight"] = 0.75
			traits[&"slide_axis"] = Vector2(1.0, 0.0)
			traits[&"max_drag_offset_px"] = 64.0
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_fog_glass":
			traits[&"weight"] = 1.0
			traits[&"preserve_partial"] = true
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.WIPE
		&"prop_riceball":
			traits[&"weight"] = 0.85
			traits[&"steam_offset"] = Vector2(0.0, -48.0)
			traits[&"steam_size"] = Vector2(84.0, 128.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_phone":
			traits[&"weight"] = 0.95
			traits[&"rim_tint"] = Color(0.56, 0.65, 0.74, 1.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.FLIP
		&"prop_rain_window":
			traits[&"weight"] = 1.15
			traits[&"preserve_partial"] = true
			traits[&"slide_axis"] = Vector2(1.0, 0.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.WIPE
		&"prop_voice_lamp":
			traits[&"weight"] = 0.9
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_warm_bag":
			traits[&"weight"] = 1.1
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"steam_offset"] = Vector2(0.0, -64.0)
			traits[&"steam_size"] = Vector2(80.0, 136.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.HOLD
		&"prop_calendar_note":
			traits[&"weight"] = 0.55
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"max_drag_offset_px"] = 28.0
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PEEL
		&"prop_hot_cup":
			traits[&"weight"] = 1.05
			traits[&"steam_offset"] = Vector2(0.0, -56.0)
			traits[&"steam_size"] = Vector2(92.0, 144.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.HOLD
		&"prop_noodle_bowl":
			traits[&"weight"] = 1.35
			traits[&"steam_offset"] = Vector2(0.0, -64.0)
			traits[&"steam_size"] = Vector2(144.0, 196.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.HOLD
		&"prop_tangerine":
			traits[&"weight"] = 0.85
			traits[&"preserve_partial"] = true
			traits[&"slide_axis"] = Vector2(1.0, 0.2)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PEEL
		&"prop_radio":
			traits[&"weight"] = 1.2
			traits[&"is_rotary_dial"] = true
			traits[&"preserve_partial"] = true
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PEEL
		&"prop_desk_lamp":
			traits[&"weight"] = 1.1
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_thermos":
			traits[&"weight"] = 1.3
			traits[&"slide_axis"] = Vector2(-1.0, 0.25)
			traits[&"steam_offset"] = Vector2(0.0, -76.0)
			traits[&"steam_size"] = Vector2(76.0, 132.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.POUR
		&"prop_fold_seal":
			traits[&"weight"] = 0.75
			traits[&"is_stamp_prop"] = true
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_red_stool":
			traits[&"weight"] = 1.15
			traits[&"slide_axis"] = Vector2(1.0, 0.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PLACE
		&"prop_umbrella":
			traits[&"weight"] = 0.95
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.PEEL
		&"prop_sunset_photo":
			traits[&"weight"] = 0.55
			traits[&"slide_axis"] = Vector2(0.0, -1.0)
			traits[&"default_verb"] = NarrativeTypes.GestureVerb.FLIP
	return traits


## Computes gesture-specific sensory life cues (steam, warm glow, peel stage, phone vibration,
## radio clarity, lamp glow, stamp settle) for driving shaders and visual micro-juice cleanly.
static func compute_life_cue(
	prop_id: StringName,
	state_name: StringName,
	progress: float,
	reduced_motion: bool
) -> Dictionary[StringName, float]:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var p: float = clampf(progress, 0.0, 1.0)
	var cue: Dictionary[StringName, float] = {
		&"steam_amount": 0.0,
		&"steam_rise_speed": 0.30,
		&"steam_curl_amp": 0.09,
		&"warm_glow": 0.0,
		&"peel_stage": 0.0,
		&"vibration_amp": 0.0,
		&"radio_clarity": 0.0,
		&"stamp_settle": 0.0,
		&"lamp_delay_sec": 0.0,
	}

	match cid:
		&"prop_tangerine":
			var stage: int = peel_stage_from_progress(p)
			if state_name == &"peeled" or state_name == &"wedge_saved":
				stage = 3
			elif state_name == &"half_peel" or state_name == &"torn":
				stage = maxi(stage, 2)
			elif state_name == &"held":
				stage = maxi(stage, 1)
			cue[&"peel_stage"] = float(stage)
			cue[&"warm_glow"] = 0.08 * float(stage) / 3.0

		&"prop_fog_glass", &"prop_rain_window":
			var clear_factor: float = 1.0 if (state_name == &"cleared" or state_name == &"wiped" or state_name == &"ajar") else p
			# Wiping fog reveals the warm convenience store / streetlight amber underneath.
			cue[&"warm_glow"] = clampf(0.10 + clear_factor * 0.55, 0.0, 0.65)

		&"prop_noodle_bowl":
			if state_name == &"cold" or state_name == &"saved":
				cue[&"steam_amount"] = 0.0
			elif state_name == &"covered":
				cue[&"steam_amount"] = lerpf(0.18, 0.42, p)
			elif state_name == &"held":
				cue[&"steam_amount"] = lerpf(0.54, 0.72, p)
				cue[&"steam_rise_speed"] = 0.40
				cue[&"warm_glow"] = 0.24
			else:
				cue[&"steam_amount"] = lerpf(0.45, 0.68, p)
				cue[&"steam_rise_speed"] = lerpf(0.32, 0.42, p)
				cue[&"warm_glow"] = lerpf(0.12, 0.26, p)

		&"prop_hot_cup":
			if state_name == &"empty" or state_name == &"cooled":
				cue[&"steam_amount"] = 0.0
			elif state_name == &"held":
				cue[&"steam_amount"] = lerpf(0.48, 0.65, p)
				cue[&"steam_rise_speed"] = 0.38
				cue[&"warm_glow"] = 0.28
			else:
				cue[&"steam_amount"] = lerpf(0.34, 0.58, p)
				cue[&"steam_rise_speed"] = lerpf(0.28, 0.38, p)
				cue[&"warm_glow"] = lerpf(0.08, 0.25, p)

		&"prop_warm_bag":
			if state_name == &"opened":
				cue[&"steam_amount"] = 0.52
				cue[&"steam_rise_speed"] = 0.36
				cue[&"warm_glow"] = 0.22
			elif state_name == &"held":
				cue[&"steam_amount"] = lerpf(0.26, 0.46, p)
				cue[&"warm_glow"] = lerpf(0.10, 0.22, p)
			else:
				cue[&"steam_amount"] = lerpf(0.22, 0.40, p)

		&"prop_riceball":
			if state_name == &"hot":
				cue[&"steam_amount"] = 0.50
				cue[&"warm_glow"] = 0.22
			elif state_name == &"heating":
				cue[&"steam_amount"] = lerpf(0.18, 0.44, p)
				cue[&"warm_glow"] = lerpf(0.12, 0.28, p)
			elif state_name == &"case_warm":
				cue[&"steam_amount"] = 0.16
				cue[&"warm_glow"] = 0.12

		&"prop_thermos":
			if state_name == &"pouring":
				cue[&"steam_amount"] = 0.58
				cue[&"steam_rise_speed"] = 0.44
				cue[&"warm_glow"] = 0.20
			elif state_name == &"lid_open":
				cue[&"steam_amount"] = lerpf(0.32, 0.52, p)
				cue[&"warm_glow"] = 0.14
			elif state_name == &"closed":
				cue[&"steam_amount"] = 0.08 * p

		&"prop_phone":
			if state_name == &"face_down":
				# Muffled wood-table vibration & thin warm seam under casing (art/05 §2.5).
				cue[&"vibration_amp"] = 0.0 if reduced_motion else 0.25
				cue[&"warm_glow"] = 0.14
			elif state_name == &"face_up_unread":
				cue[&"vibration_amp"] = 0.0 if reduced_motion else 1.50
				cue[&"warm_glow"] = 0.26
			elif state_name == &"listening":
				cue[&"vibration_amp"] = 0.0
				cue[&"warm_glow"] = 0.34
			elif state_name == &"paused":
				cue[&"vibration_amp"] = 0.0
				cue[&"warm_glow"] = 0.18

		&"prop_radio":
			var clarity: float = 0.0
			if state_name == &"tuned":
				clarity = 1.0
			elif state_name == &"low":
				clarity = 0.65
			elif state_name == &"static":
				clarity = clampf(p, 0.15, 0.95)
			else:
				clarity = p
			cue[&"radio_clarity"] = clarity
			cue[&"warm_glow"] = clampf(0.08 + clarity * 0.34, 0.0, 0.42)

		&"prop_desk_lamp":
			if state_name == &"high":
				cue[&"warm_glow"] = 0.55
			elif state_name == &"mid":
				cue[&"warm_glow"] = 0.36
			else:
				cue[&"warm_glow"] = 0.20

		&"prop_voice_lamp":
			cue[&"lamp_delay_sec"] = 0.0 if reduced_motion else 0.35
			if state_name == &"on" or state_name == &"left_on":
				cue[&"warm_glow"] = 0.44
			elif state_name == &"waking":
				cue[&"warm_glow"] = 0.22
			else:
				cue[&"warm_glow"] = 0.06

		&"prop_fold_seal":
			if state_name == &"stamped":
				cue[&"stamp_settle"] = 1.0
				cue[&"warm_glow"] = 0.22
			else:
				cue[&"stamp_settle"] = p * 0.75
				cue[&"warm_glow"] = 0.10 * p

	if reduced_motion:
		cue[&"steam_amount"] = cue[&"steam_amount"] * 0.65
		cue[&"vibration_amp"] = 0.0
	return cue


## Returns the exact `res://assets/props/*.png` path for `(prop_id, state_name)` when present
## on disk, or `""` when procedural painterly fallback will be used.
static func resolve_state_texture_path(prop_id: StringName, state_name: StringName) -> String:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var effective_state: StringName = state_name if state_name != &"" else get_default_state(cid)
	var candidates: Array[String] = _candidate_asset_paths(cid, prop_id, effective_state)
	for path: String in candidates:
		if ResourceLoader.exists(path):
			return path
	return ""


## Resolves the best texture for `(prop_id, state_name)`:
## 1) Real transparent PNG under `res://assets/props/` when present on disk.
## 2) Cached warm Chinese-realism painterly procedural `ImageTexture` fallback.
static func resolve_state_texture(prop_id: StringName, state_name: StringName) -> Texture2D:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var effective_state: StringName = state_name if state_name != &"" else get_default_state(cid)
	var found_path: String = resolve_state_texture_path(prop_id, effective_state)
	if found_path != "":
		var loaded: Resource = load(found_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return get_or_build_fallback_texture(cid, effective_state)


static func get_or_build_fallback_texture(prop_id: StringName, state_name: StringName) -> ImageTexture:
	var cid: StringName = canonicalize_prop_id(prop_id)
	var st: StringName = state_name if state_name != &"" else get_default_state(cid)
	var cache_key: String = "%s::%s" % [String(cid), String(st)]
	if _fallback_cache.has(cache_key):
		return _fallback_cache[cache_key]

	var img: Image = _paint_fallback_prop(cid, st, FALLBACK_TEX_SIZE)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_fallback_cache[cache_key] = tex
	return tex


static func clear_fallback_cache() -> void:
	_fallback_cache.clear()


static func _candidate_asset_paths(
	canonical_id: StringName,
	raw_id: StringName,
	state_name: StringName
) -> Array[String]:
	var paths: Array[String] = []
	var c_str: String = String(canonical_id)
	var r_str: String = String(raw_id)
	var b_str: String = String(get_brief_alias(canonical_id))
	var s_str: String = String(state_name)

	# State-specific art/05 & canonical filenames
	paths.append("%s%s_%s_512.png" % [PROPS_ASSET_DIR, c_str, s_str])
	paths.append("%s%s_%s.png" % [PROPS_ASSET_DIR, c_str, s_str])
	if b_str != c_str:
		paths.append("%s%s_%s.png" % [PROPS_ASSET_DIR, b_str, s_str])
	if r_str != c_str and r_str != b_str:
		paths.append("%s%s_%s.png" % [PROPS_ASSET_DIR, r_str, s_str])

	# Exact landed transparent RGBA PNG mappings (`V10_PROP_PNG_FILES` + `LANDED_PROP_PNG_FILES`)
	if V10_PROP_PNG_FILES.has(raw_id):
		paths.append(V10_PROP_PNG_FILES[raw_id])
	if LANDED_PROP_PNG_FILES.has(raw_id) and raw_id != &"prop_tangerine" and raw_id != &"prop_phone":
		paths.append(LANDED_PROP_PNG_FILES[raw_id])
	match canonical_id:
		&"prop_tangerine":
			if state_name == &"peeled" or state_name == &"half_peel" or state_name == &"torn" or state_name == &"wedge_saved":
				paths.append(LANDED_PROP_PNG_FILES[&"prop_tangerine_peeled"])
			paths.append(LANDED_PROP_PNG_FILES[&"prop_tangerine_whole"])
		&"prop_phone":
			if state_name == &"face_down":
				paths.append(LANDED_PROP_PNG_FILES[&"prop_phone_flipped"])
			paths.append(LANDED_PROP_PNG_FILES[&"prop_phone_idle"])
		&"prop_noodle_bowl":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_steaming_bowl"])
		&"prop_hot_cup":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_hot_mug"])
		&"prop_warm_bag":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_porridge_bag"])
		&"prop_veg_bag":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_veggie_bag"])
		&"prop_fold_seal":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_envelope_stamp"])
		&"prop_calendar_note":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_calendar_note"])
		&"prop_riceball":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_riceball"])
		&"prop_radio":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_radio"])
		&"prop_desk_lamp":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_desk_lamp"])
		&"prop_tissue_pack":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_tissue_pack"])
		&"prop_fog_glass":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_fog_glass"])
		&"prop_rain_window":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_rain_window"])
		&"prop_voice_lamp":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_voice_lamp"])
		&"prop_thermos":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_thermos"])
		&"prop_red_stool":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_red_stool"])
		&"prop_umbrella":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_umbrella"])
		&"prop_sunset_photo":
			paths.append(LANDED_PROP_PNG_FILES[&"prop_sunset_photo"])

	# Base prop PNG fallbacks
	paths.append("%s%s.png" % [PROPS_ASSET_DIR, c_str])
	if b_str != c_str:
		paths.append("%s%s.png" % [PROPS_ASSET_DIR, b_str])
	if r_str != c_str and r_str != b_str:
		paths.append("%s%s.png" % [PROPS_ASSET_DIR, r_str])
	return paths


## Paints a warm, grounded, painterly silhouette RGBA8 image per prop & visual state so every
## single prop reads unmistakably even before artist PNG plates are dropped into res://assets/props/.
static func _paint_fallback_prop(cid: StringName, st: StringName, size: int) -> Image:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var fsize: float = float(size)
	var cx: float = fsize * 0.5
	var cy: float = fsize * 0.52

	match cid:
		&"prop_tangerine":
			var peel_lvl: int = 0
			if st == &"held":
				peel_lvl = 1
			elif st == &"half_peel" or st == &"torn":
				peel_lvl = 2
			elif st == &"peeled" or st == &"wedge_saved":
				peel_lvl = 3
			# Soft warm ground contact shadow
			_draw_ellipse(img, cx, cy + fsize * 0.27, fsize * 0.24, fsize * 0.07, Color(0.24, 0.20, 0.18, 0.35))
			# Inner juicy pulp exposed on peel stages >= 2
			if peel_lvl >= 2:
				_draw_ellipse(img, cx, cy, fsize * 0.24, fsize * 0.22, Color(0.94, 0.62, 0.26, 1.0))
				_draw_ellipse(img, cx, cy - fsize * 0.02, fsize * 0.21, fsize * 0.18, Color(0.96, 0.72, 0.36, 1.0))
				# White pith veins
				_draw_rect(img, cx - 2.0, cy - fsize * 0.20, 4.0, fsize * 0.38, Color(0.95, 0.89, 0.79, 0.72))
				_draw_rect(img, cx - fsize * 0.19, cy - 2.0, fsize * 0.38, 4.0, Color(0.95, 0.89, 0.79, 0.65))
			# Peel shell coverage shrinks smoothly across stages 0 -> 3
			if peel_lvl == 0:
				_draw_ellipse(img, cx, cy, fsize * 0.28, fsize * 0.25, Color(0.88, 0.45, 0.17, 1.0))
				_draw_ellipse(img, cx - fsize * 0.06, cy - fsize * 0.06, fsize * 0.14, fsize * 0.11, Color(0.95, 0.59, 0.25, 0.85))
				_draw_ellipse(img, cx, cy - fsize * 0.22, fsize * 0.05, fsize * 0.03, Color(0.32, 0.46, 0.26, 1.0))
			elif peel_lvl == 1:
				_draw_ellipse(img, cx, cy, fsize * 0.28, fsize * 0.25, Color(0.88, 0.46, 0.18, 1.0))
				# Cracked pith slit near stem
				_draw_ellipse(img, cx + fsize * 0.07, cy - fsize * 0.13, fsize * 0.08, fsize * 0.05, Color(0.95, 0.88, 0.76, 1.0))
				_draw_ellipse(img, cx + fsize * 0.08, cy - fsize * 0.12, fsize * 0.04, fsize * 0.03, Color(0.95, 0.65, 0.26, 1.0))
			elif peel_lvl == 2:
				# Bottom half peel cup + curled peel flap
				_draw_half_ellipse(img, cx, cy + fsize * 0.02, fsize * 0.29, fsize * 0.24, true, Color(0.86, 0.44, 0.16, 1.0))
				_draw_ellipse(img, cx + fsize * 0.24, cy + fsize * 0.12, fsize * 0.11, fsize * 0.07, Color(0.93, 0.84, 0.70, 1.0))
			else:
				# Spread star peel resting under peeled segments
				_draw_ellipse(img, cx - fsize * 0.20, cy + fsize * 0.18, fsize * 0.14, fsize * 0.07, Color(0.86, 0.44, 0.16, 1.0))
				_draw_ellipse(img, cx + fsize * 0.21, cy + fsize * 0.17, fsize * 0.14, fsize * 0.07, Color(0.86, 0.44, 0.16, 1.0))
				_draw_ellipse(img, cx, cy + fsize * 0.23, fsize * 0.18, fsize * 0.06, Color(0.92, 0.82, 0.68, 0.95))

		&"prop_noodle_bowl":
			_draw_ellipse(img, cx, cy + fsize * 0.26, fsize * 0.30, fsize * 0.07, Color(0.22, 0.20, 0.18, 0.36))
			# Coarse warm ceramic bowl body
			_draw_half_ellipse(img, cx, cy - fsize * 0.02, fsize * 0.35, fsize * 0.30, true, Color(0.84, 0.79, 0.72, 1.0))
			_draw_rect(img, cx - fsize * 0.16, cy + fsize * 0.22, fsize * 0.32, fsize * 0.05, Color(0.73, 0.68, 0.62, 1.0))
			# Rim & soup contents
			_draw_ellipse(img, cx, cy - fsize * 0.02, fsize * 0.35, fsize * 0.11, Color(0.90, 0.86, 0.79, 1.0))
			if st == &"covered":
				_draw_ellipse(img, cx, cy - fsize * 0.06, fsize * 0.34, fsize * 0.11, Color(0.86, 0.82, 0.75, 1.0))
			elif st == &"saved":
				_draw_ellipse(img, cx, cy - fsize * 0.02, fsize * 0.29, fsize * 0.08, Color(0.79, 0.74, 0.67, 1.0))
			else:
				var broth: Color = Color(0.79, 0.62, 0.38, 1.0) if st != &"cold" else Color(0.66, 0.58, 0.48, 1.0)
				_draw_ellipse(img, cx, cy - fsize * 0.01, fsize * 0.29, fsize * 0.08, broth)
				# Scallion green flecks
				_draw_ellipse(img, cx - fsize * 0.08, cy - fsize * 0.01, 6.0, 3.0, Color(0.38, 0.56, 0.34, 0.95))
				_draw_ellipse(img, cx + fsize * 0.09, cy, 5.0, 3.0, Color(0.38, 0.56, 0.34, 0.95))

		&"prop_hot_cup":
			_draw_ellipse(img, cx, cy + fsize * 0.28, fsize * 0.22, fsize * 0.06, Color(0.22, 0.20, 0.19, 0.35))
			# Handle
			_draw_ellipse(img, cx + fsize * 0.21, cy + fsize * 0.02, fsize * 0.10, fsize * 0.13, Color(0.86, 0.82, 0.76, 1.0))
			_draw_ellipse(img, cx + fsize * 0.20, cy + fsize * 0.02, fsize * 0.05, fsize * 0.08, Color(0.0, 0.0, 0.0, 0.0))
			# Porcelain mug body
			_draw_rect(img, cx - fsize * 0.19, cy - fsize * 0.18, fsize * 0.38, fsize * 0.44, Color(0.90, 0.86, 0.80, 1.0))
			_draw_ellipse(img, cx, cy + fsize * 0.25, fsize * 0.19, fsize * 0.06, Color(0.82, 0.77, 0.71, 1.0))
			_draw_ellipse(img, cx, cy - fsize * 0.18, fsize * 0.19, fsize * 0.06, Color(0.94, 0.91, 0.85, 1.0))
			if st != &"empty":
				var tea_col: Color = Color(0.76, 0.55, 0.32, 1.0) if st != &"cooled" else Color(0.62, 0.52, 0.42, 1.0)
				_draw_ellipse(img, cx, cy - fsize * 0.17, fsize * 0.15, fsize * 0.04, tea_col)

		&"prop_phone":
			var body_x: float = cx - fsize * 0.18
			var body_y: float = cy - fsize * 0.32
			var body_w: float = fsize * 0.36
			var body_h: float = fsize * 0.62
			_draw_rect(img, body_x + 4.0, body_y + 6.0, body_w, body_h, Color(0.18, 0.20, 0.24, 0.35))
			if st == &"face_down":
				# Matte slate back casing + subtle camera bump + warm desk light seam
				_draw_rect(img, body_x, body_y, body_w, body_h, Color(0.28, 0.33, 0.39, 1.0))
				_draw_rect(img, body_x + 10.0, body_y + 12.0, fsize * 0.11, fsize * 0.15, Color(0.20, 0.24, 0.30, 1.0))
				_draw_ellipse(img, body_x + 18.0, body_y + 22.0, 5.0, 5.0, Color(0.38, 0.44, 0.52, 1.0))
				_draw_rect(img, body_x - 2.0, body_y + body_h - 3.0, body_w + 4.0, 4.0, Color(0.92, 0.78, 0.54, 0.68))
			else:
				_draw_rect(img, body_x, body_y, body_w, body_h, Color(0.22, 0.26, 0.31, 1.0))
				var scr_col: Color = Color(0.24, 0.30, 0.37, 1.0)
				if st == &"face_up_unread":
					scr_col = Color(0.68, 0.74, 0.78, 1.0)
				elif st == &"listening":
					scr_col = Color(0.84, 0.79, 0.70, 1.0)
				elif st == &"paused":
					scr_col = Color(0.75, 0.74, 0.72, 1.0)
				_draw_rect(img, body_x + 6.0, body_y + 10.0, body_w - 12.0, body_h - 20.0, scr_col)
				if st != &"pocket_dark":
					# Voice message bubble bar (no baked text)
					_draw_rect(img, body_x + 14.0, cy - 8.0, body_w - 28.0, 18.0, Color(0.66, 0.80, 0.56, 0.92))
					if st == &"face_up_unread":
						_draw_ellipse(img, body_x + body_w - 14.0, cy - 16.0, 4.5, 4.5, Color(0.88, 0.56, 0.36, 1.0))

		&"prop_fog_glass", &"prop_rain_window":
			# Aluminum frame + warm translucent glass pane
			var pad: float = fsize * 0.10
			var pane_col: Color = Color(0.84, 0.80, 0.73, 0.72) if st == &"fogged" or st == &"closed_rain" else Color(0.92, 0.76, 0.52, 0.42)
			_draw_rect(img, pad, pad, fsize - pad * 2.0, fsize - pad * 2.0, Color(0.45, 0.49, 0.53, 0.95))
			_draw_rect(img, pad + 8.0, pad + 8.0, fsize - (pad + 8.0) * 2.0, fsize - (pad + 8.0) * 2.0, pane_col)
			if st == &"ajar":
				_draw_rect(img, fsize - pad - 24.0, pad + 8.0, 16.0, fsize - (pad + 8.0) * 2.0, Color(0.95, 0.84, 0.62, 0.55))

		&"prop_radio":
			# Retro warm timber-and-cream table radio
			var rx: float = cx - fsize * 0.36
			var ry: float = cy - fsize * 0.18
			var rw: float = fsize * 0.72
			var rh: float = fsize * 0.42
			_draw_rect(img, rx, ry, rw, rh, Color(0.48, 0.35, 0.26, 1.0))
			_draw_rect(img, rx + 8.0, ry + 8.0, rw * 0.52, rh - 16.0, Color(0.79, 0.73, 0.63, 1.0))
			# Tuning dial strip & indicator needle
			_draw_rect(img, rx + rw * 0.58, ry + 12.0, rw * 0.34, rh * 0.28, Color(0.28, 0.30, 0.32, 1.0))
			var needle_x: float = rx + rw * (0.78 if st == &"tuned" else 0.67)
			_draw_rect(img, needle_x, ry + 12.0, 3.0, rh * 0.28, Color(0.94, 0.64, 0.30, 1.0))
			# Pilot LED + rotary knob
			var led_col: Color = Color(0.32, 0.28, 0.26, 1.0)
			if st == &"tuned":
				led_col = Color(0.95, 0.68, 0.30, 1.0)
			elif st == &"static" or st == &"low":
				led_col = Color(0.76, 0.48, 0.24, 1.0)
			_draw_ellipse(img, rx + rw * 0.63, ry + rh * 0.66, 5.0, 5.0, led_col)
			_draw_ellipse(img, rx + rw * 0.82, ry + rh * 0.66, 14.0, 14.0, Color(0.33, 0.29, 0.27, 1.0))
			_draw_ellipse(img, rx + rw * 0.82, ry + rh * 0.66, 10.0, 10.0, Color(0.84, 0.78, 0.68, 1.0))

		&"prop_fold_seal":
			# Warm folded linen paper + cinnabar stamp seal
			var px: float = cx - fsize * 0.30
			var py: float = cy - fsize * 0.24
			var pw: float = fsize * 0.60
			var ph: float = fsize * (0.48 if st == &"flat" else 0.34)
			_draw_rect(img, px + 4.0, py + 6.0, pw, ph, Color(0.24, 0.21, 0.19, 0.30))
			_draw_rect(img, px, py, pw, ph, Color(0.93, 0.89, 0.81, 1.0))
			if st == &"folding" or st == &"folded" or st == &"keepsake_in" or st == &"stamped":
				_draw_rect(img, px, py + ph * 0.48, pw, 3.0, Color(0.82, 0.76, 0.67, 0.90))
			if st == &"stamped":
				# Authentic soft cinnabar seal mark
				_draw_ellipse(img, cx + fsize * 0.08, py + ph * 0.56, 15.0, 14.0, Color(0.76, 0.27, 0.22, 0.92))
				_draw_ellipse(img, cx + fsize * 0.08, py + ph * 0.56, 9.0, 8.0, Color(0.86, 0.36, 0.28, 0.88))

		&"prop_desk_lamp":
			# 2700K warm cream-shade desk lamp
			_draw_ellipse(img, cx, cy + fsize * 0.30, fsize * 0.22, fsize * 0.07, Color(0.36, 0.31, 0.27, 1.0))
			_draw_rect(img, cx - 5.0, cy - fsize * 0.08, 10.0, fsize * 0.36, Color(0.45, 0.38, 0.32, 1.0))
			var shade_col: Color = Color(0.88, 0.72, 0.45, 1.0)
			if st == &"high":
				shade_col = Color(0.96, 0.84, 0.58, 1.0)
			elif st == &"low":
				shade_col = Color(0.74, 0.59, 0.39, 1.0)
			_draw_ellipse(img, cx, cy - fsize * 0.14, fsize * 0.26, fsize * 0.16, shade_col)

		&"prop_voice_lamp":
			# Old apartment stairwell wall lamp fixture
			var glow_col: Color = Color(0.55, 0.54, 0.50, 1.0)
			if st == &"on" or st == &"left_on":
				glow_col = Color(0.95, 0.82, 0.54, 1.0)
			elif st == &"waking":
				glow_col = Color(0.82, 0.64, 0.38, 1.0)
			_draw_ellipse(img, cx, cy, fsize * 0.24, fsize * 0.24, Color(0.42, 0.42, 0.40, 0.95))
			_draw_ellipse(img, cx, cy, fsize * 0.18, fsize * 0.18, glow_col)

		&"prop_thermos":
			# Retro terracotta-red & cream Chinese floral thermos
			_draw_rect(img, cx - fsize * 0.16, cy - fsize * 0.24, fsize * 0.32, fsize * 0.52, Color(0.74, 0.33, 0.26, 1.0))
			_draw_rect(img, cx - fsize * 0.16, cy - fsize * 0.04, fsize * 0.32, fsize * 0.12, Color(0.90, 0.84, 0.73, 0.85))
			var cap_y: float = cy - fsize * (0.36 if st == &"lid_open" or st == &"pouring" else 0.31)
			_draw_rect(img, cx - fsize * 0.11, cap_y, fsize * 0.22, fsize * 0.09, Color(0.88, 0.84, 0.77, 1.0))

		&"prop_warm_bag":
			# Insulated ginger-porridge canvas/thermal pouch hanging from handle
			_draw_ellipse(img, cx, cy - fsize * 0.26, fsize * 0.13, fsize * 0.10, Color(0.75, 0.68, 0.58, 1.0))
			_draw_ellipse(img, cx, cy - fsize * 0.25, fsize * 0.08, fsize * 0.06, Color(0.0, 0.0, 0.0, 0.0))
			_draw_rect(img, cx - fsize * 0.23, cy - fsize * 0.18, fsize * 0.46, fsize * 0.44, Color(0.82, 0.72, 0.56, 1.0))
			if st == &"opened":
				_draw_ellipse(img, cx, cy - fsize * 0.16, fsize * 0.18, fsize * 0.07, Color(0.92, 0.84, 0.68, 1.0))

		&"prop_calendar_note":
			# Old red-grid paper calendar note (zero baked CJK text)
			var h_scale: float = 0.22 if st == &"tucked" else (0.36 if st == &"lifted" else 0.48)
			_draw_rect(img, cx - fsize * 0.24, cy - fsize * h_scale * 0.5, fsize * 0.48, fsize * h_scale, Color(0.94, 0.90, 0.82, 1.0))
			_draw_rect(img, cx - fsize * 0.24, cy - fsize * h_scale * 0.5, fsize * 0.48, 8.0, Color(0.78, 0.33, 0.28, 0.85))

		&"prop_riceball":
			# Triangle warm onigiri wrapped in crisp nori
			_draw_ellipse(img, cx, cy + fsize * 0.04, fsize * 0.24, fsize * 0.22, Color(0.94, 0.91, 0.84, 1.0))
			_draw_rect(img, cx - fsize * 0.13, cy + fsize * 0.02, fsize * 0.26, fsize * 0.22, Color(0.22, 0.27, 0.24, 1.0))

		&"prop_tissue_pack":
			# Soft pocket tissue pack with white tissue corner pulling out
			_draw_rect(img, cx - fsize * 0.26, cy - fsize * 0.14, fsize * 0.52, fsize * 0.32, Color(0.76, 0.82, 0.86, 1.0))
			if st == &"pulled" or st == &"placed":
				_draw_ellipse(img, cx, cy - fsize * 0.18, fsize * 0.18, fsize * 0.12, Color(0.95, 0.94, 0.91, 0.96))

		&"prop_veg_bag":
			# Translucent market bag + fresh green bok choy leaves poking out
			_draw_ellipse(img, cx - fsize * 0.06, cy - fsize * 0.16, fsize * 0.14, fsize * 0.18, Color(0.36, 0.56, 0.33, 1.0))
			_draw_ellipse(img, cx + fsize * 0.08, cy - fsize * 0.14, fsize * 0.13, fsize * 0.16, Color(0.42, 0.62, 0.36, 1.0))
			_draw_rect(img, cx - fsize * 0.22, cy - fsize * 0.08, fsize * 0.44, fsize * 0.36, Color(0.87, 0.78, 0.72, 0.82))

		_:
			_draw_ellipse(img, cx, cy, fsize * 0.26, fsize * 0.22, Color(0.86, 0.74, 0.56, 1.0))

	return img


static func _draw_rect(img: Image, x0: float, y0: float, w: float, h: float, col: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var min_x: int = clampi(int(floorf(x0)), 0, iw - 1)
	var max_x: int = clampi(int(ceilf(x0 + w)), 0, iw)
	var min_y: int = clampi(int(floorf(y0)), 0, ih - 1)
	var max_y: int = clampi(int(ceilf(y0 + h)), 0, ih)
	for y: int in range(min_y, max_y):
		for x: int in range(min_x, max_x):
			img.set_pixel(x, y, col)


static func _draw_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var min_x: int = clampi(int(floorf(cx - rx)), 0, iw - 1)
	var max_x: int = clampi(int(ceilf(cx + rx)), 0, iw - 1)
	var min_y: int = clampi(int(floorf(cy - ry)), 0, ih - 1)
	var max_y: int = clampi(int(ceilf(cy + ry)), 0, ih - 1)
	var inv_rx: float = 1.0 / maxf(rx, 0.001)
	var inv_ry: float = 1.0 / maxf(ry, 0.001)
	for y: int in range(min_y, max_y + 1):
		var ny: float = (float(y) - cy) * inv_ry
		var ny2: float = ny * ny
		if ny2 > 1.0:
			continue
		for x: int in range(min_x, max_x + 1):
			var nx: float = (float(x) - cx) * inv_rx
			if nx * nx + ny2 <= 1.0:
				img.set_pixel(x, y, col)


static func _draw_half_ellipse(
	img: Image,
	cx: float,
	cy: float,
	rx: float,
	ry: float,
	lower_half: bool,
	col: Color
) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var min_x: int = clampi(int(floorf(cx - rx)), 0, iw - 1)
	var max_x: int = clampi(int(ceilf(cx + rx)), 0, iw - 1)
	var min_y: int = clampi(int(floorf(cy)) if lower_half else int(floorf(cy - ry)), 0, ih - 1)
	var max_y: int = clampi(int(ceilf(cy + ry)) if lower_half else int(ceilf(cy)), 0, ih - 1)
	var inv_rx: float = 1.0 / maxf(rx, 0.001)
	var inv_ry: float = 1.0 / maxf(ry, 0.001)
	for y: int in range(min_y, max_y + 1):
		var ny: float = (float(y) - cy) * inv_ry
		var ny2: float = ny * ny
		if ny2 > 1.0:
			continue
		for x: int in range(min_x, max_x + 1):
			var nx: float = (float(x) - cx) * inv_rx
			if nx * nx + ny2 <= 1.0:
				img.set_pixel(x, y, col)
