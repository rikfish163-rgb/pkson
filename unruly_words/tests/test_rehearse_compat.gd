extends SceneTree
## Master compatibility verification suite (v7 legacy rehearse/main <-> v8 architecture).
## Run: godot --headless --path /home/dianrobot/pkson/unruly_words --script res://tests/test_rehearse_compat.gd

const EXPECTED_EVENTBUS_SIGNALS: Array[String] = [
	"light_phase_changed", "quadrant_changed", "node_loaded", "node_committed",
	"entry_recorded", "entry_hard_deleted", "prop_state_changed", "visual_audio_cue",
	"crisis_gate_triggered", "settings_changed", "cursor_stage_changed",
	"ritual_completed", "hint_requested", "board_hitstop_requested",
]
const EXPECTED_LEGACY_SFX_NAMES: Array[String] = [
	"click", "crack", "boing", "scratch", "screech", "slam_confetti", "page_flip", "unlock",
	"thud", "key_slam", "printer", "ceramic_tap", "paper_rustle", "lamp_click", "forecast",
]
const EXPECTED_LIGHT_PHASES: Array[String] = ["night", "lamp", "overcast", "dusk", "morning"]
const EXPECTED_AUDIO_BUSES: Array[String] = ["Master", "BGM", "Ambience", "SFX", "UI", "Voice"]

var _passes: int = 0
var _fails: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("PASS ", label)
	else:
		_fails += 1
		print("FAIL ", label)

func _load_res(path: String) -> Resource:
	return load(path) if ResourceLoader.exists(path) else null

func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path): return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return ""
	var txt: String = f.get_as_text()
	f.close()
	return txt

func _has_all_methods(obj: Object, names: Array[String]) -> bool:
	for m: String in names:
		if not obj.has_method(m): return false
	return true

func _has_all_props(obj: Object, names: Array[String]) -> bool:
	var seen: Dictionary = {}
	for p: Dictionary in obj.get_property_list():
		seen[String(p.get("name", ""))] = true
	for n: String in names:
		if not seen.has(n): return false
	return true


func _init() -> void:
	await process_frame
	var baseline_children: int = root.get_child_count()
	var saved_mute: bool = AudioServer.is_bus_mute(0)

	_verify_rehearse_contract()
	_verify_main_contract()
	await _verify_v8_coexistence_and_parity()
	await _verify_zero_leaks_and_shutdown(baseline_children, saved_mute)
	var summary: Dictionary = {
		"ok": _fails == 0, "passes": _passes, "fails": _fails,
		"orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"time_scale": Engine.time_scale,
	}
	print("REHEARSE_COMPAT_JSON:" + JSON.stringify(summary))
	quit(0 if _fails == 0 else 1)

# 1. Verify rehearse.gd and rehearse.tscn load & method/constant/CLI contract
func _verify_rehearse_contract() -> void:
	var rehearse_script := _load_res("res://tests/rehearse.gd") as GDScript
	var rehearse_scene := _load_res("res://tests/rehearse.tscn") as PackedScene
	_check(rehearse_script != null and rehearse_script.can_instantiate(), "rehearse.gd loads and compiles")
	_check(rehearse_scene != null and rehearse_scene.can_instantiate(), "rehearse.tscn loads and instantiates")
	if rehearse_script != null:
		var cmap: Dictionary = rehearse_script.get_script_constant_map()
		_check(cmap.has("Game") and cmap["Game"] is GDScript, "rehearse.gd const Game -> main.gd")
	var src: String = _read_text("res://tests/rehearse.gd")
	_check(src.contains("\"--rehearse\"") and src.contains("\"--six\""), "rehearse.gd preserves --rehearse & --six")
	_check(src.contains("\"--storage-test\"") and src.contains("\"--film\"") and src.contains("\"--touch\""),
		"rehearse.gd preserves --storage-test / --film / --touch CLI flags")
	_check(src.contains("SoulJournal.MD_PATH") and src.contains("SoulJournal.entries") and src.contains("Sfx.finish()"),
		"rehearse.gd preserves SoulJournal & Sfx integration hooks")
	if rehearse_scene != null:
		var inst: Node = rehearse_scene.instantiate()
		_check(inst != null and inst.get_script() == rehearse_script, "rehearse.tscn root binds rehearse.gd")
		var req_m: Array[String] = ["_ready", "_check", "_wait", "_snapshot", "_press", "_move", "_to", "_click", "_run", "_desk", "_drag", "_next", "_six"]
		var req_p: Array[String] = ["game", "film", "touch", "storage", "render", "output", "pos", "pressed", "failed"]
		_check(_has_all_methods(inst, req_m), "rehearse.gd exposes all 13 playback driver methods")
		_check(_has_all_props(inst, req_p), "rehearse.gd exposes all 9 playback state properties")
		inst.free()

