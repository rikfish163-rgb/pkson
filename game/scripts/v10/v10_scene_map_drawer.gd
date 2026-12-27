class_name V10SceneMapDrawer
extends Control

## Warm cotton-paper Neighborhood & Apartment Mini-Atlas (《老楼与街角慢地图》) for v10 Free-Roam.
## Lets players freely hop between unlocked rooms across the old apartment & street corner
## with full keyboard/gamepad focus navigation, 1.0x / 1.2x / 1.35x elder font scaling,
## reduced-motion support, and zero-leak lifecycle cleanup.

signal scene_hop_requested(scene_id: StringName)
signal room_node_selected(node_id: StringName, scene_id: StringName)
signal drawer_opened()
signal drawer_closed()

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const MAP_CONFIG_PATH: String = "res://data/v10/explore/v10_scene_transitions_and_map.json"

## Warm unbleached cotton-paper & charcoal-tea ink palette (WCAG >= 7.0:1).
const COLOR_BACKDROP: Color = Color(0.094, 0.118, 0.149, 0.25)
const COLOR_PAPER_BG: Color = Color(0.965, 0.941, 0.894, 0.98)
const COLOR_PAPER_BORDER: Color = Color(0.812, 0.757, 0.667, 0.95)
const COLOR_CARD_IDLE: Color = Color(0.933, 0.902, 0.843, 1.0)
const COLOR_CARD_ACTIVE: Color = Color(0.980, 0.961, 0.922, 1.0)
const COLOR_CARD_CURRENT: Color = Color(0.914, 0.937, 0.898, 1.0)
const COLOR_CARD_LOCKED: Color = Color(0.918, 0.894, 0.855, 0.62)
const COLOR_INK_PRIMARY: Color = Color(0.165, 0.145, 0.125, 1.0)
const COLOR_INK_SECONDARY: Color = Color(0.365, 0.329, 0.290, 1.0)
const COLOR_INK_MUTED: Color = Color(0.545, 0.510, 0.467, 0.82)
const COLOR_BRASS_ACCENT: Color = Color(0.824, 0.541, 0.235, 1.0)
const COLOR_SAGE_CURRENT: Color = Color(0.380, 0.545, 0.369, 1.0)
const COLOR_PERSIMMON_DOT: Color = Color(0.788, 0.420, 0.294, 1.0)

const BASE_TITLE_SIZE: int = 26
const BASE_HUB_SIZE: int = 15
const BASE_ROOM_SIZE: int = 20
const BASE_WHISPER_SIZE: int = 14
const BASE_TAG_SIZE: int = 13

const DEFAULT_WEATHER_BADGES: Dictionary[StringName, String] = {
	&"scene_00_title_warm_window": "窗外细雨",
	&"scene_01_rain_commute_store": "雨夜微凉",
	&"scene_02_apt_night_desk": "雨夜暖灯",
	&"scene_03_hallway_outage_awning": "屋檐滴雨",
	&"scene_04_dusk_doorway_kitchen": "雨歇晚霞",
	&"scene_05_morning_open_window": "晴朗晨风",
	&"scene_06_rainy_balcony_pothos": "雨后微湿",
	&"scene_07_alley_parcel_bench": "细雨街灯",
	&"scene_08_midnight_kitchen_corner": "深夜暖汽",
	&"scene_09_keepsake_desk_workbench": "晨光微尘",
}

