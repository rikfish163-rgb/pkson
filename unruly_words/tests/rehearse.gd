extends Node
## A real viewport input rehearsal. No game state is written by the playback driver.
const Game := preload("res://scripts/main.gd")
var game: Game
var film := OS.get_cmdline_user_args().has("--film")
var touch := OS.get_cmdline_user_args().has("--touch")
var storage := OS.get_cmdline_user_args().has("--storage-test")
var render := DisplayServer.get_name() != "headless"
var output := ProjectSettings.globalize_path("user://rehearsal")
var pos := Vector2(385,675)
var pressed := false
var failed := false
var SoulJournal: Node
var Sfx: Node

func _ready() -> void:
	if not render:
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	SoulJournal = get_node_or_null("/root/SoulLedger")
	if SoulJournal == null: SoulJournal = get_node_or_null("/root/SoulJournal")
	Sfx = get_node_or_null("/root/AudioDirector")
	if Sfx == null: Sfx = get_node_or_null("/root/Sfx")
	if storage:
		if OS.get_environment("WORDSHOP_TEST_DIR") != OS.get_user_data_dir() or FileAccess.file_exists(SoulJournal.MD_PATH):
			push_error("Run storage tests with an isolated, fresh user directory.")
			get_tree().quit(1)
			return
	elif not OS.get_cmdline_user_args().has("--rehearse"):
		push_error("Pass --rehearse to keep the player's journal untouched.")
		get_tree().quit(1)
		return
	game = preload("res://scenes/main.tscn").instantiate()
	add_child(game)
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")

func _check(ok: bool, key: String) -> void:
	print("PASS " if ok else "FAIL ", key)
	if not ok:
		failed = true
		get_tree().quit(1)

func _wait(seconds: float, movie_seconds := -1.) -> void:
	await get_tree().create_timer(movie_seconds if film and movie_seconds>0. else seconds).timeout

func _snapshot(name: String) -> void:
	if not render or film: return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(output+"/"+name+".png")==OK, name+" snapshot")

func _press(down: bool) -> void:
	pressed = down
	if touch:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.position = pos
		t.pressed = down
		get_viewport().push_input(t,true)
	else:
		var b := InputEventMouseButton.new()
		b.position = pos
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		get_viewport().push_input(b,true)

func _move(point: Vector2) -> void:
	var delta := point-pos
	pos = point
	if touch:
		if pressed:
			var drag := InputEventScreenDrag.new()
			drag.index = 0
			drag.position = point
			drag.relative = delta
			get_viewport().push_input(drag,true)
	else:
		var m := InputEventMouseMotion.new()
		m.position = point
		m.relative = delta
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		get_viewport().push_input(m,true)

func _to(target: Vector2, seconds: float, bend := 0.) -> void:
	var origin := pos
	var t := 0.
	while t < 1.:
		await get_tree().process_frame
		t = minf(1.,t + get_process_delta_time()/seconds)
		_move(origin.lerp(target,smoothstep(0.,1.,t))+Vector2(0,bend*sin(t*TAU)))

func _click(point: Vector2) -> void:
	_move(point)
	_press(true)
	await _wait(.06,.22)
	_press(false)
	await _wait(.09)

