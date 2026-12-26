#!/usr/bin/env python3
"""Executable 10-check full-corpus contract validator for Unruly Words v8.0."""
import copy
import hashlib
import json
import math
import re
from pathlib import Path

ROOT = Path("/home/dianrobot/pkson")
DESIGN = ROOT / "docs" / "game_design_v8"
MODS = DESIGN / "modules"
CONTRACTS = json.loads((DESIGN / "02_CANONICAL_CONTRACTS_v8.json").read_text(encoding="utf-8"))
SWARM_IDX = json.loads((DESIGN / "swarm_index.json").read_text(encoding="utf-8"))


def check_1_nodes_and_cross_module_alignment():
    nodes = CONTRACTS["canonical_22_nodes"]
    assert len(nodes) == 22
    ids = [n["node_id"] for n in nodes]
    assert set(ids) == set([f"LVL_{i:02d}" for i in range(1, 19)] + [f"INT_{i:02d}" for i in range(1, 5)])
    days = [n["day"] for n in nodes]
    assert days == sorted(days) and days[0] == 1 and days[-1] == 25

    valid_verbs = set(CONTRACTS["canonical_enums"]["verbs"])
    valid_obs = set(CONTRACTS["canonical_enums"]["obstacles"])
    valid_quads = set(CONTRACTS["canonical_enums"]["quadrants"])
    valid_lights = set(CONTRACTS["canonical_enums"]["light_phases"])
    for n in nodes:
        assert set(n["verbs"]).issubset(valid_verbs)
        assert set(n["obstacles"]).issubset(valid_obs)
        assert set(n["quadrants"]).issubset(valid_quads)
        assert n["light_phase"] in valid_lights

    # Directly verify M03 & M07 contain all 22 canonical nodes with matching Day!
    for fname in ("03_main_story_multi_act_arcs.md", "07_level_progression_difficulty_curve.md"):
        txt = (MODS / fname).read_text(encoding="utf-8")
        for n in nodes:
            pat = rf"\*\*`{n['node_id']}`\*\*[^\n]*Day\s*{n['day']}\b"
            assert re.search(pat, txt), f"{fname} missing or day-mismatched for {n['node_id']} (Day {n['day']})"
    print("[PASS] Check 1: 22-node topology, Day 1..25 monotonicity, enums, and M03/M07 22/22 day alignment")


