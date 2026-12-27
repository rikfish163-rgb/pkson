class_name RichDialoguePresenter
extends Control

## Rich Multi-Layer Dialogue & Inner-Monologue Presenter for 《给明天留一份》 v10.0.
## Enhances narrative depth while strictly preserving the 85% Pure Picture rule (<= 16% HUD budget):
## - Layer 1 (Bottom-above-subtitle): Gentle warm-parchment Inner Monologue Whisper
##   (thought_text <= 36 chars, guaranteed >= 18px vertical gap — NEVER overlapping
##   MinimalSubtitleBar, ChoicePills, or WeChatVoiceBar).
## - Layer 2 (Optional subtle badge): Quiet speaker role badge (e.g. "陈阿婆 · 隔壁", "阿珍 · 粥摊").
## - Layer 3 (Top-center): Quiet ambient radio whisper strip (alpha <= 0.82, <= 22 chars)
##   when background radio plays softly.
## Supports 1.0x / 1.2x / 1.35x elder font scaling, reduced_motion, tap_replace_drag,
## irreversible family_boundary_locked filtering, zero-mic parity, idle _process(false) gating,
## and zero-leak prepare_shutdown() / _exit_tree() teardown.

signal thought_shown(text: String)
signal thought_cleared()
signal role_badge_changed(badge_text: String)
signal radio_whisper_shown(text: String, station_label: String)
signal radio_whisper_cleared()
signal layout_updated(occlusion_ratio: float, within_budget: bool)
signal sequence_started(sequence_kind: StringName, sequence_id: String, title: String)
signal sequence_beat_presented(sequence_kind: StringName, beat_index: int, beat_data: Dictionary)
signal sequence_subtitle_requested(subtitle_text: String, speaker_display: String, beat_data: Dictionary)
signal sequence_choices_requested(choices: Array[Dictionary], beat_id: String)
signal sequence_voice_requested(voice_line_id: String, voice_key: String, bus_name: StringName)
signal sequence_sfx_requested(sfx_id: String, bus_name: StringName)
signal sequence_silence_requested(duration_sec: float)
signal sequence_choice_selected(choice_id: StringName, choice_data: Dictionary)
signal sequence_reply_presented(choice_data: Dictionary)
signal sequence_advance_requested()
signal sequence_finished(sequence_kind: StringName, sequence_id: String)

const SEQUENCE_KIND_DEEP_CONV: StringName = &"deep_conversation"
const SEQUENCE_KIND_INTERLUDE: StringName = &"interlude"
const SEQUENCE_KIND_MAINLINE: StringName = &"mainline"
const SEQUENCE_CONTINUE_ID: StringName = &"__v10_continue__"
const SEQUENCE_MORE_CHOICES_ID: StringName = &"__v10_more_choices__"
const CANONICAL_AUDIO_BUSES: Array[StringName] = [
	&"Master",
	&"Music",
	&"MusicDuck",
	&"Ambience",
	&"SFX",
	&"Voice_Close",
	&"Voice_Diegetic",
	&"UI",
	&"MicCapture",
]

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"

const MAX_THOUGHT_CHARS: int = 36
const MAX_RADIO_CHARS: int = 22
const MAX_ROLE_BADGE_CHARS: int = 16
const MAX_STATION_LABEL_CHARS: int = 12

const MIN_SUBTITLE_GAP_PX: float = 18.0
const DEFAULT_SUBTITLE_GAP_PX: float = 20.0
const STACK_SEPARATION_PX: int = 10
const TOP_SAFE_MARGIN_PX: int = 18

const MIN_FONT_SCALE: float = 1.0
const MAX_FONT_SCALE: float = 1.35
const LARGE_SCALE_THRESHOLD: float = 1.25

const BASE_THOUGHT_FONT_SIZE: int = 19
const BASE_ROLE_FONT_SIZE: int = 15
const BASE_RADIO_FONT_SIZE: int = 16
const BASE_STATION_FONT_SIZE: int = 13

const RADIO_MAX_ALPHA: float = 0.80
const RADIO_ALPHA_CEILING: float = 0.82
const MAX_HUD_OCCLUSION_RATIO: float = 0.16

const FADE_IN_SEC: float = 0.24
const FADE_OUT_SEC: float = 0.22
const CLAUSE_BREAK_CHARS: String = "，。？！、；： "

## Warm parchment palette for Inner Monologue Whisper (WCAG AAA >= 8.5:1 text contrast).
const COLOR_THOUGHT_BG: Color = Color(0.957, 0.922, 0.859, 0.90)
const COLOR_THOUGHT_BORDER: Color = Color(0.847, 0.655, 0.396, 0.48)
const COLOR_THOUGHT_ACCENT: Color = Color(0.835, 0.545, 0.255, 0.85)
const COLOR_THOUGHT_INK: Color = Color(0.184, 0.157, 0.133, 1.0)
const COLOR_THOUGHT_SHADOW: Color = Color(0.055, 0.047, 0.039, 0.18)

## Subtle warm-slate pill for Speaker Role Badge.
const COLOR_ROLE_BG: Color = Color(0.118, 0.141, 0.173, 0.78)
const COLOR_ROLE_BORDER: Color = Color(0.925, 0.729, 0.459, 0.34)
const COLOR_ROLE_TEXT: Color = Color(0.953, 0.914, 0.847, 0.96)
const COLOR_ROLE_DOT: Color = Color(0.898, 0.635, 0.329, 0.92)

## Quiet ambient radio strip at top-center (container alpha strictly <= 0.82).
const COLOR_RADIO_BG: Color = Color(0.102, 0.125, 0.157, 0.74)
const COLOR_RADIO_BORDER: Color = Color(0.855, 0.749, 0.588, 0.28)
const COLOR_RADIO_TEXT: Color = Color(0.957, 0.933, 0.886, 1.0)
const COLOR_RADIO_STATION: Color = Color(0.910, 0.718, 0.451, 0.95)
const COLOR_RADIO_WAVE: Color = Color(0.898, 0.635, 0.329, 0.90)

## Canonical contemporary neighborhood role badges for 《给明天留一份》.
const SPEAKER_ROLE_PRESETS: Dictionary[String, String] = {
	"陈阿婆": "陈阿婆 · 隔壁",
	"阿珍": "阿珍 · 粥摊",
	"周叔": "周叔 · 楼下",
	"乔乔": "乔乔 · 对门",
	"顾宁": "顾宁 · 老友",
	"彭哥": "彭哥 · 夜班",
	"夜班店员": "夜班店员 · 便利店",
	"晚班司机": "晚班司机 · 末班车",
}

## Measured scene luminance presets matching MinimalSubtitleBar (scene_00..scene_09).
const SCENE_LUMINANCE_PRESETS: Dictionary[StringName, float] = {
	&"scene_00_title_warm_window": 0.394,
	&"scene_01_rain_commute_store": 0.284,
	&"scene_02_apt_night_desk": 0.120,
	&"scene_03_hallway_outage_awning": 0.215,
	&"scene_04_dusk_doorway_kitchen": 0.216,
	&"scene_05_morning_open_window": 0.617,
	&"scene_06_rainy_balcony_pothos": 0.230,
	&"scene_07_alley_parcel_bench": 0.205,
	&"scene_08_midnight_kitchen_corner": 0.165,
	&"scene_09_keepsake_desk_workbench": 0.440,
}

var _built: bool = false
var _font: Font = null

var _font_scale: float = 1.0
var _reduced_motion: bool = false
var _captions_enabled: bool = true
var _tap_replace_drag: bool = false
var _family_boundary_locked: bool = false
var _modal_suppressed: bool = false
var _scene_luminance: float = 0.30

var _manual_bottom_clearance_px: float = -1.0
var _effective_bottom_clearance_px: float = 108.0
var _external_subtitle_rect: Rect2 = Rect2()
var _external_choice_rect: Rect2 = Rect2()
var _external_voice_rect: Rect2 = Rect2()
var _has_external_rects: bool = false

var _thought_raw: String = ""
var _thought_rendered: String = ""
var _thought_active: bool = false
var _thought_family_safe: bool = true
var _thought_timer_sec: float = 0.0

var _role_text: String = ""
var _role_active: bool = false
var _role_family_safe: bool = true

var _radio_raw: String = ""
var _radio_station: String = ""
var _radio_active: bool = false
var _radio_family_safe: bool = true
var _radio_timer_sec: float = 0.0
var _radio_wave_phase: float = 0.0

var _thought_fade_tween: Tween = null
var _role_fade_tween: Tween = null
var _radio_fade_tween: Tween = null

var _bound_subtitle_bar: MinimalSubtitleBar = null
var _bound_choice_pills: ChoicePills = null
var _bound_voice_bar: WeChatVoiceBar = null
var _bound_settings: Node = null

## Multi-turn Deep Conversation & Quiet Interlude sequence state
var _sequence_active: bool = false
var _sequence_kind: StringName = &""
var _sequence_id: String = ""
var _sequence_title: String = ""
var _sequence_beats: Array[Dictionary] = []
var _sequence_beat_id_to_index: Dictionary[String, int] = {}
var _sequence_speakers: Dictionary[String, String] = {}
var _sequence_beat_index: int = -1
var _sequence_waiting_choice: bool = false
var _sequence_active_choices: Array[Dictionary] = []
var _sequence_choice_page: int = 0
var _sequence_showing_reply: bool = false
var _sequence_reply_hold_sec: float = 0.0
var _sequence_pending_next_index: int = -1
var _sequence_pending_finish: bool = false
var _sequence_choice_connected: bool = false

var _top_margin: MarginContainer = null
var _top_center_row: HBoxContainer = null
var _radio_panel: PanelContainer = null
var _radio_style: StyleBoxFlat = null
var _radio_inner_row: HBoxContainer = null
var _radio_wave_glyph: _RadioWaveGlyph = null
var _radio_station_label: Label = null
var _radio_sep_label: Label = null
var _radio_text_label: Label = null

var _bottom_margin: MarginContainer = null
var _bottom_stack: VBoxContainer = null

var _thought_row: HBoxContainer = null
var _thought_panel: PanelContainer = null
var _thought_style: StyleBoxFlat = null
var _thought_inner_row: HBoxContainer = null
var _thought_accent_bar: ColorRect = null
var _thought_label: RichTextLabel = null

var _role_row: HBoxContainer = null
var _role_panel: PanelContainer = null
var _role_style: StyleBoxFlat = null
var _role_inner_row: HBoxContainer = null
var _role_dot: ColorRect = null
var _role_label: Label = null


