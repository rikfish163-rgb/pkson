class_name Keepsake3DWorkbench
extends Control

## Real-Time Godot 4.8 3D SubViewport Keepsake Inspector & Act IV Wax-Seal Workbench
## for 《给明天留一份》 v10.0.
##
## Features:
## - Transparent-edge SubViewportContainer + SubViewport (MSAA_2X, own_world_3d)
## - Warm 2700K key light + cool rain rim light + soft WorldEnvironment ambient (Mobile & GL Compatibility safe)
## - Dynamic Blender .glb loader from res://assets/models/v10/<model_id>.glb
##   (supports both imported PackedScene and runtime GLTFDocument fallback, plus crafted warm 3D primitive fallback)
## - Smooth 360-degree mouse / touch / keyboard / single-tap orbit rotation + gentle idle turntable
##   (turntable frozen under reduced_motion; tap_replace_drag provides full single-tap parity)
## - Warm unbleached-linen memory inscription card (respects font_scale 1.0x/1.2x/1.35x and irreversible family_boundary_locked)
## - Keepsake selector strip covering all v10 3D props
## - Interactive Act IV 3D Wax-Seal Hold/Tap Ritual (heart_wax_seal_3d.glb, emitting wax_seal_stamped())
## - Strict AudioDriverDummy guard (_can_emit_hardware_audio), canonical AUD-4 SFX bus only,
##   and guaranteed _exit_tree() / prepare_shutdown() zero-leak cleanup.

signal close_requested()
signal keepsake_selected(model_id: String)
signal keepsake_loaded(model_id: String, used_fallback: bool)
signal orbit_changed(yaw_deg: float, pitch_deg: float, zoom: float)
signal angle_caption_changed(angle_key: String, caption: String)
signal wax_seal_progress_changed(progress_01: float)
signal wax_seal_stamped()
signal wax_seal_ritual_completed(model_id: String, inscription: String)

const MODELS_DIR: String = "res://assets/models/v10/"
const KEEPSAKES_STORY_DIR: String = "res://data/v10/keepsakes/"
const WAX_SEAL_MODEL_ID: String = "heart_wax_seal_3d"
const DEFAULT_MODEL_ID: String = "ceramic_mug_3d"
const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const STAMP_SFX_PATH: String = "res://assets/audio/sfx/sfx_paper_fold_stamp.ogg"
const CANONICAL_SFX_BUS: StringName = &"SFX"

const ANGLE_FRONT_MAX_DEG: float = 52.0
const ANGLE_BACK_MIN_DEG: float = 128.0
const ANGLE_LABELS: Dictionary[String, String] = {
	"front": "正面细看",
	"side": "侧面细看",
	"back": "背面细看",
}

const EXTRA_CHINESE_TITLES: Dictionary[String, String] = {
	"bamboo_clothes_pole_3d": "阳台竹晾衣杆",
	"bus_transit_card_3d": "公交交通卡",
	"electric_kettle_3d": "深夜电水壶",
	"enamel_teacup_set_3d": "红边搪瓷茶杯",
	"folded_towels_3d": "晒干的棉毛巾",
	"garlic_mesh_bag_3d": "网兜大蒜",
	"home_slippers_3d": "居家棉拖鞋",
	"house_keys_tag_3d": "旧门钥匙串",
	"osmanthus_jar_3d": "干桂花玻璃罐",
	"outage_lantern_3d": "停电应急手提灯",
	"parcel_box_twine_3d": "麻绳旧快递箱",
	"soy_milk_cup_3d": "温热豆浆杯",
	"steamed_bun_plate_3d": "甜馒头小瓷碟",
	"thermos_lunchbox_3d": "双层保温饭桶",
	"green_soda_bottle_3d": "绿玻璃汽水瓶",
	"cotton_cloth_shoes_3d": "藏青布鞋",
	"warm_paper_lantern_3d": "折纸床头灯",
}

const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const MIN_PITCH_DEG: float = -46.0
const MAX_PITCH_DEG: float = 58.0
const DEFAULT_YAW_DEG: float = -24.0
const DEFAULT_PITCH_DEG: float = 18.0
const DEFAULT_ZOOM: float = 0.92
const MIN_ZOOM: float = 0.58
const MAX_ZOOM: float = 1.45
const IDLE_TURNTABLE_DEG_PER_SEC: float = 13.0
const KEYBOARD_ORBIT_DEG_PER_SEC: float = 68.0
const TARGET_MODEL_EXTENT: float = 0.36
const PEDESTAL_TOP_Y: float = 0.012
const WAX_HOLD_DURATION_SEC: float = 1.05
const WAX_DECAY_RATE: float = 1.6

## Warm unbleached linen + smoked slate palette (WCAG AA >= 4.5:1, zero pure-black void).
const COLOR_BACKDROP: Color = Color(0.102, 0.122, 0.153, 0.72)
const COLOR_LINEN_PAPER: Color = Color(0.957, 0.937, 0.894, 0.97)
const COLOR_LINEN_CARD: Color = Color(0.925, 0.896, 0.838, 1.0)
const COLOR_LINEN_CARD_HOVER: Color = Color(0.898, 0.862, 0.794, 1.0)
const COLOR_LINEN_BORDER: Color = Color(0.816, 0.765, 0.678, 1.0)
const COLOR_STAGE_FRAME_BG: Color = Color(0.145, 0.165, 0.196, 0.86)
const COLOR_STAGE_FRAME_BORDER: Color = Color(0.675, 0.584, 0.451, 0.65)
const COLOR_INK_PRIMARY: Color = Color(0.169, 0.145, 0.125, 1.0)
const COLOR_INK_SECONDARY: Color = Color(0.353, 0.314, 0.278, 1.0)
const COLOR_BRASS_TEXT: Color = Color(0.490, 0.322, 0.133, 1.0)
const COLOR_BRASS_FOCUS: Color = Color(0.741, 0.525, 0.278, 1.0)
const COLOR_WAX_CRIMSON: Color = Color(0.655, 0.247, 0.212, 1.0)
const COLOR_WAX_CRIMSON_HOVER: Color = Color(0.733, 0.294, 0.251, 1.0)
const COLOR_WAX_STAMPED_BG: Color = Color(0.922, 0.867, 0.824, 1.0)
const COLOR_WAX_TEXT_ON_CRIMSON: Color = Color(0.980, 0.961, 0.933, 1.0)

const FORBIDDEN_FAMILY_TERMS: PackedStringArray = [
	"父母",
	"回家",
	"和解",
	"原谅",
	"家里",
]

## Curated catalog matching all 18 v10 Blender GLB props (grounded 2026 Chinese realism).
const DEFAULT_KEEPSAKE_CATALOG: Array[Dictionary] = [
	{
		"model_id": "ceramic_mug_3d",
		"title": "青灰粗陶杯",
		"subtitle": "周一清晨 · 窗台暖光",
		"inscription": "杯壁留着掌心刚捂出的余温，先给自己倒半杯热的。",
		"boundary_safe": true,
	},
	{
		"model_id": "noodle_bowl_3d",
		"title": "热汤面碗",
		"subtitle": "23:47 · 书桌一角",
		"inscription": "白雾慢吞吞漫过筷尖，夜里总得先吃口热乎的。",
		"boundary_safe": true,
	},
	{
		"model_id": "floral_thermos_3d",
		"title": "老式印花保温壶",
		"subtitle": "老楼走廊 · 隔壁留灯",
		"inscription": "陈阿婆搁在门边的暖水壶，塞子拧得松松的，方便单手倒。",
		"boundary_safe": true,
	},
	{
		"model_id": "desk_lamp_3d",
		"title": "褶皱灯罩小台灯",
		"subtitle": "出租屋 · 2700K 暖黄",
		"inscription": "拉绳轻轻一响，把雨声隔在窗外，只照亮眼前这一方桌面。",
		"boundary_safe": true,
	},
	{
		"model_id": "tangerine_peeled_3d",
		"title": "剥开的砂糖橘",
		"subtitle": "停电夜 · 指尖橘香",
		"inscription": "四瓣橘皮自然卷着，手指头沾了点清甜的酸气。",
		"boundary_safe": true,
	},
	{
		"model_id": "vintage_radio_3d",
		"title": "电池老收音机",
		"subtitle": "深夜电台 · 轻声陪伴",
		"inscription": "拨盘旋过沙沙雨噪，刚好落在一句不催人的晚安上。",
		"boundary_safe": true,
	},
	{
		"model_id": "porridge_bag_3d",
		"title": "帆布保温粥袋",
		"subtitle": "周日黄昏 · 门把手上",
		"inscription": "布结系得规规整整，隔着棉布还能摸出里头焖着的热气。",
		"boundary_safe": true,
	},
	{
		"model_id": "smartphone_3d",
		"title": "扣在桌上的手机",
		"subtitle": "免打扰 · 留给自己",
		"inscription": "屏幕朝下贴着木纹，今晚的消息可以等到明天再看。",
		"boundary_safe": true,
	},
	{
		"model_id": "red_plastic_stool_3d",
		"title": "夜摊红塑料凳",
		"subtitle": "雨棚底下 · 阿珍粥摊",
		"inscription": "凳面擦得干干净净，坐下来不用寒暄，喝完一碗就行。",
		"boundary_safe": true,
	},
	{
		"model_id": "folded_umbrella_3d",
		"title": "收拢的折叠伞",
		"subtitle": "门边墙角 · 沥干雨水",
		"inscription": "伞布还带着点凉意，安安静静靠在墙边等天放晴。",
		"boundary_safe": true,
	},
	{
		"model_id": "onigiri_pack_3d",
		"title": "便利店三角饭团",
		"subtitle": "末班车后 · 暖光货架",
		"inscription": "拉条顺手撕开一半，海苔还保持着刚拆封的脆响。",
		"boundary_safe": true,
	},
	{
		"model_id": "pothos_plant_3d",
		"title": "陶盆绿萝",
		"subtitle": "雨后阳台 · 慢叶垂蔓",
		"inscription": "叶尖挂着一颗水珠，不必急着长大，照样往光里伸。",
		"boundary_safe": true,
	},
	{
		"model_id": "wooden_photo_frame_3d",
		"title": "橡木日落相框",
		"subtitle": "周末傍晚 · 窗边微光",
		"inscription": "不修图也没关系，傍晚橘色的天本就足够耐看。",
		"boundary_safe": true,
	},
	{
		"model_id": "calendar_notebook_3d",
		"title": "棉麻手账本",
		"subtitle": "这个周末 · 留下的事",
		"inscription": "纸页翻开微微拱起，只记这一晚真实发生过的小事。",
		"boundary_safe": true,
	},
	{
		"model_id": "veggie_tote_3d",
		"title": "青菜塑料袋",
		"subtitle": "路过菜摊 · 顺手带回",
		"inscription": "一把小青菜两根香葱，明天中午也能给自己下碗面。",
		"boundary_safe": true,
	},
	{
		"model_id": "keepsake_wooden_tray_3d",
		"title": "橡木小物托盘",
		"subtitle": "周一清晨 · 桌面整理",
		"inscription": "把零碎念头妥帖放回盘里，桌面空出来，心也松一点。",
		"boundary_safe": true,
	},
	{
		"model_id": "balcony_window_frame_3d",
		"title": "铝合金推窗一角",
		"subtitle": "清晨微风 · 推开窗栓",
		"inscription": "搭扣咔哒一声松开，带着潮气的早风正好吹进来。",
		"boundary_safe": true,
	},
	{
		"model_id": "ginger_tea_cup_3d",
		"title": "姜片热茶杯",
		"subtitle": "深夜厨房 · 暖胃一口",
		"inscription": "切了两片薄姜泡在瓷杯里，辛辣过后从胃里慢慢暖开。",
		"boundary_safe": true,
	},
	{
		"model_id": "nightlight_plug_3d",
		"title": "暖黄小夜灯",
		"subtitle": "床头插座 · 留一盏光",
		"inscription": "不大不刺眼，半夜起夜不用摸黑，给自己留着这一寸亮。",
		"boundary_safe": true,
	},
	{
		"model_id": "watering_can_3d",
		"title": "阳台洒水壶",
		"subtitle": "雨后窗台 · 慢慢照料",
		"inscription": "水壶嘴细细淋过盆土，叶子和自己都不用赶时间。",
		"boundary_safe": true,
	},
	{
		"model_id": "wonton_box_3d",
		"title": "冻好的小馄饨盒",
		"subtitle": "冷冻室第二层 · 留给明天",
		"inscription": "整齐码在保鲜盒里，明天累得不想做饭时，烧开水就能吃。",
		"boundary_safe": true,
	},
	{
		"model_id": "heart_wax_seal_3d",
		"title": "胡桃木火漆封笺",
		"subtitle": "第四幕 · 留给明天",
		"inscription": "温热的陶红火漆压在棉纸折口，把这一夜轻轻封存好。",
		"boundary_safe": true,
		"is_wax_seal": true,
	},
]

