extends SceneTree
## Headless: godot --headless --path . -s res://tests/test_state_ledger_domain.gd

const _Domain := preload("res://scripts/domain/state_ledger_domain.gd")
const DIR := "user://test_sandbox/ledger/"
var fails := 0

func check(cond: bool, label: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", label)

func _clean() -> void:
	var d := DirAccess.open(DIR)
	if d:
		for f in d.get_files():
			d.remove(f)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))

func _entry(id: String) -> Dictionary:
	return {"entry_id": id, "node_id": "LVL_01", "act": 0, "day": 1, "column": "self_care", "quadrant": "QUAD_DESK", "verb": "VERB_STRIKE",
		"kept_segments": ["先", "吃饭。"], "struck_segments": ["改完再"], "bound_prop_id": "prop_noodle_bowl", "delivery_state": "acted", "opt_in_reality": true}

func _write(name: String, text: String) -> void:
	var f := FileAccess.open(DIR + name, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _init() -> void:
	_clean()
	var d = _Domain.new(DIR)
	var r: Dictionary = d.load_or_recover()
	check(r.status == "fresh", "fresh")
	check(d.commit_entry("slot_1", _entry("e1")).ok, "commit e1")
	d.commit_entry("slot_1", _entry("e2"))
	check(d.commit_entry("slot_1", _entry("e1")).state_epoch == 4, "overwrite bumps epoch")
	check(d.get_slot("slot_1").player_action.entries.size() == 2, "same id overwrites")
	d.set_prop_state("slot_1", "prop_noodle_bowl", "warm", "e1")
	check(d.has_active_cause("slot_1", "prop_noodle_bowl"), "active cause")
	# cascade setup via raw state edit through public surface is impossible; inject via second load
	var st: Dictionary = d.get_state()
	var sl: Dictionary = st.slots.slot_1
	sl.story_fact.confirmed_facts.append({"fact_id": "f", "source_entry_id": "e1", "day": 1})
	sl.story_fact.counterpart_knows.append({"target": "xiaolin", "fact_id": "f", "source_entry_id": "e1", "day": 1})
	sl.story_fact.temporary_spaces.append({"target": "xiaolin", "scope": "week", "source_entry_id": "e1", "day": 1})
	sl.story_fact.closed_boundaries.append({"target": "x", "source_entry_id": "e2", "day": 1, "permanent": false})
	sl.player_action.n0_snapshot = {"source_entry_id": "e1", "heated_noodle": true, "opened_chopsticks": true, "struck_tokens": [1], "phone_flipped": true}
	sl.player_action.coping_trace.append({"node_id": "n", "tag": "A", "delivery": "sent", "source_entry_id": "e1"})
	sl.player_action.withdrawn_drafts.append({"draft_id": "wd1", "node_id": "LVL_01", "source_entry_id": "e1", "text": "算了", "day": 1, "status": "folded"})
	sl.player_action.observed_kindness.append({"kindness_id": "k1", "source": "xiaolin", "fact": "带饭", "source_entry_id": "e1", "day": 1, "attitude": "accepted"})
	sl.receipt_artifacts.append({"artifact_id": "a1", "file_name": "r1.png", "bound_entry_ids": ["e1"], "created_epoch": 2})
	_write("soul_state.json", JSON.stringify(st))
	_write("r1.png", "x")
	d = _Domain.new(DIR)
	check(d.load_or_recover().status == "loaded", "loaded with int normalization")
	check(d.get_slot("slot_1").state_epoch is int, "epoch int after json")
	var del: Dictionary = d.delete_memory("slot_1", "e1")
	check(del.ok and "prop_noodle_bowl" in del.affected_props, "delete ok + affected")
	var s1: Dictionary = d.get_slot("slot_1")
	check(del.state_epoch == s1.state_epoch and s1.state_epoch == 6, "epoch+1")
	check(s1.story_fact.confirmed_facts.is_empty() and s1.story_fact.counterpart_knows.is_empty() and s1.story_fact.temporary_spaces.is_empty(), "story_fact cascade")
	check(s1.player_action.coping_trace.is_empty() and s1.player_action.withdrawn_drafts.is_empty() and s1.player_action.observed_kindness.is_empty(), "player_action cascade")
	check(not d.has_active_cause("slot_1", "prop_noodle_bowl"), "active cause cleared after delete")
	var snap: Dictionary = d.clone_readonly_snapshot("slot_1")
	snap["state_epoch"] = 999
	check(d.get_slot("slot_1").state_epoch == 6 and snap.slot_id == "slot_1", "readonly snapshot isolated")
	check(s1.story_fact.closed_boundaries.size() == 1, "other entry's facts kept")
	check(s1.player_action.n0_snapshot.source_entry_id == null and not s1.player_action.n0_snapshot.heated_noodle, "n0 neutral")
	check(s1.room_props.prop_noodle_bowl.bound_entry_id == null and s1.receipt_artifacts.is_empty(), "props rollback, receipts purged")
	check(not FileAccess.file_exists(DIR + "r1.png"), "receipt png removed")
	check(not FileAccess.get_file_as_string(DIR + "soul.md").contains("e1"), "soul.md recompiled without e1")
	check(not FileAccess.file_exists(DIR + "soul_state.json.tmp"), "no stray tmp")
	check(d.delete_memory("slot_1", "nope").error == ERR_DOES_NOT_EXIST, "delete missing")
	# failed commit leaves memory untouched: tmp path is a directory
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(DIR + "soul_state.json.tmp"))
	var before: Dictionary = d.get_state()
	var bad: Dictionary = d.delete_memory("slot_1", "e2")
	check(not bad.ok and d.get_state() == before, "failed commit: memory unchanged")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "soul_state.json.tmp"))
	# privacy
	var e: Dictionary = _entry("e3")
	e["nudge_tier"] = 2
	check(d.commit_entry("slot_1", e).error == ERR_INVALID_DATA, "privacy: nudge_tier rejected")
	e = _entry("e3")
	e["kept_segments"] = [{"hesitation_ms": 3}]
	check(not d.commit_entry("slot_1", e).ok, "privacy: nested key rejected")
	check(d.set_active_slot("p0_showcase") == OK and d.get_active_slot_id() == "p0_showcase", "set active")
	check(d.set_active_slot("bogus") != OK, "bad slot rejected")
	check(d.reset_slot("slot_2", "v1_full").ok, "reset_slot")
	# tmp recovery (main missing)
	var good := FileAccess.get_file_as_string(DIR + "soul_state.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "soul_state.json"))
	_write("soul_state.json.tmp", good)
	d = _Domain.new(DIR)
	check(d.load_or_recover().status == "recovered_tmp", "recovered_tmp")
	check(not FileAccess.file_exists(DIR + "soul_state.json.tmp") and FileAccess.file_exists(DIR + "soul_state.json"), "tmp promoted")
	# quarantine
	_write("soul_state.json", "{broken")
	d = _Domain.new(DIR)
	r = d.load_or_recover()
	var found := false
	for f in DirAccess.get_files_at(DIR):
		found = found or f.begins_with("soul_state.corrupt.")
	check(r.status == "quarantined" and found, "quarantined to corrupt file")
	# future schema read-only
	_write("soul_state.json", '{"schema_version": 4, "active_slot_id": "slot_1", "slots": {}}')
	d = _Domain.new(DIR)
	check(d.load_or_recover().status == "future_readonly" and d.is_read_only(), "future readonly")
	check(d.commit_entry("slot_1", _entry("z")).error == ERR_LOCKED, "future: write refused")
	check(FileAccess.get_file_as_string(DIR + "soul_state.json").contains('"schema_version": 4'), "future file untouched")
	# v0 migration
	_clean()
	_write("soul.md", "# 字不听话\n\n## A\n- ~~旧划掉~~\n- **旧留下**\n\n## B\n- ~~二~~\n- **三**\n\n")
	d = _Domain.new(DIR)
	check(d.load_or_recover().status == "migrated_v0", "migrated_v0")
	var ents: Array = d.get_slot("slot_1").player_action.entries
	check(ents.size() == 2 and ents[0].kept_segments == ["旧留下"] and ents[0].struck_segments == ["旧划掉"], "v0 entries")
	check(FileAccess.file_exists(DIR + "soul_state.json") and d.compile_soul_md("slot_1").contains("~~旧划掉~~"), "v0 persisted + compiled")
	# memory_only
	var m = _Domain.new("user://never_written/", true)
	m.load_or_recover()
	check(m.commit_entry("slot_1", _entry("m1")).ok and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://never_written/")), "memory_only no disk")
	check(not m.commit_entry("slot_1", {"entry_id": "bad"}).ok, "memory_only still validates")
	_clean()
	print("state_ledger_domain: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
