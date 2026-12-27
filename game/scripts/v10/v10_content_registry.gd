class_name V10ContentRegistry
extends RefCounted

## Unified modular JSON content loader & query registry for 《给明天留一份》 v10.0.
## Loads optional modular datasets from:
##   res://data/v10/{routes,explore,phone,radio,callbacks,vignettes,
##                   interactions,dialogues,epilogue,linger,album,
##                   encounters,diary,interludes,keepsakes,atmosphere}/*.json
## Also auto-discovers `phone/extra_thread_*.json` and `radio/special_broadcast_*.json`.
## Gracefully tolerates any not-yet-present directory or file, enforces strict
## `family_boundary_locked` filtering, returns defensive duplicates to protect
## cached data from caller mutation, and releases all references cleanly on `clear()`.

const DEFAULT_DATA_DIR: String = "res://data/v10"
const DIR_ROUTES: String = "routes"
const DIR_EXPLORE: String = "explore"
const DIR_PHONE: String = "phone"
const DIR_RADIO: String = "radio"
const DIR_CALLBACKS: String = "callbacks"
const DIR_VIGNETTES: String = "vignettes"
const DIR_INTERACTIONS: String = "interactions"
const DIR_DIALOGUES: String = "dialogues"
const DIR_EPILOGUE: String = "epilogue"
const DIR_LINGER: String = "linger"
const DIR_ALBUM: String = "album"
const DIR_ENCOUNTERS: String = "encounters"
const DIR_DIARY: String = "diary"
const DIR_INTERLUDES: String = "interludes"
const DIR_KEEPSAKES: String = "keepsakes"
const DIR_ATMOSPHERE: String = "atmosphere"

var _base_dir: String = DEFAULT_DATA_DIR
var _loaded: bool = false

var _free_roam_scenes: Dictionary = {}
var _free_roam_aliases: Dictionary = {}
var _explore_extras: Dictionary = {}
var _explore_extra_aliases: Dictionary = {}
var _expanded_routes: Dictionary = {}
var _phone_packs: Array[Dictionary] = []
var _wechat_threads: Array[Dictionary] = []
var _wechat_thread_safe: Array[bool] = []
var _extra_wechat_threads: Array[Dictionary] = []
var _extra_wechat_thread_safe: Array[bool] = []
var _wechat_moments: Array[Dictionary] = []
var _wechat_moment_safe: Array[bool] = []
var _radio_channels: Array[Dictionary] = []
var _special_broadcasts: Array[Dictionary] = []
var _special_broadcast_safe: Array[bool] = []
var _callbacks_by_route: Dictionary = {}
var _callback_pack_count: int = 0
var _vignettes: Array[Dictionary] = []

var _rituals_by_scene: Dictionary = {}
var _ritual_scene_aliases: Dictionary = {}
var _micro_action_packs: Array[Dictionary] = []
var _micro_action_pack_safe: Array[bool] = []
var _deep_conversations: Array[Dictionary] = []
var _epilogue_chapters: Array[Dictionary] = []
var _linger_by_scene: Dictionary = {}
var _linger_scene_aliases: Dictionary = {}
var _companion_albums: Array[Dictionary] = []
var _street_encounters: Array[Dictionary] = []
var _diary_reflections: Array[Dictionary] = []
var _diary_reflection_safe: Array[bool] = []
var _interludes: Array[Dictionary] = []
var _keepsake_stories: Array[Dictionary] = []
var _keepsake_story_safe: Array[bool] = []
var _keepsake_story_by_model: Dictionary = {}
var _atmosphere_presets: Dictionary = {}
var _atmosphere_aliases: Dictionary = {}

var _file_counts: Dictionary = {}
var _parse_errors: PackedStringArray = PackedStringArray()


func _init(base_dir: String = DEFAULT_DATA_DIR) -> void:
	if not base_dir.is_empty():
		_base_dir = base_dir
	_reset_file_counts()


func set_base_dir(dir_path: String) -> void:
	var normalized: String = dir_path.strip_edges()
	if normalized.is_empty():
		normalized = DEFAULT_DATA_DIR
	if normalized == _base_dir:
		return
	_base_dir = normalized
	clear()


func get_base_dir() -> String:
	return _base_dir


func is_loaded() -> bool:
	return _loaded


func clear() -> void:
	_loaded = false
	_free_roam_scenes.clear()
	_free_roam_aliases.clear()
	_explore_extras.clear()
	_explore_extra_aliases.clear()
	_expanded_routes.clear()
	_phone_packs.clear()
	_wechat_threads.clear()
	_wechat_thread_safe.clear()
	_extra_wechat_threads.clear()
	_extra_wechat_thread_safe.clear()
	_wechat_moments.clear()
	_wechat_moment_safe.clear()
	_radio_channels.clear()
	_special_broadcasts.clear()
	_special_broadcast_safe.clear()
	_callbacks_by_route.clear()
	_callback_pack_count = 0
	_vignettes.clear()
	_rituals_by_scene.clear()
	_ritual_scene_aliases.clear()
	_micro_action_packs.clear()
	_micro_action_pack_safe.clear()
	_deep_conversations.clear()
	_epilogue_chapters.clear()
	_linger_by_scene.clear()
	_linger_scene_aliases.clear()
	_companion_albums.clear()
	_street_encounters.clear()
	_diary_reflections.clear()
	_diary_reflection_safe.clear()
	_interludes.clear()
	_keepsake_stories.clear()
	_keepsake_story_safe.clear()
	_keepsake_story_by_model.clear()
	_atmosphere_presets.clear()
	_atmosphere_aliases.clear()
	_parse_errors.clear()
	_reset_file_counts()


func load_all(force_reload: bool = false) -> Dictionary:
	if force_reload:
		clear()
	_ensure_loaded()
	return get_inventory_summary()