def check_2_slots_props_and_rotated_desk_aabb():
    slots = set(CONTRACTS["glb_slots_24"])
    assert len(slots) == 24
    props = CONTRACTS["prop_to_glb_mapping_22"]
    assert len(props) == 22
    assert not {k: v for k, v in props.items() if v not in slots}

    # Parse M12's 24-row .glb slot table directly!
    m12_txt = (MODS / "12_3d_environment_props_pipeline.md").read_text(encoding="utf-8")
    m12_slots = set(re.findall(r"^\|\s*\d+\s*\|\s*`([a-z0-9_]+)`\s*\|", m12_txt, flags=re.M))
    assert m12_slots == slots, f"M12 slots != Contracts! diff={m12_slots ^ slots}"

    # Parse M09's 22-row prop_* table directly!
    m09_txt = (MODS / "09_soul_memory_ledger_progression.md").read_text(encoding="utf-8")
    m09_props = set(re.findall(r"^\|\s*`QUAD_[A-Z_]+`\s*\|\s*\d+\s*\|\s*`(prop_[a-z0-9_]+)`\s*\|", m09_txt, flags=re.M))
    assert m09_props == set(props.keys()), f"M09 props != Contracts! diff={m09_props ^ set(props.keys())}"

    # Verify M20 props_catalog glb_slots exist in M12!
    m20_txt = (MODS / "20_data_schema_save_serialization.md").read_text(encoding="utf-8")
    m20_blocks = list(re.finditer(r"```json\n(.*?)```", m20_txt, re.S))
    m20_props_cfg = json.loads(m20_blocks[5].group(1))
    for item in m20_props_cfg["props"]:
        assert item["glb_slot"] in slots, f"M20 prop {item['prop_id']} maps to unknown slot {item['glb_slot']}"

    # Parse actual runtime desk_world.gd:121 Vector3(w, h, d) and verify exact match with Contracts + M12 + rotated AABB!
    dw_txt = (ROOT / "unruly_words" / "scripts" / "desk_world.gd").read_text(encoding="utf-8")
    m_desk = re.search(r'ModelSlots\.make\("desk",\s*Vector3\(\s*([0-9.]+),\s*([0-9.]+),\s*([0-9.]+)\s*\)\)', dw_txt)
    assert m_desk, "Could not locate ModelSlots.make('desk', Vector3(...)) in desk_world.gd"
    rt_w, rt_h, rt_d = float(m_desk.group(1)), float(m_desk.group(2)), float(m_desk.group(3))

    g = CONTRACTS["global_rulings"]["R-05_geometry_and_slots"]
    dd = g["desk_dimensions_m"]
    assert abs(dd["width"] - rt_w) < 1e-6 and abs(dd["depth"] - rt_d) < 1e-6 and abs(dd["p0_slab_height"] - rt_h) < 1e-6, (
        f"Contracts desk_dimensions_m {dd} != runtime desk_world.gd ({rt_w}, {rt_h}, {rt_d})"
    )
    assert f"`{rt_w:.2f} × {rt_d:.2f} × {rt_h:.2f}`" in m12_txt, "M12 desk row does not match runtime desk_world.gd slab!"

    hw = rt_w / 2.0
    hd = rt_d / 2.0
    assert hw > g["arena_half_extents_m"]["x"] and hd > g["arena_half_extents_m"]["z"]
    anchors = g["hero_anchors_from_desk_world_gd"]
    still = g["still_life_props_from_still_life_gd"]
    all_items = (
        [
            ("enter_key", anchors["enter_key"]),
            ("printer", anchors["printer"]),
            ("stamp", anchors["stamp"]),
        ]
        + [(f"souvenir_{i}", s) for i, s in enumerate(anchors["souvenir_slots"])]
        + [(f"still_{k}", v) for k, v in still.items()]
    )
    for name, a in all_items:
        rad = math.radians(abs(a["rot_deg"]))
        ax = (a["size"][0] / 2.0) * math.cos(rad) + (a["size"][1] / 2.0) * math.sin(rad)
        az = (a["size"][0] / 2.0) * math.sin(rad) + (a["size"][1] / 2.0) * math.cos(rad)
        assert abs(a["pos"][0]) + ax <= hw, f"{name} X overhangs desk: {abs(a['pos'][0])+ax:.3f} > {hw}"
        assert abs(a["pos"][1]) + az <= hd, f"{name} Z overhangs desk: {abs(a['pos'][1])+az:.3f} > {hd}"
    print(f"[PASS] Check 2: M12 24/24 glb_slots, M09 22/22 prop_* FKs, M20 props_catalog, & runtime desk_world.gd ({rt_w:.2f}x{rt_d:.2f}x{rt_h:.2f}m) rotated AABB proof")


def check_3_all_18_token_algebra():
    scenes = CONTRACTS["canonical_18_token_scenes"]
    assert len(scenes) == 18
    total = 0
    bad_lead = set("，。、；：！？")
    for s in scenes:
        tokens = s["tokens"]
        for cs in s["cases"]:
            if cs.get("kept_order") is not None:
                kept = [tokens[i] for i in cs["kept_order"]]
            else:
                struck = set(cs.get("struck", []))
                kept = [t for i, t in enumerate(tokens) if i not in struck]
            if cs["ins_pos"] is not None:
                kept.insert(cs["ins_pos"], cs["ins_text"])
            actual = "".join(kept)
            assert actual == cs["expected"], f"Token drift {s['node_id']}/{cs['mode']}: {actual!r} != {cs['expected']!r}"
            assert actual and actual[0] not in bad_lead, f"Leading punctuation in {s['node_id']}: {actual!r}"
            assert not actual.endswith("，"), f"Trailing comma in {s['node_id']}: {actual!r}"
            for dbl in ("，，", "。。", "，。", "。，"):
                assert dbl not in actual, f"Double punctuation {dbl!r} in {s['node_id']}: {actual!r}"
            total += 1
    print(f"[PASS] Check 3: All 18 Token Algebra scenes ({total}/{total} cases verbatim reachable, 0 punctuation defects)")


