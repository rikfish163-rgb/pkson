class_name FusionActDirector
extends Control

## Complete 5-Act Soft-Anchored Fusion Director inside game/scenes/main.tscn.
## Preserves SceneStage25D (all 6 watercolor plates + weather/lighting shaders),
## AudioStage (ambient + foley + music, zero robotic voice/mic), and TitleScreen,
## layering tactile unruly-word editing + growing 3D HeartResourceCursor3D (20 -> 54 hearts).

signal fusion_act_changed(act_id: String, stage_id: String)
signal fusion_completed_card(card_id: String, hearts: int)
signal fusion_boundary_chosen(choice_id: String, locked: bool)
signal fusion_finished()

const FONT_PATH: String = "res://assets/fonts/lxgw_wenkai.ttf"
const ACT_ORDER: Array[String] = ["act1", "act2", "act3", "act4", "act5"]

var _stage: SceneStage25D = null
var _cursor_overlay: FusionCursorOverlay = null
var _audio_stage: Node = null
var _font: Font = null

var _acts: Array[Dictionary] = []
var _active: bool = false
var _current_act_id: String = "act0"
var _acts_visited: Array[String] = []
var _plates_rendered: Array[String] = []
var _verbs_used: Array[String] = []
var _completed_cards: Array[String] = []
var _rescued_keepsakes: Array[String] = []
var _active_nodes: Array[Control] = []
var _day1_stroke_points: PackedVector2Array = PackedVector2Array()

var _meaningful_interactions: int = 0
var _hearts_start: int = 20
var _hearts_current: int = 20
var _growth_current: float = 0.72
var _family_boundary_locked: bool = false
var _boundary_choice_id: String = ""
var _boundary_submitted: bool = false
var _reduced_motion: bool = false
var _tap_replace_drag: bool = false
var _advance_token: int = 0
var _modal_blocker: Callable = Callable()

var _act_caption_label: Label = null
var _hearts_badge: Label = null
var _subtitle_panel: PanelContainer = null
var _subtitle_label: Label = null
var _card_layer: Control = null
var _second_pen_ribbon: Control = null
var _boundary_box: HBoxContainer = null
var _boundary_close_btn: Button = null
var _boundary_lamp_btn: Button = null
var _keepsake_panel: PanelContainer = null
var _keepsake_list: VBoxContainer = null
var _restart_btn: Button = null


class SecondPenRibbon extends Control:
	## Soft warm-gold replay of the player's actual Act 1 red-pen stroke on Act 5 morning!
	var pts: PackedVector2Array = PackedVector2Array()
	var progress: float = 0.0
	var active_replay: bool = false

	func start_replay(norm_pts: PackedVector2Array) -> void:
		pts = norm_pts.duplicate()
		if pts.size() < 2:
			pts = PackedVector2Array([Vector2(0.18, 0.56), Vector2(0.45, 0.44), Vector2(0.72, 0.52), Vector2(0.86, 0.46)])
		progress = 0.0
		active_replay = true
		queue_redraw()

	func stop_replay() -> void:
		active_replay = false
		progress = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not active_replay:
			return
		progress = minf(1.0, progress + delta * 0.65)
		queue_redraw()

	func _draw() -> void:
		if not active_replay or pts.size() < 2:
			return
		var rect_x: float = size.x * 0.28
		var rect_w: float = size.x * 0.44
		var rect_y: float = size.y * 0.20
		var rect_h: float = size.y * 0.16
		var show_n: int = maxi(2, int(round(float(pts.size()) * progress)))
		var line := PackedVector2Array()
		for i: int in range(mini(show_n, pts.size())):
			var p: Vector2 = pts[i]
			line.append(Vector2(rect_x + p.x * rect_w, rect_y + p.y * rect_h))
		if line.size() >= 2:
			var glow_a: float = 0.34 if progress < 1.0 else 0.22
			draw_polyline(line, Color(1.0, 0.86, 0.46, glow_a), 14.0, true)
			draw_polyline(line, Color(1.0, 0.94, 0.72, 0.85), 4.0, true)


func _ready() -> void:
	name = "FusionActDirector"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_acts = FusionTypes.get_act_definitions()
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_build_ui()
	visible = false


