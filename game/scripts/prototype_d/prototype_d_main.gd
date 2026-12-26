class_name PrototypeDMain
extends Node3D

## 《留一颗给明早》（Prototype D）主控与双轨状态机。
## 通过 ResourceLoader.exists + load 动态接入并行开发的 3D 兄弟脚本：
##   - HeartResourceCursor3D (res://scripts/prototype_d/heart_resource_cursor.gd)
##   - DeskWorld3D           (res://scripts/prototype_d/desk_world_3d.gd)
##   - WordPuzzleBoard3D     (res://scripts/prototype_d/word_puzzle_board.gd)
## 当兄弟脚本尚未合流时，状态机与暖纸 HUD 仍可独立运行并接受 headless 逻辑验证。

signal state_changed(summary: Dictionary)
signal ending_reached(ending_id: StringName, summary: Dictionary)

const CURSOR_SCRIPT_PATH: String = "res://scripts/prototype_d/heart_resource_cursor.gd"
const WORLD_SCRIPT_PATH: String = "res://scripts/prototype_d/desk_world_3d.gd"
const BOARD_SCRIPT_PATH: String = "res://scripts/prototype_d/word_puzzle_board.gd"
const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"

const INITIAL_ENERGY: int = 42
const MIN_SAVE_ENERGY: int = 14
const RADIANT_SAVE_ENERGY: int = 16
const WEDGE_COST: int = 6

const MORPH_CYLINDER: int = 0
const MORPH_PEN: int = 1
const MORPH_WEDGE: int = 2
const MORPH_SEAL: int = 3

const WEDGE_TAG: int = 201
const SEAL_TAG: int = 301

const STRIKE_PROGRESS_RATE: float = 1.65
const WEDGE_PROGRESS_RATE: float = 1.35
const SEAL_PROGRESS_RATE: float = 1.15
const STAMP_INTERVAL: float = 0.14

const LOVE_GROWTH_TABLE: Array[float] = [0.72, 0.88, 1.04, 1.18, 1.32]
const LOVE_HEART_COUNT_TABLE: Array[int] = [20, 28, 36, 44, 54]
const WARM_ENDING_GROWTH: float = 1.28
const BURNOUT_GROWTH: float = 0.68

const PHASE_NIGHT: StringName = &"night"
const PHASE_MORNING_WARM: StringName = &"morning_warm"
const PHASE_MORNING_RADIANT: StringName = &"morning_radiant"
const PHASE_MORNING_BURNOUT: StringName = &"morning_burnout"

const ENDING_NONE: StringName = &""
const ENDING_SAVED_WARMTH: StringName = &"SAVED_WARMTH"
const ENDING_SAVED_RADIANT: StringName = &"SAVED_RADIANT"
const ENDING_BURNOUT: StringName = &"BURNOUT"

const STRIKE_ORDER: Array[StringName] = [
	&"strike_food",
	&"strike_lamp",
	&"strike_phone",
	&"strike_trap",
]

const STRIKE_META: Dictionary = {
	&"strike_food": {
		"cost": 10,
		"label": "随便应付",
		"truth": "先喝热的",
		"prop_target": &"warm_mug",
		"is_care": true,
		"tag": 101,
		"sfx": &"mug",
		"verb_effect": "热起茶杯并让红光标长大",
		"fallback_pos": Vector3(-1.35, 0.08, -0.35),
	},
	&"strike_lamp": {
		"cost": 10,
		"label": "今晚算了",
		"truth": "把灯按亮",
		"prop_target": &"desk_lamp",
		"is_care": true,
		"tag": 102,
		"sfx": &"lamp",
		"verb_effect": "点亮暖灯并让红光标长大",
		"fallback_pos": Vector3(-0.35, 0.08, -0.78),
	},
	&"strike_phone": {
		"cost": 12,
		"label": "还得回消息",
		"truth": "先关静音",
		"prop_target": &"buzz_phone",
		"is_care": true,
		"tag": 103,
		"sfx": &"phone",
		"verb_effect": "翻扣静音并让红光标长大",
		"fallback_pos": Vector3(0.45, 0.08, -0.45),
	},
	&"strike_trap": {
		"cost": 14,
		"label": "明天肯定搞砸",
		"truth": "别替明天透支",
		"prop_target": &"",
		"is_care": false,
		"tag": 104,
		"sfx": &"paper",
		"verb_effect": "消耗很大，但心不会更暖",
		"fallback_pos": Vector3(-0.35, 0.08, 0.65),
	},
}

const SFX_PATHS: Dictionary = {
	&"paper": "res://assets/audio/sfx/sfx_paper_rustle.ogg",
	&"stamp": "res://assets/audio/sfx/sfx_paper_fold_stamp.ogg",
	&"lamp": "res://assets/audio/sfx/sfx_lamp_click.ogg",
	&"mug": "res://assets/audio/sfx/sfx_ceramic_tap.ogg",
	&"phone": "res://assets/audio/sfx/sfx_phone_flip_wood.ogg",
	&"wedge": "res://assets/audio/sfx/sfx_switch_click.ogg",
	&"pour": "res://assets/audio/sfx/sfx_water_pour.ogg",
}