func get_free_roam_scene(scene_id: String) -> Dictionary:
	_ensure_loaded()
	var key: String = scene_id.strip_edges()
	if key.is_empty():
		return {}
	if _free_roam_scenes.has(key):
		var direct: Variant = _free_roam_scenes[key]
		if direct is Dictionary:
			var direct_dict: Dictionary = direct
			return direct_dict.duplicate(true)
	if _free_roam_aliases.has(key):
		var canonical: String = str(_free_roam_aliases[key])
		if _free_roam_scenes.has(canonical):
			var aliased: Variant = _free_roam_scenes[canonical]
			if aliased is Dictionary:
				var aliased_dict: Dictionary = aliased
				return aliased_dict.duplicate(true)
	return {}


func get_all_free_roam_scene_ids() -> PackedStringArray:
	_ensure_loaded()
	var ids: PackedStringArray = PackedStringArray()
	for raw_key: Variant in _free_roam_scenes.keys():
		ids.append(str(raw_key))
	ids.sort()
	return ids


func get_explore_extra(extra_id: String) -> Dictionary:
	_ensure_loaded()
	var key: String = extra_id.strip_edges()
	if key.is_empty():
		return {}
	var resolved_key: String = key
	if not _explore_extras.has(resolved_key) and _explore_extra_aliases.has(key):
		resolved_key = str(_explore_extra_aliases[key])
	if not _explore_extras.has(resolved_key):
		return {}
	var raw: Variant = _explore_extras[resolved_key]
	if raw is Dictionary:
		var dict: Dictionary = raw
		return dict.duplicate(true)
	return {}


func get_expanded_route(route_id: String) -> Dictionary:
	_ensure_loaded()
	var raw_key: String = route_id.strip_edges()
	if raw_key.is_empty():
		return {}
	if _expanded_routes.has(raw_key):
		var exact: Variant = _expanded_routes[raw_key]
		if exact is Dictionary:
			var exact_dict: Dictionary = exact
			return exact_dict.duplicate(true)
	var normalized: String = _normalize_route_id(raw_key)
	if _expanded_routes.has(normalized):
		var found: Variant = _expanded_routes[normalized]
		if found is Dictionary:
			var found_dict: Dictionary = found
			return found_dict.duplicate(true)
	return {}


func get_all_expanded_route_ids() -> PackedStringArray:
	_ensure_loaded()
	var ids: PackedStringArray = PackedStringArray()
	for raw_key: Variant in _expanded_routes.keys():
		ids.append(str(raw_key))
	ids.sort()
	return ids