class _RadioWaveGlyph extends Control:
	var _phase: float = 0.0
	var _reduced: bool = false
	var _wave_color: Color = Color(0.898, 0.635, 0.329, 0.90)

	func _init() -> void:
		custom_minimum_size = Vector2(18.0, 16.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_state(phase: float, reduced: bool, color: Color) -> void:
		_phase = phase
		_reduced = reduced
		_wave_color = color
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = Vector2(5.0, size.y * 0.5)
		var pulse_a: float = 0.85 if _reduced else (0.55 + 0.35 * sin(_phase * 2.4))
		var pulse_b: float = 0.55 if _reduced else (0.30 + 0.35 * sin(_phase * 2.4 - 1.05))
		draw_circle(center, 2.2, Color(_wave_color.r, _wave_color.g, _wave_color.b, 0.95))
		draw_arc(
			center,
			5.5,
			-0.68,
			0.68,
			10,
			Color(_wave_color.r, _wave_color.g, _wave_color.b, clampf(pulse_a, 0.25, 0.92)),
			1.4,
			true
		)
		draw_arc(
			center,
			9.0,
			-0.62,
			0.62,
			12,
			Color(_wave_color.r, _wave_color.g, _wave_color.b, clampf(pulse_b, 0.16, 0.72)),
			1.2,
			true
		)


func _ready() -> void:
	ensure_layout()
	add_to_group(&"qa_rich_dialogue")
	set_process(false)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_apply_safe_area.call_deferred()
	_refresh_layout_deferred.call_deferred()


func _exit_tree() -> void:
	prepare_shutdown()


func _process(delta: float) -> void:
	if not _built:
		set_process(false)
		return

	if _thought_active and _thought_timer_sec > 0.0:
		_thought_timer_sec -= delta
		if _thought_timer_sec <= 0.0:
			_thought_timer_sec = 0.0
			clear_thought(_reduced_motion)

	if _radio_active and _radio_timer_sec > 0.0:
		_radio_timer_sec -= delta
		if _radio_timer_sec <= 0.0:
			_radio_timer_sec = 0.0
			clear_radio_whisper(_reduced_motion)

	if _radio_panel != null and _radio_panel.visible and not _reduced_motion:
		_radio_wave_phase += delta
		if _radio_wave_glyph != null:
			_radio_wave_glyph.set_state(_radio_wave_phase, false, COLOR_RADIO_WAVE)

	_update_process_state()


func ensure_layout() -> void:
	if _built:
		return
	_built = true
	name = "RichDialoguePresenter"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_font()
	_build_tree()
	_apply_scene_luminance_styles()
	_apply_typography()
	_hide_thought_immediately()
	_hide_role_immediately()
	_hide_radio_immediately()
	_recompute_bottom_clearance()
	set_process(false)


func prepare_shutdown() -> void:
	set_process(false)
	_thought_timer_sec = 0.0
	_radio_timer_sec = 0.0
	_disconnect_sequence_choice_signal()
	_reset_sequence_state()
	_kill_all_tweens()
	unbind_hud_anchors()
	unbind_app_settings()
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null and vp.size_changed.is_connected(_on_viewport_resized):
			vp.size_changed.disconnect(_on_viewport_resized)


## Binds live HUD widgets so Inner Monologue and Role Badge ALWAYS maintain >= 18px clearance
## above MinimalSubtitleBar, ChoicePills, and WeChatVoiceBar.
func bind_hud_anchors(
	subtitle_bar: MinimalSubtitleBar,
	choice_pills: ChoicePills = null,
	voice_bar: WeChatVoiceBar = null
) -> void:
	ensure_layout()
	unbind_hud_anchors()
	_bound_subtitle_bar = subtitle_bar
	_bound_choice_pills = choice_pills
	_bound_voice_bar = voice_bar

	if _bound_subtitle_bar != null:
		if not _bound_subtitle_bar.visibility_height_changed.is_connected(_on_hud_clearance_changed):
			_bound_subtitle_bar.visibility_height_changed.connect(_on_hud_clearance_changed)
		if not _bound_subtitle_bar.resized.is_connected(_on_hud_geometry_changed):
			_bound_subtitle_bar.resized.connect(_on_hud_geometry_changed)
	if _bound_choice_pills != null:
		if not _bound_choice_pills.visibility_changed.is_connected(_on_hud_geometry_changed):
			_bound_choice_pills.visibility_changed.connect(_on_hud_geometry_changed)
		if not _bound_choice_pills.resized.is_connected(_on_hud_geometry_changed):
			_bound_choice_pills.resized.connect(_on_hud_geometry_changed)
	if _bound_voice_bar != null:
		if not _bound_voice_bar.visibility_changed.is_connected(_on_hud_geometry_changed):
			_bound_voice_bar.visibility_changed.connect(_on_hud_geometry_changed)
		if not _bound_voice_bar.resized.is_connected(_on_hud_geometry_changed):
			_bound_voice_bar.resized.connect(_on_hud_geometry_changed)

	refresh_clearance_from_hud()


func unbind_hud_anchors() -> void:
	_disconnect_sequence_choice_signal()
	if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
		if _bound_subtitle_bar.visibility_height_changed.is_connected(_on_hud_clearance_changed):
			_bound_subtitle_bar.visibility_height_changed.disconnect(_on_hud_clearance_changed)
		if _bound_subtitle_bar.resized.is_connected(_on_hud_geometry_changed):
			_bound_subtitle_bar.resized.disconnect(_on_hud_geometry_changed)
	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills):
		if _bound_choice_pills.visibility_changed.is_connected(_on_hud_geometry_changed):
			_bound_choice_pills.visibility_changed.disconnect(_on_hud_geometry_changed)
		if _bound_choice_pills.resized.is_connected(_on_hud_geometry_changed):
			_bound_choice_pills.resized.disconnect(_on_hud_geometry_changed)
	if _bound_voice_bar != null and is_instance_valid(_bound_voice_bar):
		if _bound_voice_bar.visibility_changed.is_connected(_on_hud_geometry_changed):
			_bound_voice_bar.visibility_changed.disconnect(_on_hud_geometry_changed)
		if _bound_voice_bar.resized.is_connected(_on_hud_geometry_changed):
			_bound_voice_bar.resized.disconnect(_on_hud_geometry_changed)
	_bound_subtitle_bar = null
	_bound_choice_pills = null
	_bound_voice_bar = null


## Connects live settings updates from /root/AppSettings (or an injected test settings node).
func bind_app_settings(settings_node: Node = null) -> void:
	ensure_layout()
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


## Layer 1: Display warm parchment Inner Monologue Whisper (<= 36 chars, >= 18px above subtitles/choices).
func show_thought(
	thought_text: String,
	auto_hide_sec: float = 0.0,
	reduced_motion: bool = false,
	family_boundary_safe: bool = true
) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _family_boundary_locked and not family_boundary_safe:
		clear_thought(use_reduced)
		return

	var sanitized: String = _clamp_text(_sanitize_single_line(thought_text), MAX_THOUGHT_CHARS)
	if sanitized.is_empty():
		clear_thought(use_reduced)
		return

	_thought_raw = sanitized
	_thought_active = true
	_thought_family_safe = family_boundary_safe
	_thought_timer_sec = maxf(0.0, auto_hide_sec)
	_thought_rendered = _format_thought_for_scale(_thought_raw)

	if _modal_suppressed:
		_hide_thought_panel_visual()
		_update_process_state()
		return

	_present_thought_visual(use_reduced)
	_recompute_bottom_clearance()
	_update_process_state()
	thought_shown.emit(_thought_raw)
	_emit_layout_telemetry()


func clear_thought(reduced_motion: bool = false) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	var was_active: bool = _thought_active or (_thought_panel != null and _thought_panel.visible)
	_thought_raw = ""
	_thought_rendered = ""
	_thought_active = false
	_thought_family_safe = true
	_thought_timer_sec = 0.0
	_kill_thought_tween()

	if _thought_panel == null or not _thought_panel.visible:
		_hide_thought_immediately()
		_update_process_state()
		if was_active:
			thought_cleared.emit()
			_emit_layout_telemetry()
		return

	if use_reduced or not is_inside_tree():
		_hide_thought_immediately()
		_update_process_state()
		thought_cleared.emit()
		_emit_layout_telemetry()
		return

	_thought_fade_tween = create_tween()
	_thought_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_thought_fade_tween.tween_property(_thought_panel, "modulate:a", 0.0, FADE_OUT_SEC)
	_thought_fade_tween.tween_callback(_on_thought_fade_out_done)
	_update_process_state()


func is_thought_visible() -> bool:
	return _built and _thought_panel != null and _thought_panel.visible and _thought_panel.modulate.a > 0.01


func has_active_thought() -> bool:
	return _built and _thought_active and not _modal_suppressed and _thought_panel != null and _thought_panel.visible


func get_thought_text() -> String:
	if not is_thought_visible():
		return ""
	return _thought_raw


func get_thought_rect() -> Rect2:
	if not is_thought_visible():
		return Rect2()
	return _thought_panel.get_global_rect()


## Layer 2: Display optional subtle speaker role badge (e.g. "陈阿婆 · 隔壁", "阿珍 · 粥摊").
func show_speaker_role(
	speaker_name: String,
	role_tag: String = "",
	reduced_motion: bool = false,
	family_boundary_safe: bool = true
) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _family_boundary_locked and not family_boundary_safe:
		clear_speaker_role(use_reduced)
		return

	var clean_speaker: String = _sanitize_single_line(speaker_name)
	var clean_role: String = _sanitize_single_line(role_tag)
	var composed: String = ""
	if not clean_speaker.is_empty() and not clean_role.is_empty():
		composed = "%s · %s" % [clean_speaker, clean_role]
	elif not clean_speaker.is_empty():
		composed = clean_speaker
	else:
		composed = clean_role

	composed = _clamp_text(composed, MAX_ROLE_BADGE_CHARS)
	if composed.is_empty():
		clear_speaker_role(use_reduced)
		return

	_role_text = composed
	_role_active = true
	_role_family_safe = family_boundary_safe

	if _modal_suppressed:
		_hide_role_panel_visual()
		return

	_present_role_visual(use_reduced)
	_recompute_bottom_clearance()
	role_badge_changed.emit(_role_text)
	_emit_layout_telemetry()


func show_speaker_role_preset(
	speaker_name: String,
	reduced_motion: bool = false,
	family_boundary_safe: bool = true
) -> void:
	var clean: String = _sanitize_single_line(speaker_name)
	if SPEAKER_ROLE_PRESETS.has(clean):
		show_speaker_role(SPEAKER_ROLE_PRESETS[clean], "", reduced_motion, family_boundary_safe)
	else:
		show_speaker_role(clean, "", reduced_motion, family_boundary_safe)


func set_speaker_role(badge_text: String, reduced_motion: bool = false) -> void:
	show_speaker_role(badge_text, "", reduced_motion, true)


func clear_speaker_role(reduced_motion: bool = false) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	var was_active: bool = _role_active or (_role_panel != null and _role_panel.visible)
	_role_text = ""
	_role_active = false
	_role_family_safe = true
	_kill_role_tween()

	if _role_panel == null or not _role_panel.visible:
		_hide_role_immediately()
		if was_active:
			role_badge_changed.emit("")
			_emit_layout_telemetry()
		return

	if use_reduced or not is_inside_tree():
		_hide_role_immediately()
		role_badge_changed.emit("")
		_emit_layout_telemetry()
		return

	_role_fade_tween = create_tween()
	_role_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_role_fade_tween.tween_property(_role_panel, "modulate:a", 0.0, FADE_OUT_SEC)
	_role_fade_tween.tween_callback(_on_role_fade_out_done)


func is_role_badge_visible() -> bool:
	return _built and _role_panel != null and _role_panel.visible and _role_panel.modulate.a > 0.01


func has_active_role_badge() -> bool:
	return _built and _role_active and not _modal_suppressed and _role_panel != null and _role_panel.visible


func get_role_badge_text() -> String:
	if not is_role_badge_visible():
		return ""
	return _role_text


func get_role_badge_rect() -> Rect2:
	if not is_role_badge_visible():
		return Rect2()
	return _role_panel.get_global_rect()


## Layer 3: Quiet ambient radio whisper strip at top-center (alpha <= 0.82, <= 22 chars).
func show_radio_whisper(
	whisper_text: String,
	station_label: String = "",
	auto_hide_sec: float = 0.0,
	reduced_motion: bool = false,
	family_boundary_safe: bool = true
) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _family_boundary_locked and not family_boundary_safe:
		clear_radio_whisper(use_reduced)
		return

	var clean_whisper: String = _clamp_text(_sanitize_single_line(whisper_text), MAX_RADIO_CHARS)
	var clean_station: String = _clamp_text(_sanitize_single_line(station_label), MAX_STATION_LABEL_CHARS)
	if clean_whisper.is_empty():
		clear_radio_whisper(use_reduced)
		return

	_radio_raw = clean_whisper
	_radio_station = clean_station
	_radio_active = true
	_radio_family_safe = family_boundary_safe
	_radio_timer_sec = maxf(0.0, auto_hide_sec)

	if _modal_suppressed or not _captions_enabled:
		_hide_radio_panel_visual()
		_update_process_state()
		return

	_present_radio_visual(use_reduced)
	_update_process_state()
	radio_whisper_shown.emit(_radio_raw, _radio_station)
	_emit_layout_telemetry()


func clear_radio_whisper(reduced_motion: bool = false) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	var was_active: bool = _radio_active or (_radio_panel != null and _radio_panel.visible)
	_radio_raw = ""
	_radio_station = ""
	_radio_active = false
	_radio_family_safe = true
	_radio_timer_sec = 0.0
	_kill_radio_tween()

	if _radio_panel == null or not _radio_panel.visible:
		_hide_radio_immediately()
		_update_process_state()
		if was_active:
			radio_whisper_cleared.emit()
			_emit_layout_telemetry()
		return

	if use_reduced or not is_inside_tree():
		_hide_radio_immediately()
		_update_process_state()
		radio_whisper_cleared.emit()
		_emit_layout_telemetry()
		return

	_radio_fade_tween = create_tween()
	_radio_fade_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	_radio_fade_tween.tween_property(_radio_panel, "modulate:a", 0.0, FADE_OUT_SEC)
	_radio_fade_tween.tween_callback(_on_radio_fade_out_done)
	_update_process_state()