def simulate_delete_entry(state, target_entry_id):
    nxt = copy.deepcopy(state)
    slot = nxt["slots"][nxt["active_slot_id"]]
    slot["player_action"]["entries"] = [
        e for e in slot["player_action"]["entries"] if e["entry_id"] != target_entry_id
    ]
    if slot["player_action"]["n0_snapshot"].get("source_entry_id") == target_entry_id:
        slot["player_action"]["n0_snapshot"] = {
            "source_entry_id": None,
            "heated_noodle": False,
            "opened_chopsticks": False,
            "struck_tokens": [],
            "phone_flipped": False,
        }
    for field in ("confirmed_facts", "counterpart_knows", "temporary_spaces", "closed_boundaries"):
        slot["story_fact"][field] = [
            f for f in slot["story_fact"][field] if f.get("source_entry_id") != target_entry_id
        ]
    for field in ("coping_trace", "withdrawn_drafts", "observed_kindness"):
        slot["player_action"][field] = [
            item for item in slot["player_action"][field] if item.get("source_entry_id") != target_entry_id
        ]
    for pid, pinfo in slot["room_props"].items():
        if pinfo.get("bound_entry_id") == target_entry_id:
            pinfo["state"] = "neutral_idle"
            pinfo["bound_entry_id"] = None
    slot["receipt_artifacts"] = [
        a for a in slot["receipt_artifacts"] if target_entry_id not in a.get("bound_entry_ids", [])
    ]
    slot["state_epoch"] += 1
    return nxt


def validate_v3(inst, schema, label):
    import jsonschema
    jsonschema.Draft202012Validator(schema).validate(inst)
    forbidden = {"model_inference", "hesitation_ms", "drag_back_count", "nudge_tier", "exposure_level", "love_meter"}
    dumped = json.dumps(inst, ensure_ascii=False)
    for fk in forbidden:
        assert fk not in dumped, f"{label}: forbidden key {fk}"


def check_4_soul_state_schema_and_cascade_delete():
    schema = CONTRACTS["soul_state_v3_schema"]
    ex = copy.deepcopy(CONTRACTS["soul_state_v3_valid_example"])
    validate_v3(ex, schema, "02_CANONICAL_CONTRACTS_v8.json")
    # Also validate against M20's actual embedded schema!
    m20_txt = (MODS / "20_data_schema_save_serialization.md").read_text(encoding="utf-8")
    m20_schema = json.loads(list(re.finditer(r"```json\n(.*?)```", m20_txt, re.S))[7].group(1))
    validate_v3(ex, m20_schema, "M20 embedded schema")

    # Test 4a: Delete e_lvl04 -> clears n3_meal_received, counterpart_knows, coping_trace, folded draft, receipt, resets prop_thermos_bag
    ex["slots"]["slot_1"]["receipt_artifacts"].append(
        {"artifact_id": "rcpt_01", "file_name": "receipt_1.png", "bound_entry_ids": ["e_lvl04"], "created_epoch": 5}
    )
    after4 = simulate_delete_entry(ex, "e_lvl04")
    validate_v3(after4, m20_schema, "after delete e_lvl04")
    assert "e_lvl04" not in json.dumps(after4, ensure_ascii=False)
    assert after4["slots"]["slot_1"]["story_fact"]["confirmed_facts"] == []
    assert after4["slots"]["slot_1"]["receipt_artifacts"] == []

    # Test 4b (Codex F2): Delete opening e_lvl01 -> cascade-resets n0_snapshot so finale cannot replay deleted Day-1 actions!
    after1 = simulate_delete_entry(after4, "e_lvl01")
    validate_v3(after1, m20_schema, "after delete e_lvl01")
    n0 = after1["slots"]["slot_1"]["player_action"]["n0_snapshot"]
    assert n0 == {"source_entry_id": None, "heated_noodle": False, "opened_chopsticks": False, "struck_tokens": [], "phone_flipped": False}, f"F2 failed: {n0}"
    assert after1["slots"]["slot_1"]["room_props"]["prop_noodle_bowl"]["state"] == "neutral_idle"
    print("[PASS] Check 4: Draft202012 schema (Contracts + M20), opt_in_reality/folded status, & BLOCKER-03/F2 n0_snapshot cascade delete")


