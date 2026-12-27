class_name V10SceneExtensionRegistry
extends RefCounted

## Unified v10.0 Extension Registry for 《给明天留一份》.
## Single strictly-typed source of truth connecting:
##   - All 10 scenes: scene_00..scene_05 (delegating core presets to SceneAtmospherePresets)
##     + 4 new v10 scenes (scene_06_rainy_balcony_pothos, scene_07_alley_parcel_bench,
##       scene_08_midnight_kitchen_corner, scene_09_keepsake_desk_workbench)
##   - All 37 transparent RGBA props: 21 existing (`res://assets/props/*.png`)
##     + 16 v10 props (`res://assets/props/v10/*.png`)
##   - All 18 handcrafted Blender 3D GLB keepsakes (`res://assets/models/v10/*.glb`)
##     plus extended v10 GLB bindings so every prop & keepsake resolves a real 2D PNG icon,
##     real 3D `.glb` inspectable model path, <= 8 char display title, and cozy workbench
##     camera distance/tilt.
##
## Zero static Resource/Texture caches -> guaranteed 0 ObjectDB / Resource leaks at exit.

const PROPS_EXISTING_DIR: String = "res://assets/props/"
const PROPS_V10_DIR: String = "res://assets/props/v10/"
const MODELS_V10_DIR: String = "res://assets/models/v10/"
const EXPLORE_V10_DIR: String = "res://data/v10/explore/"
const SCENES_ART_DIR: String = "res://assets/scenes/"
const AMBIENT_AUDIO_DIR: String = "res://assets/audio/ambient/"

const MAX_DISPLAY_TITLE_CHARS: int = 8
const DEFAULT_WORKBENCH_FOV_DEG: float = 34.0
const WORKBENCH_MIN_DISTANCE: float = 0.32
const WORKBENCH_MAX_DISTANCE: float = 1.20
const WORKBENCH_MIN_TILT_DEG: float = 10.0
const WORKBENCH_MAX_TILT_DEG: float = 40.0

const HOTSPOT_SAFE_X_MIN: float = 0.08
const HOTSPOT_SAFE_X_MAX: float = 0.92
const HOTSPOT_SAFE_Y_MIN: float = 0.16
const HOTSPOT_SAFE_Y_MAX: float = 0.78

## Canonical 10 Scene IDs (6 existing + 4 new v10).
const STAGE_TITLE: StringName = SceneAtmospherePresets.STAGE_TITLE
const STAGE_COMMUTE_STORE: StringName = SceneAtmospherePresets.STAGE_COMMUTE_STORE
const STAGE_NIGHT_DESK: StringName = SceneAtmospherePresets.STAGE_NIGHT_DESK
const STAGE_HALLWAY_AWNING: StringName = SceneAtmospherePresets.STAGE_HALLWAY_AWNING
const STAGE_DUSK_KITCHEN: StringName = SceneAtmospherePresets.STAGE_DUSK_KITCHEN
const STAGE_MORNING_WINDOW: StringName = SceneAtmospherePresets.STAGE_MORNING_WINDOW
const STAGE_RAINY_BALCONY: StringName = &"scene_06_rainy_balcony_pothos"
const STAGE_ALLEY_PARCEL_BENCH: StringName = &"scene_07_alley_parcel_bench"
const STAGE_MIDNIGHT_KITCHEN: StringName = &"scene_08_midnight_kitchen_corner"
const STAGE_KEEPSAKE_WORKBENCH: StringName = &"scene_09_keepsake_desk_workbench"