func bind_dependencies(stage: SceneStage25D, cursor_overlay: FusionCursorOverlay, audio_stage: Node) -> void:
	_stage = stage
	_cursor_overlay = cursor_overlay
	_audio_stage = audio_stage
	_record_visited("act0", "scene_00_title_warm_window")
	if _cursor_overlay != null:
		_cursor_overlay.set_morph_state(0)
		_cursor_overlay.set_love_progress(0, 0.72, 20)
		_cursor_overlay.set_parked(false)
		_cursor_overlay.set_cursor_visible(false) # Keep serene Title window 100% pure


func apply_settings(settings: Dictionary) -> void:
	_reduced_motion = bool(settings.get("reduced_motion", false))
	_tap_replace_drag = bool(settings.get("tap_replace_drag", false))
	if _cursor_overlay != null:
		_cursor_overlay.set_reduced_motion(_reduced_motion)
	for node: Control in _active_nodes:
		if "reduced_motion" in node:
			node.set("reduced_motion", _reduced_motion)
		if "tap_replace_drag" in node:
			node.set("tap_replace_drag", _tap_replace_drag)


func set_modal_blocker(cb: Callable) -> void:
	_modal_blocker = cb


func deactivate_fusion() -> void:
	_advance_token += 1
	_active = false
	_current_act_id = "act0"
	_clear_cards()
	if _second_pen_ribbon is SecondPenRibbon:
		(_second_pen_ribbon as SecondPenRibbon).stop_replay()
	if _boundary_box != null:
		_boundary_box.visible = false
	if _keepsake_panel != null:
		_keepsake_panel.visible = false
	if _subtitle_panel != null:
		_subtitle_panel.visible = false
	visible = false
	if _cursor_overlay != null:
		_cursor_overlay.set_parked(false)
		_cursor_overlay.set_cursor_visible(false)


func _input(event: InputEvent) -> void:
	if not _active or _cursor_overlay == null:
		return
	if _modal_blocker.is_valid() and bool(_modal_blocker.call()):
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_cursor_overlay.set_pointer_screen(mm.position)


func begin_act_1() -> void:
	_advance_token += 1
	_active = true
	_completed_cards.clear()
	_verbs_used.clear()
	_rescued_keepsakes.clear()
	_meaningful_interactions = 0
	_hearts_current = 20
	_growth_current = 0.72
	_hearts_start = 20
	_family_boundary_locked = false
	_boundary_choice_id = ""
	_boundary_submitted = false
	_day1_stroke_points.clear()
	_acts_visited.clear()
	_plates_rendered.clear()
	_record_visited("act0", "scene_00_title_warm_window")
	visible = true
	_boundary_box.visible = false
	_keepsake_panel.visible = false
	(_second_pen_ribbon as SecondPenRibbon).stop_replay()
	if _cursor_overlay != null:
		_cursor_overlay.set_parked(false)
		_cursor_overlay.set_cursor_visible(true)
		_cursor_overlay.set_morph_state(0)
		_cursor_overlay.set_love_progress(0, 0.72, 20)
	_enter_act_by_id("act1")


func restart_to_act_1() -> void:
	_clear_cards()
	_play_sfx("sfx_paper_rustle")
	begin_act_1()