const DEFAULT_ROOMS: Array[Dictionary] = [
	{
		"node_id": "room_desk",
		"scene_id": "scene_02_apt_night_desk",
		"title": "出租屋书桌",
		"hub_id": "hub_apartment",
		"hub_title": "老楼出租屋",
		"whisper": "台灯亮着，热面还在冒气。",
		"map_pos": Vector2(0.18, 0.26),
	},
	{
		"node_id": "room_balcony",
		"scene_id": "scene_06_rainy_balcony_pothos",
		"title": "雨后老阳台",
		"hub_id": "hub_apartment",
		"hub_title": "老楼出租屋",
		"whisper": "防盗网外飘着雨气与绿萝。",
		"map_pos": Vector2(0.46, 0.22),
	},
	{
		"node_id": "room_kitchen",
		"scene_id": "scene_08_midnight_kitchen_corner",
		"title": "深夜小厨房",
		"hub_id": "hub_apartment",
		"hub_title": "老楼出租屋",
		"whisper": "小灶台暖黄，锅里温着汤。",
		"map_pos": Vector2(0.76, 0.26),
	},
	{
		"node_id": "room_hallway",
		"scene_id": "scene_03_hallway_outage_awning",
		"title": "停电楼道",
		"hub_id": "hub_street",
		"hub_title": "楼下与街角",
		"whisper": "声控灯微亮，听得见邻家脚步。",
		"map_pos": Vector2(0.18, 0.56),
	},
	{
		"node_id": "room_porridge",
		"scene_id": "scene_03_hallway_outage_awning",
		"title": "阿珍粥摊",
		"hub_id": "hub_street",
		"hub_title": "楼下与街角",
		"whisper": "雨棚下红塑料凳，热粥正香。",
		"map_pos": Vector2(0.46, 0.60),
	},
	{
		"node_id": "room_parcel",
		"scene_id": "scene_07_alley_parcel_bench",
		"title": "巷口自提柜",
		"hub_id": "hub_street",
		"hub_title": "楼下与街角",
		"whisper": "雨夜长椅与暖光快递柜。",
		"map_pos": Vector2(0.76, 0.56),
	},
	{
		"node_id": "room_dusk_doorway",
		"scene_id": "scene_04_dusk_doorway_kitchen",
		"title": "黄昏厨房门廊",
		"hub_id": "hub_morning",
		"hub_title": "余温与晨光",
		"whisper": "门把上挂着还温热的保温袋。",
		"map_pos": Vector2(0.24, 0.84),
	},
	{
		"node_id": "room_morning_window",
		"scene_id": "scene_05_morning_open_window",
		"title": "清晨推开窗",
		"hub_id": "hub_morning",
		"hub_title": "余温与晨光",
		"whisper": "晨风吹动白纱帘，天亮了。",
		"map_pos": Vector2(0.52, 0.84),
	},
	{
		"node_id": "room_workbench",
		"scene_id": "scene_09_keepsake_desk_workbench",
		"title": "3D纪念工作台",
		"hub_id": "hub_morning",
		"hub_title": "余温与晨光",
		"whisper": "留下的物件，都能拿起来细看。",
		"map_pos": Vector2(0.80, 0.84),
	},
]

var _built: bool = false
var _font: Font = null
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _is_open: bool = false
var _current_scene_id: StringName = &"scene_02_apt_night_desk"
var _current_node_id: StringName = &"room_desk"
var _unlocked_scenes: Dictionary[StringName, bool] = {}
var _visited_scenes: Dictionary[StringName, bool] = {}
var _new_badge_scenes: Dictionary[StringName, bool] = {}
var _weather_badges: Dictionary[StringName, String] = {}
var _thumbnail_cache: Dictionary[StringName, Texture2D] = {}
var _rooms: Array[Dictionary] = []
var _room_buttons: Array[Button] = []
var _button_by_node_id: Dictionary[StringName, Button] = {}
var _bound_settings: Node = null
var _drawer_tween: Tween = null

var _backdrop: ColorRect = null
var _safe_margin: MarginContainer = null
var _drawer_panel: PanelContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _close_button: Button = null
var _atlas_canvas: _AtlasMapCanvas = null
var _scroll_box: ScrollContainer = null
var _hubs_root: VBoxContainer = null


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_hud")
	bind_app_settings()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed(&"ui_cancel", false, true) or (
		InputMap.has_action(&"pause_menu") and event.is_action_pressed(&"pause_menu", false, true)
	):
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		close_drawer(_reduced_motion)


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "V10SceneMapDrawer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_init_default_rooms()
	load_map_config(MAP_CONFIG_PATH)
	_build_tree()
	_rebuild_room_cards()
	_hide_immediately()