func is_radio_whisper_visible() -> bool:
	return _built and _radio_panel != null and _radio_panel.visible and _radio_panel.modulate.a > 0.01


func has_active_radio_whisper() -> bool:
	return _built and _radio_active and _captions_enabled and not _modal_suppressed and _radio_panel != null and _radio_panel.visible


func get_radio_whisper_text() -> String:
	if not is_radio_whisper_visible():
		return ""
	return _radio_raw


func get_radio_station_label() -> String:
	if not is_radio_whisper_visible():
		return ""
	return _radio_station


func get_radio_strip_alpha() -> float:
	if not _built or _radio_panel == null or not _radio_panel.visible:
		return 0.0
	return minf(_radio_panel.modulate.a, RADIO_ALPHA_CEILING)


func get_radio_strip_rect() -> Rect2:
	if not is_radio_whisper_visible():
		return Rect2()
	return _radio_panel.get_global_rect()


## Convenience entry point consuming v10 JSON callback/beat payloads cleanly.
func present_payload(payload: Dictionary, reduced_motion: bool = false) -> void:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	var family_safe: bool = bool(payload.get("family_boundary_safe", true))
	var auto_hide: float = maxf(0.0, float(payload.get("auto_hide_sec", 0.0)))

	if payload.has("thought_text"):
		var thought_str: String = String(payload.get("thought_text", ""))
		if thought_str.strip_edges().is_empty():
			clear_thought(use_reduced)
		else:
			show_thought(thought_str, auto_hide, use_reduced, family_safe)

	if payload.has("speaker_role"):
		var badge_str: String = String(payload.get("speaker_role", ""))
		if badge_str.strip_edges().is_empty():
			clear_speaker_role(use_reduced)
		else:
			show_speaker_role(badge_str, "", use_reduced, family_safe)
	elif payload.has("speaker_name") or payload.has("role_tag"):
		var spk: String = String(payload.get("speaker_name", ""))
		var role: String = String(payload.get("role_tag", ""))
		if spk.strip_edges().is_empty() and role.strip_edges().is_empty():
			clear_speaker_role(use_reduced)
		elif role.strip_edges().is_empty() and SPEAKER_ROLE_PRESETS.has(spk.strip_edges()):
			show_speaker_role_preset(spk, use_reduced, family_safe)
		else:
			show_speaker_role(spk, role, use_reduced, family_safe)

	if payload.has("radio_whisper"):
		var radio_str: String = String(payload.get("radio_whisper", ""))
		var station_str: String = String(payload.get("station_label", payload.get("radio_station", "")))
		if radio_str.strip_edges().is_empty():
			clear_radio_whisper(use_reduced)
		else:
			show_radio_whisper(radio_str, station_str, auto_hide, use_reduced, family_safe)


## Presents a multi-turn companion Deep Conversation (pkson.v10.deep_conversation.v1)
## with role badges, warm inner thoughts, equal-dignity choices, and zero subtitle overlap.
func present_deep_conversation(conv_data: Dictionary, reduced_motion: bool = false) -> bool:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if conv_data.is_empty():
		return false
	var family_safe: bool = bool(conv_data.get("family_boundary_safe", true))
	if _family_boundary_locked and not family_safe:
		return false

	var raw_beats: Variant = conv_data.get("beats", [])
	if not (raw_beats is Array):
		return false
	var parsed_beats: Array[Dictionary] = _extract_dict_array(raw_beats as Array)
	if parsed_beats.is_empty():
		return false

	_disconnect_sequence_choice_signal()
	_reset_sequence_state()

	_sequence_active = true
	_sequence_kind = SEQUENCE_KIND_DEEP_CONV
	_sequence_id = _sanitize_single_line(_safe_str(conv_data.get("conv_id", conv_data.get("id", "deep_conv"))))
	_sequence_title = _sanitize_single_line(_safe_str(conv_data.get("title", conv_data.get("display_title", ""))))
	_sequence_beats = parsed_beats
	_index_sequence_beats()
	_index_sequence_speakers(conv_data.get("speakers", []))

	var scene_id_str: String = _sanitize_single_line(_safe_str(conv_data.get("scene_id", "")))
	if not scene_id_str.is_empty():
		apply_scene_preset_luminance(StringName(scene_id_str))

	sequence_started.emit(_sequence_kind, _sequence_id, _sequence_title)
	_sequence_beat_index = 0
	return _present_current_sequence_beat(use_reduced)


## Presents a quiet narrative Interlude (pkson.v10.interlude.v1) bridging scenes/acts
## with gentle breathing pauses, inner monologue whispers, and zero subtitle overlap.
func present_interlude(interlude_data: Dictionary, reduced_motion: bool = false) -> bool:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if interlude_data.is_empty():
		return false
	var family_safe: bool = bool(interlude_data.get("family_boundary_safe", true))
	if _family_boundary_locked and not family_safe:
		return false

	var raw_beats: Variant = interlude_data.get("beats", [])
	if not (raw_beats is Array):
		return false
	var parsed_beats: Array[Dictionary] = _extract_dict_array(raw_beats as Array)
	if parsed_beats.is_empty():
		return false

	_disconnect_sequence_choice_signal()
	_reset_sequence_state()

	_sequence_active = true
	_sequence_kind = SEQUENCE_KIND_INTERLUDE
	_sequence_id = _sanitize_single_line(_safe_str(interlude_data.get("interlude_id", interlude_data.get("id", "interlude"))))
	_sequence_title = _sanitize_single_line(_safe_str(interlude_data.get("display_title", interlude_data.get("title", ""))))
	_sequence_beats = parsed_beats
	_index_sequence_beats()
	_index_sequence_speakers(interlude_data.get("speakers", []))

	var scene_id_str: String = _sanitize_single_line(_safe_str(interlude_data.get("scene_id", "")))
	if not scene_id_str.is_empty():
		apply_scene_preset_luminance(StringName(scene_id_str))

	sequence_started.emit(_sequence_kind, _sequence_id, _sequence_title)
	_sequence_beat_index = 0
	return _present_current_sequence_beat(use_reduced)


## Presents a mandatory v10 mainline chapter from the unified mainline director.
## Every chapter uses the same subtitle, inner-thought, role-badge, choice feedback,
## voice and foley pipeline as deep conversations and interludes.
func present_mainline_chapter(chapter_data: Dictionary, reduced_motion: bool = false) -> bool:
	ensure_layout()
	var use_reduced: bool = reduced_motion or _reduced_motion
	if chapter_data.is_empty():
		return false
	var raw_beats: Variant = chapter_data.get("beats", [])
	if not (raw_beats is Array):
		return false
	var parsed_beats: Array[Dictionary] = _extract_dict_array(raw_beats as Array)
	if parsed_beats.is_empty():
		return false

	_disconnect_sequence_choice_signal()
	_reset_sequence_state()

	_sequence_active = true
	_sequence_kind = SEQUENCE_KIND_MAINLINE
	_sequence_id = _sanitize_single_line(_safe_str(chapter_data.get("chapter_id", "mainline_chapter")))
	_sequence_title = _sanitize_single_line(_safe_str(chapter_data.get("title", chapter_data.get("display_title", ""))))
	_sequence_beats = parsed_beats
	_index_sequence_beats()
	var speakers_raw: Variant = chapter_data.get("speakers", chapter_data.get("speaker_cast", []))
	if speakers_raw is Array:
		_index_sequence_speakers(speakers_raw as Array)
	else:
		_index_sequence_speakers([])

	var scene_id_str: String = _sanitize_single_line(_safe_str(chapter_data.get("scene_id", "")))
	if not scene_id_str.is_empty():
		apply_scene_preset_luminance(StringName(scene_id_str))

	sequence_started.emit(_sequence_kind, _sequence_id, _sequence_title)
	_sequence_beat_index = 0
	return _present_current_sequence_beat(use_reduced)


## Advances the active deep conversation or interlude to the next beat (returns false if waiting on choice or finished).
func advance_sequence(reduced_motion: bool = false) -> bool:
	if not _sequence_active or _sequence_waiting_choice:
		return false
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _sequence_showing_reply:
		return complete_sequence_reply(use_reduced)
	if _sequence_beat_index < 0 or _sequence_beat_index >= _sequence_beats.size():
		_finish_sequence(use_reduced)
		return false

	var cur_beat: Dictionary = _sequence_beats[_sequence_beat_index]
	if bool(cur_beat.get("end", false)):
		_finish_sequence(use_reduced)
		return false

	var next_index: int = _resolve_next_beat_index(cur_beat, _sequence_beat_index + 1)
	if next_index < 0 or next_index >= _sequence_beats.size():
		_finish_sequence(use_reduced)
		return false

	_sequence_beat_index = next_index
	return _present_current_sequence_beat(use_reduced)


## Resolves a player choice and holds the authored reply/consequence on screen.
## This is the visible feedback phase: the selected pill stays dimmed/active while
## the response subtitle, inner consequence and reply voice remain readable.
func select_sequence_choice(choice_id: StringName, reduced_motion: bool = false) -> bool:
	if not _sequence_active or not _sequence_waiting_choice:
		return false
	var use_reduced: bool = reduced_motion or _reduced_motion
	if choice_id == SEQUENCE_MORE_CHOICES_ID:
		_sequence_choice_page += 1
		_present_sequence_choice_page(use_reduced)
		return true
	var chosen: Dictionary = {}
	var matched: bool = false
	for item: Dictionary in _sequence_active_choices:
		var cid: StringName = StringName(_safe_str(item.get("choice_id", item.get("id", ""))))
		if cid == choice_id:
			chosen = item
			matched = true
			break
	if not matched:
		return false

	_sequence_waiting_choice = false
	sequence_choice_selected.emit(choice_id, chosen.duplicate(true))

	var reply_sub: String = _sanitize_single_line(_safe_str(
		chosen.get("reply_subtitle", chosen.get("response_line", chosen.get("reply_text", "")))
	))
	var reply_thought: String = _sanitize_single_line(_safe_str(
		chosen.get("reply_thought", chosen.get("consequence_note", ""))
	))
	var reply_speaker: String = _sanitize_single_line(_safe_str(chosen.get("reply_speaker", "")))
	var reply_voice: String = _sanitize_single_line(_safe_str(
		chosen.get("reply_voice_line_id", chosen.get("v10_voice_line_id", ""))
	))
	var reply_voice_key: String = _sanitize_single_line(_safe_str(
		chosen.get("reply_voice_key", chosen.get("character_voice_key", ""))
	))
	var reply_bus: StringName = _resolve_canonical_bus(
		_safe_str(chosen.get("reply_voice_bus", chosen.get("bus", ""))),
		&"Voice_Close"
	)
	if not reply_thought.is_empty():
		show_thought(reply_thought, 0.0, use_reduced, true)
	else:
		clear_thought(use_reduced)
	if not reply_sub.is_empty():
		var reply_subtitle_speaker: String = reply_speaker if reply_speaker.length() <= 6 else ""
		if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
			_bound_subtitle_bar.show_line(reply_sub, reply_subtitle_speaker, use_reduced)
		sequence_subtitle_requested.emit(reply_sub, reply_subtitle_speaker, chosen)
	else:
		if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
			_bound_subtitle_bar.clear(use_reduced)
		sequence_silence_requested.emit(0.0)
	if not reply_voice.is_empty():
		sequence_voice_requested.emit(reply_voice, reply_voice_key, reply_bus)
	_recompute_bottom_clearance()
	_refresh_layout_deferred.call_deferred()
	_emit_layout_telemetry()

	var cur_beat: Dictionary = _sequence_beats[_sequence_beat_index] if (_sequence_beat_index >= 0 and _sequence_beat_index < _sequence_beats.size()) else {}
	var explicit_next: String = _sanitize_single_line(_safe_str(
		chosen.get("next", chosen.get("next_beat_id", cur_beat.get("next", cur_beat.get("next_beat_id", ""))))
	))
	var next_index: int = _resolve_next_beat_index(cur_beat, _sequence_beat_index + 1)
	if not explicit_next.is_empty() and _sequence_beat_id_to_index.has(explicit_next):
		next_index = _sequence_beat_id_to_index[explicit_next]

	_sequence_showing_reply = true
	_sequence_pending_finish = next_index < 0 or next_index >= _sequence_beats.size() or bool(chosen.get("end", false))
	_sequence_pending_next_index = -1 if _sequence_pending_finish else next_index
	var authored_hold: float = maxf(0.0, _safe_float(chosen.get("reply_duration_sec", 0.0), 0.0))
	var reply_len: int = maxi(reply_sub.length(), reply_thought.length())
	if authored_hold > 0.0:
		_sequence_reply_hold_sec = clampf(authored_hold + 0.35, 0.9, 4.5)
	elif not reply_voice.is_empty():
		_sequence_reply_hold_sec = clampf(1.05 + float(reply_len) * 0.075, 1.1, 3.8)
	else:
		_sequence_reply_hold_sec = clampf(0.72 + float(reply_len) * 0.065, 0.9, 2.8)
	sequence_reply_presented.emit(chosen.duplicate(true))
	return true