func _enter_act_by_id(act_id: String) -> void:
	var act_def: Dictionary = _find_act(act_id)
	if act_def.is_empty():
		return
	_current_act_id = act_id
	var stage_id: String = String(act_def.get("stage_id", "scene_01_rain_commute_store"))
	var mood: int = int(act_def.get("mood", NarrativeTypes.LightingMood.WARM_LAMP))
	_record_visited(act_id, stage_id)

	if _stage != null:
		_stage.load_stage(StringName(stage_id), {}, mood)
	if _audio_stage != null and _audio_stage.has_method("set_scene_sound"):
		_audio_stage.call("set_scene_sound", StringName(String(act_def.get("ambience", "amb_rain_night"))), int(act_def.get("stem_level", 0)))

	_act_caption_label.text = String(act_def.get("title", ""))
	_subtitle_label.text = String(act_def.get("subtitle", ""))
	_subtitle_panel.visible = true
	_boundary_box.visible = false
	_keepsake_panel.visible = false
	_sync_diegetic_hearts_badge()
	_clear_cards()

	var ribbon: SecondPenRibbon = _second_pen_ribbon as SecondPenRibbon
	if act_id == "act5":
		ribbon.start_replay(_day1_stroke_points)
		if _cursor_overlay != null:
			_cursor_overlay.set_morph_state(3) # SEAL
	else:
		ribbon.stop_replay()
		if _cursor_overlay != null:
			_cursor_overlay.set_morph_state(0)

	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var cards_raw: Array = act_def.get("cards", [])
	for idx: int in range(cards_raw.size()):
		var cdef: Dictionary = cards_raw[idx] as Dictionary
		var v: int = int(cdef.get("verb", FusionTypes.VerbKind.STRIKE))
		var norm: Vector2 = cdef.get("anchor_norm", Vector2(0.5, 0.50)) as Vector2
		var center_px := Vector2(norm.x * vp_size.x, norm.y * vp_size.y)
		var tag_id: int = ACT_ORDER.find(act_id) * 10 + idx + 1

		if v == FusionTypes.VerbKind.STRIKE:
			var sc: FusionWordCard = FusionWordCard.new()
			sc.reduced_motion = _reduced_motion
			sc.tap_replace_drag = _tap_replace_drag
			sc.anxious_jitter = bool(cdef.get("anxious_jitter", false))
			_card_layer.add_child(sc)
			sc.configure(cdef, tag_id, idx == 0)
			sc.set_anchor_center(center_px)
			sc.stroke_started.connect(_on_card_stroke_started)
			sc.stroke_progressed.connect(_on_card_stroke_progressed)
			sc.stroke_cancelled.connect(_on_card_stroke_cancelled)
			sc.stroke_path_recorded.connect(_on_card_stroke_path_recorded)
			sc.card_completed.connect(_on_card_completed)
			sc.hover_changed.connect(_on_card_hover_changed)
			_active_nodes.append(sc)
		else:
			var sp: FusionSpecialCards.BaseSpecialCard = null
			match v:
				FusionTypes.VerbKind.WEDGE:
					sp = FusionSpecialCards.WedgeCard.new()
				FusionTypes.VerbKind.REORDER:
					sp = FusionSpecialCards.ReorderCard.new()
				FusionTypes.VerbKind.HOLD_CUT:
					sp = FusionSpecialCards.HoldCutCard.new()
				FusionTypes.VerbKind.WAX_SEAL:
					sp = FusionSpecialCards.WaxSealCard.new()
			if sp != null:
				sp.card_id = String(cdef.get("id", "sp"))
				sp.verb = v
				sp.sfx_id = String(cdef.get("sfx", "sfx_paper_rustle"))
				sp.stamp_tag = tag_id
				sp.reduced_motion = _reduced_motion
				sp.tap_replace_drag = _tap_replace_drag
				_card_layer.add_child(sp)
				sp.position = center_px - sp.size * 0.5
				sp.card_completed.connect(_on_card_completed)
				sp.hover_changed.connect(_on_card_hover_changed)
				sp.stroke_progressed.connect(_on_card_stroke_progressed)
				sp.stroke_cancelled.connect(_on_card_stroke_cancelled)
				sp.sub_feedback.connect(_on_special_sub_feedback)
				_active_nodes.append(sp)

	fusion_act_changed.emit(act_id, stage_id)


func _on_special_sub_feedback(cue: String) -> void:
	match cue:
		"elastic_snap":
			_play_sfx("sfx_paper_rustle")
		"symptom_regrew":
			_play_sfx("sfx_glass_wipe")


func _on_card_hover_changed(_card_id: String, hovered: bool, verb: int) -> void:
	if _cursor_overlay == null:
		return
	if not hovered:
		_cursor_overlay.set_morph_state(3 if _current_act_id == "act5" else 0)
		return
	match verb:
		FusionTypes.VerbKind.WEDGE:
			_cursor_overlay.set_morph_state(2) # WEDGE
		FusionTypes.VerbKind.WAX_SEAL:
			_cursor_overlay.set_morph_state(3) # SEAL
		_:
			_cursor_overlay.set_morph_state(1) # PEN