var _ui_built: bool = false
var _is_open: bool = false
var _wax_seal_mode: bool = false
var _wax_seal_stamped: bool = false
var _wax_seal_holding: bool = false
var _wax_seal_progress: float = 0.0
var _wax_seal_phrase: String = "给明天留一份热乎的。"

var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _family_boundary_locked: bool = false

var _catalog: Array[Dictionary] = []
var _catalog_by_id: Dictionary[String, Dictionary] = {}
var _discovered_glb_ids: PackedStringArray = PackedStringArray()
var _story_by_model_id: Dictionary[String, Dictionary] = {}
var _loaded_story_pack_count: int = 0
var _current_model_id: String = ""
var _current_title: String = ""
var _current_subtitle: String = ""
var _current_inscription: String = ""
var _current_tactile_weight: String = ""
var _current_carryout_phrase: String = ""
var _current_angle_key: String = "front"
var _current_angle_caption: String = ""
var _used_fallback_mesh: bool = false

## Orbit camera state
var _yaw_deg: float = DEFAULT_YAW_DEG
var _target_yaw_deg: float = DEFAULT_YAW_DEG
var _pitch_deg: float = DEFAULT_PITCH_DEG
var _target_pitch_deg: float = DEFAULT_PITCH_DEG
var _zoom: float = DEFAULT_ZOOM
var _target_zoom: float = DEFAULT_ZOOM
var _dragging_stage: bool = false
var _active_touch_index: int = -1
var _last_pointer_pos: Vector2 = Vector2.ZERO
var _stamp_press_offset: float = 0.0

## UI nodes
var _font: Font = null
var _theme_cache: Theme = null
var _backdrop: ColorRect = null
var _outer_margin: MarginContainer = null
var _paper_panel: PanelContainer = null
var _header_title_label: Label = null
var _header_hint_label: Label = null
var _close_button: Button = null

var _stage_frame: PanelContainer = null
var _subviewport_container: SubViewportContainer = null
var _subviewport: SubViewport = null
var _stage_root_3d: Node3D = null
var _world_env: WorldEnvironment = null
var _key_light: DirectionalLight3D = null
var _rim_light: DirectionalLight3D = null
var _fill_light: OmniLight3D = null
var _camera_3d: Camera3D = null
var _pedestal_mesh: MeshInstance3D = null
var _orbit_pivot: Node3D = null
var _model_holder: Node3D = null
var _active_model_node: Node3D = null

var _orbit_left_btn: Button = null
var _orbit_reset_btn: Button = null
var _orbit_right_btn: Button = null
var _zoom_out_btn: Button = null
var _zoom_in_btn: Button = null
var _stage_badge_label: Label = null

var _info_scroll: ScrollContainer = null
var _inscription_card: PanelContainer = null
var _item_title_label: Label = null
var _item_subtitle_label: Label = null
var _item_tactile_weight_label: Label = null
var _item_angle_heading_label: Label = null
var _item_angle_caption_label: Label = null
var _item_inscription_label: Label = null
var _item_carryout_label: Label = null

var _wax_panel: PanelContainer = null
var _wax_title_label: Label = null
var _wax_prompt_label: Label = null
var _wax_progress_bar: ProgressBar = null
var _wax_action_button: Button = null
var _wax_tap_alt_button: Button = null
var _wax_status_label: Label = null

var _selector_scroll: ScrollContainer = null
var _selector_row: HBoxContainer = null
var _selector_buttons: Dictionary[String, Button] = {}

var _open_tween: Tween = null
var _stamp_tween: Tween = null
var _sfx_player: AudioStreamPlayer = null
var _cached_stamp_stream: AudioStream = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_default_catalog()
	_ensure_built()
	visible = false
	_is_open = false
	set_process(false)
	_sync_viewport_update_mode()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _is_open or not visible:
		set_process(false)
		return

	var dt: float = clampf(delta, 0.0, 0.1)
	var orbit_dirty: bool = false

	# Keyboard / gamepad continuous orbit when workbench is open.
	var key_yaw: float = 0.0
	var key_pitch: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		key_yaw -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		key_yaw += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		key_pitch += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		key_pitch -= 1.0

	if absf(key_yaw) > 0.001 or absf(key_pitch) > 0.001:
		_target_yaw_deg = wrapf(_target_yaw_deg + key_yaw * KEYBOARD_ORBIT_DEG_PER_SEC * dt, -180.0, 180.0)
		_target_pitch_deg = clampf(_target_pitch_deg + key_pitch * (KEYBOARD_ORBIT_DEG_PER_SEC * 0.65) * dt, MIN_PITCH_DEG, MAX_PITCH_DEG)
		orbit_dirty = true
	elif is_idle_turntable_active():
		_target_yaw_deg = wrapf(_target_yaw_deg + IDLE_TURNTABLE_DEG_PER_SEC * dt, -180.0, 180.0)
		orbit_dirty = true

	# Smooth orbit interpolation (instant under reduced_motion).
	if _reduced_motion:
		if absf(_yaw_deg - _target_yaw_deg) > 0.001 or absf(_pitch_deg - _target_pitch_deg) > 0.001 or absf(_zoom - _target_zoom) > 0.001:
			_yaw_deg = _target_yaw_deg
			_pitch_deg = _target_pitch_deg
			_zoom = _target_zoom
			orbit_dirty = true
	else:
		var blend: float = clampf(dt * 11.0, 0.0, 1.0)
		var yaw_diff: float = wrapf(_target_yaw_deg - _yaw_deg, -180.0, 180.0)
		if absf(yaw_diff) > 0.02 or absf(_target_pitch_deg - _pitch_deg) > 0.02 or absf(_target_zoom - _zoom) > 0.002:
			_yaw_deg = wrapf(_yaw_deg + yaw_diff * blend, -180.0, 180.0)
			_pitch_deg = lerpf(_pitch_deg, _target_pitch_deg, blend)
			_zoom = lerpf(_zoom, _target_zoom, blend)
			orbit_dirty = true

	if orbit_dirty:
		_apply_orbit_transform()

	# Wax-seal hold progression.
	if _wax_seal_mode and not _wax_seal_stamped:
		var prev_progress: float = _wax_seal_progress
		if _wax_seal_holding:
			_wax_seal_progress = clampf(_wax_seal_progress + dt / WAX_HOLD_DURATION_SEC, 0.0, 1.0)
		elif _wax_seal_progress > 0.0:
			_wax_seal_progress = maxf(0.0, _wax_seal_progress - dt * WAX_DECAY_RATE)

		if absf(_wax_seal_progress - prev_progress) > 0.0001:
			_apply_wax_progress_visuals()
			wax_seal_progress_changed.emit(_wax_seal_progress)
			if _wax_seal_progress >= 1.0:
				_complete_wax_seal_ritual()

	_refresh_process_gate()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_workbench()
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_R:
				reset_orbit()
				get_viewport().set_input_as_handled()
				return
			if key_ev.keycode == KEY_EQUAL or key_ev.keycode == KEY_KP_ADD:
				set_zoom(_target_zoom - 0.12)
				get_viewport().set_input_as_handled()
				return
			if key_ev.keycode == KEY_MINUS or key_ev.keycode == KEY_KP_SUBTRACT:
				set_zoom(_target_zoom + 0.12)
				get_viewport().set_input_as_handled()
				return

	if _wax_seal_mode and not _wax_seal_stamped:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			if _tap_replace_drag:
				trigger_wax_seal_tap()
			else:
				begin_wax_seal_hold()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_released("interact") or event.is_action_released("ui_accept"):
			if not _tap_replace_drag:
				end_wax_seal_hold()
			get_viewport().set_input_as_handled()
			return


# ==============================================================================
# Public Lifecycle & Settings API
# ==============================================================================

func open_workbench(initial_model_id: String = "", wax_seal_mode: bool = false) -> void:
	_ensure_built()
	if _catalog.is_empty():
		_init_default_catalog()
		_rebuild_selector_strip()

	_is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not is_in_group(&"qa_modal"):
		add_to_group(&"qa_modal")

	var target_id: String = initial_model_id.strip_edges()
	if wax_seal_mode:
		_wax_seal_mode = true
		if target_id.is_empty():
			target_id = WAX_SEAL_MODEL_ID
	else:
		_wax_seal_mode = (target_id == WAX_SEAL_MODEL_ID)
		if target_id.is_empty():
			target_id = _current_model_id if not _current_model_id.is_empty() else DEFAULT_MODEL_ID

	select_keepsake(target_id)
	_sync_wax_panel_state()
	_sync_viewport_update_mode()
	_refresh_process_gate()

	_kill_open_tween()
	if _reduced_motion or not is_inside_tree():
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		_open_tween = create_tween()
		_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.20)

	_focus_primary_control()


func close_workbench() -> void:
	if not _is_open and not visible:
		return
	_is_open = false
	_dragging_stage = false
	_active_touch_index = -1
	_wax_seal_holding = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")

	set_process(false)
	_sync_viewport_update_mode()
	_kill_open_tween()

	if _reduced_motion or not is_inside_tree():
		visible = false
		modulate.a = 1.0
		close_requested.emit()
		return

	_open_tween = create_tween()
	_open_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_open_tween.tween_property(self, "modulate:a", 0.0, 0.16)
	_open_tween.tween_callback(_finish_close)


func is_workbench_open() -> bool:
	return _is_open


func apply_settings(snapshot: Dictionary) -> void:
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot["font_scale"]))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot["reduced_motion"]))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot["tap_replace_drag"]))
	if snapshot.has("family_boundary_locked") and bool(snapshot["family_boundary_locked"]):
		set_family_boundary_locked(true)


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _reduced_motion:
		_yaw_deg = _target_yaw_deg
		_pitch_deg = _target_pitch_deg
		_zoom = _target_zoom
		_apply_orbit_transform()
	_refresh_header_hint()
	_refresh_process_gate()


func set_font_scale(scale_value: float) -> void:
	var sanitized: float = 1.0 if (is_nan(scale_value) or is_inf(scale_value)) else clampf(scale_value, MIN_FONT_SCALE, MAX_FONT_SCALE)
	if is_equal_approx(_font_scale, sanitized) and _theme_cache != null:
		return
	_font_scale = sanitized
	if _ui_built:
		_apply_theme_scale()


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled
	if _ui_built:
		_refresh_header_hint()
		_sync_wax_panel_state()


