#!/usr/bin/env python3
"""validate_v8_data.py - M20 section 7 static gate (checks 1-8) for 《字不听话》 v8.

Usage:  python3 tools/validate_v8_data.py [--json] [--project DIR] [--allow-missing]
Exit 0 = all checks pass; exit 1 = any error (or missing table unless --allow-missing).
"""
import argparse
import itertools
import json
import re
import sys
from pathlib import Path

TABLES = {
    "chapters": "chapters.json",
    "levels": "levels.json",
    "phrases": "phrases_algebra.json",
    "life_packs": "life_packs.json",
    "conflict": "conflict_arcs.json",
    "props": "props_catalog.json",
    "audio": "audio_cues.json",
    "loc": "localization_zh.json",
}

GLB_SLOTS_24 = [
    "desk", "cursor_red", "enter_key", "sentence_rail", "type_block", "printer", "stamp",
    "noodle_bowl", "cat_figurine", "strawberry_box", "paper_note", "mug_warm", "soul_journal",
    "phone_facedown", "alarm_clock", "takeout_bag", "lamp", "potted_plant", "book_stack",
    "ornate_mirror", "cardboard_box", "mini_fridge", "keepsake_shelf", "window_frame",
]
NODES = [f"LVL_{i:02d}" for i in range(1, 19)] + [f"INT_{i:02d}" for i in range(1, 5)]
MAIN_NODES = NODES[:18]
VERBS = {"VERB_STRIKE", "VERB_REORDER", "VERB_WEDGE", "VERB_MARQUEE", "VERB_CORRAL", "VERB_IMPRINT"}
OBSTACLES = {"OBS_REGEN", "OBS_BOLT", "OBS_ELASTIC_SEAM", "OBS_MAGNET_CLING", "OBS_SHY_FLEE",
             "OBS_OVERWRITE", "OBS_PARTICLE_BARRIER", "OBS_ORIGAMI_FLIP"}
QUADS = ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]
LIGHTS = {"night", "lamp", "overcast", "dusk", "morning"}
ARCS = ["A", "B", "C", "D", "E", "F", "G"]
ARC_M = ARCS + ["M"]
ARC_NONE = ARCS + ["NONE"]
PACKS = ["L1", "L2", "L3", "L4", "L5", "L6"]
STATE_TYPES = {"FULL_STRIKE", "HALF_STRIKE", "HALF_STRIKE_REORDER", "FULL_KEEP", "SILENCE"}
DELIVERIES = {"sent", "withdrawn", "heated_only", "muted_and_folded", "soul_saved"}
FORBIDDEN_KEYS = {"nudge_tier", "model_inference", "hesitation_ms", "drag_back_count"}

BLACKLIST = [
    "内在小孩", "课题分离", "安全依恋", "允许自己脆弱", "不被打断的自我时间", "情感边界感建立",
    "情绪价值", "能量场",
    "你已经很棒了", "一切都会好起来的", "宇宙会偏爱你", "加油你最棒", "爱自己是终身浪漫", "宝贝辛苦了",
    "你肯定弄不好", "我什么都不配", "别念叨了", "听我的准没错", "就当可怜我",
]
RECONCILE_WORDS = ["和解", "原谅他们", "原谅父母", "原谅爸妈", "回家看看", "主动联系爸妈", "主动联系父母",
                   "跟爸妈道歉", "给爸妈打电话", "重归于好", "冰释前嫌"]
CHILD_WORDS = ["孩子", "儿子", "女儿", "宝宝", "娃", "小朋友", "闺女"]

CJK_RE = re.compile(r"[^\x00-\x7f]")
AUDIO_EXT = (".ogg", ".wav", ".mp3", ".flac", ".opus", ".m4a", ".aac")
PUNCT = "，。！？、；：,.!?;:…"


class Report:
    def __init__(self):
        self.errors, self.warnings, self.skipped = [], [], []
        self.checks = {}

    def err(self, check, msg):
        self.errors.append({"check": check, "msg": msg})
        self.checks.setdefault(check, {"errors": 0})["errors"] += 1

    def warn(self, check, msg):
        self.warnings.append({"check": check, "msg": msg})

    def skip(self, check, why):
        self.skipped.append({"check": check, "why": why})

    def touch(self, check):
        self.checks.setdefault(check, {"errors": 0})


