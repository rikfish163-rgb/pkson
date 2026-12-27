class_name V10MainlineDirector
extends Node

## Mandatory v10 mainline chapter director for 《给明天留一份》.
##
## Turns v10 narrative data across routes, vignettes, deep conversations, street
## encounters, interludes, phone threads, moments, radio programs, domestic rituals,
## micro-actions, scene explorations, diaries, companion albums, keepsakes, callbacks
## and epilogue chapters into ordered six-gate mainline programs. It also builds the
## post-finale keepsake easter egg and records every choice/flag through StoryRuntime.

signal gate_started(gate_id: StringName, chapter_count: int)
signal chapter_started(chapter_data: Dictionary)
signal chapter_finished(chapter_id: String)
signal gate_finished(gate_id: StringName)
signal easter_egg_finished(action_id: StringName, payload: Dictionary)
signal program_updated(summary: Dictionary)

const GATE_ORDER: Array[StringName] = [
	&"prologue_extension",
	&"act1_deep_evening",
	&"act2_blackout_encounter",
	&"act3_dusk_care",
	&"act4_morning_gesture",
	&"epilogue_afterglow",
]

const GATE_INFO: Dictionary = {
	"prologue_extension": {
		"title": "序章延伸 · 雨夜留灯",
		"lead": "雨夜先安顿好自己，别急着解释。",
		"stage": "scene_01_rain_commute_store",
	},
	"act1_deep_evening": {
		"title": "第一幕延伸 · 先吃口热的",
		"lead": "把日子从手机里拿回来一点，先照顾眼前这一口热气。",
		"stage": "scene_02_apt_night_desk",
	},
	"act2_blackout_encounter": {
		"title": "第二幕延伸 · 停电二十分钟",
		"lead": "灯暗下来以后，才听得见别人笨拙的照应。",
		"stage": "scene_03_hallway_outage_awning",
	},
	"act3_dusk_care": {
		"title": "第三幕延伸 · 被惦记的黄昏",
		"lead": "被人惦记的时候，也可以先不急着还清。",
		"stage": "scene_04_dusk_doorway_kitchen",
	},
	"act4_morning_gesture": {
		"title": "第四幕延伸 · 把暖意递出去",
		"lead": "把收到的暖意，换成一件不催人的小事。",
		"stage": "scene_05_morning_open_window",
	},
	"epilogue_afterglow": {
		"title": "尾声 · 留给明天的一份",
		"lead": "天亮了，把留给明天的一份放在手边。",
		"stage": "scene_05_morning_open_window",
	},
}

const CANONICAL_SCENES: Array[String] = [
	"scene_00_title_warm_window",
	"scene_01_rain_commute_store",
	"scene_02_apt_night_desk",
	"scene_03_hallway_outage_awning",
	"scene_04_dusk_doorway_kitchen",
	"scene_05_morning_open_window",
	"scene_06_rainy_balcony_pothos",
	"scene_07_alley_parcel_bench",
	"scene_08_midnight_kitchen_corner",
	"scene_09_keepsake_desk_workbench",
]

const SCENE_GATE_MAP: Dictionary = {
	"scene_00_title_warm_window": "prologue_extension",
	"scene_01_rain_commute_store": "prologue_extension",
	"scene_02_apt_night_desk": "act1_deep_evening",
	"scene_08_midnight_kitchen_corner": "act1_deep_evening",
	"scene_03_hallway_outage_awning": "act2_blackout_encounter",
	"scene_07_alley_parcel_bench": "act2_blackout_encounter",
	"scene_04_dusk_doorway_kitchen": "act3_dusk_care",
	"scene_06_rainy_balcony_pothos": "act3_dusk_care",
	"scene_05_morning_open_window": "act4_morning_gesture",
	"scene_09_keepsake_desk_workbench": "epilogue_afterglow",
}

const VIGNETTE_GATE_MAP: Dictionary = {
	"vignette_01_late_bus_stranger": "prologue_extension",
	"vignette_02_convenience_night_shift": "prologue_extension",
	"vignette_03_balcony_stray_cat": "act2_blackout_encounter",
	"vignette_04_parcel_locker_rain": "act1_deep_evening",
	"vignette_05_midnight_kettle_self": "act3_dusk_care",
	"vignette_06_monday_morning_postcards": "epilogue_afterglow",
}

const DIALOGUE_GATE_MAP: Dictionary = {
	"deep_conv_01_chen_stairwell_tea": "act2_blackout_encounter",
	"deep_conv_02_azhen_midnight_stall": "act2_blackout_encounter",
	"deep_conv_03_gu_late_bus_rain": "prologue_extension",
	"deep_conv_03_gu_walk_home_rain": "act3_dusk_care",
	"deep_conv_04_qiao_zhou_peng_courtyard": "act4_morning_gesture",
}

const ENCOUNTER_GATE_MAP: Dictionary = {
	"encounter_01_elevator_pause": "act2_blackout_encounter",
	"encounter_02_breakfast_soy_milk": "act4_morning_gesture",
	"encounter_03_laundry_rain_rescue": "act3_dusk_care",
	"encounter_04_pharmacy_warm_water": "prologue_extension",
	"encounter_05_night_delivery_nod": "act4_morning_gesture",
	"encounter_06_cantonese_tea_radio": "act3_dusk_care",
}

const RADIO_GATE_MAP: Dictionary = {
	"channel_01_late_night_stories": "prologue_extension",
	"special_broadcast_02_last_bus_letters": "prologue_extension",
	"channel_03_youth_and_commute": "act1_deep_evening",
	"channel_05_rainy_highway_dispatch": "act1_deep_evening",
	"channel_02_cantonese_old_street": "act2_blackout_encounter",
	"special_broadcast_01_cantonese_rain": "act2_blackout_encounter",
	"channel_04_elders_morning_market": "act3_dusk_care",
	"channel_06_cantonese_morning_tea": "act4_morning_gesture",
	"special_broadcast_04_monday_window": "epilogue_afterglow",
}

const COMPANION_BY_ROUTE: Dictionary = {
	"chen": "chen_apo",
	"zhen": "zhen",
	"zhou": "zhou",
	"qiao": "qiao",
	"gu": "gu",
	"self": "self",
}

const FAMILY_UNSAFE_VOICE_KEYS: Array[String] = [
	"home_voice_f",
	"home_voice_m",
	"anchor_home_voice_f",
	"anchor_home_voice_m",
	"mother",
	"father",
	"parents",
]

const FAMILY_FORBIDDEN_TERMS: Array[String] = [
	"父母",
	"妈妈",
	"爸爸",
	"回家",
	"和解",
	"原谅",
	"他们其实",
]

const CLOSED_BOUNDARY_TOKENS: Array[String] = [
	"family",
	"home",
	"parent",
	"mother",
	"father",
]

const DIALOGUE_ACT_ALIASES: Dictionary = {
	"prologue": "prologue_extension",
	"prologue_extension": "prologue_extension",
	"act1": "act1_deep_evening",
	"act1_deep_evening": "act1_deep_evening",
	"act2": "act2_blackout_encounter",
	"act2_blackout_encounter": "act2_blackout_encounter",
	"act3": "act3_dusk_care",
	"act3_dusk_care": "act3_dusk_care",
	"act4": "act4_morning_gesture",
	"act4_morning_gesture": "act4_morning_gesture",
	"epilogue": "epilogue_afterglow",
	"epilogue_afterglow": "epilogue_afterglow",
}

const CATEGORY_LABEL: Dictionary = {
	"route": "主线篇章",
	"interlude": "过场",
	"vignette": "街坊短篇",
	"dialogue": "深谈",
	"encounter": "偶遇",
	"explore": "场景停留",
	"ritual": "手上的事",
	"phone": "微信来信",
	"moment": "朋友圈",
	"radio": "电台声场",
	"callback": "旧事回响",
	"keepsake": "桌上的旧物",
	"album": "人物相册",
	"diary": "手记",
	"epilogue": "结局章节",
	"afterglow": "结尾彩蛋",
}

var _registry: Object = null
var _runtime: Node = null
var _presenter: Control = null
var _presenter_connected: bool = false

var _is_active: bool = false
var _is_afterglow: bool = false
var _active_gate_id: StringName = &""
var _active_chapters: Array[Dictionary] = []
var _chapter_index: int = -1
var _current_chapter: Dictionary = {}
var _afterglow_payload: Dictionary = {}
var _program_route_override: String = ""
var _program_lock_override: Variant = null


func configure(registry_obj: Variant, presenter_node: Variant, runtime_node: Variant) -> void:
	_disconnect_presenter()
	_registry = registry_obj as Object if registry_obj is Object else null
	_presenter = presenter_node as Control if presenter_node is Control else null
	_runtime = runtime_node as Node if runtime_node is Node else null
	_connect_presenter()


func is_active() -> bool:
	return _is_active


func is_afterglow_active() -> bool:
	return _is_active and _is_afterglow


func get_active_gate_id() -> StringName:
	return _active_gate_id


func get_current_chapter() -> Dictionary:
	return _current_chapter.duplicate(true)


func get_current_chapter_id() -> String:
	return String(_current_chapter.get("chapter_id", ""))


func get_chapter_index() -> int:
	return _chapter_index


func get_chapter_count() -> int:
	return _active_chapters.size()


func get_current_route() -> String:
	return _read_route_id()


## Starts a mandatory six-gate mainline program. Returns false when the gate has
## no remaining new chapters (for example after resuming a nearly finished gate).
func start_gate(gate_id: StringName, reduced_motion: bool = false) -> bool:
	if _presenter == null or not is_instance_valid(_presenter) or _registry == null:
		return false
	var gate_key: String = _normalize_gate_key(String(gate_id))
	if gate_key.is_empty():
		return false
	var chapters: Array[Dictionary] = build_gate_program(gate_key)
	if chapters.is_empty():
		return false
	var remaining: Array[Dictionary] = []
	for chapter: Dictionary in chapters:
		var chapter_id: String = String(chapter.get("chapter_id", ""))
		if not chapter_id.is_empty() and _runtime != null and _runtime.has_method("has_v10_chapter_completed"):
			if bool(_runtime.call("has_v10_chapter_completed", chapter_id)):
				continue
		remaining.append(chapter)
	if remaining.is_empty():
		return false

	_is_afterglow = false
	_active_gate_id = StringName(gate_key)
	_active_chapters = remaining
	_chapter_index = -1
	_current_chapter = {}
	_afterglow_payload = {}
	_is_active = true
	_connect_presenter()
	gate_started.emit(_active_gate_id, _active_chapters.size())
	return _advance_to_next_chapter(reduced_motion)


## Starts the post-finale keepsake easter egg tied to the player's resolved route.
func start_afterglow(reduced_motion: bool = false) -> bool:
	if _presenter == null or not is_instance_valid(_presenter) or _registry == null:
		return false
	if _is_active:
		return false
	var chapter: Dictionary = build_afterglow_chapter()
	if chapter.is_empty():
		return false
	_is_afterglow = true
	_active_gate_id = &"afterglow"
	_active_chapters = [chapter]
	_chapter_index = 0
	_current_chapter = chapter
	_afterglow_payload = {}
	_is_active = true
	_afterglow_payload["route_id"] = _read_route_id()
	_afterglow_payload["postcard"] = _build_afterglow_payload()
	_connect_presenter()
	gate_started.emit(_active_gate_id, 1)
	return _present_chapter(chapter, reduced_motion)


func cancel(reduced_motion: bool = true) -> void:
	if not _is_active:
		return
	_is_active = false
	_is_afterglow = false
	_active_gate_id = &""
	_active_chapters.clear()
	_chapter_index = -1
	_current_chapter = {}
	_afterglow_payload = {}
	if _presenter != null and is_instance_valid(_presenter) and _presenter.has_method("stop_sequence"):
		_presenter.call("stop_sequence", reduced_motion)


func prepare_shutdown() -> void:
	_is_active = false
	_is_afterglow = false
	_active_gate_id = &""
	_active_chapters.clear()
	_chapter_index = -1
	_current_chapter = {}
	_afterglow_payload = {}
	_disconnect_presenter()


func _advance_to_next_chapter(reduced_motion: bool) -> bool:
	while _is_active and _chapter_index + 1 < _active_chapters.size():
		_chapter_index += 1
		var chapter: Dictionary = _active_chapters[_chapter_index]
		if _present_chapter(chapter, reduced_motion):
			return true
	_is_active = false
	return false


func _present_chapter(chapter: Dictionary, reduced_motion: bool) -> bool:
	_current_chapter = chapter
	var chapter_id: String = String(chapter.get("chapter_id", ""))
	if _presenter == null or not is_instance_valid(_presenter) or not _presenter.has_method("present_mainline_chapter"):
		return false
	chapter_started.emit(chapter.duplicate(true))
	var ok: bool = bool(_presenter.call("present_mainline_chapter", chapter, reduced_motion))
	if not ok:
		_current_chapter = {}
	return ok


func _on_presenter_sequence_finished(kind: StringName, sequence_id: String) -> void:
	if not _is_active or kind != RichDialoguePresenter.SEQUENCE_KIND_MAINLINE:
		return
	var current_id: String = String(_current_chapter.get("chapter_id", ""))
	if not sequence_id.is_empty() and not current_id.is_empty() and sequence_id != current_id:
		return
	if current_id.is_empty():
		return
	if _runtime != null and _runtime.has_method("mark_v10_mainline_chapter_complete"):
		_runtime.call("mark_v10_mainline_chapter_complete", current_id)
	chapter_finished.emit(current_id)
	var reduced: bool = false
	if _presenter != null and is_instance_valid(_presenter) and _presenter.has_method("is_reduced_motion"):
		reduced = bool(_presenter.call("is_reduced_motion"))
	if _chapter_index + 1 < _active_chapters.size():
		_advance_to_next_chapter(reduced)
		return
	_finish_active_gate()


func _finish_active_gate() -> void:
	var ended_gate: StringName = _active_gate_id
	var was_afterglow: bool = _is_afterglow
	var payload: Dictionary = _afterglow_payload.duplicate(true)
	_is_active = false
	_is_afterglow = false
	_active_gate_id = &""
	_active_chapters.clear()
	_chapter_index = -1
	_current_chapter = {}
	_afterglow_payload = {}
	if was_afterglow:
		var action_id: StringName = StringName(String(payload.get("action", "stay")))
		easter_egg_finished.emit(action_id, payload)
	else:
		gate_finished.emit(ended_gate)


func _on_presenter_beat_presented(kind: StringName, _beat_index: int, beat_data: Dictionary) -> void:
	if not _is_active or kind != RichDialoguePresenter.SEQUENCE_KIND_MAINLINE:
		return
	if beat_data.has("afterglow_action"):
		_afterglow_payload["action"] = String(beat_data.get("afterglow_action", ""))
	if _runtime != null and _runtime.has_method("apply_v10_mainline_beat_effects"):
		_runtime.call("apply_v10_mainline_beat_effects", beat_data, get_current_chapter_id())


func _on_presenter_choice_selected(choice_id: StringName, choice_data: Dictionary) -> void:
	if not _is_active:
		return
	if choice_data.has("afterglow_action"):
		_afterglow_payload["action"] = String(choice_data.get("afterglow_action", ""))
	if _runtime != null and _runtime.has_method("apply_v10_mainline_choice"):
		_runtime.call("apply_v10_mainline_choice", choice_id, choice_data, get_current_chapter_id())