const CANONICAL_10_SCENE_IDS: Array[StringName] = [
	STAGE_TITLE,
	STAGE_COMMUTE_STORE,
	STAGE_NIGHT_DESK,
	STAGE_HALLWAY_AWNING,
	STAGE_DUSK_KITCHEN,
	STAGE_MORNING_WINDOW,
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL_BENCH,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

const V10_NEW_SCENE_IDS: Array[StringName] = [
	STAGE_RAINY_BALCONY,
	STAGE_ALLEY_PARCEL_BENCH,
	STAGE_MIDNIGHT_KITCHEN,
	STAGE_KEEPSAKE_WORKBENCH,
]

## All 21 existing transparent RGBA prop IDs (`res://assets/props/*.png`).
const EXISTING_21_PROP_IDS: Array[StringName] = [
	&"prop_calendar_note",
	&"prop_desk_lamp",
	&"prop_envelope_stamp",
	&"prop_fog_glass",
	&"prop_hot_mug",
	&"prop_phone_flipped",
	&"prop_phone_idle",
	&"prop_porridge_bag",
	&"prop_radio",
	&"prop_rain_window",
	&"prop_red_stool",
	&"prop_riceball",
	&"prop_steaming_bowl",
	&"prop_sunset_photo",
	&"prop_tangerine_peeled",
	&"prop_tangerine_whole",
	&"prop_thermos",
	&"prop_tissue_pack",
	&"prop_umbrella",
	&"prop_veggie_bag",
	&"prop_voice_lamp",
]

## All 16 new v10 transparent RGBA prop IDs (`res://assets/props/v10/*.png`).
const V10_16_PROP_IDS: Array[StringName] = [
	&"prop_bus_card",
	&"prop_clothes_pole",
	&"prop_garlic_cloves",
	&"prop_ginger_mug",
	&"prop_house_keys",
	&"prop_kettle",
	&"prop_nightlight",
	&"prop_osmanthus_bookmark",
	&"prop_parcel_box",
	&"prop_pothos_pot",
	&"prop_slippers",
	&"prop_steamed_bun",
	&"prop_stray_cat",
	&"prop_watering_can",
	&"prop_wax_stamp_tool",
	&"prop_wonton_box",
]

## All 18 canonical handcrafted Blender 3D GLB keepsake IDs (`res://assets/models/v10/*.glb`).
const CANONICAL_18_GLB_IDS: Array[StringName] = [
	&"noodle_bowl_3d",
	&"ceramic_mug_3d",
	&"tangerine_peeled_3d",
	&"smartphone_3d",
	&"desk_lamp_3d",
	&"floral_thermos_3d",
	&"porridge_bag_3d",
	&"vintage_radio_3d",
	&"calendar_notebook_3d",
	&"folded_umbrella_3d",
	&"onigiri_pack_3d",
	&"veggie_tote_3d",
	&"red_plastic_stool_3d",
	&"pothos_plant_3d",
	&"wooden_photo_frame_3d",
	&"heart_wax_seal_3d",
	&"keepsake_wooden_tray_3d",
	&"balcony_window_frame_3d",
]

const AMBIENCE_LOOP_PATHS: Dictionary[StringName, String] = {
	&"amb_rain_night": AMBIENT_AUDIO_DIR + "rain_night_loop.ogg",
	&"amb_room_warm": AMBIENT_AUDIO_DIR + "room_warm_loop.ogg",
	&"amb_morning_breeze": AMBIENT_AUDIO_DIR + "morning_breeze_loop.ogg",
}

## Alias table uniting v9 canonical prop IDs, v10 free-roam hotspot prop IDs, and story names
## onto the 37 registered RGBA prop IDs.
const PROP_ID_ALIASES: Dictionary[String, StringName] = {
	# v9 canonical 16 -> exact 21 RGBA asset prop IDs
	"prop_veg_bag": &"prop_veggie_bag",
	"prop_store_glass": &"prop_fog_glass",
	"prop_phone": &"prop_phone_idle",
	"prop_desk_phone": &"prop_phone_idle",
	"prop_voice_bar": &"prop_phone_idle",
	"prop_hall_switch": &"prop_voice_lamp",
	"prop_warm_bag": &"prop_porridge_bag",
	"prop_hot_cup": &"prop_hot_mug",
	"prop_warm_cup": &"prop_hot_mug",
	"prop_noodle_bowl": &"prop_steaming_bowl",
	"prop_hot_bowl": &"prop_steaming_bowl",
	"prop_tangerine": &"prop_tangerine_whole",
	"prop_fold_seal": &"prop_envelope_stamp",
	# v10 free-roam & explore JSON prop IDs -> exact 37 RGBA prop IDs
	"v10_prop_bamboo_clothes_pole": &"prop_clothes_pole",
	"prop_bamboo_clothes_pole": &"prop_clothes_pole",
	"v10_prop_hanging_shirts": &"prop_clothes_pole",
	"v10_prop_clipped_socks": &"prop_clothes_pole",
	"prop_pothos_leaf": &"prop_pothos_pot",
	"v10_prop_pothos_pot": &"prop_pothos_pot",
	"v10_prop_plastic_watering_can": &"prop_watering_can",
	"prop_plastic_watering_can": &"prop_watering_can",
	"v10_prop_wet_slipper_pair": &"prop_slippers",
	"prop_wet_slipper_pair": &"prop_slippers",
	"prop_home_slippers": &"prop_slippers",
	"v10_prop_stray_cat_bowl": &"prop_stray_cat",
	"prop_stray_tabby": &"prop_stray_cat",
	"v10_prop_clothespin_box": &"prop_calendar_note",
	"v10_prop_rusty_ac_unit": &"prop_rain_window",
	"v10_prop_neighbor_windows": &"prop_rain_window",
	"prop_window_glass": &"prop_fog_glass",
	"prop_window_latch": &"prop_rain_window",
	"prop_parcel_keypad": &"prop_parcel_box",
	"prop_parcel_slip": &"prop_parcel_box",
	"prop_parcel_locker_slip": &"prop_parcel_box",
	"prop_convenience_bag": &"prop_porridge_bag",
	"prop_alley_bench": &"prop_red_stool",
	"prop_red_plastic_stool": &"prop_red_stool",
	"prop_ebike_poncho": &"prop_umbrella",
	"prop_dripping_umbrella": &"prop_umbrella",
	"prop_umbrella_stand": &"prop_umbrella",
	"prop_v10_electric_kettle": &"prop_kettle",
	"prop_electric_kettle": &"prop_kettle",
	"prop_v10_frozen_wonton": &"prop_wonton_box",
	"prop_frozen_wontons": &"prop_wonton_box",
	"prop_v10_stacked_bowls": &"prop_steaming_bowl",
	"prop_v10_chopsticks_jar": &"prop_steaming_bowl",
	"prop_v10_dishcloth": &"prop_tissue_pack",
	"prop_v10_faucet_drip": &"prop_kettle",
	"prop_garlic_bag": &"prop_garlic_cloves",
	"prop_garlic": &"prop_garlic_cloves",
	"prop_sweet_bun_bag": &"prop_steamed_bun",
	"prop_keepsake_tray": &"prop_wax_stamp_tool",
	"prop_linen_journal": &"prop_calendar_note",
	"prop_oak_photo_frame": &"prop_sunset_photo",
	"prop_sunset_photo_frame": &"prop_sunset_photo",
	"prop_bus_handrail": &"prop_bus_card",
	"prop_bus_transit_card": &"prop_bus_card",
	"prop_hallway_light": &"prop_nightlight",
	"prop_nightlight_plug": &"prop_nightlight",
	"prop_house_keys_tag": &"prop_house_keys",
	"prop_chen_apo_door": &"prop_house_keys",
	"prop_doorway_frame_v10": &"prop_house_keys",
	"prop_range_hood_bulb_v10": &"prop_nightlight",
	"prop_tangerine_crate": &"prop_tangerine_whole",
	"prop_bakery_vent": &"prop_steamed_bun",
	"prop_wax_seal": &"prop_wax_stamp_tool",
}

## Alias table uniting Act IV keepsake names, v10 explore `glb_model_id` tags, and keepsake IDs
## onto the 18 canonical Blender 3D GLB keepsake IDs.
const KEEPSAKE_ID_ALIASES: Dictionary[String, StringName] = {
	# Direct GLB filename stems & explore glb_model_id tokens
	"glb_steaming_bowl": &"noodle_bowl_3d",
	"glb_v10_ceramic_saucepan": &"noodle_bowl_3d",
	"noodle_bowl": &"noodle_bowl_3d",
	"glb_hot_mug": &"ceramic_mug_3d",
	"glb_morning_tea_mug": &"ceramic_mug_3d",
	"glb_sage_ceramic_mug": &"ceramic_mug_3d",
	"glb_v10_ginger_mug": &"ceramic_mug_3d",
	"mug_warm": &"ceramic_mug_3d",
	"glb_tangerine_whole": &"tangerine_peeled_3d",
	"strawberry_box": &"tangerine_peeled_3d",
	"glb_phone_idle": &"smartphone_3d",
	"phone_facedown": &"smartphone_3d",
	"glb_desk_lamp": &"desk_lamp_3d",
	"lamp": &"desk_lamp_3d",
	"glb_thermos": &"floral_thermos_3d",
	"glb_morning_teapot": &"floral_thermos_3d",
	"takeout_bag": &"porridge_bag_3d",
	"glb_radio": &"vintage_radio_3d",
	"glb_desk_radio": &"vintage_radio_3d",
	"glb_vintage_radio_dial": &"vintage_radio_3d",
	"glb_calendar_note": &"calendar_notebook_3d",
	"glb_open_linen_journal": &"calendar_notebook_3d",
	"glb_v10_pothos_pot": &"pothos_plant_3d",
	"glb_oak_photo_frame": &"wooden_photo_frame_3d",
	"glb_wax_seal_kit": &"heart_wax_seal_3d",
	"glb_folded_keepsake_envelope": &"heart_wax_seal_3d",
	"glb_keepsake_wooden_tray": &"keepsake_wooden_tray_3d",
	"window_frame": &"balcony_window_frame_3d",
	# Act I..IV keepsake cards & Chinese Act IV keepsake item names
	"keepsake_act1": &"noodle_bowl_3d",
	"keepsake_act2": &"vintage_radio_3d",
	"keepsake_act3": &"floral_thermos_3d",
	"keepsake_act4": &"heart_wax_seal_3d",
	"小碗与两瓣蒜": &"noodle_bowl_3d",
	"包好的风铃": &"balcony_window_frame_3d",
	"阳台纸条": &"calendar_notebook_3d",
	"留给乔乔的饭盒": &"porridge_bag_3d",
	"晚霞照片": &"wooden_photo_frame_3d",
	"温水与微灯": &"ceramic_mug_3d",
	"很短的语音": &"smartphone_3d",
	"短句便签": &"calendar_notebook_3d",
	"折纸印章": &"heart_wax_seal_3d",
}


# ------------------------------------------------------------------------------
# 10-Scene Unified Registry API
# ------------------------------------------------------------------------------

static func list_all_scene_ids() -> Array[StringName]:
	return CANONICAL_10_SCENE_IDS.duplicate()


static func list_v10_new_scene_ids() -> Array[StringName]:
	return V10_NEW_SCENE_IDS.duplicate()


static func is_v10_scene(raw_id: StringName) -> bool:
	var canonical: StringName = canonical_scene_id(raw_id)
	return V10_NEW_SCENE_IDS.has(canonical)


static func is_known_scene(raw_id: StringName) -> bool:
	var key: String = String(raw_id).to_lower().strip_edges()
	if key.is_empty():
		return false
	for sid: StringName in CANONICAL_10_SCENE_IDS:
		if String(sid) == key:
			return true
	match key:
		"scene_00", "title", "title_warm_window", \
		"scene_01", "prologue", "prologue_bus", "convenience_store", "bus", "store", \
		"scene_02", "act1", "desk", "night_desk", "balcony_rain", "prologue_home", \
		"scene_03", "act2", "hallway", "awning", "outage", \
		"scene_04", "act3", "kitchen", "doorway", "dusk", "breakfast_street", \
		"scene_05", "act4", "finale", "morning", "open_window", \
		"scene_06", "rainy_balcony", "balcony_pothos", "pothos_balcony", \
		"scene_07", "alley", "parcel_bench", "alley_bench", "parcel_locker", \
		"scene_08", "midnight_kitchen", "kitchen_corner", "late_kitchen", \
		"scene_09", "workbench", "keepsake_workbench", "desk_workbench", "keepsake_desk":
			return true
		_:
			return false


## Resolves all 10 canonical scene IDs plus short/narrative/v10 aliases cleanly.
static func canonical_scene_id(raw_id: StringName) -> StringName:
	var key: String = String(raw_id).to_lower().strip_edges()
	match key:
		"scene_06_rainy_balcony_pothos", "scene_06", "rainy_balcony", "balcony_pothos", "pothos_balcony":
			return STAGE_RAINY_BALCONY
		"scene_07_alley_parcel_bench", "scene_07", "alley", "parcel_bench", "alley_bench", "parcel_locker":
			return STAGE_ALLEY_PARCEL_BENCH
		"scene_08_midnight_kitchen_corner", "scene_08", "midnight_kitchen", "kitchen_corner", "late_kitchen":
			return STAGE_MIDNIGHT_KITCHEN
		"scene_09_keepsake_desk_workbench", "scene_09", "workbench", "keepsake_workbench", "desk_workbench", "keepsake_desk":
			return STAGE_KEEPSAKE_WORKBENCH
		_:
			return SceneAtmospherePresets.canonical_stage_id(raw_id)


## Returns a complete SceneAtmospherePresets-contract dictionary for any of the 10 scenes,
## enriched with v10 ambient loop ID, music stem ID, free-roam JSON path, plate path,
## display metadata, and safe-zone hotspot defaults.
static func get_scene_preset(scene_id: StringName) -> Dictionary[String, Variant]:
	var canonical: StringName = canonical_scene_id(scene_id)
	var preset: Dictionary[String, Variant] = {}
	if V10_NEW_SCENE_IDS.has(canonical):
		preset = _build_v10_scene_preset(canonical)
	else:
		preset = SceneAtmospherePresets.get_preset(canonical)
		_attach_v10_scene_metadata(preset, canonical)
	return preset


static func get_all_scene_presets() -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for sid: StringName in CANONICAL_10_SCENE_IDS:
		result[sid] = get_scene_preset(sid)
	return result


static func get_free_roam_json_path(scene_id: StringName) -> String:
	var canonical: StringName = canonical_scene_id(scene_id)
	var meta: Dictionary[String, Variant] = _scene_extension_meta(canonical)
	return str(meta.get("free_roam_json_path", ""))


static func get_ambient_loop_id(scene_id: StringName) -> StringName:
	var canonical: StringName = canonical_scene_id(scene_id)
	var meta: Dictionary[String, Variant] = _scene_extension_meta(canonical)
	var raw: Variant = meta.get("ambient_loop_id", &"amb_rain_night")
	return raw if raw is StringName else StringName(str(raw))


static func get_ambient_loop_path(scene_id: StringName) -> String:
	var loop_id: StringName = get_ambient_loop_id(scene_id)
	return String(AMBIENCE_LOOP_PATHS.get(loop_id, AMBIENCE_LOOP_PATHS[&"amb_rain_night"]))


static func get_music_stem_id(scene_id: StringName) -> StringName:
	var canonical: StringName = canonical_scene_id(scene_id)
	var meta: Dictionary[String, Variant] = _scene_extension_meta(canonical)
	var raw: Variant = meta.get("music_stem_id", &"bgm_rain_night_felt")
	return raw if raw is StringName else StringName(str(raw))


static func get_lighting_mood(scene_id: StringName) -> NarrativeTypes.LightingMood:
	var preset: Dictionary[String, Variant] = get_scene_preset(scene_id)
	var raw_mood: int = int(preset.get("default_mood", int(NarrativeTypes.LightingMood.RAIN_NIGHT)))
	return clampi(raw_mood, 0, 4) as NarrativeTypes.LightingMood


static func get_scene_hotspot_defaults(scene_id: StringName) -> Array[Dictionary]:
	var preset: Dictionary[String, Variant] = get_scene_preset(scene_id)
	var raw_list: Variant = preset.get("hotspot_defaults", [])
	var out: Array[Dictionary] = []
	if raw_list is Array:
		var list_arr: Array = raw_list
		for item: Variant in list_arr:
			if item is Dictionary:
				var item_dict: Dictionary = item
				out.append(item_dict.duplicate(true))
	return out


## Deterministic per-scene atmospheric pulse supporting all 10 scenes (reduced-motion safe).
static func sample_atmosphere_pulse(
	stage_id: StringName,
	elapsed_sec: float,
	reduced_motion: bool = false
) -> Dictionary[String, float]:
	var canonical: StringName = canonical_scene_id(stage_id)
	if not V10_NEW_SCENE_IDS.has(canonical):
		return SceneAtmospherePresets.evaluate_live_pulse(
			SceneAtmospherePresets.get_preset(canonical),
			elapsed_sec,
			reduced_motion
		)

	if reduced_motion:
		return {
			"lamp_alpha_mult": 1.0,
			"secondary_alpha_mult": 1.0,
			"secondary_offset_x": 0.0,
			"secondary_offset_y": 0.0,
			"beam_strength_mult": 1.0,
			"steam_mult": 1.0,
		}

	var t: float = maxf(elapsed_sec, 0.0)
	match canonical:
		STAGE_RAINY_BALCONY:
			var phase6: float = (t / 12.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.03 * sin(phase6),
				"secondary_alpha_mult": 1.0 + 0.05 * cos((t / 10.0) * TAU),
				"secondary_offset_x": clampf(sin(phase6) * 2.2, -3.0, 3.0),
				"secondary_offset_y": clampf(cos(phase6) * 1.0, -1.5, 1.5),
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0 + 0.04 * sin((t / 9.0) * TAU),
			}
		STAGE_ALLEY_PARCEL_BENCH:
			var phase7: float = (t / 10.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin(phase7),
				"secondary_alpha_mult": 1.0 + 0.06 * sin((t / 15.0) * TAU),
				"secondary_offset_x": clampf(sin(phase7 * 0.5) * 2.5, -3.5, 3.5),
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0 + 0.03 * sin(phase7),
				"steam_mult": 1.0 + 0.06 * sin((t / 8.0) * TAU),
			}
		STAGE_MIDNIGHT_KITCHEN:
			var phase8: float = (t / 9.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.02 * sin(phase8),
				"secondary_alpha_mult": 1.0 + 0.04 * cos((t / 12.0) * TAU),
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0 + 0.03 * sin(phase8),
				"steam_mult": 1.0 + 0.07 * sin((t / 8.0) * TAU),
			}
		STAGE_KEEPSAKE_WORKBENCH:
			var phase9: float = (t / 12.0) * TAU
			return {
				"lamp_alpha_mult": 1.0 + 0.025 * sin(phase9),
				"secondary_alpha_mult": 1.0 + 0.05 * cos(phase9),
				"secondary_offset_x": clampf(sin(phase9) * 3.0, -4.0, 4.0),
				"secondary_offset_y": clampf(cos(phase9) * 1.2, -1.8, 1.8),
				"beam_strength_mult": 1.0 + 0.04 * sin(phase9),
				"steam_mult": 1.0 + 0.04 * sin((t / 10.0) * TAU),
			}
		_:
			return {
				"lamp_alpha_mult": 1.0,
				"secondary_alpha_mult": 1.0,
				"secondary_offset_x": 0.0,
				"secondary_offset_y": 0.0,
				"beam_strength_mult": 1.0,
				"steam_mult": 1.0,
			}


# ------------------------------------------------------------------------------
# 37 Transparent RGBA Props API (21 Existing + 16 V10)
# ------------------------------------------------------------------------------

static func list_existing_prop_ids() -> Array[StringName]:
	return EXISTING_21_PROP_IDS.duplicate()


static func list_v10_prop_ids() -> Array[StringName]:
	return V10_16_PROP_IDS.duplicate()


static func list_all_prop_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for pid: StringName in EXISTING_21_PROP_IDS:
		out.append(pid)
	for pid: StringName in V10_16_PROP_IDS:
		out.append(pid)
	return out


## Resolves any of the 37 RGBA prop IDs, v9 canonical 16 prop IDs, or v10 explore aliases
## to one of the 37 registered RGBA prop IDs (returns &"" if unknown).
static func resolve_prop_id(raw_id: StringName) -> StringName:
	var key: String = String(raw_id).strip_edges()
	if key.is_empty():
		return &""
	var exact: StringName = StringName(key)
	if EXISTING_21_PROP_IDS.has(exact) or V10_16_PROP_IDS.has(exact):
		return exact
	var lower: String = key.to_lower()
	var lower_sn: StringName = StringName(lower)
	if EXISTING_21_PROP_IDS.has(lower_sn) or V10_16_PROP_IDS.has(lower_sn):
		return lower_sn
	if PROP_ID_ALIASES.has(lower):
		return PROP_ID_ALIASES[lower]
	# Fallback via v9 PropVisualStates canonicalization.
	var v9_canon: String = String(PropVisualStates.canonicalize_prop_id(lower_sn))
	if PROP_ID_ALIASES.has(v9_canon):
		return PROP_ID_ALIASES[v9_canon]
	var v9_sn: StringName = StringName(v9_canon)
	if EXISTING_21_PROP_IDS.has(v9_sn) or V10_16_PROP_IDS.has(v9_sn):
		return v9_sn
	return &""


static func get_prop_entry(prop_id: StringName) -> Dictionary[String, Variant]:
	var resolved: StringName = resolve_prop_id(prop_id)
	if resolved == &"":
		# Also accept a keepsake ID directly so callers can query uniformly.
		var ks_id: StringName = resolve_keepsake_id(prop_id)
		if ks_id != &"":
			var ks_entry: Dictionary[String, Variant] = get_keepsake_entry(ks_id)
			var linked: Variant = ks_entry.get("linked_prop_id", &"")
			if linked is StringName and (linked as StringName) != &"":
				resolved = linked as StringName
	if resolved == &"":
		return {}
	var catalog: Dictionary[StringName, Dictionary] = _build_prop_catalog()
	if not catalog.has(resolved):
		return {}
	var raw_entry: Dictionary = catalog[resolved]
	var out: Dictionary[String, Variant] = {}
	for k: Variant in raw_entry.keys():
		out[str(k)] = raw_entry[k]
	return out


static func get_all_prop_entries() -> Array[Dictionary]:
	var catalog: Dictionary[StringName, Dictionary] = _build_prop_catalog()
	var out: Array[Dictionary] = []
	for pid: StringName in list_all_prop_ids():
		if catalog.has(pid):
			var item: Dictionary = catalog[pid]
			out.append(item.duplicate(true))
	return out


static func get_png_path_for_prop(prop_id: StringName) -> String:
	var entry: Dictionary[String, Variant] = get_prop_entry(prop_id)
	return str(entry.get("png_path", ""))


## Returns the 3D `.glb` inspectable model path (`res://assets/models/v10/*.glb`) for any
## prop ID, alias, or keepsake ID.
static func get_glb_path_for_prop(prop_id: StringName) -> String:
	var ks_id: StringName = resolve_keepsake_id(prop_id)
	if ks_id != &"":
		var ks_entry: Dictionary[String, Variant] = get_keepsake_entry(ks_id)
		var ks_glb: String = str(ks_entry.get("glb_path", ""))
		if not ks_glb.is_empty():
			return ks_glb
	var entry: Dictionary[String, Variant] = get_prop_entry(prop_id)
	return str(entry.get("glb_path", ""))


static func get_display_title_for_prop(prop_id: StringName) -> String:
	var ks_id: StringName = resolve_keepsake_id(prop_id)
	if ks_id != &"":
		var ks_entry: Dictionary[String, Variant] = get_keepsake_entry(ks_id)
		var ks_title: String = str(ks_entry.get("display_title", ""))
		if not ks_title.is_empty():
			return ks_title
	var entry: Dictionary[String, Variant] = get_prop_entry(prop_id)
	return str(entry.get("display_title", ""))


static func get_workbench_camera_for_prop(prop_id: StringName) -> Dictionary[String, float]:
	var ks_id: StringName = resolve_keepsake_id(prop_id)
	if ks_id != &"":
		var ks_entry: Dictionary[String, Variant] = get_keepsake_entry(ks_id)
		if not ks_entry.is_empty():
			return {
				"distance": float(ks_entry.get("workbench_camera_distance", 0.56)),
				"tilt_deg": float(ks_entry.get("workbench_camera_tilt_deg", 24.0)),
				"fov_deg": float(ks_entry.get("workbench_camera_fov_deg", DEFAULT_WORKBENCH_FOV_DEG)),
			}
	var entry: Dictionary[String, Variant] = get_prop_entry(prop_id)
	if entry.is_empty():
		return {}
	return {
		"distance": float(entry.get("workbench_camera_distance", 0.56)),
		"tilt_deg": float(entry.get("workbench_camera_tilt_deg", 24.0)),
		"fov_deg": DEFAULT_WORKBENCH_FOV_DEG,
	}


# ------------------------------------------------------------------------------
# 18 Canonical Handcrafted Blender 3D GLB Keepsakes API
# ------------------------------------------------------------------------------

static func list_canonical_glb_ids() -> Array[StringName]:
	return CANONICAL_18_GLB_IDS.duplicate()


static func resolve_keepsake_id(raw_id: StringName) -> StringName:
	var trimmed: String = String(raw_id).strip_edges()
	if trimmed.is_empty():
		return &""
	var exact: StringName = StringName(trimmed)
	if CANONICAL_18_GLB_IDS.has(exact):
		return exact
	var lower: String = trimmed.to_lower()
	if lower.ends_with(".glb"):
		lower = lower.get_file().trim_suffix(".glb")
	var lower_sn: StringName = StringName(lower)
	if CANONICAL_18_GLB_IDS.has(lower_sn):
		return lower_sn
	if KEEPSAKE_ID_ALIASES.has(trimmed):
		return KEEPSAKE_ID_ALIASES[trimmed]
	if KEEPSAKE_ID_ALIASES.has(lower):
		return KEEPSAKE_ID_ALIASES[lower]
	return &""


static func get_keepsake_entry(keepsake_id: StringName) -> Dictionary[String, Variant]:
	var resolved: StringName = resolve_keepsake_id(keepsake_id)
	if resolved == &"":
		return {}
	var catalog: Dictionary[StringName, Dictionary] = _build_keepsake_catalog()
	if not catalog.has(resolved):
		return {}
	var raw_entry: Dictionary = catalog[resolved]
	var out: Dictionary[String, Variant] = {}
	for k: Variant in raw_entry.keys():
		out[str(k)] = raw_entry[k]
	return out


static func get_all_keepsake_entries() -> Array[Dictionary]:
	var catalog: Dictionary[StringName, Dictionary] = _build_keepsake_catalog()
	var out: Array[Dictionary] = []
	for kid: StringName in CANONICAL_18_GLB_IDS:
		if catalog.has(kid):
			var item: Dictionary = catalog[kid]
			out.append(item.duplicate(true))
	return out


static func get_glb_path_for_keepsake(keepsake_id: StringName) -> String:
	var entry: Dictionary[String, Variant] = get_keepsake_entry(keepsake_id)
	return str(entry.get("glb_path", ""))


static func get_png_path_for_keepsake(keepsake_id: StringName) -> String:
	var entry: Dictionary[String, Variant] = get_keepsake_entry(keepsake_id)
	return str(entry.get("png_path", ""))


static func get_workbench_camera_for_keepsake(keepsake_id: StringName) -> Dictionary[String, float]:
	var entry: Dictionary[String, Variant] = get_keepsake_entry(keepsake_id)
	if entry.is_empty():
		return {}
	return {
		"distance": float(entry.get("workbench_camera_distance", 0.56)),
		"tilt_deg": float(entry.get("workbench_camera_tilt_deg", 24.0)),
		"fov_deg": float(entry.get("workbench_camera_fov_deg", DEFAULT_WORKBENCH_FOV_DEG)),
	}


static func get_keepsake_ids_for_scene(scene_id: StringName) -> Array[StringName]:
	var canonical: StringName = canonical_scene_id(scene_id)
	var out: Array[StringName] = []
	for entry: Dictionary in get_all_keepsake_entries():
		var default_sid: Variant = entry.get("default_scene_id", &"")
		if default_sid is StringName and (default_sid as StringName) == canonical:
			var kid: Variant = entry.get("keepsake_id", &"")
			if kid is StringName:
				out.append(kid as StringName)
	return out


# ------------------------------------------------------------------------------
# Inventory & Validation API
# ------------------------------------------------------------------------------

static func get_inventory_counts() -> Dictionary[String, int]:
	return {
		"scenes": CANONICAL_10_SCENE_IDS.size(),
		"v10_new_scenes": V10_NEW_SCENE_IDS.size(),
		"props_total": EXISTING_21_PROP_IDS.size() + V10_16_PROP_IDS.size(),
		"props_existing": EXISTING_21_PROP_IDS.size(),
		"props_v10": V10_16_PROP_IDS.size(),
		"keepsakes_3d": CANONICAL_18_GLB_IDS.size(),
	}


static func validate_scene_preset(scene_id: StringName) -> Array[String]:
	var errors: Array[String] = []
	var canonical: StringName = canonical_scene_id(scene_id)
	var preset: Dictionary[String, Variant] = get_scene_preset(canonical)
	if preset.is_empty():
		errors.append("empty_preset:%s" % String(canonical))
		return errors

	if not SceneAtmospherePresets.validate_preset_bounds(preset):
		errors.append("preset_bounds_failed:%s" % String(canonical))

	var short_label: String = str(preset.get("short_label", ""))
	if short_label.is_empty() or short_label.length() > MAX_DISPLAY_TITLE_CHARS:
		errors.append("bad_short_label:%s:%d" % [String(canonical), short_label.length()])

	var amb_id_var: Variant = preset.get("ambient_loop_id", &"")
	var amb_id: StringName = amb_id_var if amb_id_var is StringName else StringName(str(amb_id_var))
	if not AMBIENCE_LOOP_PATHS.has(amb_id):
		errors.append("unknown_ambient_loop:%s:%s" % [String(canonical), String(amb_id)])
	else:
		var amb_path: String = AMBIENCE_LOOP_PATHS[amb_id]
		if not FileAccess.file_exists(amb_path):
			errors.append("missing_ambient_file:%s:%s" % [String(canonical), amb_path])

	var roam_path: String = str(preset.get("free_roam_json_path", ""))
	if roam_path.is_empty() or not FileAccess.file_exists(roam_path):
		errors.append("missing_free_roam_json:%s:%s" % [String(canonical), roam_path])

	var hotspots_var: Variant = preset.get("hotspot_defaults", [])
	if not (hotspots_var is Array) or (hotspots_var as Array).is_empty():
		errors.append("empty_hotspot_defaults:%s" % String(canonical))
	else:
		var hotspots: Array = hotspots_var
		for raw_hs: Variant in hotspots:
			if not (raw_hs is Dictionary):
				errors.append("invalid_hotspot_entry:%s" % String(canonical))
				continue
			var hs: Dictionary = raw_hs
			var anchor_var: Variant = hs.get("anchor", Vector2(-1.0, -1.0))
			var hit_var: Variant = hs.get("hit_size", Vector2.ZERO)
			var label: String = str(hs.get("label", ""))
			if label.is_empty() or label.length() > MAX_DISPLAY_TITLE_CHARS:
				errors.append("bad_hotspot_label:%s:%s" % [String(canonical), label])
			if not (anchor_var is Vector2) or not (hit_var is Vector2):
				errors.append("bad_hotspot_geometry:%s:%s" % [String(canonical), str(hs.get("hotspot_id", ""))])
				continue
			var anchor: Vector2 = anchor_var
			var hit_px: Vector2 = hit_var
			if anchor.x < HOTSPOT_SAFE_X_MIN or anchor.x > HOTSPOT_SAFE_X_MAX \
					or anchor.y < HOTSPOT_SAFE_Y_MIN or anchor.y > HOTSPOT_SAFE_Y_MAX:
				errors.append("hotspot_anchor_out_of_safe_zone:%s:%s:%s" % [
					String(canonical),
					str(hs.get("hotspot_id", "")),
					str(anchor),
				])
			var hit_norm: Vector2 = Vector2(
				hit_px.x / PropAnchorLayout.DESIGN_SIZE.x,
				hit_px.y / PropAnchorLayout.DESIGN_SIZE.y
			)
			var clamped: Rect2 = PropAnchorLayout.clamp_normalized_rect(anchor, hit_norm)
			if clamped.end.y > PropAnchorLayout.SUBTITLE_SAFE_Y_MAX + PropAnchorLayout.SAFE_EPSILON:
				errors.append("hotspot_subtitle_overlap:%s:%s" % [String(canonical), str(hs.get("hotspot_id", ""))])
			if clamped.end.x > PropAnchorLayout.UTILITY_CORNER_X_MIN + PropAnchorLayout.SAFE_EPSILON \
					and clamped.position.y < PropAnchorLayout.UTILITY_CORNER_Y_MAX - PropAnchorLayout.SAFE_EPSILON:
				errors.append("hotspot_utility_corner_overlap:%s:%s" % [String(canonical), str(hs.get("hotspot_id", ""))])

	return errors


static func validate_all_scene_presets() -> Array[String]:
	var errors: Array[String] = []
	for sid: StringName in CANONICAL_10_SCENE_IDS:
		var scene_errors: Array[String] = validate_scene_preset(sid)
		for err: String in scene_errors:
			errors.append(err)
	return errors


static func validate_all_registries() -> Array[String]:
	var errors: Array[String] = validate_all_scene_presets()

	var prop_ids: Array[StringName] = list_all_prop_ids()
	if prop_ids.size() != 37:
		errors.append("unexpected_prop_count:%d" % prop_ids.size())
	for pid: StringName in prop_ids:
		var entry: Dictionary[String, Variant] = get_prop_entry(pid)
		if entry.is_empty():
			errors.append("missing_prop_entry:%s" % String(pid))
			continue
		var title: String = str(entry.get("display_title", ""))
		if title.is_empty() or title.length() > MAX_DISPLAY_TITLE_CHARS:
			errors.append("bad_prop_title:%s:%d" % [String(pid), title.length()])
		var png_path: String = str(entry.get("png_path", ""))
		if png_path.is_empty() or not FileAccess.file_exists(png_path):
			errors.append("missing_prop_png:%s:%s" % [String(pid), png_path])
		var glb_path: String = str(entry.get("glb_path", ""))
		if glb_path.is_empty() or not FileAccess.file_exists(glb_path):
			errors.append("missing_prop_glb:%s:%s" % [String(pid), glb_path])
		var dist: float = float(entry.get("workbench_camera_distance", 0.0))
		var tilt: float = float(entry.get("workbench_camera_tilt_deg", 0.0))
		if dist < WORKBENCH_MIN_DISTANCE or dist > WORKBENCH_MAX_DISTANCE:
			errors.append("bad_prop_cam_dist:%s:%f" % [String(pid), dist])
		if tilt < WORKBENCH_MIN_TILT_DEG or tilt > WORKBENCH_MAX_TILT_DEG:
			errors.append("bad_prop_cam_tilt:%s:%f" % [String(pid), tilt])

	var glb_ids: Array[StringName] = list_canonical_glb_ids()
	if glb_ids.size() != 18:
		errors.append("unexpected_glb_count:%d" % glb_ids.size())
	for kid: StringName in glb_ids:
		var ks_entry: Dictionary[String, Variant] = get_keepsake_entry(kid)
		if ks_entry.is_empty():
			errors.append("missing_keepsake_entry:%s" % String(kid))
			continue
		var ks_title: String = str(ks_entry.get("display_title", ""))
		if ks_title.is_empty() or ks_title.length() > MAX_DISPLAY_TITLE_CHARS:
			errors.append("bad_keepsake_title:%s:%d" % [String(kid), ks_title.length()])
		var ks_png: String = str(ks_entry.get("png_path", ""))
		if ks_png.is_empty() or not FileAccess.file_exists(ks_png):
			errors.append("missing_keepsake_png:%s:%s" % [String(kid), ks_png])
		var ks_glb: String = str(ks_entry.get("glb_path", ""))
		if ks_glb.is_empty() or not FileAccess.file_exists(ks_glb):
			errors.append("missing_keepsake_glb:%s:%s" % [String(kid), ks_glb])
		var ks_dist: float = float(ks_entry.get("workbench_camera_distance", 0.0))
		var ks_tilt: float = float(ks_entry.get("workbench_camera_tilt_deg", 0.0))
		if ks_dist < WORKBENCH_MIN_DISTANCE or ks_dist > WORKBENCH_MAX_DISTANCE:
			errors.append("bad_keepsake_cam_dist:%s:%f" % [String(kid), ks_dist])
		if ks_tilt < WORKBENCH_MIN_TILT_DEG or ks_tilt > WORKBENCH_MAX_TILT_DEG:
			errors.append("bad_keepsake_cam_tilt:%s:%f" % [String(kid), ks_tilt])

	return errors


# ------------------------------------------------------------------------------
# Internal Scene Presets (scene_06..scene_09) & Metadata Builders
# ------------------------------------------------------------------------------

static func _scene_extension_meta(scene_id: StringName) -> Dictionary[String, Variant]:
	match scene_id:
		STAGE_TITLE:
			return {
				"display_title": "序曲 · 窗边慢停",
				"short_label": "雨夜窗边",
				"hub_id": &"hub_prologue_commute",
				"act_unlock": &"PROLOGUE",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_rain_night_felt",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_00_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_00_title_warm_window.png",
				"is_v10_scene": false,
			}
		STAGE_COMMUTE_STORE:
			return {
				"display_title": "雨夜末班车与便利店",
				"short_label": "雨夜便利店",
				"hub_id": &"hub_prologue_commute",
				"act_unlock": &"PROLOGUE",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_rain_night_felt",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_01_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_01_rain_commute_store.png",
				"is_v10_scene": false,
			}
		STAGE_NIGHT_DESK:
			return {
				"display_title": "23:47 暖黄书桌",
				"short_label": "出租屋书桌",
				"hub_id": &"hub_act1_apartment",
				"act_unlock": &"ACT1",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_rain_night_felt",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_02_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_02_apt_night_desk.png",
				"is_v10_scene": false,
			}
		STAGE_HALLWAY_AWNING:
			return {
				"display_title": "停电老楼道与粥摊",
				"short_label": "停电楼道",
				"hub_id": &"hub_act2_3_neighborhood",
				"act_unlock": &"ACT2",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_outage_warm_hum",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_03_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_03_hallway_outage_awning.png",
				"is_v10_scene": false,
			}
		STAGE_DUSK_KITCHEN:
			return {
				"display_title": "周日黄昏·门把与厨房",
				"short_label": "黄昏门把",
				"hub_id": &"hub_act2_3_neighborhood",
				"act_unlock": &"ACT3",
				"ambient_loop_id": &"amb_room_warm",
				"music_stem_id": &"bgm_dusk_honey_chord",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_04_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_04_dusk_doorway_kitchen.png",
				"is_v10_scene": false,
			}
		STAGE_MORNING_WINDOW:
			return {
				"display_title": "周一清晨推开的窗",
				"short_label": "清晨窗边",
				"hub_id": &"hub_act4_morning",
				"act_unlock": &"ACT4",
				"ambient_loop_id": &"amb_morning_breeze",
				"music_stem_id": &"bgm_morning_sunlight_piano",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_05_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_05_morning_open_window.png",
				"is_v10_scene": false,
			}
		STAGE_RAINY_BALCONY:
			return {
				"display_title": "雨后老阳台",
				"short_label": "雨后老阳台",
				"hub_id": &"hub_act1_apartment",
				"act_unlock": &"ACT1",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_rain_night_felt",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_06_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_06_rainy_balcony_pothos.png",
				"is_v10_scene": true,
			}
		STAGE_ALLEY_PARCEL_BENCH:
			return {
				"display_title": "巷口自提柜与长椅",
				"short_label": "巷口自提柜",
				"hub_id": &"hub_act2_3_neighborhood",
				"act_unlock": &"ACT2",
				"ambient_loop_id": &"amb_rain_night",
				"music_stem_id": &"bgm_dusk_honey_chord",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_07_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_07_alley_parcel_bench.png",
				"is_v10_scene": true,
			}
		STAGE_MIDNIGHT_KITCHEN:
			return {
				"display_title": "深夜小厨房",
				"short_label": "深夜小厨房",
				"hub_id": &"hub_act1_apartment",
				"act_unlock": &"ACT1",
				"ambient_loop_id": &"amb_room_warm",
				"music_stem_id": &"bgm_outage_warm_hum",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_08_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_08_midnight_kitchen_corner.png",
				"is_v10_scene": true,
			}
		STAGE_KEEPSAKE_WORKBENCH:
			return {
				"display_title": "书桌工作台",
				"short_label": "纪念工作台",
				"hub_id": &"hub_act4_morning",
				"act_unlock": &"ACT4",
				"ambient_loop_id": &"amb_morning_breeze",
				"music_stem_id": &"bgm_morning_sunlight_piano",
				"free_roam_json_path": EXPLORE_V10_DIR + "scene_09_free_roam.json",
				"plate_path": SCENES_ART_DIR + "scene_09_keepsake_desk_workbench.png",
				"is_v10_scene": true,
			}
		_:
			return _scene_extension_meta(STAGE_TITLE)


static func _attach_v10_scene_metadata(
	preset: Dictionary[String, Variant],
	scene_id: StringName
) -> void:
	var meta: Dictionary[String, Variant] = _scene_extension_meta(scene_id)
	for k: String in meta.keys():
		preset[k] = meta[k]
	var amb_id_var: Variant = meta.get("ambient_loop_id", &"amb_rain_night")
	var amb_id: StringName = amb_id_var if amb_id_var is StringName else StringName(str(amb_id_var))
	preset["ambient_loop_path"] = String(AMBIENCE_LOOP_PATHS.get(amb_id, AMBIENCE_LOOP_PATHS[&"amb_rain_night"]))
	if not preset.has("hotspot_defaults"):
		preset["hotspot_defaults"] = _hotspot_defaults_from_props(preset)


static func _hotspot_defaults_from_props(preset: Dictionary[String, Variant]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var props_var: Variant = preset.get("props", [])
	if not (props_var is Array):
		return out
	var props_arr: Array = props_var
	var z_idx: int = 16
	for raw_p: Variant in props_arr:
		if not (raw_p is Dictionary):
			continue
		var p: Dictionary = raw_p
		var pid_str: String = str(p.get("prop_id", ""))
		var anchor_var: Variant = p.get("anchor", Vector2(0.5, 0.5))
		var hit_var: Variant = p.get("hit_size", Vector2(112.0, 112.0))
		if not (anchor_var is Vector2) or not (hit_var is Vector2):
			continue
		var anchor: Vector2 = anchor_var
		var hit_px: Vector2 = hit_var
		var safe_anchor: Vector2 = Vector2(
			clampf(anchor.x, HOTSPOT_SAFE_X_MIN, HOTSPOT_SAFE_X_MAX),
			clampf(anchor.y, HOTSPOT_SAFE_Y_MIN, HOTSPOT_SAFE_Y_MAX)
		)
		var title: String = get_display_title_for_prop(StringName(pid_str))
		if title.is_empty():
			title = "日常物件"
		out.append(_make_hotspot_default(
			"hs_" + pid_str.trim_prefix("prop_"),
			pid_str,
			title,
			safe_anchor,
			hit_px,
			str(p.get("default_state", "default")),
			z_idx
		))
		z_idx += 2
	return out


static func _make_hotspot_default(
	hotspot_id: String,
	prop_id: String,
	label: String,
	anchor: Vector2,
	hit_size: Vector2,
	default_state: String,
	z_order: int
) -> Dictionary:
	var hit_norm: Vector2 = Vector2(
		hit_size.x / PropAnchorLayout.DESIGN_SIZE.x,
		hit_size.y / PropAnchorLayout.DESIGN_SIZE.y
	)
	var clamped_rect: Rect2 = PropAnchorLayout.clamp_normalized_rect(anchor, hit_norm)
	return {
		"hotspot_id": hotspot_id,
		"prop_id": prop_id,
		"label": label,
		"anchor": anchor,
		"hit_size": hit_size,
		"rect_norm": clamped_rect,
		"default_state": default_state,
		"z_order": z_order,
	}


static func _props_from_hotspots(hotspots: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hs: Dictionary in hotspots:
		out.append({
			"prop_id": str(hs.get("prop_id", "")),
			"anchor": hs.get("anchor", Vector2(0.5, 0.5)),
			"hit_size": hs.get("hit_size", Vector2(110.0, 110.0)),
			"default_state": str(hs.get("default_state", "default")),
		})
	return out


static func _build_v10_scene_preset(scene_id: StringName) -> Dictionary[String, Variant]:
	var preset: Dictionary[String, Variant] = {}
	match scene_id:
		STAGE_RAINY_BALCONY:
			var hs6: Array[Dictionary] = [
				_make_hotspot_default("hs_bamboo_clothes_pole", "prop_clothes_pole", "竹竿衣架", Vector2(0.38, 0.22), Vector2(168.0, 92.0), "damp", 14),
				_make_hotspot_default("hs_dripping_pothos_vine", "prop_pothos_pot", "垂盆绿萝", Vector2(0.16, 0.42), Vector2(124.0, 136.0), "dewy", 18),
				_make_hotspot_default("hs_plastic_watering_can", "prop_watering_can", "塑料水壶", Vector2(0.18, 0.68), Vector2(116.0, 112.0), "half", 22),
				_make_hotspot_default("hs_wet_slipper_pair", "prop_slippers", "湿拖鞋", Vector2(0.36, 0.72), Vector2(112.0, 88.0), "wet", 24),
				_make_hotspot_default("hs_stray_cat_bowl", "prop_stray_cat", "窗台猫碗", Vector2(0.66, 0.56), Vector2(116.0, 108.0), "rain_filled", 26),
				_make_hotspot_default("hs_balcony_door_glass", "prop_fog_glass", "阳台门玻", Vector2(0.80, 0.64), Vector2(164.0, 152.0), "fogged", 28),
			]
			preset = {
				"stage_id": STAGE_RAINY_BALCONY,
				"is_night": true,
				"lum_floor": 0.22,
				"lum_ceiling": 0.44,
				"default_mood": int(NarrativeTypes.LightingMood.RAIN_NIGHT),
				"pulse_mode": &"balcony_afterglow_drip",
				"parallax_px": PackedFloat32Array([0.8, 1.8, 3.6, 7.2]),
				"canvas_modulate": Color(0.89, 0.93, 0.97, 1.0),
				"lamp_pos": Vector2(960.0, 290.0),
				"lamp_radius": 340.0,
				"lamp_glow_color": Color(0.95, 0.77, 0.48, 0.24),
				"secondary_glow_pos": Vector2(310.0, 220.0),
				"secondary_glow_radius": 310.0,
				"secondary_glow_color": Color(0.58, 0.72, 0.84, 0.12),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.032,
				"exposure": 1.01,
				"rain_amount": 0.52,
				"rain_time_scale": 0.46,
				"rain_wind_tilt": 0.06,
				"rain_drop_scale": 0.96,
				"rain_highlight_gain": 0.34,
				"rain_tint_color": Color(0.60, 0.73, 0.85, 0.14),
				"fog_amount": 0.32,
				"fog_color": Color(0.84, 0.84, 0.81, 1.0),
				"refraction_px": 1.6,
				"steam_amount": 0.18,
				"steam_rise_speed": 0.22,
				"steam_curl_amp": 0.08,
				"beam_strength": 0.0,
				"beam_tint": Color(0.94, 0.78, 0.52, 1.0),
				"dust_amount": 0.12,
				"dust_speed": 0.04,
				"light_phase": 0,
				"rain_rect": Rect2(72.0, 36.0, 760.0, 390.0),
				"condensation_rect": Rect2(860.0, 160.0, 320.0, 340.0),
				"sunbeam_rect": Rect2(),
				"fallback_top": Color(0.19, 0.28, 0.36, 1.0),
				"fallback_bottom": Color(0.46, 0.44, 0.38, 1.0),
				"steam_sockets": [],
				"props": _props_from_hotspots(hs6),
				"hotspot_defaults": hs6,
			}
		STAGE_ALLEY_PARCEL_BENCH:
			var hs7: Array[Dictionary] = [
				_make_hotspot_default("parcel_locker_keypad", "prop_parcel_box", "自提柜屏", Vector2(0.18, 0.42), Vector2(138.0, 148.0), "lit", 16),
				_make_hotspot_default("parcel_slip", "prop_calendar_note", "取件纸条", Vector2(0.25, 0.56), Vector2(96.0, 88.0), "tucked", 18),
				_make_hotspot_default("wooden_alley_bench", "prop_red_stool", "木长椅", Vector2(0.52, 0.62), Vector2(168.0, 112.0), "damp", 20),
				_make_hotspot_default("convenience_bag", "prop_porridge_bag", "便利店袋", Vector2(0.43, 0.73), Vector2(118.0, 126.0), "resting", 22),
				_make_hotspot_default("stray_tabby_cat", "prop_stray_cat", "巷口橘猫", Vector2(0.66, 0.71), Vector2(124.0, 112.0), "curled", 24),
				_make_hotspot_default("fruit_stall_tangerines", "prop_tangerine_whole", "水果摊橘", Vector2(0.84, 0.52), Vector2(112.0, 102.0), "whole", 26),
			]
			preset = {
				"stage_id": STAGE_ALLEY_PARCEL_BENCH,
				"is_night": true,
				"lum_floor": 0.24,
				"lum_ceiling": 0.48,
				"default_mood": int(NarrativeTypes.LightingMood.CONVENIENCE_NEON),
				"pulse_mode": &"alley_locker_warm_breath",
				"parallax_px": PackedFloat32Array([0.9, 2.0, 4.0, 8.0]),
				"canvas_modulate": Color(0.92, 0.93, 0.95, 1.0),
				"lamp_pos": Vector2(640.0, 168.0),
				"lamp_radius": 380.0,
				"lamp_glow_color": Color(0.98, 0.80, 0.50, 0.28),
				"secondary_glow_pos": Vector2(236.0, 304.0),
				"secondary_glow_radius": 280.0,
				"secondary_glow_color": Color(0.66, 0.80, 0.90, 0.14),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.036,
				"exposure": 1.02,
				"rain_amount": 0.28,
				"rain_time_scale": 0.42,
				"rain_wind_tilt": 0.05,
				"rain_drop_scale": 0.92,
				"rain_highlight_gain": 0.26,
				"rain_tint_color": Color(0.60, 0.71, 0.82, 0.12),
				"fog_amount": 0.18,
				"fog_color": Color(0.85, 0.83, 0.78, 1.0),
				"refraction_px": 1.2,
				"steam_amount": 0.36,
				"steam_rise_speed": 0.26,
				"steam_curl_amp": 0.09,
				"beam_strength": 0.08,
				"beam_tint": Color(0.97, 0.81, 0.54, 1.0),
				"dust_amount": 0.18,
				"dust_speed": 0.05,
				"light_phase": 1,
				"rain_rect": Rect2(64.0, 32.0, 1140.0, 340.0),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(440.0, 96.0, 420.0, 360.0),
				"fallback_top": Color(0.21, 0.28, 0.35, 1.0),
				"fallback_bottom": Color(0.56, 0.47, 0.36, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.71, 0.38), "size": Vector2(130.0, 190.0)},
				],
				"props": _props_from_hotspots(hs7),
				"hotspot_defaults": hs7,
			}
		STAGE_MIDNIGHT_KITCHEN:
			var hs8: Array[Dictionary] = [
				_make_hotspot_default("hs_fridge_notes", "prop_calendar_note", "冰箱便签", Vector2(0.15, 0.34), Vector2(104.0, 96.0), "pinned", 14),
				_make_hotspot_default("hs_frozen_wonton", "prop_wonton_box", "冻馄饨盒", Vector2(0.18, 0.62), Vector2(118.0, 108.0), "chilled", 18),
				_make_hotspot_default("hs_ginger_mug", "prop_ginger_mug", "姜茶瓷杯", Vector2(0.31, 0.72), Vector2(104.0, 112.0), "steaming", 20),
				_make_hotspot_default("hs_ceramic_saucepan", "prop_steaming_bowl", "小奶锅", Vector2(0.42, 0.58), Vector2(132.0, 116.0), "simmering", 22),
				_make_hotspot_default("hs_electric_kettle", "prop_kettle", "电热水壶", Vector2(0.58, 0.50), Vector2(120.0, 146.0), "warm", 24),
				_make_hotspot_default("hs_cabinet_strip_light", "prop_nightlight", "橱柜灯带", Vector2(0.46, 0.19), Vector2(156.0, 72.0), "on", 12),
			]
			preset = {
				"stage_id": STAGE_MIDNIGHT_KITCHEN,
				"is_night": true,
				"lum_floor": 0.22,
				"lum_ceiling": 0.45,
				"default_mood": int(NarrativeTypes.LightingMood.WARM_LAMP),
				"pulse_mode": &"midnight_kettle_warm_glow",
				"parallax_px": PackedFloat32Array([0.7, 1.6, 3.2, 6.4]),
				"canvas_modulate": Color(0.95, 0.92, 0.87, 1.0),
				"lamp_pos": Vector2(588.0, 178.0),
				"lamp_radius": 380.0,
				"lamp_glow_color": Color(0.98, 0.80, 0.50, 0.28),
				"secondary_glow_pos": Vector2(742.0, 360.0),
				"secondary_glow_radius": 240.0,
				"secondary_glow_color": Color(0.94, 0.75, 0.46, 0.16),
				"vignette_strength": 0.08,
				"grain_amount": 0.008,
				"warm_lift": 0.044,
				"exposure": 1.02,
				"rain_amount": 0.0,
				"rain_time_scale": 0.0,
				"rain_wind_tilt": 0.0,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.0,
				"rain_tint_color": Color(0.60, 0.72, 0.84, 0.0),
				"fog_amount": 0.24,
				"fog_color": Color(0.88, 0.85, 0.80, 1.0),
				"refraction_px": 1.2,
				"steam_amount": 0.58,
				"steam_rise_speed": 0.34,
				"steam_curl_amp": 0.11,
				"beam_strength": 0.06,
				"beam_tint": Color(0.96, 0.79, 0.50, 1.0),
				"dust_amount": 0.18,
				"dust_speed": 0.04,
				"light_phase": 2,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(380.0, 180.0, 320.0, 220.0),
				"sunbeam_rect": Rect2(340.0, 120.0, 480.0, 340.0),
				"fallback_top": Color(0.22, 0.26, 0.30, 1.0),
				"fallback_bottom": Color(0.60, 0.50, 0.38, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.58, 0.50), "size": Vector2(110.0, 185.0)},
					{"anchor": Vector2(0.42, 0.58), "size": Vector2(124.0, 195.0)},
				],
				"props": _props_from_hotspots(hs8),
				"hotspot_defaults": hs8,
			}
		STAGE_KEEPSAKE_WORKBENCH:
			var hs9: Array[Dictionary] = [
				_make_hotspot_default("hs_desk_lamp", "prop_desk_lamp", "旧台灯", Vector2(0.16, 0.28), Vector2(124.0, 152.0), "low", 14),
				_make_hotspot_default("hs_vintage_radio", "prop_radio", "旧收音机", Vector2(0.24, 0.44), Vector2(122.0, 96.0), "tuned", 16),
				_make_hotspot_default("hs_morning_tea_mug", "prop_hot_mug", "早茶瓷杯", Vector2(0.34, 0.60), Vector2(104.0, 112.0), "warm", 18),
				_make_hotspot_default("hs_osmanthus_bookmark", "prop_osmanthus_bookmark", "桂花书签", Vector2(0.58, 0.38), Vector2(104.0, 88.0), "pressed", 20),
				_make_hotspot_default("hs_folded_note", "prop_calendar_note", "对折纸条", Vector2(0.66, 0.64), Vector2(110.0, 94.0), "folded", 22),
				_make_hotspot_default("hs_keepsake_tray", "prop_wax_stamp_tool", "火漆印章", Vector2(0.84, 0.56), Vector2(126.0, 118.0), "ready", 26),
				_make_hotspot_default("hs_silent_phone", "prop_phone_flipped", "静音手机", Vector2(0.82, 0.72), Vector2(102.0, 116.0), "face_down", 28),
			]
			preset = {
				"stage_id": STAGE_KEEPSAKE_WORKBENCH,
				"is_night": false,
				"lum_floor": 0.38,
				"lum_ceiling": 0.64,
				"default_mood": int(NarrativeTypes.LightingMood.MORNING_SUN),
				"pulse_mode": &"workbench_morning_sun_patch",
				"parallax_px": PackedFloat32Array([0.7, 1.5, 3.0, 6.0]),
				"canvas_modulate": Color(1.0, 0.98, 0.94, 1.0),
				"lamp_pos": Vector2(486.0, 210.0),
				"lamp_radius": 420.0,
				"lamp_glow_color": Color(1.0, 0.92, 0.74, 0.24),
				"secondary_glow_pos": Vector2(920.0, 350.0),
				"secondary_glow_radius": 320.0,
				"secondary_glow_color": Color(0.98, 0.87, 0.66, 0.16),
				"vignette_strength": 0.05,
				"grain_amount": 0.006,
				"warm_lift": 0.048,
				"exposure": 1.02,
				"rain_amount": 0.0,
				"rain_time_scale": 0.0,
				"rain_wind_tilt": 0.0,
				"rain_drop_scale": 1.0,
				"rain_highlight_gain": 0.0,
				"rain_tint_color": Color(0.62, 0.74, 0.88, 0.0),
				"fog_amount": 0.0,
				"fog_color": Color(0.90, 0.88, 0.84, 1.0),
				"refraction_px": 0.0,
				"steam_amount": 0.30,
				"steam_rise_speed": 0.24,
				"steam_curl_amp": 0.08,
				"beam_strength": 0.20,
				"beam_tint": Color(1.0, 0.91, 0.72, 1.0),
				"dust_amount": 0.36,
				"dust_speed": 0.05,
				"light_phase": 4,
				"rain_rect": Rect2(),
				"condensation_rect": Rect2(),
				"sunbeam_rect": Rect2(180.0, 28.0, 740.0, 520.0),
				"fallback_top": Color(0.74, 0.68, 0.56, 1.0),
				"fallback_bottom": Color(0.64, 0.56, 0.45, 1.0),
				"steam_sockets": [
					{"anchor": Vector2(0.34, 0.60), "size": Vector2(96.0, 152.0)},
				],
				"props": _props_from_hotspots(hs9),
				"hotspot_defaults": hs9,
			}
		_:
			preset = SceneAtmospherePresets.get_preset(STAGE_TITLE)

	_attach_v10_scene_metadata(preset, scene_id)
	return preset