const COLOR_PAPER_BG: Color = Color(0.965, 0.935, 0.875, 0.92)
const COLOR_PAPER_BORDER: Color = Color(0.73, 0.62, 0.51, 0.62)
const COLOR_INK: Color = Color(0.22, 0.16, 0.13, 0.96)
const COLOR_INK_MUTED: Color = Color(0.42, 0.33, 0.28, 0.92)
const COLOR_HEART_RED: Color = Color(0.77, 0.24, 0.23, 1.0)
const COLOR_ALERT_AMBER: Color = Color(0.78, 0.36, 0.12, 1.0)
const COLOR_MORNING_GOLD: Color = Color(0.76, 0.52, 0.14, 1.0)

# --- 双轨核心状态 ---
var night_energy: int = INITIAL_ENERGY
var love_level: int = 0
var love_growth: float = LOVE_GROWTH_TABLE[0]
var ending: StringName = ENDING_NONE
var phase: StringName = PHASE_NIGHT

var _completed_strikes: Dictionary = {}
var _committed_truths: Array[String] = []
var _cared_count: int = 0
var _trap_triggered: bool = false
var _wedge_completed: bool = false
var _saved_energy: int = 0
var _seal_progress: float = 0.0
var _active_tag: int = 0
var _stamp_cooldown: float = 0.0
var _ending_note: String = ""
var _current_hint: String = ""
var _pointer_screen_pos: Vector2 = Vector2(640.0, 360.0)
var _pointer_pressed: bool = false
var _pointer_active: bool = false
var _is_shutting_down: bool = false
var _elapsed_time: float = 0.0

# --- 动态挂载的 3D 兄弟节点 ---
var _world: Node3D = null
var _board: Node3D = null
var _cursor: Node3D = null
var _camera: Camera3D = null

# --- 暖纸手账极简 HUD ---
var _hud_layer: CanvasLayer = null
var _top_capsule: PanelContainer = null
var _top_label: Label = null
var _hint_capsule: PanelContainer = null
var _hint_label: Label = null
var _ending_card: PanelContainer = null
var _ending_title_label: Label = null
var _ending_body_label: Label = null
var _ending_stats_label: Label = null
var _retry_button: Button = null
var _font: Font = null

# --- 轻量拟音（零人声） ---
var _sfx_streams: Dictionary = {}
var _sfx_player: AudioStreamPlayer = null


func _ready() -> void:
	_load_font()
	_init_audio()
	_instantiate_sibling_nodes()
	_build_hud()
	reset_run()


func _process(delta: float) -> void:
	if _is_shutting_down:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	_elapsed_time += dt
	if _pointer_active and ending == ENDING_NONE:
		apply_mouse_ray(_pointer_screen_pos, _pointer_pressed, dt)
	if _world != null and _world.has_method("step_world"):
		_world.call("step_world", dt)
	if _board != null and _board.has_method("step_board"):
		_board.call("step_board", dt)
	if _cursor != null and _cursor.has_method("step_visuals"):
		_cursor.call("step_visuals", dt)