## Completes the protected reply pause and opens the next beat (or ends the sequence).
func complete_sequence_reply(reduced_motion: bool = false) -> bool:
	if not _sequence_active or not _sequence_showing_reply:
		return false
	var use_reduced: bool = reduced_motion or _reduced_motion
	_sequence_showing_reply = false
	_sequence_reply_hold_sec = 0.0
	_sequence_waiting_choice = false
	_sequence_active_choices.clear()
	_disconnect_sequence_choice_signal()
	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills) and _bound_choice_pills.visible:
		_bound_choice_pills.dismiss(use_reduced)
	if _sequence_pending_finish:
		_sequence_pending_finish = false
		_sequence_pending_next_index = -1
		_finish_sequence(use_reduced)
		return false
	var next_index: int = _sequence_pending_next_index
	_sequence_pending_next_index = -1
	_sequence_beat_index = next_index
	return _present_current_sequence_beat(use_reduced)


func stop_sequence(reduced_motion: bool = false) -> void:
	var use_reduced: bool = reduced_motion or _reduced_motion
	var was_active: bool = _sequence_active
	var ended_kind: StringName = _sequence_kind
	var ended_id: String = _sequence_id
	_disconnect_sequence_choice_signal()
	_reset_sequence_state()
	clear_thought(use_reduced)
	clear_speaker_role(use_reduced)
	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills) and _bound_choice_pills.visible:
		_bound_choice_pills.dismiss(use_reduced)
	if was_active:
		sequence_finished.emit(ended_kind, ended_id)


func is_sequence_active() -> bool:
	return _sequence_active


func get_sequence_kind() -> StringName:
	return _sequence_kind


func get_sequence_id() -> String:
	return _sequence_id


func get_sequence_title() -> String:
	return _sequence_title


func get_sequence_beat_index() -> int:
	return _sequence_beat_index


func get_sequence_beat_count() -> int:
	return _sequence_beats.size()


func is_waiting_for_sequence_choice() -> bool:
	return _sequence_waiting_choice


func is_showing_sequence_reply() -> bool:
	return _sequence_showing_reply


func get_sequence_reply_hold_sec() -> float:
	return _sequence_reply_hold_sec


func get_current_sequence_beat() -> Dictionary:
	if not _sequence_active or _sequence_beat_index < 0 or _sequence_beat_index >= _sequence_beats.size():
		return {}
	return _sequence_beats[_sequence_beat_index].duplicate(true)


func clear_all(reduced_motion: bool = false) -> void:
	var use_reduced: bool = reduced_motion or _reduced_motion
	clear_thought(use_reduced)
	clear_speaker_role(use_reduced)
	clear_radio_whisper(use_reduced)


## Clean fade-to-zero during 2.5–5.0s cinema silence breathing holds.
func enter_silence_hold(reduced_motion: bool = false) -> void:
	clear_all(reduced_motion or _reduced_motion)


## Suppresses visible layers during full modals (phone / radio drawer / workbench / pause).
func set_modal_suppressed(suppressed: bool, reduced_motion: bool = false) -> void:
	ensure_layout()
	if _modal_suppressed == suppressed:
		return
	_modal_suppressed = suppressed
	var use_reduced: bool = reduced_motion or _reduced_motion
	if _modal_suppressed:
		_kill_all_tweens()
		_hide_thought_panel_visual()
		_hide_role_panel_visual()
		_hide_radio_panel_visual()
	else:
		if _thought_active and not _thought_raw.is_empty():
			_present_thought_visual(use_reduced)
		if _role_active and not _role_text.is_empty():
			_present_role_visual(use_reduced)
		if _radio_active and not _radio_raw.is_empty() and _captions_enabled:
			_present_radio_visual(use_reduced)
		_recompute_bottom_clearance()
	_update_process_state()
	_emit_layout_telemetry()


func apply_settings(snapshot: Dictionary) -> void:
	ensure_layout()
	if snapshot.has("font_scale"):
		set_font_scale(float(snapshot.get("font_scale", 1.0)))
	if snapshot.has("reduced_motion"):
		set_reduced_motion(bool(snapshot.get("reduced_motion", false)))
	if snapshot.has("captions_enabled"):
		set_captions_enabled(bool(snapshot.get("captions_enabled", true)))
	if snapshot.has("tap_replace_drag"):
		set_tap_replace_drag(bool(snapshot.get("tap_replace_drag", false)))
	if snapshot.has("family_boundary_locked") and bool(snapshot.get("family_boundary_locked", false)):
		set_family_boundary_locked(true)


func set_font_scale(scale: float) -> void:
	var clamped: float = clampf(scale, MIN_FONT_SCALE, MAX_FONT_SCALE)
	_font_scale = clamped
	if not _built:
		return
	if _thought_active and not _thought_raw.is_empty():
		_thought_rendered = _format_thought_for_scale(_thought_raw)
		if _thought_label != null:
			_thought_label.text = _thought_rendered
	_apply_typography()
	_recompute_bottom_clearance()
	_emit_layout_telemetry()


func get_font_scale() -> float:
	return _font_scale


func set_reduced_motion(enabled: bool) -> void:
	_reduced_motion = enabled
	if _built and _radio_wave_glyph != null:
		_radio_wave_glyph.set_state(_radio_wave_phase, _reduced_motion, COLOR_RADIO_WAVE)
	_update_process_state()


func is_reduced_motion() -> bool:
	return _reduced_motion


func set_captions_enabled(enabled: bool) -> void:
	_captions_enabled = enabled
	if not _built:
		return
	if not _captions_enabled:
		_kill_radio_tween()
		_hide_radio_panel_visual()
	elif _radio_active and not _radio_raw.is_empty() and not _modal_suppressed:
		_present_radio_visual(true)
	_update_process_state()
	_emit_layout_telemetry()


func is_captions_enabled() -> bool:
	return _captions_enabled


func set_tap_replace_drag(enabled: bool) -> void:
	_tap_replace_drag = enabled


func is_tap_replace_drag() -> bool:
	return _tap_replace_drag


## Irreversible family boundary lock: once locked, family-unsafe content is permanently suppressed.
func set_family_boundary_locked(locked: bool) -> void:
	if locked:
		_family_boundary_locked = true
		if _thought_active and not _thought_family_safe:
			clear_thought(true)
		if _role_active and not _role_family_safe:
			clear_speaker_role(true)
		if _radio_active and not _radio_family_safe:
			clear_radio_whisper(true)
		if _sequence_active and _sequence_beat_index >= 0 and _sequence_beat_index < _sequence_beats.size():
			var active_beat: Dictionary = _sequence_beats[_sequence_beat_index]
			if not bool(active_beat.get("family_boundary_safe", true)) or bool(active_beat.get("boundary_skip", false)):
				_present_current_sequence_beat(true)


func is_family_boundary_locked() -> bool:
	return _family_boundary_locked


func set_scene_luminance(lum_mean: float) -> void:
	_scene_luminance = clampf(lum_mean, 0.0, 1.0)
	if _built:
		_apply_scene_luminance_styles()


func apply_scene_preset_luminance(stage_id: StringName) -> void:
	if SCENE_LUMINANCE_PRESETS.has(stage_id):
		set_scene_luminance(SCENE_LUMINANCE_PRESETS[stage_id])


## Explicit clearance floor from bottom of viewport (used when MinimalSubtitleBar is not bound).
func set_bottom_clearance_px(clearance_px: float) -> void:
	_manual_bottom_clearance_px = clampf(clearance_px, 28.0, 420.0)
	if _built:
		_recompute_bottom_clearance()
		_emit_layout_telemetry()


## Alias accepting MinimalSubtitleBar.get_required_clearance_px() and enforcing >= DEFAULT_SUBTITLE_GAP_PX clearance.
func set_subtitle_clearance(subtitle_clearance_px: float) -> void:
	set_bottom_clearance_px(subtitle_clearance_px + DEFAULT_SUBTITLE_GAP_PX)


func set_bottom_clearance(subtitle_clearance_px: float) -> void:
	set_subtitle_clearance(subtitle_clearance_px)


func get_bottom_clearance_px() -> float:
	return _effective_bottom_clearance_px


func refresh_clearance_from_hud() -> void:
	if not _built:
		return
	_recompute_bottom_clearance()
	_emit_layout_telemetry()


## Synchronizes clearance directly from external global Rect2s (useful in headless QA or custom HUDs).
func sync_clearance_from_rects(
	subtitle_rect: Rect2,
	choice_rect: Rect2 = Rect2(),
	voice_rect: Rect2 = Rect2()
) -> void:
	_external_subtitle_rect = subtitle_rect
	_external_choice_rect = choice_rect
	_external_voice_rect = voice_rect
	_has_external_rects = subtitle_rect.has_area() or choice_rect.has_area() or voice_rect.has_area()
	if _built:
		_recompute_bottom_clearance()
		_emit_layout_telemetry()


func get_rendered_thought_font_size() -> int:
	return roundi(float(BASE_THOUGHT_FONT_SIZE) * _font_scale)


func get_rendered_role_font_size() -> int:
	return roundi(float(BASE_ROLE_FONT_SIZE) * _font_scale)


func get_rendered_radio_font_size() -> int:
	return roundi(float(BASE_RADIO_FONT_SIZE) * _font_scale)


## Measures active screen area ratio covered by RichDialoguePresenter (and optionally bound HUD).
func measure_occlusion_ratio(include_bound_hud: bool = false) -> float:
	var vp_size: Vector2 = _get_viewport_size_safe()
	var vp_area: float = maxf(1.0, vp_size.x * vp_size.y)
	var covered: float = 0.0

	if is_thought_visible():
		var tr: Rect2 = get_thought_rect()
		covered += tr.size.x * tr.size.y
	if is_role_badge_visible():
		var rr: Rect2 = get_role_badge_rect()
		covered += rr.size.x * rr.size.y
	if is_radio_whisper_visible():
		var ar: Rect2 = get_radio_strip_rect()
		covered += ar.size.x * ar.size.y

	if include_bound_hud:
		if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar) and _bound_subtitle_bar.is_subtitle_visible():
			var sr: Rect2 = _bound_subtitle_bar.get_scrim_rect()
			covered += sr.size.x * sr.size.y
		if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills) and _bound_choice_pills.get_active_pill_count() > 0:
			for btn: Button in _bound_choice_pills.get_choice_buttons():
				if btn.is_visible_in_tree():
					var br: Rect2 = btn.get_global_rect()
					covered += br.size.x * br.size.y
		if _bound_voice_bar != null and is_instance_valid(_bound_voice_bar) and _bound_voice_bar.visible and _bound_voice_bar.modulate.a > 0.01:
			var vr: Rect2 = _bound_voice_bar.get_card_rect()
			covered += vr.size.x * vr.size.y

	return clampf(covered / vp_area, 0.0, 1.0)


