class_name WeChatPhonePanel
extends Control

## Contemporary Chinese Smartphone / WeChat Multi-Turn Chat Drawer for 《给明天留一份》 v10.0.
## Warm paper-and-slate minimal phone frame (380x560 scaled cleanly for 1.0x / 1.2x / 1.35x),
## centered or right-docked modal drawer with strict focus_behavior_recursive isolation.
##
## Features:
## - Contact sidebar covering canonical contacts (顾宁, 陈阿婆, 阿珍, 周叔, 乔乔, 彭哥, 文件传输助手)
##   plus any loaded v10 phone packs under res://data/v10/phone/*.json.
## - Irreversible family_boundary_locked filtering: purges and blocks every thread where
##   family_boundary_safe == false or family reconciliation terms appear.
## - Scrolling multi-turn chat bubbles (contact, player, system/warm consequence notes).
## - Embedded clickable voice-note pills emitting voice_note_clicked(ogg_path, transcript, duration)
##   with visible captions for zero-audio / caption accessibility parity.
## - Animated typing indicator ("对方正在输入…", static/instant under reduced_motion) with
##   idle-gated _process(false).
## - 2–3 grounded reply pills PLUS an equal-dignity "先不回 / 扣下手机" button.
## - Pure UI + intent signals: owns ZERO AudioStreamPlayers (zero AudioDriverDummy exit leaks).

signal phone_opened()
signal phone_closed(reason: StringName)
signal thread_selected(thread_id: StringName, contact_name: String)
signal voice_note_clicked(ogg_path: String, transcript: String, duration: float)
signal reply_selected(thread_id: StringName, choice_id: StringName, is_silent: bool, metadata: Dictionary)
signal silent_put_down(thread_id: StringName)
signal unread_count_changed(total_unread: int)
signal view_mode_changed(mode: ViewMode)
signal moment_action_selected(post_id: StringName, action_id: StringName, whisper: String)

enum DockMode {
	RIGHT = 0,
	CENTER = 1,
}

enum ViewMode {
	CHAT = 0,
	MOMENTS = 1,
}

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const DEFAULT_PHONE_DATA_DIR: String = "res://data/v10/phone"
const DEFAULT_MOMENTS_PATH: String = "res://data/v10/phone/wechat_moments_feed.json"
const BASE_FRAME_SIZE: Vector2 = Vector2(350.0, 414.0)
const BASE_SIDEBAR_WIDTH: float = 96.0
const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const OPEN_FADE_SEC: float = 0.20
const CLOSE_FADE_SEC: float = 0.16
const MAX_REPLY_PILLS: int = 3
const VOICE_ANIM_DURATION_CAP_SEC: float = 8.0

## Warm paper-and-slate palette (WCAG AA/AAA contrast, zero harsh pure-black void).
const COLOR_BACKDROP: Color = Color(0.098, 0.118, 0.149, 0.25)
const COLOR_FRAME_BG: Color = Color(0.145, 0.169, 0.204, 0.98)
const COLOR_FRAME_BORDER: Color = Color(0.847, 0.659, 0.388, 0.42)
const COLOR_STATUS_BAR_BG: Color = Color(0.125, 0.149, 0.180, 1.0)
const COLOR_SIDEBAR_BG: Color = Color(0.173, 0.196, 0.231, 1.0)
const COLOR_SIDEBAR_ITEM_IDLE: Color = Color(0.204, 0.227, 0.267, 0.72)
const COLOR_SIDEBAR_ITEM_ACTIVE: Color = Color(0.286, 0.263, 0.231, 0.98)
const COLOR_SIDEBAR_BORDER_ACTIVE: Color = Color(0.851, 0.655, 0.376, 0.92)
const COLOR_HEADER_BG: Color = Color(0.929, 0.906, 0.863, 1.0)
const COLOR_CHAT_PAPER_BG: Color = Color(0.957, 0.937, 0.898, 1.0)
const COLOR_DIVIDER: Color = Color(0.824, 0.784, 0.714, 0.90)
const COLOR_BUBBLE_CONTACT_BG: Color = Color(0.992, 0.984, 0.965, 1.0)
const COLOR_BUBBLE_CONTACT_BORDER: Color = Color(0.843, 0.808, 0.745, 0.95)
const COLOR_BUBBLE_PLAYER_BG: Color = Color(0.847, 0.898, 0.812, 1.0)
const COLOR_BUBBLE_PLAYER_BORDER: Color = Color(0.686, 0.753, 0.643, 0.95)
const COLOR_VOICE_PILL_BG: Color = Color(0.875, 0.906, 0.847, 0.98)
const COLOR_VOICE_PILL_ACTIVE: Color = Color(0.925, 0.941, 0.890, 1.0)
const COLOR_VOICE_PILL_PLAYER_BG: Color = Color(0.827, 0.882, 0.788, 0.98)
const COLOR_SYSTEM_PILL_BG: Color = Color(0.886, 0.859, 0.812, 0.86)
const COLOR_FOOTER_BG: Color = Color(0.922, 0.898, 0.855, 1.0)
const COLOR_REPLY_IDLE_BG: Color = Color(0.184, 0.212, 0.251, 0.94)
const COLOR_REPLY_HOVER_BG: Color = Color(0.259, 0.294, 0.341, 1.0)
const COLOR_PUTDOWN_BG: Color = Color(0.875, 0.843, 0.788, 0.96)
const COLOR_PUTDOWN_HOVER_BG: Color = Color(0.824, 0.784, 0.714, 1.0)
const COLOR_INK_DARK: Color = Color(0.161, 0.145, 0.129, 1.0)
const COLOR_INK_MUTED: Color = Color(0.376, 0.349, 0.314, 1.0)
const COLOR_INK_LIGHT: Color = Color(0.965, 0.945, 0.906, 1.0)
const COLOR_INK_SIDEBAR_SUB: Color = Color(0.753, 0.722, 0.675, 1.0)
const COLOR_UNREAD_DOT: Color = Color(0.808, 0.435, 0.302, 1.0)
const COLOR_BRASS_FOCUS: Color = Color(0.855, 0.620, 0.314, 1.0)

const CHOICE_ACTIONS: Array[StringName] = [&"choice_1", &"choice_2", &"choice_3"]

## Preferred sidebar display priority for canonical contacts.
const CANONICAL_CONTACT_ORDER: PackedStringArray = [
	"顾宁",
	"陈阿婆",
	"阿珍",
	"周叔",
	"乔乔",
	"彭哥",
	"文件传输助手",
]

## Family terms used as a defensive secondary boundary filter when family_boundary_locked == true.
const FAMILY_BOUNDARY_FORBIDDEN_NAMES: PackedStringArray = [
	"妈妈",
	"爸爸",
	"家里",
	"父母",
	"老妈",
	"老爸",
]

const FAMILY_BOUNDARY_FORBIDDEN_TEXT: PackedStringArray = [
	"回家",
	"原生家庭",
	"和解",
]

const AVATAR_PALETTE: Array[Color] = [
	Color(0.553, 0.643, 0.569, 1.0),
	Color(0.729, 0.557, 0.427, 1.0),
	Color(0.514, 0.592, 0.663, 1.0),
	Color(0.686, 0.616, 0.467, 1.0),
	Color(0.635, 0.533, 0.569, 1.0),
	Color(0.518, 0.627, 0.612, 1.0),
	Color(0.451, 0.506, 0.573, 1.0),
]

var _built: bool = false
var _font: Font = null
var _is_open: bool = false
var _dock_mode: DockMode = DockMode.RIGHT
var _view_mode: ViewMode = ViewMode.CHAT
var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _captions_enabled: bool = true
var _family_boundary_locked: bool = false

## All loaded normalized thread dictionaries keyed by thread_id.
var _all_threads: Dictionary[StringName, Dictionary] = {}
var _thread_insertion_order: Array[StringName] = []
## Per-thread runtime progress:
##   "cursor": int (index of next unrevealed turn in thread["turns"])
##   "messages": Array[Dictionary] (rendered bubbles so far)
##   "pending_choice_turn": Dictionary (active choice turn if waiting on player, else {})
##   "unread": int
##   "muted": bool
##   "resolved_choices": Dictionary[String, String]
##   "played_voices": Dictionary[String, bool]
##   "completed": bool
var _thread_states: Dictionary[StringName, Dictionary] = {}
var _visible_thread_ids: Array[StringName] = []
var _active_thread_id: StringName = &""

## Moments feed storage & state (wechat_moments_feed.json).
var _all_moments: Dictionary[StringName, Dictionary] = {}
var _moment_insertion_order: Array[StringName] = []
var _visible_moment_ids: Array[StringName] = []
var _liked_moments: Dictionary[StringName, bool] = {}
var _moment_whispers: Dictionary[StringName, String] = {}

## Typing & voice-pill micro-animation state (idle-gated _process).
var _typing_active: bool = false
var _typing_remaining_sec: float = 0.0
var _typing_queue: Array[Dictionary] = []
var _typing_dot_phase: float = 0.0
var _typing_target_thread_id: StringName = &""
var _active_voice_turn_id: String = ""
var _active_voice_remaining_sec: float = 0.0
var _voice_anim_phase: float = 0.0

## UI nodes
var _backdrop: ColorRect = null
var _dock_margin: MarginContainer = null
var _frame_panel: PanelContainer = null
var _status_time_label: Label = null
var _status_mode_label: Label = null
var _tab_chat_button: Button = null
var _tab_moments_button: Button = null
var _body_hbox: HBoxContainer = null
var _sidebar_scroll: ScrollContainer = null
var _sidebar_vbox: VBoxContainer = null
var _sidebar_buttons: Dictionary[StringName, Button] = {}
var _header_title_label: Label = null
var _header_sub_label: Label = null
var _close_button: Button = null
var _chat_scroll: ScrollContainer = null
var _chat_vbox: VBoxContainer = null
var _typing_row: PanelContainer = null
var _typing_label: Label = null
var _reply_vbox: VBoxContainer = null
var _reply_buttons: Array[Button] = []
var _put_down_button: Button = null
var _moments_container: VBoxContainer = null
var _moments_close_button: Button = null
var _moments_scroll: ScrollContainer = null
var _moments_vbox: VBoxContainer = null
var _moments_put_down_button: Button = null
var _moments_action_buttons: Array[Button] = []
var _voice_buttons_by_turn: Dictionary[String, Button] = {}
var _voice_glyphs_by_turn: Dictionary[String, _VoiceWaveGlyph] = {}

var _open_tween: Tween = null


func _ready() -> void:
	ensure_layout()
	if _all_threads.is_empty():
		var loaded: int = load_threads_from_disk(DEFAULT_PHONE_DATA_DIR)
		if loaded <= 0:
			_install_builtin_threads()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_frame_geometry()
	set_process(false)


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _built or not _is_open:
		set_process(false)
		return

	var needs_tick: bool = false

	if _typing_active:
		needs_tick = true
		_typing_remaining_sec -= delta
		if not _reduced_motion:
			_typing_dot_phase += delta * 4.0
			_update_typing_label_text()
		if _typing_remaining_sec <= 0.0:
			_deliver_next_queued_turn()

	if not _active_voice_turn_id.is_empty():
		_active_voice_remaining_sec -= delta
		if _active_voice_remaining_sec <= 0.0:
			_stop_voice_pill_animation()
		else:
			needs_tick = true
			if not _reduced_motion:
				_voice_anim_phase += delta
				if _voice_glyphs_by_turn.has(_active_voice_turn_id):
					var glyph: _VoiceWaveGlyph = _voice_glyphs_by_turn[_active_voice_turn_id]
					if is_instance_valid(glyph):
						glyph.set_playing(true, _voice_anim_phase, false)

	if not needs_tick:
		set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	if event.is_action_pressed("ui_cancel") or (InputMap.has_action(&"secondary_refuse") and event.is_action_pressed(&"secondary_refuse")):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		close_phone(&"escape")
		return
	if _view_mode == ViewMode.CHAT and not _reply_buttons.is_empty():
		var limit: int = mini(CHOICE_ACTIONS.size(), _reply_buttons.size())
		for idx: int in range(limit):
			var action_name: StringName = CHOICE_ACTIONS[idx]
			if InputMap.has_action(action_name) and event.is_action_pressed(action_name, false, true):
				var btn: Button = _reply_buttons[idx]
				if is_instance_valid(btn) and not btn.disabled and btn.visible:
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					btn.emit_signal("pressed")
					return


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "WeChatPhonePanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_hide_immediately()
	set_process(false)


## Loads all v10 WeChat thread JSON packs (including extra_thread_*.json) and Moments feed
## (wechat_moments_feed.json) from a directory (e.g. res://data/v10/phone).
## Gracefully returns 0 if directory does not exist yet.
func load_threads_from_disk(dir_path: String = DEFAULT_PHONE_DATA_DIR) -> int:
	ensure_layout()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return 0

	var json_files: PackedStringArray = PackedStringArray()
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(".json"):
			json_files.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	json_files.sort()

	var collected: Array[Dictionary] = []
	var collected_moments: Array[Dictionary] = []
	for file_name: String in json_files:
		var full_path: String = dir_path.path_join(file_name)
		var raw_text: String = FileAccess.get_file_as_string(full_path)
		if raw_text.is_empty():
			continue
		var parser: JSON = JSON.new()
		if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
			continue
		var pack: Dictionary = parser.data as Dictionary
		var pack_safe: bool = bool(pack.get("family_boundary_safe", true))
		var schema_str: String = String(pack.get("schema", ""))

		if schema_str == "pkson.v10.wechat_moments.v1" or pack.has("posts"):
			var raw_posts: Variant = pack.get("posts", [])
			if raw_posts is Array:
				for p_item: Variant in (raw_posts as Array):
					if p_item is Dictionary:
						var post_copy: Dictionary = (p_item as Dictionary).duplicate(true)
						if not post_copy.has("family_boundary_safe"):
							post_copy["family_boundary_safe"] = pack_safe
						collected_moments.append(post_copy)
			continue

		var raw_threads: Variant = pack.get("threads", [])
		if raw_threads is Array and not (raw_threads as Array).is_empty():
			for item: Variant in (raw_threads as Array):
				if item is Dictionary:
					var thread_copy: Dictionary = (item as Dictionary).duplicate(true)
					if not thread_copy.has("family_boundary_safe"):
						thread_copy["family_boundary_safe"] = pack_safe
					collected.append(thread_copy)
		elif pack.has("thread_id") and pack.has("turns"):
			# Support single-thread extra_thread_*.json files directly.
			var single_copy: Dictionary = pack.duplicate(true)
			if not single_copy.has("family_boundary_safe"):
				single_copy["family_boundary_safe"] = pack_safe
			collected.append(single_copy)

	if not collected_moments.is_empty():
		set_moments_posts(collected_moments)
	if not collected.is_empty():
		set_threads(collected)
	return collected.size()