func _on_card_stroke_started(_card_id: String, verb: int) -> void:
	if _cursor_overlay != null:
		_cursor_overlay.set_morph_state(2 if verb == FusionTypes.VerbKind.WEDGE else 1)


func _on_card_stroke_progressed(_card_id: String, screen_pos: Vector2, tag: int, should_stamp: bool) -> void:
	if _cursor_overlay == null:
		return
	_cursor_overlay.set_pointer_screen(screen_pos)
	if should_stamp:
		_cursor_overlay.spawn_stamp_at_screen(screen_pos, tag)


func _on_card_stroke_cancelled(_card_id: String, tag: int) -> void:
	if _cursor_overlay != null:
		_cursor_overlay.clear_stamps_for_tag(tag)
		_cursor_overlay.set_morph_state(3 if _current_act_id == "act5" else 0)


func _on_card_stroke_path_recorded(_card_id: String, norm_points: PackedVector2Array) -> void:
	if _current_act_id == "act1" and _day1_stroke_points.is_empty() and norm_points.size() >= 2:
		_day1_stroke_points = norm_points.duplicate()


func _on_card_completed(card_id: String, verb: int, screen_center: Vector2, tag: int) -> void:
	if _completed_cards.has(card_id):
		return
	_completed_cards.append(card_id)
	_meaningful_interactions += 1
	var vname: String = FusionTypes.verb_name(verb)
	if not _verbs_used.has(vname):
		_verbs_used.append(vname)

	var cdef: Dictionary = _find_card_def(_current_act_id, card_id)
	var keep_line: String = String(cdef.get("keepsake_text", ""))
	if not keep_line.is_empty() and not _rescued_keepsakes.has(keep_line):
		_rescued_keepsakes.append(keep_line)

	var next_hearts: int = int(cdef.get("hearts_after", _hearts_current + 4))
	var next_level: int = int(cdef.get("love_level", 1))
	var next_growth: float = float(cdef.get("growth_after", _growth_current + 0.08))
	var sfx: String = String(cdef.get("sfx", "sfx_paper_rustle"))
	var mood_after: int = int(cdef.get("mood_after", NarrativeTypes.LightingMood.WARM_LAMP))

	var delta_h: int = 4
	if verb == FusionTypes.VerbKind.WAX_SEAL:
		delta_h = 4
	elif verb == FusionTypes.VerbKind.HOLD_CUT:
		delta_h = 6
	_hearts_current = clampi(maxi(_hearts_current + delta_h, next_hearts), 20, 54)
	_growth_current = clampf(maxf(_growth_current, next_growth), 0.72, 1.32)
	_play_sfx(sfx)

	if _cursor_overlay != null:
		_cursor_overlay.clear_stamps_for_tag(tag)
		_cursor_overlay.set_love_progress(next_level, _growth_current, _hearts_current)
		_cursor_overlay.absorb_love_from_screen(screen_center, 12 if verb == FusionTypes.VerbKind.WAX_SEAL else 8)
		_cursor_overlay.set_morph_state(3 if verb == FusionTypes.VerbKind.WAX_SEAL else 0)

	if _stage != null:
		_stage.apply_scene_preset(StringName(_find_act(_current_act_id).get("stage_id", "scene_01_rain_commute_store")), mood_after, 0.75)

	_sync_diegetic_hearts_badge()
	fusion_completed_card.emit(card_id, _hearts_current)

	# Update primary focus shimmer on remaining FusionWordCards
	var remaining: int = 0
	for node: Control in _active_nodes:
		var done: bool = bool(node.call("is_completed"))
		if not done:
			if "is_primary_focus" in node:
				node.set("is_primary_focus", remaining == 0)
			remaining += 1
		elif "is_primary_focus" in node:
			node.set("is_primary_focus", false)

	if remaining > 0:
		return

	var act_def: Dictionary = _find_act(_current_act_id)
	_subtitle_label.text = String(act_def.get("next_subtitle", ""))

	if _current_act_id == "act4":
		_boundary_box.visible = true
		return
	if _current_act_id == "act5":
		_schedule_show_keepsake_postcard()
		return

	var idx: int = ACT_ORDER.find(_current_act_id)
	if idx >= 0 and idx + 1 < ACT_ORDER.size():
		var next_act_id: String = ACT_ORDER[idx + 1]
		var tok: int = _advance_token
		get_tree().create_timer(1.85).timeout.connect(func() -> void:
			if _active and tok == _advance_token:
				_enter_act_by_id(next_act_id)
		)