func get_wechat_threads(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _wechat_threads.size()
	for i: int in range(count):
		if family_locked and i < _wechat_thread_safe.size() and not _wechat_thread_safe[i]:
			continue
		var thread_dict: Dictionary = _wechat_threads[i]
		result.append(thread_dict.duplicate(true))
	return result


func get_extra_wechat_threads(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _extra_wechat_threads.size()
	for i: int in range(count):
		if family_locked and i < _extra_wechat_thread_safe.size() and not _extra_wechat_thread_safe[i]:
			continue
		var thread_dict: Dictionary = _extra_wechat_threads[i]
		result.append(thread_dict.duplicate(true))
	return result


func get_wechat_thread(thread_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = thread_id.strip_edges()
	if target.is_empty():
		return {}
	var count: int = _wechat_threads.size()
	for i: int in range(count):
		if family_locked and i < _wechat_thread_safe.size() and not _wechat_thread_safe[i]:
			continue
		var thread_dict: Dictionary = _wechat_threads[i]
		var candidate_id: String = _get_str(thread_dict, "thread_id", _get_str(thread_dict, "id", ""))
		if candidate_id == target:
			return thread_dict.duplicate(true)
	return {}


func get_wechat_moments(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _wechat_moments.size()
	for i: int in range(count):
		if family_locked and i < _wechat_moment_safe.size() and not _wechat_moment_safe[i]:
			continue
		var post_dict: Dictionary = _wechat_moments[i]
		result.append(post_dict.duplicate(true))
	return result


func get_radio_channels() -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	for channel: Dictionary in _radio_channels:
		result.append(channel.duplicate(true))
	return result


func get_radio_channel(channel_id: String) -> Dictionary:
	_ensure_loaded()
	var target: String = channel_id.strip_edges()
	if target.is_empty():
		return {}
	for channel: Dictionary in _radio_channels:
		if _get_str(channel, "channel_id", "") == target:
			return channel.duplicate(true)
	for special: Dictionary in _special_broadcasts:
		var sid: String = _get_str(
			special,
			"broadcast_id",
			_get_str(special, "program_id", _get_str(special, "channel_id", ""))
		)
		if sid == target:
			return special.duplicate(true)
	return {}


func get_special_broadcasts(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _special_broadcasts.size()
	for i: int in range(count):
		if family_locked and i < _special_broadcast_safe.size() and not _special_broadcast_safe[i]:
			continue
		var broadcast: Dictionary = _special_broadcasts[i]
		result.append(broadcast.duplicate(true))
	return result


func get_all_radio_programs(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = get_radio_channels()
	var specials: Array[Dictionary] = get_special_broadcasts(family_locked)
	for item: Dictionary in specials:
		result.append(item)
	return result


func get_callbacks_for(route_id: String, prop_id: String = "", family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var norm_route: String = _normalize_route_id(route_id)
	var target_prop: String = prop_id.strip_edges()
	var norm_target_prop: String = _normalize_prop_id(target_prop)

	var route_keys: PackedStringArray = PackedStringArray()
	if norm_route.is_empty():
		for raw_k: Variant in _callbacks_by_route.keys():
			route_keys.append(str(raw_k))
		route_keys.sort()
	elif _callbacks_by_route.has(norm_route):
		route_keys.append(norm_route)

	for rk: String in route_keys:
		var bucket_var: Variant = _callbacks_by_route[rk]
		if not (bucket_var is Array):
			continue
		var bucket: Array = bucket_var
		for cb_var: Variant in bucket:
			if not (cb_var is Dictionary):
				continue
			var cb: Dictionary = cb_var
			if family_locked and not _is_entry_family_boundary_safe(cb, true):
				continue
			if not target_prop.is_empty():
				var cb_prop: String = _get_str(cb, "trigger_prop_id", _get_str(cb, "prop_id", ""))
				if cb_prop != target_prop and _normalize_prop_id(cb_prop) != norm_target_prop:
					continue
			result.append(cb.duplicate(true))
	return result


func get_vignettes(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	for vignette: Dictionary in _vignettes:
		if family_locked and not _is_entry_family_boundary_safe(vignette, true):
			continue
		result.append(vignette.duplicate(true))
	return result


func get_vignettes_for_scene(scene_id: String, family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var target: String = scene_id.strip_edges()
	var result: Array[Dictionary] = []
	if target.is_empty():
		return result
	var canonical_target: String = _resolve_scene_id(target)
	for vignette: Dictionary in _vignettes:
		if family_locked and not _is_entry_family_boundary_safe(vignette, true):
			continue
		var v_scene: String = _get_str(vignette, "scene_id", "")
		if v_scene == target or v_scene == canonical_target:
			result.append(vignette.duplicate(true))
	return result


func get_scene_rituals(scene_id: String, family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var key: String = scene_id.strip_edges()
	var result: Array[Dictionary] = []
	if key.is_empty():
		return result
	var resolved: String = key
	if not _rituals_by_scene.has(resolved) and _ritual_scene_aliases.has(key):
		resolved = str(_ritual_scene_aliases[key])
	if not _rituals_by_scene.has(resolved):
		var canonical: String = _resolve_scene_id(key)
		if _rituals_by_scene.has(canonical):
			resolved = canonical
	if not _rituals_by_scene.has(resolved):
		return result
	var bucket_var: Variant = _rituals_by_scene[resolved]
	if not (bucket_var is Array):
		return result
	var bucket: Array = bucket_var
	for item_var: Variant in bucket:
		if not (item_var is Dictionary):
			continue
		var ritual: Dictionary = item_var
		if family_locked and not _is_entry_family_boundary_safe(ritual, true):
			continue
		result.append(ritual.duplicate(true))
	return result


func get_all_rituals(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var scene_keys: PackedStringArray = PackedStringArray()
	for raw_k: Variant in _rituals_by_scene.keys():
		scene_keys.append(str(raw_k))
	scene_keys.sort()
	for sk: String in scene_keys:
		var bucket_var: Variant = _rituals_by_scene[sk]
		if not (bucket_var is Array):
			continue
		var bucket: Array = bucket_var
		for item_var: Variant in bucket:
			if not (item_var is Dictionary):
				continue
			var ritual: Dictionary = item_var
			if family_locked and not _is_entry_family_boundary_safe(ritual, true):
				continue
			result.append(ritual.duplicate(true))
	return result


func get_micro_action_packs(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _micro_action_packs.size()
	for i: int in range(count):
		if family_locked and i < _micro_action_pack_safe.size() and not _micro_action_pack_safe[i]:
			continue
		result.append(_micro_action_packs[i].duplicate(true))
	return result


func get_deep_conversations(
	scene_id: String = "",
	route_id: String = "",
	family_locked: bool = false
) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var target_scene: String = scene_id.strip_edges()
	var canonical_scene: String = _resolve_scene_id(target_scene)
	var norm_route: String = _normalize_route_id(route_id)
	for conv: Dictionary in _deep_conversations:
		if family_locked and not _is_entry_family_boundary_safe(conv, true):
			continue
		if not target_scene.is_empty():
			var c_scene: String = _get_str(conv, "scene_id", "")
			if c_scene != target_scene and c_scene != canonical_scene:
				continue
		if not norm_route.is_empty():
			var c_route: String = _normalize_route_id(_get_str(conv, "route_id", ""))
			if c_route != norm_route:
				continue
		result.append(conv.duplicate(true))
	return result


func get_deep_conversation(conv_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = conv_id.strip_edges()
	if target.is_empty():
		return {}
	for conv: Dictionary in _deep_conversations:
		if family_locked and not _is_entry_family_boundary_safe(conv, true):
			continue
		if _get_str(conv, "conv_id", "") == target:
			return conv.duplicate(true)
	return {}


func get_epilogue_chapters(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	for ep: Dictionary in _epilogue_chapters:
		if family_locked and not _is_entry_family_boundary_safe(ep, true):
			continue
		result.append(ep.duplicate(true))
	return result


func get_epilogue_chapter(ending_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = ending_id.strip_edges()
	if target.is_empty():
		return {}
	for ep: Dictionary in _epilogue_chapters:
		if family_locked and not _is_entry_family_boundary_safe(ep, true):
			continue
		if _get_str(ep, "ending_id", "") == target:
			return ep.duplicate(true)
	return {}


func get_epilogue_for_route(route_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var norm_route: String = _normalize_route_id(route_id)
	if norm_route.is_empty():
		return {}
	if family_locked and norm_route == "self":
		var protected: Dictionary = get_epilogue_chapter("ending_07_boundary_protected_dawn", true)
		if not protected.is_empty():
			return protected
	for ep: Dictionary in _epilogue_chapters:
		if family_locked and not _is_entry_family_boundary_safe(ep, true):
			continue
		var ep_route: String = _normalize_route_id(_get_str(ep, "route_id", ""))
		if ep_route == norm_route:
			return ep.duplicate(true)
	return {}


func get_linger_thoughts(scene_id: String, family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var key: String = scene_id.strip_edges()
	var result: Array[Dictionary] = []
	if key.is_empty():
		return result
	var resolved: String = key
	if not _linger_by_scene.has(resolved) and _linger_scene_aliases.has(key):
		resolved = str(_linger_scene_aliases[key])
	if not _linger_by_scene.has(resolved):
		var canonical: String = _resolve_scene_id(key)
		if _linger_by_scene.has(canonical):
			resolved = canonical
	if not _linger_by_scene.has(resolved):
		return result
	var bucket_var: Variant = _linger_by_scene[resolved]
	if not (bucket_var is Array):
		return result
	var bucket: Array = bucket_var
	for item_var: Variant in bucket:
		if not (item_var is Dictionary):
			continue
		var thought: Dictionary = item_var
		if family_locked and not _is_entry_family_boundary_safe(thought, true):
			continue
		result.append(thought.duplicate(true))
	return result


func get_companion_albums(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	for album: Dictionary in _companion_albums:
		if family_locked and not _is_entry_family_boundary_safe(album, true):
			continue
		result.append(_filter_album_copy(album, family_locked))
	return result


func get_companion_album(companion_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = companion_id.strip_edges().to_lower()
	if target.is_empty():
		return {}
	for album: Dictionary in _companion_albums:
		if family_locked and not _is_entry_family_boundary_safe(album, true):
			continue
		var cid: String = _get_str(album, "companion_id", "").strip_edges().to_lower()
		if cid == target or cid == ("companion_" + target) or ("companion_" + cid) == target:
			return _filter_album_copy(album, family_locked)
	return {}


func get_street_encounters(scene_id: String = "", family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var target_scene: String = scene_id.strip_edges()
	var canonical_scene: String = _resolve_scene_id(target_scene)
	for enc: Dictionary in _street_encounters:
		if family_locked and not _is_entry_family_boundary_safe(enc, true):
			continue
		if not target_scene.is_empty():
			var e_scene: String = _get_str(enc, "scene_id", "")
			if e_scene != target_scene and e_scene != canonical_scene:
				continue
		result.append(enc.duplicate(true))
	return result


func get_street_encounter(encounter_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = encounter_id.strip_edges()
	if target.is_empty():
		return {}
	for enc: Dictionary in _street_encounters:
		if family_locked and not _is_entry_family_boundary_safe(enc, true):
			continue
		if _get_str(enc, "encounter_id", "") == target:
			return enc.duplicate(true)
	return {}


func get_diary_reflections(act_scope: String = "", family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var target_act: String = act_scope.strip_edges().to_lower()
	var count: int = _diary_reflections.size()
	for i: int in range(count):
		if family_locked and i < _diary_reflection_safe.size() and not _diary_reflection_safe[i]:
			continue
		var entry: Dictionary = _diary_reflections[i]
		if not target_act.is_empty():
			var unlock_act: String = _get_str(entry, "unlock_act", "").strip_edges().to_lower()
			if unlock_act != target_act:
				continue
		result.append(entry.duplicate(true))
	return result


func get_interludes(route_id: String = "", family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var norm_route: String = _normalize_route_id(route_id)
	for interlude: Dictionary in _interludes:
		if family_locked and not _is_entry_family_boundary_safe(interlude, true):
			continue
		if not norm_route.is_empty():
			var i_route: String = _normalize_route_id(_get_str(interlude, "route_id", ""))
			if i_route != norm_route:
				continue
		result.append(interlude.duplicate(true))
	return result


func get_interlude(interlude_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var target: String = interlude_id.strip_edges()
	if target.is_empty():
		return {}
	for interlude: Dictionary in _interludes:
		if family_locked and not _is_entry_family_boundary_safe(interlude, true):
			continue
		if _get_str(interlude, "interlude_id", "") == target:
			return interlude.duplicate(true)
	return {}


func get_keepsake_stories(family_locked: bool = false) -> Array[Dictionary]:
	_ensure_loaded()
	var result: Array[Dictionary] = []
	var count: int = _keepsake_stories.size()
	for i: int in range(count):
		if family_locked and i < _keepsake_story_safe.size() and not _keepsake_story_safe[i]:
			continue
		var story: Dictionary = _keepsake_stories[i]
		result.append(story.duplicate(true))
	return result


func get_keepsake_story(model_id: String, family_locked: bool = false) -> Dictionary:
	_ensure_loaded()
	var norm_model: String = _normalize_model_id(model_id)
	if norm_model.is_empty() or not _keepsake_story_by_model.has(norm_model):
		return {}
	var idx: int = int(_keepsake_story_by_model[norm_model])
	if idx < 0 or idx >= _keepsake_stories.size():
		return {}
	if family_locked and idx < _keepsake_story_safe.size() and not _keepsake_story_safe[idx]:
		return {}
	return _keepsake_stories[idx].duplicate(true)


func get_atmosphere_preset(scene_id: String) -> Dictionary:
	_ensure_loaded()
	var key: String = scene_id.strip_edges()
	if key.is_empty():
		return {}
	if _atmosphere_presets.has(key):
		var direct: Variant = _atmosphere_presets[key]
		if direct is Dictionary:
			var direct_dict: Dictionary = direct
			return direct_dict.duplicate(true)
	if _atmosphere_aliases.has(key):
		var canonical: String = str(_atmosphere_aliases[key])
		if _atmosphere_presets.has(canonical):
			var aliased: Variant = _atmosphere_presets[canonical]
			if aliased is Dictionary:
				var aliased_dict: Dictionary = aliased
				return aliased_dict.duplicate(true)
	var resolved_scene: String = _resolve_scene_id(key)
	if _atmosphere_presets.has(resolved_scene):
		var found: Variant = _atmosphere_presets[resolved_scene]
		if found is Dictionary:
			var found_dict: Dictionary = found
			return found_dict.duplicate(true)
	return {}


func get_all_atmosphere_scene_ids() -> PackedStringArray:
	_ensure_loaded()
	var ids: PackedStringArray = PackedStringArray()
	for raw_key: Variant in _atmosphere_presets.keys():
		ids.append(str(raw_key))
	ids.sort()
	return ids


func get_parse_errors() -> PackedStringArray:
	_ensure_loaded()
	return _parse_errors.duplicate()


func get_inventory_summary() -> Dictionary:
	_ensure_loaded()

	var route_ids: PackedStringArray = get_all_expanded_route_ids()
	var scene_ids: PackedStringArray = get_all_free_roam_scene_ids()
	var atmosphere_scene_ids: PackedStringArray = get_all_atmosphere_scene_ids()

	var total_route_beats: int = 0
	for rid: String in route_ids:
		var r_var: Variant = _expanded_routes.get(rid, {})
		if r_var is Dictionary:
			var r_dict: Dictionary = r_var
			total_route_beats += _count_route_beats(r_dict)

	var total_hotspots: int = 0
	for sid: String in scene_ids:
		var s_var: Variant = _free_roam_scenes.get(sid, {})
		if s_var is Dictionary:
			var s_dict: Dictionary = s_var
			var hs_var: Variant = s_dict.get("hotspots", [])
			if hs_var is Array:
				var hs_arr: Array = hs_var
				total_hotspots += hs_arr.size()

	var safe_threads: int = 0
	for is_safe: bool in _wechat_thread_safe:
		if is_safe:
			safe_threads += 1

	var safe_extra_threads: int = 0
	for is_extra_safe: bool in _extra_wechat_thread_safe:
		if is_extra_safe:
			safe_extra_threads += 1

	var safe_moments: int = 0
	for is_moment_safe: bool in _wechat_moment_safe:
		if is_moment_safe:
			safe_moments += 1

	var extra_ids: PackedStringArray = PackedStringArray()
	for raw_ek: Variant in _explore_extras.keys():
		extra_ids.append(str(raw_ek))
	extra_ids.sort()

	var total_radio_segments: int = 0
	for ch: Dictionary in _radio_channels:
		var seg_var: Variant = ch.get("segments", [])
		if seg_var is Array:
			var seg_arr: Array = seg_var
			total_radio_segments += seg_arr.size()

	var total_callbacks: int = 0
	var callback_route_ids: PackedStringArray = PackedStringArray()
	for raw_rk: Variant in _callbacks_by_route.keys():
		var rk: String = str(raw_rk)
		callback_route_ids.append(rk)
		var cb_var: Variant = _callbacks_by_route[rk]
		if cb_var is Array:
			var cb_arr: Array = cb_var
			total_callbacks += cb_arr.size()
	callback_route_ids.sort()

	var total_vignette_beats: int = 0
	for v: Dictionary in _vignettes:
		var vb_var: Variant = v.get("beats", [])
		if vb_var is Array:
			var vb_arr: Array = vb_var
			total_vignette_beats += vb_arr.size()

	var total_rituals: int = 0
	for raw_rsk: Variant in _rituals_by_scene.keys():
		var rv: Variant = _rituals_by_scene[raw_rsk]
		if rv is Array:
			var r_arr: Array = rv
			total_rituals += r_arr.size()

	var total_micro_actions: int = 0
	for pack: Dictionary in _micro_action_packs:
		var micro_var: Variant = pack.get("micro_actions", [])
		if micro_var is Array:
			total_micro_actions += (micro_var as Array).size()

	var total_linger_thoughts: int = 0
	for raw_lsk: Variant in _linger_by_scene.keys():
		var lv: Variant = _linger_by_scene[raw_lsk]
		if lv is Array:
			var l_arr: Array = lv
			total_linger_thoughts += l_arr.size()

	var total_files: int = 0
	for cat_var: Variant in _file_counts.keys():
		total_files += int(_file_counts[cat_var])

	return {
		"base_dir": _base_dir,
		"loaded": _loaded,
		"routes_count": _expanded_routes.size(),
		"route_ids": route_ids,
		"route_beats_total": total_route_beats,
		"explore_scenes_count": _free_roam_scenes.size(),
		"scene_ids": scene_ids,
		"explore_extras_count": _explore_extras.size(),
		"explore_extra_ids": extra_ids,
		"total_hotspots": total_hotspots,
		"phone_packs_count": _phone_packs.size(),
		"wechat_threads_total": _wechat_threads.size(),
		"wechat_threads_boundary_safe": safe_threads,
		"extra_wechat_threads_total": _extra_wechat_threads.size(),
		"extra_wechat_threads_boundary_safe": safe_extra_threads,
		"wechat_moments_total": _wechat_moments.size(),
		"wechat_moments_boundary_safe": safe_moments,
		"radio_channels_count": _radio_channels.size(),
		"radio_segments_total": total_radio_segments,
		"special_broadcasts_total": _special_broadcasts.size(),
		"callback_packs_count": _callback_pack_count,
		"callback_route_ids": callback_route_ids,
		"callbacks_total": total_callbacks,
		"vignettes_count": _vignettes.size(),
		"vignette_beats_total": total_vignette_beats,
		"ritual_scenes_count": _rituals_by_scene.size(),
		"rituals_total": total_rituals,
		"micro_action_packs_count": _micro_action_packs.size(),
		"micro_actions_total": total_micro_actions,
		"deep_conversations_count": _deep_conversations.size(),
		"epilogue_chapters_count": _epilogue_chapters.size(),
		"linger_scenes_count": _linger_by_scene.size(),
		"linger_thoughts_total": total_linger_thoughts,
		"companion_albums_count": _companion_albums.size(),
		"street_encounters_count": _street_encounters.size(),
		"diary_reflections_total": _diary_reflections.size(),
		"interludes_count": _interludes.size(),
		"keepsake_stories_total": _keepsake_stories.size(),
		"atmosphere_presets_count": _atmosphere_presets.size(),
		"atmosphere_scene_ids": atmosphere_scene_ids,
		"total_files_loaded": total_files,
		"file_counts": _file_counts.duplicate(true),
		"parse_errors": _parse_errors.duplicate(),
	}


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_load_routes()
	_load_explore_scenes()
	_load_phone_packs()
	_load_radio_channels()
	_load_callbacks()
	_load_vignettes()
	_load_interactions()
	_load_dialogues()
	_load_epilogue()
	_load_linger()
	_load_album()
	_load_encounters()
	_load_diary()
	_load_interludes()
	_load_keepsakes()
	_load_atmosphere()


func _reset_file_counts() -> void:
	_file_counts = {
		DIR_ROUTES: 0,
		DIR_EXPLORE: 0,
		DIR_PHONE: 0,
		DIR_RADIO: 0,
		DIR_CALLBACKS: 0,
		DIR_VIGNETTES: 0,
		DIR_INTERACTIONS: 0,
		DIR_DIALOGUES: 0,
		DIR_EPILOGUE: 0,
		DIR_LINGER: 0,
		DIR_ALBUM: 0,
		DIR_ENCOUNTERS: 0,
		DIR_DIARY: 0,
		DIR_INTERLUDES: 0,
		DIR_KEEPSAKES: 0,
		DIR_ATMOSPHERE: 0,
	}


func _load_routes() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_ROUTES))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		var stem: String = path.get_file().get_basename()
		var route_id: String = _get_str(doc, "route_id", _get_str(doc, "route", stem))
		var norm_id: String = _normalize_route_id(route_id)
		if norm_id.is_empty():
			norm_id = stem
		_expanded_routes[norm_id] = doc
		_file_counts[DIR_ROUTES] = int(_file_counts[DIR_ROUTES]) + 1


func _load_explore_scenes() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_EXPLORE))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		var stem: String = path.get_file().get_basename()
		_file_counts[DIR_EXPLORE] = int(_file_counts[DIR_EXPLORE]) + 1
		var is_scene_doc: bool = _get_str(doc, "schema", "") == "pkson.v10.free_roam_scene.v1"
		if is_scene_doc:
			var scene_id: String = _get_str(doc, "scene_id", stem).strip_edges()
			if scene_id.is_empty():
				scene_id = stem
			_free_roam_scenes[scene_id] = doc
			_free_roam_aliases[stem] = scene_id
			var short_prefix: String = _extract_scene_prefix(scene_id)
			if not short_prefix.is_empty() and not _free_roam_aliases.has(short_prefix):
				_free_roam_aliases[short_prefix] = scene_id
		else:
			var extra_key: String = _get_str(doc, "bank_id", _get_str(doc, "pack_id", stem)).strip_edges()
			if extra_key.is_empty():
				extra_key = stem
			_explore_extras[extra_key] = doc
			if stem != extra_key:
				_explore_extra_aliases[stem] = extra_key
	for key: String in _free_roam_scenes:
		var guide: Dictionary = _explore_extras.get(_extract_scene_prefix(key) + "_guided_whispers", {})
		if _get_str(guide, "scene_id", "") == key:
			_free_roam_scenes[key]["guided_whispers"] = guide.get("whispers", [])


func _load_phone_packs() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_PHONE))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		var stem: String = path.get_file().get_basename()
		var is_extra_thread_file: bool = stem.begins_with("extra_thread_")
		_phone_packs.append(doc)
		_file_counts[DIR_PHONE] = int(_file_counts[DIR_PHONE]) + 1
		var pack_default_safe: bool = _is_entry_family_boundary_safe(doc, true)
		var threads_var: Variant = doc.get("threads", null)
		if threads_var is Array:
			var threads_arr: Array = threads_var
			for item_var: Variant in threads_arr:
				if not (item_var is Dictionary):
					continue
				var thread_dict: Dictionary = item_var
				var is_safe: bool = _is_entry_family_boundary_safe(thread_dict, pack_default_safe)
				_wechat_threads.append(thread_dict)
				_wechat_thread_safe.append(is_safe)
				if is_extra_thread_file:
					_extra_wechat_threads.append(thread_dict)
					_extra_wechat_thread_safe.append(is_safe)
		elif doc.has("thread_id") and doc.has("turns"):
			_wechat_threads.append(doc)
			_wechat_thread_safe.append(pack_default_safe)
			if is_extra_thread_file:
				_extra_wechat_threads.append(doc)
				_extra_wechat_thread_safe.append(pack_default_safe)
		var posts_var: Variant = doc.get("posts", null)
		if posts_var is Array:
			var posts_arr: Array = posts_var
			for post_var: Variant in posts_arr:
				if not (post_var is Dictionary):
					continue
				var post_dict: Dictionary = post_var
				var post_safe: bool = _is_entry_family_boundary_safe(post_dict, pack_default_safe)
				_wechat_moments.append(post_dict)
				_wechat_moment_safe.append(post_safe)


func _load_radio_channels() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_RADIO))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		var stem: String = path.get_file().get_basename()
		var schema_str: String = _get_str(doc, "schema", "").to_lower()
		_file_counts[DIR_RADIO] = int(_file_counts[DIR_RADIO]) + 1
		var is_special: bool = (
			stem.begins_with("special_broadcast_")
			or schema_str.contains("special_broadcast")
			or ((doc.has("broadcast_id") or doc.has("program_id")) and not doc.has("channel_id"))
		)
		if is_special:
			var doc_safe: bool = _is_entry_family_boundary_safe(doc, true)
			var list_var: Variant = doc.get("broadcasts", doc.get("programs", null))
			if list_var is Array:
				var list_arr: Array = list_var
				for item_var: Variant in list_arr:
					if item_var is Dictionary:
						var item_dict: Dictionary = item_var
						_special_broadcasts.append(item_dict)
						_special_broadcast_safe.append(_is_entry_family_boundary_safe(item_dict, doc_safe))
			else:
				_special_broadcasts.append(doc)
				_special_broadcast_safe.append(doc_safe)
		else:
			_radio_channels.append(doc)
	_radio_channels.sort_custom(_compare_radio_channels)


func _load_callbacks() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_CALLBACKS))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_callback_pack_count += 1
		_file_counts[DIR_CALLBACKS] = int(_file_counts[DIR_CALLBACKS]) + 1
		var stem: String = path.get_file().get_basename()
		var raw_route: String = _get_str(doc, "route_id", stem)
		var norm_route: String = _normalize_route_id(raw_route)
		if norm_route.is_empty():
			norm_route = stem
		if not _callbacks_by_route.has(norm_route):
			_callbacks_by_route[norm_route] = []
		var bucket_var: Variant = _callbacks_by_route[norm_route]
		if not (bucket_var is Array):
			continue
		var bucket: Array = bucket_var
		var cbs_var: Variant = doc.get("callbacks", [])
		if not (cbs_var is Array):
			continue
		var cbs_arr: Array = cbs_var
		for cb_var: Variant in cbs_arr:
			if cb_var is Dictionary:
				bucket.append(cb_var)


func _load_vignettes() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_VIGNETTES))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_vignettes.append(doc)
		_file_counts[DIR_VIGNETTES] = int(_file_counts[DIR_VIGNETTES]) + 1
	_vignettes.sort_custom(_compare_vignettes)


func _load_interactions() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_INTERACTIONS))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_INTERACTIONS] = int(_file_counts[DIR_INTERACTIONS]) + 1
		var stem: String = path.get_file().get_basename()
		var pack_safe: bool = _is_entry_family_boundary_safe(doc, true)
		var micro_var: Variant = doc.get("micro_actions", null)
		if micro_var is Array:
			_micro_action_packs.append(doc)
			_micro_action_pack_safe.append(pack_safe)
		var scene_id: String = _get_str(doc, "scene_id", stem).strip_edges()
		if scene_id.is_empty():
			scene_id = stem
		if not _rituals_by_scene.has(scene_id):
			_rituals_by_scene[scene_id] = []
		_ritual_scene_aliases[stem] = scene_id
		var short_prefix: String = _extract_scene_prefix(scene_id)
		if not short_prefix.is_empty() and not _ritual_scene_aliases.has(short_prefix):
			_ritual_scene_aliases[short_prefix] = scene_id
		var bucket_var: Variant = _rituals_by_scene[scene_id]
		if not (bucket_var is Array):
			continue
		var bucket: Array = bucket_var
		var rituals_var: Variant = doc.get("rituals", [])
		if rituals_var is Array:
			var rituals_arr: Array = rituals_var
			for item_var: Variant in rituals_arr:
				if item_var is Dictionary:
					bucket.append(item_var)


func _load_dialogues() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_DIALOGUES))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_deep_conversations.append(doc)
		_file_counts[DIR_DIALOGUES] = int(_file_counts[DIR_DIALOGUES]) + 1
	_deep_conversations.sort_custom(_compare_deep_conversations)


func _load_epilogue() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_EPILOGUE))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_EPILOGUE] = int(_file_counts[DIR_EPILOGUE]) + 1
		if _get_str(doc, "schema", "") == "pkson.v10.epilogue_chapter.v1":
			_epilogue_chapters.append(doc)
	_epilogue_chapters.sort_custom(_compare_epilogue_chapters)


func _load_linger() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_LINGER))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_LINGER] = int(_file_counts[DIR_LINGER]) + 1
		var stem: String = path.get_file().get_basename()
		var scene_id: String = _get_str(doc, "scene_id", stem).strip_edges()
		if scene_id.is_empty():
			scene_id = stem
		if not _linger_by_scene.has(scene_id):
			_linger_by_scene[scene_id] = []
		_linger_scene_aliases[stem] = scene_id
		var short_prefix: String = _extract_scene_prefix(scene_id)
		if not short_prefix.is_empty() and not _linger_scene_aliases.has(short_prefix):
			_linger_scene_aliases[short_prefix] = scene_id
		var bucket_var: Variant = _linger_by_scene[scene_id]
		if not (bucket_var is Array):
			continue
		var bucket: Array = bucket_var
		var thoughts_var: Variant = doc.get("thoughts", [])
		if thoughts_var is Array:
			var thoughts_arr: Array = thoughts_var
			for item_var: Variant in thoughts_arr:
				if item_var is Dictionary:
					bucket.append(item_var)


func _load_album() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_ALBUM))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_companion_albums.append(doc)
		_file_counts[DIR_ALBUM] = int(_file_counts[DIR_ALBUM]) + 1
	_companion_albums.sort_custom(_compare_companion_albums)