## Full live layout invariant audit for QA tests (0 overlaps, >= 18px gap, alpha <= 0.82, <= 16% HUD).
func audit_layout_invariants(
	subtitle_bar: MinimalSubtitleBar = null,
	choice_pills: ChoicePills = null,
	voice_bar: WeChatVoiceBar = null
) -> Dictionary:
	var vp_size: Vector2 = _get_viewport_size_safe()
	var screen: Rect2 = Rect2(Vector2(-1.0, -1.0), vp_size + Vector2(2.0, 2.0))

	var sub_ref: MinimalSubtitleBar = subtitle_bar if subtitle_bar != null else _bound_subtitle_bar
	var choice_ref: ChoicePills = choice_pills if choice_pills != null else _bound_choice_pills
	var voice_ref: WeChatVoiceBar = voice_bar if voice_bar != null else _bound_voice_bar

	var thought_vis: bool = is_thought_visible()
	var role_vis: bool = is_role_badge_visible()
	var radio_vis: bool = is_radio_whisper_visible()

	var thought_rect: Rect2 = get_thought_rect() if thought_vis else Rect2()
	var role_rect: Rect2 = get_role_badge_rect() if role_vis else Rect2()
	var radio_rect: Rect2 = get_radio_strip_rect() if radio_vis else Rect2()

	var sub_vis: bool = sub_ref != null and is_instance_valid(sub_ref) and sub_ref.is_subtitle_visible()
	var choice_vis: bool = choice_ref != null and is_instance_valid(choice_ref) and choice_ref.get_active_pill_count() > 0
	var voice_vis: bool = voice_ref != null and is_instance_valid(voice_ref) and voice_ref.visible and voice_ref.modulate.a > 0.01

	var sub_rect: Rect2 = sub_ref.get_scrim_rect() if sub_vis else (_external_subtitle_rect if _has_external_rects else Rect2())
	var choice_rect: Rect2 = choice_ref.get_cluster_rect() if choice_vis else (_external_choice_rect if _has_external_rects else Rect2())
	var voice_rect: Rect2 = voice_ref.get_card_rect() if voice_vis else (_external_voice_rect if _has_external_rects else Rect2())

	var has_sub: bool = sub_rect.has_area()
	var has_choice: bool = choice_rect.has_area()
	var has_voice: bool = voice_rect.has_area()

	var thought_sub_overlap: bool = thought_vis and has_sub and thought_rect.intersects(sub_rect)
	var thought_choice_overlap: bool = thought_vis and has_choice and thought_rect.intersects(choice_rect)
	var thought_voice_overlap: bool = thought_vis and has_voice and thought_rect.intersects(voice_rect)
	var thought_role_overlap: bool = thought_vis and role_vis and thought_rect.intersects(role_rect)
	var thought_radio_overlap: bool = thought_vis and radio_vis and thought_rect.intersects(radio_rect)
	var role_sub_overlap: bool = role_vis and has_sub and role_rect.intersects(sub_rect)
	var role_choice_overlap: bool = role_vis and has_choice and role_rect.intersects(choice_rect)
	var role_radio_overlap: bool = role_vis and radio_vis and role_rect.intersects(radio_rect)

	var any_overlap: bool = (
		thought_sub_overlap
		or thought_choice_overlap
		or thought_voice_overlap
		or thought_role_overlap
		or thought_radio_overlap
		or role_sub_overlap
		or role_choice_overlap
		or role_radio_overlap
	)

	var lowest_presenter_end_y: float = -1.0
	if thought_vis and thought_rect.has_area():
		lowest_presenter_end_y = maxf(lowest_presenter_end_y, thought_rect.end.y)
	if role_vis and role_rect.has_area():
		lowest_presenter_end_y = maxf(lowest_presenter_end_y, role_rect.end.y)

	var subtitle_gap_px: float = -1.0
	if lowest_presenter_end_y >= 0.0 and has_sub:
		subtitle_gap_px = sub_rect.position.y - lowest_presenter_end_y

	var choice_gap_px: float = -1.0
	if lowest_presenter_end_y >= 0.0 and has_choice:
		choice_gap_px = choice_rect.position.y - lowest_presenter_end_y

	var min_gap_ok: bool = true
	if subtitle_gap_px >= -9999.0 and has_sub and lowest_presenter_end_y >= 0.0:
		if subtitle_gap_px < MIN_SUBTITLE_GAP_PX - 0.5:
			min_gap_ok = false
	if choice_gap_px >= -9999.0 and has_choice and lowest_presenter_end_y >= 0.0:
		if choice_gap_px < MIN_SUBTITLE_GAP_PX - 0.5:
			min_gap_ok = false

	var all_enclosed: bool = true
	if thought_vis and thought_rect.has_area() and not screen.encloses(thought_rect):
		all_enclosed = false
	if role_vis and role_rect.has_area() and not screen.encloses(role_rect):
		all_enclosed = false
	if radio_vis and radio_rect.has_area() and not screen.encloses(radio_rect):
		all_enclosed = false

	var radio_alpha: float = get_radio_strip_alpha()
	var radio_alpha_ok: bool = (not radio_vis) or (radio_alpha <= RADIO_ALPHA_CEILING + 0.001)

	var presenter_occ: float = measure_occlusion_ratio(false)
	var combined_occ: float = _measure_combined_occlusion_with_refs(sub_ref, choice_ref, voice_ref)
	return {
		"font_scale": _font_scale,
		"reduced_motion": _reduced_motion,
		"any_overlap": any_overlap,
		"thought_subtitle_overlap": thought_sub_overlap,
		"thought_choice_overlap": thought_choice_overlap,
		"thought_voice_overlap": thought_voice_overlap,
		"thought_role_overlap": thought_role_overlap,
		"thought_radio_overlap": thought_radio_overlap,
		"role_subtitle_overlap": role_sub_overlap,
		"role_choice_overlap": role_choice_overlap,
		"subtitle_gap_px": subtitle_gap_px,
		"choice_gap_px": choice_gap_px,
		"min_gap_satisfied": min_gap_ok,
		"radio_alpha": radio_alpha,
		"radio_alpha_valid": radio_alpha_ok,
		"all_enclosed": all_enclosed,
		"presenter_occlusion_ratio": presenter_occ,
		"combined_occlusion_ratio": combined_occ,
		"within_hud_budget": combined_occ <= MAX_HUD_OCCLUSION_RATIO,
		"thought_chars": _thought_raw.length(),
		"radio_chars": _radio_raw.length(),
	}


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var res: Resource = load(FONT_PATH)
		if res is Font:
			_font = res as Font


func _build_tree() -> void:
	# 1. Top-center quiet ambient radio whisper strip
	_top_margin = MarginContainer.new()
	_top_margin.name = "TopRadioMargin"
	_top_margin.anchor_left = 0.0
	_top_margin.anchor_top = 0.0
	_top_margin.anchor_right = 1.0
	_top_margin.anchor_bottom = 0.0
	_top_margin.grow_vertical = Control.GROW_DIRECTION_END
	_top_margin.offset_left = 0.0
	_top_margin.offset_top = 0.0
	_top_margin.offset_right = 0.0
	_top_margin.offset_bottom = 72.0
	_top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_margin.add_theme_constant_override("margin_left", 48)
	_top_margin.add_theme_constant_override("margin_right", 48)
	_top_margin.add_theme_constant_override("margin_top", TOP_SAFE_MARGIN_PX)
	_top_margin.add_theme_constant_override("margin_bottom", 4)
	add_child(_top_margin)

	_top_center_row = HBoxContainer.new()
	_top_center_row.name = "TopRadioCenterRow"
	_top_center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_center_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_center_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top_center_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_margin.add_child(_top_center_row)

	_radio_panel = PanelContainer.new()
	_radio_panel.name = "AmbientRadioStrip"
	_radio_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_radio_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_radio_style = StyleBoxFlat.new()
	_radio_style.bg_color = COLOR_RADIO_BG
	_radio_style.border_color = COLOR_RADIO_BORDER
	_radio_style.set_border_width_all(1)
	_radio_style.set_corner_radius_all(14)
	_radio_style.content_margin_left = 14.0
	_radio_style.content_margin_right = 16.0
	_radio_style.content_margin_top = 6.0
	_radio_style.content_margin_bottom = 6.0
	_radio_panel.add_theme_stylebox_override("panel", _radio_style)
	_top_center_row.add_child(_radio_panel)

	_radio_inner_row = HBoxContainer.new()
	_radio_inner_row.name = "RadioInnerRow"
	_radio_inner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_radio_inner_row.add_theme_constant_override("separation", 7)
	_radio_inner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_panel.add_child(_radio_inner_row)

	_radio_wave_glyph = _RadioWaveGlyph.new()
	_radio_wave_glyph.name = "RadioWaveGlyph"
	_radio_inner_row.add_child(_radio_wave_glyph)

	_radio_station_label = Label.new()
	_radio_station_label.name = "RadioStationLabel"
	_radio_station_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_station_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_radio_station_label.add_theme_color_override("font_color", COLOR_RADIO_STATION)
	if _font != null:
		_radio_station_label.add_theme_font_override("font", _font)
	_radio_inner_row.add_child(_radio_station_label)

	_radio_sep_label = Label.new()
	_radio_sep_label.name = "RadioSepLabel"
	_radio_sep_label.text = "·"
	_radio_sep_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_sep_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_radio_sep_label.add_theme_color_override("font_color", COLOR_RADIO_STATION)
	if _font != null:
		_radio_sep_label.add_theme_font_override("font", _font)
	_radio_inner_row.add_child(_radio_sep_label)

	_radio_text_label = Label.new()
	_radio_text_label.name = "RadioWhisperLabel"
	_radio_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_radio_text_label.add_theme_color_override("font_color", COLOR_RADIO_TEXT)
	if _font != null:
		_radio_text_label.add_theme_font_override("font", _font)
	_radio_inner_row.add_child(_radio_text_label)

	# 2. Bottom stack floating strictly above MinimalSubtitleBar & ChoicePills (>= 18px gap)
	_bottom_margin = MarginContainer.new()
	_bottom_margin.name = "BottomDialogueStackMargin"
	_bottom_margin.anchor_left = 0.0
	_bottom_margin.anchor_top = 1.0
	_bottom_margin.anchor_right = 1.0
	_bottom_margin.anchor_bottom = 1.0
	_bottom_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_margin.offset_left = 0.0
	_bottom_margin.offset_right = 0.0
	_bottom_margin.offset_bottom = -_effective_bottom_clearance_px
	_bottom_margin.offset_top = -(_effective_bottom_clearance_px + 220.0)
	_bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_margin.add_theme_constant_override("margin_left", 44)
	_bottom_margin.add_theme_constant_override("margin_right", 44)
	_bottom_margin.add_theme_constant_override("margin_top", 0)
	_bottom_margin.add_theme_constant_override("margin_bottom", 0)
	add_child(_bottom_margin)

	_bottom_stack = VBoxContainer.new()
	_bottom_stack.name = "DialogueLayerStack"
	_bottom_stack.alignment = BoxContainer.ALIGNMENT_END
	_bottom_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_stack.size_flags_vertical = Control.SIZE_SHRINK_END
	_bottom_stack.add_theme_constant_override("separation", STACK_SEPARATION_PX)
	_bottom_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_margin.add_child(_bottom_stack)

	# 2a. Warm parchment Inner Monologue Whisper pill
	_thought_row = HBoxContainer.new()
	_thought_row.name = "InnerMonologueRow"
	_thought_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_thought_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_thought_row.size_flags_vertical = Control.SIZE_SHRINK_END
	_thought_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(_thought_row)

	_thought_panel = PanelContainer.new()
	_thought_panel.name = "InnerMonologuePill"
	_thought_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_thought_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_thought_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_thought_style = StyleBoxFlat.new()
	_thought_style.bg_color = COLOR_THOUGHT_BG
	_thought_style.border_color = COLOR_THOUGHT_BORDER
	_thought_style.set_border_width_all(1)
	_thought_style.set_corner_radius_all(16)
	_thought_style.content_margin_left = 18.0
	_thought_style.content_margin_right = 20.0
	_thought_style.content_margin_top = 8.0
	_thought_style.content_margin_bottom = 8.0
	_thought_style.shadow_color = COLOR_THOUGHT_SHADOW
	_thought_style.shadow_size = 6
	_thought_style.shadow_offset = Vector2(0.0, 2.0)
	_thought_panel.add_theme_stylebox_override("panel", _thought_style)
	_thought_row.add_child(_thought_panel)

	_thought_inner_row = HBoxContainer.new()
	_thought_inner_row.name = "ThoughtInnerRow"
	_thought_inner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_thought_inner_row.add_theme_constant_override("separation", 10)
	_thought_inner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thought_panel.add_child(_thought_inner_row)

	_thought_accent_bar = ColorRect.new()
	_thought_accent_bar.name = "ThoughtAccentQuill"
	_thought_accent_bar.custom_minimum_size = Vector2(3.0, 18.0)
	_thought_accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_thought_accent_bar.color = COLOR_THOUGHT_ACCENT
	_thought_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thought_inner_row.add_child(_thought_accent_bar)

	_thought_label = RichTextLabel.new()
	_thought_label.name = "InnerMonologueText"
	_thought_label.bbcode_enabled = false
	_thought_label.fit_content = false
	_thought_label.scroll_active = false
	_thought_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_thought_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thought_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_thought_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thought_label.add_theme_color_override("default_color", COLOR_THOUGHT_INK)
	if _font != null:
		_thought_label.add_theme_font_override("normal_font", _font)
	_thought_inner_row.add_child(_thought_label)

	# 2b. Subtle Speaker Role Badge pill
	_role_row = HBoxContainer.new()
	_role_row.name = "SpeakerRoleRow"
	_role_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_role_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_role_row.size_flags_vertical = Control.SIZE_SHRINK_END
	_role_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(_role_row)

	_role_panel = PanelContainer.new()
	_role_panel.name = "SpeakerRoleBadge"
	_role_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_role_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_role_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_role_style = StyleBoxFlat.new()
	_role_style.bg_color = COLOR_ROLE_BG
	_role_style.border_color = COLOR_ROLE_BORDER
	_role_style.set_border_width_all(1)
	_role_style.set_corner_radius_all(11)
	_role_style.content_margin_left = 12.0
	_role_style.content_margin_right = 14.0
	_role_style.content_margin_top = 4.0
	_role_style.content_margin_bottom = 4.0
	_role_panel.add_theme_stylebox_override("panel", _role_style)
	_role_row.add_child(_role_panel)

	_role_inner_row = HBoxContainer.new()
	_role_inner_row.name = "RoleInnerRow"
	_role_inner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_role_inner_row.add_theme_constant_override("separation", 7)
	_role_inner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_panel.add_child(_role_inner_row)

	_role_dot = ColorRect.new()
	_role_dot.name = "RoleWarmDot"
	_role_dot.custom_minimum_size = Vector2(5.0, 5.0)
	_role_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_role_dot.color = COLOR_ROLE_DOT
	_role_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_inner_row.add_child(_role_dot)

	_role_label = Label.new()
	_role_label.name = "RoleBadgeText"
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_role_label.add_theme_color_override("font_color", COLOR_ROLE_TEXT)
	if _font != null:
		_role_label.add_theme_font_override("font", _font)
	_role_inner_row.add_child(_role_label)