def walk_strings(o, path="", skip_keys=()):
    if isinstance(o, str):
        yield path, o
    elif isinstance(o, dict):
        for k, v in o.items():
            if k in skip_keys:
                continue
            yield from walk_strings(v, f"{path}.{k}", skip_keys)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            yield from walk_strings(v, f"{path}[{i}]", skip_keys)


def walk_keys(o):
    if isinstance(o, dict):
        for k, v in o.items():
            yield k
            yield from walk_keys(v)
    elif isinstance(o, list):
        for v in o:
            yield from walk_keys(v)


def build_tokens(tokens, keep_indices, insert_pos, insert_text):
    kept = [tokens[i] for i in keep_indices]
    if insert_text:
        pos = len(kept) if insert_pos is None else insert_pos
        kept.insert(pos, insert_text)
    return "".join(kept)


def route_arc(t1, t2):
    if t1 == "NONE" and t2 == "NONE":
        return ("MIXED", "B", "E")
    if t1 == "NONE":
        return ("SINGLE", t2)
    if t2 == "NONE":
        return ("SINGLE", t1)
    if t1 == t2:
        return ("SINGLE", t1)
    return ("MIXED", t1, t2)


def c1_schema(rep, T):
    c = "1_schema"
    rep.touch(c)
    req_top = {
        "chapters": {"schema_version", "chapters"},
        "levels": {"schema_version", "levels"},
        "phrases": {"schema_version", "scenes"},
        "life_packs": {"schema_version", "life_packs"},
        "conflict": {"schema_version", "conflict_arcs", "silent_matrix_64"},
        "props": {"schema_version", "glb_slots", "props"},
        "audio": {"version", "sfx", "ambience"},
        "loc": {"schema_version", "strings"},
    }
    for name, req in req_top.items():
        d = T.get(name)
        if d is None:
            continue
        if not isinstance(d, dict):
            rep.err(c, f"{name}: root must be object")
            continue
        for k in sorted(req - set(d)):
            rep.err(c, f"{name}: missing required key '{k}'")

    if T.get("chapters"):
        for i, r in enumerate(T["chapters"].get("chapters", [])):
            if not isinstance(r, dict):
                rep.err(c, f"chapters[{i}] not object")
                continue
            for k in ("act", "chapter_id", "title", "day_start", "day_end", "primary_light_phase", "node_ids"):
                if k not in r:
                    rep.err(c, f"chapters[{i}] missing '{k}'")
            if r.get("primary_light_phase") not in LIGHTS:
                rep.err(c, f"chapters[{i}].primary_light_phase '{r.get('primary_light_phase')}' invalid")

    if T.get("levels"):
        for i, r in enumerate(T["levels"].get("levels", [])):
            w = f"levels[{i}]"
            if not isinstance(r, dict):
                rep.err(c, f"{w} not object")
                continue
            for k in ("node_id", "node_type", "day", "light_phase", "quadrants", "verbs", "obstacles"):
                if k not in r:
                    rep.err(c, f"{w} missing '{k}'")
            if r.get("node_id") not in NODES:
                rep.err(c, f"{w}.node_id '{r.get('node_id')}' invalid")
            if r.get("node_type") not in ("MAIN_PUZZLE", "INTERLUDE"):
                rep.err(c, f"{w}.node_type '{r.get('node_type')}' invalid")
            if r.get("light_phase") not in LIGHTS:
                rep.err(c, f"{w}.light_phase '{r.get('light_phase')}' invalid")
            for q in r.get("quadrants", []) or []:
                if q not in QUADS:
                    rep.err(c, f"{w}.quadrants unknown '{q}'")
            for v in r.get("verbs", []) or []:
                if v not in VERBS:
                    rep.err(c, f"{w}.verbs unknown '{v}'")
            for o in r.get("obstacles", []) or []:
                if o not in OBSTACLES:
                    rep.err(c, f"{w}.obstacles unknown '{o}'")

    if T.get("phrases"):
        for i, s in enumerate(T["phrases"].get("scenes", [])):
            w = f"phrases.scenes[{i}]"
            if not isinstance(s, dict):
                rep.err(c, f"{w} not object")
                continue
            for k in ("node_id", "phrase_scene_id", "tokens", "solutions"):
                if k not in s:
                    rep.err(c, f"{w} missing '{k}'")
            for j, sol in enumerate(s.get("solutions", []) or []):
                if sol.get("mode") not in STATE_TYPES:
                    rep.err(c, f"{w}.solutions[{j}].mode '{sol.get('mode')}' invalid")
                if "delivery" in sol and sol["delivery"] not in DELIVERIES:
                    rep.err(c, f"{w}.solutions[{j}].delivery '{sol['delivery']}' invalid")

    if T.get("life_packs"):
        packs = T["life_packs"].get("life_packs", {})
        if not isinstance(packs, dict) or set(packs) != set(PACKS):
            rep.err(c, f"life_packs keys {sorted(packs) if isinstance(packs, dict) else type(packs).__name__} != L1..L6")

    if T.get("props"):
        pr = T["props"]
        slots = pr.get("glb_slots", {})
        if not isinstance(slots, dict) or set(slots) != set(GLB_SLOTS_24):
            rep.err(c, f"props_catalog.glb_slots keys != 24 canonical slots")
        props = pr.get("props", {})
        if isinstance(props, dict):
            for pid, p in props.items():
                if not pid.startswith("prop_"):
                    rep.err(c, f"props['{pid}'] must start with prop_")
                if p.get("glb_slot") not in GLB_SLOTS_24:
                    rep.err(c, f"props['{pid}'].glb_slot '{p.get('glb_slot')}' not in 24 slots")
                if p.get("quadrant") not in QUADS:
                    rep.err(c, f"props['{pid}'].quadrant '{p.get('quadrant')}' invalid")
                if isinstance(p.get("states"), list) and p.get("neutral_state") not in p["states"]:
                    rep.err(c, f"props['{pid}'].neutral_state not in states")