func _on_boundary_chosen(choice_id: String, locked: bool) -> void:
	if _boundary_submitted:
		return
	_boundary_submitted = true
	_family_boundary_locked = locked
	_boundary_choice_id = choice_id
	_boundary_box.visible = false
	_play_sfx("sfx_paper_rustle")
	var note_line: String = "先带上房门，好好歇会儿" if locked else "留盏小灯，明天再慢慢聊"
	if not _rescued_keepsakes.has(note_line):
		_rescued_keepsakes.append(note_line)
	fusion_boundary_chosen.emit(choice_id, locked)
	var tok: int = _advance_token
	get_tree().create_timer(0.65).timeout.connect(func() -> void:
		if _active and tok == _advance_token:
			_enter_act_by_id("act5")
	)


func _schedule_show_keepsake_postcard() -> void:
	var tok: int = _advance_token
	get_tree().create_timer(1.65).timeout.connect(func() -> void:
		if not _active or tok != _advance_token:
			return
		for child: Node in _keepsake_list.get_children():
			child.queue_free()
		for line: String in _rescued_keepsakes:
			var l := Label.new()
			l.text = "· " + line
			l.add_theme_color_override("font_color", Color(0.28, 0.21, 0.16, 0.96))
			l.add_theme_font_size_override("font_size", 18)
			if _font != null:
				l.add_theme_font_override("font", _font)
			_keepsake_list.add_child(l)
		_clear_cards()
		_keepsake_panel.visible = true
		if _cursor_overlay != null:
			var pr: Rect2 = _keepsake_panel.get_global_rect()
			var park_pt := Vector2(pr.end.x - 36.0, pr.end.y - 54.0) if pr.size.x > 100.0 else Vector2(820.0, 466.0)
			# Park the matte Blender 3D wax seal cleanly in the bottom-right stamp corner (0% text overlap!)
			_cursor_overlay.set_parked(true, park_pt, _cursor_overlay.has_seal_medallion())
		fusion_finished.emit()
	)