func _present_thought_visual(instant: bool) -> void:
	_kill_thought_tween()
	_thought_label.text = _thought_rendered
	_thought_row.visible = true
	_thought_panel.visible = true
	_fit_thought_box()

	if instant or not is_inside_tree():
		_thought_panel.modulate.a = 1.0
		return

	_thought_panel.modulate.a = 0.02
	_thought_fade_tween = create_tween()
	_thought_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_thought_fade_tween.tween_property(_thought_panel, "modulate:a", 1.0, FADE_IN_SEC)


func _present_role_visual(instant: bool) -> void:
	_kill_role_tween()
	_role_label.text = _role_text
	_role_row.visible = true
	_role_panel.visible = true
	_apply_role_typography()

	if instant or not is_inside_tree():
		_role_panel.modulate.a = 1.0
		return

	_role_panel.modulate.a = 0.02
	_role_fade_tween = create_tween()
	_role_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_role_fade_tween.tween_property(_role_panel, "modulate:a", 1.0, FADE_IN_SEC * 0.85)


func _present_radio_visual(instant: bool) -> void:
	_kill_radio_tween()
	var has_station: bool = not _radio_station.is_empty()
	_radio_station_label.text = _radio_station
	_radio_station_label.visible = has_station
	_radio_sep_label.visible = has_station
	_radio_text_label.text = _radio_raw
	_radio_panel.visible = true
	_apply_radio_typography()
	if _radio_wave_glyph != null:
		_radio_wave_glyph.set_state(_radio_wave_phase, _reduced_motion, COLOR_RADIO_WAVE)

	var target_alpha: float = minf(RADIO_MAX_ALPHA, RADIO_ALPHA_CEILING)
	if instant or not is_inside_tree():
		_radio_panel.modulate.a = target_alpha
		return

	_radio_panel.modulate.a = 0.02
	_radio_fade_tween = create_tween()
	_radio_fade_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_radio_fade_tween.tween_property(_radio_panel, "modulate:a", target_alpha, FADE_IN_SEC)


func _apply_typography() -> void:
	if not _built:
		return
	_fit_thought_box()
	_apply_role_typography()
	_apply_radio_typography()


func _fit_thought_box() -> void:
	if not _built or _thought_label == null:
		return
	var font_size: int = get_rendered_thought_font_size()
	var vp_size: Vector2 = _get_viewport_size_safe()
	var max_text_width: float = maxf(220.0, vp_size.x - 180.0)
	var measure_font: Font = _font if _font != null else ThemeDB.fallback_font

	var display_text: String = _thought_rendered if not _thought_rendered.is_empty() else _format_thought_for_scale(_thought_raw)
	var lines: PackedStringArray = display_text.split("\n", false)
	if lines.is_empty():
		lines = PackedStringArray([""])

	var max_line_w: float = 84.0
	var single_line_h: float = float(font_size) * 1.34
	if measure_font != null:
		for ln: String in lines:
			if ln.is_empty():
				continue
			var sz: Vector2 = measure_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			max_line_w = maxf(max_line_w, sz.x)
			single_line_h = maxf(single_line_h, sz.y)

	# Wrap into 2 balanced lines if pixel width exceeds viewport safe width (never shrink font)
	if lines.size() == 1 and max_line_w > max_text_width and lines[0].length() > 4:
		var per_line_cap: int = maxi(8, ceili(float(lines[0].length()) * 0.54))
		var wrapped: String = _split_balanced_two_lines(lines[0], per_line_cap)
		if wrapped != display_text:
			display_text = wrapped
			_thought_rendered = wrapped
			_thought_label.text = wrapped
			lines = wrapped.split("\n", false)
			max_line_w = 84.0
			if measure_font != null:
				for ln: String in lines:
					var sz2: Vector2 = measure_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
					max_line_w = maxf(max_line_w, sz2.x)
					single_line_h = maxf(single_line_h, sz2.y)

	_thought_label.add_theme_font_size_override("normal_font_size", font_size)
	_thought_style.content_margin_top = 10.0 if _font_scale >= 1.2 else 8.0
	_thought_style.content_margin_bottom = 10.0 if _font_scale >= 1.2 else 8.0
	var target_w: float = clampf(ceilf(max_line_w) + 14.0, 84.0, max_text_width)
	var line_count: int = maxi(1, lines.size())
	var line_gap: float = 5.0 if line_count > 1 else 0.0
	var target_h: float = ceilf(single_line_h * float(line_count) + line_gap) + 4.0
	_thought_label.custom_minimum_size = Vector2(target_w, target_h)
	_thought_accent_bar.custom_minimum_size = Vector2(3.0, clampf(target_h * 0.65, 16.0, 38.0))


func _apply_role_typography() -> void:
	if not _built or _role_label == null:
		return
	var font_size: int = get_rendered_role_font_size()
	_role_label.add_theme_font_size_override("font_size", font_size)
	var pad_v: float = 5.0 if _font_scale >= 1.2 else 4.0
	_role_style.content_margin_top = pad_v
	_role_style.content_margin_bottom = pad_v


func _apply_radio_typography() -> void:
	if not _built or _radio_text_label == null:
		return
	var text_size: int = get_rendered_radio_font_size()
	var station_size: int = roundi(float(BASE_STATION_FONT_SIZE) * _font_scale)
	_radio_text_label.add_theme_font_size_override("font_size", text_size)
	_radio_station_label.add_theme_font_size_override("font_size", station_size)
	_radio_sep_label.add_theme_font_size_override("font_size", station_size)
	var pad_v: float = 7.0 if _font_scale >= 1.2 else 5.0
	_radio_style.content_margin_top = pad_v
	_radio_style.content_margin_bottom = pad_v


func _apply_scene_luminance_styles() -> void:
	var t: float = clampf((_scene_luminance - 0.15) / 0.47, 0.0, 1.0)
	if _thought_style != null:
		# Slightly firmer border & opacity on sunlit morning scene_05 so parchment stays legible
		var bg_alpha: float = lerpf(0.88, 0.94, t)
		var border_alpha: float = lerpf(0.42, 0.68, t)
		_thought_style.bg_color = Color(COLOR_THOUGHT_BG.r, COLOR_THOUGHT_BG.g, COLOR_THOUGHT_BG.b, bg_alpha)
		_thought_style.border_color = Color(COLOR_THOUGHT_BORDER.r, COLOR_THOUGHT_BORDER.g, COLOR_THOUGHT_BORDER.b, border_alpha)
	if _role_style != null:
		var role_alpha: float = lerpf(0.76, 0.86, t)
		_role_style.bg_color = Color(COLOR_ROLE_BG.r, COLOR_ROLE_BG.g, COLOR_ROLE_BG.b, role_alpha)
	if _radio_style != null:
		# Keep panel fill soft; overall strip alpha stays <= RADIO_MAX_ALPHA (0.80 <= 0.82)
		var radio_bg_alpha: float = lerpf(0.70, 0.80, t)
		_radio_style.bg_color = Color(COLOR_RADIO_BG.r, COLOR_RADIO_BG.g, COLOR_RADIO_BG.b, radio_bg_alpha)


func _recompute_bottom_clearance() -> void:
	if not _built or _bottom_margin == null:
		return
	var vp_size: Vector2 = _get_viewport_size_safe()
	var required_base: float = _default_unbound_clearance_px()
	if _manual_bottom_clearance_px > 0.0:
		required_base = maxf(required_base, _manual_bottom_clearance_px)

	var hud_top_clearance: float = 0.0
	var has_active_hud_anchor: bool = false

	if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
		if _bound_subtitle_bar.has_active_subtitle() or _bound_subtitle_bar.is_subtitle_visible():
			has_active_hud_anchor = true
			hud_top_clearance = maxf(hud_top_clearance, _bound_subtitle_bar.get_required_clearance_px())
			var sr: Rect2 = _bound_subtitle_bar.get_scrim_rect()
			if sr.has_area():
				hud_top_clearance = maxf(hud_top_clearance, vp_size.y - sr.position.y)

	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills):
		if _bound_choice_pills.get_active_pill_count() > 0:
			has_active_hud_anchor = true
			var cr: Rect2 = _bound_choice_pills.get_cluster_rect()
			if cr.has_area():
				hud_top_clearance = maxf(hud_top_clearance, vp_size.y - cr.position.y)
			else:
				hud_top_clearance = maxf(hud_top_clearance, 180.0 * _font_scale)

	if _bound_voice_bar != null and is_instance_valid(_bound_voice_bar):
		if _bound_voice_bar.visible and _bound_voice_bar.modulate.a > 0.01:
			has_active_hud_anchor = true
			var vr: Rect2 = _bound_voice_bar.get_card_rect()
			if vr.has_area():
				hud_top_clearance = maxf(hud_top_clearance, vp_size.y - vr.position.y)

	if _has_external_rects:
		if _external_subtitle_rect.has_area():
			has_active_hud_anchor = true
			hud_top_clearance = maxf(hud_top_clearance, vp_size.y - _external_subtitle_rect.position.y)
		if _external_choice_rect.has_area():
			has_active_hud_anchor = true
			hud_top_clearance = maxf(hud_top_clearance, vp_size.y - _external_choice_rect.position.y)
		if _external_voice_rect.has_area():
			has_active_hud_anchor = true
			hud_top_clearance = maxf(hud_top_clearance, vp_size.y - _external_voice_rect.position.y)

	var target_clearance: float = required_base
	if has_active_hud_anchor:
		target_clearance = maxf(
			hud_top_clearance + DEFAULT_SUBTITLE_GAP_PX,
			_manual_bottom_clearance_px if _manual_bottom_clearance_px > 0.0 else 0.0
		)
	elif _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
		# Bound subtitle bar is currently silent: settle gently near lower frame without drifting too high
		target_clearance = maxf(48.0, _manual_bottom_clearance_px if _manual_bottom_clearance_px > 0.0 else 48.0)

	# Keep bottom stack safely below top radio whisper strip inside viewport
	var top_reserve: float = 112.0 if is_radio_whisper_visible() else 64.0
	var stack_height_est: float = 124.0 * _font_scale
	var max_clearance: float = maxf(96.0, vp_size.y - top_reserve - stack_height_est)
	_effective_bottom_clearance_px = clampf(ceilf(target_clearance), 44.0, max_clearance)

	var band_height: float = maxf(180.0, stack_height_est + 60.0)
	_bottom_margin.offset_bottom = -_effective_bottom_clearance_px
	_bottom_margin.offset_top = -(_effective_bottom_clearance_px + band_height)