func _run() -> void:
	await _wait(.28,4.5)
	if "--six" in OS.get_cmdline_user_args():
		await _six()
		return
	await _snapshot("00_title")
	await _click(Vector2(509,642))
	await _wait(1.12,3.5)
	_check(game.phase==Game.Phase.LETTER, "entered from title")
	if failed: return
	await _snapshot("01_draft")
	if not film:
		await _click(Vector2(523,326))
		_check(game.letter.page.stroke.is_empty(),"tap does not strike")
		await _drag(Vector2(405,353),Vector2(488,347),.17)
		_check(game.letter.page.stroke.is_empty() and not game.letter.busy, "short stroke is retryable")
	await _to(Vector2(405,353),.45 if not film else 2.1)
	await _wait(.1,1.1)
	_press(true)
	await _to(Vector2(769,346),.55 if not film else 1.2,12)
	_press(false)
	await _wait(.3)
	_check(game.letter.busy,"strike accepted")
	await _snapshot("02_struck")
	await _wait(2.55)
	await _snapshot("03_supper")
	await _wait(4.85,8.2)
	_check(is_instance_valid(game.letter.hinge),"old note arrived")
	await _snapshot("04_flap")
	if not film:
		await _drag(Vector2(716,325),Vector2(716,348),.13)
		_check(game.letter.fold==0.0 and not game.letter.busy, "short pull folds back")
	await _to(Vector2(716,325),.3 if not film else 1.6)
	await _wait(.18,2.)
	_press(true)
	await _to(Vector2(702,447),.48 if not film else 1.35)
	await _snapshot("05_fold")
	await _to(Vector2(712,551),.32 if not film else 1.)
	_press(false)
	await _wait(5.21)
	_check(game.letter.page.reveal>=.99, "handwriting returned")
	await _snapshot("06_note")
	await _wait(6.75,11.8)
	await _snapshot("07_blank")
	if not film:
		await _click(Vector2(533,377))
		_check(not game.choices.visible and not game.letter.busy, "short press rejected")
	await _to(Vector2(529,403),.46 if not film else 2.2)
	await _wait(.12,2.0)
	_press(true)
	await _wait(.55)
	await _snapshot("08_press")
	await _wait(.51)
	_press(false)
	await _wait(1.45)
	await _snapshot("09_love")
	await _wait(1.52,6.9)
	_check(game.choices.visible, "three gestures completed")
	await _snapshot("10_choice")
	if storage and OS.get_cmdline_user_args().has("--check-copy"):
		await _click(Vector2(766,653))
		_check(not game.choices.visible and DisplayServer.clipboard_get()=="我爱你", "only three characters on clipboard")
		_check(not FileAccess.file_exists(SoulJournal.MD_PATH), "short line leaves no journal")
	else:
		await _to(Vector2(480,650),.5 if not film else 2.6)
		await _click(Vector2(480,650))
		await _wait(.34,5.5)
		_check(not game.choices.visible and game.tip_label.text=="留在这里就好。", "leave locally")
	await _snapshot("11_left")
	await _click(Vector2(80,50))
	_check(game.phase==Game.Phase.TITLE,"return home")
	await _wait(1.05,4.)
	print("REHEARSAL_FINISHED ",output)
	await Sfx.finish()
	get_tree().quit(1 if failed else 0)

func _desk(x: float,z: float) -> Vector2:
	return game.desk_world.cam.unproject_position(Vector3(x,.085,z))

func _drag(a: Vector2,b: Vector2,seconds := .36,hold := 0.) -> void:
	_move(a)
	_press(true)
	if hold>0.: await _wait(hold)
	await _to(b,seconds)
	await _wait(.05)
	_press(false)
	await _wait(.26)

func _next(level: int) -> void:
	_check(game.next_btn_panel.visible, "solved "+str(level))
	await _click(Vector2(640,591))
	await _wait(.22)
	_check(game.level_idx==level, "page "+str(level+1))