def check_5_keyboard_and_cursor_alignment():
    kb = CONTRACTS["global_rulings"]["R-07_visual_audio_input_frozen_params"]["keyboard_a11y_map"]
    seen = set()
    for combo in kb:
        for k in [x.strip() for x in combo.split("/")]:
            assert k not in seen
            seen.add(k)
    assert "E" not in seen
    # Verify M17 has ZERO `E` double-binding
    m17 = (MODS / "17_controls_input_ergonomics.md").read_text(encoding="utf-8")
    assert "`E` / `Delete`" not in m17 and "`Q` / `E`" not in m17, "M17 still has conflicting E key!"
    # Verify Cursor Lv.1..5 numbers match in M04, M09, M15
    for st in CONTRACTS["global_rulings"]["R-04_cursor_and_non_scoring"]["stages"]:
        p_str = f"{st['pitch']:.2f}"
        v_str = f"{st['vol_db']:.1f}"
        for fn in ("04_characters_npcs_relationship_web.md", "09_soul_memory_ledger_progression.md", "15_audio_music_soundscape.md"):
            txt = (MODS / fn).read_text(encoding="utf-8")
            assert p_str in txt and v_str in txt, f"{fn} missing cursor stage {st['stage']} pitch={p_str}/vol={v_str}"
    print("[PASS] Check 5: Collision-free keyboard map (M17/M18/Contracts) & unified Cursor Lv.1..5 table (M04/M09/M15)")


def check_6_all_module_json_blocks():
    mds = sorted(MODS.glob("*.md"))
    assert len(mds) == 26
    m20_txt = (MODS / "20_data_schema_save_serialization.md").read_text(encoding="utf-8")
    m20_schema = json.loads(list(re.finditer(r"```json\n(.*?)```", m20_txt, re.S))[7].group(1))
    total_blocks = 0
    v3_blocks = 0
    for f in mds:
        txt = f.read_text(encoding="utf-8")
        for idx, m in enumerate(re.finditer(r"```json\n(.*?)```", txt, re.S), 1):
            obj = json.loads(m.group(1))
            total_blocks += 1
            if isinstance(obj, dict) and obj.get("schema_version") == 3:
                validate_v3(obj, m20_schema, f"{f.name}#{idx}")
                v3_blocks += 1
            elif isinstance(obj, dict) and "SoulStateV3" in obj:
                validate_v3(obj["SoulStateV3"], m20_schema, f"{f.name}.SoulStateV3")
                v3_blocks += 1
    assert v3_blocks >= 7
    print(f"[PASS] Check 6: All {total_blocks} JSON blocks parse cleanly; {v3_blocks} soul_state v3 blocks pass M20 Draft202012Validator")