func _load_encounters() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_ENCOUNTERS))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_street_encounters.append(doc)
		_file_counts[DIR_ENCOUNTERS] = int(_file_counts[DIR_ENCOUNTERS]) + 1
	_street_encounters.sort_custom(_compare_street_encounters)


func _load_diary() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_DIARY))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_DIARY] = int(_file_counts[DIR_DIARY]) + 1
		var pack_safe: bool = _is_entry_family_boundary_safe(doc, true)
		var entries_var: Variant = doc.get("entries", [])
		if entries_var is Array:
			var entries_arr: Array = entries_var
			for item_var: Variant in entries_arr:
				if not (item_var is Dictionary):
					continue
				var entry_dict: Dictionary = item_var
				_diary_reflections.append(entry_dict)
				_diary_reflection_safe.append(_is_entry_family_boundary_safe(entry_dict, pack_safe))


func _load_interludes() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_INTERLUDES))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_interludes.append(doc)
		_file_counts[DIR_INTERLUDES] = int(_file_counts[DIR_INTERLUDES]) + 1
	_interludes.sort_custom(_compare_interludes)


func _load_keepsakes() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_KEEPSAKES))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_KEEPSAKES] = int(_file_counts[DIR_KEEPSAKES]) + 1
		var pack_safe: bool = _is_entry_family_boundary_safe(doc, true)
		var items_var: Variant = doc.get("stories", doc.get("entries", []))
		if not (items_var is Array):
			continue
		var items_arr: Array = items_var
		for item_var: Variant in items_arr:
			if not (item_var is Dictionary):
				continue
			var story_dict: Dictionary = item_var
			var idx: int = _keepsake_stories.size()
			_keepsake_stories.append(story_dict)
			_keepsake_story_safe.append(_is_entry_family_boundary_safe(story_dict, pack_safe))
			var model_raw: String = _get_str(
				story_dict,
				"model_id",
				_get_str(story_dict, "glb_model_id", _get_str(story_dict, "glb_path", ""))
			)
			var norm_model: String = _normalize_model_id(model_raw)
			if not norm_model.is_empty() and not _keepsake_story_by_model.has(norm_model):
				_keepsake_story_by_model[norm_model] = idx