func _connect_presenter() -> void:
	if _presenter_connected or _presenter == null or not is_instance_valid(_presenter):
		return
	if _presenter.has_signal(&"sequence_finished") and not _presenter.is_connected(&"sequence_finished", _on_presenter_sequence_finished):
		_presenter.connect(&"sequence_finished", _on_presenter_sequence_finished)
	if _presenter.has_signal(&"sequence_beat_presented") and not _presenter.is_connected(&"sequence_beat_presented", _on_presenter_beat_presented):
		_presenter.connect(&"sequence_beat_presented", _on_presenter_beat_presented)
	if _presenter.has_signal(&"sequence_choice_selected") and not _presenter.is_connected(&"sequence_choice_selected", _on_presenter_choice_selected):
		_presenter.connect(&"sequence_choice_selected", _on_presenter_choice_selected)
	_presenter_connected = true


func _disconnect_presenter() -> void:
	if not _presenter_connected or _presenter == null or not is_instance_valid(_presenter):
		_presenter_connected = false
		return
	if _presenter.has_signal(&"sequence_finished") and _presenter.is_connected(&"sequence_finished", _on_presenter_sequence_finished):
		_presenter.disconnect(&"sequence_finished", _on_presenter_sequence_finished)
	if _presenter.has_signal(&"sequence_beat_presented") and _presenter.is_connected(&"sequence_beat_presented", _on_presenter_beat_presented):
		_presenter.disconnect(&"sequence_beat_presented", _on_presenter_beat_presented)
	if _presenter.has_signal(&"sequence_choice_selected") and _presenter.is_connected(&"sequence_choice_selected", _on_presenter_choice_selected):
		_presenter.disconnect(&"sequence_choice_selected", _on_presenter_choice_selected)
	_presenter_connected = false


# ------------------------------------------------------------------------------
# Program construction: all six gates, all safe v10 content categories
# ------------------------------------------------------------------------------

func build_gate_program(
	gate_id: String,
	route_id: String = "",
	locked_override: Variant = null
) -> Array[Dictionary]:
	if _registry == null:
		return []
	var gate_key: String = _normalize_gate_key(gate_id)
	if gate_key.is_empty():
		return []
	var route: String = _normalize_route_id(route_id)
	if route.is_empty():
		route = _read_route_id()
	if route.is_empty():
		route = "self"
	var locked: bool = _resolve_locked(locked_override)
	var flags: Dictionary = _read_profile_flag_set()
	var prev_route: String = _program_route_override
	var prev_lock: Variant = _program_lock_override
	_program_route_override = route
	_program_lock_override = locked

	var chapters: Array[Dictionary] = []
	chapters.append_array(_build_route_chapters(route, gate_key, locked))
	chapters.append_array(_build_interlude_chapters(route, gate_key, locked))
	chapters.append_array(_build_vignette_chapters(route, gate_key, locked))
	chapters.append_array(_build_dialogue_chapters(route, gate_key, locked))
	chapters.append_array(_build_encounter_chapters(gate_key, locked))
	chapters.append_array(_build_explore_chapters(gate_key, locked))
	chapters.append_array(_build_ritual_chapters(gate_key, locked))
	chapters.append_array(_build_phone_chapters(route, gate_key, locked))
	chapters.append_array(_build_moment_chapters(gate_key, locked))
	chapters.append_array(_build_radio_chapters(gate_key, locked))
	chapters.append_array(_build_callback_chapters(route, gate_key, locked, flags))
	chapters.append_array(_build_keepsake_chapters(gate_key, locked))
	chapters.append_array(_build_album_chapters(gate_key, locked))
	chapters.append_array(_build_diary_chapters(gate_key, locked))
	if gate_key == "epilogue_afterglow":
		chapters.append_array(_build_epilogue_chapters(gate_key, locked))
	_program_route_override = prev_route
	_program_lock_override = prev_lock
	return chapters


func get_program_summary(route_id: String = "", locked_override: Variant = null) -> Dictionary:
	var route: String = _normalize_route_id(route_id)
	if route.is_empty():
		route = _read_route_id()
	if route.is_empty():
		route = "self"
	var locked: bool = _resolve_locked(locked_override)
	var gates_out: Dictionary = {}
	var categories: Dictionary = {}
	var coverage_sets: Dictionary = {}
	var chapter_ids: Array[String] = []
	var total_chapters: int = 0
	var total_beats: int = 0
	var total_choices: int = 0
	var total_voice_beats: int = 0
	var total_duration_sec: float = 0.0

	for gate_id: StringName in GATE_ORDER:
		var gate_key: String = String(gate_id)
		var chapters: Array[Dictionary] = build_gate_program(gate_key, route, locked)
		var gate_beats: int = 0
		var gate_choices: int = 0
		var gate_duration: float = 0.0
		for chapter: Dictionary in chapters:
			total_chapters += 1
			chapter_ids.append(String(chapter.get("chapter_id", "")))
			var cat: String = String(chapter.get("category", "other"))
			categories[cat] = int(categories.get(cat, 0)) + 1
			var beats: Array = chapter.get("beats", [])
			for beat_var: Variant in beats:
				if not (beat_var is Dictionary):
					continue
				var beat: Dictionary = beat_var as Dictionary
				gate_beats += 1
				gate_duration += float(beat.get("duration_sec", 0.0))
				if not String(beat.get("v10_voice_line_id", beat.get("voice_id", ""))).is_empty():
					total_voice_beats += 1
				var beat_choices: Variant = beat.get("choices", [])
				if beat_choices is Array and not (beat_choices as Array).is_empty():
					gate_choices += (beat_choices as Array).size()
			var cov_raw: Variant = chapter.get("coverage", {})
			if cov_raw is Dictionary:
				var cov: Dictionary = cov_raw as Dictionary
				for cov_key: Variant in cov.keys():
					var k: String = String(cov_key)
					if not coverage_sets.has(k):
						coverage_sets[k] = {}
					var bucket: Dictionary = coverage_sets[k] as Dictionary
					var ids_raw: Variant = cov[cov_key]
					if ids_raw is Array:
						for id_var: Variant in (ids_raw as Array):
							var id_str: String = String(id_var).strip_edges()
							if not id_str.is_empty():
								bucket[id_str] = true
		total_beats += gate_beats
		total_choices += gate_choices
		total_duration_sec += gate_duration
		gates_out[gate_key] = {
			"chapter_count": chapters.size(),
			"beat_count": gate_beats,
			"choice_count": gate_choices,
			"estimated_duration_sec": gate_duration,
		}

	var coverage: Dictionary = {}
	for raw_k: Variant in coverage_sets.keys():
		var k: String = String(raw_k)
		var bucket: Dictionary = coverage_sets[raw_k] as Dictionary
		var ids: Array[String] = []
		for id_var: Variant in bucket.keys():
			ids.append(String(id_var))
		ids.sort()
		coverage[k] = ids

	return {
		"route_id": route,
		"family_boundary_locked": locked,
		"gate_order": GATE_ORDER.duplicate(),
		"gates": gates_out,
		"chapter_count": total_chapters,
		"beat_count": total_beats,
		"choice_count": total_choices,
		"voice_beat_count": total_voice_beats,
		"estimated_duration_sec": total_duration_sec,
		"categories": categories,
		"chapter_ids": chapter_ids,
		"coverage": coverage,
	}