func _input(event: InputEvent) -> void:
	if _is_shutting_down:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_pointer_screen_pos = mm.position
		_pointer_active = true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_pointer_screen_pos = mb.position
			_pointer_pressed = mb.pressed
			_pointer_active = true
			if not mb.pressed:
				_handle_pointer_release()
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_R and ending != ENDING_NONE:
			reset_run()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _init_audio() -> void:
	var bus_name: StringName = &"Master"
	if AudioServer.get_bus_index(&"SFX") >= 0:
		bus_name = &"SFX"
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "FoleyPlayer"
	_sfx_player.bus = bus_name
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

	for key_var: Variant in SFX_PATHS.keys():
		var key: StringName = key_var as StringName
		var path: String = String(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			var stream_res: Resource = load(path)
			if stream_res is AudioStream:
				_sfx_streams[key] = stream_res as AudioStream


func _play_sfx(key: StringName, volume_offset_db: float = 0.0) -> void:
	if _sfx_player == null or DisplayServer.get_name() == "headless":
		return
	if not _sfx_streams.has(key):
		return
	var stream: AudioStream = _sfx_streams[key] as AudioStream
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.volume_db = -10.0 + volume_offset_db
	_sfx_player.play()


func _instantiate_sibling_nodes() -> void:
	_world = _try_create_node3d(WORLD_SCRIPT_PATH, "DeskWorld3D")
	if _world != null:
		add_child(_world)
		if _world.has_method("get_camera"):
			var cam_var: Variant = _world.call("get_camera")
			if cam_var is Camera3D:
				_camera = cam_var as Camera3D

	_board = _try_create_node3d(BOARD_SCRIPT_PATH, "WordPuzzleBoard3D")
	if _board != null:
		add_child(_board)

	_cursor = _try_create_node3d(CURSOR_SCRIPT_PATH, "HeartResourceCursor3D")
	if _cursor != null:
		add_child(_cursor)


func _try_create_node3d(script_path: String, node_name: String) -> Node3D:
	if not ResourceLoader.exists(script_path):
		return null
	var res: Resource = load(script_path)
	if not (res is Script):
		return null
	var script_obj: Script = res as Script
	if not script_obj.can_instantiate():
		return null
	var inst: Object = script_obj.new()
	if inst is Node3D:
		var node: Node3D = inst as Node3D
		node.name = node_name
		return node
	if inst is Node:
		(inst as Node).free()
	return null


func _make_paper_style(bg: Color, border: Color, corner_radius: int = 16, border_width: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.14, 0.09, 0.07, 0.16)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _apply_font(ctrl: Control, font_size: int, color: Color) -> void:
	if _font != null:
		ctrl.add_theme_font_override("font", _font)
	ctrl.add_theme_font_size_override("font_size", font_size)
	ctrl.add_theme_color_override("font_color", color)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "WarmPaperHUD"
	_hud_layer.layer = 20
	add_child(_hud_layer)

	var root_ctrl: Control = Control.new()
	root_ctrl.name = "HUDRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root_ctrl)

	# 顶部居中暖纸胶囊
	_top_capsule = PanelContainer.new()
	_top_capsule.name = "TopStatusCapsule"
	_top_capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_capsule.add_theme_stylebox_override("panel", _make_paper_style(COLOR_PAPER_BG, COLOR_PAPER_BORDER, 20, 1))
	_top_capsule.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_capsule.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_top_capsule.offset_top = 12.0
	_top_capsule.offset_bottom = 50.0
	root_ctrl.add_child(_top_capsule)

	_top_label = Label.new()
	_top_label.name = "TopStatusLabel"
	_top_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(_top_label, 16, COLOR_INK)
	_top_capsule.add_child(_top_label)

	# 底部单行动态动词提示
	_hint_capsule = PanelContainer.new()
	_hint_capsule.name = "BottomHintCapsule"
	_hint_capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_capsule.add_theme_stylebox_override(
		"panel",
		_make_paper_style(Color(0.965, 0.935, 0.875, 0.88), COLOR_PAPER_BORDER, 14, 1)
	)
	_hint_capsule.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_capsule.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_capsule.offset_bottom = -20.0
	_hint_capsule.offset_top = -58.0
	root_ctrl.add_child(_hint_capsule)

	_hint_label = Label.new()
	_hint_label.name = "BottomHintLabel"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(_hint_label, 15, COLOR_INK)
	_hint_capsule.add_child(_hint_label)

	# 结局总结暖纸卡（偏下方，绝不遮挡晴朗晨光桌面和长大的红光标）
	_ending_card = PanelContainer.new()
	_ending_card.name = "EndingSummaryCard"
	_ending_card.visible = false
	_ending_card.add_theme_stylebox_override("panel", _make_paper_style(Color(0.98, 0.955, 0.905, 0.94), COLOR_PAPER_BORDER, 18, 2))
	_ending_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ending_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ending_card.offset_left = -360.0
	_ending_card.offset_right = 360.0
	_ending_card.offset_bottom = -14.0
	_ending_card.offset_top = -140.0
	root_ctrl.add_child(_ending_card)

	var card_row: HBoxContainer = HBoxContainer.new()
	card_row.add_theme_constant_override("separation", 20)
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_ending_card.add_child(card_row)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 5)
	card_row.add_child(text_col)

	_ending_title_label = Label.new()
	_ending_title_label.name = "EndingTitle"
	_apply_font(_ending_title_label, 21, COLOR_HEART_RED)
	text_col.add_child(_ending_title_label)

	_ending_body_label = Label.new()
	_ending_body_label.name = "EndingBody"
	_ending_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_ending_body_label, 14, COLOR_INK)
	text_col.add_child(_ending_body_label)

	_ending_stats_label = Label.new()
	_ending_stats_label.name = "EndingStats"
	_apply_font(_ending_stats_label, 13, COLOR_INK_MUTED)
	text_col.add_child(_ending_stats_label)

	_retry_button = Button.new()
	_retry_button.name = "RetryButton"
	_retry_button.text = "再试一次"
	_retry_button.custom_minimum_size = Vector2(118.0, 46.0)
	_retry_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_retry_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var btn_normal: StyleBoxFlat = _make_paper_style(COLOR_HEART_RED, Color(0.62, 0.16, 0.16, 0.9), 12, 1)
	var btn_hover: StyleBoxFlat = _make_paper_style(Color(0.84, 0.29, 0.27, 1.0), Color(0.62, 0.16, 0.16, 1.0), 12, 1)
	_retry_button.add_theme_stylebox_override("normal", btn_normal)
	_retry_button.add_theme_stylebox_override("hover", btn_hover)
	_retry_button.add_theme_stylebox_override("pressed", btn_hover)
	_apply_font(_retry_button, 16, Color(0.99, 0.96, 0.92, 1.0))
	_retry_button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.94, 1.0))
	_retry_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.98, 0.94, 1.0))
	_retry_button.pressed.connect(reset_run)
	card_row.add_child(_retry_button)


func reset_run() -> void:
	night_energy = INITIAL_ENERGY
	love_level = 0
	love_growth = LOVE_GROWTH_TABLE[0]
	ending = ENDING_NONE
	phase = PHASE_NIGHT

	_completed_strikes.clear()
	_committed_truths.clear()
	_cared_count = 0
	_trap_triggered = false
	_wedge_completed = false
	_saved_energy = 0
	_seal_progress = 0.0
	_active_tag = 0
	_stamp_cooldown = 0.0
	_ending_note = ""
	_pointer_pressed = false

	if _board != null and _board.has_method("reset_board"):
		_board.call("reset_board")

	if _world != null:
		if _world.has_method("set_lamp_lit"):
			_world.call("set_lamp_lit", false)
		if _world.has_method("set_mug_steaming"):
			_world.call("set_mug_steaming", false)
		if _world.has_method("set_phone_muted"):
			_world.call("set_phone_muted", false)
		if _world.has_method("set_tomorrow_box_unlocked"):
			_world.call("set_tomorrow_box_unlocked", false)
		if _world.has_method("set_day_phase"):
			_world.call("set_day_phase", PHASE_NIGHT)

	if _cursor != null:
		_clear_all_stamps()
		if _cursor.has_method("set_love_progress"):
			_cursor.call("set_love_progress", love_level, love_growth)
		if _cursor.has_method("set_morph_state"):
			_cursor.call("set_morph_state", MORPH_CYLINDER)
		if _cursor.has_method("snap_to_world_pos"):
			_cursor.call("snap_to_world_pos", Vector3(-0.95, 0.24, 0.25))

	if _ending_card != null:
		_ending_card.visible = false
	if _hint_capsule != null:
		_hint_capsule.visible = true

	_set_hint("按住左键，用红笔横划掉发光的假话「随便应付」")
	_refresh_hud()
	state_changed.emit(get_state_summary())