func set_family_boundary_locked(locked: bool) -> void:
	## Irreversible per session: once locked, never reverts to false.
	if locked:
		_family_boundary_locked = true
		if _ui_built:
			_rebuild_selector_strip()
			_refresh_inscription_labels()


func prepare_shutdown() -> void:
	_kill_open_tween()
	_kill_stamp_tween()
	_is_open = false
	_dragging_stage = false
	_active_touch_index = -1
	_wax_seal_holding = false
	set_process(false)

	if is_in_group(&"qa_modal"):
		remove_from_group(&"qa_modal")

	if _sfx_player != null and is_instance_valid(_sfx_player):
		_sfx_player.stop()
		_sfx_player.stream = null
	_cached_stamp_stream = null

	_clear_active_model()

	if _camera_3d != null and is_instance_valid(_camera_3d):
		_camera_3d.current = false
	if _world_env != null and is_instance_valid(_world_env):
		_world_env.environment = null
	if _subviewport != null and is_instance_valid(_subviewport):
		_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_subviewport.world_3d = null

	_selector_buttons.clear()
	_story_by_model_id.clear()
	_discovered_glb_ids = PackedStringArray()
	_loaded_story_pack_count = 0
	_theme_cache = null
	_font = null
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# ==============================================================================
# Public Keepsake Catalog, Dynamic GLB Discovery & Story Pack API
# ==============================================================================

func refresh_catalog() -> int:
	_init_default_catalog()
	if _ui_built:
		_rebuild_selector_strip()
		if not _current_model_id.is_empty():
			_sync_current_story_metadata(_current_model_id, false)
			_update_angle_caption(false)
			_refresh_inscription_labels()
	return _catalog.size()


func discover_all_glb_models(dir_path: String = MODELS_DIR) -> PackedStringArray:
	var found: Array[String] = []
	var seen: Dictionary[String, bool] = {}

	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		var abs_dir: String = ProjectSettings.globalize_path(dir_path)
		if DirAccess.dir_exists_absolute(abs_dir):
			dir = DirAccess.open(abs_dir)

	if dir != null:
		dir.list_dir_begin()
		var entry_name: String = dir.get_next()
		while not entry_name.is_empty():
			if not dir.current_is_dir() and entry_name.ends_with(".glb"):
				var mid: String = _normalize_model_id(entry_name)
				if not mid.is_empty() and not seen.has(mid):
					seen[mid] = true
					found.append(mid)
			entry_name = dir.get_next()
		dir.list_dir_end()

	found.sort()
	_discovered_glb_ids = PackedStringArray(found)

	# Merge any newly discovered .glb into the live selector catalog cleanly.
	for mid: String in found:
		if _catalog_by_id.has(mid):
			continue
		var entry: Dictionary = _build_catalog_entry_for_model(mid)
		_catalog.append(entry)
		_catalog_by_id[mid] = entry

	if _ui_built:
		_rebuild_selector_strip()
	return _discovered_glb_ids.duplicate()


func get_discovered_glb_ids() -> PackedStringArray:
	return _discovered_glb_ids.duplicate()


func load_workbench_story_packs(dir_path: String = KEEPSAKES_STORY_DIR) -> int:
	_story_by_model_id.clear()
	_loaded_story_pack_count = 0

	var dir: DirAccess = DirAccess.open(dir_path)
	var use_abs: bool = false
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if dir == null and DirAccess.dir_exists_absolute(abs_dir):
		dir = DirAccess.open(abs_dir)
		use_abs = true
	if dir == null:
		return 0

	var pack_files: Array[String] = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("workbench_stories_pack_") and fname.ends_with(".json"):
			pack_files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	pack_files.sort()

	var base_prefix: String = (abs_dir.path_join("")) if use_abs else dir_path
	if not base_prefix.ends_with("/"):
		base_prefix += "/"

	for pack_name: String in pack_files:
		var full_path: String = base_prefix + pack_name
		if not FileAccess.file_exists(full_path):
			continue
		var raw_text: String = FileAccess.get_file_as_string(full_path)
		if raw_text.strip_edges().is_empty():
			continue
		var parser := JSON.new()
		if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
			continue
		var root_dict: Dictionary = parser.data as Dictionary
		var pack_safe: bool = bool(root_dict.get("family_boundary_safe", true))
		var raw_stories: Variant = root_dict.get("stories", [])
		if not (raw_stories is Array):
			continue
		_loaded_story_pack_count += 1
		var stories_arr: Array = raw_stories as Array
		for raw_item: Variant in stories_arr:
			if not (raw_item is Dictionary):
				continue
			var item: Dictionary = raw_item as Dictionary
			var mid: String = _normalize_model_id(String(item.get("model_id", "")))
			if mid.is_empty():
				continue
			var angle_notes_clean: Dictionary[String, String] = {}
			var raw_angles: Variant = item.get("angle_notes", {})
			if raw_angles is Dictionary:
				var angles_dict: Dictionary = raw_angles as Dictionary
				for ak: Variant in angles_dict.keys():
					var k_str: String = String(ak).strip_edges().to_lower()
					var v_str: String = String(angles_dict[ak]).strip_edges()
					if not k_str.is_empty() and not v_str.is_empty():
						angle_notes_clean[k_str] = v_str
			var story_entry: Dictionary = {
				"model_id": mid,
				"title": String(item.get("title", "")).strip_edges(),
				"subtitle": String(item.get("subtitle", "")).strip_edges(),
				"origin_scene": String(item.get("origin_scene", "")).strip_edges(),
				"tactile_weight": String(item.get("tactile_weight", "")).strip_edges(),
				"angle_notes": angle_notes_clean,
				"carryout_phrase": String(item.get("carryout_phrase", "")).strip_edges(),
				"boundary_safe": bool(item.get("family_boundary_safe", pack_safe)),
				"boundary_alt_inscription": String(item.get("boundary_alt_inscription", "")).strip_edges(),
			}
			_story_by_model_id[mid] = story_entry
			_merge_story_into_catalog(mid, story_entry)

	return _story_by_model_id.size()


func get_loaded_story_pack_count() -> int:
	return _loaded_story_pack_count


func get_story_for_model(model_id: String) -> Dictionary:
	var clean_id: String = _normalize_model_id(model_id)
	if not _story_by_model_id.has(clean_id):
		return {}
	return (_story_by_model_id[clean_id] as Dictionary).duplicate(true)


func get_current_angle_key() -> String:
	return _current_angle_key


func get_current_angle_caption() -> String:
	return _sanitize_for_boundary(_current_angle_caption)


func get_current_tactile_weight() -> String:
	return _sanitize_for_boundary(_current_tactile_weight)

func set_keepsakes(entries: Array[Dictionary]) -> void:
	_catalog.clear()
	_catalog_by_id.clear()
	for raw: Dictionary in entries:
		var raw_id: String = _normalize_model_id(String(raw.get("model_id", "")))
		if raw_id.is_empty():
			continue
		var entry: Dictionary = {
			"model_id": raw_id,
			"title": String(raw.get("title", raw_id)),
			"subtitle": String(raw.get("subtitle", "")),
			"inscription": String(raw.get("inscription", "")),
			"boundary_safe": bool(raw.get("boundary_safe", true)),
			"boundary_alt_inscription": String(raw.get("boundary_alt_inscription", "")),
			"is_wax_seal": bool(raw.get("is_wax_seal", raw_id == WAX_SEAL_MODEL_ID)),
		}
		_catalog.append(entry)
		_catalog_by_id[raw_id] = entry

	if _catalog.is_empty():
		_init_default_catalog()

	if _ui_built:
		_rebuild_selector_strip()


func get_keepsake_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for entry: Dictionary in _catalog:
		if _family_boundary_locked and not bool(entry.get("boundary_safe", true)):
			continue
		ids.append(String(entry.get("model_id", "")))
	return ids


func select_keepsake(model_id: String) -> bool:
	_ensure_built()
	var clean_id: String = _normalize_model_id(model_id)
	if clean_id.is_empty():
		clean_id = DEFAULT_MODEL_ID

	var entry: Dictionary = _catalog_by_id.get(clean_id, {})
	if _family_boundary_locked and not entry.is_empty() and not bool(entry.get("boundary_safe", true)):
		clean_id = DEFAULT_MODEL_ID
		entry = _catalog_by_id.get(clean_id, {})

	var title: String = String(entry.get("title", _fallback_title_for(clean_id)))
	var subtitle: String = String(entry.get("subtitle", "桌面小物 · 细看一会"))
	var inscription: String = String(entry.get("inscription", "安安静静摆在暖灯下，留给明天的自己。"))
	if _family_boundary_locked and not String(entry.get("boundary_alt_inscription", "")).is_empty():
		inscription = String(entry.get("boundary_alt_inscription", ""))

	var loaded_glb: bool = load_keepsake(clean_id, title, inscription, subtitle)
	if clean_id == WAX_SEAL_MODEL_ID:
		_wax_seal_mode = true
	else:
		_wax_seal_mode = false
		_wax_seal_holding = false
	_sync_wax_panel_state()
	_highlight_selected_pill(clean_id)
	keepsake_selected.emit(clean_id)
	return loaded_glb


## Dynamically loads res://assets/models/v10/<model_id>.glb (or explicit res:// path).
## Returns true when a real .glb scene was instantiated, false when warm 3D primitive fallback was built.
func load_keepsake(model_id: String, title: String = "", inscription: String = "", subtitle: String = "") -> bool:
	_ensure_built()
	var clean_id: String = _normalize_model_id(model_id)
	if clean_id.is_empty():
		clean_id = DEFAULT_MODEL_ID

	_current_model_id = clean_id
	if not title.is_empty():
		_current_title = title
	elif _catalog_by_id.has(clean_id):
		var meta: Dictionary = _catalog_by_id[clean_id]
		_current_title = String(meta.get("title", _fallback_title_for(clean_id)))
	else:
		_current_title = _fallback_title_for(clean_id)

	if not subtitle.is_empty():
		_current_subtitle = subtitle
	elif _catalog_by_id.has(clean_id):
		var meta_sub: Dictionary = _catalog_by_id[clean_id]
		_current_subtitle = String(meta_sub.get("subtitle", "桌面小物 · 细看一会"))
	else:
		_current_subtitle = "桌面小物 · 细看一会"

	if not inscription.is_empty():
		_current_inscription = inscription
	elif _catalog_by_id.has(clean_id):
		var meta_ins: Dictionary = _catalog_by_id[clean_id]
		_current_inscription = String(meta_ins.get("inscription", "安安静静摆在暖灯下，留给明天的自己。"))
	else:
		_current_inscription = "安安静静摆在暖灯下，留给明天的自己。"

	_sync_current_story_metadata(clean_id, not inscription.is_empty())
	_clear_active_model()

	var resolved_path: String = _resolve_glb_path(model_id, clean_id)
	var instantiated: Node3D = _try_load_glb_scene(resolved_path)
	if instantiated != null:
		_used_fallback_mesh = false
		_active_model_node = instantiated
	else:
		_used_fallback_mesh = true
		_active_model_node = _build_warm_primitive_fallback(clean_id)

	_model_holder.add_child(_active_model_node)
	_normalize_model_transform(_active_model_node)
	_current_angle_key = ""
	_apply_orbit_transform()
	_refresh_inscription_labels()
	_refresh_stage_badge()
	_highlight_selected_pill(clean_id)
	_refresh_process_gate()

	keepsake_loaded.emit(clean_id, _used_fallback_mesh)
	return not _used_fallback_mesh


func get_current_model_id() -> String:
	return _current_model_id


func is_using_fallback_mesh() -> bool:
	return _used_fallback_mesh