## Loads Moments posts explicitly from a JSON file (defaults to wechat_moments_feed.json).
func load_moments_from_disk(file_path: String = DEFAULT_MOMENTS_PATH) -> int:
	ensure_layout()
	if not FileAccess.file_exists(file_path):
		return 0
	var raw_text: String = FileAccess.get_file_as_string(file_path)
	if raw_text.is_empty():
		return 0
	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		return 0
	var pack: Dictionary = parser.data as Dictionary
	var pack_safe: bool = bool(pack.get("family_boundary_safe", true))
	var raw_posts: Variant = pack.get("posts", [])
	if not (raw_posts is Array):
		return 0
	var collected: Array[Dictionary] = []
	for item: Variant in (raw_posts as Array):
		if item is Dictionary:
			var post_copy: Dictionary = (item as Dictionary).duplicate(true)
			if not post_copy.has("family_boundary_safe"):
				post_copy["family_boundary_safe"] = pack_safe
			collected.append(post_copy)
	set_moments_posts(collected)
	return collected.size()


## Replaces the active Moments feed with an Array of post Dictionaries.
func set_moments_posts(posts: Array) -> void:
	ensure_layout()
	_all_moments.clear()
	_moment_insertion_order.clear()
	for item: Variant in posts:
		if item is Dictionary:
			_register_normalized_moment(item as Dictionary)
	_rebuild_visible_moment_ids()
	if _view_mode == ViewMode.MOMENTS:
		_rebuild_moments_feed()
		_wire_focus_neighbors()


## Switches between CHAT and MOMENTS views cleanly.
func set_view_mode(mode: ViewMode) -> void:
	ensure_layout()
	if _view_mode == mode:
		_sync_view_mode_visibility()
		return
	_view_mode = mode
	if _view_mode == ViewMode.MOMENTS:
		_cancel_typing()
		_stop_voice_pill_animation()
		if _all_moments.is_empty():
			load_moments_from_disk(DEFAULT_MOMENTS_PATH)
	_sync_view_mode_visibility()
	_refresh_all_views()
	if _is_open:
		_focus_default_control()
	view_mode_changed.emit(_view_mode)


func get_view_mode() -> ViewMode:
	return _view_mode


func toggle_moments_view() -> void:
	set_view_mode(ViewMode.CHAT if _view_mode == ViewMode.MOMENTS else ViewMode.MOMENTS)


func open_moments(centered: bool = false) -> void:
	ensure_layout()
	if _all_moments.is_empty():
		load_moments_from_disk(DEFAULT_MOMENTS_PATH)
	open_phone(&"", centered)
	set_view_mode(ViewMode.MOMENTS)


func get_visible_moment_ids() -> Array[StringName]:
	return _visible_moment_ids.duplicate()


func get_visible_moments() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid: StringName in _visible_moment_ids:
		if _all_moments.has(pid):
			out.append((_all_moments[pid] as Dictionary).duplicate(true))
	return out


func interact_moment(post_id: StringName, action_id: StringName = &"like") -> bool:
	ensure_layout()
	if not _visible_moment_ids.has(post_id) or not _all_moments.has(post_id):
		return false
	var post: Dictionary = _all_moments[post_id]
	var whisper: String = ""
	var raw_actions: Variant = post.get("player_actions", [])
	if raw_actions is Array:
		for item: Variant in (raw_actions as Array):
			if item is Dictionary:
				var act: Dictionary = item as Dictionary
				if StringName(String(act.get("action_id", ""))) == action_id:
					whisper = String(act.get("consequence_whisper", ""))
					break
	if action_id == &"like":
		var currently_liked: bool = bool(_liked_moments.get(post_id, false))
		_liked_moments[post_id] = not currently_liked
		if not _liked_moments[post_id]:
			whisper = "轻轻收回了赞。"
		elif whisper.is_empty():
			whisper = "红心亮了一下，屏幕还是暖的。"
	elif whisper.is_empty():
		whisper = "屏幕往下滑了一点，继续安静看着。"
	_moment_whispers[post_id] = whisper
	if _view_mode == ViewMode.MOMENTS:
		_rebuild_moments_feed()
		_wire_focus_neighbors()
	moment_action_selected.emit(post_id, action_id, whisper)
	return true


func is_moment_liked(post_id: StringName) -> bool:
	return bool(_liked_moments.get(post_id, false))


## Replaces the active thread set with an Array of thread Dictionaries (supports all 4 v10 JSON schemas).
func set_threads(threads: Array) -> void:
	ensure_layout()
	_cancel_typing()
	_stop_voice_pill_animation()
	_all_threads.clear()
	_thread_insertion_order.clear()
	_thread_states.clear()
	_active_thread_id = &""

	for item: Variant in threads:
		if item is Dictionary:
			_register_normalized_thread(item as Dictionary)

	_rebuild_visible_thread_ids()
	if _visible_thread_ids.is_empty():
		_active_thread_id = &""
	else:
		_active_thread_id = _visible_thread_ids[0]
		_ensure_thread_bootstrapped(_active_thread_id)
	_refresh_all_views()
	unread_count_changed.emit(get_total_unread_count())


## Appends or updates a single thread Dictionary cleanly.
func add_thread(thread_dict: Dictionary) -> void:
	ensure_layout()
	var tid: StringName = _register_normalized_thread(thread_dict)
	if tid == &"":
		return
	_rebuild_visible_thread_ids()
	if _active_thread_id == &"" and not _visible_thread_ids.is_empty():
		_active_thread_id = _visible_thread_ids[0]
		_ensure_thread_bootstrapped(_active_thread_id)
	_refresh_all_views()
	unread_count_changed.emit(get_total_unread_count())


## Opens the interactive phone drawer. Optionally selects a specific thread and/or docks centered.
func open_phone(initial_thread_id: StringName = &"", centered: bool = false) -> void:
	ensure_layout()
	if _all_threads.is_empty():
		var loaded: int = load_threads_from_disk(DEFAULT_PHONE_DATA_DIR)
		if loaded <= 0:
			_install_builtin_threads()

	_dock_mode = DockMode.CENTER if centered else DockMode.RIGHT
	_rebuild_visible_thread_ids()

	if initial_thread_id != &"" and _visible_thread_ids.has(initial_thread_id):
		_active_thread_id = initial_thread_id
	elif _active_thread_id == &"" or not _visible_thread_ids.has(_active_thread_id):
		_active_thread_id = _visible_thread_ids[0] if not _visible_thread_ids.is_empty() else &""

	if _active_thread_id != &"":
		_ensure_thread_bootstrapped(_active_thread_id)
		_mark_thread_read(_active_thread_id)

	_apply_frame_geometry()
	_refresh_all_views()

	var was_open: bool = _is_open
	_is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")

	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_open_tween = create_tween()
		_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_open_tween.tween_property(self, "modulate:a", 1.0, OPEN_FADE_SEC)

	_focus_default_control()
	_scroll_chat_to_bottom.call_deferred()
	if not was_open:
		phone_opened.emit()
		unread_count_changed.emit(get_total_unread_count())


func close_phone(reason: StringName = &"close_button") -> void:
	ensure_layout()
	_cancel_typing()
	_stop_voice_pill_animation()
	if not _is_open:
		_hide_immediately()
		return
	_is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	set_process(false)

	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		_hide_immediately()
		phone_closed.emit(reason)
		return
	_open_tween = create_tween()
	_open_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	_open_tween.tween_property(self, "modulate:a", 0.0, CLOSE_FADE_SEC)
	_open_tween.tween_callback(_finish_close.bind(reason))


## Equal-dignity "先不回 / 扣下手机" action: records quiet boundary if a reply prompt is active
## and gently closes the phone drawer without guilt or penalty.
func put_down_phone() -> void:
	ensure_layout()
	var tid: StringName = _active_thread_id
	if tid != &"" and _thread_states.has(tid):
		var st: Dictionary = _thread_states[tid]
		var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
		if not pending.is_empty():
			var silent_choice: Dictionary = _find_silent_choice(pending)
			if not silent_choice.is_empty():
				_apply_choice_selection(tid, silent_choice, false)
	silent_put_down.emit(tid)
	close_phone(&"put_down")


func toggle_phone(centered: bool = false) -> void:
	if _is_open:
		close_phone(&"toggle")
	else:
		open_phone(&"", centered)


func is_phone_open() -> bool:
	return _is_open


## Selects a visible thread in the sidebar. Refuses threads blocked by family_boundary_locked.
func select_thread(thread_id: StringName) -> bool:
	ensure_layout()
	if not _visible_thread_ids.has(thread_id):
		return false
	if _active_thread_id != thread_id:
		_cancel_typing()
		_stop_voice_pill_animation()
		_active_thread_id = thread_id
	_ensure_thread_bootstrapped(thread_id)
	_mark_thread_read(thread_id)
	_refresh_all_views()
	_scroll_chat_to_bottom.call_deferred()
	var tdata: Dictionary = _all_threads[thread_id]
	thread_selected.emit(thread_id, String(tdata.get("contact_name", "")))
	unread_count_changed.emit(get_total_unread_count())
	return true


## Programmatically or via UI selects a reply choice in the active thread.
func choose_reply(choice_id: StringName) -> bool:
	ensure_layout()
	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		return false
	var st: Dictionary = _thread_states[_active_thread_id]
	var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
	if pending.is_empty():
		return false
	var choices_raw: Variant = pending.get("choices", [])
	if not (choices_raw is Array):
		return false
	for item: Variant in (choices_raw as Array):
		if item is Dictionary:
			var c: Dictionary = item as Dictionary
			if StringName(String(c.get("choice_id", ""))) == choice_id:
				_apply_choice_selection(_active_thread_id, c, true)
				return true
	return false


## Picks the silent / "先不回" option for the active thread (or puts down phone if none pending).
func choose_silent_reply() -> bool:
	ensure_layout()
	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		return false
	var st: Dictionary = _thread_states[_active_thread_id]
	var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
	if pending.is_empty():
		put_down_phone()
		return true
	var silent_choice: Dictionary = _find_silent_choice(pending)
	if not silent_choice.is_empty():
		_apply_choice_selection(_active_thread_id, silent_choice, true)
		return true
	put_down_phone()
	return true


## Triggers a voice-note pill in the active thread (first voice note if turn_id is empty).
func trigger_voice_note(turn_id: StringName = &"") -> bool:
	ensure_layout()
	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		return false
	var st: Dictionary = _thread_states[_active_thread_id]
	var msgs: Array = st.get("messages", []) as Array
	for item: Variant in msgs:
		if not (item is Dictionary):
			continue
		var m: Dictionary = item as Dictionary
		if String(m.get("kind", "text")) != "voice":
			continue
		var m_turn_id: String = String(m.get("turn_id", ""))
		if turn_id == &"" or StringName(m_turn_id) == turn_id:
			_on_voice_note_pressed(m)
			return true
	return false