func load_map_config(json_path: String = MAP_CONFIG_PATH) -> bool:
	if json_path.is_empty() or not FileAccess.file_exists(json_path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(json_path)
	if raw_text.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed as Dictionary
	var whispers_by_scene: Dictionary[StringName, String] = {}
	var scenes_raw: Variant = data.get("scenes", [])
	if scenes_raw is Array:
		for item: Variant in (scenes_raw as Array):
			if item is Dictionary:
				var sd: Dictionary = item as Dictionary
				var sid: StringName = StringName(String(sd.get("scene_id", "")))
				var whisper: String = String(sd.get("transition_whisper", sd.get("whisper", ""))).strip_edges()
				if sid != &"" and not whisper.is_empty():
					whispers_by_scene[sid] = whisper
				var wbadge: String = String(sd.get("weather_badge", sd.get("weather_whisper", ""))).strip_edges()
				if sid != &"" and not wbadge.is_empty():
					_weather_badges[sid] = wbadge
	for i: int in range(_rooms.size()):
		var room: Dictionary = _rooms[i]
		var sid: StringName = StringName(String(room.get("scene_id", "")))
		if whispers_by_scene.has(sid):
			room["whisper"] = whispers_by_scene[sid]
			_rooms[i] = room
	if _built:
		_rebuild_room_cards()
	return true


func open_drawer(
	current_scene_id: StringName = &"",
	unlocked_scene_ids: Array[StringName] = [],
	reduced_motion: bool = false
) -> void:
	ensure_layout()
	_reduced_motion = reduced_motion or _reduced_motion
	if current_scene_id != &"":
		_current_scene_id = current_scene_id
		_current_node_id = _first_node_id_for_scene(current_scene_id)
		_visited_scenes[current_scene_id] = true
	if not unlocked_scene_ids.is_empty():
		set_unlocked_scenes(unlocked_scene_ids)
	elif _unlocked_scenes.is_empty():
		set_unlocked_scenes([_current_scene_id])

	_rebuild_room_cards()
	_kill_tween()
	_is_open = true
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")

	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_drawer_tween = create_tween()
		_drawer_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		_drawer_tween.tween_property(self, "modulate:a", 1.0, 0.22)

	focus_primary_room()
	drawer_opened.emit()


func close_drawer(reduced_motion: bool = false) -> void:
	ensure_layout()
	if not _is_open and not visible:
		return
	_is_open = false
	_kill_tween()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")

	var use_reduced: bool = reduced_motion or _reduced_motion
	if use_reduced or not is_inside_tree():
		_hide_immediately()
		drawer_closed.emit()
		return

	_drawer_tween = create_tween()
	_drawer_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_drawer_tween.tween_property(self, "modulate:a", 0.0, 0.18)
	_drawer_tween.tween_callback(_on_close_finished)


func set_unlocked_scenes(scene_ids: Array[StringName]) -> void:
	_unlocked_scenes.clear()
	for sid: StringName in scene_ids:
		if sid != &"":
			_unlocked_scenes[sid] = true
	if _current_scene_id != &"":
		_unlocked_scenes[_current_scene_id] = true
	if _built:
		_rebuild_room_cards()


func unlock_scene(scene_id: StringName, mark_new: bool = true) -> void:
	if scene_id == &"":
		return
	_unlocked_scenes[scene_id] = true
	if mark_new and scene_id != _current_scene_id:
		_new_badge_scenes[scene_id] = true
	if _built:
		_rebuild_room_cards()


func set_current_scene(scene_id: StringName) -> void:
	if scene_id == &"":
		return
	_current_scene_id = scene_id
	_current_node_id = _first_node_id_for_scene(scene_id)
	_unlocked_scenes[scene_id] = true
	_visited_scenes[scene_id] = true
	_new_badge_scenes.erase(scene_id)
	if _built:
		_rebuild_room_cards()


func mark_scene_visited(scene_id: StringName) -> void:
	if scene_id == &"":
		return
	_visited_scenes[scene_id] = true
	if _built:
		_rebuild_room_cards()


func set_visited_scenes(scene_ids: Array[StringName]) -> void:
	_visited_scenes.clear()
	for sid: StringName in scene_ids:
		if sid != &"":
			_visited_scenes[sid] = true
	if _current_scene_id != &"":
		_visited_scenes[_current_scene_id] = true
	if _built:
		_rebuild_room_cards()


func is_scene_visited(scene_id: StringName) -> bool:
	return _visited_scenes.has(scene_id) and bool(_visited_scenes[scene_id])


func set_weather_badge(scene_id: StringName, badge_text: String) -> void:
	if scene_id == &"":
		return
	var cleaned: String = badge_text.strip_edges()
	if cleaned.is_empty():
		_weather_badges.erase(scene_id)
	else:
		_weather_badges[scene_id] = cleaned
	if _built:
		_rebuild_room_cards()


func get_weather_badge(scene_id: StringName) -> String:
	if _weather_badges.has(scene_id):
		return _weather_badges[scene_id]
	if DEFAULT_WEATHER_BADGES.has(scene_id):
		return DEFAULT_WEATHER_BADGES[scene_id]
	return "静夜微风"


func get_scene_thumbnail(scene_id: StringName) -> Texture2D:
	return _resolve_scene_thumbnail(scene_id)


func bind_app_settings(settings_node: Node = null) -> void:
	unbind_app_settings()
	var target: Node = settings_node
	if target == null and is_inside_tree():
		target = get_node_or_null("/root/AppSettings")
	if target == null:
		return
	_bound_settings = target
	if target.has_signal(&"settings_updated"):
		if not target.is_connected(&"settings_updated", _on_app_settings_updated):
			target.connect(&"settings_updated", _on_app_settings_updated)
	if target.has_method(&"snapshot"):
		var snap_raw: Variant = target.call(&"snapshot")
		if snap_raw is Dictionary:
			apply_settings(snap_raw as Dictionary)


func unbind_app_settings() -> void:
	if _bound_settings != null and is_instance_valid(_bound_settings):
		if _bound_settings.has_signal(&"settings_updated") and _bound_settings.is_connected(&"settings_updated", _on_app_settings_updated):
			_bound_settings.disconnect(&"settings_updated", _on_app_settings_updated)
	_bound_settings = null


func set_font_scale(scale: float) -> void:
	_font_scale = clampf(scale, 1.0, 1.35)
	if _built:
		_update_header_typography()
		_rebuild_room_cards()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))


func focus_primary_room() -> void:
	if not _built or not visible or not is_inside_tree():
		return
	if _button_by_node_id.has(_current_node_id):
		var cur_btn: Button = _button_by_node_id[_current_node_id]
		if cur_btn != null and not cur_btn.disabled and cur_btn.visible:
			cur_btn.grab_focus()
			return
	for btn: Button in _room_buttons:
		if not btn.disabled and btn.visible:
			btn.grab_focus()
			return
	if _close_button != null:
		_close_button.grab_focus()