func build_afterglow_chapter(route_id: String = "", locked_override: Variant = null) -> Dictionary:
	if _registry == null:
		return {}
	var route: String = _normalize_route_id(route_id)
	if route.is_empty():
		route = _read_route_id()
	if route.is_empty():
		route = "self"
	var locked: bool = _resolve_locked(locked_override)
	var prev_route: String = _program_route_override
	var prev_lock: Variant = _program_lock_override
	_program_route_override = route
	_program_lock_override = locked
	var bundle: Dictionary = _get_selected_epilogue_bundle(route, locked)
	var postcard: Dictionary = _get_route_postcard(route, locked)
	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {}
	var title: String = "结尾彩蛋 · 留给明天"
	var lead: String = "收下彩蛋，也收下你一起走到这里的这一刻。"

	raw_beats.append(_raw_beat("afterglow_open", {
		"kind": "dialogue",
		"subtitle": "清晨的桌上，还放着一份没说完的话。",
		"thought_text": "彩蛋 · 给明天留一份",
		"duration_sec": 2.4,
	}))

	if not postcard.is_empty():
		title = "彩蛋 · " + _first_text(postcard, ["title", "postcard_id"], "清晨明信片")
		var character: String = _first_text(postcard, ["character_display"], "")
		var lines: Variant = postcard.get("handwritten_lines", [])
		var idx: int = 0
		if lines is Array:
			for line_var: Variant in (lines as Array):
				var line: String = _clean_inline(String(line_var))
				if line.is_empty():
					continue
				idx += 1
				raw_beats.append(_raw_beat("afterglow_postcard_%02d" % idx, {
					"kind": "dialogue",
					"subtitle": line,
					"thought_text": "明信片背面的一行字",
					"speaker_display": character,
					"duration_sec": 2.2,
				}))
		var caption: String = _first_text(postcard, ["voice_caption"], "")
		if not caption.is_empty():
			raw_beats.append(_raw_beat("afterglow_postcard_voice", {
				"kind": "dialogue",
				"subtitle": caption,
				"thought_text": character + "把明信片放到了桌角。" if not character.is_empty() else "明信片放到了桌角。",
				"speaker_display": character,
				"v10_voice_line_id": _first_text(postcard, ["v10_voice_line_id"], ""),
				"voice_key": _first_text(postcard, ["voice_anchor"], ""),
				"voice_res_path": _first_text(postcard, ["voice_ref_ogg"], ""),
				"bus": _first_text(postcard, ["voice_bus"], "Voice_Close"),
				"duration_sec": 2.8,
			}))
		coverage["afterglow_postcard_ids"] = [_first_text(postcard, ["postcard_id"], "postcard")]
	else:
		var ep_title: String = _first_text(bundle, ["display_title", "title"], "给明天留一份")
		title = "彩蛋 · " + ep_title
		var templates: Variant = bundle.get("letter_templates", [])
		var t_idx: int = 0
		if templates is Array:
			for tpl_var: Variant in (templates as Array):
				if not (tpl_var is Dictionary):
					continue
				var tpl: Dictionary = tpl_var as Dictionary
				var text: String = _first_text(tpl, ["text"], "")
				if text.is_empty():
					continue
				t_idx += 1
				var recipient: String = _first_text(tpl, ["recipient"], "")
				raw_beats.append(_raw_beat("afterglow_template_%02d" % t_idx, {
					"kind": "dialogue",
					"subtitle": text,
					"thought_text": ("写给" + recipient) if not recipient.is_empty() else "留给明天的一句话",
					"duration_sec": 2.0,
				}))
		var reflections: Array[Dictionary] = _collect_epilogue_reflections(bundle)
		var r_idx: int = 0
		for reflection: Dictionary in reflections:
			r_idx += 1
			var r_text: String = _first_text(reflection, ["subtitle", "line", "line_text", "text"], "")
			if r_text.is_empty():
				continue
			raw_beats.append(_raw_beat("afterglow_reflection_%02d" % r_idx, {
				"kind": "dialogue",
				"subtitle": r_text,
				"thought_text": _first_text(reflection, ["thought_text"], "这一路的动作，身体还记得。"),
				"duration_sec": 2.0,
				"family_boundary_safe": bool(reflection.get("family_boundary_safe", true)),
			}))

	raw_beats.append(_raw_beat("afterglow_choice", {
		"kind": "choice",
		"subtitle": "你想把这份温度留在哪里？",
		"thought_text": "晨光落在桌角，还有一点时间。",
		"duration_sec": 1.8,
		"choices": [
			{
				"choice_id": "afterglow_write",
				"label": "写下便签",
				"reply_subtitle": "把留给明天的一句写下来。",
				"reply_thought": "纸面很安静，等你的字。",
				"afterglow_action": "open_composer",
				"next_beat_id": "afterglow_close",
				"sets_flag": "afterglow_write_note",
			},
			{
				"choice_id": "afterglow_wax",
				"label": "盖上火漆",
				"reply_subtitle": "让这句话落下一点重量。",
				"reply_thought": "红色蜡印慢慢凝住。",
				"afterglow_action": "open_wax",
				"next_beat_id": "afterglow_close",
				"sets_flag": "afterglow_wax_seal",
			},
			{
				"choice_id": "afterglow_stay",
				"label": "留在晨光里",
				"reply_subtitle": "有些话不用写出来，也会被记住。",
				"reply_thought": "窗台上的光又往前挪了一小格。",
				"afterglow_action": "stay",
				"next_beat_id": "afterglow_close",
				"sets_flag": "afterglow_stay_quiet",
			},
		],
	}))
	raw_beats.append(_raw_beat("afterglow_close", {
		"kind": "dialogue",
		"subtitle": "新的一天已经开始。",
		"thought_text": "你可以继续在清晨的房间里待一会儿。",
		"duration_sec": 2.2,
		"end": true,
	}))

	var result: Dictionary = _make_chapter(
		"v10_afterglow_easter_egg",
		"afterglow",
		title,
		raw_beats,
		"scene_05_morning_open_window",
		{
			"lead": lead,
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	_program_route_override = prev_route
	_program_lock_override = prev_lock
	return result


func _build_afterglow_payload() -> Dictionary:
	var route: String = _read_route_id()
	var locked: bool = _is_family_locked()
	return {
		"route_id": route,
		"ending": _get_selected_epilogue_bundle(route, locked),
		"postcard": _get_route_postcard(route, locked),
	}


func _build_route_chapters(route: String, gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_expanded_route"):
		return out
	var raw_doc: Variant = _registry.call("get_expanded_route", route)
	if not (raw_doc is Dictionary):
		return out
	var doc: Dictionary = raw_doc as Dictionary
	if doc.is_empty() or not _entry_allowed(doc, locked, true):
		return out
	var chapters_raw: Variant = doc.get("chapters", doc.get("scenes", []))
	if not (chapters_raw is Array):
		return out
	var idx: int = 0
	for item: Variant in (chapters_raw as Array):
		idx += 1
		if not (item is Dictionary):
			continue
		var raw_ch: Dictionary = item as Dictionary
		if not _entry_allowed(raw_ch, locked, true):
			continue
		var chapter_key: String = _first_text(
			raw_ch,
			["chapter_id", "scene_chapter_id", "scene_key", "scene_id"],
			""
		)
		var target_gate: String = _normalize_gate_key(chapter_key)
		if target_gate.is_empty() and idx - 1 < GATE_ORDER.size():
			target_gate = String(GATE_ORDER[idx - 1])
		if target_gate != gate:
			continue
		var title: String = _first_text(raw_ch, ["display_title", "title"], "%s · %s" % [route, gate])
		var scene_id: String = _resolve_scene_id(raw_ch, String(GATE_INFO[gate]["stage"]))
		var beats: Array[Dictionary] = _extract_dict_array(raw_ch.get("beats", []))
		var chapter: Dictionary = _make_chapter(
			"route_%s_%s" % [route, gate],
			"route",
			title,
			beats,
			scene_id,
			{
				"lead": _first_text(raw_ch, ["time_label"], String(GATE_INFO[gate]["lead"])),
				"coverage": {"route_chapter_ids": [chapter_key if not chapter_key.is_empty() else title]},
				"family_boundary_safe": bool(raw_ch.get("family_boundary_safe", true)),
			}
		)
		if not chapter.is_empty():
			chapter["source_id"] = chapter_key
			out.append(chapter)
	return out


func _build_interlude_chapters(route: String, gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if gate != "act3_dusk_care" or _registry == null or not _registry.has_method("get_interludes"):
		return out
	var raw_list: Variant = _registry.call("get_interludes", route, locked)
	if not (raw_list is Array):
		return out
	for item: Variant in (raw_list as Array):
		if not (item is Dictionary):
			continue
		var inter: Dictionary = item as Dictionary
		if _normalize_route_id(_first_text(inter, ["route_id"], "")) != route:
			continue
		if not _entry_allowed(inter, locked, true):
			continue
		var iid: String = _first_text(inter, ["interlude_id", "id"], "interlude_%s" % route)
		var title: String = _first_text(inter, ["display_title", "title"], "过场")
		var scene_id: String = _resolve_scene_id(inter, String(GATE_INFO[gate]["stage"]))
		var chapter: Dictionary = _make_chapter(
			"interlude_%s" % iid,
			"interlude",
			title,
			_extract_dict_array(inter.get("beats", [])),
			scene_id,
			{
				"lead": _first_text(inter, ["time_label"], String(GATE_INFO[gate]["lead"])),
				"coverage": {"interlude_ids": [iid]},
				"family_boundary_safe": bool(inter.get("family_boundary_safe", true)),
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_vignette_chapters(route: String, gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_vignettes"):
		return out
	var raw_list: Variant = _registry.call("get_vignettes", locked)
	if not (raw_list is Array):
		return out
	for item: Variant in (raw_list as Array):
		if not (item is Dictionary):
			continue
		var vig: Dictionary = item as Dictionary
		if not _entry_allowed(vig, locked, true):
			continue
		var affinity: String = _normalize_route_id(_first_text(vig, ["route_affinity"], ""))
		var unlock: Dictionary = {}
		if vig.get("unlock_condition") is Dictionary:
			unlock = vig.get("unlock_condition") as Dictionary
		var eligible: Variant = unlock.get("eligible_routes", [])
		if not affinity.is_empty() and affinity != route:
			if not (eligible is Array and (eligible as Array).has(route)):
				continue
		if eligible is Array and not (eligible as Array).is_empty() and not (eligible as Array).has(route):
			continue
		if locked and not _entry_allowed(unlock, true, true):
			continue
		var vid: String = _first_text(vig, ["vignette_id", "id"], "vignette")
		var target_gate: String = String(VIGNETTE_GATE_MAP.get(vid, ""))
		if target_gate.is_empty():
			target_gate = _gate_for_scene(_first_text(vig, ["scene_id"], ""))
		if target_gate != gate:
			continue
		var title: String = _first_text(vig, ["title", "display_title"], "街坊短篇")
		var scene_id: String = _resolve_scene_id(vig, String(GATE_INFO[gate]["stage"]))
		var chapter: Dictionary = _make_chapter(
			"vignette_%s" % vid,
			"vignette",
			title,
			_extract_dict_array(vig.get("beats", [])),
			scene_id,
			{
				"lead": _first_text(unlock, ["time_window"], "一段发生在街角的小事。"),
				"speakers": vig.get("speakers", []),
				"coverage": {"vignette_ids": [vid]},
				"family_boundary_safe": bool(vig.get("family_boundary_safe", true)),
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_dialogue_chapters(route: String, gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_deep_conversations"):
		return out
	var raw_list: Variant = _registry.call("get_deep_conversations", "", "", locked)
	if not (raw_list is Array):
		return out
	for item: Variant in (raw_list as Array):
		if not (item is Dictionary):
			continue
		var conv: Dictionary = item as Dictionary
		if not _entry_allowed(conv, locked, true):
			continue
		var conv_route: String = _normalize_route_id(_first_text(conv, ["route_id"], ""))
		if not conv_route.is_empty() and conv_route != route:
			continue
		var cid: String = _first_text(conv, ["conv_id", "id"], "deep_conv")
		var target_gate: String = String(DIALOGUE_GATE_MAP.get(cid, ""))
		if target_gate.is_empty():
			target_gate = _gate_for_scene(_first_text(conv, ["scene_id"], ""))
		if target_gate != gate:
			continue
		var title: String = _first_text(conv, ["title", "display_title"], "深谈")
		var scene_id: String = _resolve_scene_id(conv, String(GATE_INFO[gate]["stage"]))
		var chapter: Dictionary = _make_chapter(
			"dialogue_%s" % cid,
			"dialogue",
			title,
			_extract_dict_array(conv.get("beats", [])),
			scene_id,
			{
				"lead": "把话慢慢说完，不急着下结论。",
				"speakers": conv.get("speakers", []),
				"coverage": {"dialogue_ids": [cid]},
				"family_boundary_safe": bool(conv.get("family_boundary_safe", true)),
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_encounter_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_street_encounters"):
		return out
	var raw_list: Variant = _registry.call("get_street_encounters", "", locked)
	if not (raw_list is Array):
		return out
	for item: Variant in (raw_list as Array):
		if not (item is Dictionary):
			continue
		var enc: Dictionary = item as Dictionary
		if not _entry_allowed(enc, locked, true):
			continue
		var eid: String = _first_text(enc, ["encounter_id", "id"], "encounter")
		var target_gate: String = String(ENCOUNTER_GATE_MAP.get(eid, ""))
		if target_gate.is_empty():
			target_gate = _gate_for_scene(_first_text(enc, ["scene_id"], ""))
		if target_gate != gate:
			continue
		var title: String = _first_text(enc, ["title", "display_title"], "街角偶遇")
		var scene_id: String = _resolve_scene_id(enc, String(GATE_INFO[gate]["stage"]))
		var speakers_raw: Variant = enc.get("speakers", enc.get("speaker_cast", []))
		var chapter: Dictionary = _make_chapter(
			"encounter_%s" % eid,
			"encounter",
			title,
			_extract_dict_array(enc.get("beats", [])),
			scene_id,
			{
				"lead": _first_text(enc, ["time_label"], "雨脚慢下来时，旁边有人轻轻停了一下。"),
				"speakers": speakers_raw if speakers_raw is Array else [],
				"coverage": {"encounter_ids": [eid]},
				"family_boundary_safe": bool(enc.get("family_boundary_safe", enc.get("boundary_safe", true))),
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_explore_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null:
		return out
	var guide_bank: Dictionary = _get_explore_extra("guidance_whispers_and_tips")
	var notice_bank: Dictionary = _get_explore_extra("community_noticeboard_notes")
	var ambient_bank: Dictionary = _get_explore_extra("ambient_micro_events_bank")
	var any_whispers: Array[Dictionary] = []
	var all_whispers_raw: Variant = guide_bank.get("whispers", [])
	if all_whispers_raw is Array:
		for w_var: Variant in (all_whispers_raw as Array):
			if w_var is Dictionary and String((w_var as Dictionary).get("scene_id", "")) == "any":
				any_whispers.append(w_var as Dictionary)
	var gate_idx: int = GATE_ORDER.find(StringName(gate))
	var any_added: bool = false
	for scene_id: String in CANONICAL_SCENES:
		if _gate_for_scene(scene_id) != gate:
			continue
		var scene_data: Dictionary = {}
		if _registry.has_method("get_free_roam_scene"):
			var sd_raw: Variant = _registry.call("get_free_roam_scene", scene_id)
			if sd_raw is Dictionary:
				scene_data = sd_raw as Dictionary
		if scene_data.is_empty():
			continue
		var scene_safe: bool = bool(scene_data.get("family_boundary_safe", true))
		if locked and not _entry_allowed(scene_data, true, true):
			continue
		var raw_beats: Array[Dictionary] = []
		var coverage: Dictionary = {
			"explore_scene_ids": [scene_id],
			"hotspot_ids": [],
			"guided_whisper_ids": [],
			"linger_thought_ids": [],
			"noticeboard_ids": [],
			"ambient_event_ids": [],
		}

		var entry_whisper: String = _first_text(scene_data, ["entry_whisper"], "")
		if not entry_whisper.is_empty():
			raw_beats.append(_raw_beat("entry", {
				"kind": "dialogue",
				"subtitle": entry_whisper,
				"thought_text": "先不急着做什么，看看这里。",
				"duration_sec": 2.1,
				"family_boundary_safe": scene_safe,
			}))

		if not any_added:
			any_added = true
			for w_idx: int in range(any_whispers.size()):
				if w_idx % GATE_ORDER.size() != gate_idx:
					continue
				var any_w: Dictionary = any_whispers[w_idx]
				if locked and not _entry_allowed(any_w, true, true):
					continue
				var any_text: String = _first_text(any_w, ["whisper_text"], "")
				if any_text.is_empty():
					continue
				var any_id: String = _first_text(any_w, ["whisper_id"], "guide_any_%02d" % (w_idx + 1))
				raw_beats.append(_raw_beat("guide_%s" % any_id, {
					"kind": "thought",
					"subtitle": any_text,
					"thought_text": "不用着急，跟着眼前这一点光就好。",
					"duration_sec": 1.6,
					"family_boundary_safe": bool(any_w.get("family_boundary_safe", true)),
				}))
				(coverage["guided_whisper_ids"] as Array).append(any_id)

		var guided: Variant = guide_bank.get("whispers", [])
		if guided is Array:
			var g_idx: int = 0
			for g_var: Variant in (guided as Array):
				if not (g_var is Dictionary):
					continue
				var gw: Dictionary = g_var as Dictionary
				if String(gw.get("scene_id", "")) != scene_id:
					continue
				if locked and not _entry_allowed(gw, true, true):
					continue
				var text: String = _first_text(gw, ["whisper_text"], "")
				if text.is_empty():
					continue
				g_idx += 1
				var wid: String = _first_text(gw, ["whisper_id"], "%s_g%02d" % [scene_id, g_idx])
				raw_beats.append(_raw_beat("guide_%s" % wid, {
					"kind": "thought",
					"subtitle": text,
					"thought_text": "这一刻不用急着完成什么。",
					"duration_sec": 1.7,
					"family_boundary_safe": bool(gw.get("family_boundary_safe", scene_safe)),
				}))
				(coverage["guided_whisper_ids"] as Array).append(wid)

		var hotspots: Variant = scene_data.get("hotspots", [])
		if hotspots is Array:
			var h_idx: int = 0
			for h_var: Variant in (hotspots as Array):
				if not (h_var is Dictionary):
					continue
				var hs: Dictionary = h_var as Dictionary
				if locked and not _entry_allowed(hs, true, scene_safe):
					continue
				var hid: String = _first_text(hs, ["hotspot_id", "id"], "hotspot_%02d" % (h_idx + 1))
				h_idx += 1
				(coverage["hotspot_ids"] as Array).append("%s:%s" % [scene_id, hid])
				var tier_list: Array[Dictionary] = _extract_tier_dicts(hs.get("tiers", {}))
				var hs_sfx: String = _first_text(hs, ["sfx_id"], "")
				if tier_list.is_empty():
					var label: String = _first_text(hs, ["label", "hover_whisper"], "")
					if not label.is_empty():
						raw_beats.append(_raw_beat("hs_%s" % hid, {
							"kind": "dialogue",
							"subtitle": label,
							"thought_text": _first_text(hs, ["hover_whisper"], ""),
							"sfx_id": hs_sfx,
							"duration_sec": 1.6,
							"family_boundary_safe": scene_safe,
						}))
					continue
				var t_idx: int = 0
				for tier: Dictionary in tier_list:
					t_idx += 1
					var tier_safe: bool = bool(tier.get("family_boundary_safe", true)) and scene_safe
					if locked and not _entry_allowed(tier, true, tier_safe):
						continue
					var sub: String = _first_text(tier, ["subtitle"], "")
					var thought: String = _first_text(tier, ["inner_thought"], "")
					var state_change: String = _first_text(tier, ["state_change"], "")
					if sub.is_empty() and thought.is_empty() and state_change.is_empty():
						continue
					raw_beats.append(_raw_beat("hs_%s_t%d" % [hid, t_idx], {
						"kind": "dialogue",
						"subtitle": sub if not sub.is_empty() else _first_text(hs, ["label"], ""),
						"thought_text": thought if not thought.is_empty() else state_change,
						"stage_action": state_change,
						"sfx_id": hs_sfx if t_idx == 1 else "",
						"duration_sec": 1.7,
						"family_boundary_safe": tier_safe,
					}))

		var linger: Variant = []
		if _registry.has_method("get_linger_thoughts"):
			linger = _registry.call("get_linger_thoughts", scene_id, locked)
		if linger is Array:
			var l_idx: int = 0
			for l_var: Variant in (linger as Array):
				if not (l_var is Dictionary):
					continue
				var lt: Dictionary = l_var as Dictionary
				if locked and not _entry_allowed(lt, true, scene_safe):
					continue
				l_idx += 1
				var lid: String = _first_text(lt, ["thought_id"], "linger_%s_%02d" % [scene_id, l_idx])
				raw_beats.append(_raw_beat("linger_%s" % lid, {
					"kind": "thought",
					"subtitle": _first_text(lt, ["line_text", "subtitle"], ""),
					"thought_text": _first_text(lt, ["thought_text"], ""),
					"duration_sec": 1.55,
					"family_boundary_safe": bool(lt.get("family_boundary_safe", scene_safe)),
				}))
				(coverage["linger_thought_ids"] as Array).append(lid)

		var notes: Variant = notice_bank.get("notes", [])
		if notes is Array:
			var n_idx: int = 0
			for n_var: Variant in (notes as Array):
				if not (n_var is Dictionary):
					continue
				var note: Dictionary = n_var as Dictionary
				if String(note.get("scene_id", "")) != scene_id:
					continue
				if locked and not _entry_allowed(note, true, scene_safe):
					continue
				n_idx += 1
				var nid: String = _first_text(note, ["note_id"], "%s_note_%02d" % [scene_id, n_idx])
				raw_beats.append(_raw_beat("notice_%s" % nid, {
					"kind": "dialogue",
					"subtitle": _first_text(note, ["subtitle", "title"], ""),
					"thought_text": _first_text(note, ["thought_text"], ""),
					"sfx_id": _first_text(note, ["sfx_id"], "sfx_paper_rustle"),
					"duration_sec": 2.0,
					"family_boundary_safe": bool(note.get("family_boundary_safe", scene_safe)),
				}))
				(coverage["noticeboard_ids"] as Array).append(nid)

		var ambient_events: Variant = ambient_bank.get("events", [])
		if ambient_events is Array:
			var a_idx: int = 0
			for a_var: Variant in (ambient_events as Array):
				if not (a_var is Dictionary):
					continue
				var ev: Dictionary = a_var as Dictionary
				if String(ev.get("scene_id", "")) != scene_id:
					continue
				if locked and not _entry_allowed(ev, true, scene_safe):
					continue
				a_idx += 1
				var aid: String = _first_text(ev, ["event_id"], "%s_ambient_%02d" % [scene_id, a_idx])
				var whisper_text: String = _first_text(ev, ["whisper_text"], "")
				raw_beats.append(_raw_beat("ambient_%s" % aid, {
					"kind": "ambient" if not whisper_text.is_empty() else "silence",
					"subtitle": whisper_text,
					"thought_text": "",
					"sfx_id": _first_text(ev, ["sfx_id"], ""),
					"duration_sec": 1.45 if not whisper_text.is_empty() else 2.1,
					"family_boundary_safe": bool(ev.get("boundary_safe", ev.get("family_boundary_safe", scene_safe))),
				}))
				(coverage["ambient_event_ids"] as Array).append(aid)

		var display_title: String = _first_text(scene_data, ["display_title"], "这间屋子")
		var chapter: Dictionary = _make_chapter(
			"explore_%s" % scene_id,
			"explore",
			"%s · 停留片刻" % display_title,
			raw_beats,
			scene_id,
			{
				"lead": "把脚步放慢，房间里的细节会自己浮出来。",
				"coverage": coverage,
				"family_boundary_safe": scene_safe,
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_ritual_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null:
		return out
	var micro_packs: Array[Dictionary] = []
	if _registry.has_method("get_micro_action_packs"):
		var mp_raw: Variant = _registry.call("get_micro_action_packs", locked)
		if mp_raw is Array:
			for mp_var: Variant in (mp_raw as Array):
				if mp_var is Dictionary:
					micro_packs.append(mp_var as Dictionary)
	for scene_id: String in CANONICAL_SCENES:
		if _gate_for_scene(scene_id) != gate:
			continue
		var rituals: Array[Dictionary] = []
		if _registry.has_method("get_scene_rituals"):
			var r_raw: Variant = _registry.call("get_scene_rituals", scene_id, locked)
			if r_raw is Array:
				for r_var: Variant in (r_raw as Array):
					if r_var is Dictionary:
						rituals.append(r_var as Dictionary)
		var scene_packs: Array[Dictionary] = []
		for pack: Dictionary in micro_packs:
			if String(pack.get("scene_id", "")) == scene_id:
				scene_packs.append(pack)
		if rituals.is_empty() and scene_packs.is_empty():
			continue

		var scene_data: Dictionary = {}
		if _registry.has_method("get_free_roam_scene"):
			var sd: Variant = _registry.call("get_free_roam_scene", scene_id)
			if sd is Dictionary:
				scene_data = sd as Dictionary
		var scene_title: String = _first_text(scene_data, ["display_title"], "手边的事")
		var raw_beats: Array[Dictionary] = []
		var coverage: Dictionary = {
			"ritual_ids": [],
			"micro_action_pack_ids": [],
			"micro_action_ids": [],
		}

		for ritual: Dictionary in rituals:
			if locked and not _entry_allowed(ritual, true, true):
				continue
			var rid: String = _first_text(ritual, ["ritual_id", "id"], "ritual")
			var r_title: String = _first_text(ritual, ["title", "display_title"], "手边仪式")
			var steps: Variant = ritual.get("steps", [])
			if not (steps is Array) or (steps as Array).is_empty():
				continue
			(coverage["ritual_ids"] as Array).append(rid)
			raw_beats.append(_raw_beat("ritual_%s_open" % rid, {
				"kind": "dialogue",
				"subtitle": r_title,
				"thought_text": "把手边的动作放慢一点。",
				"duration_sec": 1.8,
				"family_boundary_safe": bool(ritual.get("boundary_safe", ritual.get("family_boundary_safe", true))),
			}))
			var last_step: Dictionary = {}
			var s_idx: int = 0
			for step_var: Variant in (steps as Array):
				if not (step_var is Dictionary):
					continue
				var step: Dictionary = step_var as Dictionary
				if locked and not _entry_allowed(step, true, true):
					continue
				s_idx += 1
				last_step = step
				var prompt: String = _first_text(step, ["prompt"], "")
				var thought: String = _first_text(step, ["thought_text"], "")
				var combined_prompt: String = prompt if thought.is_empty() else (thought if prompt.is_empty() else "%s · %s" % [prompt, thought])
				raw_beats.append(_raw_beat("ritual_%s_%s" % [rid, _first_text(step, ["step_id"], "step_%d" % s_idx)], {
					"kind": "ritual_step",
					"subtitle": _first_text(step, ["subtitle"], prompt),
					"thought_text": combined_prompt,
					"stage_action": _first_text(step, ["visual_state_after"], ""),
					"sfx_id": _first_text(step, ["sfx_id"], ""),
					"duration_sec": 1.9,
					"family_boundary_safe": bool(step.get("boundary_safe", true)),
				}))
			if s_idx > 0:
				var last_subtitle: String = _first_text(last_step, ["subtitle"], "手里的动作慢了下来。")
				var last_thought: String = _first_text(last_step, ["thought_text"], "屋里安静了一点。")
				raw_beats.append(_raw_beat("ritual_%s_reflect" % rid, {
					"kind": "choice",
					"subtitle": last_subtitle,
					"thought_text": "这份温度，你想怎么留下？",
					"duration_sec": 1.8,
					"choices": [
						{
							"choice_id": "ritual_%s_remember" % rid,
							"label": "记在心里",
							"reply_subtitle": "手上的温度慢了下来。",
							"reply_thought": last_thought,
							"sets_flag": "ritual_%s_remembered" % rid,
						},
						{
							"choice_id": "ritual_%s_pass" % rid,
							"label": "让它过去",
							"reply_subtitle": "不急着留下什么也好。",
							"reply_thought": "事情做完了，屋子安静了一点。",
							"sets_flag": "ritual_%s_passed" % rid,
						},
					],
				}))

		for pack: Dictionary in scene_packs:
			if locked and not _entry_allowed(pack, true, true):
				continue
			var pid: String = _first_text(pack, ["pack_id"], "micro_pack")
			var ptitle: String = _first_text(pack, ["title"], "手边小事")
			var actions: Variant = pack.get("micro_actions", [])
			if not (actions is Array) or (actions as Array).is_empty():
				continue
			(coverage["micro_action_pack_ids"] as Array).append(pid)
			raw_beats.append(_raw_beat("micro_%s_open" % pid, {
				"kind": "dialogue",
				"subtitle": ptitle,
				"thought_text": "慢一点，只做手上的这一件。",
				"duration_sec": 1.6,
				"family_boundary_safe": bool(pack.get("family_boundary_safe", true)),
			}))
			var a_idx: int = 0
			for action_var: Variant in (actions as Array):
				if not (action_var is Dictionary):
					continue
				var action: Dictionary = action_var as Dictionary
				if locked and not _entry_allowed(action, true, true):
					continue
				a_idx += 1
				var aid: String = _first_text(action, ["micro_action_id", "beat_id"], "%s_%02d" % [pid, a_idx])
				raw_beats.append(_raw_beat("micro_%s_%s" % [pid, aid], {
					"kind": "micro_action",
					"subtitle": _first_text(action, ["subtitle"], ""),
					"thought_text": _first_text(action, ["thought", "thought_text"], ""),
					"sfx_id": _first_text(action, ["sfx_cue", "sfx_id"], ""),
					"duration_sec": 1.6,
					"family_boundary_safe": bool(action.get("family_boundary_safe", true)),
				}))
				(coverage["micro_action_ids"] as Array).append(aid)

		var chapter: Dictionary = _make_chapter(
			"ritual_scene_%s" % scene_id,
			"ritual",
			"手上的事 · %s" % scene_title,
			raw_beats,
			scene_id,
			{
				"lead": "不用赶，做完一件就算一件。",
				"coverage": coverage,
				"family_boundary_safe": true,
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_phone_chapters(route: String, gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_wechat_threads"):
		return out
	var raw_threads: Variant = _registry.call("get_wechat_threads", locked)
	if not (raw_threads is Array):
		return out
	var seen: Dictionary = {}
	var threads_by_gate: Dictionary = {}
	for gate_id: StringName in GATE_ORDER:
		threads_by_gate[String(gate_id)] = []
	var idx: int = 0
	for item: Variant in (raw_threads as Array):
		idx += 1
		if not (item is Dictionary):
			continue
		var thread: Dictionary = item as Dictionary
		if not _entry_allowed(thread, locked, true):
			continue
		var tid: String = _first_text(thread, ["thread_id", "id"], "thread_%02d" % idx)
		if seen.has(tid):
			continue
		seen[tid] = true
		var route_ref: String = _normalize_route_id(_first_text(thread, ["route_ref"], ""))
		if not _build_phone_thread_route_allowed(route_ref, route):
			continue
		var target_gate: String = _gate_for_phone_thread(thread, idx)
		(threads_by_gate[target_gate] as Array).append(thread)

	for gate_id: StringName in GATE_ORDER:
		if String(gate_id) != gate:
			continue
		var gate_threads: Array = threads_by_gate[String(gate_id)] as Array
		for thread_var: Variant in gate_threads:
			var thread: Dictionary = thread_var as Dictionary
			var tid: String = _first_text(thread, ["thread_id", "id"], "thread")
			var contact: String = _first_text(thread, ["contact_name", "display_name", "title", "chat_name"], "来信")
			var thread_safe: bool = _entry_allowed(thread, locked, true)
			var raw_beats: Array[Dictionary] = _phone_thread_to_raw_beats(thread, locked, thread_safe)
			if raw_beats.is_empty():
				continue
			var chapter: Dictionary = _make_chapter(
				"phone_%s" % tid,
				"phone",
				"微信 · %s" % contact,
				raw_beats,
				"",
				{
					"lead": "手机在桌角亮了一下。",
					"audio_channel": "wechat",
					"coverage": {"phone_thread_ids": [tid]},
					"family_boundary_safe": thread_safe,
					"thread_meta": thread,
				}
			)
			if not chapter.is_empty():
				out.append(chapter)
	return out


func _phone_thread_to_raw_beats(thread: Dictionary, locked: bool, thread_safe: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_turns: Variant = thread.get("turns", [])
	if not (raw_turns is Array):
		return out
	var contact: String = _first_text(thread, ["contact_name", "display_name", "title", "chat_name"], "")
	var safe_for_all: bool = thread_safe and bool(thread.get("family_boundary_safe", true))
	var turns: Array[Dictionary] = []
	for turn_var: Variant in (raw_turns as Array):
		if turn_var is Dictionary:
			turns.append(turn_var as Dictionary)
	if turns.is_empty():
		return out

	var turn_ids: Array[String] = []
	for i: int in range(turns.size()):
		var tid: String = _first_text(turns[i], ["turn_id", "id"], "turn_%02d" % (i + 1))
		turn_ids.append(tid)

	for i: int in range(turns.size()):
		var turn: Dictionary = turns[i]
		var turn_safe: bool = safe_for_all and bool(turn.get("family_boundary_safe", true))
		if locked and not _entry_allowed(turn, true, turn_safe):
			continue
		var tid: String = turn_ids[i]
		var next_turn_raw: String = turn_ids[i + 1] if i + 1 < turn_ids.size() else ""
		var speaker: String = _phone_speaker(turn, contact)
		var turn_kind: String = _first_text(turn, ["kind", "type"], "").to_lower()
		var has_voice: bool = (
			turn_kind == "voice"
			or turn_kind == "voice_bar"
			or not _first_text(turn, ["v10_voice_line_id"], "").is_empty()
			or not _first_text(turn, ["voice_res_path"], "").is_empty()
		)
		var choices_raw: Variant = turn.get("choices", [])

		if choices_raw is Array and not (choices_raw as Array).is_empty():
			var built_choices: Array[Dictionary] = []
			var choice_followup_raws: Array[Dictionary] = []
			var c_idx: int = 0
			for choice_var: Variant in (choices_raw as Array):
				if not (choice_var is Dictionary):
					continue
				var c_raw: Dictionary = (choice_var as Dictionary).duplicate(true)
				var cid: String = _first_text(c_raw, ["choice_id", "id"], "%s_choice_%d" % [tid, c_idx + 1])
				c_idx += 1
				if locked:
					var label_check: String = _first_text(c_raw, ["label", "label_text", "text"], "")
					if _contains_family_term(label_check):
						continue
				var label: String = _first_text(c_raw, ["label", "label_text", "text"], "")
				if label.is_empty():
					continue
				var consequence_note: String = _first_text(c_raw, ["consequence_note", "warm_consequence"], "")
				var reply_text: String = _first_text(c_raw, ["reply_text", "reply_subtitle", "response_line"], "")
				var reply_sub: String = reply_text
				if reply_sub.is_empty() and not consequence_note.is_empty():
					reply_sub = consequence_note
				var reply_thought: String = consequence_note if not consequence_note.is_empty() and consequence_note != reply_sub else ""

				var followups: Variant = c_raw.get("followups", [])
				var follow_raw_list: Array[Dictionary] = []
				if followups is Array:
					for f_var: Variant in (followups as Array):
						if f_var is Dictionary:
							follow_raw_list.append((f_var as Dictionary).duplicate(true))
				var contact_followup: String = _first_text(c_raw, ["contact_followup"], "")
				if not contact_followup.is_empty():
					var cf_safe: bool = bool(c_raw.get("family_boundary_safe", turn_safe))
					if not (locked and _contains_family_term(contact_followup)):
						follow_raw_list.append({
							"turn_id": "%s_%s_followup" % [tid, cid],
							"speaker": contact,
							"kind": "text",
							"text": contact_followup,
							"family_boundary_safe": cf_safe,
						})

				var choice_next_raw: String = next_turn_raw
				if not follow_raw_list.is_empty():
					var follow_ids: Array[String] = []
					for f_i: int in range(follow_raw_list.size()):
						var f_dict: Dictionary = follow_raw_list[f_i]
						follow_ids.append(_first_text(f_dict, ["turn_id", "id"], "%s_%s_f%d" % [tid, cid, f_i + 1]))
					var first_follow_id: String = ""
					for f_i: int in range(follow_raw_list.size()):
						var f_dict: Dictionary = follow_raw_list[f_i]
						var fid: String = follow_ids[f_i]
						if f_i == 0:
							first_follow_id = fid
						var next_in_chain: String = follow_ids[f_i + 1] if f_i + 1 < follow_ids.size() else next_turn_raw
						f_dict["_raw_next"] = next_in_chain
						choice_followup_raws.append({
							"raw_id": fid,
							"followup": f_dict,
						})
					if not first_follow_id.is_empty():
						choice_next_raw = first_follow_id

				var choice_entry: Dictionary = {
					"choice_id": cid,
					"label": label,
					"reply_subtitle": reply_sub,
					"reply_thought": reply_thought,
					"sets_flags": _collect_flag_list(c_raw),
					"next_raw": choice_next_raw,
				}
				if c_raw.has("pillar_deltas"):
					choice_entry["pillar_deltas"] = c_raw.get("pillar_deltas", {})
				built_choices.append(choice_entry)

			if built_choices.is_empty():
				continue
			out.append({
				"beat_id": tid,
				"kind": "choice",
				"subtitle": _first_text(turn, ["prompt", "text"], ""),
				"thought_text": "",
				"speaker_display": "",
				"duration_sec": 1.4,
				"choices": built_choices,
				"next_raw": next_turn_raw,
				"family_boundary_safe": turn_safe,
			})
			for pending: Dictionary in choice_followup_raws:
				var follow_beat: Dictionary = _phone_followup_to_raw_beat(
					pending,
					thread,
					locked,
					safe_for_all
				)
				if not follow_beat.is_empty():
					out.append(follow_beat)
			continue

		var sub: String = ""
		var thought: String = ""
		if has_voice:
			sub = _first_text(turn, ["transcript", "text", "voice_caption"], "")
			thought = _first_text(turn, ["mandarin_gloss"], "")
			if thought == sub:
				thought = ""
		else:
			sub = _first_text(turn, ["text", "subtitle", "caption"], "")
		if sub.is_empty() and thought.is_empty():
			continue
		var raw_beat: Dictionary = {
			"beat_id": tid,
			"kind": "dialogue",
			"subtitle": sub,
			"thought_text": thought,
			"speaker_display": speaker,
			"family_boundary_safe": turn_safe,
			"next_raw": next_turn_raw,
		}
		if has_voice:
			raw_beat["audio_channel"] = "wechat"
			raw_beat["v10_voice_line_id"] = _first_text(turn, ["v10_voice_line_id", "voice_id", "id"], "")
			raw_beat["voice_key"] = _first_text(turn, ["voice_key", "speaker_id", "character_voice_key"], "")
			raw_beat["voice_res_path"] = _first_text(turn, ["voice_res_path", "stream_path", "ogg_path", "target_ogg_path"], "")
			raw_beat["voice_bus"] = "Voice_Close"
			raw_beat["duration_sec"] = _float_or(_first_value(turn, ["duration_sec"]), 0.0)
			raw_beat["audio_payload"] = _phone_audio_payload(turn, thread)
		out.append(raw_beat)

	return out


func _phone_followup_to_raw_beat(
	pending: Dictionary,
	thread: Dictionary,
	locked: bool,
	safe_for_all: bool
) -> Dictionary:
	var contact: String = _first_text(thread, ["contact_name", "display_name", "title", "chat_name"], "")
	var f_dict: Dictionary = pending.get("followup", {}) as Dictionary
	var f_safe: bool = safe_for_all and bool(f_dict.get("family_boundary_safe", true))
	if locked and not _entry_allowed(f_dict, true, f_safe):
		return {}
	var f_sub: String = _first_text(f_dict, ["text", "subtitle", "transcript"], "")
	var f_thought: String = _first_text(f_dict, ["mandarin_gloss"], "")
	if f_sub.is_empty() and f_thought.is_empty():
		return {}
	var f_speaker: String = _first_text(f_dict, ["speaker", "speaker_name"], contact)
	var f_has_voice: bool = (
		_first_text(f_dict, ["kind", "type"], "").to_lower() == "voice"
		or not _first_text(f_dict, ["v10_voice_line_id"], "").is_empty()
	)
	var f_beat: Dictionary = {
		"beat_id": String(pending.get("raw_id", "")),
		"kind": "dialogue",
		"subtitle": f_sub,
		"thought_text": f_thought,
		"speaker_display": f_speaker,
		"family_boundary_safe": f_safe,
		"next_raw": _first_text(f_dict, ["_raw_next"], ""),
	}
	if f_has_voice:
		f_beat["audio_channel"] = "wechat"
		f_beat["v10_voice_line_id"] = _first_text(f_dict, ["v10_voice_line_id", "voice_id"], "")
		f_beat["voice_res_path"] = _first_text(f_dict, ["voice_res_path", "stream_path"], "")
		f_beat["voice_key"] = _first_text(f_dict, ["voice_key", "speaker_id"], "")
		f_beat["duration_sec"] = _float_or(_first_value(f_dict, ["duration_sec"]), 0.0)
		f_beat["audio_payload"] = _phone_audio_payload(f_dict, thread)
	return f_beat


func _phone_audio_payload(turn: Dictionary, thread: Dictionary) -> Dictionary:
	var payload: Dictionary = turn.duplicate(true)
	payload["thread_id"] = _first_text(thread, ["thread_id", "id"], "")
	payload["contact_name"] = _first_text(thread, ["contact_name", "display_name", "title", "chat_name"], "")
	payload["family_boundary_safe"] = bool(thread.get("family_boundary_safe", true)) and bool(turn.get("family_boundary_safe", true))
	return payload


func _phone_speaker(turn: Dictionary, contact: String) -> String:
	var raw: Variant = turn.get("speaker_name", turn.get("speaker", ""))
	var name: String = _speaker_from_value(raw)
	if name.is_empty() or name == "contact" or name == "group_member" or name == "sender":
		var sender: String = _first_text(turn, ["sender"], "")
		if sender == "contact" or sender == "group_member" or sender.is_empty():
			return contact
		return ""
	if name == "我" or name == "player" or name == "narrator" or name == "self":
		return ""
	return name


func _build_moment_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_wechat_moments"):
		return out
	var raw_list: Variant = _registry.call("get_wechat_moments", locked)
	if not (raw_list is Array):
		return out
	var target_gate_idx: int = GATE_ORDER.find(StringName(gate))
	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {"moment_ids": []}
	var idx: int = 0
	for item: Variant in (raw_list as Array):
		idx += 1
		if not (item is Dictionary):
			continue
		var post: Dictionary = item as Dictionary
		if not _entry_allowed(post, locked, true):
			continue
		if (idx - 1) % GATE_ORDER.size() != target_gate_idx:
			continue
		var pid: String = _first_text(post, ["post_id", "id"], "moment_%02d" % idx)
		var author: String = _first_text(post, ["author_name", "author_id"], "街坊")
		var caption: String = _first_text(post, ["caption", "text", "subtitle"], "")
		var location: String = _first_text(post, ["location"], "")
		var photo_alt: String = _first_text(post, ["photo_alt"], "")
		var thought_parts: Array[String] = []
		if not location.is_empty():
			thought_parts.append(location)
		if not photo_alt.is_empty():
			thought_parts.append(photo_alt)
		var comments: Variant = post.get("comments", [])
		if comments is Array:
			for c_var: Variant in (comments as Array):
				if c_var is Dictionary:
					var ctext: String = _first_text(c_var as Dictionary, ["text"], "")
					if not ctext.is_empty():
						thought_parts.append(ctext)
						break
		var thought: String = " · ".join(thought_parts)
		var raw_choices: Array[Dictionary] = []
		var actions: Variant = post.get("player_actions", [])
		if actions is Array:
			var a_idx: int = 0
			for a_var: Variant in (actions as Array):
				if not (a_var is Dictionary):
					continue
				var action: Dictionary = a_var as Dictionary
				a_idx += 1
				var aid: String = _first_text(action, ["action_id", "id"], "action_%d" % a_idx)
				var label: String = _first_text(action, ["label", "label_text"], "")
				if label.is_empty():
					continue
				raw_choices.append({
					"choice_id": "%s_%s" % [pid, aid],
					"label": label,
					"reply_subtitle": _first_text(action, ["consequence_whisper", "reply_subtitle"], ""),
					"reply_thought": "",
					"sets_flags": ["moment_%s_%s" % [pid, aid]],
				})
		var raw_beat: Dictionary = {
			"beat_id": pid,
			"kind": "choice" if not raw_choices.is_empty() else "dialogue",
			"subtitle": caption,
			"thought_text": thought,
			"speaker_display": author,
			"duration_sec": 2.0,
			"choices": raw_choices,
			"family_boundary_safe": bool(post.get("family_boundary_safe", true)),
		}
		raw_beats.append(raw_beat)
		(coverage["moment_ids"] as Array).append(pid)
	if raw_beats.is_empty():
		return out
	var chapter: Dictionary = _make_chapter(
		"moments_%s" % gate,
		"moment",
		"朋友圈 · 街坊的片刻",
		raw_beats,
		"",
		{
			"lead": "手指划过屏幕时，别人也在过自己的普通一天。",
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


func _build_radio_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null:
		return out
	var programs: Array[Dictionary] = []
	if _registry.has_method("get_radio_channels"):
		var ch_raw: Variant = _registry.call("get_radio_channels")
		if ch_raw is Array:
			for item: Variant in (ch_raw as Array):
				if item is Dictionary:
					programs.append(item as Dictionary)
	if _registry.has_method("get_special_broadcasts"):
		var sp_raw: Variant = _registry.call("get_special_broadcasts", locked)
		if sp_raw is Array:
			for item: Variant in (sp_raw as Array):
				if item is Dictionary:
					programs.append(item as Dictionary)
	var seen_programs: Dictionary = {}
	for program: Dictionary in programs:
		var pid: String = _first_text(
			program,
			["channel_id", "broadcast_id", "program_id", "special_id", "id"],
			"radio_program"
		)
		if seen_programs.has(pid):
			continue
		seen_programs[pid] = true
		if not _entry_allowed(program, locked, true):
			continue
		var target_gate: String = String(RADIO_GATE_MAP.get(pid, ""))
		if target_gate.is_empty():
			target_gate = _radio_gate_from_text(
				_first_text(program, ["station_name", "station", "program_title"], "") + " " + pid
			)
		if target_gate != gate:
			continue
		var station_name: String = _first_text(program, ["station_name", "station"], "城市电台")
		var program_title: String = _first_text(program, ["program_title", "title"], "")
		var chapter_title: String = "电台 · " + (program_title if not program_title.is_empty() else station_name)
		var raw_beats: Array[Dictionary] = []
		var segment_ids: Array[String] = []
		var segments: Variant = program.get("segments", [])
		if segments is Array:
			var s_idx: int = 0
			for seg_var: Variant in (segments as Array):
				if not (seg_var is Dictionary):
					continue
				var seg: Dictionary = seg_var as Dictionary
				if not _entry_allowed(seg, locked, true):
					continue
				s_idx += 1
				var sid: String = _first_text(seg, ["segment_id", "id", "voice_id"], "%s_seg_%02d" % [pid, s_idx])
				var caption: String = _first_text(seg, ["display_caption", "subtitle", "transcript"], "")
				var host_intro: String = _first_text(seg, ["host_intro"], "")
				if caption.is_empty() and host_intro.is_empty():
					continue
				var payload: Dictionary = seg.duplicate(true)
				payload["channel_id"] = pid
				payload["station_name"] = station_name
				payload["program_id"] = pid
				raw_beats.append({
					"beat_id": sid,
					"kind": "dialogue",
					"subtitle": caption,
					"thought_text": "",
					"duration_sec": maxf(1.2, _float_or(_first_value(seg, ["duration_sec"]), 3.0)),
					"audio_channel": "radio",
					"v10_voice_line_id": _first_text(seg, ["voice_id", "id"], sid),
					"voice_key": _first_text(seg, ["voice_id"], ""),
					"voice_res_path": _first_text(seg, ["ogg_path", "target_ogg_path", "res_path"], ""),
					"voice_bus": _first_text(seg, ["bus", "audio_bus"], "Voice_Diegetic"),
					"station_label": station_name,
					"radio_whisper_text": host_intro if not host_intro.is_empty() else station_name,
					"audio_payload": payload,
					"family_boundary_safe": bool(seg.get("family_boundary_safe", program.get("family_boundary_safe", true))),
				})
				segment_ids.append(sid)
		if raw_beats.is_empty():
			continue
		var chapter: Dictionary = _make_chapter(
			"radio_%s" % pid,
			"radio",
			chapter_title,
			raw_beats,
			"",
			{
				"lead": _first_text(program, ["mood", "description"], "把收音机的声音调小一点。"),
				"coverage": {
					"radio_program_ids": [pid],
					"radio_segment_ids": segment_ids,
				},
				"family_boundary_safe": bool(program.get("family_boundary_safe", true)),
			}
		)
		if not chapter.is_empty():
			out.append(chapter)
	return out


func _build_callback_chapters(
	route: String,
	gate: String,
	locked: bool,
	profile_flags: Dictionary
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_cbs: Variant = []
	if _registry != null and _registry.has_method("get_callbacks_for"):
		raw_cbs = _registry.call("get_callbacks_for", route, "", locked)
	elif _runtime != null and _runtime.has_method("get_v10_route_callbacks"):
		raw_cbs = _runtime.call("get_v10_route_callbacks")
	if not (raw_cbs is Array):
		return out
	var candidates: Array[Dictionary] = []
	for cb_var: Variant in (raw_cbs as Array):
		if not (cb_var is Dictionary):
			continue
		var cb: Dictionary = cb_var as Dictionary
		if not _entry_allowed(cb, locked, true):
			continue
		var target_gate: String = _normalize_gate_key(_first_text(cb, ["after_act"], ""))
		if target_gate != gate:
			continue
		candidates.append(cb)
	if candidates.is_empty():
		return out

	var groups: Dictionary = {}
	var group_order: Array[String] = []
	for cb: Dictionary in candidates:
		var motif: String = _first_text(cb, ["motif"], "")
		var key: String = motif
		if key.is_empty():
			key = _first_text(cb, ["trigger_prop_id", "trigger_condition"], "")
		if key.is_empty():
			key = _first_text(cb, ["callback_id"], "callback")
		if not groups.has(key):
			groups[key] = []
			group_order.append(key)
		(groups[key] as Array).append(cb)

	var selected: Array[Dictionary] = []
	for group_key: String in group_order:
		var group: Array = groups[group_key] as Array
		var picked: Dictionary = {}
		for cb_var: Variant in group:
			var cb: Dictionary = cb_var as Dictionary
			var trigger: String = _first_text(cb, ["trigger_flag"], "")
			if trigger.is_empty() or profile_flags.has(trigger):
				picked = cb
				break
		if picked.is_empty() and not group.is_empty():
			picked = group[0] as Dictionary
		if not picked.is_empty():
			selected.append(picked)
	if selected.is_empty():
		return out

	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {"callback_ids": []}
	for cb: Dictionary in selected:
		var cid: String = _first_text(cb, ["callback_id"], "callback")
		var speaker: String = _first_text(cb, ["speaker_display"], "")
		if speaker.is_empty():
			speaker = _speaker_display_from_voice_key(_first_text(
				cb,
				["speaker_voice_key", "character_voice_key", "speaker_branch_id"],
				""
			))
		raw_beats.append({
			"beat_id": cid,
			"kind": "dialogue",
			"subtitle": _first_text(cb, ["subtitle", "line_text"], ""),
			"thought_text": _first_text(cb, ["thought_text"], ""),
			"speaker_display": speaker,
			"v10_voice_line_id": _first_text(cb, ["v10_voice_line_id", "audio_cue"], ""),
			"voice_key": _first_text(cb, ["character_voice_key", "speaker_voice_key", "speaker_branch_id"], ""),
			"voice_bus": _first_text(cb, ["bus", "bus_name"], "Voice_Close"),
			"sfx_id": _first_text(cb, ["audio_cue"], ""),
			"duration_sec": maxf(1.8, _float_or(_first_value(cb, ["hold_sec", "silence_hold_sec"]), 2.2)),
			"sets_flags": ["v10_callback_seen_%s" % cid],
			"family_boundary_safe": bool(cb.get("family_boundary_safe", true)),
		})
		(coverage["callback_ids"] as Array).append(cid)

	var chapter: Dictionary = _make_chapter(
		"callbacks_%s" % gate,
		"callback",
		"旧事回响 · %s" % String(GATE_INFO[gate]["title"]),
		raw_beats,
		"",
		{
			"lead": "前面留下的一个小动作，在这里慢慢有了回声。",
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


func _build_keepsake_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_keepsake_stories"):
		return out
	var raw_stories: Variant = _registry.call("get_keepsake_stories", locked)
	if not (raw_stories is Array):
		return out
	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {"keepsake_ids": []}
	var idx: int = 0
	for s_var: Variant in (raw_stories as Array):
		idx += 1
		if not (s_var is Dictionary):
			continue
		var story: Dictionary = s_var as Dictionary
		if not _entry_allowed(story, locked, true):
			continue
		var origin_scene: String = _resolve_scene_name(_first_text(story, ["origin_scene"], ""))
		var story_gate: String = _gate_for_scene(origin_scene)
		if story_gate.is_empty():
			story_gate = String(GATE_ORDER[(idx - 1) % GATE_ORDER.size()])
		if story_gate != gate:
			continue
		var model_id: String = _first_text(story, ["model_id", "glb_model_id", "id"], "keepsake_%02d" % idx)
		var title: String = _first_text(story, ["title", "display_title"], "旧物")
		var subtitle: String = _first_text(story, ["subtitle"], "")
		var tactile: String = _first_text(story, ["tactile_weight"], "")
		var carryout: String = _first_text(story, ["carryout_phrase"], "")
		var angle_notes: Dictionary = story.get("angle_notes", {}) if story.get("angle_notes") is Dictionary else {}
		var angle_line: String = _first_text(angle_notes, ["back", "front", "side"], "")
		var safe: bool = bool(story.get("family_boundary_safe", true))
		raw_beats.append({
			"beat_id": "%s_01" % model_id,
			"kind": "dialogue",
			"subtitle": title,
			"thought_text": subtitle,
			"duration_sec": 1.9,
			"family_boundary_safe": safe,
		})
		if not tactile.is_empty() or not carryout.is_empty():
			var touch_line: String = ""
			if not tactile.is_empty():
				touch_line = "掌心：" + tactile
			if not carryout.is_empty():
				touch_line = carryout if touch_line.is_empty() else (touch_line + "。" + carryout)
			raw_beats.append({
				"beat_id": "%s_02" % model_id,
				"kind": "dialogue",
				"subtitle": carryout if not carryout.is_empty() else title,
				"thought_text": touch_line,
				"duration_sec": 2.2,
				"family_boundary_safe": safe,
			})
		if not angle_line.is_empty():
			raw_beats.append({
				"beat_id": "%s_03" % model_id,
				"kind": "thought",
				"subtitle": angle_line,
				"thought_text": "把它拿在手里，过去的一天又回来了一点。",
				"duration_sec": 2.0,
				"family_boundary_safe": safe,
			})
		(coverage["keepsake_ids"] as Array).append(model_id)
	if raw_beats.is_empty():
		return out
	var chapter: Dictionary = _make_chapter(
		"keepsakes_%s" % gate,
		"keepsake",
		"旧物 · 留在桌上的东西",
		raw_beats,
		"",
		{
			"lead": "每件旧物都记得一次被认真对待的时刻。",
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


func _build_album_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_companion_albums"):
		return out
	var albums_raw: Variant = _registry.call("get_companion_albums", locked)
	if not (albums_raw is Array):
		return out
	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {"album_entry_ids": []}
	var global_idx: int = 0
	var album_idx: int = 0
	for a_var: Variant in (albums_raw as Array):
		if not (a_var is Dictionary):
			continue
		var album: Dictionary = a_var as Dictionary
		if not _entry_allowed(album, locked, true):
			continue
		var companion: String = _first_text(album, ["display_name", "companion_id"], "同行的人")
		var entries: Variant = album.get("entries", [])
		if not (entries is Array):
			album_idx += 1
			continue
		for e_var: Variant in (entries as Array):
			if not (e_var is Dictionary):
				continue
			var entry: Dictionary = e_var as Dictionary
			if not _entry_allowed(entry, locked, true):
				continue
			var target_gate: String = _gate_for_album_entry(entry, album_idx, global_idx)
			global_idx += 1
			if target_gate != gate:
				continue
			var eid: String = _first_text(entry, ["entry_id", "id"], "album_entry_%02d" % global_idx)
			var title: String = _first_text(entry, ["title", "act_label"], "")
			var text: String = _first_text(entry, ["text", "subtitle", "memory_text"], "")
			if title.is_empty() and text.is_empty():
				continue
			raw_beats.append({
				"beat_id": eid,
				"kind": "dialogue",
				"subtitle": title if not title.is_empty() else text,
				"thought_text": text if not title.is_empty() else "",
				"speaker_display": companion,
				"duration_sec": 2.0,
				"family_boundary_safe": bool(entry.get("family_boundary_safe", true)),
			})
			(coverage["album_entry_ids"] as Array).append(eid)
		album_idx += 1
	if raw_beats.is_empty():
		return out
	var chapter: Dictionary = _make_chapter(
		"album_%s" % gate,
		"album",
		"人物相册 · 一路遇见的人",
		raw_beats,
		"",
		{
			"lead": "记住别人时，也在慢慢学会怎么被记住。",
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


func _gate_for_album_entry(entry: Dictionary, album_idx: int, global_idx: int) -> String:
	var label: String = _first_text(entry, ["act_label"], "")
	if label.contains("序幕") or label.contains("周五"):
		return "prologue_extension"
	if label.contains("第一幕"):
		return "act1_deep_evening"
	if label.contains("第二幕"):
		return "act2_blackout_encounter"
	if label.contains("第三幕"):
		return "act3_dusk_care"
	if label.contains("第四幕"):
		return "act4_morning_gesture"
	if label.contains("尾声") or label.contains("周一"):
		return "epilogue_afterglow"
	var clue: String = (
		_first_text(entry, ["unlock_trigger", "unlock_condition", "entry_id"], "") + " " +
		_first_text(entry, ["title", "memory_text", "text"], "")
	).to_lower()
	if clue.contains("prologue") or clue.contains("saturday"):
		return "prologue_extension"
	if clue.contains("act1"):
		return "act1_deep_evening"
	if clue.contains("act2") or clue.contains("blackout"):
		return "act2_blackout_encounter"
	if clue.contains("act3") or clue.contains("dusk") or clue.contains("doorstep"):
		return "act3_dusk_care"
	if clue.contains("act4"):
		return "act4_morning_gesture"
	if clue.contains("epilogue") or clue.contains("monday"):
		return "epilogue_afterglow"
	return String(GATE_ORDER[(global_idx + album_idx) % GATE_ORDER.size()])


func _build_diary_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _registry == null or not _registry.has_method("get_diary_reflections"):
		return out
	var entries_raw: Variant = _registry.call("get_diary_reflections", "", locked)
	if not (entries_raw is Array):
		return out
	var raw_beats: Array[Dictionary] = []
	var coverage: Dictionary = {"diary_ids": []}
	var idx: int = 0
	for e_var: Variant in (entries_raw as Array):
		idx += 1
		if not (e_var is Dictionary):
			continue
		var entry: Dictionary = e_var as Dictionary
		if not _entry_allowed(entry, locked, true):
			continue
		var target_gate: String = _gate_for_diary_entry(entry, idx)
		if target_gate != gate:
			continue
		var eid: String = _first_text(entry, ["entry_id", "id"], "diary_%02d" % idx)
		var title: String = _first_text(entry, ["title"], "")
		var subtitle: String = _first_text(entry, ["subtitle"], "")
		var thought: String = _first_text(entry, ["thought_text"], "")
		if title.is_empty() and subtitle.is_empty() and thought.is_empty():
			continue
		var diary_subtitle: String = title if not title.is_empty() else subtitle
		var diary_thought: String = thought
		if not title.is_empty() and not subtitle.is_empty():
			diary_thought = subtitle if thought.is_empty() else "%s %s" % [subtitle, thought]
		raw_beats.append({
			"beat_id": eid,
			"kind": "dialogue",
			"subtitle": diary_subtitle,
			"thought_text": diary_thought,
			"speaker_display": "",
			"duration_sec": 2.0,
			"family_boundary_safe": bool(entry.get("family_boundary_safe", true)),
		})
		(coverage["diary_ids"] as Array).append(eid)
	if raw_beats.is_empty():
		return out
	var chapter: Dictionary = _make_chapter(
		"diary_%s" % gate,
		"diary",
		"手记 · 今天留下的一页",
		raw_beats,
		"",
		{
			"lead": "有些话写下来，就不必一直提着。",
			"coverage": coverage,
			"family_boundary_safe": true,
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


func _build_epilogue_chapters(gate: String, locked: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bundle: Dictionary = _get_selected_epilogue_bundle(_read_route_id(), locked)
	if bundle.is_empty():
		return out
	var eid: String = _first_text(bundle, ["ending_id", "id"], "ending")
	var title: String = _first_text(bundle, ["display_title", "title"], "尾声")
	var raw_beats: Array[Dictionary] = _extract_dict_array(bundle.get("beats", []))
	var templates: Variant = bundle.get("letter_templates", [])
	if templates is Array:
		var t_idx: int = 0
		for t_var: Variant in (templates as Array):
			if not (t_var is Dictionary):
				continue
			var tpl: Dictionary = t_var as Dictionary
			if not _entry_allowed(tpl, locked, true):
				continue
			var txt: String = _first_text(tpl, ["text"], "")
			if txt.is_empty():
				continue
			t_idx += 1
			var recipient: String = _first_text(tpl, ["recipient"], "")
			raw_beats.append({
				"beat_id": "%s_letter_%02d" % [eid, t_idx],
				"kind": "dialogue",
				"subtitle": txt,
				"thought_text": ("写给" + recipient) if not recipient.is_empty() else "留给明天的一句话",
				"duration_sec": 2.0,
				"family_boundary_safe": bool(tpl.get("family_boundary_safe", true)),
			})
	var reflections: Array[Dictionary] = _collect_epilogue_reflections(bundle)
	var r_idx: int = 0
	for reflection: Dictionary in reflections:
		if not _entry_allowed(reflection, locked, true):
			continue
		var line: String = _first_text(reflection, ["subtitle", "line", "line_text", "text"], "")
		if line.is_empty():
			continue
		r_idx += 1
		raw_beats.append({
			"beat_id": "%s_reflection_%02d" % [eid, r_idx],
			"kind": "dialogue",
			"subtitle": line,
			"thought_text": _first_text(reflection, ["thought_text"], ""),
			"duration_sec": 2.1,
			"family_boundary_safe": bool(reflection.get("family_boundary_safe", true)),
		})
	var scene_id: String = _resolve_scene_id(bundle, String(GATE_INFO[gate]["stage"]))
	var chapter: Dictionary = _make_chapter(
		"epilogue_%s" % eid,
		"epilogue",
		title,
		raw_beats,
		scene_id,
		{
			"lead": _first_text(bundle, ["time_label"], "周一清晨，窗外的雨停了。"),
			"coverage": {"epilogue_ending_ids": [eid]},
			"family_boundary_safe": bool(bundle.get("family_boundary_safe", true)),
		}
	)
	if not chapter.is_empty():
		out.append(chapter)
	return out


# ------------------------------------------------------------------------------
# Unified beat normalization & text chunking
# ------------------------------------------------------------------------------

func _make_chapter(
	chapter_id: String,
	category: String,
	title: String,
	raw_beats: Array,
	scene_id: String,
	opts: Dictionary = {}
) -> Dictionary:
	if chapter_id.is_empty() or raw_beats.is_empty():
		return {}
	var lead: String = _clean_inline(String(opts.get("lead", "")))
	var full_raw: Array[Dictionary] = []
	full_raw.append({
		"beat_id": "%s__chapter_open" % chapter_id,
		"kind": "chapter_open",
		"subtitle": title,
		"thought_text": lead,
		"duration_sec": 1.75,
		"family_boundary_safe": bool(opts.get("family_boundary_safe", true)),
	})
	for item: Variant in raw_beats:
		if item is Dictionary:
			full_raw.append((item as Dictionary).duplicate(true))
	var normalized: Array[Dictionary] = _normalize_chapter_beats(chapter_id, full_raw, opts)
	if normalized.is_empty():
		return {}
	var speakers: Array = []
	if opts.get("speakers") is Array:
		speakers = opts.get("speakers", [])
	var coverage: Dictionary = {}
	if opts.get("coverage") is Dictionary:
		coverage = (opts.get("coverage") as Dictionary).duplicate(true)
	return {
		"chapter_id": chapter_id,
		"category": category,
		"category_label": String(CATEGORY_LABEL.get(category, "章节")),
		"title": _clean_inline(title),
		"lead": lead,
		"scene_id": scene_id,
		"scene_title": _scene_display_title(scene_id),
		"speakers": speakers,
		"beats": normalized,
		"coverage": coverage,
		"family_boundary_safe": bool(opts.get("family_boundary_safe", true)),
	}


func _normalize_chapter_beats(
	chapter_id: String,
	raw_beats: Array[Dictionary],
	ctx: Dictionary = {}
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used_ids: Dictionary = {}
	var id_map: Dictionary = {}
	var default_safe: bool = bool(ctx.get("family_boundary_safe", true))
	var default_thought: String = String(ctx.get("default_thought", ""))

	for i: int in range(raw_beats.size()):
		var raw: Dictionary = raw_beats[i]
		var raw_safe: bool = default_safe and bool(raw.get("family_boundary_safe", raw.get("boundary_safe", true)))
		var boundary_skip_raw: bool = bool(raw.get("boundary_skip", false))
		var alt_text_raw: String = _first_text(raw, ["boundary_alt_text", "boundary_alt_subtitle"], "")
		var raw_has_family_terms: bool = _raw_contains_family_terms(raw)
		var use_boundary_alt: bool = _is_family_locked() and (not raw_safe or boundary_skip_raw or raw_has_family_terms)
		if use_boundary_alt and alt_text_raw.is_empty():
			continue
		var raw_id: String = _first_text(
			raw,
			[
				"beat_id", "id", "step_id", "entry_id", "turn_id", "moment_id",
				"callback_id", "segment_id", "whisper_id", "thought_id", "post_id",
				"ritual_id", "model_id",
			],
			"beat_%03d" % (i + 1)
		)
		var safe_id: String = _sanitize_id(raw_id)
		if safe_id.is_empty():
			safe_id = "beat_%03d" % (i + 1)
		var normalized_base: String = "%s__%s" % [chapter_id, safe_id]
		var unique_id: String = normalized_base
		var dedupe_idx: int = 2
		while used_ids.has(unique_id):
			unique_id = "%s_%d" % [normalized_base, dedupe_idx]
			dedupe_idx += 1
		used_ids[unique_id] = true

		var sub_raw: String = _first_text(
			raw,
			["subtitle", "line_text", "text", "display_caption", "transcript", "caption", "whisper_text", "voice_caption"],
			""
		)
		var thought_base: String = _first_text(
			raw,
			["thought_text", "inner_thought", "mandarin_gloss", "host_intro", "prompt"],
			""
		)
		var action_extra: String = _first_text(
			raw,
			["stage_action", "action_cue", "action_note", "action_hint"],
			""
		)
		var thought_raw: String = thought_base
		if not action_extra.is_empty() and action_extra != sub_raw and not thought_base.contains(action_extra):
			thought_raw = action_extra if thought_base.is_empty() else "%s %s" % [thought_base, action_extra]
		if thought_raw.is_empty() and not default_thought.is_empty():
			thought_raw = default_thought
		var stage_action: String = _first_text(raw, ["stage_action", "visual_state_after", "action_note"], "")
		if use_boundary_alt:
			if not alt_text_raw.is_empty():
				sub_raw = alt_text_raw
			var alt_thought: String = _first_text(raw, ["boundary_alt_thought", "boundary_alt_thought_text"], "")
			thought_raw = alt_thought

		var speaker: String = _extract_speaker(raw, String(ctx.get("default_speaker", "")))
		if _is_family_locked() and _is_family_voice_key(speaker):
			continue

		var sub_chunks: Array[String] = _split_text_chunks(sub_raw, _subtitle_cap(speaker))
		var thought_chunks: Array[String] = _split_text_chunks(thought_raw, 34)
		var raw_kind: String = _first_text(raw, ["kind", "type", "beat_type", "delivery_mode"], "dialogue").to_lower()
		var is_silence: bool = _is_silence_kind(raw_kind) or bool(raw.get("is_silence_beat", false)) or bool(raw.get("silence_beat", false)) or bool(raw.get("is_breathing_beat", false))
		var output_safe: bool = raw_safe or (use_boundary_alt and not alt_text_raw.is_empty())
		var choices_raw: Variant = raw.get("choices", [])
		var normalized_choices: Array[Dictionary] = []
		if choices_raw is Array and not (choices_raw as Array).is_empty():
			normalized_choices = _normalize_choices(choices_raw as Array, output_safe, raw)
		var has_audio_or_sfx: bool = (
			not _first_text(raw, ["v10_voice_line_id", "voice_id", "stream_path", "voice_res_path"], "").is_empty()
			or not _first_text(raw, ["sfx_id", "foley_cue", "sfx_cue", "foley_sfx"], "").is_empty()
			or (raw.get("sfx_ids", []) is Array and not (raw.get("sfx_ids", []) as Array).is_empty())
		)
		if sub_chunks.is_empty() and thought_chunks.is_empty() and not is_silence and not has_audio_or_sfx and normalized_choices.is_empty():
			continue

		var chunk_count: int = maxi(1, maxi(sub_chunks.size(), thought_chunks.size()))
		var first_actual_id: String = unique_id if chunk_count == 1 else "%s__c01" % unique_id
		if not id_map.has(safe_id):
			id_map[safe_id] = first_actual_id
		if not id_map.has(normalized_base):
			id_map[normalized_base] = first_actual_id
		var explicit_duration: float = _first_float(raw, ["duration_sec", "hold_sec", "pause_sec", "silence_hold_sec"], 0.0)
		var total_chars: int = sub_raw.length() + thought_raw.length()
		var total_duration: float = explicit_duration
		if total_duration <= 0.0:
			if is_silence and total_chars == 0:
				total_duration = 2.2
			else:
				total_duration = clampf(1.15 + float(total_chars) * 0.064, 1.35, 5.8)
		var per_chunk_duration: float = clampf(total_duration / float(chunk_count), 1.05, 4.5)
		if chunk_count == 1:
			per_chunk_duration = clampf(total_duration, 1.05, 7.0)
		var audio_duration: float = explicit_duration if _first_text(raw, ["audio_channel"], "") in ["radio", "wechat"] and explicit_duration > 0.0 else 0.0
		if audio_duration > 0.0:
			per_chunk_duration = maxf(1.0, audio_duration / float(chunk_count))

		var raw_next: String = _first_text(raw, ["next_raw", "next", "next_beat_id", "next_beat", "jump_to_beat_id"], "")
		var raw_end: bool = bool(raw.get("end", raw.get("is_end", false)))
		var beat_sets_flags: Array = _collect_flag_list(raw)
		var beat_pillar_deltas: Dictionary = raw.get("pillar_deltas", {}) if raw.get("pillar_deltas") is Dictionary else {}
		var sfx_ids: Array[String] = _collect_sfx_ids(raw)
		var voice_id: String = _first_text(raw, ["v10_voice_line_id", "voice_id", "voice_line_id"], "")
		var voice_key: String = _first_text(raw, ["character_voice_key", "voice_key"], "")
		var voice_path: String = _first_text(raw, ["stream_path", "voice_res_path", "voice_ogg_path", "voice_ogg_ref", "voice_ref_ogg", "ogg_path", "target_ogg_path", "res_path"], "")
		var voice_bus: String = _first_text(raw, ["bus", "bus_name", "voice_bus", "audio_bus", "intended_bus"], "")
		if use_boundary_alt:
			voice_id = ""
			voice_path = ""
			voice_key = _first_text(raw, ["boundary_alt_voice_key", "boundary_alt_character_voice_key"], "")
			var alt_bus: String = _first_text(raw, ["boundary_alt_bus"], "")
			if not alt_bus.is_empty():
				voice_bus = alt_bus
			elif voice_key.is_empty():
				voice_bus = ""
		var audio_channel: String = _first_text(raw, ["audio_channel"], String(ctx.get("audio_channel", "")))
		var audio_payload: Dictionary = {}
		if raw.get("audio_payload") is Dictionary:
			audio_payload = (raw.get("audio_payload") as Dictionary).duplicate(true)
		elif raw.get("voice_meta") is Dictionary:
			audio_payload = (raw.get("voice_meta") as Dictionary).duplicate(true)
		var has_voice_sequence: bool = (
			not voice_id.is_empty()
			or not voice_key.is_empty()
			or not voice_path.is_empty()
			or not audio_channel.is_empty()
			or not audio_payload.is_empty()
		)
		var boundary_alt: String = alt_text_raw
		var boundary_skip: bool = boundary_skip_raw
		if use_boundary_alt and not alt_text_raw.is_empty():
			boundary_alt = ""
			boundary_skip = false

		for chunk_i: int in range(chunk_count):
			var chunk_id: String = unique_id if chunk_count == 1 else "%s__c%02d" % [unique_id, chunk_i + 1]
			var sub_piece: String = sub_chunks[chunk_i] if chunk_i < sub_chunks.size() else ""
			var thought_piece: String = thought_chunks[chunk_i] if chunk_i < thought_chunks.size() else ""
			var is_last: bool = chunk_i == chunk_count - 1
			var beat_kind: String = raw_kind
			if is_silence and sub_chunks.is_empty() and thought_chunks.is_empty():
				beat_kind = "silence"
			elif is_last and not normalized_choices.is_empty():
				beat_kind = "choice"
			var beat: Dictionary = {
				"beat_id": chunk_id,
				"kind": beat_kind,
				"subtitle": sub_piece,
				"thought_text": thought_piece,
				"speaker_display": speaker,
				"speaker_id": _first_text(raw, ["speaker_id", "speaker_branch_id"], ""),
				"duration_sec": per_chunk_duration,
				"family_boundary_safe": output_safe,
				"boundary_alt_text": boundary_alt,
				"boundary_skip": boundary_skip,
				"boundary_alt_thought": _first_text(raw, ["boundary_alt_thought", "boundary_alt_thought_text"], ""),
				"boundary_alt_speaker": _first_text(raw, ["boundary_alt_speaker"], ""),
			}
			if is_silence and is_last:
				beat["silence_beat"] = true
			if chunk_i == 0:
				if not sfx_ids.is_empty():
					beat["sfx_id"] = sfx_ids[0]
					if sfx_ids.size() > 1:
						beat["sfx_ids"] = sfx_ids.slice(1)
				if not voice_id.is_empty():
					beat["v10_voice_line_id"] = voice_id
				if not voice_key.is_empty():
					beat["voice_key"] = voice_key
					beat["character_voice_key"] = voice_key
				if not voice_path.is_empty():
					beat["voice_res_path"] = voice_path
				if not voice_bus.is_empty():
					beat["bus"] = voice_bus
				if not audio_channel.is_empty():
					beat["audio_channel"] = audio_channel
				if not audio_payload.is_empty():
					beat["audio_payload"] = audio_payload
				if not stage_action.is_empty() and thought_piece.is_empty():
					beat["stage_action"] = stage_action
			if has_voice_sequence:
				beat["voice_chunk_index"] = chunk_i + 1
				beat["voice_chunk_count"] = chunk_count
			if is_last:
				if not normalized_choices.is_empty():
					beat["choices"] = normalized_choices
				if not raw_next.is_empty():
					beat["next_raw"] = raw_next
				if raw_end:
					beat["end"] = true
				if not beat_sets_flags.is_empty():
					beat["sets_flags"] = beat_sets_flags
				if not beat_pillar_deltas.is_empty():
					beat["pillar_deltas"] = beat_pillar_deltas
				if bool(raw.get("locks_family_boundary", false)):
					beat["locks_family_boundary"] = true
				if raw.has("afterglow_action"):
					beat["afterglow_action"] = raw.get("afterglow_action")
				if raw.has("station_label") and not String(raw.get("station_label", "")).is_empty():
					beat["station_label"] = String(raw.get("station_label", ""))
				if raw.has("radio_whisper_text") and not String(raw.get("radio_whisper_text", "")).is_empty():
					beat["radio_whisper_text"] = String(raw.get("radio_whisper_text", ""))
			out.append(beat)

	for beat: Dictionary in out:
		var raw_next_id: String = String(beat.get("next_raw", ""))
		beat.erase("next_raw")
		if not raw_next_id.is_empty():
			var lookup: String = _sanitize_id(raw_next_id)
			if id_map.has(lookup):
				beat["next"] = String(id_map[lookup])
			elif id_map.has(raw_next_id):
				beat["next"] = String(id_map[raw_next_id])
		var choices: Variant = beat.get("choices", [])
		if choices is Array:
			for choice_var: Variant in (choices as Array):
				if not (choice_var is Dictionary):
					continue
				var choice: Dictionary = choice_var as Dictionary
				var choice_next_raw: String = String(choice.get("next_raw", ""))
				choice.erase("next_raw")
				if not choice_next_raw.is_empty():
					var c_lookup: String = _sanitize_id(choice_next_raw)
					if id_map.has(c_lookup):
						choice["next"] = String(id_map[c_lookup])
					elif id_map.has(choice_next_raw):
						choice["next"] = String(id_map[choice_next_raw])
	return out


func _normalize_choices(raw_choices: Array, beat_safe: bool, raw_beat: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c_idx: int = 0
	for item: Variant in raw_choices:
		if not (item is Dictionary):
			continue
		var raw: Dictionary = item as Dictionary
		c_idx += 1
		var cid: String = _first_text(raw, ["choice_id", "id"], "choice_%02d" % c_idx)
		var label: String = _clean_inline(_first_text(raw, ["label_text", "label", "text"], ""))
		if label.is_empty():
			continue
		if _is_family_locked() and _contains_family_term(label):
			var alt_label: String = _clean_inline(_first_text(raw, ["boundary_alt_label"], ""))
			if alt_label.is_empty():
				continue
			label = alt_label
		if label.length() > 10:
			label = label.substr(0, 10).strip_edges()
		var reply_raw: String = _first_text(raw, ["reply_subtitle", "response_line", "reply_text"], "")
		var consequence: String = _first_text(raw, ["consequence_note", "warm_consequence", "consequence_whisper"], "")
		var reply_sub: String = reply_raw if not reply_raw.is_empty() else consequence
		var reply_thought: String = consequence if not consequence.is_empty() and consequence != reply_sub else ""
		if reply_thought.is_empty():
			var alt_follow: String = _first_text(raw, ["contact_followup"], "")
			if not alt_follow.is_empty() and alt_follow != reply_sub:
				reply_thought = alt_follow
		if reply_sub.is_empty():
			if _is_silent_choice(raw):
				reply_sub = "你把话轻轻留在了心里。"
			else:
				reply_sub = "你选择了「%s」。" % label
		if reply_thought.is_empty():
			reply_thought = "这个选择会在后面留下一点回声。"
		var reply_speaker: String = _first_text(raw, ["reply_speaker"], "")
		if _is_family_locked():
			if _contains_family_term(reply_sub):
				reply_sub = _first_text(raw, ["boundary_alt_reply_subtitle"], "")
			if _contains_family_term(reply_thought):
				reply_thought = _first_text(raw, ["boundary_alt_reply_thought"], "")
			if _is_family_voice_key(reply_speaker) or _contains_family_term(reply_speaker):
				reply_speaker = ""
		var choice: Dictionary = {
			"choice_id": cid,
			"label_text": label,
			"reply_subtitle": reply_sub,
			"reply_thought": reply_thought,
			"reply_speaker": reply_speaker,
			"reply_voice_line_id": _first_text(raw, ["reply_voice_line_id", "v10_voice_line_id"], ""),
			"reply_voice_key": _first_text(raw, ["reply_voice_key", "character_voice_key"], ""),
			"reply_voice_bus": _first_text(raw, ["reply_voice_bus", "bus"], "Voice_Close"),
			"reply_duration_sec": _first_float(raw, ["reply_duration_sec", "duration_sec"], 0.0),
			"sets_flags": _collect_flag_list(raw),
			"sets_boundaries": _collect_boundary_list(raw),
			"pillar_deltas": _extract_pillar_deltas(raw),
			"is_quiet_option": _is_silent_choice(raw),
			"locks_family_boundary": bool(raw.get("locks_family_boundary", false)),
			"next_raw": _first_text(raw, ["next_raw", "next", "next_beat_id", "jump_to_beat_id"], ""),
			"end": bool(raw.get("end", false)),
			"family_boundary_safe": beat_safe,
		}
		if raw.has("afterglow_action"):
			choice["afterglow_action"] = raw.get("afterglow_action")
		if not bool(choice["family_boundary_safe"]) and _is_family_locked():
			continue
		out.append(choice)
	return out


func _raw_beat(beat_id: String, fields: Dictionary) -> Dictionary:
	var out: Dictionary = fields.duplicate(true)
	out["beat_id"] = beat_id
	return out


func _collect_flag_list(raw: Dictionary) -> Array:
	var out: Array[String] = []
	for key: String in ["sets_flags", "set_flags"]:
		var v: Variant = raw.get(key, [])
		if v is Array:
			for item: Variant in (v as Array):
				var flag: String = String(item).strip_edges()
				if not flag.is_empty() and not out.has(flag):
					out.append(flag)
	for key: String in ["sets_flag", "set_flag", "consequence_flag"]:
		var v2: Variant = raw.get(key, "")
		if v2 is String:
			var flag2: String = String(v2).strip_edges()
			if not flag2.is_empty() and not out.has(flag2):
				out.append(flag2)
	return out


func _collect_boundary_list(raw: Dictionary) -> Array:
	var out: Array[String] = []
	for key: String in ["sets_boundaries", "set_boundaries"]:
		var v: Variant = raw.get(key, [])
		if v is Array:
			for item: Variant in (v as Array):
				var b: String = String(item).strip_edges()
				if not b.is_empty() and not out.has(b):
					out.append(b)
	return out


func _extract_pillar_deltas(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["pillar_deltas", "state_delta"]:
		var v: Variant = raw.get(key, {})
		if not (v is Dictionary):
			continue
		var src: Dictionary = v as Dictionary
		for raw_k: Variant in src.keys():
			var k: String = String(raw_k).to_upper()
			if k in ["SELF_LOVE", "UNDERSTAND_LOVE", "BEING_LOVED", "LOVE_OTHERS", "0", "1", "2", "3"]:
				out[k] = _float_or(src[raw_k], 0.0)
	return out


func _is_silent_choice(raw: Dictionary) -> bool:
	return (
		bool(raw.get("is_quiet_option", false))
		or bool(raw.get("is_silent", false))
		or bool(raw.get("is_silent_option", false))
		or bool(raw.get("is_quiet", false))
		or bool(raw.get("silent_choice", false))
	)


func _collect_sfx_ids(raw: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in ["sfx_id", "foley_cue", "sfx_cue", "foley_sfx", "foley_cue_id"]:
		var v: Variant = raw.get(key, "")
		if v is String:
			var s: String = String(v).strip_edges()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	for key: String in ["sfx_ids", "sfx", "ambience_ids"]:
		var v2: Variant = raw.get(key, [])
		if v2 is Array:
			for item: Variant in (v2 as Array):
				if item is String:
					var s2: String = String(item).strip_edges()
					if not s2.is_empty() and not out.has(s2):
						out.append(s2)
	return out


func _split_text_chunks(raw_text: String, max_chars: int) -> Array[String]:
	var cleaned: String = _clean_inline(raw_text)
	if cleaned.is_empty():
		return []
	var limit: int = maxi(6, max_chars)
	if cleaned.length() <= limit:
		return [cleaned]
	var out: Array[String] = []
	var remaining: String = cleaned
	var punctuation: String = "，。？！；：、 "
	var safety: int = 0
	while remaining.length() > limit and safety < 200:
		safety += 1
		var window: String = remaining.substr(0, limit)
		var cut: int = limit
		var min_cut: int = maxi(2, int(limit * 0.55))
		for idx: int in range(window.length() - 1, min_cut - 1, -1):
			var ch: String = window.substr(idx, 1)
			if punctuation.contains(ch):
				cut = idx + 1
				break
		var piece: String = remaining.substr(0, cut).strip_edges()
		if not piece.is_empty():
			out.append(piece)
		remaining = remaining.substr(cut).strip_edges()
	if not remaining.is_empty():
		out.append(remaining)
	return out


func _clean_inline(raw: String) -> String:
	var normalized: String = raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").replace("\t", " ")
	var parts: PackedStringArray = normalized.split(" ", false)
	return " ".join(parts).strip_edges()


func _subtitle_cap(speaker: String) -> int:
	if speaker.is_empty() or speaker.length() > 6:
		return 22
	return clampi(22 - speaker.length() - 1, 12, 21)


# ------------------------------------------------------------------------------
# Content lookup, route/gate mapping & safety helpers
# ------------------------------------------------------------------------------

func _build_phone_thread_route_allowed(route_ref: String, route: String) -> bool:
	if route_ref.is_empty():
		return true
	if route_ref == route:
		return true
	return route_ref in ["community", "self", "neighborhood"]


func _gate_for_phone_thread(thread: Dictionary, idx: int) -> String:
	var tid: String = _first_text(thread, ["thread_id", "id"], "").to_lower()
	var contact: String = _first_text(thread, ["contact_name", "display_name", "title", "chat_name"], "")
	var joined: String = tid + " " + contact
	if joined.contains("project_late") or joined.contains("delivery_and_locker") or joined.contains("convenience_store_receipt"):
		return "act1_deep_evening"
	if joined.contains("saturday_rain") or joined.contains("hallway_cat") or joined.contains("chen_apo") or joined.contains("azhen") or joined.contains("building") or joined.contains("old_building"):
		return "act2_blackout_encounter"
	if joined.contains("balcony_pothos") or joined.contains("guning") or joined.contains("qiaoqiao") or joined.contains("pengge") or joined.contains("college_dazi") or joined.contains("zhoushu"):
		return "act3_dusk_care"
	if joined.contains("ext_") or joined.contains("soy_milk") or joined.contains("noodle_notice") or joined.contains("old_classmate"):
		if joined.contains("ext_") or joined.contains("soy_milk"):
			return "act4_morning_gesture"
		return "epilogue_afterglow"
	if joined.contains("stray_cat") or joined.contains("file_helper") or joined.contains("store_clerk") or joined.contains("voice_memo"):
		return "prologue_extension"
	if joined.contains("radio_listeners"):
		return "act1_deep_evening"
	return String(GATE_ORDER[(idx - 1) % GATE_ORDER.size()])


func _gate_for_diary_entry(entry: Dictionary, idx: int) -> String:
	var unlock_act: String = _first_text(entry, ["unlock_act"], "").to_lower()
	var direct_gate: String = _normalize_gate_key(unlock_act)
	if not direct_gate.is_empty():
		return direct_gate
	var scene_gate: String = _gate_for_scene(_resolve_scene_name(_first_text(entry, ["scene_id"], "")))
	if not scene_gate.is_empty():
		return scene_gate
	var clue: String = (
		_first_text(entry, ["unlock_flag", "entry_id", "title"], "") + " " +
		_first_text(entry, ["thought_text"], "")
	).to_lower()
	if clue.contains("a4_") or clue.contains("finale") or clue.contains("montage") or clue.contains("sunset"):
		return "act4_morning_gesture"
	if clue.contains("morning") or clue.contains("keepsake") or clue.contains("epilogue") or clue.contains("window"):
		return "epilogue_afterglow"
	if clue.contains("stair") or clue.contains("blackout") or clue.contains("power") or clue.contains("stool") or clue.contains("door_bowl") or clue.contains("umbrella") or clue.contains("garlic") or clue.contains("pickup") or clue.contains("peng"):
		return "act2_blackout_encounter"
	if clue.contains("voice") or clue.contains("warm_water") or clue.contains("phone_face_down"):
		return "act3_dusk_care"
	var fallback_acts: Array[String] = ["act2_blackout_encounter", "act3_dusk_care", "act4_morning_gesture", "epilogue_afterglow"]
	return fallback_acts[(idx - 1) % fallback_acts.size()]


func _radio_gate_from_text(clue: String) -> String:
	var c: String = clue.to_lower()
	if c.contains("monday") or c.contains("morning_tea") or c.contains("morning_market"):
		return "epilogue_afterglow" if c.contains("monday") else "act4_morning_gesture"
	if c.contains("late_night") or c.contains("last_bus") or c.contains("93.4"):
		return "prologue_extension"
	if c.contains("youth") or c.contains("commute") or c.contains("highway"):
		return "act1_deep_evening"
	if c.contains("cantonese") or c.contains("rain"):
		return "act2_blackout_encounter"
	return "act3_dusk_care"


func _normalize_gate_key(raw: String) -> String:
	var clean: String = raw.strip_edges().to_lower()
	if clean.is_empty():
		return ""
	if DIALOGUE_ACT_ALIASES.has(clean):
		return String(DIALOGUE_ACT_ALIASES[clean])
	for raw_gate: StringName in GATE_ORDER:
		if String(raw_gate).to_lower() == clean:
			return String(raw_gate)
	return ""


func _normalize_route_id(raw: String) -> String:
	var clean: String = raw.strip_edges().to_lower()
	if clean.is_empty():
		return ""
	if clean.begins_with("route_"):
		clean = clean.substr(6)
	if clean.ends_with("_expanded"):
		clean = clean.substr(0, clean.length() - 9)
	match clean:
		"chen", "chen_apo", "companion_chen":
			return "chen"
		"zhen", "azhen", "companion_zhen":
			return "zhen"
		"zhou", "zhoushu", "companion_zhou":
			return "zhou"
		"qiao", "qiaoqiao", "companion_qiao":
			return "qiao"
		"gu", "guning", "xiaogu", "companion_gu":
			return "gu"
		"self", "pengge", "companion_self":
			return "self"
	return clean


func _gate_for_scene(scene_id: String) -> String:
	var resolved: String = _resolve_scene_name(scene_id)
	if resolved.is_empty():
		return ""
	return String(SCENE_GATE_MAP.get(resolved, ""))


func _resolve_scene_name(raw: String) -> String:
	var clean: String = raw.strip_edges()
	if clean.is_empty():
		return ""
	if CANONICAL_SCENES.has(clean):
		return clean
	for scene_id: String in CANONICAL_SCENES:
		if scene_id.begins_with(clean) or clean.begins_with(scene_id.substr(0, 8)):
			return scene_id
	return ""


func _resolve_scene_id(data: Dictionary, fallback: String) -> String:
	for key: String in ["stage_id", "scene_id"]:
		var raw: String = _first_text(data, [key], "")
		var resolved: String = _resolve_scene_name(raw)
		if not resolved.is_empty():
			return resolved
	return fallback


func _scene_display_title(scene_id: String) -> String:
	if scene_id.is_empty() or _registry == null or not _registry.has_method("get_free_roam_scene"):
		return ""
	var raw: Variant = _registry.call("get_free_roam_scene", scene_id)
	if raw is Dictionary:
		return _first_text(raw as Dictionary, ["display_title"], "")
	return ""


func _extract_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


func _extract_tier_dicts(raw_tiers: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw_tiers is Array:
		return _extract_dict_array(raw_tiers)
	if raw_tiers is Dictionary:
		var tier_dict: Dictionary = raw_tiers as Dictionary
		var keys: Array[String] = []
		for k: Variant in tier_dict.keys():
			keys.append(String(k))
		keys.sort()
		for k: String in keys:
			if tier_dict[k] is Dictionary:
				out.append((tier_dict[k] as Dictionary).duplicate(true))
	return out


func _collect_epilogue_reflections(bundle: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in ["gesture_ribbon_reflections", "golden_ribbon_reflections"]:
		var raw: Variant = bundle.get(key, [])
		if raw is Array:
			for item: Variant in (raw as Array):
				if item is Dictionary:
					out.append((item as Dictionary).duplicate(true))
	return out


func _get_selected_epilogue_bundle(route: String, locked: bool) -> Dictionary:
	var runtime_route: String = ""
	if _runtime != null and _runtime.has_method("active_route"):
		runtime_route = _normalize_route_id(String(_runtime.call("active_route")))
	if _runtime != null and _runtime.has_method("get_v10_epilogue_bundle") and runtime_route == route:
		var raw: Variant = _runtime.call("get_v10_epilogue_bundle")
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			return raw as Dictionary
	if locked and _registry != null and _registry.has_method("get_epilogue_chapter"):
		var protected: Variant = _registry.call("get_epilogue_chapter", "ending_07_boundary_protected_dawn", true)
		if protected is Dictionary and not (protected as Dictionary).is_empty():
			return protected as Dictionary
	if _registry != null and _registry.has_method("get_epilogue_for_route"):
		var by_route: Variant = _registry.call("get_epilogue_for_route", route, locked)
		if by_route is Dictionary:
			return by_route as Dictionary
	if _runtime != null and _runtime.has_method("get_v10_epilogue_bundle"):
		var fallback: Variant = _runtime.call("get_v10_epilogue_bundle")
		if fallback is Dictionary:
			return fallback as Dictionary
	return {}


func _get_route_postcard(route: String, locked: bool) -> Dictionary:
	if _runtime != null and _runtime.has_method("get_v10_postcard_for_route"):
		var raw: Variant = _runtime.call("get_v10_postcard_for_route", route)
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			return raw as Dictionary
	return {}


func _get_explore_extra(extra_id: String) -> Dictionary:
	if _registry != null and _registry.has_method("get_explore_extra"):
		var raw: Variant = _registry.call("get_explore_extra", extra_id)
		if raw is Dictionary:
			return raw as Dictionary
	return {}


func _read_route_id() -> String:
	if not _program_route_override.is_empty():
		return _program_route_override
	if _runtime != null and _runtime.has_method("active_route"):
		return _normalize_route_id(String(_runtime.call("active_route")))
	return "self"


func _is_family_locked() -> bool:
	if _program_lock_override is bool:
		return _program_lock_override as bool
	if _runtime != null and _runtime.has_method("is_family_boundary_locked"):
		return bool(_runtime.call("is_family_boundary_locked"))
	return false


func _resolve_locked(locked_override: Variant) -> bool:
	if locked_override is bool:
		return locked_override as bool
	return _is_family_locked()


func _read_profile_flag_set() -> Dictionary:
	var out: Dictionary = {}
	if _runtime == null or not _runtime.has_method("snapshot"):
		return out
	var snap_raw: Variant = _runtime.call("snapshot")
	if not (snap_raw is WarmthLedgerState):
		return out
	var snap: WarmthLedgerState = snap_raw as WarmthLedgerState
	if snap.profile == null:
		return out
	for flag: StringName in snap.profile.active_flags:
		out[String(flag)] = true
	return out


func _entry_allowed(entry: Dictionary, locked: bool, inherited_safe: bool = true) -> bool:
	if not inherited_safe:
		return false
	if not locked:
		return true
	if entry.has("family_boundary_safe") and entry["family_boundary_safe"] is bool and not bool(entry["family_boundary_safe"]):
		return false
	if entry.has("boundary_safe") and entry["boundary_safe"] is bool and not bool(entry["boundary_safe"]):
		return false
	if bool(entry.get("is_family_reconcile_prompt", false)):
		return false
	var blocked_raw: Variant = entry.get("blocked_by_boundaries", [])
	if blocked_raw is Array:
		for b_var: Variant in (blocked_raw as Array):
			var b_str: String = String(b_var).to_lower()
			for token: String in CLOSED_BOUNDARY_TOKENS:
				if b_str.contains(token):
					return false
	for key: String in ["speaker_voice_key", "character_voice_key", "voice_key", "speaker_branch_id"]:
		if _is_family_voice_key(_first_text(entry, [key], "")):
			return false
	if _raw_contains_family_terms(entry):
		return false
	return true


func _raw_contains_family_terms(raw: Dictionary) -> bool:
	for key: String in ["subtitle", "line_text", "text", "thought_text", "transcript", "display_caption", "caption", "title", "whisper_text"]:
		var v: Variant = raw.get(key, "")
		if v is String and _contains_family_term(String(v)):
			return true
	if raw.get("choices") is Array:
		for c_var: Variant in (raw.get("choices") as Array):
			if c_var is Dictionary and _contains_family_term(_first_text(c_var as Dictionary, ["label", "label_text", "text"], "")):
				return true
	return false


func _contains_family_term(text: String) -> bool:
	for term: String in FAMILY_FORBIDDEN_TERMS:
		if text.contains(term):
			return true
	return false


func _is_family_voice_key(key: String) -> bool:
	var k: String = key.strip_edges().to_lower()
	if k.is_empty():
		return false
	for unsafe: String in FAMILY_UNSAFE_VOICE_KEYS:
		if k == unsafe or k.contains(unsafe):
			return true
	return false


func _extract_speaker(raw: Dictionary, default_speaker: String) -> String:
	for key: String in ["speaker_display", "speaker_name", "speaker", "author_name", "contact_name"]:
		if not raw.has(key):
			continue
		var value: String = _speaker_from_value(raw[key])
		if not value.is_empty():
			if value in ["contact", "group_member", "sender", "narrator", "self", "player", "我"]:
				return default_speaker
			return value
	return default_speaker


func _speaker_from_value(value: Variant) -> String:
	if value is String:
		return _clean_inline(value as String)
	if value is Dictionary:
		return _clean_inline(_first_text(value as Dictionary, ["display_name", "name", "speaker_name"], ""))
	return ""


func _speaker_display_from_voice_key(voice_key: String) -> String:
	match voice_key.strip_edges().to_lower():
		"chen_apo":
			return "陈阿婆"
		"azhen":
			return "阿珍"
		"zhoushu":
			return "周叔"
		"qiaoqiao":
			return "乔乔"
		"xiaogu":
			return "顾宁"
		"pengge":
			return "彭哥"
		"convenience_clerk":
			return "夜班店员"
		"night_radio_host":
			return "夜班电台"
	return ""


func _sanitize_id(raw: String) -> String:
	var cleaned: String = raw.strip_edges()
	var out: String = ""
	for i: int in range(cleaned.length()):
		var ch: String = cleaned.substr(i, 1)
		if ch == " " or ch == "/" or ch == ":" or ch == "|" or ch == "\\" or ch == "." or ch == "#":
			out += "_"
		else:
			out += ch
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.strip_edges()


func _is_silence_kind(kind: String) -> bool:
	return kind in ["silence", "ambient_pause", "breathing", "silence_hold", "silence_action", "silence_foley", "quiet_hold"]


func _first_value(dict: Dictionary, keys: Array) -> Variant:
	for key: String in keys:
		if dict.has(key) and dict[key] != null:
			return dict[key]
	return null


func _first_text(dict: Dictionary, keys: Array, fallback: String = "") -> String:
	for key: String in keys:
		var v: Variant = dict.get(key, null)
		if v is String:
			var s: String = String(v).strip_edges()
			if not s.is_empty():
				return s
		elif v is StringName:
			var sn: String = String(v).strip_edges()
			if not sn.is_empty():
				return sn
	return fallback


func _first_float(dict: Dictionary, keys: Array, fallback: float = 0.0) -> float:
	for key: String in keys:
		var v: Variant = dict.get(key, null)
		if v is float or v is int:
			return float(v)
		if v is String and (v as String).is_valid_float():
			return float(v as String)
	return fallback


func _float_or(value: Variant, fallback: float = 0.0) -> float:
	if value is float or value is int:
		return float(value)
	if value is String and (value as String).is_valid_float():
		return float(value as String)
	return fallback