## Irreversibly locks out all family/parent threads and moments (family_boundary_safe == false).
func set_family_boundary_locked(locked: bool) -> void:
	if _family_boundary_locked:
		return
	if not locked:
		return
	_family_boundary_locked = true
	if not _built:
		return

	_rebuild_visible_thread_ids()
	_rebuild_visible_moment_ids()
	if _active_thread_id != &"" and not _visible_thread_ids.has(_active_thread_id):
		_cancel_typing()
		_stop_voice_pill_animation()
		_active_thread_id = _visible_thread_ids[0] if not _visible_thread_ids.is_empty() else &""
		if _active_thread_id != &"":
			_ensure_thread_bootstrapped(_active_thread_id)
	_refresh_all_views()
	unread_count_changed.emit(get_total_unread_count())


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func set_font_scale(scale: float) -> void:
	var clamped: float = clampf(scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if is_equal_approx(_font_scale, clamped):
		return
	_font_scale = clamped
	if _built:
		_apply_frame_geometry()
		_refresh_all_views()


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion and _typing_active:
		_flush_typing_queue_immediately()


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func set_captions_enabled(enabled: bool) -> void:
	_captions_enabled = enabled
	if _built:
		_rebuild_chat_bubbles()


func set_dock_mode(mode: DockMode) -> void:
	_dock_mode = mode
	if _built:
		_apply_frame_geometry()


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("captions_enabled"):
		set_captions_enabled(bool(snapshot.get("captions_enabled", true)))
	if bool(snapshot.get("family_boundary_locked", false)):
		set_family_boundary_locked(true)


func get_visible_thread_ids() -> Array[StringName]:
	return _visible_thread_ids.duplicate()


func get_visible_contact_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for tid: StringName in _visible_thread_ids:
		if _all_threads.has(tid):
			out.append(String(_all_threads[tid].get("contact_name", "")))
	return out


func get_active_thread_id() -> StringName:
	return _active_thread_id


func get_active_message_count() -> int:
	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		return 0
	var msgs: Array = _thread_states[_active_thread_id].get("messages", []) as Array
	return msgs.size()


func get_active_reply_labels() -> PackedStringArray:
	var labels: PackedStringArray = PackedStringArray()
	for btn: Button in _reply_buttons:
		if is_instance_valid(btn) and btn.visible:
			labels.append(btn.text)
	return labels


func get_put_down_button() -> Button:
	return _put_down_button


func get_total_unread_count() -> int:
	var total: int = 0
	for tid: StringName in _visible_thread_ids:
		if _thread_states.has(tid):
			var st: Dictionary = _thread_states[tid]
			if not bool(st.get("muted", false)):
				total += maxi(0, int(st.get("unread", 0)))
	return total


func get_phone_frame_rect() -> Rect2:
	if not _built or not _is_open or _frame_panel == null or not _frame_panel.is_visible_in_tree():
		return Rect2()
	return _frame_panel.get_global_rect()


## Returns 0.0 when closed (ensuring zero idle HUD occlusion), or phone frame ratio when open as modal.
func get_hud_occlusion_ratio() -> float:
	if not _is_open or not visible or _frame_panel == null:
		return 0.0
	var vp_size: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	var vp_area: float = vp_size.x * vp_size.y
	if vp_area <= 0.0:
		return 0.0
	var r: Rect2 = _frame_panel.get_global_rect()
	if not r.has_area():
		r = Rect2(Vector2.ZERO, _frame_panel.custom_minimum_size)
	return clampf((r.size.x * r.size.y) / vp_area, 0.0, 1.0)


func is_typing() -> bool:
	return _typing_active


func prepare_shutdown() -> void:
	_kill_open_tween()
	_cancel_typing()
	_stop_voice_pill_animation()
	_is_open = false
	set_process(false)
	_sidebar_buttons.clear()
	_reply_buttons.clear()
	_moments_action_buttons.clear()
	_voice_buttons_by_turn.clear()
	_voice_glyphs_by_turn.clear()
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")
	if _built:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


# ---------------------------------------------------------------------------
# Internal: Tree Construction & Styling
# ---------------------------------------------------------------------------

func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "PhoneBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	_dock_margin = MarginContainer.new()
	_dock_margin.name = "PhoneDockMargin"
	_dock_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_margin.add_theme_constant_override("margin_left", 20)
	_dock_margin.add_theme_constant_override("margin_right", 24)
	_dock_margin.add_theme_constant_override("margin_top", 20)
	_dock_margin.add_theme_constant_override("margin_bottom", 20)
	add_child(_dock_margin)

	_frame_panel = PanelContainer.new()
	_frame_panel.name = "PhoneFrame"
	_frame_panel.custom_minimum_size = BASE_FRAME_SIZE
	_frame_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_frame_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_frame_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame_panel.add_theme_stylebox_override("panel", _make_stylebox(COLOR_FRAME_BG, COLOR_FRAME_BORDER, 2, 22, 10.0, 10.0, 10.0, 10.0, true))
	_dock_margin.add_child(_frame_panel)

	var frame_vbox: VBoxContainer = VBoxContainer.new()
	frame_vbox.name = "PhoneVBox"
	frame_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_vbox.add_theme_constant_override("separation", 0)
	_frame_panel.add_child(frame_vbox)

	# 1. Minimal Smartphone Status Bar
	var status_bar: PanelContainer = PanelContainer.new()
	status_bar.name = "StatusBar"
	status_bar.add_theme_stylebox_override("panel", _make_top_rounded_stylebox(COLOR_STATUS_BAR_BG, 14, 12.0, 12.0, 6.0, 6.0))
	frame_vbox.add_child(status_bar)

	var status_hbox: HBoxContainer = HBoxContainer.new()
	status_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(status_hbox)

	_status_time_label = Label.new()
	_status_time_label.name = "StatusTimeLabel"
	_status_time_label.text = "23:47"
	_status_time_label.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_apply_label_font(_status_time_label, 12)
	status_hbox.add_child(_status_time_label)

	var status_spacer: Control = Control.new()
	status_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_hbox.add_child(status_spacer)

	_status_mode_label = Label.new()
	_status_mode_label.name = "StatusModeLabel"
	_status_mode_label.text = "静音 · 5G"
	_status_mode_label.add_theme_color_override("font_color", COLOR_INK_SIDEBAR_SUB)
	_apply_label_font(_status_mode_label, 11)
	status_hbox.add_child(_status_mode_label)

	# 1b. Slim Chat / Moments View Toggle Strip
	var tab_strip: PanelContainer = PanelContainer.new()
	tab_strip.name = "ViewModeTabStrip"
	tab_strip.add_theme_stylebox_override("panel", _make_stylebox(COLOR_STATUS_BAR_BG, COLOR_DIVIDER, 0, 0, 8.0, 8.0, 2.0, 6.0, false))
	frame_vbox.add_child(tab_strip)

	var tab_hbox: HBoxContainer = HBoxContainer.new()
	tab_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hbox.add_theme_constant_override("separation", 6)
	tab_strip.add_child(tab_hbox)

	_tab_chat_button = Button.new()
	_tab_chat_button.name = "TabChatButton"
	_tab_chat_button.text = "聊天"
	_tab_chat_button.focus_mode = Control.FOCUS_ALL
	_tab_chat_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tab_chat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_chat_button.custom_minimum_size = Vector2(0.0, 28.0)
	_tab_chat_button.pressed.connect(_on_tab_chat_pressed)
	tab_hbox.add_child(_tab_chat_button)

	_tab_moments_button = Button.new()
	_tab_moments_button.name = "TabMomentsButton"
	_tab_moments_button.text = "朋友圈"
	_tab_moments_button.focus_mode = Control.FOCUS_ALL
	_tab_moments_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tab_moments_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_moments_button.custom_minimum_size = Vector2(0.0, 28.0)
	_tab_moments_button.pressed.connect(_on_tab_moments_pressed)
	tab_hbox.add_child(_tab_moments_button)

	# 2. Main Split: Contact Sidebar (left) + Active Chat Pane (right)
	_body_hbox = HBoxContainer.new()
	_body_hbox.name = "PhoneBodyHBox"
	_body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_hbox.add_theme_constant_override("separation", 0)
	frame_vbox.add_child(_body_hbox)

	# 2a. Contact Sidebar
	var sidebar_panel: PanelContainer = PanelContainer.new()
	sidebar_panel.name = "ContactSidebarPanel"
	sidebar_panel.custom_minimum_size = Vector2(BASE_SIDEBAR_WIDTH, 0.0)
	sidebar_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sidebar_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_panel.add_theme_stylebox_override("panel", _make_bottom_left_stylebox(COLOR_SIDEBAR_BG, 14, 6.0, 6.0, 8.0, 8.0))
	_body_hbox.add_child(sidebar_panel)

	_sidebar_scroll = ScrollContainer.new()
	_sidebar_scroll.name = "ContactSidebarScroll"
	_sidebar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sidebar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sidebar_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sidebar_panel.add_child(_sidebar_scroll)

	_sidebar_vbox = VBoxContainer.new()
	_sidebar_vbox.name = "ContactSidebarList"
	_sidebar_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sidebar_vbox.add_theme_constant_override("separation", 6)
	_sidebar_scroll.add_child(_sidebar_vbox)

	# 2b. Right Chat Column (Header + Messages + Typing + Reply/Put-Down Footer)
	var chat_col: VBoxContainer = VBoxContainer.new()
	chat_col.name = "ChatColumn"
	chat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_col.add_theme_constant_override("separation", 0)
	_body_hbox.add_child(chat_col)

	# Chat Header
	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.name = "ChatHeader"
	header_panel.add_theme_stylebox_override("panel", _make_stylebox(COLOR_HEADER_BG, COLOR_DIVIDER, 0, 0, 10.0, 8.0, 7.0, 7.0, false))
	chat_col.add_child(header_panel)

	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_theme_constant_override("separation", 6)
	header_panel.add_child(header_hbox)

	var header_text_vbox: VBoxContainer = VBoxContainer.new()
	header_text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_text_vbox.add_theme_constant_override("separation", 1)
	header_hbox.add_child(header_text_vbox)

	_header_title_label = Label.new()
	_header_title_label.name = "ChatHeaderTitle"
	_header_title_label.text = "消息"
	_header_title_label.clip_text = true
	_header_title_label.add_theme_color_override("font_color", COLOR_INK_DARK)
	_apply_label_font(_header_title_label, 15)
	header_text_vbox.add_child(_header_title_label)

	_header_sub_label = Label.new()
	_header_sub_label.name = "ChatHeaderSub"
	_header_sub_label.text = ""
	_header_sub_label.clip_text = true
	_header_sub_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	_apply_label_font(_header_sub_label, 11)
	header_text_vbox.add_child(_header_sub_label)

	_close_button = Button.new()
	_close_button.name = "ClosePhoneButton"
	_close_button.text = "×"
	_close_button.tooltip_text = "收起手机"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.custom_minimum_size = Vector2(30.0, 30.0)
	_style_compact_button(_close_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, 15)
	_close_button.pressed.connect(_on_close_button_pressed)
	header_hbox.add_child(_close_button)

	# Chat Messages Paper Scroll Area
	var chat_bg: PanelContainer = PanelContainer.new()
	chat_bg.name = "ChatPaperBg"
	chat_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_bg.add_theme_stylebox_override("panel", _make_stylebox(COLOR_CHAT_PAPER_BG, COLOR_DIVIDER, 0, 0, 8.0, 8.0, 8.0, 6.0, false))
	chat_col.add_child(chat_bg)

	var chat_inner_vbox: VBoxContainer = VBoxContainer.new()
	chat_inner_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_inner_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_inner_vbox.add_theme_constant_override("separation", 4)
	chat_bg.add_child(chat_inner_vbox)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.name = "ChatScrollContainer"
	_chat_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	chat_inner_vbox.add_child(_chat_scroll)

	_chat_vbox = VBoxContainer.new()
	_chat_vbox.name = "ChatMessageList"
	_chat_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_vbox.add_theme_constant_override("separation", 8)
	_chat_scroll.add_child(_chat_vbox)

	# Typing Indicator Row
	_typing_row = PanelContainer.new()
	_typing_row.name = "TypingIndicatorRow"
	_typing_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_typing_row.visible = false
	_typing_row.add_theme_stylebox_override("panel", _make_stylebox(COLOR_SYSTEM_PILL_BG, COLOR_BUBBLE_CONTACT_BORDER, 1, 10, 10.0, 10.0, 4.0, 4.0, false))
	chat_inner_vbox.add_child(_typing_row)

	_typing_label = Label.new()
	_typing_label.name = "TypingIndicatorLabel"
	_typing_label.text = "对方正在输入…"
	_typing_label.add_theme_color_override("font_color", COLOR_INK_MUTED)
	_apply_label_font(_typing_label, 12)
	_typing_row.add_child(_typing_label)

	# Bottom Reply + Equal-Dignity Put-Down Footer
	var footer_panel: PanelContainer = PanelContainer.new()
	footer_panel.name = "ReplyFooter"
	footer_panel.add_theme_stylebox_override("panel", _make_bottom_right_stylebox(COLOR_FOOTER_BG, 14, 8.0, 8.0, 8.0, 8.0))
	chat_col.add_child(footer_panel)

	var footer_vbox: VBoxContainer = VBoxContainer.new()
	footer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_vbox.add_theme_constant_override("separation", 6)
	footer_panel.add_child(footer_vbox)

	_reply_vbox = VBoxContainer.new()
	_reply_vbox.name = "ReplyPillsBox"
	_reply_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reply_vbox.add_theme_constant_override("separation", 5)
	footer_vbox.add_child(_reply_vbox)

	_put_down_button = Button.new()
	_put_down_button.name = "PutDownPhoneButton"
	_put_down_button.text = "先不回 / 扣下手机"
	_put_down_button.focus_mode = Control.FOCUS_ALL
	_put_down_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_put_down_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_put_down_button.custom_minimum_size = Vector2(0.0, 34.0)
	_style_compact_button(_put_down_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, 13)
	_put_down_button.pressed.connect(_on_put_down_pressed)
	footer_vbox.add_child(_put_down_button)

	# 3. Moments Feed View (toggled cleanly against _body_hbox)
	_moments_container = VBoxContainer.new()
	_moments_container.name = "MomentsFeedView"
	_moments_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moments_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_moments_container.add_theme_constant_override("separation", 0)
	_moments_container.visible = false
	frame_vbox.add_child(_moments_container)

	var m_header: PanelContainer = PanelContainer.new()
	m_header.name = "MomentsHeader"
	m_header.add_theme_stylebox_override("panel", _make_stylebox(COLOR_HEADER_BG, COLOR_DIVIDER, 0, 0, 12.0, 8.0, 7.0, 7.0, false))
	_moments_container.add_child(m_header)

	var m_header_hbox: HBoxContainer = HBoxContainer.new()
	m_header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_header.add_child(m_header_hbox)

	var m_title: Label = Label.new()
	m_title.name = "MomentsTitle"
	m_title.text = "朋友圈 · 街坊近况"
	m_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_title.add_theme_color_override("font_color", COLOR_INK_DARK)
	_apply_label_font(m_title, 14)
	m_header_hbox.add_child(m_title)

	_moments_close_button = Button.new()
	_moments_close_button.name = "MomentsCloseButton"
	_moments_close_button.text = "×"
	_moments_close_button.tooltip_text = "收起手机"
	_moments_close_button.focus_mode = Control.FOCUS_ALL
	_moments_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_moments_close_button.custom_minimum_size = Vector2(30.0, 30.0)
	_style_compact_button(_moments_close_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, 15)
	_moments_close_button.pressed.connect(_on_close_button_pressed)
	m_header_hbox.add_child(_moments_close_button)

	var m_paper: PanelContainer = PanelContainer.new()
	m_paper.name = "MomentsPaperBg"
	m_paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_paper.add_theme_stylebox_override("panel", _make_stylebox(COLOR_CHAT_PAPER_BG, COLOR_DIVIDER, 0, 0, 10.0, 10.0, 8.0, 8.0, false))
	_moments_container.add_child(m_paper)

	_moments_scroll = ScrollContainer.new()
	_moments_scroll.name = "MomentsScrollContainer"
	_moments_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moments_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_moments_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_moments_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	m_paper.add_child(_moments_scroll)

	_moments_vbox = VBoxContainer.new()
	_moments_vbox.name = "MomentsPostList"
	_moments_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moments_vbox.add_theme_constant_override("separation", 10)
	_moments_scroll.add_child(_moments_vbox)

	var m_footer: PanelContainer = PanelContainer.new()
	m_footer.name = "MomentsFooter"
	var m_footer_sb: StyleBoxFlat = _make_stylebox(COLOR_FOOTER_BG, Color.TRANSPARENT, 0, 0, 8.0, 8.0, 8.0, 8.0, false)
	m_footer_sb.corner_radius_bottom_left = 14
	m_footer_sb.corner_radius_bottom_right = 14
	m_footer.add_theme_stylebox_override("panel", m_footer_sb)
	_moments_container.add_child(m_footer)

	_moments_put_down_button = Button.new()
	_moments_put_down_button.name = "MomentsPutDownButton"
	_moments_put_down_button.text = "先不刷了 / 扣下手机"
	_moments_put_down_button.focus_mode = Control.FOCUS_ALL
	_moments_put_down_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_moments_put_down_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moments_put_down_button.custom_minimum_size = Vector2(0.0, 34.0)
	_style_compact_button(_moments_put_down_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, 13)
	_moments_put_down_button.pressed.connect(_on_put_down_pressed)
	m_footer.add_child(_moments_put_down_button)

	_sync_view_mode_visibility()


func _apply_frame_geometry() -> void:
	if not _built or _frame_panel == null or _dock_margin == null:
		return
	var vp_size: Vector2 = Vector2(1280.0, 720.0)
	if is_inside_tree() and get_viewport_rect().size.x > 0.0 and get_viewport_rect().size.y > 0.0:
		vp_size = get_viewport_rect().size

	var margin_h: float = 44.0
	var margin_v: float = 40.0
	var scale_w: float = 1.0 + (_font_scale - 1.0) * 0.55
	var scale_h: float = 1.0 + (_font_scale - 1.0) * 0.32
	var target_w: float = clampf(BASE_FRAME_SIZE.x * scale_w, BASE_FRAME_SIZE.x, maxf(320.0, vp_size.x - margin_h))
	var target_h: float = clampf(BASE_FRAME_SIZE.y * scale_h, BASE_FRAME_SIZE.y, maxf(BASE_FRAME_SIZE.y, vp_size.y - margin_v))

	_frame_panel.custom_minimum_size = Vector2(target_w, target_h)
	_frame_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _dock_mode == DockMode.CENTER else Control.SIZE_SHRINK_END
	_frame_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var sidebar_panel: Node = _frame_panel.find_child("ContactSidebarPanel", true, false)
	if sidebar_panel is PanelContainer:
		var sb_w: float = clampf(BASE_SIDEBAR_WIDTH * (1.0 + (_font_scale - 1.0) * 0.45), 88.0, target_w * 0.32)
		(sidebar_panel as PanelContainer).custom_minimum_size = Vector2(sb_w, 0.0)

	_apply_label_font(_status_time_label, roundi(12.0 * _font_scale))
	_apply_label_font(_status_mode_label, roundi(11.0 * _font_scale))
	_apply_label_font(_header_title_label, roundi(15.0 * _font_scale))
	_apply_label_font(_header_sub_label, roundi(11.0 * _font_scale))
	_apply_label_font(_typing_label, roundi(12.0 * _font_scale))
	_style_compact_button(_close_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, roundi(15.0 * _font_scale))
	_style_compact_button(_put_down_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, roundi(13.0 * _font_scale))
	_put_down_button.custom_minimum_size = Vector2(0.0, maxf(34.0, 32.0 * _font_scale))
	_style_compact_button(_moments_close_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, roundi(15.0 * _font_scale))
	_style_compact_button(_moments_put_down_button, COLOR_PUTDOWN_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, roundi(13.0 * _font_scale))
	_moments_put_down_button.custom_minimum_size = Vector2(0.0, maxf(34.0, 32.0 * _font_scale))
	_style_view_tabs()


# ---------------------------------------------------------------------------
# Internal: Thread Normalization, Boundary Filtering & State Machine
# ---------------------------------------------------------------------------

func _register_normalized_thread(raw: Dictionary) -> StringName:
	var raw_id: String = String(raw.get("thread_id", raw.get("id", ""))).strip_edges()
	var contact_name: String = _resolve_thread_display_name(raw)
	if raw_id.is_empty():
		if contact_name.is_empty():
			return &""
		raw_id = "thread_%s" % contact_name
	var tid: StringName = StringName(raw_id)

	var is_group: bool = bool(raw.get("is_group", false))
	var thread_type_str: String = String(raw.get("thread_type", raw.get("chat_type", ""))).to_lower()
	if thread_type_str == "group":
		is_group = true

	var safe_flag: bool = bool(raw.get("family_boundary_safe", true))
	var unlock_cond: String = String(raw.get("unlock_condition", ""))
	if unlock_cond.find("family_boundary_locked == false") >= 0:
		safe_flag = false

	var normalized_turns: Array[Dictionary] = []
	var raw_turns: Variant = raw.get("turns", [])
	if raw_turns is Array:
		var idx: int = 0
		for t_item: Variant in (raw_turns as Array):
			if t_item is Dictionary:
				normalized_turns.append(_normalize_turn(t_item as Dictionary, contact_name, idx))
				idx += 1

	var time_label: String = String(raw.get("time_label", raw.get("time_window", "23:47")))
	var initial_unread: int = int(raw.get("unread_count", 1))
	if initial_unread < 0:
		initial_unread = 0

	var normalized: Dictionary = {
		"thread_id": tid,
		"contact_name": contact_name,
		"short_name": _shorten_contact_name(contact_name),
		"is_group": is_group,
		"family_boundary_safe": safe_flag,
		"time_label": time_label,
		"last_preview": String(raw.get("last_preview", "")),
		"turns": normalized_turns,
		"initial_unread": initial_unread,
	}

	if not _all_threads.has(tid):
		_thread_insertion_order.append(tid)
	_all_threads[tid] = normalized
	_thread_states[tid] = {
		"cursor": 0,
		"messages": [] as Array[Dictionary],
		"pending_choice_turn": {},
		"unread": initial_unread,
		"muted": false,
		"resolved_choices": {},
		"played_voices": {},
		"completed": false,
	}
	return tid


func _normalize_turn(raw: Dictionary, default_contact: String, fallback_idx: int) -> Dictionary:
	var turn_id: String = String(raw.get("turn_id", "turn_%d" % fallback_idx))
	var raw_kind: String = String(raw.get("kind", raw.get("type", "text"))).to_lower()
	var kind: String = "text"
	if raw_kind == "voice" or raw_kind == "voice_bar":
		kind = "voice"
	elif raw_kind == "player_choice" or raw_kind == "reply_prompt":
		kind = "choice"
	elif raw_kind == "system" or raw_kind == "note":
		kind = "system"

	var speaker: String = String(raw.get("speaker_name", raw.get("speaker", raw.get("sender", default_contact))))
	var role: String = String(raw.get("role", "")).to_lower()
	var sender_tag: String = String(raw.get("sender", "")).to_lower()
	var speaker_id: String = String(raw.get("speaker_id", "")).to_lower()

	var alignment: String = "contact"
	if role == "system" or role == "self_note" or speaker == "系统" or speaker == "备忘" or kind == "system":
		alignment = "system"
	elif sender_tag == "player" or role == "player" or role == "player_past" or speaker_id == "player" or speaker == "我" or speaker.begins_with("我（") or speaker.begins_with("我("):
		alignment = "player"

	var ogg_path: String = _resolve_voice_ogg_path(raw)
	var transcript: String = String(raw.get("transcript", raw.get("text", "")))
	var gloss: String = String(raw.get("mandarin_gloss", ""))
	if not gloss.is_empty() and transcript.is_empty():
		transcript = gloss
	var duration_sec: float = maxf(1.0, float(raw.get("duration_sec", raw.get("duration", 4.0))))
	var typing_delay: float = maxf(0.0, float(raw.get("typing_delay_sec", 0.6)))

	var normalized_choices: Array[Dictionary] = []
	if kind == "choice":
		var raw_choices: Variant = raw.get("choices", [])
		if raw_choices is Array:
			var c_idx: int = 0
			for c_item: Variant in (raw_choices as Array):
				if c_item is Dictionary:
					normalized_choices.append(_normalize_choice(c_item as Dictionary, default_contact, c_idx))
					c_idx += 1

	return {
		"turn_id": turn_id,
		"kind": kind,
		"alignment": alignment,
		"speaker": speaker,
		"text": String(raw.get("text", "")),
		"ogg_path": ogg_path,
		"transcript": transcript,
		"mandarin_gloss": gloss,
		"duration_sec": duration_sec,
		"typing_delay_sec": typing_delay,
		"time": String(raw.get("time", "")),
		"choices": normalized_choices,
	}


func _normalize_choice(raw: Dictionary, default_contact: String, fallback_idx: int) -> Dictionary:
	var cid: String = String(raw.get("choice_id", raw.get("id", "choice_%d" % fallback_idx)))
	var label: String = String(raw.get("label", raw.get("text", "回复"))).strip_edges()
	var reply_kind: String = String(raw.get("reply_kind", "text")).to_lower()
	var is_silent: bool = bool(raw.get("is_silent", raw.get("silent_choice", raw.get("is_silent_option", false))))
	if reply_kind == "silent" or label == "先不回" or label == "已读放着":
		is_silent = true

	var reply_text: String = String(raw.get("reply_text", "")).strip_edges()
	var followups: Array[Dictionary] = []
	var raw_followups: Variant = raw.get("followup_turns", raw.get("followups", []))
	if raw_followups is Array:
		var f_idx: int = 0
		for f_item: Variant in (raw_followups as Array):
			if f_item is Dictionary:
				followups.append(_normalize_turn(f_item as Dictionary, default_contact, f_idx))
				f_idx += 1

	var contact_followup_raw: Variant = raw.get("contact_followup", null)
	if contact_followup_raw is String:
		var cf_text: String = (contact_followup_raw as String).strip_edges()
		if not cf_text.is_empty():
			followups.append({
				"turn_id": "%s_contact_followup" % cid,
				"kind": "text",
				"alignment": "contact",
				"speaker": default_contact,
				"text": cf_text,
				"ogg_path": "",
				"transcript": "",
				"mandarin_gloss": "",
				"duration_sec": 0.0,
				"typing_delay_sec": 0.75,
				"time": "",
				"choices": [] as Array[Dictionary],
			})

	var warm_note: String = String(raw.get("warm_consequence", raw.get("consequence_note", ""))).strip_edges()
	var mute_thread: bool = false
	var state_delta: Dictionary = {}
	var cons_raw: Variant = raw.get("consequence", null)
	if cons_raw is Dictionary:
		var cons: Dictionary = cons_raw as Dictionary
		if warm_note.is_empty():
			warm_note = String(cons.get("warm_note", "")).strip_edges()
		mute_thread = bool(cons.get("mute_thread", false))
		var sd: Variant = cons.get("state_delta", {})
		if sd is Dictionary:
			state_delta = (sd as Dictionary).duplicate(true)

	var sets_flag: String = String(raw.get("sets_flag", ""))
	if not sets_flag.is_empty():
		state_delta[sets_flag] = true

	var voice_ogg: String = _resolve_voice_ogg_path(raw)
	var voice_transcript: String = String(raw.get("transcript", ""))
	var voice_dur: float = maxf(1.0, float(raw.get("duration_sec", 3.5)))

	return {
		"choice_id": cid,
		"label": label,
		"is_silent": is_silent,
		"reply_kind": reply_kind,
		"reply_text": reply_text,
		"voice_ogg": voice_ogg,
		"voice_transcript": voice_transcript,
		"voice_duration": voice_dur,
		"followups": followups,
		"warm_note": warm_note,
		"mute_thread": mute_thread,
		"state_delta": state_delta,
	}


func _resolve_thread_display_name(raw: Dictionary) -> String:
	for key: String in ["contact_name", "display_name", "chat_name", "title"]:
		var val: String = String(raw.get(key, "")).strip_edges()
		if not val.is_empty():
			return val
	return String(raw.get("thread_id", "")).strip_edges()


func _resolve_voice_ogg_path(raw: Dictionary) -> String:
	for key: String in ["voice_res_path", "audio_res_path", "ogg_path"]:
		var p: String = String(raw.get(key, "")).strip_edges()
		if not p.is_empty():
			return p
	var line_id: String = String(raw.get("v10_voice_line_id", "")).strip_edges()
	if not line_id.is_empty():
		var candidate_v10: String = "res://assets/audio/voices/v10_lines/%s.ogg" % line_id
		if FileAccess.file_exists(candidate_v10) or ResourceLoader.exists(candidate_v10):
			return candidate_v10
		var candidate_lines: String = "res://assets/audio/voices/lines/%s.ogg" % line_id
		if FileAccess.file_exists(candidate_lines) or ResourceLoader.exists(candidate_lines):
			return candidate_lines
		return candidate_v10
	var wav_rel: String = String(raw.get("source_wav_rel", "")).strip_edges()
	if not wav_rel.is_empty():
		var base_name: String = wav_rel.get_file().get_basename()
		return "res://assets/audio/voices/radio_and_life/%s.ogg" % base_name
	return ""


func _is_thread_allowed(tdata: Dictionary) -> bool:
	if not _family_boundary_locked:
		return true
	if not bool(tdata.get("family_boundary_safe", true)):
		return false
	var cname: String = String(tdata.get("contact_name", ""))
	for forbidden_name: String in FAMILY_BOUNDARY_FORBIDDEN_NAMES:
		if cname.find(forbidden_name) >= 0:
			return false
	var turns_raw: Variant = tdata.get("turns", [])
	if turns_raw is Array:
		for t_item: Variant in (turns_raw as Array):
			if t_item is Dictionary:
				var td: Dictionary = t_item as Dictionary
				var txt: String = String(td.get("text", "")) + " " + String(td.get("transcript", ""))
				for forbidden_txt: String in FAMILY_BOUNDARY_FORBIDDEN_TEXT:
					if txt.find(forbidden_txt) >= 0:
						return false
	return true


func _rebuild_visible_thread_ids() -> void:
	_visible_thread_ids.clear()
	var prioritized: Array[StringName] = []
	var others: Array[StringName] = []

	for canonical: String in CANONICAL_CONTACT_ORDER:
		for tid: StringName in _thread_insertion_order:
			if prioritized.has(tid) or not _all_threads.has(tid):
				continue
			var tdata: Dictionary = _all_threads[tid]
			if not _is_thread_allowed(tdata):
				continue
			var cname: String = String(tdata.get("contact_name", ""))
			if cname == canonical or cname.find(canonical) >= 0:
				prioritized.append(tid)
				break

	for tid: StringName in _thread_insertion_order:
		if prioritized.has(tid) or not _all_threads.has(tid):
			continue
		if _is_thread_allowed(_all_threads[tid]):
			others.append(tid)

	_visible_thread_ids.append_array(prioritized)
	_visible_thread_ids.append_array(others)


func _ensure_thread_bootstrapped(tid: StringName) -> void:
	if not _all_threads.has(tid) or not _thread_states.has(tid):
		return
	var st: Dictionary = _thread_states[tid]
	var cursor: int = int(st.get("cursor", 0))
	var msgs: Array = st.get("messages", []) as Array
	var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
	if cursor > 0 or not msgs.is_empty() or not pending.is_empty():
		return

	var tdata: Dictionary = _all_threads[tid]
	var turns: Array = tdata.get("turns", []) as Array
	while cursor < turns.size():
		var turn: Dictionary = turns[cursor] as Dictionary
		cursor += 1
		if String(turn.get("kind", "text")) == "choice":
			st["pending_choice_turn"] = turn
			break
		msgs.append(turn)

	st["cursor"] = cursor
	st["messages"] = msgs
	if cursor >= turns.size() and (st.get("pending_choice_turn", {}) as Dictionary).is_empty():
		st["completed"] = true


func _mark_thread_read(tid: StringName) -> void:
	if _thread_states.has(tid):
		_thread_states[tid]["unread"] = 0


func _find_silent_choice(pending_turn: Dictionary) -> Dictionary:
	var choices_raw: Variant = pending_turn.get("choices", [])
	if not (choices_raw is Array):
		return {}
	for item: Variant in (choices_raw as Array):
		if item is Dictionary:
			var c: Dictionary = item as Dictionary
			if bool(c.get("is_silent", false)):
				return c
	return {}


func _apply_choice_selection(tid: StringName, choice: Dictionary, schedule_followups: bool) -> void:
	if not _thread_states.has(tid) or not _all_threads.has(tid):
		return
	var st: Dictionary = _thread_states[tid]
	var msgs: Array = st.get("messages", []) as Array
	var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
	var choice_id_str: String = String(choice.get("choice_id", ""))
	var is_silent: bool = bool(choice.get("is_silent", false))
	var reply_text: String = String(choice.get("reply_text", "")).strip_edges()
	var reply_kind: String = String(choice.get("reply_kind", "text"))
	var warm_note: String = String(choice.get("warm_note", "")).strip_edges()
	var mute_thread: bool = bool(choice.get("mute_thread", false))

	var pending_turn_id: String = String(pending.get("turn_id", "choice"))
	var resolved_map: Dictionary = st.get("resolved_choices", {}) as Dictionary
	resolved_map[pending_turn_id] = choice_id_str
	st["resolved_choices"] = resolved_map
	st["pending_choice_turn"] = {}
	if mute_thread:
		st["muted"] = true

	var followups: Array = choice.get("followups", []) as Array
	var has_player_in_followups: bool = false
	for f_item: Variant in followups:
		if f_item is Dictionary and String((f_item as Dictionary).get("alignment", "")) == "player":
			has_player_in_followups = true
			break

	if not is_silent:
		if (reply_kind == "voice" or reply_kind == "voice_bar") and not String(choice.get("voice_ogg", "")).is_empty():
			msgs.append({
				"turn_id": "%s_reply_voice" % choice_id_str,
				"kind": "voice",
				"alignment": "player",
				"speaker": "我",
				"text": "",
				"ogg_path": String(choice.get("voice_ogg", "")),
				"transcript": String(choice.get("voice_transcript", reply_text)),
				"mandarin_gloss": "",
				"duration_sec": float(choice.get("voice_duration", 3.5)),
				"typing_delay_sec": 0.0,
				"time": "",
				"choices": [] as Array[Dictionary],
			})
		elif not reply_text.is_empty() and not has_player_in_followups:
			msgs.append({
				"turn_id": "%s_reply_text" % choice_id_str,
				"kind": "text",
				"alignment": "player",
				"speaker": "我",
				"text": reply_text,
				"ogg_path": "",
				"transcript": "",
				"mandarin_gloss": "",
				"duration_sec": 0.0,
				"typing_delay_sec": 0.0,
				"time": "",
				"choices": [] as Array[Dictionary],
			})
	elif warm_note.is_empty() and followups.is_empty():
		warm_note = "先不回，消息安静地留在屏幕里。"

	var queued: Array[Dictionary] = []
	for f_item: Variant in followups:
		if f_item is Dictionary:
			queued.append((f_item as Dictionary).duplicate(true))

	if not warm_note.is_empty():
		queued.append({
			"turn_id": "%s_warm_note" % choice_id_str,
			"kind": "system",
			"alignment": "system",
			"speaker": "系统",
			"text": warm_note,
			"ogg_path": "",
			"transcript": "",
			"mandarin_gloss": "",
			"duration_sec": 0.0,
			"typing_delay_sec": 0.35,
			"time": "",
			"choices": [] as Array[Dictionary],
		})

	# Advance remaining scripted turns in the thread up to the next choice (if any).
	var tdata: Dictionary = _all_threads[tid]
	var turns: Array = tdata.get("turns", []) as Array
	var cursor: int = int(st.get("cursor", 0))
	while cursor < turns.size():
		var next_turn: Dictionary = turns[cursor] as Dictionary
		cursor += 1
		queued.append(next_turn.duplicate(true))
		if String(next_turn.get("kind", "text")) == "choice":
			break
	st["cursor"] = cursor
	st["messages"] = msgs

	var meta: Dictionary = {
		"label": String(choice.get("label", "")),
		"reply_text": reply_text,
		"warm_note": warm_note,
		"mute_thread": mute_thread,
		"state_delta": (choice.get("state_delta", {}) as Dictionary).duplicate(true),
	}
	reply_selected.emit(tid, StringName(choice_id_str), is_silent, meta)

	if not schedule_followups or queued.is_empty():
		if queued.is_empty() and cursor >= turns.size():
			st["completed"] = true
		_refresh_all_views()
		return

	if _reduced_motion or not is_inside_tree() or not _is_open:
		_commit_turns_immediately(tid, queued)
		_refresh_all_views()
		_scroll_chat_to_bottom.call_deferred()
		return

	_enqueue_typing_turns(tid, queued)
	_refresh_all_views()
	_scroll_chat_to_bottom.call_deferred()


func _enqueue_typing_turns(tid: StringName, turns: Array[Dictionary]) -> void:
	_typing_target_thread_id = tid
	for item: Dictionary in turns:
		_typing_queue.append(item)
	_start_next_typing_step()


func _start_next_typing_step() -> void:
	if _typing_queue.is_empty():
		_cancel_typing()
		return
	var next_item: Dictionary = _typing_queue[0]
	var kind: String = String(next_item.get("kind", "text"))
	var alignment: String = String(next_item.get("alignment", "contact"))
	if kind == "choice" or alignment == "player":
		_deliver_next_queued_turn()
		return
	var delay: float = clampf(float(next_item.get("typing_delay_sec", 0.6)), 0.15, 1.4)
	_typing_active = true
	_typing_remaining_sec = delay
	_typing_dot_phase = 0.0
	if _typing_row != null:
		_typing_row.visible = (alignment == "contact")
	_update_typing_label_text()
	_update_header_sub_label()
	set_process(true)


func _deliver_next_queued_turn() -> void:
	if _typing_queue.is_empty():
		_cancel_typing()
		return
	var item: Dictionary = _typing_queue.pop_front() as Dictionary
	var tid: StringName = _typing_target_thread_id
	if _thread_states.has(tid):
		var st: Dictionary = _thread_states[tid]
		if String(item.get("kind", "text")) == "choice":
			st["pending_choice_turn"] = item
		else:
			var msgs: Array = st.get("messages", []) as Array
			msgs.append(item)
			st["messages"] = msgs
			if _typing_queue.is_empty():
				var tdata: Dictionary = _all_threads.get(tid, {}) as Dictionary
				var turns: Array = tdata.get("turns", []) as Array
				if int(st.get("cursor", 0)) >= turns.size() and (st.get("pending_choice_turn", {}) as Dictionary).is_empty():
					st["completed"] = true

	if _typing_queue.is_empty():
		_cancel_typing()
	else:
		_start_next_typing_step()

	_refresh_chat_and_replies()
	_scroll_chat_to_bottom.call_deferred()


func _commit_turns_immediately(tid: StringName, turns: Array[Dictionary]) -> void:
	if not _thread_states.has(tid):
		return
	var st: Dictionary = _thread_states[tid]
	var msgs: Array = st.get("messages", []) as Array
	for item: Dictionary in turns:
		if String(item.get("kind", "text")) == "choice":
			st["pending_choice_turn"] = item
		else:
			msgs.append(item)
	st["messages"] = msgs
	var tdata: Dictionary = _all_threads.get(tid, {}) as Dictionary
	var total_turns: Array = tdata.get("turns", []) as Array
	if int(st.get("cursor", 0)) >= total_turns.size() and (st.get("pending_choice_turn", {}) as Dictionary).is_empty():
		st["completed"] = true


func _flush_typing_queue_immediately() -> void:
	if _typing_queue.is_empty():
		_cancel_typing()
		return
	var tid: StringName = _typing_target_thread_id
	var remaining: Array[Dictionary] = _typing_queue.duplicate(true)
	_cancel_typing()
	_commit_turns_immediately(tid, remaining)
	_refresh_chat_and_replies()


func _cancel_typing() -> void:
	_typing_active = false
	_typing_remaining_sec = 0.0
	_typing_queue.clear()
	_typing_target_thread_id = &""
	if _typing_row != null:
		_typing_row.visible = false
	_update_header_sub_label()


# ---------------------------------------------------------------------------
# Internal: View Rendering (Sidebar, Bubbles, Voice Pills, Reply Pills)
# ---------------------------------------------------------------------------

func _refresh_all_views() -> void:
	if not _built:
		return
	_sync_view_mode_visibility()
	_style_view_tabs()
	if _view_mode == ViewMode.MOMENTS:
		_rebuild_moments_feed()
		_wire_focus_neighbors()
		return
	_rebuild_sidebar()
	_refresh_chat_and_replies()


func _refresh_chat_and_replies() -> void:
	if not _built:
		return
	_update_header()
	_rebuild_chat_bubbles()
	_rebuild_reply_pills()
	_wire_focus_neighbors()


func _update_header() -> void:
	if _active_thread_id == &"" or not _all_threads.has(_active_thread_id):
		_header_title_label.text = "消息"
		_header_sub_label.text = "暂无对话"
		_status_time_label.text = "23:47"
		return
	var tdata: Dictionary = _all_threads[_active_thread_id]
	_header_title_label.text = String(tdata.get("contact_name", "消息"))
	var t_label: String = String(tdata.get("time_label", "23:47"))
	_status_time_label.text = t_label if t_label.length() <= 10 else "23:47"
	_update_header_sub_label()


func _update_header_sub_label() -> void:
	if _header_sub_label == null:
		return
	if _typing_active and _typing_target_thread_id == _active_thread_id:
		_header_sub_label.text = "对方正在输入…"
		return
	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		_header_sub_label.text = ""
		return
	var st: Dictionary = _thread_states[_active_thread_id]
	if bool(st.get("muted", false)):
		_header_sub_label.text = "已设免打扰"
	else:
		var tdata: Dictionary = _all_threads[_active_thread_id]
		_header_sub_label.text = String(tdata.get("time_label", ""))


func _rebuild_sidebar() -> void:
	_clear_children(_sidebar_vbox)
	_sidebar_buttons.clear()

	var item_font_size: int = roundi(12.0 * _font_scale)
	var badge_font_size: int = roundi(11.0 * _font_scale)

	for i: int in range(_visible_thread_ids.size()):
		var tid: StringName = _visible_thread_ids[i]
		var tdata: Dictionary = _all_threads[tid]
		var st: Dictionary = _thread_states[tid]
		var is_active: bool = (tid == _active_thread_id)
		var short_name: String = String(tdata.get("short_name", ""))
		var unread: int = int(st.get("unread", 0))
		var is_muted: bool = bool(st.get("muted", false))

		var btn: Button = Button.new()
		btn.name = "ContactBtn_%d" % i
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, maxf(46.0, 42.0 * _font_scale))
		btn.clip_text = true
		btn.tooltip_text = String(tdata.get("contact_name", short_name))

		var idle_bg: Color = COLOR_SIDEBAR_ITEM_ACTIVE if is_active else COLOR_SIDEBAR_ITEM_IDLE
		var border_col: Color = COLOR_SIDEBAR_BORDER_ACTIVE if is_active else Color(0.32, 0.35, 0.40, 0.55)
		btn.add_theme_stylebox_override("normal", _make_stylebox(idle_bg, border_col, 2 if is_active else 1, 10, 6.0, 6.0, 6.0, 6.0, false))
		btn.add_theme_stylebox_override("hover", _make_stylebox(COLOR_SIDEBAR_ITEM_ACTIVE, COLOR_BRASS_FOCUS, 2, 10, 6.0, 6.0, 6.0, 6.0, false))
		btn.add_theme_stylebox_override("focus", _make_stylebox(COLOR_SIDEBAR_ITEM_ACTIVE, COLOR_BRASS_FOCUS, 2, 10, 6.0, 6.0, 6.0, 6.0, false))
		btn.add_theme_stylebox_override("pressed", _make_stylebox(COLOR_SIDEBAR_ITEM_ACTIVE, COLOR_BRASS_FOCUS, 2, 10, 6.0, 6.0, 6.0, 6.0, false))
		btn.pressed.connect(_on_sidebar_contact_pressed.bind(tid))

		var row: HBoxContainer = HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 6)
		btn.add_child(row)

		var margin_wrap: MarginContainer = MarginContainer.new()
		margin_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin_wrap.add_theme_constant_override("margin_left", 6)
		margin_wrap.add_theme_constant_override("margin_right", 6)
		margin_wrap.add_theme_constant_override("margin_top", 4)
		margin_wrap.add_theme_constant_override("margin_bottom", 4)
		btn.remove_child(row)
		margin_wrap.add_child(row)
		btn.add_child(margin_wrap)

		# Monogram avatar square
		var avatar_panel: PanelContainer = PanelContainer.new()
		avatar_panel.custom_minimum_size = Vector2(24.0, 24.0)
		avatar_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		avatar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var av_color: Color = AVATAR_PALETTE[i % AVATAR_PALETTE.size()]
		avatar_panel.add_theme_stylebox_override("panel", _make_stylebox(av_color, Color(1.0, 1.0, 1.0, 0.16), 1, 6, 0.0, 0.0, 0.0, 0.0, false))
		row.add_child(avatar_panel)

		var av_lbl: Label = Label.new()
		av_lbl.text = short_name.substr(0, 1) if not short_name.is_empty() else "聊"
		av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		av_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_lbl.add_theme_color_override("font_color", COLOR_INK_LIGHT)
		_apply_label_font(av_lbl, badge_font_size)
		avatar_panel.add_child(av_lbl)

		var name_lbl: Label = Label.new()
		name_lbl.text = short_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_color_override("font_color", COLOR_INK_LIGHT if is_active else COLOR_INK_SIDEBAR_SUB)
		_apply_label_font(name_lbl, item_font_size)
		row.add_child(name_lbl)

		if unread > 0 and not is_muted:
			var dot: _StatusDot = _StatusDot.new()
			dot.dot_color = COLOR_UNREAD_DOT
			dot.custom_minimum_size = Vector2(8.0, 8.0)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(dot)

		_sidebar_vbox.add_child(btn)
		_sidebar_buttons[tid] = btn