func is_drawer_open() -> bool:
	return _is_open


func get_unlocked_room_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for btn: Button in _room_buttons:
		if not btn.disabled:
			out.append(btn)
	return out


func get_drawer_rect() -> Rect2:
	if not _built or not visible or _drawer_panel == null:
		return Rect2()
	return _drawer_panel.get_global_rect()


func prepare_shutdown() -> void:
	_kill_tween()
	unbind_app_settings()
	_thumbnail_cache.clear()
	_is_open = false


func _init_default_rooms() -> void:
	_rooms.clear()
	for entry: Dictionary in DEFAULT_ROOMS:
		_rooms.append(entry.duplicate(true))
	_unlocked_scenes[&"scene_02_apt_night_desk"] = true
	_visited_scenes[&"scene_02_apt_night_desk"] = true


func _resolve_scene_thumbnail(scene_id: StringName) -> Texture2D:
	if scene_id == &"":
		return null
	if _thumbnail_cache.has(scene_id):
		return _thumbnail_cache[scene_id]
	var id_str: String = String(scene_id)
	var candidates: Array[String] = [
		"res://assets/scenes/%s.png" % id_str,
		"res://assets/scenes/v10/%s.png" % id_str,
	]
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				var tex: Texture2D = res as Texture2D
				_thumbnail_cache[scene_id] = tex
				return tex
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				var fallback_tex: ImageTexture = ImageTexture.create_from_image(img)
				_thumbnail_cache[scene_id] = fallback_tex
				return fallback_tex
	return null


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "MapBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	_safe_margin = MarginContainer.new()
	_safe_margin.name = "MapSafeMargin"
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_theme_constant_override("margin_left", 44)
	_safe_margin.add_theme_constant_override("margin_top", 32)
	_safe_margin.add_theme_constant_override("margin_right", 44)
	_safe_margin.add_theme_constant_override("margin_bottom", 32)
	add_child(_safe_margin)

	var align_row: HBoxContainer = HBoxContainer.new()
	align_row.name = "DrawerAlignRow"
	align_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	align_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	align_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	align_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(align_row)

	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "AtlasPaperDrawer"
	_drawer_panel.custom_minimum_size = Vector2(420.0, 342.0)
	_drawer_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_drawer_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drawer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer_panel.add_theme_stylebox_override("panel", _create_paper_style())
	align_row.add_child(_drawer_panel)

	var inner_pad: MarginContainer = MarginContainer.new()
	inner_pad.name = "AtlasPadding"
	inner_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_pad.add_theme_constant_override("margin_left", 16)
	inner_pad.add_theme_constant_override("margin_right", 16)
	inner_pad.add_theme_constant_override("margin_top", 20)
	inner_pad.add_theme_constant_override("margin_bottom", 18)
	_drawer_panel.add_child(inner_pad)

	var main_col: VBoxContainer = VBoxContainer.new()
	main_col.name = "AtlasColumn"
	main_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_col.add_theme_constant_override("separation", 12)
	inner_pad.add_child(main_col)

	# Header: title + quiet close button
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_theme_constant_override("separation", 12)
	main_col.add_child(header_row)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header_row.add_child(title_box)

	_title_label = Label.new()
	_title_label.name = "AtlasTitle"
	_title_label.text = "老楼与街角慢地图"
	_title_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	title_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "AtlasSubtitle"
	_subtitle_label.text = "想去哪一间，慢慢走过去。"
	_subtitle_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	title_box.add_child(_subtitle_label)

	_close_button = Button.new()
	_close_button.name = "CloseAtlasButton"
	_close_button.text = "合上"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.custom_minimum_size = Vector2(76.0, 38.0)
	_close_button.add_theme_stylebox_override("normal", _create_close_style(false))
	_close_button.add_theme_stylebox_override("hover", _create_close_style(true))
	_close_button.add_theme_stylebox_override("pressed", _create_close_style(true))
	_close_button.add_theme_stylebox_override("focus", _create_close_style(true))
	_close_button.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	_close_button.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	_close_button.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	_close_button.pressed.connect(_on_close_button_pressed)
	header_row.add_child(_close_button)

	# Hand-drafted mini neighborhood schematic canvas
	var schematic_frame: PanelContainer = PanelContainer.new()
	schematic_frame.name = "SchematicFrame"
	schematic_frame.custom_minimum_size = Vector2(0.0, 76.0)
	schematic_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	schematic_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	schematic_frame.add_theme_stylebox_override("panel", _create_schematic_style())
	main_col.add_child(schematic_frame)

	_atlas_canvas = _AtlasMapCanvas.new()
	_atlas_canvas.name = "AtlasSchematicCanvas"
	_atlas_canvas.custom_minimum_size = Vector2(0.0, 66.0)
	_atlas_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_atlas_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_atlas_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	schematic_frame.add_child(_atlas_canvas)

	var divider: ColorRect = ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = COLOR_PAPER_BORDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_col.add_child(divider)

	# Scrollable room list (guarantees zero clipping at 1.35x elder scale)
	_scroll_box = ScrollContainer.new()
	_scroll_box.name = "RoomsScroll"
	_scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_box.follow_focus = true
	main_col.add_child(_scroll_box)

	_hubs_root = VBoxContainer.new()
	_hubs_root.name = "HubsList"
	_hubs_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hubs_root.add_theme_constant_override("separation", 14)
	_scroll_box.add_child(_hubs_root)

	_update_header_typography()


