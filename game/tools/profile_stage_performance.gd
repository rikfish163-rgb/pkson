extends SceneTree

## Stage 4 GPU & Frame-Budget Profiler for 《给明天留一份》 (Godot 4.8).
## Follows .agents/skills/performance-optimization/SKILL.md:
##   - Separates actual CPU/GPU render work (RenderingServer.viewport_get_measured_render_time_cpu/gpu
##     + script update timing) from X11/Xvfb swapchain present wait (wall-clock frame time).
##   - Steps SceneStage25D + SceneAtmospherePresets + WindowWeatherRig + ParallaxCamera25D
##     across all 6 canonical scenes (scene_00..scene_05) with real PNG plates.
##   - Verifies texture/VRAM budgets (<= 80 MiB), draw-call budget (<= 80 desktop / <= 50 mobile),
##     CPU/GPU render budgets (<= 4.0 ms CPU, <= 8.0 ms GPU, <= 16.67 ms combined work),
##     shader/material counts, BackBufferCopy/steam/sunbeam caps, idle _process discipline,
##     and zero orphan/exit leaks.
##   - Writes JSON report to <repo>/build/v9_swarm/perf_profile_report.json.
##
## Run on real GPU:
##   godot --audio-driver Dummy \
##     --path game \
##     --script res://tools/profile_stage_performance.gd

static func _resolve_default_report_path() -> String:
	var game_dir: String = ProjectSettings.globalize_path("res://").simplify_path()
	if game_dir.ends_with("/"):
		game_dir = game_dir.left(game_dir.length() - 1)
	return game_dir.get_base_dir().path_join("build/v9_swarm/perf_profile_report.json")
const WARMUP_FRAMES: int = 15
const SAMPLE_FRAMES: int = 45

const BUDGET_TEXTURE_MIB: float = 80.0
const BUDGET_VRAM_MIB: float = 80.0
const BUDGET_RENDER_CPU_P95_MS: float = 4.0
const BUDGET_RENDER_GPU_P95_MS: float = 8.0
const BUDGET_WORK_P95_MS: float = 16.67
const BUDGET_DRAW_CALLS_DESKTOP: int = 80
const BUDGET_DRAW_CALLS_MOBILE: int = 50
const BUDGET_MAX_SHADERS: int = 6
const BUDGET_MAX_BACK_BUFFER_COPIES: int = 1
const BUDGET_MAX_STEAM_EMITTERS: int = 2
const BUDGET_MAX_SUNBEAMS: int = 1

const BYTES_PER_MIB: float = 1048576.0


func _initialize() -> void:
	_run_profile.call_deferred()