func _clear_all_stamps() -> void:
	if _cursor == null or not _cursor.has_method("clear_stamps_for_tag"):
		return
	for sid: StringName in STRIKE_ORDER:
		var meta: Dictionary = STRIKE_META[sid] as Dictionary
		_cursor.call("clear_stamps_for_tag", int(meta["tag"]))
	_cursor.call("clear_stamps_for_tag", WEDGE_TAG)
	_cursor.call("clear_stamps_for_tag", SEAL_TAG)


func _clear_stamps_for_tag(tag: int) -> void:
	if _cursor != null and tag > 0 and _cursor.has_method("clear_stamps_for_tag"):
		_cursor.call("clear_stamps_for_tag", tag)


func _spawn_stamp(world_pos: Vector3, tag: int) -> void:
	if _cursor != null and _cursor.has_method("spawn_heart_stamp"):
		_cursor.call("spawn_heart_stamp", world_pos, tag)


func _sync_cursor_love() -> void:
	if _cursor != null and _cursor.has_method("set_love_progress"):
		_cursor.call("set_love_progress", love_level, love_growth)


func _set_cursor_morph(state: int) -> void:
	if _cursor != null and _cursor.has_method("set_morph_state"):
		_cursor.call("set_morph_state", state)


func _get_prop_pos(prop_id: StringName, fallback: Vector3) -> Vector3:
	if _world != null and prop_id != &"" and _world.has_method("get_prop_world_pos"):
		var pos_var: Variant = _world.call("get_prop_world_pos", prop_id)
		if pos_var is Vector3:
			return pos_var as Vector3
	return fallback


func _get_tomorrow_box_pos() -> Vector3:
	if _world != null and _world.has_method("get_tomorrow_box_pos"):
		var pos_var: Variant = _world.call("get_tomorrow_box_pos")
		if pos_var is Vector3:
			return pos_var as Vector3
	return Vector3(1.65, 0.25, -0.15)


func _get_card_pos(id: StringName, fallback: Vector3) -> Vector3:
	if _board != null and _board.has_method("get_card_world_pos"):
		var pos_var: Variant = _board.call("get_card_world_pos", id)
		if pos_var is Vector3:
			return pos_var as Vector3
	return fallback


func _get_strike_meta(id: StringName) -> Dictionary:
	if STRIKE_META.has(id):
		return STRIKE_META[id] as Dictionary
	return {}


func _apply_strike_completion(id: StringName, board_res: Dictionary = {}) -> Dictionary:
	var meta: Dictionary = _get_strike_meta(id)
	if meta.is_empty():
		return {"ok": false, "reason": "unknown_strike"}
	if bool(_completed_strikes.get(id, false)):
		return {"ok": false, "reason": "already_completed"}

	var cost: int = int(board_res.get("cost", meta["cost"]))
	var truth_text: String = String(board_res.get("truth_text", meta["truth"]))
	var prop_target: StringName = StringName(board_res.get("prop_target", meta["prop_target"]))
	var is_care: bool = bool(meta["is_care"])
	var tag: int = int(meta["tag"])
	var card_pos: Vector3 = _get_card_pos(id, meta["fallback_pos"] as Vector3)
	if board_res.has("world_pos") and board_res["world_pos"] is Vector3:
		card_pos = board_res["world_pos"] as Vector3

	_completed_strikes[id] = true
	night_energy = maxi(0, night_energy - cost)
	_clear_stamps_for_tag(tag)

	if is_care:
		_cared_count += 1
		if not _committed_truths.has(truth_text):
			_committed_truths.append(truth_text)
		love_level = mini(3, love_level + 1)
		love_growth = LOVE_GROWTH_TABLE[love_level]
		_sync_cursor_love()

		var prop_pos: Vector3 = _get_prop_pos(prop_target, card_pos + Vector3(0.0, 0.25, -0.35))
		_trigger_world_prop(prop_target, true)
		if _cursor != null:
			if _cursor.has_method("launch_hearts_to"):
				_cursor.call("launch_hearts_to", card_pos + Vector3(0.0, 0.14, 0.0), prop_pos, 6)
			if _cursor.has_method("absorb_love_from"):
				_cursor.call("absorb_love_from", prop_pos, 8)
		_play_sfx(meta["sfx"] as StringName)
		_set_hint("已翻出「%s」，爱意回流 Lv.%d · 剩余余力 %d" % [truth_text, love_level, night_energy])
	else:
		_trap_triggered = true
		_play_sfx(&"paper", -2.0)
		_set_hint("消耗了 %d 余力，但心没有更暖——别被焦虑牵着全划完" % cost)

	if night_energy < MIN_SAVE_ENERGY and ending == ENDING_NONE:
		_set_hint("余力不足 %d，明早保温盒将无法留满！（当前 %d）" % [MIN_SAVE_ENERGY, night_energy])

	_set_cursor_morph(MORPH_CYLINDER)
	_refresh_hud()
	var summary: Dictionary = get_state_summary()
	state_changed.emit(summary)
	return {"ok": true, "id": id, "cost": cost, "truth_text": truth_text, "summary": summary}