func _rebuild_room_cards() -> void:
	if not _built or _hubs_root == null:
		return
	for child: Node in _hubs_root.get_children():
		_hubs_root.remove_child(child)
		child.queue_free()
	_room_buttons.clear()
	_button_by_node_id.clear()

	var hub_order: Array[String] = []
	var hub_titles: Dictionary[String, String] = {}
	var rooms_by_hub: Dictionary[String, Array] = {}
	for room: Dictionary in _rooms:
		var hid: String = String(room.get("hub_id", "hub_default"))
		if not rooms_by_hub.has(hid):
			hub_order.append(hid)
			hub_titles[hid] = String(room.get("hub_title", "老楼"))
			rooms_by_hub[hid] = []
		(rooms_by_hub[hid] as Array).append(room)

	var hub_font_size: int = roundi(float(BASE_HUB_SIZE) * _font_scale)
	var room_font_size: int = roundi(float(BASE_ROOM_SIZE) * _font_scale)
	var whisper_font_size: int = roundi(float(BASE_WHISPER_SIZE) * _font_scale)
	var tag_font_size: int = roundi(float(BASE_TAG_SIZE) * _font_scale)

	var style_idle: StyleBoxFlat = _create_room_card_style(COLOR_CARD_IDLE, false)
	var style_hover: StyleBoxFlat = _create_room_card_style(COLOR_CARD_ACTIVE, true)
	var style_current: StyleBoxFlat = _create_room_card_style(COLOR_CARD_CURRENT, false)
	var style_locked: StyleBoxFlat = _create_room_card_style(COLOR_CARD_LOCKED, false)

	for hid: String in hub_order:
		var hub_box: VBoxContainer = VBoxContainer.new()
		hub_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hub_box.add_theme_constant_override("separation", 6)
		_hubs_root.add_child(hub_box)

		var hub_lbl: Label = Label.new()
		hub_lbl.text = hub_titles[hid]
		hub_lbl.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
		hub_lbl.add_theme_font_size_override("font_size", hub_font_size)
		if _font != null:
			hub_lbl.add_theme_font_override("font", _font)
		hub_box.add_child(hub_lbl)

		var entries: Array = rooms_by_hub[hid] as Array
		for entry_var: Variant in entries:
			var room: Dictionary = entry_var as Dictionary
			var nid: StringName = StringName(String(room.get("node_id", "")))
			var sid: StringName = StringName(String(room.get("scene_id", "")))
			var rtitle: String = String(room.get("title", ""))
			var rwhisper: String = String(room.get("whisper", ""))
			var is_unlocked: bool = _unlocked_scenes.has(sid) and bool(_unlocked_scenes[sid])
			var is_visited: bool = is_scene_visited(sid)
			var is_current: bool = (nid == _current_node_id) or (sid == _current_scene_id and _current_node_id == &"")
			var has_new: bool = is_unlocked and _new_badge_scenes.has(sid) and not is_current

			var btn: Button = Button.new()
			btn.name = "RoomCard_%s" % String(nid)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0.0, roundi(70.0 * lerpf(1.0, _font_scale, 0.42)))
			btn.disabled = not is_unlocked
			btn.focus_mode = Control.FOCUS_ALL if is_unlocked else Control.FOCUS_NONE
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_unlocked else Control.CURSOR_ARROW
			btn.add_theme_stylebox_override("normal", style_current if is_current else style_idle)
			btn.add_theme_stylebox_override("hover", style_hover)
			btn.add_theme_stylebox_override("pressed", style_hover)
			btn.add_theme_stylebox_override("focus", style_hover)
			btn.add_theme_stylebox_override("disabled", style_locked)

			var pad: MarginContainer = MarginContainer.new()
			pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pad.add_theme_constant_override("margin_left", 12)
			pad.add_theme_constant_override("margin_right", 14)
			pad.add_theme_constant_override("margin_top", 8)
			pad.add_theme_constant_override("margin_bottom", 8)
			btn.add_child(pad)

			var row: HBoxContainer = HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 10)
			pad.add_child(row)

			var marker: ColorRect = ColorRect.new()
			marker.name = "FocusBar"
			marker.custom_minimum_size = Vector2(4.0, 34.0)
			marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			marker.color = COLOR_SAGE_CURRENT if is_current else COLOR_BRASS_ACCENT
			marker.modulate.a = 1.0 if is_current else 0.0
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(marker)

			# Live scene thumbnail frame (auto-loaded from res://assets/scenes/ or scenes/v10/)
			var thumb_frame: PanelContainer = PanelContainer.new()
			thumb_frame.name = "ThumbFrame"
			thumb_frame.custom_minimum_size = Vector2(78.0, 46.0)
			thumb_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_frame.add_theme_stylebox_override("panel", _create_thumb_frame_style(is_current, is_visited, is_unlocked))
			row.add_child(thumb_frame)

			var thumb_tex: Texture2D = _resolve_scene_thumbnail(sid)
			var thumb_rect: TextureRect = TextureRect.new()
			thumb_rect.name = "SceneThumbnail"
			thumb_rect.texture = thumb_tex
			thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			thumb_rect.custom_minimum_size = Vector2(74.0, 42.0)
			thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_rect.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_unlocked else Color(0.68, 0.66, 0.62, 0.48)
			thumb_frame.add_child(thumb_rect)

			var text_col: VBoxContainer = VBoxContainer.new()
			text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text_col.add_theme_constant_override("separation", 3)
			row.add_child(text_col)

			var title_line: HBoxContainer = HBoxContainer.new()
			title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_line.add_theme_constant_override("separation", 8)
			text_col.add_child(title_line)

			var name_lbl: Label = Label.new()
			name_lbl.text = rtitle
			name_lbl.add_theme_color_override("font_color", COLOR_INK_PRIMARY if is_unlocked else COLOR_INK_MUTED)
			name_lbl.add_theme_font_size_override("font_size", room_font_size)
			if _font != null:
				name_lbl.add_theme_font_override("font", _font)
			title_line.add_child(name_lbl)

			if is_unlocked:
				var weather_pill: PanelContainer = PanelContainer.new()
				weather_pill.name = "WeatherBadge"
				weather_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				weather_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				weather_pill.add_theme_stylebox_override("panel", _create_weather_badge_style())
				title_line.add_child(weather_pill)

				var weather_lbl: Label = Label.new()
				weather_lbl.text = get_weather_badge(sid)
				weather_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				weather_lbl.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
				weather_lbl.add_theme_font_size_override("font_size", maxi(11, tag_font_size - 1))
				if _font != null:
					weather_lbl.add_theme_font_override("font", _font)
				weather_pill.add_child(weather_lbl)

			var w_lbl: Label = Label.new()
			w_lbl.text = rwhisper if is_unlocked else "还没走到这一步。"
			w_lbl.add_theme_color_override("font_color", COLOR_INK_SECONDARY if is_unlocked else COLOR_INK_MUTED)
			w_lbl.add_theme_font_size_override("font_size", whisper_font_size)
			if _font != null:
				w_lbl.add_theme_font_override("font", _font)
			text_col.add_child(w_lbl)

			var tag_lbl: Label = Label.new()
			tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag_lbl.add_theme_font_size_override("font_size", tag_font_size)
			if _font != null:
				tag_lbl.add_theme_font_override("font", _font)
			if is_current:
				tag_lbl.text = "此刻"
				tag_lbl.add_theme_color_override("font_color", COLOR_SAGE_CURRENT)
			elif has_new:
				tag_lbl.text = "新去处"
				tag_lbl.add_theme_color_override("font_color", COLOR_PERSIMMON_DOT)
			elif is_visited and is_unlocked:
				tag_lbl.text = "回访"
				tag_lbl.add_theme_color_override("font_color", COLOR_BRASS_ACCENT)
			elif is_unlocked:
				tag_lbl.text = "前往"
				tag_lbl.add_theme_color_override("font_color", COLOR_BRASS_ACCENT)
			else:
				tag_lbl.text = "未至"
				tag_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
			row.add_child(tag_lbl)

			if is_unlocked:
				btn.pressed.connect(_on_room_card_pressed.bind(nid, sid))
				btn.focus_entered.connect(_on_room_focus_changed.bind(btn, marker, is_current))
				btn.focus_exited.connect(_on_room_focus_changed.bind(btn, marker, is_current))
				btn.mouse_entered.connect(_on_room_focus_changed.bind(btn, marker, is_current))
				btn.mouse_exited.connect(_on_room_focus_changed.bind(btn, marker, is_current))

			hub_box.add_child(btn)
			_room_buttons.append(btn)
			_button_by_node_id[nid] = btn

	_wire_focus_neighbors()
	_atlas_canvas.set_state(_rooms, _unlocked_scenes, _visited_scenes, _current_node_id)