func set_inscription(title: String, inscription: String, subtitle: String = "") -> void:
	_current_title = title
	_current_inscription = inscription
	if not subtitle.is_empty():
		_current_subtitle = subtitle
	if _ui_built:
		_refresh_inscription_labels()


# ==============================================================================
# Public Orbit & Turntable API
# ==============================================================================

func orbit_by(delta_yaw_deg: float, delta_pitch_deg: float) -> void:
	_target_yaw_deg = wrapf(_target_yaw_deg + delta_yaw_deg, -180.0, 180.0)
	_target_pitch_deg = clampf(_target_pitch_deg + delta_pitch_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)
	if _reduced_motion or not _is_open:
		_yaw_deg = _target_yaw_deg
		_pitch_deg = _target_pitch_deg
		_apply_orbit_transform()
	_refresh_process_gate()


func set_orbit_angles(yaw_deg: float, pitch_deg: float) -> void:
	_target_yaw_deg = wrapf(yaw_deg, -180.0, 180.0)
	_target_pitch_deg = clampf(pitch_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)
	_yaw_deg = _target_yaw_deg
	_pitch_deg = _target_pitch_deg
	_apply_orbit_transform()


func get_orbit_angles() -> Vector2:
	return Vector2(_yaw_deg, _pitch_deg)


func set_zoom(distance: float) -> void:
	_target_zoom = clampf(distance, MIN_ZOOM, MAX_ZOOM)
	if _reduced_motion or not _is_open:
		_zoom = _target_zoom
		_apply_orbit_transform()
	_refresh_process_gate()


func get_zoom() -> float:
	return _zoom


func reset_orbit() -> void:
	_target_yaw_deg = DEFAULT_YAW_DEG
	_target_pitch_deg = DEFAULT_PITCH_DEG
	_target_zoom = DEFAULT_ZOOM
	if _reduced_motion or not _is_open:
		_yaw_deg = _target_yaw_deg
		_pitch_deg = _target_pitch_deg
		_zoom = _target_zoom
		_apply_orbit_transform()
	_refresh_process_gate()


func is_idle_turntable_active() -> bool:
	return _is_open and visible and not _reduced_motion and not _dragging_stage and not _wax_seal_holding


# ==============================================================================
# Public Act IV Wax-Seal Ritual API
# ==============================================================================

func enter_wax_seal_ritual(inscription_phrase: String = "") -> void:
	_ensure_built()
	if not inscription_phrase.strip_edges().is_empty():
		_wax_seal_phrase = _sanitize_for_boundary(inscription_phrase.strip_edges())
	_wax_seal_mode = true
	_wax_seal_holding = false
	if not _is_open:
		open_workbench(WAX_SEAL_MODEL_ID, true)
	else:
		select_keepsake(WAX_SEAL_MODEL_ID)
		_wax_seal_mode = true
		_sync_wax_panel_state()
		_focus_primary_control()
	if not _wax_seal_phrase.is_empty():
		set_inscription("胡桃木火漆封笺", _wax_seal_phrase, "第四幕 · 留给明天")


func exit_wax_seal_ritual() -> void:
	_wax_seal_mode = false
	_wax_seal_holding = false
	if _ui_built:
		_sync_wax_panel_state()
		_refresh_process_gate()


func is_wax_seal_mode() -> bool:
	return _wax_seal_mode


func is_wax_seal_stamped() -> bool:
	return _wax_seal_stamped


func get_wax_seal_progress() -> float:
	return _wax_seal_progress


func begin_wax_seal_hold() -> void:
	if not _wax_seal_mode or _wax_seal_stamped:
		return
	if _tap_replace_drag:
		trigger_wax_seal_tap()
		return
	_wax_seal_holding = true
	_refresh_process_gate()


func end_wax_seal_hold() -> void:
	_wax_seal_holding = false
	_refresh_process_gate()


func trigger_wax_seal_tap() -> void:
	if not _wax_seal_mode:
		enter_wax_seal_ritual(_wax_seal_phrase)
	if _wax_seal_stamped:
		return
	_wax_seal_holding = false
	_wax_seal_progress = 1.0
	_apply_wax_progress_visuals()
	wax_seal_progress_changed.emit(1.0)
	_complete_wax_seal_ritual()


func reset_wax_seal_ritual() -> void:
	_kill_stamp_tween()
	_wax_seal_stamped = false
	_wax_seal_holding = false
	_wax_seal_progress = 0.0
	_stamp_press_offset = 0.0
	if _model_holder != null and is_instance_valid(_model_holder):
		_model_holder.position.y = 0.0
	if _ui_built:
		_apply_wax_progress_visuals()
		_sync_wax_panel_state()
		_refresh_process_gate()


# ==============================================================================
# Public Introspection Helpers (for QA & Integration)
# ==============================================================================

func get_subviewport() -> SubViewport:
	return _subviewport


func get_subviewport_container() -> SubViewportContainer:
	return _subviewport_container


func get_stage_camera() -> Camera3D:
	return _camera_3d


func get_active_model_root() -> Node3D:
	return _active_model_node


func get_active_inscription_text() -> String:
	return _sanitize_for_boundary(_current_inscription)


func get_debug_snapshot() -> Dictionary:
	return {
		"is_open": _is_open,
		"model_id": _current_model_id,
		"used_fallback_mesh": _used_fallback_mesh,
		"yaw_deg": _yaw_deg,
		"pitch_deg": _pitch_deg,
		"zoom": _zoom,
		"reduced_motion": _reduced_motion,
		"font_scale": _font_scale,
		"tap_replace_drag": _tap_replace_drag,
		"family_boundary_locked": _family_boundary_locked,
		"idle_turntable_active": is_idle_turntable_active(),
		"wax_seal_mode": _wax_seal_mode,
		"wax_seal_stamped": _wax_seal_stamped,
		"wax_seal_progress": _wax_seal_progress,
		"msaa_3d": _subviewport.msaa_3d if _subviewport != null else Viewport.MSAA_DISABLED,
		"transparent_bg": _subviewport.transparent_bg if _subviewport != null else false,
		"catalog_count": _catalog.size(),
		"discovered_glb_count": _discovered_glb_ids.size(),
		"story_pack_count": _loaded_story_pack_count,
		"story_model_count": _story_by_model_id.size(),
		"angle_key": _current_angle_key,
		"angle_caption": get_current_angle_caption(),
		"tactile_weight": get_current_tactile_weight(),
	}


# ==============================================================================
# Internal UI & 3D Stage Construction
# ==============================================================================

func _init_default_catalog() -> void:
	_catalog.clear()
	_catalog_by_id.clear()
	for raw: Dictionary in DEFAULT_KEEPSAKE_CATALOG:
		var dup: Dictionary = raw.duplicate(true)
		var mid: String = String(dup.get("model_id", ""))
		_catalog.append(dup)
		_catalog_by_id[mid] = dup
	load_workbench_story_packs(KEEPSAKES_STORY_DIR)
	discover_all_glb_models(MODELS_DIR)


func _build_catalog_entry_for_model(model_id: String) -> Dictionary:
	var story: Dictionary = _story_by_model_id.get(model_id, {})
	var title: String = String(story.get("title", "")).strip_edges()
	if title.is_empty():
		title = String(EXTRA_CHINESE_TITLES.get(model_id, _fallback_title_for(model_id)))
	var subtitle: String = String(story.get("subtitle", "")).strip_edges()
	if subtitle.is_empty():
		subtitle = "桌面小物 · 360° 细看"
	var inscription: String = ""
	var raw_angles: Variant = story.get("angle_notes", {})
	if raw_angles is Dictionary:
		var angles_dict: Dictionary = raw_angles as Dictionary
		inscription = String(angles_dict.get("front", "")).strip_edges()
	if inscription.is_empty():
		inscription = String(story.get("carryout_phrase", "")).strip_edges()
	if inscription.is_empty():
		inscription = "在暖灯下慢慢转一圈，留给明天的自己细看。"
	return {
		"model_id": model_id,
		"title": title,
		"subtitle": subtitle,
		"inscription": inscription,
		"tactile_weight": String(story.get("tactile_weight", "")).strip_edges(),
		"carryout_phrase": String(story.get("carryout_phrase", "")).strip_edges(),
		"boundary_safe": bool(story.get("boundary_safe", true)),
		"boundary_alt_inscription": String(story.get("boundary_alt_inscription", "")).strip_edges(),
		"is_wax_seal": model_id == WAX_SEAL_MODEL_ID,
	}


func _merge_story_into_catalog(model_id: String, story_entry: Dictionary) -> void:
	if not _catalog_by_id.has(model_id):
		return
	var target: Dictionary = _catalog_by_id[model_id]
	var s_title: String = String(story_entry.get("title", "")).strip_edges()
	if not s_title.is_empty():
		target["title"] = s_title
	var s_subtitle: String = String(story_entry.get("subtitle", "")).strip_edges()
	if not s_subtitle.is_empty():
		target["subtitle"] = s_subtitle
	var s_weight: String = String(story_entry.get("tactile_weight", "")).strip_edges()
	if not s_weight.is_empty():
		target["tactile_weight"] = s_weight
	var s_phrase: String = String(story_entry.get("carryout_phrase", "")).strip_edges()
	if not s_phrase.is_empty():
		target["carryout_phrase"] = s_phrase
	var raw_angles: Variant = story_entry.get("angle_notes", {})
	if raw_angles is Dictionary:
		var front_note: String = String((raw_angles as Dictionary).get("front", "")).strip_edges()
		if not front_note.is_empty():
			target["inscription"] = front_note
	target["boundary_safe"] = bool(story_entry.get("boundary_safe", target.get("boundary_safe", true)))
	var alt_txt: String = String(story_entry.get("boundary_alt_inscription", "")).strip_edges()
	if not alt_txt.is_empty():
		target["boundary_alt_inscription"] = alt_txt