func _trigger_world_prop(prop_target: StringName, active: bool) -> void:
	if _world == null:
		return
	if prop_target == &"warm_mug" and _world.has_method("set_mug_steaming"):
		_world.call("set_mug_steaming", active)
	elif prop_target == &"desk_lamp" and _world.has_method("set_lamp_lit"):
		_world.call("set_lamp_lit", active)
	elif prop_target == &"buzz_phone" and _world.has_method("set_phone_muted"):
		_world.call("set_phone_muted", active)


func _apply_wedge_completion(board_res: Dictionary = {}) -> Dictionary:
	if _wedge_completed:
		return {"ok": false, "reason": "already_completed"}

	var cost: int = int(board_res.get("cost", WEDGE_COST))
	var truth_text: String = String(board_res.get("truth_text", "留一份"))
	_wedge_completed = true
	night_energy = maxi(0, night_energy - cost)
	_clear_stamps_for_tag(WEDGE_TAG)

	if not _committed_truths.has(truth_text):
		_committed_truths.append(truth_text)

	love_level = mini(3, love_level + 1)
	love_growth = LOVE_GROWTH_TABLE[love_level]
	_sync_cursor_love()

	var box_pos: Vector3 = _get_tomorrow_box_pos()
	if _world != null and _world.has_method("set_tomorrow_box_unlocked"):
		_world.call("set_tomorrow_box_unlocked", true)
	if _cursor != null:
		if _cursor.has_method("launch_hearts_to"):
			var wedge_pos: Vector3 = _get_card_pos(&"wedge_tomorrow", Vector3(0.15, 0.14, 0.25))
			_cursor.call("launch_hearts_to", wedge_pos, box_pos, 5)
		if _cursor.has_method("absorb_love_from"):
			_cursor.call("absorb_love_from", box_pos, 6)

	_play_sfx(&"wedge")
	_set_cursor_morph(MORPH_CYLINDER)
	if night_energy < MIN_SAVE_ENERGY:
		_set_hint("已展开「%s」，但余力仅剩 %d（不足 14），明早保温盒将无法留满" % [truth_text, night_energy])
	else:
		_set_hint("已展开「%s」解锁明早保温盒！移至右侧并按住封存余温（%d 余力）" % [truth_text, night_energy])

	_refresh_hud()
	var summary: Dictionary = get_state_summary()
	state_changed.emit(summary)
	return {"ok": true, "cost": cost, "truth_text": truth_text, "summary": summary}


func seal_tomorrow_box() -> Dictionary:
	if ending != ENDING_NONE:
		return {"ok": false, "reason": "already_sealed", "ending": ending}

	_clear_stamps_for_tag(SEAL_TAG)
	_seal_progress = 1.0
	var box_pos: Vector3 = _get_tomorrow_box_pos()

	if _wedge_completed and _cared_count >= 2 and night_energy >= RADIANT_SAVE_ENERGY:
		ending = ENDING_SAVED_RADIANT
		phase = PHASE_MORNING_RADIANT
		love_level = 4
		love_growth = LOVE_GROWTH_TABLE[4]
		_saved_energy = night_energy
		_ending_note = _compose_morning_note(true)
	elif _wedge_completed and _cared_count >= 1 and night_energy >= MIN_SAVE_ENERGY:
		ending = ENDING_SAVED_WARMTH
		phase = PHASE_MORNING_WARM
		love_level = 4
		love_growth = WARM_ENDING_GROWTH
		_saved_energy = night_energy
		_ending_note = _compose_morning_note(false)
	else:
		ending = ENDING_BURNOUT
		phase = PHASE_MORNING_BURNOUT
		love_level = 0
		love_growth = BURNOUT_GROWTH
		_saved_energy = 0
		_ending_note = "昨晚把余力都耗尽了，明早保温盒是空的。"

	_sync_cursor_love()
	_set_cursor_morph(MORPH_SEAL if ending != ENDING_BURNOUT else MORPH_CYLINDER)

	if _world != null:
		if _world.has_method("set_tomorrow_box_sealed"):
			_world.call("set_tomorrow_box_sealed", _saved_energy, _ending_note)
		if _world.has_method("set_day_phase"):
			_world.call("set_day_phase", phase)

	if ending != ENDING_BURNOUT:
		if _cursor != null and _cursor.has_method("absorb_love_from"):
			_cursor.call("absorb_love_from", box_pos, 14)
		_play_sfx(&"stamp")
	else:
		_play_sfx(&"paper", -3.0)

	_show_ending_card()
	_refresh_hud()
	var summary: Dictionary = get_state_summary()
	state_changed.emit(summary)
	ending_reached.emit(ending, summary)
	return summary