func _rebuild_chat_bubbles() -> void:
	_clear_children(_chat_vbox)
	_voice_buttons_by_turn.clear()
	_voice_glyphs_by_turn.clear()

	if _active_thread_id == &"" or not _all_threads.has(_active_thread_id):
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "此刻安静。"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(empty_lbl, roundi(13.0 * _font_scale))
		_chat_vbox.add_child(empty_lbl)
		return

	var tdata: Dictionary = _all_threads[_active_thread_id]
	var st: Dictionary = _thread_states[_active_thread_id]
	var is_group: bool = bool(tdata.get("is_group", false))
	var msgs: Array = st.get("messages", []) as Array
	var played_voices: Dictionary = st.get("played_voices", {}) as Dictionary

	for m_item: Variant in msgs:
		if not (m_item is Dictionary):
			continue
		var m: Dictionary = m_item as Dictionary
		var alignment: String = String(m.get("alignment", "contact"))
		var kind: String = String(m.get("kind", "text"))

		if alignment == "system" or kind == "system":
			_chat_vbox.add_child(_build_system_note_node(String(m.get("text", ""))))
		elif kind == "voice":
			var is_played: bool = bool(played_voices.get(String(m.get("turn_id", "")), false))
			_chat_vbox.add_child(_build_voice_bubble_row(m, is_group, is_played))
		else:
			_chat_vbox.add_child(_build_text_bubble_row(m, is_group))