func _sync_current_story_metadata(model_id: String, keep_explicit_inscription: bool) -> void:
	var story: Dictionary = _story_by_model_id.get(model_id, {})
	var cat: Dictionary = _catalog_by_id.get(model_id, {})
	_current_tactile_weight = String(story.get("tactile_weight", cat.get("tactile_weight", ""))).strip_edges()
	_current_carryout_phrase = String(story.get("carryout_phrase", cat.get("carryout_phrase", ""))).strip_edges()
	if not keep_explicit_inscription and not story.is_empty():
		var raw_angles: Variant = story.get("angle_notes", {})
		if raw_angles is Dictionary:
			var front_note: String = String((raw_angles as Dictionary).get("front", "")).strip_edges()
			if not front_note.is_empty():
				_current_inscription = front_note


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	_load_font()
	_build_theme()

	# Translucent backdrop closing on outside click.
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	# Outer responsive margin so panel always fits cleanly inside 1152x648 .. 1536x864.
	_outer_margin = MarginContainer.new()
	_outer_margin.name = "OuterMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_outer_margin.add_theme_constant_override("margin_left", 42)
	_outer_margin.add_theme_constant_override("margin_right", 42)
	_outer_margin.add_theme_constant_override("margin_top", 28)
	_outer_margin.add_theme_constant_override("margin_bottom", 28)
	add_child(_outer_margin)

	_paper_panel = PanelContainer.new()
	_paper_panel.name = "WorkbenchPaper"
	_paper_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_paper_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_paper_panel.add_theme_stylebox_override("panel", _make_paper_panel_style())
	_outer_margin.add_child(_paper_panel)

	var inner_margin := MarginContainer.new()
	inner_margin.name = "InnerMargin"
	inner_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_margin.add_theme_constant_override("margin_left", 20)
	inner_margin.add_theme_constant_override("margin_right", 20)
	inner_margin.add_theme_constant_override("margin_top", 14)
	inner_margin.add_theme_constant_override("margin_bottom", 14)
	_paper_panel.add_child(inner_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "RootVBox"
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	inner_margin.add_child(root_vbox)

	# --- Header Row ---
	var header_row := HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_row)

	_header_title_label = Label.new()
	_header_title_label.name = "HeaderTitle"
	_header_title_label.text = "书桌一角 · 物件细看"
	_header_title_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	header_row.add_child(_header_title_label)

	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(header_spacer)

	_header_hint_label = Label.new()
	_header_hint_label.name = "HeaderHint"
	_header_hint_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	header_row.add_child(_header_hint_label)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "收起"
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.pressed.connect(close_workbench)
	_style_quiet_button(_close_button, COLOR_INK_PRIMARY, COLOR_LINEN_CARD)
	header_row.add_child(_close_button)

	# --- Main Content Split (Left 3D Stage + Right Linen Card & Wax Ritual) ---
	var body_hbox := HBoxContainer.new()
	body_hbox.name = "BodyHBox"
	body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 16)
	root_vbox.add_child(body_hbox)

	# Left column: 3D SubViewport stage + accessible orbit buttons
	var stage_col := VBoxContainer.new()
	stage_col.name = "StageColumn"
	stage_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_col.size_flags_stretch_ratio = 1.28
	stage_col.add_theme_constant_override("separation", 8)
	body_hbox.add_child(stage_col)

	_stage_frame = PanelContainer.new()
	_stage_frame.name = "Stage3DFrame"
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.clip_contents = true
	_stage_frame.add_theme_stylebox_override("panel", _make_stage_frame_style())
	stage_col.add_child(_stage_frame)

	_build_3d_subviewport_stage()

	# Tactile orbit button bar (single-tap parity for tap_replace_drag & keyboard/gamepad).
	var orbit_bar := HBoxContainer.new()
	orbit_bar.name = "OrbitControlsBar"
	orbit_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orbit_bar.add_theme_constant_override("separation", 6)
	stage_col.add_child(orbit_bar)

	_orbit_left_btn = Button.new()
	_orbit_left_btn.name = "OrbitLeftButton"
	_orbit_left_btn.text = "左转"
	_orbit_left_btn.focus_mode = Control.FOCUS_ALL
	_orbit_left_btn.pressed.connect(_on_orbit_step_pressed.bind(-28.0))
	_style_quiet_button(_orbit_left_btn, COLOR_INK_PRIMARY, COLOR_LINEN_CARD)
	orbit_bar.add_child(_orbit_left_btn)

	_orbit_reset_btn = Button.new()
	_orbit_reset_btn.name = "OrbitResetButton"
	_orbit_reset_btn.text = "复位"
	_orbit_reset_btn.focus_mode = Control.FOCUS_ALL
	_orbit_reset_btn.pressed.connect(reset_orbit)
	_style_quiet_button(_orbit_reset_btn, COLOR_INK_SECONDARY, COLOR_LINEN_PAPER)
	orbit_bar.add_child(_orbit_reset_btn)

	_orbit_right_btn = Button.new()
	_orbit_right_btn.name = "OrbitRightButton"
	_orbit_right_btn.text = "右转"
	_orbit_right_btn.focus_mode = Control.FOCUS_ALL
	_orbit_right_btn.pressed.connect(_on_orbit_step_pressed.bind(28.0))
	_style_quiet_button(_orbit_right_btn, COLOR_INK_PRIMARY, COLOR_LINEN_CARD)
	orbit_bar.add_child(_orbit_right_btn)

	_zoom_out_btn = Button.new()
	_zoom_out_btn.name = "ZoomOutButton"
	_zoom_out_btn.text = "稍远"
	_zoom_out_btn.focus_mode = Control.FOCUS_ALL
	_zoom_out_btn.pressed.connect(_on_zoom_step_pressed.bind(0.14))
	_style_quiet_button(_zoom_out_btn, COLOR_INK_SECONDARY, COLOR_LINEN_PAPER)
	orbit_bar.add_child(_zoom_out_btn)

	_zoom_in_btn = Button.new()
	_zoom_in_btn.name = "ZoomInButton"
	_zoom_in_btn.text = "拉近"
	_zoom_in_btn.focus_mode = Control.FOCUS_ALL
	_zoom_in_btn.pressed.connect(_on_zoom_step_pressed.bind(-0.14))
	_style_quiet_button(_zoom_in_btn, COLOR_INK_SECONDARY, COLOR_LINEN_PAPER)
	orbit_bar.add_child(_zoom_in_btn)

	var orbit_spacer := Control.new()
	orbit_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orbit_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orbit_bar.add_child(orbit_spacer)

	_stage_badge_label = Label.new()
	_stage_badge_label.name = "StageBadgeLabel"
	_stage_badge_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	orbit_bar.add_child(_stage_badge_label)

	# Right column: Warm Linen Inscription Card + Act IV Wax-Seal Ritual Panel inside ScrollContainer
	_info_scroll = ScrollContainer.new()
	_info_scroll.name = "InfoScroll"
	_info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info_scroll.size_flags_stretch_ratio = 1.0
	_info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_info_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body_hbox.add_child(_info_scroll)

	var info_col := VBoxContainer.new()
	info_col.name = "InfoColumn"
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 10)
	_info_scroll.add_child(info_col)

	_inscription_card = PanelContainer.new()
	_inscription_card.name = "MemoryInscriptionCard"
	_inscription_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inscription_card.add_theme_stylebox_override("panel", _make_card_style())
	info_col.add_child(_inscription_card)

	var card_vbox := VBoxContainer.new()
	card_vbox.name = "InscriptionVBox"
	card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vbox.add_theme_constant_override("separation", 6)
	_inscription_card.add_child(card_vbox)

	_item_subtitle_label = Label.new()
	_item_subtitle_label.name = "ItemSubtitle"
	_item_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_subtitle_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	card_vbox.add_child(_item_subtitle_label)

	_item_title_label = Label.new()
	_item_title_label.name = "ItemTitle"
	_item_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_title_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	card_vbox.add_child(_item_title_label)

	_item_tactile_weight_label = Label.new()
	_item_tactile_weight_label.name = "ItemTactileWeight"
	_item_tactile_weight_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_tactile_weight_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	_item_tactile_weight_label.visible = false
	card_vbox.add_child(_item_tactile_weight_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = COLOR_LINEN_BORDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_vbox.add_child(divider)

	_item_angle_heading_label = Label.new()
	_item_angle_heading_label.name = "ItemAngleHeading"
	_item_angle_heading_label.text = "正面细看"
	_item_angle_heading_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	card_vbox.add_child(_item_angle_heading_label)

	_item_angle_caption_label = Label.new()
	_item_angle_caption_label.name = "ItemAngleCaption"
	_item_angle_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_angle_caption_label.add_theme_color_override("font_color", COLOR_INK_PRIMARY)
	card_vbox.add_child(_item_angle_caption_label)

	_item_inscription_label = Label.new()
	_item_inscription_label.name = "ItemInscription"
	_item_inscription_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_inscription_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	card_vbox.add_child(_item_inscription_label)

	_item_carryout_label = Label.new()
	_item_carryout_label.name = "ItemCarryoutPhrase"
	_item_carryout_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_carryout_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	_item_carryout_label.visible = false
	card_vbox.add_child(_item_carryout_label)

	# Act IV Wax-Seal Ritual Panel
	_wax_panel = PanelContainer.new()
	_wax_panel.name = "WaxSealRitualPanel"
	_wax_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wax_panel.add_theme_stylebox_override("panel", _make_card_style())
	info_col.add_child(_wax_panel)

	var wax_vbox := VBoxContainer.new()
	wax_vbox.name = "WaxSealVBox"
	wax_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wax_vbox.add_theme_constant_override("separation", 8)
	_wax_panel.add_child(wax_vbox)

	_wax_title_label = Label.new()
	_wax_title_label.name = "WaxSealTitle"
	_wax_title_label.text = "第四幕 · 火漆封笺"
	_wax_title_label.add_theme_color_override("font_color", COLOR_WAX_CRIMSON)
	wax_vbox.add_child(_wax_title_label)

	_wax_prompt_label = Label.new()
	_wax_prompt_label.name = "WaxSealPrompt"
	_wax_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wax_prompt_label.add_theme_color_override("font_color", COLOR_INK_SECONDARY)
	wax_vbox.add_child(_wax_prompt_label)

	_wax_progress_bar = ProgressBar.new()
	_wax_progress_bar.name = "WaxSealProgress"
	_wax_progress_bar.min_value = 0.0
	_wax_progress_bar.max_value = 100.0
	_wax_progress_bar.value = 0.0
	_wax_progress_bar.show_percentage = false
	_wax_progress_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_style_wax_progress_bar(_wax_progress_bar)
	wax_vbox.add_child(_wax_progress_bar)

	var wax_btn_row := HBoxContainer.new()
	wax_btn_row.name = "WaxButtonRow"
	wax_btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wax_btn_row.add_theme_constant_override("separation", 8)
	wax_vbox.add_child(wax_btn_row)

	_wax_action_button = Button.new()
	_wax_action_button.name = "WaxHoldButton"
	_wax_action_button.text = "按住落印"
	_wax_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wax_action_button.focus_mode = Control.FOCUS_ALL
	_wax_action_button.button_down.connect(_on_wax_button_down)
	_wax_action_button.button_up.connect(_on_wax_button_up)
	_wax_action_button.pressed.connect(_on_wax_button_pressed)
	_style_wax_button(_wax_action_button)
	wax_btn_row.add_child(_wax_action_button)

	_wax_tap_alt_button = Button.new()
	_wax_tap_alt_button.name = "WaxTapAltButton"
	_wax_tap_alt_button.text = "轻点落印"
	_wax_tap_alt_button.focus_mode = Control.FOCUS_ALL
	_wax_tap_alt_button.pressed.connect(trigger_wax_seal_tap)
	_style_quiet_button(_wax_tap_alt_button, COLOR_WAX_CRIMSON, COLOR_LINEN_PAPER)
	wax_btn_row.add_child(_wax_tap_alt_button)

	_wax_status_label = Label.new()
	_wax_status_label.name = "WaxStatusLabel"
	_wax_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wax_status_label.add_theme_color_override("font_color", COLOR_BRASS_TEXT)
	wax_vbox.add_child(_wax_status_label)

	# --- Bottom Keepsake Selector Strip ---
	var selector_box := PanelContainer.new()
	selector_box.name = "SelectorStripFrame"
	selector_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector_box.add_theme_stylebox_override("panel", _make_strip_style())
	root_vbox.add_child(selector_box)

	_selector_scroll = ScrollContainer.new()
	_selector_scroll.name = "KeepsakeSelectorScroll"
	_selector_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selector_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_selector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_selector_scroll.custom_minimum_size = Vector2(0.0, 44.0)
	selector_box.add_child(_selector_scroll)

	_selector_row = HBoxContainer.new()
	_selector_row.name = "KeepsakeSelectorRow"
	_selector_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_selector_row.add_theme_constant_override("separation", 8)
	_selector_scroll.add_child(_selector_row)

	# Guarded SFX player strictly on canonical AUD-4 SFX bus (never Master).
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "WorkbenchSfxPlayer"
	_sfx_player.bus = CANONICAL_SFX_BUS
	add_child(_sfx_player)

	_rebuild_selector_strip()
	_apply_theme_scale()
	_refresh_header_hint()
	_sync_wax_panel_state()


func _build_3d_subviewport_stage() -> void:
	_subviewport_container = SubViewportContainer.new()
	_subviewport_container.name = "Keepsake3DViewportContainer"
	_subviewport_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subviewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_subviewport_container.stretch = true
	_subviewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_subviewport_container.gui_input.connect(_on_stage_gui_input)
	_stage_frame.add_child(_subviewport_container)

	_subviewport = SubViewport.new()
	_subviewport.name = "Keepsake3DSubViewport"
	_subviewport.transparent_bg = true
	_subviewport.own_world_3d = true
	_subviewport.msaa_3d = Viewport.MSAA_2X
	_subviewport.handle_input_locally = false
	_subviewport.gui_disable_input = true
	_subviewport.size = Vector2i(512, 384)
	_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_subviewport_container.add_child(_subviewport)

	_stage_root_3d = Node3D.new()
	_stage_root_3d.name = "KeepsakeStageRoot3D"
	_subviewport.add_child(_stage_root_3d)

	# Soft warm WorldEnvironment (Mobile & GL Compatibility safe: explicit AMBIENT_SOURCE_COLOR + AgX).
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.16, 0.19, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.89, 0.80, 1.0)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	_world_env = WorldEnvironment.new()
	_world_env.name = "WorkbenchWorldEnvironment"
	_world_env.environment = env
	_stage_root_3d.add_child(_world_env)

	# Warm 2700K key light from upper front-right.
	_key_light = DirectionalLight3D.new()
	_key_light.name = "WarmKeyLight2700K"
	_key_light.light_color = Color(1.0, 0.835, 0.635, 1.0)
	_key_light.light_energy = 1.65
	_key_light.shadow_enabled = false
	_key_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	_stage_root_3d.add_child(_key_light)

	# Cool rain rim light from rear-left so silhouettes separate softly.
	_rim_light = DirectionalLight3D.new()
	_rim_light.name = "CoolRainRimLight"
	_rim_light.light_color = Color(0.57, 0.74, 0.96, 1.0)
	_rim_light.light_energy = 0.86
	_rim_light.shadow_enabled = false
	_rim_light.rotation_degrees = Vector3(-24.0, -142.0, 0.0)
	_stage_root_3d.add_child(_rim_light)

	# Gentle warm desk bounce fill light.
	_fill_light = OmniLight3D.new()
	_fill_light.name = "WarmDeskBounceLight"
	_fill_light.light_color = Color(1.0, 0.88, 0.72, 1.0)
	_fill_light.light_energy = 0.42
	_fill_light.omni_range = 3.2
	_fill_light.position = Vector3(-0.35, 0.22, 0.55)
	_stage_root_3d.add_child(_fill_light)

	# Camera3D (single current camera inside isolated own_world_3d).
	_camera_3d = Camera3D.new()
	_camera_3d.name = "KeepsakeCamera3D"
	_camera_3d.fov = 34.0
	_camera_3d.near = 0.04
	_camera_3d.far = 20.0
	_camera_3d.current = true
	_stage_root_3d.add_child(_camera_3d)

	# Orbit pivot holding subtle honey-oak desk coaster + active keepsake.
	_orbit_pivot = Node3D.new()
	_orbit_pivot.name = "OrbitPivot"
	_stage_root_3d.add_child(_orbit_pivot)

	var coaster := CylinderMesh.new()
	coaster.top_radius = 0.24
	coaster.bottom_radius = 0.255
	coaster.height = 0.024
	coaster.radial_segments = 36
	var coaster_mat := StandardMaterial3D.new()
	coaster_mat.albedo_color = Color(0.56, 0.41, 0.28, 1.0)
	coaster_mat.roughness = 0.74
	coaster_mat.metallic = 0.02
	_pedestal_mesh = MeshInstance3D.new()
	_pedestal_mesh.name = "OakCoasterPedestal"
	_pedestal_mesh.mesh = coaster
	_pedestal_mesh.material_override = coaster_mat
	_pedestal_mesh.position = Vector3(0.0, 0.0, 0.0)
	_orbit_pivot.add_child(_pedestal_mesh)

	_model_holder = Node3D.new()
	_model_holder.name = "ModelHolder"
	_orbit_pivot.add_child(_model_holder)

	_apply_orbit_transform()