func _build_ui() -> void:
	_second_pen_ribbon = SecondPenRibbon.new()
	_second_pen_ribbon.name = "SecondPenRibbon"
	_second_pen_ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_second_pen_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_second_pen_ribbon)

	_card_layer = Control.new()
	_card_layer.name = "WordCardLayer"
	_card_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_layer)

	var cap_pill := PanelContainer.new()
	cap_pill.name = "ActCaptionPill"
	cap_pill.position = Vector2(36.0, 22.0)
	cap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cpsb := StyleBoxFlat.new()
	cpsb.bg_color = Color(0.15, 0.11, 0.08, 0.72)
	cpsb.border_color = Color(0.95, 0.85, 0.70, 0.34)
	cpsb.set_border_width_all(1)
	cpsb.set_corner_radius_all(16)
	cpsb.content_margin_left = 16.0
	cpsb.content_margin_right = 16.0
	cpsb.content_margin_top = 6.0
	cpsb.content_margin_bottom = 6.0
	cap_pill.add_theme_stylebox_override("panel", cpsb)
	add_child(cap_pill)

	_act_caption_label = Label.new()
	_act_caption_label.name = "ActCaption"
	_act_caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_caption_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.90, 0.98))
	_act_caption_label.add_theme_font_size_override("font_size", 19)
	if _font != null:
		_act_caption_label.add_theme_font_override("font", _font)
	cap_pill.add_child(_act_caption_label)

	var hearts_pill := PanelContainer.new()
	hearts_pill.name = "HeartsWarmthPill"
	hearts_pill.anchor_left = 1.0
	hearts_pill.anchor_right = 1.0
	hearts_pill.offset_left = -224.0
	hearts_pill.offset_right = -78.0
	hearts_pill.offset_top = 22.0
	hearts_pill.offset_bottom = 58.0
	hearts_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts_pill.add_theme_stylebox_override("panel", cpsb)
	add_child(hearts_pill)

	_hearts_badge = Label.new()
	_hearts_badge.name = "DiegeticHeartSignifier"
	_hearts_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hearts_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hearts_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hearts_badge.add_theme_color_override("font_color", Color(1.0, 0.80, 0.74, 0.98))
	_hearts_badge.add_theme_font_size_override("font_size", 17)
	if _font != null:
		_hearts_badge.add_theme_font_override("font", _font)
	hearts_pill.add_child(_hearts_badge)

	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.name = "FusionSubtitleBar"
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -330.0
	_subtitle_panel.offset_right = 330.0
	_subtitle_panel.offset_top = -94.0
	_subtitle_panel.offset_bottom = -36.0
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.11, 0.09, 0.70)
	psb.border_color = Color(0.95, 0.84, 0.68, 0.32)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(20)
	psb.content_margin_left = 24.0
	psb.content_margin_right = 24.0
	psb.content_margin_top = 10.0
	psb.content_margin_bottom = 10.0
	_subtitle_panel.add_theme_stylebox_override("panel", psb)
	add_child(_subtitle_panel)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.add_theme_color_override("font_color", Color(0.985, 0.962, 0.916, 1.0))
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	if _font != null:
		_subtitle_label.add_theme_font_override("font", _font)
	_subtitle_panel.add_child(_subtitle_label)

	# Act 4 equal-dignity boundary choice pills
	_boundary_box = HBoxContainer.new()
	_boundary_box.name = "Act4BoundaryPills"
	_boundary_box.anchor_left = 0.5
	_boundary_box.anchor_right = 0.5
	_boundary_box.anchor_top = 1.0
	_boundary_box.anchor_bottom = 1.0
	_boundary_box.offset_left = -250.0
	_boundary_box.offset_right = 250.0
	_boundary_box.offset_top = -168.0
	_boundary_box.offset_bottom = -118.0
	_boundary_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_boundary_box.add_theme_constant_override("separation", 20)
	_boundary_box.visible = false
	add_child(_boundary_box)

	_boundary_close_btn = _make_warm_pill("先带上房门歇会儿")
	_boundary_close_btn.name = "BoundaryLockButton"
	_boundary_close_btn.pressed.connect(func() -> void: _on_boundary_chosen("close_door_rest", true))
	_boundary_box.add_child(_boundary_close_btn)

	_boundary_lamp_btn = _make_warm_pill("留盏小灯晚点再说")
	_boundary_lamp_btn.name = "BoundaryLampButton"
	_boundary_lamp_btn.pressed.connect(func() -> void: _on_boundary_chosen("leave_small_lamp", false))
	_boundary_box.add_child(_boundary_lamp_btn)

	# Act 5 Warm Keepsake Postcard (zero scores/counts!)
	_keepsake_panel = PanelContainer.new()
	_keepsake_panel.name = "MorningKeepsakePostcard"
	_keepsake_panel.anchor_left = 0.5
	_keepsake_panel.anchor_right = 0.5
	_keepsake_panel.anchor_top = 0.5
	_keepsake_panel.anchor_bottom = 0.5
	_keepsake_panel.offset_left = -225.0
	_keepsake_panel.offset_right = 225.0
	_keepsake_panel.offset_top = -182.0
	_keepsake_panel.offset_bottom = 152.0
	_keepsake_panel.visible = false
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.980, 0.955, 0.902, 0.94)
	ksb.border_color = Color(0.76, 0.56, 0.42, 0.78)
	ksb.set_border_width_all(2)
	ksb.set_corner_radius_all(18)
	ksb.content_margin_left = 28.0
	ksb.content_margin_right = 28.0
	ksb.content_margin_top = 22.0
	ksb.content_margin_bottom = 22.0
	_keepsake_panel.add_theme_stylebox_override("panel", ksb)
	add_child(_keepsake_panel)

	var kvbox := VBoxContainer.new()
	kvbox.add_theme_constant_override("separation", 10)
	_keepsake_panel.add_child(kvbox)

	var ktitle := Label.new()
	ktitle.text = "给明天留的一份 · 早安手札"
	ktitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ktitle.add_theme_color_override("font_color", Color(0.56, 0.19, 0.14, 1.0))
	ktitle.add_theme_font_size_override("font_size", 22)
	if _font != null:
		ktitle.add_theme_font_override("font", _font)
	kvbox.add_child(ktitle)

	_keepsake_list = VBoxContainer.new()
	_keepsake_list.add_theme_constant_override("separation", 6)
	kvbox.add_child(_keepsake_list)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0)
	kvbox.add_child(spacer)

	_restart_btn = _make_warm_pill("再过一遍")
	_restart_btn.name = "RestartFusionButton"
	_restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart_btn.pressed.connect(restart_to_act_1)
	kvbox.add_child(_restart_btn)