def c2_fk(rep, T, root, audio_paths):
    c = "2_foreign_keys"
    rep.touch(c)
    ch, lv, ph, au, pr = (T.get(k) for k in ("chapters", "levels", "phrases", "audio", "props"))

    lv_map = {r.get("node_id"): r for r in lv.get("levels", [])} if lv else {}
    if ch and lv:
        seen_nodes = set()
        for r in ch.get("chapters", []):
            for nid in r.get("node_ids", []) or []:
                seen_nodes.add(nid)
                if nid not in lv_map:
                    rep.err(c, f"chapters node_id '{nid}' not in levels")
        if seen_nodes != set(NODES):
            rep.err(c, f"chapters node_ids missing {sorted(set(NODES) - seen_nodes)}")
    elif ch:
        rep.skip(c, "chapters->levels: levels.json missing")

    if lv and ph:
        ph_nodes = {s.get("node_id") for s in ph.get("scenes", [])}
        for nid, r in lv_map.items():
            if r.get("node_type") == "MAIN_PUZZLE" and nid not in ph_nodes:
                rep.err(c, f"levels MAIN_PUZZLE '{nid}' has no scene in phrases_algebra")
    elif lv:
        rep.skip(c, "levels->phrases: phrases_algebra.json missing")

    if lv and pr:
        pids = set(pr.get("props", {}))
        for nid, r in lv_map.items():
            for pid in r.get("bound_props", []) or []:
                if pid not in pids:
                    rep.err(c, f"levels '{nid}' bound_prop '{pid}' not in props_catalog")
    elif lv:
        rep.skip(c, "levels->props: props_catalog.json missing")

    if lv and au:
        amb = set(au.get("ambience", {}))
        sfx = set(au.get("sfx", {})) | set(au.get("legacy_aliases", {})) | amb
        for nid, r in lv_map.items():
            if r.get("light_phase") not in amb:
                rep.err(c, f"levels '{nid}' light_phase '{r.get('light_phase')}' not in audio_cues.ambience")
            for cid in r.get("audio_cue_ids", []) or []:
                if cid not in sfx:
                    rep.err(c, f"levels '{nid}' audio_cue_id '{cid}' not in audio_cues")
    elif lv:
        rep.skip(c, "levels->audio: audio_cues.json missing")

    for p in sorted(audio_paths):
        if not (root / p[len("res://"):]).exists():
            rep.err(c, f"audio path missing on disk: {p}")