func _default_unbound_clearance_px() -> float:
	if _font_scale >= LARGE_SCALE_THRESHOLD:
		return 154.0
	if _font_scale >= 1.15:
		return 124.0
	return 108.0


func _format_thought_for_scale(clean_thought: String) -> String:
	if clean_thought.is_empty():
		return ""
	var line_cap: int = 20 if _font_scale >= LARGE_SCALE_THRESHOLD else (26 if _font_scale >= 1.15 else 30)
	if clean_thought.length() <= line_cap:
		return clean_thought
	return _split_balanced_two_lines(clean_thought, line_cap)


func _split_balanced_two_lines(text_str: String, per_line_cap: int) -> String:
	var total_len: int = text_str.length()
	if total_len <= per_line_cap:
		return text_str
	var safe_cap: int = maxi(per_line_cap, ceili(float(total_len) * 0.5))
	var ideal_split: int = mini(safe_cap, ceili(float(total_len) * 0.52))
	var min_split: int = maxi(1, total_len - safe_cap)
	var max_split: int = mini(safe_cap, total_len - 1)
	var best_split: int = ideal_split
	var best_dist: int = 999
	for idx: int in range(min_split, max_split + 1):
		var prev_ch: String = text_str.substr(idx - 1, 1)
		if CLAUSE_BREAK_CHARS.contains(prev_ch):
			var dist: int = absi(idx - ideal_split)
			if dist < best_dist:
				best_dist = dist
				best_split = idx
	var first_line: String = text_str.substr(0, best_split).strip_edges()
	var second_line: String = text_str.substr(best_split).strip_edges()
	if second_line.is_empty():
		return first_line
	return "%s\n%s" % [first_line, second_line]


func _sanitize_single_line(raw: String) -> String:
	return raw.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").strip_edges()


func _clamp_text(text_str: String, max_chars: int) -> String:
	if text_str.length() <= max_chars:
		return text_str
	return text_str.substr(0, max_chars).strip_edges()


func _hide_thought_panel_visual() -> void:
	if _thought_panel != null:
		_thought_panel.visible = false
		_thought_panel.modulate.a = 0.0
	if _thought_row != null:
		_thought_row.visible = false


func _hide_thought_immediately() -> void:
	_hide_thought_panel_visual()
	if _thought_label != null:
		_thought_label.text = ""


func _hide_role_panel_visual() -> void:
	if _role_panel != null:
		_role_panel.visible = false
		_role_panel.modulate.a = 0.0
	if _role_row != null:
		_role_row.visible = false


func _hide_role_immediately() -> void:
	_hide_role_panel_visual()
	if _role_label != null:
		_role_label.text = ""


func _hide_radio_panel_visual() -> void:
	if _radio_panel != null:
		_radio_panel.visible = false
		_radio_panel.modulate.a = 0.0


func _hide_radio_immediately() -> void:
	_hide_radio_panel_visual()
	if _radio_text_label != null:
		_radio_text_label.text = ""
	if _radio_station_label != null:
		_radio_station_label.text = ""


func _kill_thought_tween() -> void:
	if _thought_fade_tween != null and _thought_fade_tween.is_valid():
		_thought_fade_tween.kill()
	_thought_fade_tween = null


func _kill_role_tween() -> void:
	if _role_fade_tween != null and _role_fade_tween.is_valid():
		_role_fade_tween.kill()
	_role_fade_tween = null


func _kill_radio_tween() -> void:
	if _radio_fade_tween != null and _radio_fade_tween.is_valid():
		_radio_fade_tween.kill()
	_radio_fade_tween = null


func _kill_all_tweens() -> void:
	_kill_thought_tween()
	_kill_role_tween()
	_kill_radio_tween()


func _update_process_state() -> void:
	var need_thought_timer: bool = _thought_active and _thought_timer_sec > 0.0
	var need_radio_timer: bool = _radio_active and _radio_timer_sec > 0.0
	var need_radio_wave: bool = (
		_radio_panel != null
		and _radio_panel.visible
		and not _reduced_motion
		and not _modal_suppressed
	)
	set_process(need_thought_timer or need_radio_timer or need_radio_wave)


func _get_viewport_size_safe() -> Vector2:
	if is_inside_tree():
		var rect_size: Vector2 = get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			return rect_size
	return Vector2(1280.0, 720.0)


func _measure_combined_occlusion_with_refs(
	sub_ref: MinimalSubtitleBar,
	choice_ref: ChoicePills,
	voice_ref: WeChatVoiceBar
) -> float:
	var vp_size: Vector2 = _get_viewport_size_safe()
	var vp_area: float = maxf(1.0, vp_size.x * vp_size.y)
	var covered: float = 0.0

	if is_thought_visible():
		var tr: Rect2 = get_thought_rect()
		covered += tr.size.x * tr.size.y
	if is_role_badge_visible():
		var rr: Rect2 = get_role_badge_rect()
		covered += rr.size.x * rr.size.y
	if is_radio_whisper_visible():
		var ar: Rect2 = get_radio_strip_rect()
		covered += ar.size.x * ar.size.y

	if sub_ref != null and is_instance_valid(sub_ref) and sub_ref.is_subtitle_visible():
		var sr: Rect2 = sub_ref.get_scrim_rect()
		covered += sr.size.x * sr.size.y
	elif _has_external_rects and _external_subtitle_rect.has_area():
		covered += _external_subtitle_rect.size.x * _external_subtitle_rect.size.y

	if choice_ref != null and is_instance_valid(choice_ref) and choice_ref.get_active_pill_count() > 0:
		for btn: Button in choice_ref.get_choice_buttons():
			if btn.is_visible_in_tree():
				var br: Rect2 = btn.get_global_rect()
				covered += br.size.x * br.size.y
	elif _has_external_rects and _external_choice_rect.has_area():
		covered += _external_choice_rect.size.x * _external_choice_rect.size.y

	if voice_ref != null and is_instance_valid(voice_ref) and voice_ref.visible and voice_ref.modulate.a > 0.01:
		var vr: Rect2 = voice_ref.get_card_rect()
		covered += vr.size.x * vr.size.y
	elif _has_external_rects and _external_voice_rect.has_area():
		covered += _external_voice_rect.size.x * _external_voice_rect.size.y

	return clampf(covered / vp_area, 0.0, 1.0)


func _emit_layout_telemetry() -> void:
	var occ: float = measure_occlusion_ratio(true)
	layout_updated.emit(occ, occ <= MAX_HUD_OCCLUSION_RATIO)


func _on_thought_fade_out_done() -> void:
	_thought_fade_tween = null
	_hide_thought_immediately()
	_update_process_state()
	thought_cleared.emit()
	_emit_layout_telemetry()


func _on_role_fade_out_done() -> void:
	_role_fade_tween = null
	_hide_role_immediately()
	role_badge_changed.emit("")
	_emit_layout_telemetry()


func _on_radio_fade_out_done() -> void:
	_radio_fade_tween = null
	_hide_radio_immediately()
	_update_process_state()
	radio_whisper_cleared.emit()
	_emit_layout_telemetry()


func _on_app_settings_updated(snapshot: Dictionary) -> void:
	apply_settings(snapshot)


func _on_hud_clearance_changed(_required_clearance_px: float) -> void:
	_refresh_layout_deferred.call_deferred()


func _on_hud_geometry_changed() -> void:
	_refresh_layout_deferred.call_deferred()


func _on_viewport_resized() -> void:
	_apply_safe_area()
	_apply_typography()
	_recompute_bottom_clearance()
	_emit_layout_telemetry()


func _refresh_layout_deferred() -> void:
	if not _built or not is_inside_tree():
		return
	_recompute_bottom_clearance()
	_emit_layout_telemetry()


func _apply_safe_area() -> void:
	if not _built or not is_inside_tree():
		return
	var margin_l: int = 44
	var margin_r: int = 44
	var margin_top: int = TOP_SAFE_MARGIN_PX
	if OS.has_feature("mobile"):
		var win: Rect2 = Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var inner: Rect2 = safe.intersection(win)
		var vp_size: Vector2 = get_viewport_rect().size
		if win.has_area() and inner.has_area() and vp_size.x > 0.0 and vp_size.y > 0.0:
			var units: Vector2 = vp_size / win.size
			var inset_first: Vector2 = (inner.position - win.position) * units
			var inset_last: Vector2 = (win.end - inner.end) * units
			margin_l += ceili(inset_first.x)
			margin_r += ceili(inset_last.x)
			margin_top += ceili(inset_first.y)
	_bottom_margin.add_theme_constant_override("margin_left", margin_l)
	_bottom_margin.add_theme_constant_override("margin_right", margin_r)
	_top_margin.add_theme_constant_override("margin_left", margin_l)
	_top_margin.add_theme_constant_override("margin_right", margin_r)
	_top_margin.add_theme_constant_override("margin_top", margin_top)


func _safe_str(val: Variant) -> String:
	if val == null:
		return ""
	return str(val)


func _safe_float(val: Variant, fallback: float = 0.0) -> float:
	if val == null:
		return fallback
	if val is float or val is int:
		return float(val)
	if val is String and (val as String).is_valid_float():
		return float(val as String)
	return fallback


func _can_emit_hardware_audio() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or not Engine.get_write_movie_path().is_empty()


func _resolve_canonical_bus(raw_bus: String, fallback_bus: StringName) -> StringName:
	var clean: String = _sanitize_single_line(raw_bus)
	if not clean.is_empty():
		var candidate: StringName = StringName(clean)
		if CANONICAL_AUDIO_BUSES.has(candidate):
			return candidate
	return fallback_bus


func _extract_dict_array(raw_items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Variant in raw_items:
		if item is Dictionary:
			out.append((item as Dictionary).duplicate(true))
	return out


func _index_sequence_beats() -> void:
	_sequence_beat_id_to_index.clear()
	for i: int in range(_sequence_beats.size()):
		var bid: String = _sanitize_single_line(_safe_str(_sequence_beats[i].get("beat_id", "")))
		if not bid.is_empty():
			_sequence_beat_id_to_index[bid] = i


func _index_sequence_speakers(raw_speakers: Variant) -> void:
	_sequence_speakers.clear()
	if not (raw_speakers is Array):
		return
	for item: Variant in (raw_speakers as Array):
		if item is Dictionary:
			var spk: Dictionary = item as Dictionary
			var sid: String = _sanitize_single_line(_safe_str(spk.get("speaker_id", "")))
			var dname: String = _sanitize_single_line(_safe_str(spk.get("display_name", "")))
			if not sid.is_empty() and not dname.is_empty():
				_sequence_speakers[sid] = dname


func _resolve_beat_speaker_display(beat: Dictionary) -> String:
	var raw_disp: Variant = beat.get("speaker_display", beat.get("speaker_name", beat.get("speaker", "")))
	var explicit_disp: String = ""
	if raw_disp is Dictionary:
		var disp_dict: Dictionary = raw_disp as Dictionary
		explicit_disp = _sanitize_single_line(_safe_str(disp_dict.get("display_name", disp_dict.get("name", ""))))
	else:
		explicit_disp = _sanitize_single_line(_safe_str(raw_disp))
	if not explicit_disp.is_empty():
		return explicit_disp
	var sid: String = _sanitize_single_line(_safe_str(beat.get("speaker_id", beat.get("speaker_branch_id", ""))))
	if sid.is_empty() or sid == "none" or sid == "narrator" or sid == "self" or sid == "player":
		return ""
	if _sequence_speakers.has(sid):
		return _sequence_speakers[sid]
	return sid


func _resolve_next_beat_index(beat: Dictionary, fallback_index: int) -> int:
	var next_id: String = _sanitize_single_line(_safe_str(
		beat.get("next", beat.get("next_beat_id", beat.get("next_beat", beat.get("jump_to_beat_id", ""))))
	))
	if not next_id.is_empty() and _sequence_beat_id_to_index.has(next_id):
		return _sequence_beat_id_to_index[next_id]
	return fallback_index


func _sequence_choice_page_slice(page_index: int) -> Dictionary:
	var total: int = _sequence_active_choices.size()
	if total <= 0:
		return {}
	if total <= ChoicePills.MAX_PILLS:
		return {"start": 0, "count": total, "has_more": false}
	var start: int = 0
	var page: int = 0
	while start < total:
		var remaining: int = total - start
		if remaining <= ChoicePills.MAX_PILLS:
			return {"start": start, "count": remaining, "has_more": false}
		var count: int = ChoicePills.MAX_PILLS - 1
		if page == page_index:
			return {"start": start, "count": count, "has_more": true}
		start += count
		page += 1
	return {"start": 0, "count": mini(total, ChoicePills.MAX_PILLS), "has_more": false}


func _present_sequence_choice_page(use_reduced: bool) -> void:
	if _bound_choice_pills == null or not is_instance_valid(_bound_choice_pills):
		return
	var slice: Dictionary = _sequence_choice_page_slice(_sequence_choice_page)
	if slice.is_empty():
		return
	var start: int = int(slice.get("start", 0))
	var count: int = int(slice.get("count", 0))
	var page_items: Array[Dictionary] = []
	for i: int in range(count):
		var idx: int = start + i
		if idx >= 0 and idx < _sequence_active_choices.size():
			page_items.append(_sequence_active_choices[idx].duplicate(true))
	if bool(slice.get("has_more", false)):
		page_items.append({
			"choice_id": String(SEQUENCE_MORE_CHOICES_ID),
			"label_text": "还有选择",
		})
	if page_items.is_empty():
		return
	if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar) and _bound_subtitle_bar.has_active_subtitle():
		_bound_choice_pills.set_bottom_clearance_px(_bound_subtitle_bar.get_required_clearance_px() + 18.0)
	_connect_sequence_choice_signal()
	_bound_choice_pills.present_dicts(page_items, use_reduced)