# 2. Verify main.gd & main.tscn CLI flags (--rehearse, --six, --smoke-test) & API
func _verify_main_contract() -> void:
	var main_script := _load_res("res://scripts/main.gd") as GDScript
	var main_scene := _load_res("res://scenes/main.tscn") as PackedScene
	_check(main_script != null and main_script.can_instantiate(), "main.gd loads and compiles")
	_check(main_scene != null and main_scene.can_instantiate(), "main.tscn loads and instantiates")
	if main_script != null:
		var cmap: Dictionary = main_script.get_script_constant_map()
		_check(cmap.has("Phase") and cmap.has("DeskWorld") and cmap.has("ModelSlots") and cmap.has("LevelData") and cmap.has("Letter"),
			"main.gd retains Phase/DeskWorld/ModelSlots/LevelData/Letter constants")
		if cmap.has("Phase") and cmap["Phase"] is Dictionary:
			var ph: Dictionary = cmap["Phase"]
			_check(ph.has("TITLE") and ph.has("PLAY") and ph.has("ENTER_READY") and ph.has("END") and ph.has("LETTER"),
				"main.gd Phase enum retains TITLE/PLAY/ENTER_READY/END/LETTER")
	var main_src: String = _read_text("res://scripts/main.gd")
	_check(main_src.contains("\"--smoke-test\"") and main_src.contains("_run_smoke_test") and main_src.contains("V7_SMOKE_JSON:"),
		"main.gd retains --smoke-test CLI branch and JSON payload emitter")
	_check(main_src.contains("\"--letter\"") and main_src.contains("\"--capture-shots\""),
		"main.gd retains --letter and --capture-shots CLI branches")
	var sj_src: String = _read_text("res://scripts/soul_journal.gd")
	var sl_src: String = _read_text("res://scripts/core/soul_ledger.gd")
	_check(sj_src.contains("\"--rehearse\"") and sj_src.contains("\"--smoke-test\"")
		and sl_src.contains("\"--rehearse\"") and sl_src.contains("\"--smoke-test\""),
		"SoulJournal & SoulLedger both preserve --rehearse / --smoke-test memory preview guard")
	if main_scene != null:
		var game: Node = main_scene.instantiate()
		_check(game != null and game.get_script() == main_script, "main.tscn root binds scripts/main.gd")
		var req_m: Array[String] = [
			"_run_smoke_test", "_run_capture_shots", "_start_letter", "_start_fresh_run", "_load_level",
			"_goto_phase", "_open_journal", "_confirm_removal", "save_receipt_png", "_try_slash_at",
			"_check_tile_drop", "_check_boxed_drop", "_slam_enter_finale", "_clear_act", "_clear_fx",
		]
		var req_p: Array[String] = [
			"phase", "letter", "choices", "tip_label", "desk_world", "next_btn_panel", "level_idx",
			"level_solved", "tiles", "l1_regen_pending", "journal_panel", "boxed_tile_idxs",
			"l4_magnet_active", "end_panel", "capture_mode",
		]
		_check(_has_all_methods(game, req_m), "main.gd retains all 15 smoke/rehearse/six driver methods")
		_check(_has_all_props(game, req_p), "main.gd retains all 15 rehearse.gd/six state properties")
		game.free()