func _six() -> void:
	await _click(Vector2(760,640))
	await _wait(1.18)
	await _click(_desk(.31,-.04))
	await _click(_desk(-.49,-.04))
	_check(not game.level_solved and game.tiles[0].alive and game.tiles[2].alive,"distant taps do not slash")
	# All three OS inputs can arrive before the next physics tick.
	_move(_desk(.05,-.04))
	_press(true)
	_move(_desk(.63,-.04))
	_press(false)
	_check(game.l1_regen_pending,"fast swipe between ticks")
	await _wait(1.15)
	_check(game.tiles[-1].alive and not game.tiles[2].alive,"only the criticism regrows")
	# Cross the self-criticism first and the cause before the word can grow back.
	await _drag(_desk(.68,-.04),_desk(-.68,-.04),.38)
	await _wait(1.1)
	_check(game.next_btn_panel.visible, "reverse stroke cannot strand level one")
	if failed: return
	await _click(Vector2(1075,46))
	await _wait(.3)
	await _drag(_desk(-.69,-.04),_desk(.71,-.04),.41)
	_check(game.desk_world.souvenirs_root.get_child_count()==1,"retry leaves one keepsake")
	await _next(1)
	await _drag(_desk(-.56,-.04),_desk(-.035,-.04))
	await _next(2)
	await _click(Vector2(849,43))
	_check(game.journal_panel.visible and SoulJournal.entries.size()==1,"open ledger")
	await _snapshot("12_journal")
	await _click(Vector2(641,605))
	_check(not game.journal_panel.visible,"close ledger")
	await _drag(_desk(-.27,-.06),_desk(-.27,-.06),.65)
	await _drag(_desk(.64,-.06),_desk(-.27,-.06))
	await _next(3)
	if touch:
		await _drag(_desk(-.26,.04),_desk(.54,.37),.52,.41)
	else:
		await _click(Vector2(730,48))
		await _drag(_desk(-.26,.04),_desk(.54,.37))
	_check(game.boxed_tile_idxs.size()==1, "select the excuse")
	await _drag(_desk(.18,.22),_desk(.89,.22))
	_check(not game.l4_magnet_active,"remove magnet")
	await _drag(_desk(-.53,-.14),_desk(.16,-.14))
	await _next(4)
	await _drag(_desk(-.61,.08),_desk(.52,.08),.39)
	await _click(Vector2(734,47))
	await _drag(_desk(-.88,-.2),_desk(.86,.49),.59)
	_check(game.boxed_tile_idxs.size()==1, "capture love")
	if failed: return
	var ai: Vector2 = game.tiles[game.boxed_tile_idxs[0]].pos
	await _drag(_desk(ai.x,ai.y),_desk(1.13,.47))
	ai = game.tiles[game.boxed_tile_idxs[0]].pos
	_check(ai.x<=.78 and game.boxed_tile_idxs.size()==1, "missed drop stays in reach")
	await _drag(_desk(ai.x,ai.y),_desk(-.14,-.32))
	await _next(5)
	if touch:
		await _drag(_desk(.50,.28),_desk(-.36,-.10))
	await _click(_desk(-.36,-.10))
	_check(game.phase==Game.Phase.PLAY, "brief tap cannot write I")
	await _drag(_desk(-.36,-.10),_desk(-.36,-.10),1.0)
	_check(game.phase==Game.Phase.ENTER_READY, "write I")
	await _click(_desk(1.22,0))
	await _wait(2.5)
	_check(game.end_panel.visible and SoulJournal.entries.size()==3, "receipt after Enter")
	_check(SoulJournal.entries[2].struck==("大家" if touch else "【　】爱你。"), "only attempted words on receipt")
	var places := []
	for item in game.desk_world.souvenirs_root.get_children():
		if item.position not in places: places.append(item.position)
	_check(places.size()==6, "six different keepsake positions")
	if storage:
		_check(FileAccess.get_file_as_string(SoulJournal.MD_PATH).contains("认出被爱"), "journal on disk before removal")
		if render: _check(await game.save_receipt_png(output+"/before.png")==OK, "first receipt saved")
	await _snapshot("13_receipt")
	await _click(Vector2(332,640))
	await _click(Vector2(951,354))
	await _click(Vector2(754,439))
	_check(SoulJournal.entries.size()==2 and SoulJournal.entries[1].act==3,"remove only second entry")
	for item in game.desk_world.souvenirs_root.get_children():
		_check(item.get_meta("act")!=2,"matching keepsake removed")
	await _click(Vector2(641,605))
	await _snapshot("14_after_delete")
	if storage:
		var md := FileAccess.get_file_as_string(SoulJournal.MD_PATH)
		_check(md.contains("看见自己") and md.contains("敢说出口") and not md.contains("认出被爱"), "journal on disk after removal")
		_check(not FileAccess.file_exists(SoulJournal.MD_PATH+".tmp"), "clean atomic write")
		if render:
			_check(await game.save_receipt_png(output+"/after.png")==OK, "second receipt saved")
			var before := Image.load_from_file(output+"/before.png")
			var after := Image.load_from_file(output+"/after.png")
			_check(after.get_size()==Vector2i(1024,1360) and before.get_data()!=after.get_data(), "saved receipt reflects removal")
	await _click(Vector2(80,50))
	_check(game.phase==Game.Phase.TITLE,"six levels to home")
	await Sfx.finish()
	get_tree().quit(1 if failed else 0)