func _present_current_sequence_beat(use_reduced: bool) -> bool:
	var safety_steps: int = 0
	while _sequence_beat_index >= 0 and _sequence_beat_index < _sequence_beats.size() and safety_steps <= _sequence_beats.size():
		safety_steps += 1
		_sequence_showing_reply = false
		_sequence_reply_hold_sec = 0.0
		_sequence_pending_next_index = -1
		_sequence_pending_finish = false
		var beat: Dictionary = _sequence_beats[_sequence_beat_index]
		var beat_safe: bool = bool(beat.get("family_boundary_safe", true))
		var boundary_skip: bool = bool(beat.get("boundary_skip", false))
		var alt_text: String = _sanitize_single_line(_safe_str(beat.get("boundary_alt_text", beat.get("boundary_alt_subtitle", ""))))
		if _family_boundary_locked and (boundary_skip or (not beat_safe and alt_text.is_empty())):
			var skipped_next: int = _resolve_next_beat_index(beat, _sequence_beat_index + 1)
			if skipped_next == _sequence_beat_index or skipped_next < 0 or skipped_next >= _sequence_beats.size():
				_finish_sequence(use_reduced)
				return true
			_sequence_beat_index = skipped_next
			continue

		var raw_kind: String = _sanitize_single_line(_safe_str(
			beat.get("kind", beat.get("type", beat.get("beat_type", beat.get("delivery_mode", ""))))
		)).to_lower()
		var sub_text: String = _sanitize_single_line(_safe_str(
			beat.get("subtitle", beat.get("line_text", beat.get("display_caption", beat.get("transcript", ""))))
		))
		if _family_boundary_locked and not beat_safe and not alt_text.is_empty():
			sub_text = alt_text
		var thought_str: String = _sanitize_single_line(_safe_str(beat.get("thought_text", "")))
		if _family_boundary_locked and not beat_safe:
			var alt_thought: String = _sanitize_single_line(_safe_str(
				beat.get("boundary_alt_thought", beat.get("boundary_alt_thought_text", ""))
			))
			thought_str = alt_thought
		var cue_str: String = _sanitize_single_line(_safe_str(
			beat.get("action_cue", beat.get("stage_action", beat.get("action_note", beat.get("action_hint", ""))))
		))
		var speaker_disp: String = _resolve_beat_speaker_display(beat)
		if _family_boundary_locked and not beat_safe:
			speaker_disp = _sanitize_single_line(_safe_str(beat.get("boundary_alt_speaker", "")))
		var is_silence: bool = (
			raw_kind == "ambient_pause"
			or raw_kind == "silence"
			or raw_kind == "breathing"
			or raw_kind == "silence_hold"
			or raw_kind == "silence_action"
			or raw_kind == "silence_foley"
			or bool(beat.get("is_silence_beat", false))
			or bool(beat.get("silence_beat", false))
			or bool(beat.get("is_breathing_beat", false))
		)
		var raw_hold: Variant = beat.get("duration_sec", beat.get("hold_sec", beat.get("silence_hold_sec", beat.get("pause_sec", 0.0))))
		var hold_sec: float = maxf(0.0, _safe_float(raw_hold, 0.0))

		# 1. Speaker Role Badge (companion speakers only; quiet clear during silence/narrator beats)
		if not speaker_disp.is_empty() and speaker_disp != "我" and not is_silence:
			show_speaker_role_preset(speaker_disp, use_reduced, true)
		else:
			clear_speaker_role(use_reduced)

		# 2. Inner Monologue / Atmospheric Action Whisper (strictly >= 18px above subtitle bar)
		var whisper_line: String = thought_str
		if whisper_line.is_empty() and not cue_str.is_empty():
			whisper_line = cue_str
		if not whisper_line.is_empty():
			show_thought(whisper_line, 0.0, use_reduced, true)
		else:
			clear_thought(use_reduced)

		# 3. Subtitle / Silence coordination (never overlaps thought pill or role badge)
		if not sub_text.is_empty():
			var subtitle_speaker: String = speaker_disp if speaker_disp.length() <= 6 else ""
			if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
				_bound_subtitle_bar.show_line(sub_text, subtitle_speaker, use_reduced)
			sequence_subtitle_requested.emit(sub_text, subtitle_speaker, beat.duplicate(true))
		elif is_silence:
			if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar):
				_bound_subtitle_bar.clear(use_reduced)
			sequence_silence_requested.emit(hold_sec)

		# 4. Canonical AUD-4 voice & foley cue signals
		var voice_line_id: String = _sanitize_single_line(_safe_str(
			beat.get("v10_voice_line_id", beat.get("voice_id", ""))
		))
		var voice_key: String = _sanitize_single_line(_safe_str(
			beat.get("character_voice_key", beat.get("voice_key", ""))
		))
		var voice_bus: StringName = _resolve_canonical_bus(
			_safe_str(beat.get("bus", beat.get("bus_name", beat.get("voice_bus", "")))),
			&"Voice_Close"
		)
		if not voice_line_id.is_empty():
			sequence_voice_requested.emit(voice_line_id, voice_key, voice_bus)

		var single_sfx: String = _sanitize_single_line(_safe_str(
			beat.get("sfx_id", beat.get("foley_cue", beat.get("sfx_cue", beat.get("foley_sfx", ""))))
		))
		if not single_sfx.is_empty():
			var sfx_bus: StringName = &"Ambience" if single_sfx.begins_with("amb_") else &"SFX"
			sequence_sfx_requested.emit(single_sfx, sfx_bus)
		var raw_sfx_list: Variant = beat.get("sfx_ids", beat.get("ambience_ids", []))
		if raw_sfx_list is Array:
			for s_item: Variant in (raw_sfx_list as Array):
				var sid_str: String = _sanitize_single_line(_safe_str(s_item))
				if not sid_str.is_empty():
					var item_bus: StringName = &"Ambience" if sid_str.begins_with("amb_") else &"SFX"
					sequence_sfx_requested.emit(sid_str, item_bus)

		# 5. Multi-choice turn (equal-dignity pills including silent options)
		var raw_choices: Variant = beat.get("choices", [])
		var parsed_choices: Array[Dictionary] = _extract_dict_array(raw_choices as Array) if (raw_choices is Array) else []
		if _family_boundary_locked and not parsed_choices.is_empty():
			var safe_choices: Array[Dictionary] = []
			for choice_item: Dictionary in parsed_choices:
				if bool(choice_item.get("family_boundary_safe", true)):
					safe_choices.append(choice_item)
			parsed_choices = safe_choices
		if not parsed_choices.is_empty():
			_sequence_waiting_choice = true
			_sequence_active_choices = parsed_choices
			_sequence_choice_page = 0
			var beat_id_str: String = _sanitize_single_line(_safe_str(beat.get("beat_id", "")))
			if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills):
				_present_sequence_choice_page(use_reduced)
			sequence_choices_requested.emit(parsed_choices, beat_id_str)
		else:
			_sequence_waiting_choice = false
			_sequence_active_choices.clear()
			_sequence_choice_page = 0
			if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills):
				if is_silence:
					_bound_choice_pills.dismiss(use_reduced)
					_disconnect_sequence_choice_signal()
				else:
					var advance_label: String = "进入" if raw_kind == "chapter_open" else "继续"
					var advance_items: Array[Dictionary] = [{
						"choice_id": String(SEQUENCE_CONTINUE_ID),
						"label_text": advance_label,
					}]
					if _bound_subtitle_bar != null and is_instance_valid(_bound_subtitle_bar) and _bound_subtitle_bar.has_active_subtitle():
						_bound_choice_pills.set_bottom_clearance_px(_bound_subtitle_bar.get_required_clearance_px() + 18.0)
					_connect_sequence_choice_signal()
					_bound_choice_pills.present_dicts(advance_items, use_reduced)

		_recompute_bottom_clearance()
		_refresh_layout_deferred.call_deferred()
		_emit_layout_telemetry()
		sequence_beat_presented.emit(_sequence_kind, _sequence_beat_index, beat.duplicate(true))
		return true

	_finish_sequence(use_reduced)
	return true


func _finish_sequence(use_reduced: bool) -> void:
	var ended_kind: StringName = _sequence_kind
	var ended_id: String = _sequence_id
	_disconnect_sequence_choice_signal()
	_reset_sequence_state()
	clear_thought(use_reduced)
	clear_speaker_role(use_reduced)
	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills) and _bound_choice_pills.visible:
		_bound_choice_pills.dismiss(use_reduced)
	sequence_finished.emit(ended_kind, ended_id)


func _reset_sequence_state() -> void:
	_sequence_active = false
	_sequence_kind = &""
	_sequence_id = ""
	_sequence_title = ""
	_sequence_beats.clear()
	_sequence_beat_id_to_index.clear()
	_sequence_speakers.clear()
	_sequence_beat_index = -1
	_sequence_waiting_choice = false
	_sequence_active_choices.clear()
	_sequence_choice_page = 0
	_sequence_showing_reply = false
	_sequence_reply_hold_sec = 0.0
	_sequence_pending_next_index = -1
	_sequence_pending_finish = false


func _connect_sequence_choice_signal() -> void:
	if _sequence_choice_connected or _bound_choice_pills == null or not is_instance_valid(_bound_choice_pills):
		return
	if not _bound_choice_pills.choice_requested.is_connected(_on_bound_choice_requested):
		_bound_choice_pills.choice_requested.connect(_on_bound_choice_requested)
	_sequence_choice_connected = true


func _disconnect_sequence_choice_signal() -> void:
	if _bound_choice_pills != null and is_instance_valid(_bound_choice_pills):
		if _bound_choice_pills.choice_requested.is_connected(_on_bound_choice_requested):
			_bound_choice_pills.choice_requested.disconnect(_on_bound_choice_requested)
	_sequence_choice_connected = false


func _on_bound_choice_requested(choice_id: StringName) -> void:
	if _sequence_active and _sequence_waiting_choice:
		if choice_id == SEQUENCE_MORE_CHOICES_ID:
			_sequence_choice_page += 1
			_present_sequence_choice_page(_reduced_motion)
		else:
			select_sequence_choice(choice_id, _reduced_motion)
	elif _sequence_active and not _sequence_showing_reply and choice_id == SEQUENCE_CONTINUE_ID:
		sequence_advance_requested.emit()