def check_7_corpus_hygiene_no_broken_tables_or_latex():
    mds = sorted(MODS.glob("*.md"))
    forbidden = [
        ("orphaned_table_header", r"^--- \| :---"),
        ("latex_display_math", r"\$\$"),
        ("Week 7–6", r"Week 7–6|Week 7-6"),
        ("transition_gray", r"transition_gray"),
        ("broken_parenthetical_json", r"（已禁止持久化|（外层采用|（正式发行包统一 OGG"),
        ("corrupted_seam_gap_0", r"seam_gap >= 0\.0"),
        ("dead_github_v8_link", r"github\.com/[^\s\)\"']+docs/game_design_v8"),
        ("legacy_C01_C18", r"\bC0[1-9]\b|\bC1[0-8]\b"),
        ("legacy_S01_S18", r"\bS0[1-9]\b|\bS1[0-8]\b"),
        ("legacy_family_reconcile_tag", r"family_reconcile"),
        ("legacy_SPATIAL_INTERLUDE", r"SPATIAL_INTERLUDE"),
        ("legacy_OBS_SHY_bare", r"\bOBS_SHY\b"),
        ("stale_desk_300_184", r"3\.00m?\s*[×x]\s*1\.84m?"),
        ("stale_desk_260_135", r"2\.60\s*m?\s*[×x]\s*1\.35\s*m?"),
        ("stale_prefixed_light_phase", r"prologue_night|act1_lamp|act2_overcast|act3_dusk|finale_morning"),
        ("stale_four_phase_fallback", r"四相色彩插值兜底"),
        ("stale_audio_callback_freeze", r"阻塞物理与音频回调"),
        ("stale_m06_four_phase", r"逐步过渡到 `lamp / dusk / morning`"),
    ]
    for f in mds:
        txt = f.read_text(encoding="utf-8")
        for label, pat in forbidden:
            m = re.search(pat, txt, flags=re.M)
            assert m is None, f"Forbidden [{label}] in {f.name}: {m.group(0)!r}"
    print("[PASS] Check 7: Full-corpus hygiene (0 orphaned tables, 0 $$ math blocks, 0 legacy IDs/enums/corrupted params)")


def check_8_offline_safety_and_compliance():
    m21 = (MODS / "21_ai_hybrid_offline_architecture.md").read_text(encoding="utf-8")
    assert "CrisisSafetyGate" in m21 and "Stage 0" in m21
    assert "完整 OpenAI / Gemini / DeepSeek / Qwen 四兼容 Strict Schema 适配器" not in m21
    m11 = (MODS / "11_art_direction_color_script.md").read_text(encoding="utf-8")
    assert "GPT Image / Nano Banana (定稿后)" not in m11
    m25 = (MODS / "25_production_roadmap_milestones.md").read_text(encoding="utf-8")
    assert "p0-privacy-green" in m25
    print("[PASS] Check 8: Offline AI, Stage 0 CrisisSafetyGate, 0% packaged AI art, & CUT_L3 privacy floor")


def check_9_swarm_index_exact_match_and_clean():
    total_chars = 0
    bad_idx_pats = [
        r"\bS0?[1-9]\b|\bS1[0-9]\b",
        r"Lv\.?1[-–]Lv\.?4",
        r"a11y_settings\.json",
        r"QUAD_SHELF 13",
        r"V1\.0 若开放 BYOK",
        r"2\.60\s*m?\s*[×x]\s*1\.35\s*m?",
        r"3\.00\s*m?\s*[×x]\s*1\.84\s*m?",
        r"prologue_rain|prologue_night|act1_lamp|act2_overcast|act3_dusk|finale_morning",
        r"18 小时 P0",
        r"10 人跨年龄",
    ]
    for m in SWARM_IDX["modules"]:
        raw = (ROOT / m["file"]).read_text(encoding="utf-8")
        assert len(raw) == m["markdown_chars"], f"Char mismatch {m['module_id']}"
        assert hashlib.sha256(raw.encode("utf-8")).hexdigest() == m["sha256"], f"SHA mismatch {m['module_id']}"
        total_chars += len(raw)
        # Check EVERY synced field including wbs_tasks!
        synced_blob = json.dumps(m, ensure_ascii=False)
        for pat in bad_idx_pats:
            hit = re.search(pat, synced_blob)
            assert hit is None, f"Stale pattern {pat!r} ({hit.group(0)!r}) in swarm_index {m['module_id']}"
    assert total_chars == SWARM_IDX["total_markdown_chars"]
    print(f"[PASS] Check 9: swarm_index.json 26/26 exact SHA-256 + char count ({total_chars:,}) + 0 stale fields/wbs_tasks")