# ==============================================================================
# 3D Model Loading & Warm Primitive Fallback
# ==============================================================================

func _resolve_glb_path(raw_input: String, clean_id: String) -> String:
	var trimmed: String = raw_input.strip_edges()
	if trimmed.begins_with("res://") and trimmed.ends_with(".glb"):
		return trimmed
	return MODELS_DIR + clean_id + ".glb"


func _try_load_glb_scene(res_path: String) -> Node3D:
	# Path 1: Godot imported PackedScene resource (preferred when --import ran).
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			var packed: PackedScene = res as PackedScene
			var inst: Node = packed.instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				var wrapper := Node3D.new()
				wrapper.name = "GlbWrapper"
				wrapper.add_child(inst)
				return wrapper

	# Path 2: Runtime GLTFDocument load for unimported .glb files on disk.
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var gltf_doc := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var err: Error = gltf_doc.append_from_file(abs_path, gltf_state)
		if err == OK:
			var generated: Node = gltf_doc.generate_scene(gltf_state)
			if generated is Node3D:
				return generated as Node3D
			if generated != null:
				var wrapper2 := Node3D.new()
				wrapper2.name = "GlbRuntimeWrapper"
				wrapper2.add_child(generated)
				return wrapper2

	return null


func _clear_active_model() -> void:
	if _active_model_node != null and is_instance_valid(_active_model_node):
		var parent_node: Node = _active_model_node.get_parent()
		if parent_node != null:
			parent_node.remove_child(_active_model_node)
		_active_model_node.free()
	_active_model_node = null


func _normalize_model_transform(model_root: Node3D) -> void:
	if model_root == null or not is_instance_valid(model_root):
		return
	model_root.position = Vector3.ZERO
	model_root.rotation = Vector3.ZERO
	model_root.scale = Vector3.ONE

	var bounds_info: Dictionary = _compute_local_aabb(model_root, Transform3D.IDENTITY)
	if not bool(bounds_info.get("valid", false)):
		model_root.position = Vector3(0.0, PEDESTAL_TOP_Y, 0.0)
		return

	var box: AABB = bounds_info["aabb"]
	var max_dim: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	if max_dim <= 0.0001:
		model_root.position = Vector3(0.0, PEDESTAL_TOP_Y, 0.0)
		return

	var uniform_scale: float = clampf(TARGET_MODEL_EXTENT / max_dim, 0.15, 6.0)
	model_root.scale = Vector3.ONE * uniform_scale
	var center_xz: Vector2 = Vector2(box.position.x + box.size.x * 0.5, box.position.z + box.size.z * 0.5)
	var min_y: float = box.position.y
	model_root.position = Vector3(
		-center_xz.x * uniform_scale,
		PEDESTAL_TOP_Y - min_y * uniform_scale,
		-center_xz.y * uniform_scale
	)


func _compute_local_aabb(node: Node, parent_xform: Transform3D) -> Dictionary:
	var combined := AABB()
	var has_any: bool = false
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var local_box: AABB = mi.mesh.get_aabb()
			var transformed_box: AABB = _transform_aabb(local_box, cur_xform)
			combined = transformed_box
			has_any = true

	for child: Node in node.get_children():
		var child_res: Dictionary = _compute_local_aabb(child, cur_xform)
		if bool(child_res.get("valid", false)):
			var child_box: AABB = child_res["aabb"]
			if not has_any:
				combined = child_box
				has_any = true
			else:
				combined = combined.merge(child_box)

	return {"valid": has_any, "aabb": combined}


func _transform_aabb(box: AABB, xform: Transform3D) -> AABB:
	var corners: Array[Vector3] = [
		box.position,
		box.position + Vector3(box.size.x, 0.0, 0.0),
		box.position + Vector3(0.0, box.size.y, 0.0),
		box.position + Vector3(0.0, 0.0, box.size.z),
		box.position + Vector3(box.size.x, box.size.y, 0.0),
		box.position + Vector3(box.size.x, 0.0, box.size.z),
		box.position + Vector3(0.0, box.size.y, box.size.z),
		box.position + box.size,
	]
	var first: Vector3 = xform * corners[0]
	var out := AABB(first, Vector3.ZERO)
	for i: int in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out