# ------------------------------------------------------------------------------
# Internal 37-Prop & 18-GLB Keepsake Catalog Builders
# ------------------------------------------------------------------------------

static func _make_prop_entry(
	prop_id: StringName,
	source_tier: StringName,
	display_title: String,
	png_path: String,
	glb_id: StringName,
	glb_filename: String,
	cam_distance: float,
	cam_tilt_deg: float,
	canonical_v9_prop_id: StringName,
	default_scenes: Array[StringName]
) -> Dictionary:
	return {
		"prop_id": prop_id,
		"source_tier": source_tier,
		"display_title": display_title,
		"png_path": png_path,
		"glb_id": glb_id,
		"glb_path": MODELS_V10_DIR + glb_filename,
		"workbench_camera_distance": cam_distance,
		"workbench_camera_tilt_deg": cam_tilt_deg,
		"workbench_camera_fov_deg": DEFAULT_WORKBENCH_FOV_DEG,
		"canonical_v9_prop_id": canonical_v9_prop_id,
		"default_scenes": default_scenes.duplicate(),
		"family_boundary_safe": true,
	}


static func _build_prop_catalog() -> Dictionary[StringName, Dictionary]:
	var c: Dictionary[StringName, Dictionary] = {}

	# --- 21 Existing Transparent RGBA Props (`res://assets/props/*.png`) ---
	c[&"prop_calendar_note"] = _make_prop_entry(
		&"prop_calendar_note", &"v9_existing", "挂历纸条",
		PROPS_EXISTING_DIR + "prop_calendar_note.png",
		&"calendar_notebook_3d", "calendar_notebook_3d.glb",
		0.48, 32.0, &"prop_calendar_note",
		[STAGE_TITLE, STAGE_NIGHT_DESK, STAGE_DUSK_KITCHEN, STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_desk_lamp"] = _make_prop_entry(
		&"prop_desk_lamp", &"v9_existing", "暖黄台灯",
		PROPS_EXISTING_DIR + "prop_desk_lamp.png",
		&"desk_lamp_3d", "desk_lamp_3d.glb",
		0.68, 22.0, &"prop_desk_lamp",
		[STAGE_TITLE, STAGE_NIGHT_DESK, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_envelope_stamp"] = _make_prop_entry(
		&"prop_envelope_stamp", &"v9_existing", "折纸印章",
		PROPS_EXISTING_DIR + "prop_envelope_stamp.png",
		&"heart_wax_seal_3d", "heart_wax_seal_3d.glb",
		0.40, 30.0, &"prop_fold_seal",
		[STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_fog_glass"] = _make_prop_entry(
		&"prop_fog_glass", &"v9_existing", "雾气玻璃",
		PROPS_EXISTING_DIR + "prop_fog_glass.png",
		&"balcony_window_frame_3d", "balcony_window_frame_3d.glb",
		0.90, 18.0, &"prop_fog_glass",
		[STAGE_COMMUTE_STORE, STAGE_RAINY_BALCONY]
	)
	c[&"prop_hot_mug"] = _make_prop_entry(
		&"prop_hot_mug", &"v9_existing", "白瓷热杯",
		PROPS_EXISTING_DIR + "prop_hot_mug.png",
		&"ceramic_mug_3d", "ceramic_mug_3d.glb",
		0.44, 24.0, &"prop_hot_cup",
		[STAGE_COMMUTE_STORE, STAGE_NIGHT_DESK, STAGE_DUSK_KITCHEN, STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_phone_flipped"] = _make_prop_entry(
		&"prop_phone_flipped", &"v9_existing", "反扣手机",
		PROPS_EXISTING_DIR + "prop_phone_flipped.png",
		&"smartphone_3d", "smartphone_3d.glb",
		0.46, 30.0, &"prop_phone",
		[STAGE_NIGHT_DESK, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_phone_idle"] = _make_prop_entry(
		&"prop_phone_idle", &"v9_existing", "亮屏手机",
		PROPS_EXISTING_DIR + "prop_phone_idle.png",
		&"smartphone_3d", "smartphone_3d.glb",
		0.46, 30.0, &"prop_phone",
		[STAGE_COMMUTE_STORE, STAGE_NIGHT_DESK, STAGE_HALLWAY_AWNING]
	)
	c[&"prop_porridge_bag"] = _make_prop_entry(
		&"prop_porridge_bag", &"v9_existing", "姜粥暖袋",
		PROPS_EXISTING_DIR + "prop_porridge_bag.png",
		&"porridge_bag_3d", "porridge_bag_3d.glb",
		0.58, 24.0, &"prop_warm_bag",
		[STAGE_HALLWAY_AWNING, STAGE_DUSK_KITCHEN, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_radio"] = _make_prop_entry(
		&"prop_radio", &"v9_existing", "老收音机",
		PROPS_EXISTING_DIR + "prop_radio.png",
		&"vintage_radio_3d", "vintage_radio_3d.glb",
		0.60, 22.0, &"prop_radio",
		[STAGE_NIGHT_DESK, STAGE_HALLWAY_AWNING, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_rain_window"] = _make_prop_entry(
		&"prop_rain_window", &"v9_existing", "雨夜铝窗",
		PROPS_EXISTING_DIR + "prop_rain_window.png",
		&"balcony_window_frame_3d", "balcony_window_frame_3d.glb",
		0.92, 18.0, &"prop_rain_window",
		[STAGE_TITLE, STAGE_NIGHT_DESK, STAGE_MORNING_WINDOW, STAGE_RAINY_BALCONY]
	)
	c[&"prop_red_stool"] = _make_prop_entry(
		&"prop_red_stool", &"v9_existing", "红塑料凳",
		PROPS_EXISTING_DIR + "prop_red_stool.png",
		&"red_plastic_stool_3d", "red_plastic_stool_3d.glb",
		0.74, 22.0, &"prop_red_stool",
		[STAGE_COMMUTE_STORE, STAGE_HALLWAY_AWNING, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_riceball"] = _make_prop_entry(
		&"prop_riceball", &"v9_existing", "暖柜饭团",
		PROPS_EXISTING_DIR + "prop_riceball.png",
		&"onigiri_pack_3d", "onigiri_pack_3d.glb",
		0.42, 26.0, &"prop_riceball",
		[STAGE_COMMUTE_STORE]
	)
	c[&"prop_steaming_bowl"] = _make_prop_entry(
		&"prop_steaming_bowl", &"v9_existing", "热汤面碗",
		PROPS_EXISTING_DIR + "prop_steaming_bowl.png",
		&"noodle_bowl_3d", "noodle_bowl_3d.glb",
		0.52, 26.0, &"prop_noodle_bowl",
		[STAGE_TITLE, STAGE_NIGHT_DESK, STAGE_HALLWAY_AWNING, STAGE_DUSK_KITCHEN, STAGE_MIDNIGHT_KITCHEN]
	)
	c[&"prop_sunset_photo"] = _make_prop_entry(
		&"prop_sunset_photo", &"v9_existing", "晚霞相框",
		PROPS_EXISTING_DIR + "prop_sunset_photo.png",
		&"wooden_photo_frame_3d", "wooden_photo_frame_3d.glb",
		0.52, 22.0, &"prop_sunset_photo",
		[STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_tangerine_peeled"] = _make_prop_entry(
		&"prop_tangerine_peeled", &"v9_existing", "剥开橘瓣",
		PROPS_EXISTING_DIR + "prop_tangerine_peeled.png",
		&"tangerine_peeled_3d", "tangerine_peeled_3d.glb",
		0.40, 28.0, &"prop_tangerine",
		[STAGE_NIGHT_DESK, STAGE_DUSK_KITCHEN, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_tangerine_whole"] = _make_prop_entry(
		&"prop_tangerine_whole", &"v9_existing", "青皮砂糖橘",
		PROPS_EXISTING_DIR + "prop_tangerine_whole.png",
		&"tangerine_peeled_3d", "tangerine_peeled_3d.glb",
		0.40, 28.0, &"prop_tangerine",
		[STAGE_NIGHT_DESK, STAGE_DUSK_KITCHEN, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_thermos"] = _make_prop_entry(
		&"prop_thermos", &"v9_existing", "花纹暖壶",
		PROPS_EXISTING_DIR + "prop_thermos.png",
		&"floral_thermos_3d", "floral_thermos_3d.glb",
		0.64, 20.0, &"prop_thermos",
		[STAGE_TITLE, STAGE_DUSK_KITCHEN]
	)
	c[&"prop_tissue_pack"] = _make_prop_entry(
		&"prop_tissue_pack", &"v9_existing", "抽纸小包",
		PROPS_EXISTING_DIR + "prop_tissue_pack.png",
		&"folded_towels_3d", "folded_towels_3d.glb",
		0.46, 26.0, &"prop_tissue_pack",
		[STAGE_COMMUTE_STORE]
	)
	c[&"prop_umbrella"] = _make_prop_entry(
		&"prop_umbrella", &"v9_existing", "湿折雨伞",
		PROPS_EXISTING_DIR + "prop_umbrella.png",
		&"folded_umbrella_3d", "folded_umbrella_3d.glb",
		0.72, 20.0, &"prop_umbrella",
		[STAGE_COMMUTE_STORE, STAGE_HALLWAY_AWNING, STAGE_DUSK_KITCHEN]
	)
	c[&"prop_veggie_bag"] = _make_prop_entry(
		&"prop_veggie_bag", &"v9_existing", "青菜提袋",
		PROPS_EXISTING_DIR + "prop_veggie_bag.png",
		&"veggie_tote_3d", "veggie_tote_3d.glb",
		0.62, 24.0, &"prop_veg_bag",
		[STAGE_COMMUTE_STORE]
	)
	c[&"prop_voice_lamp"] = _make_prop_entry(
		&"prop_voice_lamp", &"v9_existing", "楼道声控灯",
		PROPS_EXISTING_DIR + "prop_voice_lamp.png",
		&"outage_lantern_3d", "outage_lantern_3d.glb",
		0.56, 22.0, &"prop_voice_lamp",
		[STAGE_HALLWAY_AWNING]
	)

	# --- 16 New v10 Transparent RGBA Props (`res://assets/props/v10/*.png`) ---
	c[&"prop_bus_card"] = _make_prop_entry(
		&"prop_bus_card", &"v10_new", "旧公交卡",
		PROPS_V10_DIR + "prop_bus_card.png",
		&"bus_transit_card_3d", "bus_transit_card_3d.glb",
		0.42, 30.0, &"prop_phone",
		[STAGE_COMMUTE_STORE, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_clothes_pole"] = _make_prop_entry(
		&"prop_clothes_pole", &"v10_new", "竹竿衣架",
		PROPS_V10_DIR + "prop_clothes_pole.png",
		&"bamboo_clothes_pole_3d", "bamboo_clothes_pole_3d.glb",
		0.86, 20.0, &"prop_rain_window",
		[STAGE_RAINY_BALCONY]
	)
	c[&"prop_garlic_cloves"] = _make_prop_entry(
		&"prop_garlic_cloves", &"v10_new", "网兜大蒜",
		PROPS_V10_DIR + "prop_garlic_cloves.png",
		&"garlic_mesh_bag_3d", "garlic_mesh_bag_3d.glb",
		0.48, 26.0, &"prop_veg_bag",
		[STAGE_HALLWAY_AWNING, STAGE_MIDNIGHT_KITCHEN]
	)
	c[&"prop_ginger_mug"] = _make_prop_entry(
		&"prop_ginger_mug", &"v10_new", "姜茶瓷杯",
		PROPS_V10_DIR + "prop_ginger_mug.png",
		&"ginger_tea_cup_3d", "ginger_tea_cup_3d.glb",
		0.44, 24.0, &"prop_hot_cup",
		[STAGE_MIDNIGHT_KITCHEN, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_house_keys"] = _make_prop_entry(
		&"prop_house_keys", &"v10_new", "旧门钥匙",
		PROPS_V10_DIR + "prop_house_keys.png",
		&"house_keys_tag_3d", "house_keys_tag_3d.glb",
		0.42, 30.0, &"prop_fold_seal",
		[STAGE_HALLWAY_AWNING, STAGE_DUSK_KITCHEN, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_kettle"] = _make_prop_entry(
		&"prop_kettle", &"v10_new", "电热水壶",
		PROPS_V10_DIR + "prop_kettle.png",
		&"electric_kettle_3d", "electric_kettle_3d.glb",
		0.62, 22.0, &"prop_thermos",
		[STAGE_MIDNIGHT_KITCHEN]
	)
	c[&"prop_nightlight"] = _make_prop_entry(
		&"prop_nightlight", &"v10_new", "插电小夜灯",
		PROPS_V10_DIR + "prop_nightlight.png",
		&"nightlight_plug_3d", "nightlight_plug_3d.glb",
		0.44, 24.0, &"prop_desk_lamp",
		[STAGE_NIGHT_DESK, STAGE_MIDNIGHT_KITCHEN]
	)
	c[&"prop_osmanthus_bookmark"] = _make_prop_entry(
		&"prop_osmanthus_bookmark", &"v10_new", "桂花书签",
		PROPS_V10_DIR + "prop_osmanthus_bookmark.png",
		&"osmanthus_jar_3d", "osmanthus_jar_3d.glb",
		0.46, 26.0, &"prop_calendar_note",
		[STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_parcel_box"] = _make_prop_entry(
		&"prop_parcel_box", &"v10_new", "麻绳包裹",
		PROPS_V10_DIR + "prop_parcel_box.png",
		&"parcel_box_twine_3d", "parcel_box_twine_3d.glb",
		0.60, 26.0, &"prop_warm_bag",
		[STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_pothos_pot"] = _make_prop_entry(
		&"prop_pothos_pot", &"v10_new", "阳台绿萝",
		PROPS_V10_DIR + "prop_pothos_pot.png",
		&"pothos_plant_3d", "pothos_plant_3d.glb",
		0.56, 24.0, &"prop_rain_window",
		[STAGE_TITLE, STAGE_MORNING_WINDOW, STAGE_RAINY_BALCONY]
	)
	c[&"prop_slippers"] = _make_prop_entry(
		&"prop_slippers", &"v10_new", "居家拖鞋",
		PROPS_V10_DIR + "prop_slippers.png",
		&"home_slippers_3d", "home_slippers_3d.glb",
		0.54, 28.0, &"prop_red_stool",
		[STAGE_RAINY_BALCONY]
	)
	c[&"prop_steamed_bun"] = _make_prop_entry(
		&"prop_steamed_bun", &"v10_new", "热气馒头",
		PROPS_V10_DIR + "prop_steamed_bun.png",
		&"steamed_bun_plate_3d", "steamed_bun_plate_3d.glb",
		0.50, 26.0, &"prop_riceball",
		[STAGE_DUSK_KITCHEN, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_stray_cat"] = _make_prop_entry(
		&"prop_stray_cat", &"v10_new", "巷口橘猫",
		PROPS_V10_DIR + "prop_stray_cat.png",
		&"keepsake_wooden_tray_3d", "keepsake_wooden_tray_3d.glb",
		0.68, 24.0, &"prop_warm_bag",
		[STAGE_RAINY_BALCONY, STAGE_ALLEY_PARCEL_BENCH]
	)
	c[&"prop_watering_can"] = _make_prop_entry(
		&"prop_watering_can", &"v10_new", "塑料水壶",
		PROPS_V10_DIR + "prop_watering_can.png",
		&"watering_can_3d", "watering_can_3d.glb",
		0.62, 22.0, &"prop_thermos",
		[STAGE_RAINY_BALCONY]
	)
	c[&"prop_wax_stamp_tool"] = _make_prop_entry(
		&"prop_wax_stamp_tool", &"v10_new", "火漆印章",
		PROPS_V10_DIR + "prop_wax_stamp_tool.png",
		&"heart_wax_seal_3d", "heart_wax_seal_3d.glb",
		0.40, 30.0, &"prop_fold_seal",
		[STAGE_MORNING_WINDOW, STAGE_KEEPSAKE_WORKBENCH]
	)
	c[&"prop_wonton_box"] = _make_prop_entry(
		&"prop_wonton_box", &"v10_new", "冻馄饨盒",
		PROPS_V10_DIR + "prop_wonton_box.png",
		&"wonton_box_3d", "wonton_box_3d.glb",
		0.54, 28.0, &"prop_noodle_bowl",
		[STAGE_MIDNIGHT_KITCHEN]
	)
	return c


static func _make_keepsake_entry(
	keepsake_id: StringName,
	display_title: String,
	glb_filename: String,
	png_path: String,
	linked_prop_id: StringName,
	cam_distance: float,
	cam_tilt_deg: float,
	default_scene_id: StringName
) -> Dictionary:
	return {
		"keepsake_id": keepsake_id,
		"display_title": display_title,
		"glb_path": MODELS_V10_DIR + glb_filename,
		"png_path": png_path,
		"linked_prop_id": linked_prop_id,
		"workbench_camera_distance": cam_distance,
		"workbench_camera_tilt_deg": cam_tilt_deg,
		"workbench_camera_fov_deg": DEFAULT_WORKBENCH_FOV_DEG,
		"default_scene_id": default_scene_id,
		"family_boundary_safe": true,
	}


static func _build_keepsake_catalog() -> Dictionary[StringName, Dictionary]:
	var c: Dictionary[StringName, Dictionary] = {}
	c[&"noodle_bowl_3d"] = _make_keepsake_entry(
		&"noodle_bowl_3d", "热汤面碗", "noodle_bowl_3d.glb",
		PROPS_EXISTING_DIR + "prop_steaming_bowl.png", &"prop_steaming_bowl",
		0.52, 26.0, STAGE_NIGHT_DESK
	)
	c[&"ceramic_mug_3d"] = _make_keepsake_entry(
		&"ceramic_mug_3d", "温水瓷杯", "ceramic_mug_3d.glb",
		PROPS_EXISTING_DIR + "prop_hot_mug.png", &"prop_hot_mug",
		0.44, 24.0, STAGE_NIGHT_DESK
	)
	c[&"tangerine_peeled_3d"] = _make_keepsake_entry(
		&"tangerine_peeled_3d", "半剥砂糖橘", "tangerine_peeled_3d.glb",
		PROPS_EXISTING_DIR + "prop_tangerine_peeled.png", &"prop_tangerine_peeled",
		0.40, 28.0, STAGE_NIGHT_DESK
	)
	c[&"smartphone_3d"] = _make_keepsake_entry(
		&"smartphone_3d", "旧直板手机", "smartphone_3d.glb",
		PROPS_EXISTING_DIR + "prop_phone_idle.png", &"prop_phone_idle",
		0.46, 30.0, STAGE_COMMUTE_STORE
	)
	c[&"desk_lamp_3d"] = _make_keepsake_entry(
		&"desk_lamp_3d", "暖黄旧台灯", "desk_lamp_3d.glb",
		PROPS_EXISTING_DIR + "prop_desk_lamp.png", &"prop_desk_lamp",
		0.68, 22.0, STAGE_NIGHT_DESK
	)
	c[&"floral_thermos_3d"] = _make_keepsake_entry(
		&"floral_thermos_3d", "花纹保温壶", "floral_thermos_3d.glb",
		PROPS_EXISTING_DIR + "prop_thermos.png", &"prop_thermos",
		0.64, 20.0, STAGE_DUSK_KITCHEN
	)
	c[&"porridge_bag_3d"] = _make_keepsake_entry(
		&"porridge_bag_3d", "姜粥保温袋", "porridge_bag_3d.glb",
		PROPS_EXISTING_DIR + "prop_porridge_bag.png", &"prop_porridge_bag",
		0.58, 24.0, STAGE_DUSK_KITCHEN
	)
	c[&"vintage_radio_3d"] = _make_keepsake_entry(
		&"vintage_radio_3d", "窗台收音机", "vintage_radio_3d.glb",
		PROPS_EXISTING_DIR + "prop_radio.png", &"prop_radio",
		0.60, 22.0, STAGE_HALLWAY_AWNING
	)
	c[&"calendar_notebook_3d"] = _make_keepsake_entry(
		&"calendar_notebook_3d", "旧挂历纸条", "calendar_notebook_3d.glb",
		PROPS_EXISTING_DIR + "prop_calendar_note.png", &"prop_calendar_note",
		0.48, 32.0, STAGE_NIGHT_DESK
	)
	c[&"folded_umbrella_3d"] = _make_keepsake_entry(
		&"folded_umbrella_3d", "收拢雨伞", "folded_umbrella_3d.glb",
		PROPS_EXISTING_DIR + "prop_umbrella.png", &"prop_umbrella",
		0.72, 20.0, STAGE_COMMUTE_STORE
	)
	c[&"onigiri_pack_3d"] = _make_keepsake_entry(
		&"onigiri_pack_3d", "热柜饭团", "onigiri_pack_3d.glb",
		PROPS_EXISTING_DIR + "prop_riceball.png", &"prop_riceball",
		0.42, 26.0, STAGE_COMMUTE_STORE
	)
	c[&"veggie_tote_3d"] = _make_keepsake_entry(
		&"veggie_tote_3d", "青菜塑料袋", "veggie_tote_3d.glb",
		PROPS_EXISTING_DIR + "prop_veggie_bag.png", &"prop_veggie_bag",
		0.62, 24.0, STAGE_COMMUTE_STORE
	)
	c[&"red_plastic_stool_3d"] = _make_keepsake_entry(
		&"red_plastic_stool_3d", "红塑料矮凳", "red_plastic_stool_3d.glb",
		PROPS_EXISTING_DIR + "prop_red_stool.png", &"prop_red_stool",
		0.74, 22.0, STAGE_HALLWAY_AWNING
	)
	c[&"pothos_plant_3d"] = _make_keepsake_entry(
		&"pothos_plant_3d", "阳台绿萝盆", "pothos_plant_3d.glb",
		PROPS_V10_DIR + "prop_pothos_pot.png", &"prop_pothos_pot",
		0.56, 24.0, STAGE_RAINY_BALCONY
	)
	c[&"wooden_photo_frame_3d"] = _make_keepsake_entry(
		&"wooden_photo_frame_3d", "胡桃木相框", "wooden_photo_frame_3d.glb",
		PROPS_EXISTING_DIR + "prop_sunset_photo.png", &"prop_sunset_photo",
		0.52, 22.0, STAGE_MORNING_WINDOW
	)
	c[&"heart_wax_seal_3d"] = _make_keepsake_entry(
		&"heart_wax_seal_3d", "暖红火漆印", "heart_wax_seal_3d.glb",
		PROPS_V10_DIR + "prop_wax_stamp_tool.png", &"prop_wax_stamp_tool",
		0.40, 30.0, STAGE_KEEPSAKE_WORKBENCH
	)
	c[&"keepsake_wooden_tray_3d"] = _make_keepsake_entry(
		&"keepsake_wooden_tray_3d", "木质纪念盘", "keepsake_wooden_tray_3d.glb",
		PROPS_EXISTING_DIR + "prop_envelope_stamp.png", &"prop_envelope_stamp",
		0.76, 28.0, STAGE_KEEPSAKE_WORKBENCH
	)
	c[&"balcony_window_frame_3d"] = _make_keepsake_entry(
		&"balcony_window_frame_3d", "铝合金雨窗", "balcony_window_frame_3d.glb",
		PROPS_EXISTING_DIR + "prop_rain_window.png", &"prop_rain_window",
		0.92, 18.0, STAGE_RAINY_BALCONY
	)
	return c