func _build_system_note_node(note_text: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var pill: PanelContainer = PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_stylebox(COLOR_SYSTEM_PILL_BG, Color(0.75, 0.72, 0.66, 0.50), 1, 10, 10.0, 10.0, 4.0, 4.0, false))
	row.add_child(pill)

	var lbl: Label = Label.new()
	lbl.text = note_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(0.0, 0.0)
	lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
	_apply_label_font(lbl, roundi(11.5 * _font_scale))
	pill.add_child(lbl)

	# Keep system pill wrapped inside chat width
	var max_w: float = maxf(160.0, (_frame_panel.custom_minimum_size.x - BASE_SIDEBAR_WIDTH - 48.0))
	if note_text.length() * roundi(12.0 * _font_scale) > int(max_w):
		lbl.custom_minimum_size = Vector2(max_w, 0.0)
	return row


func _build_text_bubble_row(m: Dictionary, is_group: bool) -> Control:
	var is_player: bool = (String(m.get("alignment", "contact")) == "player")
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_END if is_player else BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_SHRINK_END if is_player else Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	if is_group and not is_player:
		var spk: Label = Label.new()
		spk.text = String(m.get("speaker", ""))
		spk.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(spk, roundi(10.5 * _font_scale))
		col.add_child(spk)

	var bubble: PanelContainer = PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: Color = COLOR_BUBBLE_PLAYER_BG if is_player else COLOR_BUBBLE_CONTACT_BG
	var bd: Color = COLOR_BUBBLE_PLAYER_BORDER if is_player else COLOR_BUBBLE_CONTACT_BORDER
	bubble.add_theme_stylebox_override("panel", _make_stylebox(bg, bd, 1, 12, 10.0, 10.0, 7.0, 7.0, false))
	col.add_child(bubble)

	var msg_text: String = String(m.get("text", ""))
	var font_sz: int = roundi(13.5 * _font_scale)
	var max_bubble_w: float = maxf(150.0, (_frame_panel.custom_minimum_size.x - BASE_SIDEBAR_WIDTH - 64.0))

	var lbl: Label = Label.new()
	lbl.text = msg_text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", COLOR_INK_DARK)
	_apply_label_font(lbl, font_sz)
	var est_w: float = _measure_text_width(msg_text, font_sz)
	lbl.custom_minimum_size.x = ceilf(minf(est_w, max_bubble_w))
	bubble.add_child(lbl)

	return row