func _compose_morning_note(is_radiant: bool) -> String:
	var kept: Array[String] = []
	for t: String in _committed_truths:
		if t != "留一份":
			kept.append(t)
	if kept.is_empty():
		return "给明早留了一颗温热。"
	var joined: String = "\n".join(kept)
	if is_radiant:
		return "%s\n余温 ♥%d" % [joined, _saved_energy]
	return "%s\n余温 ♥%d" % [joined, _saved_energy]


func force_complete_strike(id: StringName) -> Dictionary:
	var board_res: Dictionary = {}
	if _board != null and _board.has_method("advance_strike"):
		var res_var: Variant = _board.call("advance_strike", id, 2.0)
		if res_var is Dictionary:
			board_res = res_var as Dictionary
	return _apply_strike_completion(id, board_res)


func force_complete_wedge() -> Dictionary:
	var board_res: Dictionary = {}
	if _board != null and _board.has_method("advance_wedge"):
		var res_var: Variant = _board.call("advance_wedge", 2.0)
		if res_var is Dictionary:
			board_res = res_var as Dictionary
	return _apply_wedge_completion(board_res)


func force_seal_tomorrow() -> Dictionary:
	return seal_tomorrow_box()


func preview_strike_progress(id: StringName, delta_progress: float) -> Dictionary:
	var meta: Dictionary = _get_strike_meta(id)
	if meta.is_empty():
		return {}
	var res: Dictionary = {}
	if _board != null and _board.has_method("advance_strike"):
		var res_var: Variant = _board.call("advance_strike", id, delta_progress)
		if res_var is Dictionary:
			res = res_var as Dictionary
	var target_pos: Vector3 = _get_card_pos(id, meta["fallback_pos"] as Vector3)
	if res.has("world_pos") and res["world_pos"] is Vector3:
		target_pos = res["world_pos"] as Vector3
	set_cursor_visual_mode(MORPH_PEN, target_pos + Vector3(0.08, 0.16, 0.04))
	var tag: int = int(meta["tag"])
	_spawn_stamp(target_pos + Vector3(-0.22, 0.04, 0.0), tag)
	_spawn_stamp(target_pos + Vector3(0.02, 0.04, 0.01), tag)
	_spawn_stamp(target_pos + Vector3(0.24, 0.04, -0.01), tag)
	_set_hint("按住横划「%s」(-%d 余力) → 翻出「%s」，%s" % [
		String(meta["label"]),
		int(meta["cost"]),
		String(meta["truth"]),
		String(meta["verb_effect"]),
	])
	return res


func preview_wedge_progress(delta_progress: float) -> Dictionary:
	var res: Dictionary = {}
	if _board != null and _board.has_method("advance_wedge"):
		var res_var: Variant = _board.call("advance_wedge", delta_progress)
		if res_var is Dictionary:
			res = res_var as Dictionary
	var wedge_pos: Vector3 = _get_card_pos(&"wedge_tomorrow", Vector3(0.0, 0.08, 0.2))
	if res.has("world_pos") and res["world_pos"] is Vector3:
		wedge_pos = res["world_pos"] as Vector3
	set_cursor_visual_mode(MORPH_WEDGE, wedge_pos + Vector3(0.0, 0.18, 0.02))
	_spawn_stamp(wedge_pos + Vector3(0.0, 0.04, -0.08), WEDGE_TAG)
	_spawn_stamp(wedge_pos + Vector3(0.0, 0.04, 0.08), WEDGE_TAG)
	_set_hint("按住撑开「今晚 | 明天」(-%d 余力) → 展开「留一份」，解锁明早保温盒" % WEDGE_COST)
	return res


func preview_seal_pose(progress: float) -> void:
	_seal_progress = clampf(progress, 0.0, 1.0)
	var box_pos: Vector3 = _get_tomorrow_box_pos()
	set_cursor_visual_mode(MORPH_SEAL, box_pos + Vector3(-0.42, 0.42, -0.32))
	_spawn_stamp(box_pos + Vector3(-0.08, 0.12, 0.05), SEAL_TAG)
	_spawn_stamp(box_pos + Vector3(0.08, 0.12, -0.02), SEAL_TAG)
	if _cursor != null and _cursor.has_method("launch_hearts_to"):
		_cursor.call("launch_hearts_to", box_pos + Vector3(-0.45, 0.36, 0.12), box_pos + Vector3(0.0, 0.12, 0.0), 8)
	_set_hint("正在封存 %d 余力进明早保温盒 → 松开/封满翻转至晴晨 07:30" % night_energy)


func set_cursor_visual_mode(morph_state: int, world_pos: Vector3) -> void:
	_set_cursor_morph(morph_state)
	if _cursor != null and _cursor.has_method("snap_to_world_pos"):
		_cursor.call("snap_to_world_pos", world_pos)