def check_glb_slots(rep, root):
    c = "glb_slots_24"
    rep.touch(c)
    d = root / "assets" / "models"
    missing = [s for s in GLB_SLOTS_24 if not (d / f"{s}.glb").exists()]
    rep.checks[c]["present"] = len(GLB_SLOTS_24) - len(missing)
    if missing:
        rep.err(c, f"{len(missing)}/24 GLB slots missing in assets/models: {', '.join(missing)}")


def c3_calendar(rep, T):
    c = "3_calendar_quadrants"
    rep.touch(c)
    lv, pr = T.get("levels"), T.get("props")
    if lv:
        rows = lv.get("levels", [])
        ids = [r.get("node_id") for r in rows]
        if set(ids) != set(NODES) or len(ids) != len(set(ids)):
            rep.err(c, f"levels must have exact 22 nodes; missing={sorted(set(NODES)-set(ids))}")
        main = sorted([r for r in rows if r.get("node_id") in MAIN_NODES], key=lambda r: r["node_id"])
        days = [r.get("day") for r in main]
        for a, b, ra in zip(days, days[1:], main):
            if isinstance(a, int) and isinstance(b, int) and a > b:
                rep.err(c, f"main days not monotonic at {ra['node_id']}: {a}>{b}")
        all_days = {r.get("day") for r in rows if isinstance(r.get("day"), int)}
        miss_days = sorted(set(range(1, 26)) - all_days)
        if miss_days:
            rep.warn(c, f"calendar days not covered by any node: {miss_days}")
    else:
        rep.skip(c, "calendar: levels.json missing")
    if pr:
        props = pr.get("props", {})
        for q in QUADS:
            if not any(p.get("quadrant") == q for p in props.values()):
                rep.err(c, f"quadrant {q} has no prop in props_catalog")
    else:
        rep.skip(c, "quadrants: props_catalog.json missing")


def c4_algebra(rep, T):
    c = "4_token_algebra"
    rep.touch(c)
    ph = T.get("phrases")
    if not ph:
        rep.skip(c, "phrases_algebra.json missing")
        return
    scenes = ph.get("scenes", [])
    covered = set()
    for s in scenes:
        sid, toks = s.get("phrase_scene_id"), s.get("tokens", [])
        covered.add(s.get("node_id"))
        modes = set()
        for j, sol in enumerate(s.get("solutions", []) or []):
            modes.add(sol.get("mode"))
            ki = sol.get("keep_indices", [])
            if not (isinstance(ki, list) and all(isinstance(i, int) and 0 <= i < len(toks) for i in ki)):
                rep.err(c, f"{sid}.solutions[{j}]: keep_indices out of range {ki}")
                continue
            ip = sol.get("insert_pos")
            if sol.get("insert_text") and ip is not None and not (0 <= ip <= len(ki)):
                rep.err(c, f"{sid}.solutions[{j}]: insert_pos {ip} out of range 0..{len(ki)}")
                continue
            got = build_tokens(toks, ki, ip, sol.get("insert_text", ""))
            exp = sol.get("expected_text", "")
            if got != exp:
                rep.err(c, f"{sid}.solutions[{j}]: Build()='{got}' != expected_text='{exp}'")
            if isinstance(exp, str) and exp:
                if exp[0] in PUNCT:
                    rep.err(c, f"{sid}.solutions[{j}]: sentence starts with punctuation '{exp}'")
                if re.search(r"[，。！？、；：]{2,}", exp):
                    rep.err(c, f"{sid}.solutions[{j}]: double punctuation in '{exp}'")
        if isinstance(s.get("silence_outcome"), dict) and s["silence_outcome"].get("mode") == "SILENCE":
            modes.add("SILENCE")
        if s.get("node_id") in MAIN_NODES:
            if "FULL_STRIKE" not in modes or "FULL_KEEP" not in modes or "SILENCE" not in modes:
                rep.err(c, f"{sid}: missing required outcome mode(s) in {sorted(modes)}")
            if not ("HALF_STRIKE" in modes or "HALF_STRIKE_REORDER" in modes):
                rep.err(c, f"{sid}: missing HALF_STRIKE / HALF_STRIKE_REORDER")
    miss = sorted(set(MAIN_NODES) - covered)
    if miss:
        rep.err(c, f"phrases_algebra missing main nodes: {miss}")