func _build_voice_bubble_row(m: Dictionary, is_group: bool, is_played: bool) -> Control:
	var is_player: bool = (String(m.get("alignment", "contact")) == "player")
	var turn_id: String = String(m.get("turn_id", ""))
	var duration_sec: float = maxf(1.0, float(m.get("duration_sec", 4.0)))
	var transcript: String = String(m.get("transcript", ""))
	var is_currently_playing: bool = (not turn_id.is_empty() and turn_id == _active_voice_turn_id)

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_END if is_player else BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_SHRINK_END if is_player else Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	if is_group and not is_player:
		var spk: Label = Label.new()
		spk.text = String(m.get("speaker", ""))
		spk.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(spk, roundi(10.5 * _font_scale))
		col.add_child(spk)

	var pill_row: HBoxContainer = HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 6)
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pill_row)

	var pill_w: float = clampf(116.0 + duration_sec * 10.0, 128.0, maxf(160.0, _frame_panel.custom_minimum_size.x - BASE_SIDEBAR_WIDTH - 80.0))
	var btn: Button = Button.new()
	btn.name = "VoiceNotePill_%s" % turn_id
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(pill_w, maxf(36.0, 34.0 * _font_scale))
	btn.tooltip_text = "点击听语音"

	var base_bg: Color = COLOR_VOICE_PILL_PLAYER_BG if is_player else COLOR_VOICE_PILL_BG
	if is_currently_playing:
		base_bg = COLOR_VOICE_PILL_ACTIVE
	btn.add_theme_stylebox_override("normal", _make_stylebox(base_bg, COLOR_BUBBLE_PLAYER_BORDER, 1, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("hover", _make_stylebox(COLOR_VOICE_PILL_ACTIVE, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("focus", _make_stylebox(COLOR_VOICE_PILL_ACTIVE, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("pressed", _make_stylebox(COLOR_VOICE_PILL_ACTIVE, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.pressed.connect(_on_voice_note_pressed.bind(m))

	var inner_margin: MarginContainer = MarginContainer.new()
	inner_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_margin.add_theme_constant_override("margin_left", 10)
	inner_margin.add_theme_constant_override("margin_right", 10)
	inner_margin.add_theme_constant_override("margin_top", 4)
	inner_margin.add_theme_constant_override("margin_bottom", 4)
	btn.add_child(inner_margin)

	var inner_hbox: HBoxContainer = HBoxContainer.new()
	inner_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_hbox.add_theme_constant_override("separation", 8)
	inner_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_margin.add_child(inner_hbox)

	var wave: _VoiceWaveGlyph = _VoiceWaveGlyph.new()
	wave.custom_minimum_size = Vector2(20.0, 18.0)
	wave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave.set_playing(is_currently_playing, _voice_anim_phase, _reduced_motion)
	inner_hbox.add_child(wave)

	var dur_lbl: Label = Label.new()
	dur_lbl.text = "%d\"" % maxi(1, roundi(duration_sec))
	dur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dur_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dur_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dur_lbl.add_theme_color_override("font_color", COLOR_INK_DARK)
	_apply_label_font(dur_lbl, roundi(13.0 * _font_scale))
	inner_hbox.add_child(dur_lbl)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "播放中" if is_currently_playing else "语音"
	hint_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
	_apply_label_font(hint_lbl, roundi(11.0 * _font_scale))
	inner_hbox.add_child(hint_lbl)

	pill_row.add_child(btn)

	if not is_played and not is_player:
		var unread_dot: _StatusDot = _StatusDot.new()
		unread_dot.dot_color = COLOR_UNREAD_DOT
		unread_dot.custom_minimum_size = Vector2(8.0, 8.0)
		unread_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		unread_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill_row.add_child(unread_dot)

	if not turn_id.is_empty():
		_voice_buttons_by_turn[turn_id] = btn
		_voice_glyphs_by_turn[turn_id] = wave

	# Caption strip underneath voice note (always visible when captions_enabled or after played)
	if (_captions_enabled or is_played) and not transcript.is_empty():
		var cap_panel: PanelContainer = PanelContainer.new()
		cap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_panel.add_theme_stylebox_override("panel", _make_stylebox(Color(0.969, 0.953, 0.918, 0.92), COLOR_DIVIDER, 1, 8, 8.0, 8.0, 4.0, 4.0, false))
		col.add_child(cap_panel)

		var cap_lbl: Label = Label.new()
		cap_lbl.text = transcript
		cap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		var cap_font_sz: int = roundi(11.5 * _font_scale)
		_apply_label_font(cap_lbl, cap_font_sz)
		var max_cap_w: float = maxf(150.0, (_frame_panel.custom_minimum_size.x - BASE_SIDEBAR_WIDTH - 64.0))
		if _measure_text_width(transcript, cap_font_sz) > max_cap_w:
			cap_lbl.custom_minimum_size = Vector2(max_cap_w, 0.0)
		cap_panel.add_child(cap_lbl)

	return row


func _rebuild_reply_pills() -> void:
	_clear_children(_reply_vbox)
	_reply_buttons.clear()

	if _active_thread_id == &"" or not _thread_states.has(_active_thread_id):
		return
	if _typing_active and _typing_target_thread_id == _active_thread_id:
		return

	var st: Dictionary = _thread_states[_active_thread_id]
	var pending: Dictionary = st.get("pending_choice_turn", {}) as Dictionary
	if pending.is_empty():
		return

	var choices_raw: Variant = pending.get("choices", [])
	if not (choices_raw is Array):
		return

	var choices: Array = choices_raw as Array
	var shown: int = 0
	var pill_font_sz: int = roundi(13.0 * _font_scale)

	for item: Variant in choices:
		if shown >= MAX_REPLY_PILLS:
			break
		if not (item is Dictionary):
			continue
		var c: Dictionary = item as Dictionary
		var label_text: String = String(c.get("label", "")).strip_edges()
		if label_text.is_empty():
			continue
		var cid: StringName = StringName(String(c.get("choice_id", "choice_%d" % shown)))
		var is_silent: bool = bool(c.get("is_silent", false))

		var btn: Button = Button.new()
		btn.name = "ReplyPill_%d" % shown
		btn.text = label_text
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, maxf(34.0, 32.0 * _font_scale))
		if is_silent:
			_style_compact_button(btn, COLOR_SYSTEM_PILL_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, pill_font_sz)
		else:
			_style_compact_button(btn, COLOR_REPLY_IDLE_BG, COLOR_REPLY_HOVER_BG, COLOR_INK_LIGHT, pill_font_sz)
		btn.pressed.connect(_on_reply_pill_pressed.bind(cid))
		_reply_vbox.add_child(btn)
		_reply_buttons.append(btn)
		shown += 1


func _wire_focus_neighbors() -> void:
	if not _built or not is_inside_tree():
		return
	if is_instance_valid(_tab_chat_button) and is_instance_valid(_tab_moments_button):
		_tab_chat_button.focus_neighbor_right = _tab_moments_button.get_path()
		_tab_chat_button.focus_neighbor_left = _tab_moments_button.get_path()
		_tab_moments_button.focus_neighbor_left = _tab_chat_button.get_path()
		_tab_moments_button.focus_neighbor_right = _tab_chat_button.get_path()

	if _view_mode == ViewMode.MOMENTS:
		var m_chain: Array[Button] = []
		if is_instance_valid(_tab_moments_button):
			m_chain.append(_tab_moments_button)
		if is_instance_valid(_moments_close_button):
			m_chain.append(_moments_close_button)
		for ab: Button in _moments_action_buttons:
			if is_instance_valid(ab):
				m_chain.append(ab)
		if is_instance_valid(_moments_put_down_button):
			m_chain.append(_moments_put_down_button)
		for i: int in range(m_chain.size()):
			var b: Button = m_chain[i]
			b.focus_neighbor_top = m_chain[(i - 1 + m_chain.size()) % m_chain.size()].get_path()
			b.focus_neighbor_bottom = m_chain[(i + 1) % m_chain.size()].get_path()
		return

	var sb_list: Array[Button] = []
	for tid: StringName in _visible_thread_ids:
		if _sidebar_buttons.has(tid) and is_instance_valid(_sidebar_buttons[tid]):
			sb_list.append(_sidebar_buttons[tid])

	var right_first: Button = _put_down_button
	if not _reply_buttons.is_empty() and is_instance_valid(_reply_buttons[0]):
		right_first = _reply_buttons[0]
	elif is_instance_valid(_close_button):
		right_first = _close_button

	for i: int in range(sb_list.size()):
		var b: Button = sb_list[i]
		b.focus_neighbor_top = sb_list[(i - 1 + sb_list.size()) % sb_list.size()].get_path()
		b.focus_neighbor_bottom = sb_list[(i + 1) % sb_list.size()].get_path()
		if is_instance_valid(right_first):
			b.focus_neighbor_right = right_first.get_path()

	var right_chain: Array[Button] = []
	if is_instance_valid(_close_button):
		right_chain.append(_close_button)
	for turn_key: String in _voice_buttons_by_turn.keys():
		var vb: Button = _voice_buttons_by_turn[turn_key]
		if is_instance_valid(vb):
			right_chain.append(vb)
	for rb: Button in _reply_buttons:
		if is_instance_valid(rb):
			right_chain.append(rb)
	if is_instance_valid(_put_down_button):
		right_chain.append(_put_down_button)

	var left_anchor: Button = sb_list[0] if not sb_list.is_empty() else null
	if _sidebar_buttons.has(_active_thread_id) and is_instance_valid(_sidebar_buttons[_active_thread_id]):
		left_anchor = _sidebar_buttons[_active_thread_id]

	for i: int in range(right_chain.size()):
		var b: Button = right_chain[i]
		b.focus_neighbor_top = right_chain[(i - 1 + right_chain.size()) % right_chain.size()].get_path()
		b.focus_neighbor_bottom = right_chain[(i + 1) % right_chain.size()].get_path()
		if left_anchor != null and is_instance_valid(left_anchor):
			b.focus_neighbor_left = left_anchor.get_path()


func _focus_default_control() -> void:
	if not is_inside_tree() or not _is_open:
		return
	if _view_mode == ViewMode.MOMENTS:
		if not _moments_action_buttons.is_empty() and is_instance_valid(_moments_action_buttons[0]):
			_moments_action_buttons[0].grab_focus()
		elif is_instance_valid(_moments_put_down_button):
			_moments_put_down_button.grab_focus()
		return
	if not _reply_buttons.is_empty() and is_instance_valid(_reply_buttons[0]):
		_reply_buttons[0].grab_focus()
	elif is_instance_valid(_put_down_button):
		_put_down_button.grab_focus()
	elif _sidebar_buttons.has(_active_thread_id) and is_instance_valid(_sidebar_buttons[_active_thread_id]):
		_sidebar_buttons[_active_thread_id].grab_focus()


# ---------------------------------------------------------------------------
# Internal: Callbacks & Micro-Animations
# ---------------------------------------------------------------------------

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_phone(&"backdrop")


func _on_close_button_pressed() -> void:
	close_phone(&"close_button")


func _on_put_down_pressed() -> void:
	put_down_phone()


func _on_sidebar_contact_pressed(tid: StringName) -> void:
	select_thread(tid)


func _on_reply_pill_pressed(choice_id: StringName) -> void:
	choose_reply(choice_id)


func _on_tab_chat_pressed() -> void:
	set_view_mode(ViewMode.CHAT)


func _on_tab_moments_pressed() -> void:
	set_view_mode(ViewMode.MOMENTS)


func _on_moment_action_pressed(post_id: StringName, action_id: StringName) -> void:
	interact_moment(post_id, action_id)


func _sync_view_mode_visibility() -> void:
	if _body_hbox != null:
		_body_hbox.visible = (_view_mode == ViewMode.CHAT)
	if _moments_container != null:
		_moments_container.visible = (_view_mode == ViewMode.MOMENTS)


func _style_view_tabs() -> void:
	var tab_font_sz: int = roundi(12.5 * _font_scale)
	if _tab_chat_button != null:
		var chat_active: bool = (_view_mode == ViewMode.CHAT)
		var bg: Color = COLOR_SIDEBAR_ITEM_ACTIVE if chat_active else COLOR_SIDEBAR_ITEM_IDLE
		var ink: Color = COLOR_INK_LIGHT if chat_active else COLOR_INK_SIDEBAR_SUB
		_style_compact_button(_tab_chat_button, bg, COLOR_SIDEBAR_ITEM_ACTIVE, ink, tab_font_sz)
		_tab_chat_button.custom_minimum_size = Vector2(0.0, maxf(28.0, 26.0 * _font_scale))
	if _tab_moments_button != null:
		var mom_active: bool = (_view_mode == ViewMode.MOMENTS)
		var bg_m: Color = COLOR_SIDEBAR_ITEM_ACTIVE if mom_active else COLOR_SIDEBAR_ITEM_IDLE
		var ink_m: Color = COLOR_INK_LIGHT if mom_active else COLOR_INK_SIDEBAR_SUB
		_style_compact_button(_tab_moments_button, bg_m, COLOR_SIDEBAR_ITEM_ACTIVE, ink_m, tab_font_sz)
		_tab_moments_button.custom_minimum_size = Vector2(0.0, maxf(28.0, 26.0 * _font_scale))


func _register_normalized_moment(raw: Dictionary) -> StringName:
	var raw_id: String = String(raw.get("post_id", raw.get("id", ""))).strip_edges()
	if raw_id.is_empty():
		raw_id = "moment_%d" % _moment_insertion_order.size()
	var pid: StringName = StringName(raw_id)
	var safe_flag: bool = bool(raw.get("family_boundary_safe", true))
	var unlock_cond: String = String(raw.get("unlock_condition", ""))
	if unlock_cond.find("family_boundary_locked == false") >= 0:
		safe_flag = false

	var post: Dictionary = {
		"post_id": pid,
		"author_name": String(raw.get("author_name", "街坊")),
		"time_label": String(raw.get("time_label", "")),
		"location": String(raw.get("location", "")),
		"caption": String(raw.get("caption", "")),
		"photo_alt": String(raw.get("photo_alt", "")),
		"likes_preview": raw.get("likes_preview", []),
		"comments": raw.get("comments", []),
		"player_actions": raw.get("player_actions", []),
		"family_boundary_safe": safe_flag,
	}
	if not _all_moments.has(pid):
		_moment_insertion_order.append(pid)
	_all_moments[pid] = post
	return pid


func _is_moment_post_allowed(post: Dictionary) -> bool:
	if not _family_boundary_locked:
		return true
	if not bool(post.get("family_boundary_safe", true)):
		return false
	var author: String = String(post.get("author_name", ""))
	for forbidden_name: String in FAMILY_BOUNDARY_FORBIDDEN_NAMES:
		if author.find(forbidden_name) >= 0:
			return false
	var combined_text: String = String(post.get("caption", "")) + " " + String(post.get("photo_alt", ""))
	var comments_raw: Variant = post.get("comments", [])
	if comments_raw is Array:
		for c_item: Variant in (comments_raw as Array):
			if c_item is Dictionary:
				var cd: Dictionary = c_item as Dictionary
				var c_author: String = String(cd.get("author_name", ""))
				for forbidden_name: String in FAMILY_BOUNDARY_FORBIDDEN_NAMES:
					if c_author.find(forbidden_name) >= 0:
						return false
				combined_text += " " + String(cd.get("text", ""))
	for forbidden_txt: String in FAMILY_BOUNDARY_FORBIDDEN_TEXT:
		if combined_text.find(forbidden_txt) >= 0:
			return false
	return true


func _rebuild_visible_moment_ids() -> void:
	_visible_moment_ids.clear()
	for pid: StringName in _moment_insertion_order:
		if _all_moments.has(pid) and _is_moment_post_allowed(_all_moments[pid]):
			_visible_moment_ids.append(pid)


func _rebuild_moments_feed() -> void:
	_clear_children(_moments_vbox)
	_moments_action_buttons.clear()
	if _visible_moment_ids.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "此刻安静，还没有新动态。"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(empty_lbl, roundi(13.0 * _font_scale))
		_moments_vbox.add_child(empty_lbl)
		return

	var card_w: float = maxf(240.0, _frame_panel.custom_minimum_size.x - 56.0)
	for i: int in range(_visible_moment_ids.size()):
		var pid: StringName = _visible_moment_ids[i]
		var post: Dictionary = _all_moments[pid]
		_moments_vbox.add_child(_build_moment_card(post, i, card_w))


func _build_moment_card(post: Dictionary, index: int, max_text_w: float) -> Control:
	var pid: StringName = StringName(String(post.get("post_id", "")))
	var author: String = String(post.get("author_name", "街坊"))
	var time_lbl_txt: String = String(post.get("time_label", ""))
	var loc_txt: String = String(post.get("location", ""))
	var caption: String = String(post.get("caption", ""))
	var photo_alt: String = String(post.get("photo_alt", ""))
	var is_liked: bool = bool(_liked_moments.get(pid, false))
	var whisper_txt: String = String(_moment_whispers.get(pid, ""))

	var card: PanelContainer = PanelContainer.new()
	card.name = "MomentCard_%s" % String(pid)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_stylebox(COLOR_BUBBLE_CONTACT_BG, COLOR_BUBBLE_CONTACT_BORDER, 1, 12, 10.0, 10.0, 8.0, 8.0, false))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	# Author row
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	vbox.add_child(head_row)

	var av: PanelContainer = PanelContainer.new()
	av.custom_minimum_size = Vector2(26.0, 26.0)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var av_col: Color = AVATAR_PALETTE[index % AVATAR_PALETTE.size()]
	av.add_theme_stylebox_override("panel", _make_stylebox(av_col, Color(1.0, 1.0, 1.0, 0.16), 1, 6, 0.0, 0.0, 0.0, 0.0, false))
	head_row.add_child(av)

	var av_lbl: Label = Label.new()
	av_lbl.text = author.substr(0, 1) if not author.is_empty() else "邻"
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_color_override("font_color", COLOR_INK_LIGHT)
	_apply_label_font(av_lbl, roundi(12.0 * _font_scale))
	av.add_child(av_lbl)

	var meta_col: VBoxContainer = VBoxContainer.new()
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 1)
	head_row.add_child(meta_col)

	var author_lbl: Label = Label.new()
	author_lbl.text = author
	author_lbl.add_theme_color_override("font_color", COLOR_INK_DARK)
	_apply_label_font(author_lbl, roundi(13.5 * _font_scale))
	meta_col.add_child(author_lbl)

	var sub_parts: PackedStringArray = PackedStringArray()
	if not time_lbl_txt.is_empty():
		sub_parts.append(time_lbl_txt)
	if not loc_txt.is_empty():
		sub_parts.append(loc_txt)
	if not sub_parts.is_empty():
		var sub_lbl: Label = Label.new()
		sub_lbl.text = " · ".join(sub_parts)
		sub_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(sub_lbl, roundi(10.5 * _font_scale))
		meta_col.add_child(sub_lbl)

	# Caption
	if not caption.is_empty():
		var cap_lbl: Label = Label.new()
		cap_lbl.text = caption
		cap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap_lbl.custom_minimum_size = Vector2(max_text_w, 0.0)
		cap_lbl.add_theme_color_override("font_color", COLOR_INK_DARK)
		_apply_label_font(cap_lbl, roundi(13.0 * _font_scale))
		vbox.add_child(cap_lbl)

	# Photo-alt warm frame
	if not photo_alt.is_empty():
		var photo_box: PanelContainer = PanelContainer.new()
		photo_box.add_theme_stylebox_override("panel", _make_stylebox(COLOR_SYSTEM_PILL_BG, COLOR_DIVIDER, 1, 8, 8.0, 8.0, 6.0, 6.0, false))
		vbox.add_child(photo_box)
		var alt_lbl: Label = Label.new()
		alt_lbl.text = "图 · %s" % photo_alt
		alt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		alt_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(alt_lbl, roundi(11.5 * _font_scale))
		photo_box.add_child(alt_lbl)

	# Likes preview
	var likes_list: PackedStringArray = PackedStringArray()
	var raw_likes: Variant = post.get("likes_preview", [])
	if raw_likes is Array:
		for l_item: Variant in (raw_likes as Array):
			var l_name: String = String(l_item).strip_edges()
			if not l_name.is_empty():
				likes_list.append(l_name)
	if is_liked and not likes_list.has("我"):
		likes_list.append("我")
	if not likes_list.is_empty():
		var likes_lbl: Label = Label.new()
		likes_lbl.text = "♡ " + "、".join(likes_list)
		likes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		likes_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(likes_lbl, roundi(11.0 * _font_scale))
		vbox.add_child(likes_lbl)

	# Neighbor comments
	var raw_comments: Variant = post.get("comments", [])
	if raw_comments is Array and not (raw_comments as Array).is_empty():
		var cm_box: VBoxContainer = VBoxContainer.new()
		cm_box.add_theme_constant_override("separation", 2)
		vbox.add_child(cm_box)
		for c_item: Variant in (raw_comments as Array):
			if c_item is Dictionary:
				var cd: Dictionary = c_item as Dictionary
				var c_lbl: Label = Label.new()
				c_lbl.text = "%s：%s" % [String(cd.get("author_name", "")), String(cd.get("text", ""))]
				c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				c_lbl.add_theme_color_override("font_color", COLOR_INK_DARK)
				_apply_label_font(c_lbl, roundi(11.5 * _font_scale))
				cm_box.add_child(c_lbl)

	# Player actions row (点赞 / 静静划过)
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	vbox.add_child(act_row)

	var like_btn: Button = Button.new()
	like_btn.text = "已赞" if is_liked else "点赞"
	like_btn.focus_mode = Control.FOCUS_ALL
	like_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var like_bg: Color = COLOR_BUBBLE_PLAYER_BG if is_liked else COLOR_PUTDOWN_BG
	_style_compact_button(like_btn, like_bg, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_DARK, roundi(11.5 * _font_scale))
	like_btn.pressed.connect(_on_moment_action_pressed.bind(pid, &"like"))
	act_row.add_child(like_btn)
	_moments_action_buttons.append(like_btn)

	var pass_btn: Button = Button.new()
	pass_btn.text = "静静划过"
	pass_btn.focus_mode = Control.FOCUS_ALL
	pass_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_compact_button(pass_btn, COLOR_SYSTEM_PILL_BG, COLOR_PUTDOWN_HOVER_BG, COLOR_INK_MUTED, roundi(11.5 * _font_scale))
	pass_btn.pressed.connect(_on_moment_action_pressed.bind(pid, &"scroll_past"))
	act_row.add_child(pass_btn)
	_moments_action_buttons.append(pass_btn)

	if not whisper_txt.is_empty():
		var w_lbl: Label = Label.new()
		w_lbl.text = whisper_txt
		w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w_lbl.add_theme_color_override("font_color", COLOR_INK_MUTED)
		_apply_label_font(w_lbl, roundi(11.0 * _font_scale))
		vbox.add_child(w_lbl)

	return card


func _on_voice_note_pressed(m: Dictionary) -> void:
	var turn_id: String = String(m.get("turn_id", ""))
	var ogg_path: String = String(m.get("ogg_path", ""))
	var transcript: String = String(m.get("transcript", ""))
	var duration_sec: float = maxf(1.0, float(m.get("duration_sec", 4.0)))

	if _active_thread_id != &"" and _thread_states.has(_active_thread_id) and not turn_id.is_empty():
		var played: Dictionary = _thread_states[_active_thread_id].get("played_voices", {}) as Dictionary
		played[turn_id] = true
		_thread_states[_active_thread_id]["played_voices"] = played

	_active_voice_turn_id = turn_id
	_active_voice_remaining_sec = minf(duration_sec, VOICE_ANIM_DURATION_CAP_SEC)
	_voice_anim_phase = 0.0
	_rebuild_chat_bubbles()
	_wire_focus_neighbors()
	if _is_open and not _reduced_motion:
		set_process(true)

	voice_note_clicked.emit(ogg_path, transcript, duration_sec)


func _stop_voice_pill_animation() -> void:
	var prev_id: String = _active_voice_turn_id
	_active_voice_turn_id = ""
	_active_voice_remaining_sec = 0.0
	if not prev_id.is_empty() and _voice_glyphs_by_turn.has(prev_id):
		var glyph: _VoiceWaveGlyph = _voice_glyphs_by_turn[prev_id]
		if is_instance_valid(glyph):
			glyph.set_playing(false, 0.0, _reduced_motion)
	if _built and _is_open and not prev_id.is_empty():
		_rebuild_chat_bubbles()
		_wire_focus_neighbors()


func _update_typing_label_text() -> void:
	if _typing_label == null:
		return
	if _reduced_motion:
		_typing_label.text = "对方正在输入…"
		return
	var phase_idx: int = int(floorf(_typing_dot_phase)) % 3
	match phase_idx:
		0:
			_typing_label.text = "对方正在输入."
		1:
			_typing_label.text = "对方正在输入.."
		_:
			_typing_label.text = "对方正在输入…"


func _scroll_chat_to_bottom() -> void:
	if not _built or _chat_scroll == null or not is_instance_valid(_chat_scroll):
		return
	var vbar: VScrollBar = _chat_scroll.get_v_scroll_bar()
	if vbar != null:
		_chat_scroll.scroll_vertical = int(vbar.max_value)


func _on_viewport_resized() -> void:
	_apply_frame_geometry()
	if _is_open:
		_refresh_chat_and_replies()


func _finish_close(reason: StringName) -> void:
	_open_tween = null
	_hide_immediately()
	phone_closed.emit(reason)


func _hide_immediately() -> void:
	if not _built:
		return
	visible = false
	modulate.a = 0.0
	_is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


# ---------------------------------------------------------------------------
# Internal: StyleBox & Typography Helpers
# ---------------------------------------------------------------------------

func _apply_label_font(lbl: Label, size_px: int) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_size_override("font_size", maxi(10, size_px))
	if _font != null:
		lbl.add_theme_font_override("font", _font)


func _style_compact_button(btn: Button, bg: Color, hover_bg: Color, ink: Color, size_px: int) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", _make_stylebox(bg, Color(0.55, 0.52, 0.47, 0.45), 1, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("hover", _make_stylebox(hover_bg, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("focus", _make_stylebox(hover_bg, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_stylebox_override("pressed", _make_stylebox(hover_bg, COLOR_BRASS_FOCUS, 2, 12, 10.0, 10.0, 6.0, 6.0, false))
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_font_size_override("font_size", maxi(11, size_px))
	if _font != null:
		btn.add_theme_font_override("font", _font)


func _make_stylebox(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	ml: float,
	mr: float,
	mt: float,
	mb: float,
	with_shadow: bool
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = ml
	sb.content_margin_right = mr
	sb.content_margin_top = mt
	sb.content_margin_bottom = mb
	if with_shadow:
		sb.shadow_color = Color(0.04, 0.05, 0.08, 0.36)
		sb.shadow_size = 14
		sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func _make_top_rounded_stylebox(bg: Color, radius: int, ml: float, mr: float, mt: float, mb: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _make_stylebox(bg, Color.TRANSPARENT, 0, 0, ml, mr, mt, mb, false)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	return sb


func _make_bottom_left_stylebox(bg: Color, radius: int, ml: float, mr: float, mt: float, mb: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _make_stylebox(bg, Color.TRANSPARENT, 0, 0, ml, mr, mt, mb, false)
	sb.corner_radius_bottom_left = radius
	return sb


func _make_bottom_right_stylebox(bg: Color, radius: int, ml: float, mr: float, mt: float, mb: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _make_stylebox(bg, Color.TRANSPARENT, 0, 0, ml, mr, mt, mb, false)
	sb.corner_radius_bottom_right = radius
	return sb


func _measure_text_width(text: String, font_size: int) -> float:
	var f: Font = _font if _font != null else ThemeDB.fallback_font
	if f != null:
		return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	return float(text.length() * font_size)


func _shorten_contact_name(raw_name: String) -> String:
	var cleaned: String = raw_name.strip_edges()
	for canonical: String in CANONICAL_CONTACT_ORDER:
		if cleaned.find(canonical) >= 0:
			return "文件助手" if canonical == "文件传输助手" else canonical
	if cleaned.length() > 5:
		return cleaned.substr(0, 5)
	return cleaned


func _clear_children(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


# ---------------------------------------------------------------------------
# Internal: Built-in Grounded Fallback Threads (Standalone Resilience)
# ---------------------------------------------------------------------------

func _install_builtin_threads() -> void:
	var builtin: Array[Dictionary] = [
		{
			"thread_id": "builtin_guning",
			"contact_name": "顾宁",
			"family_boundary_safe": true,
			"time_label": "23:42",
			"unread_count": 1,
			"turns": [
				{"turn_id": "bg_1", "sender": "contact", "speaker": "顾宁", "kind": "text", "text": "你那边雨停了没"},
				{"turn_id": "bg_2", "sender": "contact", "speaker": "顾宁", "kind": "voice", "voice_res_path": "res://assets/audio/voices/lines/a3_vo_gu.ogg", "transcript": "碱水结明早放你门口，不用急着回。", "duration_sec": 4.2},
				{
					"turn_id": "bg_3",
					"kind": "player_choice",
					"choices": [
						{"choice_id": "bg_c1", "label": "刚煮上面", "is_silent": false, "reply_text": "刚煮上面，还没停", "contact_followup": "少放点辣，早点歇。"},
						{"choice_id": "bg_c2", "label": "明早拿", "is_silent": false, "reply_text": "谢谢，明早顺路拿", "contact_followup": "好，装保鲜盒里了。"},
						{"choice_id": "bg_c3", "label": "先不回", "is_silent": true, "reply_text": "", "warm_consequence": "把手机扣在桌角，雨声安静下来。"},
					],
				},
			],
		},
		{
			"thread_id": "builtin_chen_apo",
			"contact_name": "陈阿婆",
			"family_boundary_safe": true,
			"time_label": "22:55",
			"unread_count": 1,
			"turns": [
				{"turn_id": "bc_1", "sender": "contact", "speaker": "陈阿婆", "kind": "voice", "voice_res_path": "res://assets/audio/voices/lines/a3_vo_chen.ogg", "transcript": "保温桶先放你那儿，别急着洗。", "duration_sec": 6.1},
				{
					"turn_id": "bc_2",
					"kind": "player_choice",
					"choices": [
						{"choice_id": "bc_c1", "label": "趁热喝两口", "is_silent": false, "reply_text": "刚喝了两口，还烫着", "contact_followup": "好，明早空桶放门外就行。"},
						{"choice_id": "bc_c2", "label": "先不回", "is_silent": true, "reply_text": "", "warm_consequence": "怕吵醒阿婆，把手机轻轻放下了。"},
					],
				},
			],
		},
		{
			"thread_id": "builtin_azhen",
			"contact_name": "阿珍",
			"family_boundary_safe": true,
			"time_label": "23:10",
			"unread_count": 0,
			"turns": [
				{"turn_id": "bz_1", "sender": "contact", "speaker": "阿珍", "kind": "voice", "voice_res_path": "res://assets/audio/voices/lines/a3_vo_zhen.ogg", "transcript": "门口那个馒头是甜的，不用回。", "duration_sec": 6.6},
			],
		},
		{
			"thread_id": "builtin_zhoushu",
			"contact_name": "周叔",
			"family_boundary_safe": true,
			"time_label": "21:30",
			"unread_count": 0,
			"turns": [
				{"turn_id": "bzh_1", "sender": "contact", "speaker": "周叔", "kind": "text", "text": "阳台上晾衣杆我帮着收进檐下了。"},
			],
		},
		{
			"thread_id": "builtin_qiaoqiao",
			"contact_name": "乔乔",
			"family_boundary_safe": true,
			"time_label": "22:18",
			"unread_count": 0,
			"turns": [
				{"turn_id": "bq_1", "sender": "contact", "speaker": "乔乔", "kind": "text", "text": "先喝口热的，碗明早再刷。"},
			],
		},
		{
			"thread_id": "builtin_pengge",
			"contact_name": "彭哥",
			"family_boundary_safe": true,
			"time_label": "20:44",
			"unread_count": 0,
			"turns": [
				{"turn_id": "bp_1", "sender": "contact", "speaker": "彭哥", "kind": "text", "text": "那家面馆我记着呢，不要香菜。"},
			],
		},
		{
			"thread_id": "builtin_file_helper",
			"contact_name": "文件传输助手",
			"family_boundary_safe": true,
			"time_label": "23:28",
			"unread_count": 0,
			"turns": [
				{"turn_id": "bf_1", "sender": "player", "speaker": "我", "kind": "text", "text": "冷冻室第二格，鲜肉小馄饨。"},
				{"turn_id": "bf_2", "sender": "player", "speaker": "我", "kind": "text", "text": "明晚水开下锅，四分钟就好。"},
			],
		},
	]
	set_threads(builtin)


# ---------------------------------------------------------------------------
# Inner Minimal Procedural Vector Glyphs (Zero External Textures Required)
# ---------------------------------------------------------------------------

class _StatusDot extends Control:
	var dot_color: Color = Color(0.808, 0.435, 0.302, 1.0)

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(size * 0.5, maxf(2.5, r), dot_color)


class _VoiceWaveGlyph extends Control:
	var _playing: bool = false
	var _phase: float = 0.0
	var _reduced: bool = false

	func set_playing(playing: bool, phase: float, reduced: bool) -> void:
		_playing = playing
		_phase = phase
		_reduced = reduced
		queue_redraw()

	func _draw() -> void:
		var ink: Color = Color(0.20, 0.24, 0.19, 0.92)
		var origin: Vector2 = Vector2(3.0, size.y * 0.5)
		draw_circle(origin, 2.2, ink)
		var lit_arcs: int = 3
		if _playing and not _reduced:
			lit_arcs = (int(floorf(_phase * 3.5)) % 3) + 1
		for i: int in range(1, 4):
			if i > lit_arcs:
				continue
			var radius: float = 4.0 + float(i) * 3.8
			draw_arc(origin, radius, -0.58, 0.58, 10, ink, 1.6, true)
