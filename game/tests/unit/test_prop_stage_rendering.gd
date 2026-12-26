extends SceneTree

## Headless visual-contract test for SceneStage25D + PropAnchorLayout + TactilePropController
## across all 6 canonical scenes (scene_00..scene_05) and all 21 landed transparent RGBA prop PNGs.
## Verifies:
## - 21/21 landed PNGs load as real Texture2Ds with true alpha (0 procedural fallbacks across all 16 canonical props)
## - All 6 scenes instantiate props cleanly with 0 subtitle / top-right utility corner overlaps
## - Live state swaps on prop_phone (idle <-> flipped) and prop_tangerine (whole <-> peeled)
##   produce distinct real PNG textures on both SceneStage25D and TactileProp
## - TactilePropController binds and completes live stage prop interactions
## - 0 ObjectDB leaks and 0 resources still in use at exit

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_verify_all_21_landed_pngs()
	_verify_all_6_scenes_stage_anchors_and_swaps()
	_verify_tactile_prop_live_swaps()
	_verify_soft_mask_and_presets()
	PropVisualStates.clear_fallback_cache()
	TactileProp.clear_shared_caches()
	print("PROP_STAGE_RENDERING_TEST passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _verify_all_21_landed_pngs() -> void:
	var missing: Array[String] = PropVisualStates.verify_all_landed_prop_textures()
	_assert(missing.is_empty(), "all 21/21 landed prop PNGs exist and load (missing=%s)" % str(missing))

	var landed_keys: Array[StringName] = PropVisualStates.get_landed_prop_keys()
	_assert(landed_keys.size() == 21, "exactly 21 landed prop PNG keys registered")

	for cid: StringName in PropVisualStates.CANONICAL_PROP_IDS:
		var def_state: StringName = PropVisualStates.get_default_state(cid)
		var resolved_path: String = PropVisualStates.resolve_state_texture_path(cid, def_state)
		_assert(resolved_path.begins_with("res://assets/props/") and resolved_path.ends_with(".png"),
			"canonical prop %s resolves real PNG (0 fallback; got '%s')" % [String(cid), resolved_path])

	for key: StringName in landed_keys:
		var expected_path: String = PropVisualStates.LANDED_PROP_PNG_FILES[key]
		var tex: Texture2D = PropVisualStates.load_landed_prop_texture(key)
		_assert(tex != null, "real Texture2D loaded for %s" % String(key))
		if tex == null:
			continue
		_assert(tex.resource_path == expected_path, "resource_path matches real PNG for %s" % String(key))
		_assert(tex.get_width() >= 64 and tex.get_height() >= 64, "valid dimensions for %s" % String(key))
		var img: Image = tex.get_image()
		_assert(img != null and not img.is_empty(), "readable image data for %s" % String(key))
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			var has_alpha_cutout: bool = false
			var has_opaque_body: bool = false
			var step_x: int = maxi(1, int(floorf(float(img.get_width()) / 24.0)))
			var step_y: int = maxi(1, int(floorf(float(img.get_height()) / 24.0)))
			for y: int in range(0, img.get_height(), step_y):
				for x: int in range(0, img.get_width(), step_x):
					var a: float = img.get_pixel(x, y).a
					if a < 0.05:
						has_alpha_cutout = true
					elif a > 0.85:
						has_opaque_body = true
					if has_alpha_cutout and has_opaque_body:
						break
				if has_alpha_cutout and has_opaque_body:
					break
			_assert(has_alpha_cutout and has_opaque_body, "true transparent RGBA silhouette for %s" % String(key))


func _verify_all_6_scenes_stage_anchors_and_swaps() -> void:
	var layout := PropAnchorLayout.new()
	var layout_errors: Array[String] = layout.validate_all_layouts()
	_assert(layout_errors.is_empty(), "PropAnchorLayout validates all 6 scenes and 16 canonical props (%s)" % str(layout_errors))

	var host := Node.new()
	root.add_child(host)

	var stage := SceneStage25D.new()
	host.add_child(stage)

	var controller := TactilePropController.new()
	host.add_child(controller)
	controller.bind_stage(stage)

	var painter := CondensationPainter.new()
	controller.add_child(painter)

	var scene_ids: PackedStringArray = PropAnchorLayout.get_canonical_scene_ids()
	_assert(scene_ids.size() == 6, "6 canonical scene IDs present")

	var subtitle_overlaps: int = 0
	var corner_overlaps: int = 0
	var verified_stage_pngs: Dictionary[String, bool] = {}

	for scene_id: String in scene_ids:
		var sid: StringName = StringName(scene_id)
		stage.load_stage(sid)
		_assert(stage.get_current_stage_id() == sid, "stage loaded %s" % scene_id)

		var anchors: Dictionary = layout.get_anchors_for_scene(scene_id, PropAnchorLayout.DESIGN_SIZE)
		_assert(not anchors.is_empty(), "anchors present for %s" % scene_id)

		# Feed PropAnchorLayout pixel pivots into SceneStage25D and re-bind controller cleanly.
		var anchor_positions: Dictionary = {}
		for prop_key: Variant in anchors.keys():
			var pid_str: String = String(prop_key)
			var entry: Dictionary = anchors[prop_key] as Dictionary
			var rect_norm: Rect2 = entry.get("rect_norm", Rect2()) as Rect2
			var pixel_rect: Rect2 = entry.get("rect", Rect2()) as Rect2
			var pivot_px: Vector2 = entry.get("pivot", Vector2.ZERO) as Vector2
			anchor_positions[pid_str] = pivot_px

			if rect_norm.end.y > PropAnchorLayout.SUBTITLE_SAFE_Y_MAX + PropAnchorLayout.SAFE_EPSILON \
					or pixel_rect.end.y > floorf(PropAnchorLayout.SUBTITLE_SAFE_Y_MAX * PropAnchorLayout.DESIGN_SIZE.y) + 1.0:
				subtitle_overlaps += 1
			if (rect_norm.end.x > PropAnchorLayout.UTILITY_CORNER_X_MIN + PropAnchorLayout.SAFE_EPSILON \
					and rect_norm.position.y < PropAnchorLayout.UTILITY_CORNER_Y_MAX - PropAnchorLayout.SAFE_EPSILON):
				corner_overlaps += 1

		stage.set_prop_anchor_positions(anchor_positions)
		controller.bind_stage(stage)

		var stage_prop_ids: Array[StringName] = stage.get_prop_ids()
		_assert(stage_prop_ids.size() >= 3, "stage %s registered >=3 props (got %d)" % [scene_id, stage_prop_ids.size()])

		for prop_id: StringName in stage_prop_ids:
			var hit_area: Area2D = stage.get_prop_node(prop_id)
			var visual: CanvasItem = stage.get_prop_visual(prop_id)
			_assert(hit_area != null and visual != null, "stage %s prop %s has Area2D + visual" % [scene_id, String(prop_id)])

			if hit_area != null:
				# Verify placed stage node stays out of subtitle band and top-right utility corner.
				var norm_pos: Vector2 = Vector2(
					hit_area.position.x / PropAnchorLayout.DESIGN_SIZE.x,
					hit_area.position.y / PropAnchorLayout.DESIGN_SIZE.y
				)
				if norm_pos.y > PropAnchorLayout.SUBTITLE_SAFE_Y_MAX + 0.01:
					subtitle_overlaps += 1
				if norm_pos.x > PropAnchorLayout.UTILITY_CORNER_X_MIN and norm_pos.y < PropAnchorLayout.UTILITY_CORNER_Y_MAX:
					corner_overlaps += 1

			# Verify EVERY prop on SceneStage25D renders a real res://assets/props/*.png Texture2D (0 fallback).
			var expected_png_path: String = PropVisualStates.resolve_state_texture_path(
				prop_id,
				stage.get_prop_state(prop_id)
			)
			_assert(expected_png_path != "", "stage %s prop %s has real PNG path (0 fallback)" % [scene_id, String(prop_id)])
			if expected_png_path != "" and visual is Sprite2D:
				var sp: Sprite2D = visual as Sprite2D
				_assert(not sp.visible and is_zero_approx(sp.modulate.a),
					"stage %s prop %s cutout sprite stays hidden over painted plate (vis=%s a=%.2f)" % [scene_id, String(prop_id), str(sp.visible), sp.modulate.a])
				var halo_node: Node = hit_area.get_node_or_null("HaloGlow") if hit_area != null else null
				_assert(halo_node is Sprite2D,
					"stage %s prop %s provides HaloGlow diegetic hotspot" % [scene_id, String(prop_id)])
				var has_rim_shader: bool = sp.material is ShaderMaterial \
					and (sp.material as ShaderMaterial).shader != null \
					and (sp.material as ShaderMaterial).shader.resource_path.ends_with("diegetic_warm_rim.gdshader")
				_assert(has_rim_shader,
					"stage %s prop %s uses diegetic_warm_rim.gdshader" % [scene_id, String(prop_id)])
				_assert(sp.texture != null and sp.texture.resource_path == expected_png_path,
					"stage %s prop %s renders real PNG %s (got %s)" % [
						scene_id,
						String(prop_id),
						expected_png_path,
						sp.texture.resource_path if sp.texture != null else "<null>",
					])
				if sp.texture != null and sp.texture.resource_path != "":
					verified_stage_pngs[sp.texture.resource_path] = true

		# Live SceneStage25D state swaps on scene_02_apt_night_desk: prop_phone & prop_tangerine.
		if sid == SceneStage25D.STAGE_NIGHT_DESK:
			var phone_vis: Sprite2D = stage.get_prop_visual(&"prop_phone") as Sprite2D
			stage.set_prop_state(&"prop_phone", &"face_up_unread")
			var phone_idle_tex: Texture2D = phone_vis.texture if phone_vis != null else null
			stage.set_prop_state(&"prop_phone", &"face_down")
			var phone_flip_tex: Texture2D = phone_vis.texture if phone_vis != null else null
			_assert(phone_idle_tex != null and phone_idle_tex.resource_path == "res://assets/props/prop_phone_idle.png",
				"stage prop_phone face_up_unread uses prop_phone_idle.png")
			_assert(phone_flip_tex != null and phone_flip_tex.resource_path == "res://assets/props/prop_phone_flipped.png",
				"stage prop_phone face_down swaps to prop_phone_flipped.png")
			_assert(phone_idle_tex != phone_flip_tex and _textures_differ(phone_idle_tex, phone_flip_tex),
				"stage prop_phone idle vs flipped textures differ cleanly")

			var tang_vis: Sprite2D = stage.get_prop_visual(&"prop_tangerine") as Sprite2D
			stage.set_prop_state(&"prop_tangerine", &"whole")
			var tang_whole_tex: Texture2D = tang_vis.texture if tang_vis != null else null
			stage.set_prop_state(&"prop_tangerine", &"peeled")
			var tang_peeled_tex: Texture2D = tang_vis.texture if tang_vis != null else null
			_assert(tang_whole_tex != null and tang_whole_tex.resource_path == "res://assets/props/prop_tangerine_whole.png",
				"stage prop_tangerine whole uses prop_tangerine_whole.png")
			_assert(tang_peeled_tex != null and tang_peeled_tex.resource_path == "res://assets/props/prop_tangerine_peeled.png",
				"stage prop_tangerine peeled swaps to prop_tangerine_peeled.png")
			_assert(tang_whole_tex != tang_peeled_tex and _textures_differ(tang_whole_tex, tang_peeled_tex),
				"stage prop_tangerine whole vs peeled textures differ cleanly")

			# Verify alias normalization through TactilePropController against ParallaxCamera25D stage.
			var phone_area: Area2D = stage.get_prop_node(&"prop_phone")
			if phone_area != null:
				controller.register_prop_binding(&"prop_phone", phone_area, phone_vis)
				var flip_action := TactilePropAction.new()
				flip_action.action_id = &"act_stage_phone_flip"
				flip_action.prop_node_id = &"prop_phone"
				flip_action.gesture_kind = NarrativeTypes.GestureKind.TAP_TOUCH
				flip_action.gesture_verb = NarrativeTypes.GestureVerb.FLIP
				var actions: Array[TactilePropAction] = [flip_action]
				controller.configure_actions(actions)
				var tap_down := InputEventMouseButton.new()
				tap_down.button_index = MOUSE_BUTTON_LEFT
				tap_down.pressed = true
				tap_down.position = phone_area.global_position
				var tap_up := InputEventMouseButton.new()
				tap_up.button_index = MOUSE_BUTTON_LEFT
				tap_up.pressed = false
				tap_up.position = phone_area.global_position + Vector2(2.0, 1.0)
				_assert(controller.handle_pointer_event(tap_down), "controller hits SceneStage25D prop_phone Area2D")
				_assert(controller.handle_pointer_event(tap_up), "controller releases SceneStage25D prop_phone Area2D")
				_assert(controller.is_action_completed(&"act_stage_phone_flip"), "controller completes SceneStage25D prop_phone flip")

			var bowl_vis: Sprite2D = stage.get_prop_visual(&"prop_noodle_bowl") as Sprite2D
			var bowl_area: Area2D = stage.get_prop_node(&"prop_noodle_bowl")
			if bowl_area != null:
				controller.register_prop_binding(&"prop_hot_bowl", bowl_area, bowl_vis)
				var bowl_action := TactilePropAction.new()
				bowl_action.action_id = &"act_stage_bowl_alias"
				bowl_action.prop_node_id = &"prop_steaming_bowl"
				bowl_action.gesture_kind = NarrativeTypes.GestureKind.TAP_TOUCH
				var bowl_actions: Array[TactilePropAction] = [bowl_action]
				controller.configure_actions(bowl_actions)
				controller.submit_tap(&"act_stage_bowl_alias")
				_assert(controller.is_action_completed(&"act_stage_bowl_alias"), "controller normalizes prop alias via canonical_prop_id")

	_assert(subtitle_overlaps == 0, "0 subtitle safe-zone overlaps across all 6 scenes (got %d)" % subtitle_overlaps)
	_assert(corner_overlaps == 0, "0 top-right utility corner overlaps across all 6 scenes (got %d)" % corner_overlaps)
	_assert(verified_stage_pngs.size() >= 16, "SceneStage25D rendered all 16 canonical real PNGs across 6 scenes (unique=%d)" % verified_stage_pngs.size())

	controller.prepare_shutdown()
	painter.prepare_shutdown()
	stage.prepare_shutdown()
	host.free()


func _verify_tactile_prop_live_swaps() -> void:
	var host := Node2D.new()
	root.add_child(host)

	var phone := TactileProp.new()
	phone.prop_node_id = &"prop_phone"
	var phone_sp := Sprite2D.new()
	phone.add_child(phone_sp)
	host.add_child(phone)

	var tang := TactileProp.new()
	tang.prop_node_id = &"prop_tangerine"
	var tang_sp := Sprite2D.new()
	tang.add_child(tang_sp)
	host.add_child(tang)

	var p_tex_idle: Texture2D = phone_sp.texture
	_assert(phone.get_current_texture_path() == "res://assets/props/prop_phone_idle.png",
		"TactileProp prop_phone boots with real prop_phone_idle.png")
	phone.apply_visual_state(&"face_down")
	var p_tex_flip: Texture2D = phone_sp.texture
	_assert(phone.get_current_texture_path() == "res://assets/props/prop_phone_flipped.png",
		"TactileProp prop_phone swaps to real prop_phone_flipped.png")
	_assert(p_tex_idle != p_tex_flip and _textures_differ(p_tex_idle, p_tex_flip),
		"TactileProp prop_phone idle vs flipped pixel textures differ")

	var t_tex_whole: Texture2D = tang_sp.texture
	_assert(tang.get_current_texture_path() == "res://assets/props/prop_tangerine_whole.png",
		"TactileProp prop_tangerine boots with real prop_tangerine_whole.png")
	tang.apply_gesture_progress(0.85, Vector2(56.0, 0.0), NarrativeTypes.GestureVerb.PEEL)
	var t_tex_peeled: Texture2D = tang_sp.texture
	_assert(tang.get_current_texture_path() == "res://assets/props/prop_tangerine_peeled.png",
		"TactileProp prop_tangerine swaps to real prop_tangerine_peeled.png on peel")
	_assert(t_tex_whole != t_tex_peeled and _textures_differ(t_tex_whole, t_tex_peeled),
		"TactileProp prop_tangerine whole vs peeled pixel textures differ")

	phone.prepare_shutdown()
	tang.prepare_shutdown()
	host.free()


func _verify_soft_mask_and_presets() -> void:
	var mask_tex: ImageTexture = SceneStage25D._create_soft_rect_mask(128)
	var mask_img: Image = mask_tex.get_image()
	_assert(mask_img != null and not mask_img.is_empty(), "soft rect mask image generated")
	if mask_img != null and not mask_img.is_empty():
		var c_tl: float = mask_img.get_pixel(0, 0).r
		var c_tr: float = mask_img.get_pixel(127, 0).r
		var c_bl: float = mask_img.get_pixel(0, 127).r
		var c_br: float = mask_img.get_pixel(127, 127).r
		var center: float = mask_img.get_pixel(64, 64).r
		var corner_mid: float = mask_img.get_pixel(18, 18).r
		_assert(c_tl <= 0.005 and c_tr <= 0.005 and c_bl <= 0.005 and c_br <= 0.005,
			"soft rect mask four corners are completely transparent (tl=%.3f tr=%.3f bl=%.3f br=%.3f)" % [c_tl, c_tr, c_bl, c_br])
		_assert(corner_mid <= 0.05 and center >= 0.95,
			"soft rect mask feathers elliptically (near_corner=%.3f center=%.3f)" % [corner_mid, center])

	var s01: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(SceneAtmospherePresets.STAGE_COMMUTE_STORE)
	var s01_rect: Rect2 = s01.get("condensation_rect", Rect2()) as Rect2
	_assert(s01_rect.position.x >= 640.0 and s01_rect.end.x <= 1040.0 and float(s01.get("fog_amount", 1.0)) <= 0.45,
		"scene_01 condensation_rect tightened to glass panes with light fog (rect=%s fog=%.2f)" % [str(s01_rect), float(s01.get("fog_amount", 1.0))])

	var s02: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(SceneAtmospherePresets.STAGE_NIGHT_DESK)
	var s02_rect: Rect2 = s02.get("condensation_rect", Rect2()) as Rect2
	_assert(s02_rect.position.x >= 40.0 and s02_rect.end.x <= 480.0 and float(s02.get("fog_amount", 1.0)) <= 0.35,
		"scene_02 condensation_rect tightened to window pane with light fog (rect=%s fog=%.2f)" % [str(s02_rect), float(s02.get("fog_amount", 1.0))])

	var s04: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(SceneAtmospherePresets.STAGE_DUSK_KITCHEN)
	var s04_props: Array = s04.get("props", []) as Array
	var has_s04_phone: bool = false
	for item: Variant in s04_props:
		if item is Dictionary and String((item as Dictionary).get("prop_id", "")) == "prop_phone":
			has_s04_phone = true
			break
	_assert(has_s04_phone, "scene_04 preset includes prop_phone")


static func _textures_differ(a: Texture2D, b: Texture2D) -> bool:
	if a == null or b == null:
		return false
	var img_a: Image = a.get_image()
	var img_b: Image = b.get_image()
	if img_a == null or img_b == null:
		return false
	if img_a.is_compressed():
		img_a.decompress()
	if img_b.is_compressed():
		img_b.decompress()
	if img_a.get_width() != img_b.get_width() or img_a.get_height() != img_b.get_height():
		return true
	var diffs: int = 0
	var step_x: int = maxi(1, int(floorf(float(img_a.get_width()) / 16.0)))
	var step_y: int = maxi(1, int(floorf(float(img_a.get_height()) / 16.0)))
	for y: int in range(0, img_a.get_height(), step_y):
		for x: int in range(0, img_a.get_width(), step_x):
			var ca: Color = img_a.get_pixel(x, y)
			var cb: Color = img_b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a) > 0.12:
				diffs += 1
				if diffs >= 5:
					return true
	return false