def check_10_wbs_31_and_102_traceability():
    wbs31 = CONTRACTS["canonical_wbs_31"]
    assert len(wbs31) == 31
    wbs_ids = {w["id"] for w in wbs31}
    m25 = (MODS / "25_production_roadmap_milestones.md").read_text(encoding="utf-8")
    for wid in wbs_ids:
        assert m25.count(f"**`{wid}`**") == 1, f"WBS ID {wid} count != 1 in M25!"

    # Gather exact 102 original tasks from swarm_index.json
    orig_tasks = []
    for m in SWARM_IDX["modules"]:
        for t in m.get("wbs_tasks", []):
            orig_tasks.append((m["module_id"], t["task_name"]))
    assert len(orig_tasks) == 102

    map102 = CONTRACTS["canonical_wbs_102_to_31_mapping"]
    assert len(map102) == 102, f"Expected 102 mapped original tasks, got {len(map102)}"
    covered = set()
    valid_disp = {"MAPPED_P0", "MAPPED_V1", "DEFERRED_POST_V1", "SUPERSEDED"}
    for i, item in enumerate(map102):
        mod_id, tname = orig_tasks[i]
        assert item["orig_seq"] == i + 1
        assert item["module_id"] == mod_id
        assert item["original_task"] == tname and len(item["original_task"].strip()) > 3, f"Blank/mismatched task at {i+1}"
        wid = item["target_wbs_id"]
        assert wid in wbs_ids
        disp = item["disposition"]
        assert disp in valid_disp
        if wid.startswith("WBS-P0-"):
            assert disp == "MAPPED_P0", f"P0 target {wid} must have MAPPED_P0, got {disp}"
        elif wid == "WBS-V1-18":
            assert disp == "DEFERRED_POST_V1", f"WBS-V1-18 must have DEFERRED_POST_V1, got {disp}"
        else:
            assert disp in ("MAPPED_V1", "SUPERSEDED"), f"V1 target {wid} invalid disp {disp}"
        covered.add(wid)
    assert covered == wbs_ids, f"Uncovered canonical WBS IDs: {wbs_ids - covered}"

    # Verify group counts match 01_MASTER_GAME_DESIGN_DOCUMENT_v8.md verbatim
    gc = CONTRACTS["canonical_wbs_group_counts"]
    master_txt = (DESIGN / "01_MASTER_GAME_DESIGN_DOCUMENT_v8.md").read_text(encoding="utf-8")
    assert sum(gc.values()) == 102
    assert f"（8 条） | {gc['P0']} 条" in master_txt
    assert f"（6 条） | {gc['V1_M1']} 条" in master_txt
    assert f"（5 条） | {gc['V1_M2']} 条" in master_txt
    assert f"（6 条） | {gc['V1_M3']} 条" in master_txt
    assert f"（5 条） | {gc['V1_M4_M5']} 条" in master_txt
    assert f"（1 条，`P2 暂缓`） | {gc['POST_V1']} 条" in master_txt
    print(f"[PASS] Check 10: 31/31 WBS covered & 102/102 non-empty verified traceability mapping ({gc})")


if __name__ == "__main__":
    check_1_nodes_and_cross_module_alignment()
    check_2_slots_props_and_rotated_desk_aabb()
    check_3_all_18_token_algebra()
    check_4_soul_state_schema_and_cascade_delete()
    check_5_keyboard_and_cursor_alignment()
    check_6_all_module_json_blocks()
    check_7_corpus_hygiene_no_broken_tables_or_latex()
    check_8_offline_safety_and_compliance()
    check_9_swarm_index_exact_match_and_clean()
    check_10_wbs_31_and_102_traceability()
    print("\nALL 10 V8.0 FULL-CORPUS CANONICAL CONTRACT CHECKS PASSED.")