def c5_routing(rep, T):
    c = "5_routing_64"
    rep.touch(c)
    cf = T.get("conflict")
    if not cf:
        rep.skip(c, "conflict_arcs.json missing")
        return
    arcs = {a.get("arc_id"): a for a in cf.get("conflict_arcs", []) if isinstance(a, dict)}
    for a in ARC_M:
        if a not in arcs:
            rep.err(c, f"conflict_arcs missing arc '{a}'")
    # 64-cell (A..G, NONE) x (A..G, NONE) pure routing determinism
    seen = set()
    for t1, t2 in itertools.product(ARC_NONE, ARC_NONE):
        r = route_arc(t1, t2)
        seen.add((t1, t2))
        if r[0] == "SINGLE" and r[1] not in arcs:
            rep.err(c, f"({t1},{t2}) -> SINGLE({r[1]}) undefined")
        if r[0] == "MIXED" and "M" not in arcs:
            rep.err(c, f"({t1},{t2}) -> MIXED but arc 'M' undefined")
    if len(seen) != 64:
        rep.err(c, f"pure routing grid {len(seen)} != 64")
    # Also verify silent_matrix_64 table
    mat = cf.get("silent_matrix_64", [])
    if len(mat) != 64:
        rep.err(c, f"silent_matrix_64 has {len(mat)} entries, expected 64")
    by_id = {m.get("cell_id"): m for m in mat if isinstance(m, dict)}
    pairs = {(m.get("life_pack"), m.get("conflict_arc")) for m in mat if isinstance(m, dict)}
    for p, a in itertools.product(PACKS, ARC_M):
        if (p, a) not in pairs:
            rep.err(c, f"silent_matrix_64 missing base cell ({p}, {a})")
    for m in mat:
        fb = m.get("fallback_cell_id")
        if fb not in by_id:
            rep.err(c, f"silent_matrix_64 '{m.get('cell_id')}' dangling fallback_cell_id '{fb}'")
        elif by_id[fb].get("reconcile_safe") is not True:
            rep.err(c, f"silent_matrix_64 '{m.get('cell_id')}' fallback '{fb}' is not reconcile_safe")


def c6_blacklist(rep, T):
    c = "6_blacklist_safety"
    rep.touch(c)
    for name in ("phrases", "life_packs", "loc", "conflict"):
        d = T.get(name)
        if d is None:
            rep.skip(c, f"blacklist: {TABLES[name]} missing")
            continue
        for p, s in walk_strings(d, skip_keys=("anti_preach_blacklist",)):
            for w in BLACKLIST:
                if w in s:
                    rep.err(c, f"{TABLES[name]}{p}: blacklist word '{w}'")
    ph = T.get("phrases")
    if ph:
        for s in ph.get("scenes", []):
            if s.get("reconcile_safe") is True:
                txt = "".join(s.get("tokens", []))
                for w in RECONCILE_WORDS:
                    if w in txt:
                        rep.err(c, f"{s.get('phrase_scene_id')}: reconcile_safe scene contains '{w}'")
    lp = T.get("life_packs")
    if lp:
        for pid, pack in (lp.get("life_packs") or {}).items():
            for v in pack.get("echo_variants", []) or []:
                if v.get("unlocks_child") is not True:
                    txt = str(v.get("echo_text_zh", ""))
                    for w in CHILD_WORDS:
                        if w in txt:
                            rep.err(c, f"life_packs {pid}/{v.get('variant_id')}: child word '{w}' without unlocks_child")