func _make_warm_pill(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(188.0, 44.0)
	btn.add_theme_color_override("font_color", Color(0.24, 0.18, 0.14, 1.0))
	btn.add_theme_font_size_override("font_size", 18)
	if _font != null:
		btn.add_theme_font_override("font", _font)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.976, 0.949, 0.894, 0.94)
	sb.border_color = Color(0.65, 0.54, 0.44, 0.80)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn


func _sync_diegetic_hearts_badge() -> void:
	var filled: int = clampi(int(round(float(_hearts_current - 20) / 8.5)) + 1, 1, 5)
	var glyphs: String = ""
	for _i: int in range(filled):
		glyphs += "♥ "
	_hearts_badge.text = glyphs.strip_edges()


func _clear_cards() -> void:
	for node: Control in _active_nodes:
		if is_instance_valid(node):
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.visible = false
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_active_nodes.clear()


func _find_act(act_id: String) -> Dictionary:
	for a: Dictionary in _acts:
		if String(a.get("id", "")) == act_id:
			return a
	return {}


func _find_card_def(act_id: String, card_id: String) -> Dictionary:
	var act: Dictionary = _find_act(act_id)
	for c: Variant in act.get("cards", []):
		if c is Dictionary and String((c as Dictionary).get("id", "")) == card_id:
			return c as Dictionary
	return {}


func _record_visited(act_id: String, stage_id: String) -> void:
	if not _acts_visited.has(act_id):
		_acts_visited.append(act_id)
	if not _plates_rendered.has(stage_id):
		_plates_rendered.append(stage_id)


func _play_sfx(sfx_id: String) -> void:
	if _audio_stage != null and _audio_stage.has_method("play_sfx"):
		_audio_stage.call("play_sfx", StringName(sfx_id))


func get_telemetry_snapshot() -> Dictionary:
	var play_acts: int = 0
	for a: String in _acts_visited:
		if a in ACT_ORDER:
			play_acts += 1
	return {
		"active": _active,
		"current_act_id": _current_act_id,
		"acts_visited": _acts_visited.duplicate(),
		"acts_visited_count": play_acts,
		"watercolor_plates_rendered": _plates_rendered.size(),
		"plates": _plates_rendered.duplicate(),
		"completed_cards": _completed_cards.duplicate(),
		"meaningful_interactions": _meaningful_interactions,
		"distinct_verbs": _verbs_used.size(),
		"verbs_used": _verbs_used.duplicate(),
		"cursor_hearts_start": _hearts_start,
		"cursor_hearts_end": _hearts_current,
		"cursor_growth": _growth_current,
		"family_boundary_locked": _family_boundary_locked,
		"boundary_choice_id": _boundary_choice_id,
		"keepsake_count": _rescued_keepsakes.size(),
	}


func get_active_cards() -> Array[Control]:
	return _active_nodes


func get_day1_stroke_points() -> PackedVector2Array:
	return _day1_stroke_points


func get_boundary_lock_button() -> Button:
	return _boundary_close_btn


func get_restart_button() -> Button:
	return _restart_btn


func is_keepsake_visible() -> bool:
	return _keepsake_panel != null and _keepsake_panel.visible


func prepare_shutdown() -> void:
	_advance_token += 1
	_active = false
	_clear_cards()