func _wire_focus_neighbors() -> void:
	var focusable: Array[Button] = get_unlocked_room_buttons()
	var close_path: NodePath = _close_button.get_path()
	if focusable.is_empty():
		_close_button.focus_neighbor_bottom = close_path
		_close_button.focus_neighbor_top = close_path
		return

	var count: int = focusable.size()
	for i: int in range(count):
		var btn: Button = focusable[i]
		var prev_path: NodePath = close_path if i == 0 else focusable[i - 1].get_path()
		var next_path: NodePath = close_path if i == (count - 1) else focusable[i + 1].get_path()
		btn.focus_neighbor_top = prev_path
		btn.focus_neighbor_bottom = next_path
		btn.focus_neighbor_right = close_path
		btn.focus_neighbor_left = close_path

	_close_button.focus_neighbor_bottom = focusable[0].get_path()
	_close_button.focus_neighbor_top = focusable[count - 1].get_path()
	_close_button.focus_neighbor_left = focusable[0].get_path()
	_close_button.focus_neighbor_right = focusable[0].get_path()


func _update_header_typography() -> void:
	if not _built:
		return
	var title_size: int = roundi(float(BASE_TITLE_SIZE) * lerpf(1.0, _font_scale, 0.65))
	var sub_size: int = roundi(float(BASE_WHISPER_SIZE) * _font_scale)
	var close_size: int = roundi(16.0 * _font_scale)
	if _font != null:
		_title_label.add_theme_font_override("font", _font)
		_subtitle_label.add_theme_font_override("font", _font)
		_close_button.add_theme_font_override("font", _font)
	_title_label.add_theme_font_size_override("font_size", title_size)
	_subtitle_label.add_theme_font_size_override("font_size", sub_size)
	_close_button.add_theme_font_size_override("font_size", close_size)

	var vp_w: float = 1280.0
	if is_inside_tree() and get_viewport_rect().size.x > 0.0:
		vp_w = get_viewport_rect().size.x
	var target_w: float = minf(420.0 * lerpf(1.0, _font_scale, 0.50), vp_w - 88.0)
	var target_h: float = 342.0 * lerpf(1.0, _font_scale, 0.5)
	_drawer_panel.custom_minimum_size = Vector2(target_w, target_h)