func apply_mouse_ray(screen_pos: Vector2, pressed: bool, delta: float) -> void:
	if ending != ENDING_NONE or _world == null or _camera == null:
		return
	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
	var desk_plane: Plane = Plane(Vector3.UP, 0.0)
	var hit_var: Variant = desk_plane.intersects_ray(ray_origin, ray_dir)
	if not (hit_var is Vector3):
		return
	var hit_pos: Vector3 = hit_var as Vector3
	var xz: Vector2 = Vector2(hit_pos.x, hit_pos.z)

	if _cursor != null and _cursor.has_method("set_target_world_pos"):
		_cursor.call("set_target_world_pos", Vector3(hit_pos.x, 0.18, hit_pos.z))

	# 1. 右侧明早保温盒命中检测
	var box_bounds: Rect2 = Rect2()
	if _world.has_method("get_tomorrow_box_bounds"):
		var b_var: Variant = _world.call("get_tomorrow_box_bounds")
		if b_var is Rect2:
			box_bounds = b_var as Rect2

	if box_bounds.has_area() and box_bounds.has_point(xz):
		if _wedge_completed:
			_set_cursor_morph(MORPH_SEAL)
			if night_energy < MIN_SAVE_ENERGY:
				_set_hint("余力不足 %d（当前 %d），封存将进入疲惫清晨" % [MIN_SAVE_ENERGY, night_energy])
			else:
				_set_hint("按住封存 %d 余力进明早保温盒 → 翻转至晴晨 07:30" % night_energy)
			if pressed:
				_active_tag = SEAL_TAG
				_seal_progress = minf(1.0, _seal_progress + delta * SEAL_PROGRESS_RATE)
				_stamp_cooldown -= delta
				if _stamp_cooldown <= 0.0:
					_stamp_cooldown = STAMP_INTERVAL
					_spawn_stamp(hit_pos + Vector3(0.0, 0.10, 0.0), SEAL_TAG)
				if _seal_progress >= 1.0:
					seal_tomorrow_box()
		else:
			_set_cursor_morph(MORPH_CYLINDER)
			_set_hint("明早保温盒还锁着——先撑开中间「今晚 | 明天」露出「留一份」")
		return

	# 2. 桌面字谜板命中检测
	if _board == null or not _board.has_method("hit_test_desk_xz"):
		return
	var hit_info_var: Variant = _board.call("hit_test_desk_xz", xz)
	if not (hit_info_var is Dictionary):
		_set_cursor_morph(MORPH_CYLINDER)
		return
	var hit_info: Dictionary = hit_info_var as Dictionary
	var kind: String = String(hit_info.get("kind", ""))

	if kind == "strike":
		var sid: StringName = StringName(hit_info.get("id", &""))
		var completed: bool = bool(hit_info.get("completed", false))
		var meta: Dictionary = _get_strike_meta(sid)
		if completed or bool(_completed_strikes.get(sid, false)):
			_set_cursor_morph(MORPH_CYLINDER)
			var truth: String = String(hit_info.get("truth", meta.get("truth", "")))
			_set_hint("已翻出真话：「%s」" % truth)
			return
		_set_cursor_morph(MORPH_PEN)
		var label_str: String = String(hit_info.get("label", meta.get("label", "")))
		var truth_str: String = String(hit_info.get("truth", meta.get("truth", "")))
		var cost_val: int = int(hit_info.get("cost", meta.get("cost", 10)))
		var effect_str: String = String(meta.get("verb_effect", "改变桌面状态"))
		_set_hint("按住横划「%s」(-%d 余力) → 翻出「%s」，%s" % [label_str, cost_val, truth_str, effect_str])
		if pressed:
			var tag: int = int(meta.get("tag", 100))
			_active_tag = tag
			_stamp_cooldown -= delta
			if _stamp_cooldown <= 0.0:
				_stamp_cooldown = STAMP_INTERVAL
				_spawn_stamp(hit_pos + Vector3(0.0, 0.06, 0.0), tag)
			if _board.has_method("advance_strike"):
				var s_res_var: Variant = _board.call("advance_strike", sid, delta * STRIKE_PROGRESS_RATE)
				if s_res_var is Dictionary:
					var s_res: Dictionary = s_res_var as Dictionary
					if bool(s_res.get("valid", false)) and bool(s_res.get("completed", false)):
						_apply_strike_completion(sid, s_res)
	elif kind == "wedge":
		var w_completed: bool = bool(hit_info.get("completed", false)) or _wedge_completed
		if w_completed:
			_set_cursor_morph(MORPH_CYLINDER)
			_set_hint("纸缝已展开「留一份」，移至右侧保温盒按住封存余温")
			return
		_set_cursor_morph(MORPH_WEDGE)
		_set_hint("按住撑开「今晚 | 明天」(-%d 余力) → 展开「留一份」，解锁明早保温盒" % WEDGE_COST)
		if pressed:
			_active_tag = WEDGE_TAG
			_stamp_cooldown -= delta
			if _stamp_cooldown <= 0.0:
				_stamp_cooldown = STAMP_INTERVAL
				_spawn_stamp(hit_pos + Vector3(0.0, 0.06, 0.0), WEDGE_TAG)
			if _board.has_method("advance_wedge"):
				var w_res_var: Variant = _board.call("advance_wedge", delta * WEDGE_PROGRESS_RATE)
				if w_res_var is Dictionary:
					var w_res: Dictionary = w_res_var as Dictionary
					if bool(w_res.get("valid", false)) and bool(w_res.get("completed", false)):
						_apply_wedge_completion(w_res)
	else:
		_set_cursor_morph(MORPH_CYLINDER)
		if night_energy < MIN_SAVE_ENERGY:
			_set_hint("余力不足 %d（当前 %d），明早保温盒将无法留满" % [MIN_SAVE_ENERGY, night_energy])
		elif _wedge_completed:
			_set_hint("移至右侧保温盒并按住封存余温（%d 余力），翻转至晴晨 07:30" % night_energy)
		else:
			_set_hint("按住横划抖动假词，或撑开「今晚 | 明天」解锁明早保温盒")