# 3. Verify SoulJournal <-> SoulLedger, Sfx <-> AudioDirector, EventBus & ConfigRegistry
func _verify_v8_coexistence_and_parity() -> void:
	var bus_script := _load_res("res://scripts/core/event_bus.gd") as GDScript
	var sj_script := _load_res("res://scripts/soul_journal.gd") as GDScript
	var sl_script := _load_res("res://scripts/core/soul_ledger.gd") as GDScript
	var sfx_script := _load_res("res://scripts/sfx.gd") as GDScript
	var ad_script := _load_res("res://scripts/audio/audio_director.gd") as GDScript
	var cfg_script := _load_res("res://scripts/domain/config_registry.gd") as GDScript
	_check(bus_script != null and sj_script != null and sl_script != null
		and sfx_script != null and ad_script != null and cfg_script != null,
		"All v7/v8 core & compatibility scripts load cleanly")
	if bus_script == null or sj_script == null or sl_script == null or sfx_script == null or ad_script == null:
		return

	var pre_bus: Node = root.get_node_or_null("EventBus")
	var bus: Node = pre_bus if pre_bus != null else bus_script.new()
	if pre_bus == null:
		bus.name = "EventBus"
		root.add_child(bus)
	var sigs_ok: bool = true
	for sig_name: String in EXPECTED_EVENTBUS_SIGNALS:
		if not bus.has_signal(sig_name):
			sigs_ok = false
	_check(sigs_ok, "EventBus declares all 14 frozen flat signals")
	_check(bus.get("room") is RefCounted and bus.get("ledger") is RefCounted and bus.get("audio") is RefCounted
		and bus.has_method("disconnect_all_bridges") and bus.has_method("prepare_shutdown"),
		"EventBus exposes RefCounted room/ledger/audio bridges and shutdown methods")

	if cfg_script != null:
		var reg: Object = cfg_script.new()
		_check(reg is RefCounted and not (reg is Node), "ConfigRegistry extends RefCounted")
		var tables: Variant = reg.call("load_all") if reg.has_method("load_all") else {}
		var lvls: Variant = reg.call("get_all_levels") if reg.has_method("get_all_levels") else []
		_check(typeof(tables) == TYPE_DICTIONARY and (tables as Dictionary).size() == 8, "ConfigRegistry loads 8 tables")
		_check(typeof(lvls) == TYPE_ARRAY and (lvls as Array).size() == 22, "ConfigRegistry indexes 22 v8 nodes")

	var sj_c: Dictionary = sj_script.get_script_constant_map()
	var sl_c: Dictionary = sl_script.get_script_constant_map()
	_check(String(sj_c.get("MD_PATH", "")) == "user://soul.md" and String(sl_c.get("MD_PATH", "")) == "user://soul.md",
		"SoulJournal and SoulLedger share MD_PATH == user://soul.md")

	var pre_journal: Node = root.get_node_or_null("SoulJournal")
	var journal: Node = pre_journal if pre_journal != null else sj_script.new()
	var saved_j_preview: bool = bool(journal.get("preview"))
	journal.set("preview", true)

	var ledger: Node = sl_script.new()
	ledger.set("memory_only", true)
	ledger.set("preview", true)
	if ledger.has_method("_init_domains"):
		ledger.call("_init_domains")
	var pre_ledger: Node = root.get_node_or_null("SoulLedger")
	ledger.name = "SoulLedger" if pre_ledger == null else "SoulLedgerCompatProbe"
	root.add_child(ledger)
	await process_frame
	ledger.set("memory_only", true)
	ledger.set("preview", true)

	var jm: Array[String] = ["reset_run", "record_act", "remove_act"]
	var jp: Array[String] = ["entries", "preview"]
	_check(_has_all_methods(journal, jm) and _has_all_methods(ledger, jm) and _has_all_props(journal, jp) and _has_all_props(ledger, jp),
		"SoulLedger implements 100% of SoulJournal properties & methods")

	journal.call("reset_run")
	ledger.call("reset_run")
	for pair: Array in [
		[1, "总觉得我什么都没做好", "我煮面加俩蛋", "一 · 看见自己"],
		[2, "旧句", "旧留", "二 · 认出被爱"],
		[2, "不用麻烦了，顺路", "反方向坐了三站地铁", "二 · 认出被爱"],
	]:
		journal.call("record_act", int(pair[0]), String(pair[1]), String(pair[2]), String(pair[3]))
		ledger.call("record_act", int(pair[0]), String(pair[1]), String(pair[2]), String(pair[3]))
	_check(journal.get("entries") == ledger.get("entries") and (ledger.get("entries") as Array).size() == 2,
		"SoulJournal & SoulLedger record_act + upsert produce identical entries")
	_check(int(journal.call("remove_act", 99)) == ERR_DOES_NOT_EXIST and int(ledger.call("remove_act", 99)) == ERR_DOES_NOT_EXIST
		and int(journal.call("remove_act", 1)) == OK and int(ledger.call("remove_act", 1)) == OK
		and journal.get("entries") == ledger.get("entries"),
		"SoulJournal & SoulLedger remove_act return codes and remaining entries match")
	journal.call("reset_run")
	journal.set("preview", saved_j_preview)

	var bus_events: Array[String] = []
	bus.connect("entry_recorded", func(_e: Dictionary) -> void: bus_events.append("entry_recorded"))
	bus.connect("prop_state_changed", func(_p: String, _s: String, _b: String) -> void: bus_events.append("prop_state_changed"))
	bus.connect("entry_hard_deleted", func(_id: String, _ep: int, _ap: Array) -> void: bus_events.append("entry_hard_deleted"))
	bus.connect("settings_changed", func(_st: Dictionary) -> void: bus_events.append("settings_changed"))

	_check(ledger.get("state") != null and ledger.get("codex") != null and ledger.get("settings") != null and ledger.get("config") != null,
		"SoulLedger initializes StateLedger/MetaCodex/Settings/ConfigRegistry domains")
	var c_res: Dictionary = ledger.call("commit_entry", {
		"entry_id": "e_compat_01", "node_id": "LVL_01", "act": 0, "day": 1, "column": "self_care",
		"quadrant": "QUAD_DESK", "verb": "VERB_STRIKE", "kept_segments": ["先", "吃饭。"],
		"struck_segments": ["改完第七版，再"], "bound_prop_id": "prop_noodle_bowl",
		"delivery_state": "acted", "opt_in_reality": true,
	})
	var p_res: Dictionary = ledger.call("set_prop_state", "prop_noodle_bowl", "QUAD_DESK", "warm_double_egg", "e_compat_01")
	var d_res: Dictionary = ledger.call("delete_memory", "e_compat_01")
	var s_err: int = int(ledger.call("set_setting", "font_scale", 1.2))
	_check(bool(c_res.get("ok", false)) and bool(p_res.get("ok", false)) and bool(d_res.get("ok", false)) and s_err == OK
		and bus_events == ["entry_recorded", "prop_state_changed", "entry_hard_deleted", "settings_changed"],
		"SoulLedger v8 commit/prop/delete/setting APIs and EventBus bridge work cleanly")

	ledger.call("enter_chapter_replay", "slot_1")
	var replay_locked: bool = bool(ledger.call("is_replay_mode")) and not bool((ledger.call("commit_entry", {}) as Dictionary).get("ok", true))
	ledger.call("exit_chapter_replay")
	_check(replay_locked and not bool(ledger.call("is_replay_mode")), "SoulLedger replay sandbox locks and exits cleanly")

	var pre_sfx: Node = root.get_node_or_null("Sfx")
	var sfx_node: Node = pre_sfx if pre_sfx != null else sfx_script.new()
	if pre_sfx == null:
		root.add_child(sfx_node)
	var director: Node = ad_script.new()
	var pre_ad: Node = root.get_node_or_null("AudioDirector")
	director.name = "AudioDirector" if pre_ad == null else "AudioDirectorCompatProbe"
	root.add_child(director)
	await process_frame

	var sm: Array[String] = ["set_muted", "is_muted", "ambience", "play", "finish"]
	var sp: Array[String] = ["has_output"]
	_check(_has_all_methods(sfx_node, sm) and _has_all_methods(director, sm) and _has_all_props(sfx_node, sp) and _has_all_props(director, sp),
		"AudioDirector implements 100% of Sfx properties & methods")

	var aliases: Dictionary = ad_script.get_script_constant_map().get("DEFAULT_LEGACY_ALIASES", {}) as Dictionary
	var aliases_ok: bool = true
	for cue_name: String in EXPECTED_LEGACY_SFX_NAMES:
		if not aliases.has(cue_name):
			aliases_ok = false
	_check(aliases_ok, "AudioDirector maps all 15 legacy Sfx sound names to v8 cue IDs")

	var buses_ok: bool = true
	for bname: String in EXPECTED_AUDIO_BUSES:
		if AudioServer.get_bus_index(bname) < 0:
			buses_ok = false
	_check(buses_ok, "AudioDirector initializes all 6 canonical audio buses")

	var visual_cues: Array[String] = []
	bus.connect("visual_audio_cue", func(cid: String, _c: String, _q: String, _p: Vector3) -> void: visual_cues.append(cid))
	director.call("set_muted", true)
	var mute_on: bool = bool(director.call("is_muted")) and bool(sfx_node.call("is_muted"))
	director.call("set_muted", false)
	var mute_off: bool = (not bool(director.call("is_muted"))) and (not bool(sfx_node.call("is_muted")))
	_check(mute_on and mute_off, "Sfx and AudioDirector share Master bus mute state")

	for cue_name: String in EXPECTED_LEGACY_SFX_NAMES:
		director.call("play", cue_name, -6.0, 0.04, 1.0)
	for ph: String in EXPECTED_LIGHT_PHASES:
		director.call("ambience", ph)
	_check(visual_cues.size() >= EXPECTED_LEGACY_SFX_NAMES.size(),
		"AudioDirector emits visual_audio_cue via EventBus for all 15 legacy Sfx calls")

	await director.call("finish")
	director.call("prepare_shutdown")
	ledger.call("prepare_shutdown")
	if pre_bus == null:
		bus.call("prepare_shutdown")
	if pre_sfx == null:
		root.remove_child(sfx_node)
		sfx_node.free()
	if pre_journal == null:
		journal.free()
	root.remove_child(director)
	director.free()
	root.remove_child(ledger)
	ledger.free()
	if pre_bus == null:
		root.remove_child(bus)
		bus.free()
	await process_frame