func _create_thumb_frame_style(is_current: bool, is_visited: bool, is_unlocked: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.80, 0.74, 0.90) if is_unlocked else Color(0.86, 0.83, 0.79, 0.50)
	if is_current:
		sb.border_color = COLOR_SAGE_CURRENT
		sb.set_border_width_all(2)
	elif is_visited and is_unlocked:
		sb.border_color = COLOR_BRASS_ACCENT
		sb.set_border_width_all(2)
	else:
		sb.border_color = COLOR_PAPER_BORDER
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 2.0
	sb.content_margin_right = 2.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


func _create_weather_badge_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.882, 0.847, 0.788, 0.82)
	sb.border_color = Color(0.796, 0.741, 0.655, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	return sb


func _create_paper_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_PAPER_BG
	sb.border_color = COLOR_PAPER_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.05, 0.07, 0.10, 0.30)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(4.0, 4.0)
	return sb


func _create_schematic_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.941, 0.914, 0.859, 1.0)
	sb.border_color = Color(0.835, 0.784, 0.702, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	return sb


func _create_room_card_style(bg: Color, focused: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = COLOR_BRASS_ACCENT if focused else COLOR_PAPER_BORDER
	sb.set_border_width_all(2 if focused else 1)
	sb.set_corner_radius_all(10)
	return sb


func _create_close_style(highlighted: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_CARD_ACTIVE if highlighted else COLOR_CARD_IDLE
	sb.border_color = COLOR_BRASS_ACCENT if highlighted else COLOR_PAPER_BORDER
	sb.set_border_width_all(2 if highlighted else 1)
	sb.set_corner_radius_all(18)
	return sb


func _first_node_id_for_scene(scene_id: StringName) -> StringName:
	for room: Dictionary in _rooms:
		if StringName(String(room.get("scene_id", ""))) == scene_id:
			return StringName(String(room.get("node_id", "")))
	return &""


func _on_room_card_pressed(node_id: StringName, scene_id: StringName) -> void:
	_current_node_id = node_id
	_current_scene_id = scene_id
	_visited_scenes[scene_id] = true
	_new_badge_scenes.erase(scene_id)
	room_node_selected.emit(node_id, scene_id)
	scene_hop_requested.emit(scene_id)
	close_drawer(_reduced_motion)


func _on_room_focus_changed(btn: Button, marker: ColorRect, is_current: bool) -> void:
	var active: bool = btn.has_focus() or btn.is_hovered()
	marker.modulate.a = 1.0 if (active or is_current) else 0.0


func _on_close_button_pressed() -> void:
	close_drawer(_reduced_motion)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close_drawer(_reduced_motion)


func _on_close_finished() -> void:
	_hide_immediately()
	drawer_closed.emit()


func _hide_immediately() -> void:
	if not _built:
		return
	visible = false
	modulate.a = 0.0
	_is_open = false
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _kill_tween() -> void:
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	_drawer_tween = null


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_update_header_typography()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var ml: int = 40
	var mt: int = 28
	var mr: int = 40
	var mb: int = 28
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			ml += ceili((inner.position.x - win.position.x) * units.x)
			mt += ceili((inner.position.y - win.position.y) * units.y)
			mr += ceili((win.end.x - inner.end.x) * units.x)
			mb += ceili((win.end.y - inner.end.y) * units.y)
	_safe_margin.add_theme_constant_override("margin_left", ml)
	_safe_margin.add_theme_constant_override("margin_top", mt)
	_safe_margin.add_theme_constant_override("margin_right", mr)
	_safe_margin.add_theme_constant_override("margin_bottom", mb)


class _AtlasMapCanvas:
	extends Control

	var _rooms: Array[Dictionary] = []
	var _unlocked: Dictionary[StringName, bool] = {}
	var _visited: Dictionary[StringName, bool] = {}
	var _current_node_id: StringName = &""

	func set_state(
		rooms: Array[Dictionary],
		unlocked: Dictionary[StringName, bool],
		visited: Dictionary[StringName, bool],
		current_node_id: StringName
	) -> void:
		_rooms = rooms
		_unlocked = unlocked
		_visited = visited
		_current_node_id = current_node_id
		queue_redraw()

	func _draw() -> void:
		if _rooms.is_empty() or size.x < 10.0 or size.y < 10.0:
			return
		var line_muted: Color = Color(0.68, 0.63, 0.56, 0.45)
		var line_warm: Color = Color(0.824, 0.541, 0.235, 0.72)

		# Connect sequential rooms within hubs and vertical stairwell links
		var prev_hub: String = ""
		var prev_pos: Vector2 = Vector2.ZERO
		var prev_unlocked: bool = false
		for room: Dictionary in _rooms:
			var pos: Vector2 = _to_px(room.get("map_pos", Vector2(0.5, 0.5)) as Vector2)
			var sid: StringName = StringName(String(room.get("scene_id", "")))
			var is_un: bool = _unlocked.has(sid) and bool(_unlocked[sid])
			var hid: String = String(room.get("hub_id", ""))
			if hid == prev_hub and prev_pos != Vector2.ZERO:
				draw_line(prev_pos, pos, line_warm if (is_un and prev_unlocked) else line_muted, 1.8, true)
			prev_hub = hid
			prev_pos = pos
			prev_unlocked = is_un

		# Vertical stair connector between apartment and street corner
		if _rooms.size() >= 7:
			var p_desk: Vector2 = _to_px(_rooms[0].get("map_pos", Vector2(0.18, 0.26)) as Vector2)
			var p_hall: Vector2 = _to_px(_rooms[3].get("map_pos", Vector2(0.18, 0.56)) as Vector2)
			var p_dusk: Vector2 = _to_px(_rooms[6].get("map_pos", Vector2(0.24, 0.84)) as Vector2)
			draw_dashed_line(p_desk, p_hall, line_muted, 1.4, 4.0)
			draw_dashed_line(p_hall, p_dusk, line_muted, 1.4, 4.0)

		# Draw room nodes with visited golden glow rings and current sage ring
		for room: Dictionary in _rooms:
			var pos: Vector2 = _to_px(room.get("map_pos", Vector2(0.5, 0.5)) as Vector2)
			var nid: StringName = StringName(String(room.get("node_id", "")))
			var sid: StringName = StringName(String(room.get("scene_id", "")))
			var is_un: bool = _unlocked.has(sid) and bool(_unlocked[sid])
			var is_vis: bool = _visited.has(sid) and bool(_visited[sid])
			var is_cur: bool = (nid == _current_node_id)
			if is_cur:
				draw_circle(pos, 11.0, Color(0.380, 0.545, 0.369, 0.16))
				draw_arc(pos, 9.0, 0.0, TAU, 24, Color(0.380, 0.545, 0.369, 0.65), 1.8, true)
				draw_circle(pos, 5.2, Color(0.380, 0.545, 0.369, 1.0))
			elif is_vis and is_un:
				draw_circle(pos, 10.0, Color(0.949, 0.714, 0.427, 0.20))
				draw_arc(pos, 8.2, 0.0, TAU, 24, Color(0.824, 0.541, 0.235, 0.78), 1.6, true)
				draw_circle(pos, 4.6, Color(0.824, 0.541, 0.235, 1.0))
			elif is_un:
				draw_circle(pos, 4.2, Color(0.824, 0.541, 0.235, 0.82))
			else:
				draw_arc(pos, 4.0, 0.0, TAU, 16, Color(0.58, 0.54, 0.49, 0.65), 1.4, true)

	func _to_px(norm: Vector2) -> Vector2:
		return Vector2(
			lerpf(18.0, size.x - 18.0, clampf(norm.x, 0.0, 1.0)),
			lerpf(14.0, size.y - 14.0, clampf(norm.y, 0.0, 1.0))
		)