func _load_atmosphere() -> void:
	var paths: PackedStringArray = _list_json_files(_base_dir.path_join(DIR_ATMOSPHERE))
	for path: String in paths:
		var doc: Dictionary = _read_json_dict(path)
		if doc.is_empty():
			continue
		_file_counts[DIR_ATMOSPHERE] = int(_file_counts[DIR_ATMOSPHERE]) + 1
		var stem: String = path.get_file().get_basename()
		var scene_id: String = _get_str(doc, "scene_id", stem).strip_edges()
		if scene_id.is_empty():
			scene_id = stem
		_atmosphere_presets[scene_id] = doc
		_atmosphere_aliases[stem] = scene_id
		var short_prefix: String = _extract_scene_prefix(scene_id)
		if not short_prefix.is_empty() and not _atmosphere_aliases.has(short_prefix):
			_atmosphere_aliases[short_prefix] = scene_id


func _list_json_files(dir_path: String) -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir_path):
		return files
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return files
	var err: Error = dir.list_dir_begin()
	if err != OK:
		return files
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		if dir.current_is_dir():
			continue
		if entry.ends_with(".json"):
			files.append(dir_path.path_join(entry))
	dir.list_dir_end()
	files.sort()
	return files


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		_parse_errors.append("Empty JSON file: %s" % path)
		return {}
	var parser: JSON = JSON.new()
	var err: Error = parser.parse(text)
	if err != OK:
		_parse_errors.append("Parse error in %s (line %d): %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	var data: Variant = parser.data
	if data is Dictionary:
		var dict: Dictionary = data
		return dict
	_parse_errors.append("Top-level JSON is not a Dictionary: %s" % path)
	return {}


func _filter_album_copy(album: Dictionary, family_locked: bool) -> Dictionary:
	var copy: Dictionary = album.duplicate(true)
	if not family_locked:
		return copy
	var entries_var: Variant = copy.get("entries", null)
	if entries_var is Array:
		var entries_arr: Array = entries_var
		var filtered: Array = []
		for item_var: Variant in entries_arr:
			if item_var is Dictionary:
				var entry_dict: Dictionary = item_var
				if _is_entry_family_boundary_safe(entry_dict, true):
					filtered.append(entry_dict)
		copy["entries"] = filtered
	return copy


func _is_entry_family_boundary_safe(entry: Dictionary, default_safe: bool) -> bool:
	if entry.has("family_boundary_safe"):
		var fbs_val: Variant = entry["family_boundary_safe"]
		if fbs_val is bool:
			var fbs_bool: bool = fbs_val
			if not fbs_bool:
				return false
	if entry.has("boundary_safe"):
		var bs_val: Variant = entry["boundary_safe"]
		if bs_val is bool:
			var bs_bool: bool = bs_val
			if not bs_bool:
				return false
	if entry.has("unlock_condition"):
		var uc_val: Variant = entry["unlock_condition"]
		if uc_val is String:
			var uc_str: String = uc_val
			var compact: String = uc_str.replace(" ", "").to_lower()
			if compact.contains("family_boundary_locked==false"):
				return false
		elif uc_val is Dictionary:
			var uc_dict: Dictionary = uc_val
			if uc_dict.has("family_boundary_safe"):
				var uc_fbs: Variant = uc_dict["family_boundary_safe"]
				if uc_fbs is bool and not bool(uc_fbs):
					return false
	if entry.has("family_boundary_safe") or entry.has("boundary_safe"):
		return true
	return default_safe


func _count_route_beats(route_doc: Dictionary) -> int:
	var count: int = 0
	var direct_beats: Variant = route_doc.get("beats", null)
	if direct_beats is Array:
		var direct_arr: Array = direct_beats
		count += direct_arr.size()
	for container_key: String in ["chapters", "scenes"]:
		var container_var: Variant = route_doc.get(container_key, null)
		if container_var is Array:
			var container_arr: Array = container_var
			for item_var: Variant in container_arr:
				if item_var is Dictionary:
					var item_dict: Dictionary = item_var
					var sub_beats: Variant = item_dict.get("beats", null)
					if sub_beats is Array:
						var sub_arr: Array = sub_beats
						count += sub_arr.size()
	return count


func _resolve_scene_id(raw_scene_id: String) -> String:
	var key: String = raw_scene_id.strip_edges()
	if key.is_empty():
		return ""
	if _free_roam_scenes.has(key):
		return key
	if _free_roam_aliases.has(key):
		return str(_free_roam_aliases[key])
	return key


func _normalize_route_id(raw_id: String) -> String:
	var s: String = raw_id.strip_edges().to_lower()
	if s.begins_with("callbacks_"):
		s = s.substr("callbacks_".length())
	if s.begins_with("route_"):
		s = s.substr("route_".length())
	if s.ends_with("_expanded"):
		s = s.substr(0, s.length() - "_expanded".length())
	return s


func _normalize_prop_id(raw_prop_id: String) -> String:
	var s: String = raw_prop_id.strip_edges().to_lower()
	if s.begins_with("prop_"):
		s = s.substr("prop_".length())
	return s


func _normalize_model_id(raw_model_id: String) -> String:
	var s: String = raw_model_id.strip_edges()
	if s.is_empty():
		return ""
	if s.contains("/"):
		s = s.get_file()
	s = s.to_lower()
	if s.ends_with(".glb"):
		s = s.substr(0, s.length() - ".glb".length())
	return s


func _extract_scene_prefix(scene_id: String) -> String:
	var parts: PackedStringArray = scene_id.split("_")
	if parts.size() >= 2 and parts[0] == "scene":
		return "%s_%s" % [parts[0], parts[1]]
	return ""


func _get_str(dict: Dictionary, key: String, fallback: String = "") -> String:
	if not dict.has(key):
		return fallback
	var val: Variant = dict[key]
	if val == null:
		return fallback
	return str(val)


func _compare_radio_channels(a: Dictionary, b: Dictionary) -> bool:
	var freq_a: float = float(a.get("frequency_mhz", 999.0))
	var freq_b: float = float(b.get("frequency_mhz", 999.0))
	if not is_equal_approx(freq_a, freq_b):
		return freq_a < freq_b
	return _get_str(a, "channel_id", "") < _get_str(b, "channel_id", "")


func _compare_vignettes(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "vignette_id", "") < _get_str(b, "vignette_id", "")


func _compare_deep_conversations(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "conv_id", "") < _get_str(b, "conv_id", "")


func _compare_epilogue_chapters(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "ending_id", "") < _get_str(b, "ending_id", "")


func _compare_companion_albums(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "companion_id", "") < _get_str(b, "companion_id", "")


func _compare_street_encounters(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "encounter_id", "") < _get_str(b, "encounter_id", "")


func _compare_interludes(a: Dictionary, b: Dictionary) -> bool:
	return _get_str(a, "interlude_id", "") < _get_str(b, "interlude_id", "")