func _run_profile() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0

	var report_path: String = _parse_report_path()
	var vp_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var adapter_vendor: String = RenderingServer.get_video_adapter_vendor()
	var adapter_api: String = RenderingServer.get_video_adapter_api_version()
	var display_driver: String = DisplayServer.get_name()
	var lower_adapter: String = adapter_name.to_lower()
	var is_headless: bool = display_driver == "headless" or adapter_name.is_empty()
	var is_software_gpu: bool = lower_adapter.contains("llvmpipe") \
		or lower_adapter.contains("lavapipe") \
		or lower_adapter.contains("swiftshader")
	var is_hardware_gpu: bool = (not is_headless) and (not is_software_gpu)

	await process_frame

	var stage := SceneStage25D.new()
	stage.name = "ProfileStage25D"
	root.add_child(stage)

	var weather_rig := WindowWeatherRig.new()
	weather_rig.name = "ProfileWeatherRig"
	stage.add_child(weather_rig)
	weather_rig.bind_stage(stage)

	var cam: ParallaxCamera25D = stage.get_parallax_camera()
	var lighting: LightingDirector = stage.get_lighting_director()

	var scene_reports: Array[Dictionary] = []
	var failures: Array[String] = []
	var warnings: Array[String] = []

	var peak_texture_mib: float = 0.0
	var peak_vram_mib: float = 0.0
	var peak_buffer_mib: float = 0.0
	var peak_static_mib: float = 0.0
	var peak_draw_calls: int = 0
	var peak_render_cpu_p95_ms: float = 0.0
	var peak_render_gpu_p95_ms: float = 0.0
	var peak_work_p95_ms: float = 0.0
	var peak_wall_avg_ms: float = 0.0
	var peak_wall_p95_ms: float = 0.0
	var peak_shader_materials: int = 0
	var peak_unique_shaders: int = 0
	var total_broken_shaders: int = 0
	var peak_back_buffer_copies: int = 0
	var peak_visible_steam: int = 0
	var peak_visible_sunbeams: int = 0
	var real_plates_loaded: int = 0
	var preset_bounds_passed: int = 0

	for sid: StringName in SceneStage25D.CANONICAL_STAGE_IDS:
		stage.load_stage(sid, {})
		var preset: Dictionary[String, Variant] = SceneAtmospherePresets.get_preset(sid)
		var bounds_ok: bool = SceneAtmospherePresets.validate_preset_bounds(preset)
		if bounds_ok:
			preset_bounds_passed += 1
		else:
			failures.append("Preset bounds failed for %s" % String(sid))

		stage.apply_scene_preset(sid, -1, 0.0)
		weather_rig.configure_for_stage(sid)

		var mid_plate: Sprite2D = stage.get_node_or_null("ParallaxCamera25D/ArtRoot/MidPlate") as Sprite2D
		var plate_size: Vector2 = Vector2.ZERO
		var has_real_plate: bool = false
		if mid_plate != null and mid_plate.texture != null and mid_plate.visible:
			plate_size = mid_plate.texture.get_size()
			has_real_plate = plate_size.x >= 1280.0 and plate_size.y >= 720.0
		if has_real_plate:
			real_plates_loaded += 1
		else:
			failures.append("Missing real >=1280x720 plate for %s (got %s)" % [String(sid), str(plate_size)])

		# Trigger active per-scene atmospheric accents so worst-case work is exercised.
		if sid == SceneStage25D.STAGE_COMMUTE_STORE or sid == SceneStage25D.STAGE_NIGHT_DESK:
			weather_rig.trigger_headlight_pass(1.0)
		elif sid == SceneStage25D.STAGE_HALLWAY_AWNING:
			weather_rig.set_flashlight_target(Vector2(760.0, 390.0), false)

		# Warm-up frames (let Vulkan pipelines compile and settle).
		for w: int in range(WARMUP_FRAMES):
			var angle_w: float = (float(w) / float(WARMUP_FRAMES)) * TAU
			cam.set_pointer_normal(Vector2(cos(angle_w) * 0.75, sin(angle_w) * 0.65))
			await process_frame

		var pipeline_canvas_before: int = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))
		var wall_ms := PackedFloat64Array()
		var render_cpu_ms := PackedFloat64Array()
		var render_gpu_ms := PackedFloat64Array()
		var work_ms := PackedFloat64Array()
		var last_usec: int = Time.get_ticks_usec()

		for f: int in range(SAMPLE_FRAMES):
			var angle_f: float = (float(f) / float(SAMPLE_FRAMES)) * TAU
			var script_t0: int = Time.get_ticks_usec()
			cam.set_pointer_normal(Vector2(cos(angle_f), sin(angle_f) * 0.8))
			if sid == SceneStage25D.STAGE_HALLWAY_AWNING:
				weather_rig.set_flashlight_target(Vector2(640.0 + cos(angle_f) * 180.0, 390.0 + sin(angle_f) * 90.0), false)
			var script_dt_ms: float = float(Time.get_ticks_usec() - script_t0) / 1000.0

			await process_frame

			var now_usec: int = Time.get_ticks_usec()
			var w_ms: float = float(now_usec - last_usec) / 1000.0
			last_usec = now_usec
			var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			wall_ms.append(w_ms)
			render_cpu_ms.append(cpu_ms)
			render_gpu_ms.append(gpu_ms)
			work_ms.append(maxf(cpu_ms + script_dt_ms, gpu_ms))

		var pipeline_canvas_after: int = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))
		var steady_pipeline_stalls: int = maxi(0, pipeline_canvas_after - pipeline_canvas_before)

		var wall_stats: Dictionary[String, float] = _summarize_ms(wall_ms)
		var cpu_stats: Dictionary[String, float] = _summarize_ms(render_cpu_ms)
		var gpu_stats: Dictionary[String, float] = _summarize_ms(render_gpu_ms)
		var work_stats: Dictionary[String, float] = _summarize_ms(work_ms)
		var present_wait_est_ms: float = maxf(0.0, wall_stats["avg"] - (cpu_stats["avg"] + gpu_stats["avg"]))

		var tex_mib: float = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / BYTES_PER_MIB
		var vram_mib: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MIB
		var buf_mib: float = Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / BYTES_PER_MIB
		var static_mib: float = Performance.get_monitor(Performance.MEMORY_STATIC) / BYTES_PER_MIB
		var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var render_objects: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		var render_primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var orphan_nodes: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

		var tree_audit: Dictionary[String, int] = _audit_stage_nodes(stage)
		var shader_mats: int = tree_audit["shader_material_count"]
		var unique_shaders: int = tree_audit["unique_shader_count"]
		var broken_shaders: int = tree_audit["broken_shader_count"]
		var bbc_count: int = tree_audit["back_buffer_copy_count"]
		var steam_vis: int = tree_audit["visible_steam_count"]
		var beam_vis: int = tree_audit["visible_sunbeam_count"]

		peak_texture_mib = maxf(peak_texture_mib, tex_mib)
		peak_vram_mib = maxf(peak_vram_mib, vram_mib)
		peak_buffer_mib = maxf(peak_buffer_mib, buf_mib)
		peak_static_mib = maxf(peak_static_mib, static_mib)
		peak_draw_calls = maxi(peak_draw_calls, draw_calls)
		peak_render_cpu_p95_ms = maxf(peak_render_cpu_p95_ms, cpu_stats["p95"])
		peak_render_gpu_p95_ms = maxf(peak_render_gpu_p95_ms, gpu_stats["p95"])
		peak_work_p95_ms = maxf(peak_work_p95_ms, work_stats["p95"])
		peak_wall_avg_ms = maxf(peak_wall_avg_ms, wall_stats["avg"])
		peak_wall_p95_ms = maxf(peak_wall_p95_ms, wall_stats["p95"])
		peak_shader_materials = maxi(peak_shader_materials, shader_mats)
		peak_unique_shaders = maxi(peak_unique_shaders, unique_shaders)
		total_broken_shaders += broken_shaders
		peak_back_buffer_copies = maxi(peak_back_buffer_copies, bbc_count)
		peak_visible_steam = maxi(peak_visible_steam, steam_vis)
		peak_visible_sunbeams = maxi(peak_visible_sunbeams, beam_vis)

		if broken_shaders > 0:
			failures.append("Broken shaders (%d) in %s" % [broken_shaders, String(sid)])
		if bbc_count > BUDGET_MAX_BACK_BUFFER_COPIES:
			failures.append("BackBufferCopy count %d > %d in %s" % [bbc_count, BUDGET_MAX_BACK_BUFFER_COPIES, String(sid)])
		if steam_vis > BUDGET_MAX_STEAM_EMITTERS:
			failures.append("Visible steam emitters %d > %d in %s" % [steam_vis, BUDGET_MAX_STEAM_EMITTERS, String(sid)])
		if beam_vis > BUDGET_MAX_SUNBEAMS:
			failures.append("Visible sunbeams %d > %d in %s" % [beam_vis, BUDGET_MAX_SUNBEAMS, String(sid)])
		if steady_pipeline_stalls > 0:
			warnings.append("Steady-state canvas pipeline compilations (%d) in %s" % [steady_pipeline_stalls, String(sid)])

		scene_reports.append({
			"stage_id": String(sid),
			"preset_bounds_ok": bounds_ok,
			"real_plate_loaded": has_real_plate,
			"plate_size": [int(plate_size.x), int(plate_size.y)],
			"prop_count": stage.get_prop_ids().size(),
			"render_cpu_avg_ms": snappedf(cpu_stats["avg"], 0.001),
			"render_cpu_p95_ms": snappedf(cpu_stats["p95"], 0.001),
			"render_cpu_max_ms": snappedf(cpu_stats["max"], 0.001),
			"render_gpu_avg_ms": snappedf(gpu_stats["avg"], 0.001),
			"render_gpu_p95_ms": snappedf(gpu_stats["p95"], 0.001),
			"render_gpu_max_ms": snappedf(gpu_stats["max"], 0.001),
			"frame_work_p95_ms": snappedf(work_stats["p95"], 0.001),
			"wall_frame_avg_ms": snappedf(wall_stats["avg"], 0.001),
			"wall_frame_p95_ms": snappedf(wall_stats["p95"], 0.001),
			"present_wait_est_ms": snappedf(present_wait_est_ms, 0.001),
			"draw_calls": draw_calls,
			"render_objects": render_objects,
			"render_primitives": render_primitives,
			"texture_mem_mib": snappedf(tex_mib, 0.01),
			"video_mem_mib": snappedf(vram_mib, 0.01),
			"buffer_mem_mib": snappedf(buf_mib, 0.01),
			"static_mem_mib": snappedf(static_mib, 0.01),
			"steady_pipeline_compilations_canvas": steady_pipeline_stalls,
			"shader_material_count": shader_mats,
			"unique_shader_count": unique_shaders,
			"broken_shader_count": broken_shaders,
			"back_buffer_copy_count": bbc_count,
			"visible_steam_count": steam_vis,
			"visible_sunbeam_count": beam_vis,
			"orphan_nodes": orphan_nodes,
		})

	# Idle _process discipline check (active vs reduced_motion vs prepare_shutdown).
	var active_proc: Dictionary[String, bool] = {
		"scene_stage_25d": stage.is_processing(),
		"parallax_camera_25d": cam.is_processing(),
		"lighting_director": lighting.is_processing(),
		"window_weather_rig": weather_rig.is_processing(),
	}

	stage.set_reduced_motion(true)
	weather_rig.set_reduced_motion(true)
	for _r: int in range(5):
		await process_frame

	var reduced_proc: Dictionary[String, bool] = {
		"scene_stage_25d": stage.is_processing(),
		"parallax_camera_25d": cam.is_processing(),
		"lighting_director": lighting.is_processing(),
		"window_weather_rig": weather_rig.is_processing(),
	}

	var weather_idle_gated: bool = not weather_rig.is_processing()
	var lighting_zero_process: bool = not lighting.is_processing()
	if not weather_idle_gated:
		failures.append("WindowWeatherRig failed to disable _process under reduced_motion")
	if not lighting_zero_process:
		failures.append("LightingDirector unexpectedly runs _process every frame")

	# Clean teardown & orphan-node verification.
	weather_rig.prepare_shutdown()
	stage.prepare_shutdown()
	var shutdown_weather_gated: bool = not weather_rig.is_processing()
	if not shutdown_weather_gated:
		failures.append("WindowWeatherRig remained processing after prepare_shutdown()")

	stage.remove_child(weather_rig)
	weather_rig.queue_free()
	root.remove_child(stage)
	stage.queue_free()

	for _q: int in range(4):
		await process_frame

	var orphan_nodes_after_teardown: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_nodes_after_teardown > 0:
		failures.append("Orphan nodes remaining after teardown: %d" % orphan_nodes_after_teardown)

	# Hard budget assertions (work timelines + memory + draw calls + shaders).
	if peak_texture_mib > BUDGET_TEXTURE_MIB:
		failures.append("Peak texture memory %.2f MiB exceeds %.2f MiB budget" % [peak_texture_mib, BUDGET_TEXTURE_MIB])
	if peak_vram_mib > BUDGET_VRAM_MIB:
		failures.append("Peak VRAM %.2f MiB exceeds %.2f MiB budget" % [peak_vram_mib, BUDGET_VRAM_MIB])
	if peak_draw_calls > BUDGET_DRAW_CALLS_DESKTOP:
		failures.append("Peak draw calls %d exceeds desktop cap %d" % [peak_draw_calls, BUDGET_DRAW_CALLS_DESKTOP])
	elif peak_draw_calls > BUDGET_DRAW_CALLS_MOBILE:
		warnings.append("Peak draw calls %d exceeds Android mobile target %d" % [peak_draw_calls, BUDGET_DRAW_CALLS_MOBILE])
	if peak_render_cpu_p95_ms > BUDGET_RENDER_CPU_P95_MS:
		failures.append("Peak render CPU p95 %.3f ms exceeds %.2f ms budget" % [peak_render_cpu_p95_ms, BUDGET_RENDER_CPU_P95_MS])
	if peak_render_gpu_p95_ms > BUDGET_RENDER_GPU_P95_MS:
		failures.append("Peak render GPU p95 %.3f ms exceeds %.2f ms budget" % [peak_render_gpu_p95_ms, BUDGET_RENDER_GPU_P95_MS])
	if peak_work_p95_ms > BUDGET_WORK_P95_MS:
		failures.append("Peak frame work p95 %.3f ms exceeds %.2f ms (60 FPS) budget" % [peak_work_p95_ms, BUDGET_WORK_P95_MS])
	if peak_unique_shaders > BUDGET_MAX_SHADERS:
		failures.append("Unique shader count %d exceeds %d cap" % [peak_unique_shaders, BUDGET_MAX_SHADERS])

	var verdict: String = "PASS" if failures.is_empty() else "FAIL"
	var vp_size: Vector2i = root.size

	var report: Dictionary[String, Variant] = {
		"schema": "pkson.reboot_v9.stage_perf_profile.v1",
		"timestamp_utc": Time.get_datetime_string_from_system(true, true),
		"verdict": verdict,
		"hardware": {
			"video_adapter_name": adapter_name,
			"video_adapter_vendor": adapter_vendor,
			"video_adapter_api_version": adapter_api,
			"display_driver": display_driver,
			"viewport_size": [vp_size.x, vp_size.y],
			"is_hardware_gpu": is_hardware_gpu,
			"is_software_gpu": is_software_gpu,
			"os_name": OS.get_name(),
			"engine_version": Engine.get_version_info().get("string", ""),
		},
		"budgets": {
			"texture_mem_mib_max": BUDGET_TEXTURE_MIB,
			"video_mem_mib_max": BUDGET_VRAM_MIB,
			"render_cpu_p95_ms_max": BUDGET_RENDER_CPU_P95_MS,
			"render_gpu_p95_ms_max": BUDGET_RENDER_GPU_P95_MS,
			"frame_work_p95_ms_max": BUDGET_WORK_P95_MS,
			"draw_calls_desktop_max": BUDGET_DRAW_CALLS_DESKTOP,
			"draw_calls_mobile_max": BUDGET_DRAW_CALLS_MOBILE,
			"unique_shaders_max": BUDGET_MAX_SHADERS,
			"back_buffer_copy_max": BUDGET_MAX_BACK_BUFFER_COPIES,
			"visible_steam_max": BUDGET_MAX_STEAM_EMITTERS,
			"visible_sunbeams_max": BUDGET_MAX_SUNBEAMS,
		},
		"summary": {
			"scenes_profiled": scene_reports.size(),
			"real_plates_loaded": real_plates_loaded,
			"preset_bounds_passed": preset_bounds_passed,
			"warmup_frames_per_scene": WARMUP_FRAMES,
			"sample_frames_per_scene": SAMPLE_FRAMES,
			"peak_render_cpu_p95_ms": snappedf(peak_render_cpu_p95_ms, 0.001),
			"peak_render_gpu_p95_ms": snappedf(peak_render_gpu_p95_ms, 0.001),
			"peak_frame_work_p95_ms": snappedf(peak_work_p95_ms, 0.001),
			"peak_wall_frame_avg_ms": snappedf(peak_wall_avg_ms, 0.001),
			"peak_wall_frame_p95_ms": snappedf(peak_wall_p95_ms, 0.001),
			"peak_texture_mem_mib": snappedf(peak_texture_mib, 0.01),
			"peak_video_mem_mib": snappedf(peak_vram_mib, 0.01),
			"peak_buffer_mem_mib": snappedf(peak_buffer_mib, 0.01),
			"peak_static_mem_mib": snappedf(peak_static_mib, 0.01),
			"peak_draw_calls": peak_draw_calls,
			"passes_mobile_draw_call_target": peak_draw_calls <= BUDGET_DRAW_CALLS_MOBILE,
			"peak_shader_materials": peak_shader_materials,
			"peak_unique_shaders": peak_unique_shaders,
			"total_broken_shaders": total_broken_shaders,
			"peak_back_buffer_copies": peak_back_buffer_copies,
			"peak_visible_steam": peak_visible_steam,
			"peak_visible_sunbeams": peak_visible_sunbeams,
			"orphan_nodes_after_teardown": orphan_nodes_after_teardown,
		},
		"idle_process_discipline": {
			"active_motion": active_proc,
			"reduced_motion": reduced_proc,
			"weather_rig_idle_gated_in_reduced_motion": weather_idle_gated,
			"weather_rig_gated_after_shutdown": shutdown_weather_gated,
			"lighting_director_zero_process": lighting_zero_process,
		},
		"scenes": scene_reports,
		"warnings": warnings,
		"failures": failures,
	}

	var write_err: Error = _write_json_report(report_path, report)
	if write_err != OK:
		printerr("ERROR: Failed to write perf profile report to ", report_path, " err=", write_err)
		quit(2)
		return

	print(
		"STAGE_PERF_PROFILE verdict=%s gpu=\"%s\" hardware_gpu=%s scenes=%d/6 plates=%d/6 "
		% [verdict, adapter_name, str(is_hardware_gpu), scene_reports.size(), real_plates_loaded]
		+ "cpu_p95=%.3fms gpu_p95=%.3fms work_p95=%.3fms wall_avg=%.3fms "
		% [peak_render_cpu_p95_ms, peak_render_gpu_p95_ms, peak_work_p95_ms, peak_wall_avg_ms]
		+ "tex=%.2fMiB vram=%.2fMiB draws=%d shaders=%d mats=%d orphans=%d report=%s"
		% [peak_texture_mib, peak_vram_mib, peak_draw_calls, peak_unique_shaders, peak_shader_materials, orphan_nodes_after_teardown, report_path]
	)
	if not failures.is_empty():
		for msg: String in failures:
			printerr("FAIL: ", msg)
	quit(0 if failures.is_empty() else 1)