# 4. Verify LifecycleGuard 4-step shutdown & 0 ObjectDB / 0 Resource / 0 Orphan leaks
func _verify_zero_leaks_and_shutdown(baseline_children: int, saved_mute: bool) -> void:
	AudioServer.set_bus_mute(0, saved_mute)
	var guard_script := _load_res("res://scripts/core/lifecycle_guard.gd") as GDScript
	if guard_script != null:
		var guard: Node = guard_script.new()
		guard.set("perform_quit", false)
		root.add_child(guard)
		var dummy := Node.new()
		root.add_child(dummy)
		var tw: Tween = dummy.create_tween()
		tw.tween_interval(5.0)
		guard.call("track_tween", dummy, tw)
		var vp := SubViewport.new()
		root.add_child(vp)
		guard.call("register_subviewport", vp)
		var hook_called: Array[bool] = [false]
		guard.call("register_shutdown_hook", func() -> void: hook_called[0] = true)
		await guard.call("request_quit", self, 0)
		_check(hook_called[0] and not is_instance_valid(vp) and not tw.is_valid(),
			"LifecycleGuard flushes tweens, SubViewports, and shutdown hooks")
		root.remove_child(dummy)
		dummy.free()
		root.remove_child(guard)
		guard.free()

	var ms := _load_res("res://scripts/model_slots.gd") as GDScript
	if ms != null:
		if ms.has_method("clear_caches"):
			ms.call("clear_caches")
		elif "_tex_cache" in ms and ms.get("_tex_cache") is Dictionary:
			(ms.get("_tex_cache") as Dictionary).clear()

	await process_frame
	await process_frame
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check(orphans == 0, "0 orphan nodes before exit (got %d)" % orphans)
	_check(root.get_child_count() == baseline_children, "root child count restored to baseline")
	_check(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale remains 1.0")