## Tasteful warm procedural 3D primitive fallback per keepsake category so missing GLBs still feel cozy & readable.
func _build_warm_primitive_fallback(model_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "WarmFallback_" + model_id

	if model_id == WAX_SEAL_MODEL_ID:
		# Folded cotton envelope + matte terracotta wax seal + walnut/brass stamp resting upright.
		var env_mesh := BoxMesh.new()
		env_mesh.size = Vector3(0.28, 0.018, 0.20)
		_add_primitive_part(root, "Envelope", env_mesh, _make_pbr_mat(Color(0.93, 0.90, 0.83), 0.86, 0.0), Vector3(0.0, 0.009, 0.0))

		var seal_mesh := CylinderMesh.new()
		seal_mesh.top_radius = 0.036
		seal_mesh.bottom_radius = 0.040
		seal_mesh.height = 0.012
		_add_primitive_part(root, "WaxDisc", seal_mesh, _make_pbr_mat(Color(0.68, 0.23, 0.20), 0.42, 0.05), Vector3(0.0, 0.022, 0.01))

		var brass_mesh := CylinderMesh.new()
		brass_mesh.top_radius = 0.024
		brass_mesh.bottom_radius = 0.030
		brass_mesh.height = 0.028
		_add_primitive_part(root, "BrassHead", brass_mesh, _make_pbr_mat(Color(0.79, 0.61, 0.31), 0.32, 0.82), Vector3(0.0, 0.044, 0.01))

		var handle_mesh := CapsuleMesh.new()
		handle_mesh.radius = 0.020
		handle_mesh.height = 0.11
		_add_primitive_part(root, "WalnutHandle", handle_mesh, _make_pbr_mat(Color(0.36, 0.23, 0.15), 0.56, 0.04), Vector3(0.0, 0.112, 0.01))
		return root

	if model_id == "noodle_bowl_3d":
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.125
		bowl.bottom_radius = 0.072
		bowl.height = 0.095
		_add_primitive_part(root, "CeramicBowl", bowl, _make_pbr_mat(Color(0.86, 0.83, 0.77), 0.48, 0.04), Vector3(0.0, 0.048, 0.0))
		var broth := CylinderMesh.new()
		broth.top_radius = 0.112
		broth.bottom_radius = 0.108
		broth.height = 0.010
		_add_primitive_part(root, "Broth", broth, _make_pbr_mat(Color(0.84, 0.67, 0.40), 0.22, 0.02), Vector3(0.0, 0.084, 0.0))
		var chop := CylinderMesh.new()
		chop.top_radius = 0.004
		chop.bottom_radius = 0.005
		chop.height = 0.24
		var c1: MeshInstance3D = _add_primitive_part(root, "ChopstickA", chop, _make_pbr_mat(Color(0.74, 0.59, 0.36), 0.62, 0.0), Vector3(0.0, 0.102, 0.032))
		c1.rotation_degrees = Vector3(0.0, 12.0, 90.0)
		var c2: MeshInstance3D = _add_primitive_part(root, "ChopstickB", chop, _make_pbr_mat(Color(0.74, 0.59, 0.36), 0.62, 0.0), Vector3(0.0, 0.102, 0.050))
		c2.rotation_degrees = Vector3(0.0, 6.0, 90.0)
		return root

	if model_id == "floral_thermos_3d":
		var body := CylinderMesh.new()
		body.top_radius = 0.068
		body.bottom_radius = 0.074
		body.height = 0.24
		_add_primitive_part(root, "ThermosBody", body, _make_pbr_mat(Color(0.93, 0.89, 0.80), 0.38, 0.10), Vector3(0.0, 0.12, 0.0))
		var band := CylinderMesh.new()
		band.top_radius = 0.070
		band.bottom_radius = 0.072
		band.height = 0.065
		_add_primitive_part(root, "FloralBand", band, _make_pbr_mat(Color(0.76, 0.35, 0.28), 0.48, 0.05), Vector3(0.0, 0.13, 0.0))
		var cap := CylinderMesh.new()
		cap.top_radius = 0.042
		cap.bottom_radius = 0.046
		cap.height = 0.048
		_add_primitive_part(root, "CorkCap", cap, _make_pbr_mat(Color(0.70, 0.52, 0.35), 0.78, 0.0), Vector3(0.0, 0.264, 0.0))
		return root

	if model_id == "desk_lamp_3d":
		var base := CylinderMesh.new()
		base.top_radius = 0.072
		base.bottom_radius = 0.082
		base.height = 0.028
		_add_primitive_part(root, "OakBase", base, _make_pbr_mat(Color(0.58, 0.42, 0.26), 0.65, 0.02), Vector3(0.0, 0.014, 0.0))
		var stem := CylinderMesh.new()
		stem.top_radius = 0.010
		stem.bottom_radius = 0.012
		stem.height = 0.16
		_add_primitive_part(root, "BrassStem", stem, _make_pbr_mat(Color(0.79, 0.63, 0.33), 0.30, 0.80), Vector3(0.0, 0.10, 0.0))
		var shade := CylinderMesh.new()
		shade.top_radius = 0.062
		shade.bottom_radius = 0.115
		shade.height = 0.125
		var shade_mat: StandardMaterial3D = _make_pbr_mat(Color(0.96, 0.90, 0.78), 0.85, 0.0)
		shade_mat.emission_enabled = true
		shade_mat.emission = Color(1.0, 0.78, 0.45)
		shade_mat.emission_energy_multiplier = 0.65
		_add_primitive_part(root, "PleatedShade", shade, shade_mat, Vector3(0.0, 0.21, 0.0))
		return root

	if model_id == "tangerine_peeled_3d":
		var fruit := SphereMesh.new()
		fruit.radius = 0.068
		fruit.height = 0.115
		_add_primitive_part(root, "TangerineFruit", fruit, _make_pbr_mat(Color(0.92, 0.50, 0.16), 0.52, 0.0), Vector3(0.0, 0.064, 0.0))
		for i: int in range(4):
			var peel := BoxMesh.new()
			peel.size = Vector3(0.055, 0.014, 0.082)
			var angle: float = float(i) * PI * 0.5
			var pos := Vector3(cos(angle) * 0.068, 0.022, sin(angle) * 0.068)
			var p_inst: MeshInstance3D = _add_primitive_part(root, "Peel_" + str(i), peel, _make_pbr_mat(Color(0.89, 0.44, 0.12), 0.65, 0.0), pos)
			p_inst.rotation.y = -angle
		return root

	if model_id == "vintage_radio_3d":
		var body := BoxMesh.new()
		body.size = Vector3(0.24, 0.145, 0.092)
		_add_primitive_part(root, "RadioCabinet", body, _make_pbr_mat(Color(0.69, 0.74, 0.65), 0.56, 0.04), Vector3(0.0, 0.0725, 0.0))
		var dial := BoxMesh.new()
		dial.size = Vector3(0.18, 0.032, 0.012)
		var dial_mat: StandardMaterial3D = _make_pbr_mat(Color(0.97, 0.88, 0.67), 0.40, 0.0)
		dial_mat.emission_enabled = true
		dial_mat.emission = Color(1.0, 0.78, 0.42)
		dial_mat.emission_energy_multiplier = 0.55
		_add_primitive_part(root, "DialStrip", dial, dial_mat, Vector3(0.0, 0.106, 0.046))
		var knob := CylinderMesh.new()
		knob.top_radius = 0.018
		knob.bottom_radius = 0.020
		knob.height = 0.020
		var knob_inst: MeshInstance3D = _add_primitive_part(root, "BrassKnob", knob, _make_pbr_mat(Color(0.79, 0.62, 0.31), 0.30, 0.78), Vector3(0.075, 0.052, 0.052))
		knob_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		return root

	# Default warm stoneware tea mug fallback (also fits ceramic_mug_3d and general keepsakes).
	var cup := CylinderMesh.new()
	cup.top_radius = 0.068
	cup.bottom_radius = 0.060
	cup.height = 0.118
	_add_primitive_part(root, "StonewareMug", cup, _make_pbr_mat(Color(0.64, 0.70, 0.64), 0.50, 0.04), Vector3(0.0, 0.059, 0.0))
	var tea := CylinderMesh.new()
	tea.top_radius = 0.059
	tea.bottom_radius = 0.058
	tea.height = 0.008
	_add_primitive_part(root, "WarmTea", tea, _make_pbr_mat(Color(0.74, 0.48, 0.22), 0.18, 0.02), Vector3(0.0, 0.106, 0.0))
	var handle := TorusMesh.new()
	handle.inner_radius = 0.022
	handle.outer_radius = 0.036
	var h_inst: MeshInstance3D = _add_primitive_part(root, "MugHandle", handle, _make_pbr_mat(Color(0.64, 0.70, 0.64), 0.50, 0.04), Vector3(0.068, 0.062, 0.0))
	h_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	return root


func _add_primitive_part(parent_node: Node3D, part_name: String, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent_node.add_child(mi)
	return mi


func _make_pbr_mat(albedo: Color, roughness_val: float, metallic_val: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	return mat


# ==============================================================================
# Orbit Input & Camera Transform
# ==============================================================================

func _on_stage_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging_stage = true
				_last_pointer_pos = mb.position
				_refresh_process_gate()
			else:
				_dragging_stage = false
				_refresh_process_gate()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(_target_zoom - 0.08)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(_target_zoom + 0.08)
		return

	if event is InputEventMouseMotion and _dragging_stage:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		orbit_by(mm.relative.x * 0.45, mm.relative.y * 0.35)
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and _active_touch_index == -1:
			_active_touch_index = st.index
			_dragging_stage = true
			_last_pointer_pos = st.position
			_refresh_process_gate()
		elif not st.pressed and st.index == _active_touch_index:
			_active_touch_index = -1
			_dragging_stage = false
			_refresh_process_gate()
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _active_touch_index:
			orbit_by(sd.relative.x * 0.48, sd.relative.y * 0.38)


func _apply_orbit_transform() -> void:
	if _orbit_pivot == null or not is_instance_valid(_orbit_pivot):
		return
	if _camera_3d == null or not is_instance_valid(_camera_3d):
		return

	_orbit_pivot.rotation_degrees = Vector3(0.0, _yaw_deg, 0.0)
	var pitch_rad: float = deg_to_rad(_pitch_deg)
	var look_target := Vector3(0.0, 0.14, 0.0)
	var cam_pos := Vector3(
		0.0,
		look_target.y + sin(pitch_rad) * _zoom,
		cos(pitch_rad) * _zoom
	)
	_camera_3d.look_at_from_position(cam_pos, look_target, Vector3.UP)
	_update_angle_caption(true)
	orbit_changed.emit(_yaw_deg, _pitch_deg, _zoom)


static func _compute_angle_key(yaw_deg: float) -> String:
	var norm_yaw: float = absf(wrapf(yaw_deg, -180.0, 180.0))
	if norm_yaw <= ANGLE_FRONT_MAX_DEG:
		return "front"
	if norm_yaw >= ANGLE_BACK_MIN_DEG:
		return "back"
	return "side"


func _update_angle_caption(emit_if_changed: bool) -> void:
	var next_key: String = _compute_angle_key(_yaw_deg)
	var next_caption: String = _resolve_angle_caption(_current_model_id, next_key)
	var changed: bool = (next_key != _current_angle_key) or (next_caption != _current_angle_caption)
	_current_angle_key = next_key
	_current_angle_caption = next_caption
	if changed:
		_refresh_inscription_labels()
		if emit_if_changed and not _current_model_id.is_empty():
			angle_caption_changed.emit(_current_angle_key, _sanitize_for_boundary(_current_angle_caption))


func _resolve_angle_caption(model_id: String, angle_key: String) -> String:
	if _story_by_model_id.has(model_id):
		var story: Dictionary = _story_by_model_id[model_id]
		var raw_angles: Variant = story.get("angle_notes", {})
		if raw_angles is Dictionary:
			var angles_dict: Dictionary = raw_angles as Dictionary
			var specific: String = String(angles_dict.get(angle_key, "")).strip_edges()
			if not specific.is_empty():
				return specific
			var front_fb: String = String(angles_dict.get("front", "")).strip_edges()
			if not front_fb.is_empty():
				return front_fb
	return _current_inscription


func _on_orbit_step_pressed(delta_yaw: float) -> void:
	orbit_by(delta_yaw, 0.0)


func _on_zoom_step_pressed(delta_zoom: float) -> void:
	set_zoom(_target_zoom + delta_zoom)


# ==============================================================================
# Wax-Seal Ritual Internals
# ==============================================================================

func _on_wax_button_down() -> void:
	if not _tap_replace_drag:
		begin_wax_seal_hold()


func _on_wax_button_up() -> void:
	if not _tap_replace_drag:
		end_wax_seal_hold()


func _on_wax_button_pressed() -> void:
	if _tap_replace_drag:
		trigger_wax_seal_tap()


func _apply_wax_progress_visuals() -> void:
	if _wax_progress_bar != null and is_instance_valid(_wax_progress_bar):
		_wax_progress_bar.value = _wax_seal_progress * 100.0
	if _model_holder != null and is_instance_valid(_model_holder):
		if _reduced_motion:
			_stamp_press_offset = -0.010 if _wax_seal_stamped else 0.0
		else:
			_stamp_press_offset = -0.016 * _wax_seal_progress
		_model_holder.position.y = _stamp_press_offset


func _complete_wax_seal_ritual() -> void:
	if _wax_seal_stamped:
		return
	_wax_seal_stamped = true
	_wax_seal_holding = false
	_wax_seal_progress = 1.0
	_apply_wax_progress_visuals()
	_sync_wax_panel_state()
	_play_stamp_sfx_if_allowed()

	_kill_stamp_tween()
	if not _reduced_motion and is_inside_tree() and _model_holder != null and is_instance_valid(_model_holder):
		_stamp_tween = create_tween()
		_stamp_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_stamp_tween.tween_property(_model_holder, "position:y", -0.022, 0.12)
		_stamp_tween.tween_property(_model_holder, "position:y", -0.006, 0.24)

	wax_seal_stamped.emit()
	wax_seal_ritual_completed.emit(_current_model_id, _sanitize_for_boundary(_wax_seal_phrase))
	_refresh_process_gate()


func _sync_wax_panel_state() -> void:
	if _wax_panel == null or not is_instance_valid(_wax_panel):
		return
	_wax_panel.visible = _wax_seal_mode
	if _header_title_label != null and is_instance_valid(_header_title_label):
		_header_title_label.text = "留给明天 · 落印封笺" if _wax_seal_mode else "书桌一角 · 物件细看"
	if not _wax_seal_mode:
		return

	if _wax_seal_stamped:
		_wax_prompt_label.text = "这一份已经轻轻封好，留给明早醒来的自己。"
		_wax_action_button.text = "火漆已落"
		_wax_action_button.disabled = true
		_wax_tap_alt_button.visible = false
		_wax_status_label.text = "火漆已落 · 留给明天"
		_wax_progress_bar.value = 100.0
	else:
		_wax_action_button.disabled = false
		if _tap_replace_drag:
			_wax_prompt_label.text = "轻点下方按钮即可盖下温热的陶红火漆。"
			_wax_action_button.text = "轻点落印"
			_wax_tap_alt_button.visible = false
		else:
			_wax_prompt_label.text = "按住落印约一秒，或直接轻点右侧按钮盖下火漆。"
			_wax_action_button.text = "按住落印"
			_wax_tap_alt_button.visible = true
		_wax_status_label.text = "未落印 · 可随时细看或轻按封存"


func _play_stamp_sfx_if_allowed() -> void:
	if not _can_emit_hardware_audio():
		return
	if _sfx_player == null or not is_instance_valid(_sfx_player):
		return
	if _cached_stamp_stream == null and ResourceLoader.exists(STAMP_SFX_PATH):
		var res: Resource = ResourceLoader.load(STAMP_SFX_PATH)
		if res is AudioStream:
			_cached_stamp_stream = res as AudioStream
	if _cached_stamp_stream == null:
		return
	_sfx_player.bus = CANONICAL_SFX_BUS
	_sfx_player.stream = _cached_stamp_stream
	_sfx_player.volume_db = -3.0
	_sfx_player.play()


static func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


# ==============================================================================
# Selector Strip, Typography & Boundary Hygiene
# ==============================================================================

func _rebuild_selector_strip() -> void:
	if _selector_row == null or not is_instance_valid(_selector_row):
		return
	for child: Node in _selector_row.get_children():
		_selector_row.remove_child(child)
		child.queue_free()
	_selector_buttons.clear()

	for entry: Dictionary in _catalog:
		if _family_boundary_locked and not bool(entry.get("boundary_safe", true)):
			continue
		var mid: String = String(entry.get("model_id", ""))
		var title: String = String(entry.get("title", mid))
		var btn := Button.new()
		btn.name = "Pill_" + mid
		btn.text = title
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(select_keepsake.bind(mid))
		_style_quiet_button(btn, COLOR_INK_PRIMARY, COLOR_LINEN_PAPER)
		_selector_row.add_child(btn)
		_selector_buttons[mid] = btn

	_highlight_selected_pill(_current_model_id)


func _highlight_selected_pill(active_id: String) -> void:
	for mid: String in _selector_buttons.keys():
		var btn: Button = _selector_buttons[mid]
		if btn == null or not is_instance_valid(btn):
			continue
		if mid == active_id:
			var accent_bg: Color = COLOR_WAX_STAMPED_BG if mid == WAX_SEAL_MODEL_ID else COLOR_LINEN_CARD_HOVER
			var accent_ink: Color = COLOR_WAX_CRIMSON if mid == WAX_SEAL_MODEL_ID else COLOR_BRASS_TEXT
			_style_selected_pill_button(btn, accent_ink, accent_bg)
		else:
			_style_quiet_button(btn, COLOR_INK_PRIMARY, COLOR_LINEN_PAPER)


func _refresh_inscription_labels() -> void:
	if not _ui_built:
		return
	_item_title_label.text = _sanitize_for_boundary(_current_title)
	_item_subtitle_label.text = _sanitize_for_boundary(_current_subtitle)

	var weight_text: String = _sanitize_for_boundary(_current_tactile_weight)
	if _item_tactile_weight_label != null:
		_item_tactile_weight_label.visible = not weight_text.is_empty()
		_item_tactile_weight_label.text = "手感 · " + weight_text if not weight_text.is_empty() else ""

	var angle_label: String = String(ANGLE_LABELS.get(_current_angle_key, "正面细看"))
	var angle_caption: String = _sanitize_for_boundary(_current_angle_caption)
	var base_inscription: String = _sanitize_for_boundary(_current_inscription)

	if _item_angle_heading_label != null:
		_item_angle_heading_label.text = angle_label
		_item_angle_heading_label.visible = not angle_caption.is_empty()

	if _item_angle_caption_label != null:
		_item_angle_caption_label.text = angle_caption
		_item_angle_caption_label.visible = not angle_caption.is_empty()

	# Avoid repeating identical text twice when fallback uses primary inscription.
	var show_secondary_inscription: bool = (not base_inscription.is_empty()) and (base_inscription != angle_caption)
	_item_inscription_label.visible = show_secondary_inscription
	_item_inscription_label.text = base_inscription

	var carryout: String = _sanitize_for_boundary(_current_carryout_phrase)
	if _item_carryout_label != null:
		_item_carryout_label.visible = not carryout.is_empty()
		_item_carryout_label.text = "「" + carryout + "」" if not carryout.is_empty() else ""


func _refresh_stage_badge() -> void:
	if _stage_badge_label == null or not is_instance_valid(_stage_badge_label):
		return
	_stage_badge_label.text = "木桌小样" if _used_fallback_mesh else "3D 细看"


func _refresh_header_hint() -> void:
	if _header_hint_label == null or not is_instance_valid(_header_hint_label):
		return
	if _tap_replace_drag:
		_header_hint_label.text = "轻点下方按钮旋转 · Esc 收起"
	elif _reduced_motion:
		_header_hint_label.text = "拖动或方向键轻转 · 已静态展示"
	else:
		_header_hint_label.text = "拖动或方向键 360° 轻转 · 滚轮远近"


func _sanitize_for_boundary(text: String) -> String:
	if not _family_boundary_locked:
		return text
	for term: String in FORBIDDEN_FAMILY_TERMS:
		if text.contains(term):
			return "这一刻只留给此刻的自己，不必向任何人交代。"
	return text


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = ResourceLoader.load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_theme() -> void:
	_theme_cache = Theme.new()
	if _font != null:
		_theme_cache.default_font = _font
	theme = _theme_cache


func _apply_theme_scale() -> void:
	if _theme_cache == null:
		_build_theme()
	var base_size: int = maxi(14, int(round(16.0 * _font_scale)))
	_theme_cache.default_font_size = base_size
	if _header_title_label != null:
		_header_title_label.add_theme_font_size_override("font_size", int(round(20.0 * _font_scale)))
	if _header_hint_label != null:
		_header_hint_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))
	if _item_title_label != null:
		_item_title_label.add_theme_font_size_override("font_size", int(round(20.0 * _font_scale)))
	if _item_subtitle_label != null:
		_item_subtitle_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))
	if _item_tactile_weight_label != null:
		_item_tactile_weight_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))
	if _item_angle_heading_label != null:
		_item_angle_heading_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))
	if _item_angle_caption_label != null:
		_item_angle_caption_label.add_theme_font_size_override("font_size", int(round(15.0 * _font_scale)))
	if _item_inscription_label != null:
		_item_inscription_label.add_theme_font_size_override("font_size", int(round(15.0 * _font_scale)))
	if _item_carryout_label != null:
		_item_carryout_label.add_theme_font_size_override("font_size", int(round(14.0 * _font_scale)))
	if _wax_title_label != null:
		_wax_title_label.add_theme_font_size_override("font_size", int(round(17.0 * _font_scale)))
	if _wax_prompt_label != null:
		_wax_prompt_label.add_theme_font_size_override("font_size", int(round(14.0 * _font_scale)))
	if _wax_status_label != null:
		_wax_status_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))
	if _stage_badge_label != null:
		_stage_badge_label.add_theme_font_size_override("font_size", int(round(13.0 * _font_scale)))