static func _summarize_ms(samples: PackedFloat64Array) -> Dictionary[String, float]:
	if samples.is_empty():
		return {"avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var sorted: PackedFloat64Array = samples.duplicate()
	sorted.sort()
	var total: float = 0.0
	for v: float in sorted:
		total += v
	var count: int = sorted.size()
	return {
		"avg": total / float(count),
		"p50": sorted[int(count * 0.5)],
		"p95": sorted[ceili(float(count) * 0.95) - 1],
		"p99": sorted[ceili(float(count) * 0.99) - 1],
		"max": sorted[count - 1],
	}


func _audit_stage_nodes(root_node: Node) -> Dictionary[String, int]:
	var unique_shader_paths: Dictionary[String, bool] = {}
	var stats: Dictionary[String, int] = {
		"shader_material_count": 0,
		"unique_shader_count": 0,
		"broken_shader_count": 0,
		"back_buffer_copy_count": 0,
		"visible_steam_count": 0,
		"visible_sunbeam_count": 0,
	}
	_walk_audit(root_node, stats, unique_shader_paths)
	stats["unique_shader_count"] = unique_shader_paths.size()
	return stats


func _walk_audit(
	node: Node,
	stats: Dictionary[String, int],
	unique_shader_paths: Dictionary[String, bool]
) -> void:
	if node is BackBufferCopy:
		var bbc: BackBufferCopy = node
		if bbc.visible:
			stats["back_buffer_copy_count"] += 1

	if node is CanvasItem:
		var ci: CanvasItem = node
		if ci.material is ShaderMaterial:
			stats["shader_material_count"] += 1
			var sm: ShaderMaterial = ci.material as ShaderMaterial
			if sm.shader == null:
				stats["broken_shader_count"] += 1
			else:
				var spath: String = sm.shader.resource_path
				if spath.is_empty():
					spath = "inline_%d" % sm.shader.get_instance_id()
				unique_shader_paths[spath] = true

		if ci.visible:
			if String(node.name).begins_with("SteamEmitter"):
				stats["visible_steam_count"] += 1
			elif String(node.name) == "Sunbeam":
				stats["visible_sunbeam_count"] += 1

	for child: Node in node.get_children():
		_walk_audit(child, stats, unique_shader_paths)


func _parse_report_path() -> String:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(user_args.size() - 1):
		if user_args[i] == "--out":
			return user_args[i + 1]
	return _resolve_default_report_path()


func _write_json_report(abs_path: String, payload: Dictionary[String, Variant]) -> Error:
	var dir_path: String = abs_path.get_base_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return mk_err
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t") + "\n")
	f.flush()
	var err: Error = f.get_error()
	f.close()
	return err