func _handle_pointer_release() -> void:
	if ending != ENDING_NONE:
		return
	if _active_tag == SEAL_TAG and _seal_progress < 1.0:
		_clear_stamps_for_tag(SEAL_TAG)
		_seal_progress = 0.0
	_active_tag = 0
	_stamp_cooldown = 0.0


func _show_ending_card() -> void:
	if _ending_card == null:
		return
	if _hint_capsule != null:
		_hint_capsule.visible = false
	_ending_card.visible = true

	var hearts_count: int = _get_heart_count_for_state()
	if ending == ENDING_SAVED_RADIANT:
		_ending_title_label.text = "晴晨留暖 · 满杯余温"
		_ending_title_label.add_theme_color_override("font_color", COLOR_MORNING_GOLD)
		_ending_body_label.text = "昨晚你没有被焦虑拖着划完所有字块，把温暖留给了明早。%s" % _ending_note
	elif ending == ENDING_SAVED_WARMTH:
		_ending_title_label.text = "微光清晨 · 留住一份"
		_ending_title_label.add_theme_color_override("font_color", COLOR_HEART_RED)
		_ending_body_label.text = "哪怕只先照顾好自己一件小事，明早也还是被接住了。%s" % _ending_note
	else:
		_ending_title_label.text = "余力耗竭 · 空盒清晨"
		_ending_title_label.add_theme_color_override("font_color", Color(0.45, 0.45, 0.50, 1.0))
		_ending_body_label.text = "想把所有不安都划干净，反而忘了给自己留一点明早的余力。%s" % _ending_note

	_ending_stats_label.text = "封存余力 %d / %d  ·  关照 %d 件  ·  红光标 %d♥ (×%.2f)" % [
		_saved_energy,
		INITIAL_ENERGY,
		_cared_count,
		hearts_count,
		love_growth,
	]


func _get_heart_count_for_state() -> int:
	if _cursor != null and _cursor.has_method("get_visible_heart_count"):
		var cnt_var: Variant = _cursor.call("get_visible_heart_count")
		if cnt_var is int:
			return int(cnt_var)
	if ending == ENDING_BURNOUT:
		return 14
	var idx: int = clampi(love_level, 0, LOVE_HEART_COUNT_TABLE.size() - 1)
	return LOVE_HEART_COUNT_TABLE[idx]


func _set_hint(text: String) -> void:
	_current_hint = text
	if _hint_label != null:
		_hint_label.text = text


func _refresh_hud() -> void:
	if _top_label == null:
		return
	var time_prefix: String = "周五 23:47 · 雨夜书桌"
	if phase == PHASE_MORNING_RADIANT:
		time_prefix = "周六 07:30 · 晴朗晨光"
	elif phase == PHASE_MORNING_WARM:
		time_prefix = "周六 07:30 · 微光清晨"
	elif phase == PHASE_MORNING_BURNOUT:
		time_prefix = "周六 07:30 · 阴冷清晨"

	var energy_part: String = "今夜余力 %d/%d（留≥%d给明早）" % [
		night_energy,
		INITIAL_ENERGY,
		MIN_SAVE_ENERGY,
	]
	if night_energy < MIN_SAVE_ENERGY and ending == ENDING_NONE:
		energy_part = "今夜余力 %d/%d（不足%d）" % [night_energy, INITIAL_ENERGY, MIN_SAVE_ENERGY]
		_top_label.add_theme_color_override("font_color", COLOR_ALERT_AMBER)
	else:
		_top_label.add_theme_color_override("font_color", COLOR_INK)

	var hearts_now: int = _get_heart_count_for_state()
	_top_label.text = "%s  |  %s  |  红心光标 %d颗" % [time_prefix, energy_part, hearts_now]


func get_state_summary() -> Dictionary:
	var truths_copy: Array[String] = []
	for t: String in _committed_truths:
		truths_copy.append(t)
	var completed_ids: Array[String] = []
	for sid: StringName in STRIKE_ORDER:
		if bool(_completed_strikes.get(sid, false)):
			completed_ids.append(String(sid))
	return {
		"night_energy": night_energy,
		"initial_energy": INITIAL_ENERGY,
		"min_save_energy": MIN_SAVE_ENERGY,
		"love_level": love_level,
		"love_growth": love_growth,
		"visible_hearts": _get_heart_count_for_state(),
		"cared_count": _cared_count,
		"trap_triggered": _trap_triggered,
		"wedge_completed": _wedge_completed,
		"saved_energy": _saved_energy,
		"seal_progress": _seal_progress,
		"ending": String(ending),
		"phase": String(phase),
		"day_phase": String(phase),
		"completed_strikes": completed_ids,
		"committed_truths": truths_copy,
		"ending_note": _ending_note,
		"hint": _current_hint,
		"has_world": _world != null,
		"has_board": _board != null,
		"has_cursor": _cursor != null,
	}


func get_world() -> Node3D:
	return _world


func get_board() -> Node3D:
	return _board


func get_cursor() -> Node3D:
	return _cursor


func get_camera() -> Camera3D:
	return _camera


func get_ending_card() -> Control:
	return _ending_card


func get_top_capsule() -> Control:
	return _top_capsule


func get_hint_label() -> Label:
	return _hint_label


func set_hud_hint(text: String) -> void:
	_set_hint(text)


func prepare_shutdown() -> void:
	_is_shutting_down = true
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
	_sfx_streams.clear()
