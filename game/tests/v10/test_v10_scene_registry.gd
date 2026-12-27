extends SceneTree

## Headless verification suite for V10SceneExtensionRegistry:
##   - 10 canonical scenes (scene_00..scene_05 + scene_06..scene_09)
##   - 37 transparent RGBA props (21 existing + 16 v10 under res://assets/props/v10/)
##   - 18 handcrafted Blender 3D GLB keepsakes (res://assets/models/v10/*.glb)
##   - SceneAtmospherePresets bounds, ambient loops, free-roam JSON paths, safe-zone hotspots
##   - Display titles (<= 8 chars), workbench camera distance/tilt, alias resolution
##   - 0 errors, 0 ObjectDB leaks, 0 resources still in use at exit

const Registry := preload("res://scripts/v10/v10_scene_extension_registry.gd")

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
	_test_inventory_counts()
	_test_all_10_scene_presets_and_contracts()
	_test_scene_aliases_and_pulses()
	_test_all_37_rgba_props_and_aliases()
	_test_all_18_glb_keepsakes_and_aliases()
	_test_unified_validator()
	print("V10_SCENE_REGISTRY_TEST passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_inventory_counts() -> void:
	var counts: Dictionary[String, int] = Registry.get_inventory_counts()
	_assert(int(counts.get("scenes", 0)) == 10, "exact 10 canonical scenes registered")
	_assert(int(counts.get("v10_new_scenes", 0)) == 4, "exact 4 new v10 scenes registered")
	_assert(int(counts.get("props_existing", 0)) == 21, "exact 21 existing props registered")
	_assert(int(counts.get("props_v10", 0)) == 16, "exact 16 new v10 props registered")
	_assert(int(counts.get("props_total", 0)) == 37, "exact 37 total RGBA props registered")
	_assert(int(counts.get("keepsakes_3d", 0)) == 18, "exact 18 canonical 3D GLB keepsakes registered")

	_assert(Registry.list_all_scene_ids().size() == 10, "list_all_scene_ids size == 10")
	_assert(Registry.list_v10_new_scene_ids().size() == 4, "list_v10_new_scene_ids size == 4")
	_assert(Registry.list_existing_prop_ids().size() == 21, "list_existing_prop_ids size == 21")
	_assert(Registry.list_v10_prop_ids().size() == 16, "list_v10_prop_ids size == 16")
	_assert(Registry.list_all_prop_ids().size() == 37, "list_all_prop_ids size == 37")
	_assert(Registry.list_canonical_glb_ids().size() == 18, "list_canonical_glb_ids size == 18")


func _test_all_10_scene_presets_and_contracts() -> void:
	var all_scenes: Array[StringName] = Registry.list_all_scene_ids()
	var all_presets: Dictionary[StringName, Dictionary] = Registry.get_all_scene_presets()
	_assert(all_presets.size() == 10, "get_all_scene_presets returns 10 entries")

	var required_new_scenes: Array[StringName] = [
		&"scene_06_rainy_balcony_pothos",
		&"scene_07_alley_parcel_bench",
		&"scene_08_midnight_kitchen_corner",
		&"scene_09_keepsake_desk_workbench",
	]
	for new_sid: StringName in required_new_scenes:
		_assert(all_scenes.has(new_sid), "new v10 scene present: %s" % String(new_sid))
		_assert(Registry.is_v10_scene(new_sid), "is_v10_scene true for %s" % String(new_sid))

	for sid: StringName in all_scenes:
		var preset: Dictionary[String, Variant] = Registry.get_scene_preset(sid)
		_assert(not preset.is_empty(), "preset non-empty for %s" % String(sid))
		_assert(preset.get("stage_id", &"") == sid, "preset stage_id matches %s" % String(sid))
		_assert(SceneAtmospherePresets.validate_preset_bounds(preset),
			"SceneAtmospherePresets.validate_preset_bounds passes for %s" % String(sid))

		var scene_errs: Array[String] = Registry.validate_scene_preset(sid)
		_assert(scene_errs.is_empty(), "validate_scene_preset clean for %s (%s)" % [String(sid), str(scene_errs)])

		var amb_path: String = Registry.get_ambient_loop_path(sid)
		_assert(FileAccess.file_exists(amb_path), "ambient loop file exists for %s: %s" % [String(sid), amb_path])

		var roam_path: String = Registry.get_free_roam_json_path(sid)
		_assert(FileAccess.file_exists(roam_path), "free_roam JSON exists for %s: %s" % [String(sid), roam_path])
		var raw_json: String = FileAccess.get_file_as_string(roam_path)
		var parser := JSON.new()
		var parse_rc: int = parser.parse(raw_json)
		_assert(parse_rc == OK and parser.data is Dictionary, "free_roam JSON parses cleanly for %s" % String(sid))
		if parse_rc == OK and parser.data is Dictionary:
			var parsed_dict: Dictionary = parser.data
			_assert(str(parsed_dict.get("scene_id", "")) == String(sid),
				"free_roam JSON scene_id matches %s" % String(sid))

		var hotspots: Array[Dictionary] = Registry.get_scene_hotspot_defaults(sid)
		_assert(hotspots.size() >= 4, "scene %s has >= 4 safe-zone hotspot defaults (got %d)" % [String(sid), hotspots.size()])
		for hs: Dictionary in hotspots:
			var anchor_var: Variant = hs.get("anchor", Vector2(-1.0, -1.0))
			_assert(anchor_var is Vector2, "hotspot anchor is Vector2 in %s" % String(sid))
			if anchor_var is Vector2:
				var anchor: Vector2 = anchor_var
				_assert(anchor.x >= Registry.HOTSPOT_SAFE_X_MIN \
						and anchor.x <= Registry.HOTSPOT_SAFE_X_MAX \
						and anchor.y >= Registry.HOTSPOT_SAFE_Y_MIN \
						and anchor.y <= Registry.HOTSPOT_SAFE_Y_MAX,
					"hotspot %s in %s inside safe zone (%s)" % [str(hs.get("hotspot_id", "")), String(sid), str(anchor)])
			var rect_var: Variant = hs.get("rect_norm", Rect2())
			if rect_var is Rect2:
				var rect_norm: Rect2 = rect_var
				_assert(rect_norm.end.y <= PropAnchorLayout.SUBTITLE_SAFE_Y_MAX + PropAnchorLayout.SAFE_EPSILON,
					"hotspot %s clears subtitle lane in %s" % [str(hs.get("hotspot_id", "")), String(sid)])

		var mood: NarrativeTypes.LightingMood = Registry.get_lighting_mood(sid)
		_assert(int(mood) >= 0 and int(mood) <= 4, "valid LightingMood enum for %s" % String(sid))

	# Verify exact lighting mood expectations for scene_06..scene_09.
	_assert(Registry.get_lighting_mood(&"scene_06") == NarrativeTypes.LightingMood.RAIN_NIGHT,
		"scene_06 default mood is RAIN_NIGHT")
	_assert(Registry.get_lighting_mood(&"scene_07") == NarrativeTypes.LightingMood.CONVENIENCE_NEON,
		"scene_07 default mood is CONVENIENCE_NEON")
	_assert(Registry.get_lighting_mood(&"scene_08") == NarrativeTypes.LightingMood.WARM_LAMP,
		"scene_08 default mood is WARM_LAMP")
	_assert(Registry.get_lighting_mood(&"scene_09") == NarrativeTypes.LightingMood.MORNING_SUN,
		"scene_09 default mood is MORNING_SUN")


func _test_scene_aliases_and_pulses() -> void:
	_assert(Registry.canonical_scene_id(&"scene_06") == &"scene_06_rainy_balcony_pothos",
		"scene_06 alias resolves")
	_assert(Registry.canonical_scene_id(&"balcony_pothos") == &"scene_06_rainy_balcony_pothos",
		"balcony_pothos alias resolves")
	_assert(Registry.canonical_scene_id(&"parcel_bench") == &"scene_07_alley_parcel_bench",
		"parcel_bench alias resolves")
	_assert(Registry.canonical_scene_id(&"midnight_kitchen") == &"scene_08_midnight_kitchen_corner",
		"midnight_kitchen alias resolves")
	_assert(Registry.canonical_scene_id(&"workbench") == &"scene_09_keepsake_desk_workbench",
		"workbench alias resolves")
	_assert(Registry.canonical_scene_id(&"act1") == &"scene_02_apt_night_desk",
		"v9 act1 alias preserved")
	_assert(Registry.is_known_scene(&"scene_09"), "is_known_scene true for scene_09")
	_assert(not Registry.is_known_scene(&"nonexistent_room"), "is_known_scene false for unknown")

	for sid: StringName in Registry.list_all_scene_ids():
		var frozen: Dictionary[String, float] = Registry.sample_atmosphere_pulse(sid, 4.25, true)
		_assert(is_equal_approx(float(frozen.get("lamp_alpha_mult", 0.0)), 1.0),
			"reduced_motion lamp_alpha_mult == 1.0 for %s" % String(sid))
		_assert(is_equal_approx(float(frozen.get("secondary_offset_x", 99.0)), 0.0),
			"reduced_motion secondary_offset_x == 0.0 for %s" % String(sid))
		var live: Dictionary[String, float] = Registry.sample_atmosphere_pulse(sid, 3.1, false)
		_assert(float(live.get("lamp_alpha_mult", 0.0)) >= 0.85 and float(live.get("lamp_alpha_mult", 0.0)) <= 1.15,
			"live pulse bounded for %s" % String(sid))


func _test_all_37_rgba_props_and_aliases() -> void:
	var all_entries: Array[Dictionary] = Registry.get_all_prop_entries()
	_assert(all_entries.size() == 37, "get_all_prop_entries returns 37 entries")

	var existing_count: int = 0
	var v10_count: int = 0
	var seen_ids: Dictionary[StringName, bool] = {}

	for entry: Dictionary in all_entries:
		var pid_var: Variant = entry.get("prop_id", &"")
		var pid: StringName = pid_var if pid_var is StringName else StringName(str(pid_var))
		_assert(pid != &"" and not seen_ids.has(pid), "unique non-empty prop_id: %s" % String(pid))
		seen_ids[pid] = true

		var tier_var: Variant = entry.get("source_tier", &"")
		var tier: StringName = tier_var if tier_var is StringName else StringName(str(tier_var))
		var png_path: String = str(entry.get("png_path", ""))
		if tier == &"v9_existing":
			existing_count += 1
			_assert(png_path.begins_with("res://assets/props/") and not png_path.begins_with("res://assets/props/v10/"),
				"existing prop path under res://assets/props/: %s" % png_path)
		elif tier == &"v10_new":
			v10_count += 1
			_assert(png_path.begins_with("res://assets/props/v10/"),
				"v10 prop path under res://assets/props/v10/: %s" % png_path)

		var title: String = str(entry.get("display_title", ""))
		_assert(title.length() >= 1 and title.length() <= Registry.MAX_DISPLAY_TITLE_CHARS,
			"prop %s display_title '%s' <= 8 chars" % [String(pid), title])

		_assert(FileAccess.file_exists(png_path), "prop PNG exists on disk: %s" % png_path)
		_assert(_verify_rgba_png_silhouette(png_path), "prop PNG has true transparent RGBA silhouette: %s" % png_path)

		var glb_path: String = Registry.get_glb_path_for_prop(pid)
		_assert(glb_path.begins_with("res://assets/models/v10/") and glb_path.ends_with(".glb"),
			"get_glb_path_for_prop returns models/v10/*.glb for %s (got '%s')" % [String(pid), glb_path])
		_assert(_verify_glb_magic_header(glb_path), "prop GLB exists with valid glTF magic: %s" % glb_path)

		var cam: Dictionary[String, float] = Registry.get_workbench_camera_for_prop(pid)
		var dist: float = float(cam.get("distance", 0.0))
		var tilt: float = float(cam.get("tilt_deg", 0.0))
		_assert(dist >= Registry.WORKBENCH_MIN_DISTANCE and dist <= Registry.WORKBENCH_MAX_DISTANCE,
			"prop %s camera distance %.2f in cozy range" % [String(pid), dist])
		_assert(tilt >= Registry.WORKBENCH_MIN_TILT_DEG and tilt <= Registry.WORKBENCH_MAX_TILT_DEG,
			"prop %s camera tilt %.1f in cozy range" % [String(pid), tilt])

	_assert(existing_count == 21, "verified 21 existing props (got %d)" % existing_count)
	_assert(v10_count == 16, "verified 16 v10 props (got %d)" % v10_count)

	# Verify canonical v9 16 prop IDs & v10 explore prop aliases resolve cleanly.
	var alias_probes: Dictionary[StringName, String] = {
		&"prop_noodle_bowl": "res://assets/models/v10/noodle_bowl_3d.glb",
		&"prop_hot_cup": "res://assets/models/v10/ceramic_mug_3d.glb",
		&"prop_warm_bag": "res://assets/models/v10/porridge_bag_3d.glb",
		&"prop_veg_bag": "res://assets/models/v10/veggie_tote_3d.glb",
		&"prop_fold_seal": "res://assets/models/v10/heart_wax_seal_3d.glb",
		&"v10_prop_bamboo_clothes_pole": "res://assets/models/v10/bamboo_clothes_pole_3d.glb",
		&"v10_prop_plastic_watering_can": "res://assets/models/v10/watering_can_3d.glb",
		&"prop_v10_electric_kettle": "res://assets/models/v10/electric_kettle_3d.glb",
		&"prop_v10_frozen_wonton": "res://assets/models/v10/wonton_box_3d.glb",
		&"prop_pothos_leaf": "res://assets/models/v10/pothos_plant_3d.glb",
	}
	for alias_id: StringName in alias_probes.keys():
		var expected_glb: String = alias_probes[alias_id]
		var got_glb: String = Registry.get_glb_path_for_prop(alias_id)
		_assert(got_glb == expected_glb, "alias %s -> %s (got %s)" % [String(alias_id), expected_glb, got_glb])
		var got_png: String = Registry.get_png_path_for_prop(alias_id)
		_assert(FileAccess.file_exists(got_png), "alias %s resolves existing PNG (%s)" % [String(alias_id), got_png])


func _test_all_18_glb_keepsakes_and_aliases() -> void:
	var keepsakes: Array[Dictionary] = Registry.get_all_keepsake_entries()
	_assert(keepsakes.size() == 18, "get_all_keepsake_entries returns 18 entries")

	var seen_glbs: Dictionary[String, bool] = {}
	for entry: Dictionary in keepsakes:
		var kid_var: Variant = entry.get("keepsake_id", &"")
		var kid: StringName = kid_var if kid_var is StringName else StringName(str(kid_var))
		var glb_path: String = str(entry.get("glb_path", ""))
		var png_path: String = str(entry.get("png_path", ""))
		var title: String = str(entry.get("display_title", ""))

		_assert(not seen_glbs.has(glb_path), "unique GLB path for keepsake %s" % String(kid))
		seen_glbs[glb_path] = true
		_assert(_verify_glb_magic_header(glb_path), "keepsake %s GLB exists with valid glTF magic: %s" % [String(kid), glb_path])
		_assert(FileAccess.file_exists(png_path), "keepsake %s PNG icon exists: %s" % [String(kid), png_path])
		_assert(title.length() >= 1 and title.length() <= Registry.MAX_DISPLAY_TITLE_CHARS,
			"keepsake %s display_title '%s' <= 8 chars" % [String(kid), title])

		# Unified lookup via get_glb_path_for_prop must also work for keepsake IDs.
		_assert(Registry.get_glb_path_for_prop(kid) == glb_path,
			"get_glb_path_for_prop accepts keepsake ID %s" % String(kid))
		var cam: Dictionary[String, float] = Registry.get_workbench_camera_for_keepsake(kid)
		_assert(float(cam.get("distance", 0.0)) >= Registry.WORKBENCH_MIN_DISTANCE,
			"keepsake %s camera distance valid" % String(kid))
		_assert(float(cam.get("tilt_deg", 0.0)) >= Registry.WORKBENCH_MIN_TILT_DEG,
			"keepsake %s camera tilt valid" % String(kid))

	# Verify Act I..IV keepsake IDs, explore glb_model_id tokens, and Chinese keepsake names.
	_assert(Registry.get_glb_path_for_prop(&"keepsake_act4") == "res://assets/models/v10/heart_wax_seal_3d.glb",
		"keepsake_act4 -> heart_wax_seal_3d.glb")
	_assert(Registry.get_glb_path_for_prop(&"glb_keepsake_wooden_tray") == "res://assets/models/v10/keepsake_wooden_tray_3d.glb",
		"glb_keepsake_wooden_tray -> keepsake_wooden_tray_3d.glb")
	_assert(Registry.get_glb_path_for_prop(&"晚霞照片") == "res://assets/models/v10/wooden_photo_frame_3d.glb",
		"Chinese keepsake '晚霞照片' -> wooden_photo_frame_3d.glb")
	_assert(Registry.get_glb_path_for_prop(&"折纸印章") == "res://assets/models/v10/heart_wax_seal_3d.glb",
		"Chinese keepsake '折纸印章' -> heart_wax_seal_3d.glb")
	_assert(Registry.get_keepsake_ids_for_scene(&"scene_09").size() >= 2,
		"scene_09 maps to >= 2 keepsakes")


func _test_unified_validator() -> void:
	var errors: Array[String] = Registry.validate_all_registries()
	_assert(errors.is_empty(), "V10SceneExtensionRegistry.validate_all_registries() == 0 errors (got %s)" % str(errors))


func _verify_rgba_png_silhouette(res_path: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var img := Image.new()
	if img.load(abs_path) != OK or img.is_empty():
		return false
	if img.get_width() < 64 or img.get_height() < 64:
		return false
	var has_transparent: bool = false
	var has_opaque: bool = false
	var step_x: int = maxi(1, int(floorf(float(img.get_width()) / 24.0)))
	var step_y: int = maxi(1, int(floorf(float(img.get_height()) / 24.0)))
	for y: int in range(0, img.get_height(), step_y):
		for x: int in range(0, img.get_width(), step_x):
			var a: float = img.get_pixel(x, y).a
			if a < 0.05:
				has_transparent = true
			elif a > 0.85:
				has_opaque = true
			if has_transparent and has_opaque:
				return true
	return has_transparent and has_opaque


func _verify_glb_magic_header(res_path: String) -> bool:
	if not FileAccess.file_exists(res_path):
		return false
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return false
	var length: int = int(f.get_length())
	if length < 20:
		f.close()
		return false
	var magic: PackedByteArray = f.get_buffer(4)
	f.close()
	# Binary glTF 2.0 magic header: 0x67 0x6C 0x54 0x46 ("glTF")
	return magic.size() == 4 and magic[0] == 0x67 and magic[1] == 0x6C and magic[2] == 0x54 and magic[3] == 0x46