func _sync_viewport_update_mode() -> void:
	if _subviewport == null or not is_instance_valid(_subviewport):
		return
	if _is_open and visible:
		_subviewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _refresh_process_gate() -> void:
	if not _is_open or not visible:
		set_process(false)
		return
	var needs_orbit_lerp: bool = (
		absf(wrapf(_target_yaw_deg - _yaw_deg, -180.0, 180.0)) > 0.02
		or absf(_target_pitch_deg - _pitch_deg) > 0.02
		or absf(_target_zoom - _zoom) > 0.002
	)
	var needs_wax_tick: bool = _wax_seal_mode and not _wax_seal_stamped and (_wax_seal_holding or _wax_seal_progress > 0.0)
	var needs_turntable: bool = is_idle_turntable_active()
	set_process(needs_orbit_lerp or needs_wax_tick or needs_turntable or _dragging_stage)


func _focus_primary_control() -> void:
	if _wax_seal_mode and _wax_action_button != null and is_instance_valid(_wax_action_button) and not _wax_action_button.disabled:
		_wax_action_button.grab_focus()
		return
	if _orbit_left_btn != null and is_instance_valid(_orbit_left_btn):
		_orbit_left_btn.grab_focus()
		return
	if _close_button != null and is_instance_valid(_close_button):
		_close_button.grab_focus()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_workbench()


func _finish_close() -> void:
	visible = false
	modulate.a = 1.0
	_sync_viewport_update_mode()
	close_requested.emit()


func _kill_open_tween() -> void:
	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = null


func _kill_stamp_tween() -> void:
	if _stamp_tween != null and _stamp_tween.is_valid():
		_stamp_tween.kill()
	_stamp_tween = null


static func _normalize_model_id(raw_id: String) -> String:
	var s: String = raw_id.strip_edges()
	if s.is_empty():
		return ""
	if s.contains("/"):
		s = s.get_file()
	if s.ends_with(".glb"):
		s = s.substr(0, s.length() - 4)
	return s


static func _fallback_title_for(model_id: String) -> String:
	return model_id.replace("_3d", "").replace("_", " ").capitalize()


# ==============================================================================
# StyleBox Helpers
# ==============================================================================

func _make_paper_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LINEN_PAPER
	sb.border_color = COLOR_LINEN_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0.08, 0.07, 0.06, 0.28)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func _make_stage_frame_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_STAGE_FRAME_BG
	sb.border_color = COLOR_STAGE_FRAME_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	return sb


func _make_card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LINEN_CARD
	sb.border_color = COLOR_LINEN_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb


func _make_strip_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_LINEN_CARD
	sb.border_color = COLOR_LINEN_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _style_quiet_button(btn: Button, ink: Color, bg: Color) -> void:
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_focus_color", COLOR_INK_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COLOR_INK_PRIMARY)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = COLOR_LINEN_BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_LINEN_CARD_HOVER
	hover.border_color = COLOR_BRASS_FOCUS

	var focus_sb: StyleBoxFlat = hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_selected_pill_button(btn: Button, ink: Color, bg: Color) -> void:
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = COLOR_BRASS_FOCUS
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_stylebox_override("focus", normal)


func _style_wax_button(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COLOR_WAX_TEXT_ON_CRIMSON)
	btn.add_theme_color_override("font_hover_color", COLOR_WAX_TEXT_ON_CRIMSON)
	btn.add_theme_color_override("font_focus_color", COLOR_WAX_TEXT_ON_CRIMSON)
	btn.add_theme_color_override("font_pressed_color", COLOR_WAX_TEXT_ON_CRIMSON)
	btn.add_theme_color_override("font_disabled_color", COLOR_BRASS_TEXT)

	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_WAX_CRIMSON
	normal.border_color = Color(0.51, 0.17, 0.14, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = COLOR_WAX_CRIMSON_HOVER

	var disabled_sb: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = COLOR_WAX_STAMPED_BG
	disabled_sb.border_color = COLOR_BRASS_FOCUS

	var focus_sb: StyleBoxFlat = hover.duplicate() as StyleBoxFlat
	focus_sb.set_border_width_all(2)
	focus_sb.border_color = COLOR_BRASS_FOCUS

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _style_wax_progress_bar(bar: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = COLOR_LINEN_PAPER
	bg.border_color = COLOR_LINEN_BORDER
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = COLOR_WAX_CRIMSON
	fill.set_corner_radius_all(5)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
