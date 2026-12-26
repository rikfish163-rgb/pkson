extends SceneTree

const TITLE_UI_SCRIPT_PATH := "res://scripts/ui/title_and_slots_ui.gd"
const EDITORIAL_THEME_SCRIPT_PATH := "res://scripts/ui/editorial_theme.gd"

var _checks: int = 0
var _fails: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_fails += 1
	print("FAIL: ", message)


func _run() -> void:
	var viewport_root: Window = root as Window
	if viewport_root != null:
		viewport_root.size = Vector2i(1280, 720)

	var title_script: Variant = load(TITLE_UI_SCRIPT_PATH)
	_check(title_script is GDScript, "TitleAndSlotsUI script loaded")
	if not (title_script is GDScript):
		_finish()
		return

	var title_ui: Node = (title_script as GDScript).new()
	_check(title_ui is Control, "TitleAndSlotsUI instance is Control")
	if not (title_ui is Control):
		_finish()
		return

	var title_control: Control = title_ui as Control
	title_control.name = "TitleAndSlotsUI_TestInstance"
	title_control.size = Vector2(1280.0, 720.0)
	root.add_child(title_control)
	await process_frame
	await process_frame
	await process_frame

	_check(title_control.has_signal("start_full_story_requested"), "start_full_story_requested signal exists")
	_check(title_control.has_signal("continue_story_requested"), "continue_story_requested signal exists")
	_check(title_control.has_signal("settings_requested"), "settings_requested signal exists")
	_check(title_control.has_signal("codex_requested"), "codex_requested signal exists")

	var main_title: Label = _find_node_by_name(title_control, "MainTitleLabel") as Label
	_check(main_title != null and main_title.text.contains("字不听话"), "MainTitleLabel contains 字不听话")

	var start_button: CanvasItem = _find_node_by_name(title_control, "StartFullStoryButton") as CanvasItem
	_check(start_button != null and start_button.visible, "StartFullStoryButton is visible")

	var settings_button: CanvasItem = _find_node_by_name(title_control, "NavSettingsButton") as CanvasItem
	_check(settings_button != null and settings_button.visible, "NavSettingsButton is visible")

	var short_letter_button: CanvasItem = _find_node_by_name(title_control, "ShortLetterButton") as CanvasItem
	_check(short_letter_button != null and not short_letter_button.visible, "ShortLetterButton is hidden on first page")

	var six_chapter_button: CanvasItem = _find_node_by_name(title_control, "SixChapterButton") as CanvasItem
	_check(six_chapter_button != null and not six_chapter_button.visible, "SixChapterButton is hidden on first page")

	if title_control.has_method("refresh_from_ledger"):
		title_control.call("refresh_from_ledger")
	await process_frame
	_check(short_letter_button != null and is_instance_valid(short_letter_button) and not short_letter_button.visible, "ShortLetterButton stays hidden after refresh_from_ledger")
	_check(six_chapter_button != null and is_instance_valid(six_chapter_button) and not six_chapter_button.visible, "SixChapterButton stays hidden after refresh_from_ledger")

	var red_cursor: Node = _find_node_by_name(title_control, "TitleRedCursor")
	if red_cursor == null:
		red_cursor = _find_node_by_name(title_control, "TitleDeskCursor")
	_check(red_cursor is CanvasItem and (red_cursor as CanvasItem).visible, "visible red cursor node exists")

	var forbidden_names: Array[String] = []
	_collect_forbidden_names(title_control, forbidden_names)
	_check(forbidden_names.is_empty(), "TitleAndSlotsUI tree has no forbidden node names: %s" % ", ".join(forbidden_names))

	_finish(title_control)


func _find_node_by_name(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_node_by_name(child, target_name)
		if found != null:
			return found
	return null


func _collect_forbidden_names(node: Node, found: Array[String]) -> void:
	var lowered_name: String = node.name.to_lower()
	if lowered_name.contains("voice_bar") or lowered_name.contains("mic") or lowered_name.contains("wechat"):
		found.append(str(node.get_path()))
	for child: Node in node.get_children():
		_collect_forbidden_names(child, found)


func _finish(title_ui: Node = null) -> void:
	if title_ui != null and is_instance_valid(title_ui):
		title_ui.queue_free()
	var theme_script: Variant = load(EDITORIAL_THEME_SCRIPT_PATH)
	if theme_script is GDScript and (theme_script as GDScript).has_method("clear_caches"):
		(theme_script as GDScript).call("clear_caches")
	await process_frame
	await process_frame
	if _fails > 0:
		quit(1)
		return
	print("TITLE_FIRSTPAGE_PASS checks=%d" % _checks)
	quit(0)