def c7_font(rep, T, root):
    c = "7_font_coverage"
    rep.touch(c)
    font = root / "assets" / "fonts" / "PaperDesk.ttf"
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        rep.err(c, "fontTools not installed")
        return
    if not font.exists():
        rep.err(c, f"{font} missing")
        return
    cmap = set(TTFont(str(font)).getBestCmap())
    miss = {}
    for name, d in T.items():
        if d is None:
            continue
        for p, s in walk_strings(d):
            for ch in set(CJK_RE.findall(s)):
                if ord(ch) not in cmap and not ch.isspace():
                    miss.setdefault(ch, f"{TABLES[name]}{p}")
    rep.checks[c]["missing_glyphs"] = len(miss)
    if miss:
        sample = ", ".join(f"'{ch}'(U+{ord(ch):04X}@{w})" for ch, w in sorted(miss.items())[:10])
        rep.err(c, f"{len(miss)} glyphs missing from PaperDesk.ttf cmap; first 10: {sample}")


def c8_save_keys(rep, root):
    c = "8_forbidden_save_keys"
    rep.touch(c)
    has_fixture = False
    for sub in ("tests", "data"):
        base = root / sub
        if not base.exists():
            continue
        for f in sorted(base.rglob("*.json")):
            if sub == "tests":
                has_fixture = True
            try:
                d = json.loads(f.read_text(encoding="utf-8"))
            except Exception as e:
                rep.err(c, f"{f.relative_to(root)}: invalid JSON ({e})")
                continue
            for k in sorted(set(walk_keys(d)) & FORBIDDEN_KEYS):
                rep.err(c, f"{f.relative_to(root)}: forbidden save key '{k}'")
    if not has_fixture:
        rep.warn(c, "no save *.json fixtures under tests/ yet; data/*.json scanned")


def gather_audio(rep, au):
    c = "2_foreign_keys"
    out = set()
    if not au:
        return out
    for p, s in walk_strings(au):
        low = s.lower()
        if low.startswith("res://") and low.endswith(AUDIO_EXT):
            if not low.endswith(".ogg"):
                rep.err(c, f"audio_cues{p}: non-OGG audio path '{s}'")
            out.add(s)
        elif low.endswith(AUDIO_EXT) and not low.startswith("res://"):
            rep.err(c, f"audio_cues{p}: audio path must be res://...ogg, got '{s}'")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", default=str(Path(__file__).resolve().parent.parent))
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--allow-missing", action="store_true")
    a = ap.parse_args()
    root = Path(a.project)
    rep = Report()
    T = {}
    for name, fn in TABLES.items():
        p = root / "data" / fn
        if not p.exists():
            (rep.warn if a.allow_missing else rep.err)("0_tables_present", f"missing table {fn}")
            rep.touch("0_tables_present")
            T[name] = None
            continue
        try:
            T[name] = json.loads(p.read_text(encoding="utf-8"))
        except Exception as e:
            rep.err("1_schema", f"{fn}: invalid JSON ({e})")
            T[name] = None

    audio_paths = gather_audio(rep, T.get("audio"))
    c1_schema(rep, T)
    c2_fk(rep, T, root, audio_paths)
    check_glb_slots(rep, root)
    c3_calendar(rep, T)
    c4_algebra(rep, T)
    c5_routing(rep, T)
    c6_blacklist(rep, T)
    c7_font(rep, T, root)
    c8_save_keys(rep, root)

    ok = not rep.errors
    out = {"ok": ok, "error_count": len(rep.errors), "warning_count": len(rep.warnings),
           "tables_loaded": [k for k, v in T.items() if v is not None],
           "tables_missing": [TABLES[k] for k, v in T.items() if v is None],
           "checks": rep.checks, "errors": rep.errors, "warnings": rep.warnings, "skipped": rep.skipped}
    if a.json:
        print(json.dumps(out, ensure_ascii=False, indent=2))
    else:
        print(f"validate_v8_data: tables loaded {len(out['tables_loaded'])}/8; missing: {out['tables_missing'] or 'none'}")
        for e in rep.errors:
            print(f"  ERROR [{e['check']}] {e['msg']}")
        for w in rep.warnings:
            print(f"  warn  [{w['check']}] {w['msg']}")
        for s in rep.skipped:
            print(f"  skip  [{s['check']}] {s['why']}")
        print("RESULT:", "PASS" if ok else f"FAIL ({len(rep.errors)} errors)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
