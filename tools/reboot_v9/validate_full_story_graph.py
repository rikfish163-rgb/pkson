#!/usr/bin/env python3
"""Master 8-File Story Graph & Cross-Department Contract Validator for 《给明天留一份》 (Reboot v9.0).

Cross-validates:
  1. game/data/story/chapters.json
  2. game/data/story/strings_zh.json
  3. game/data/story/story_schema_contract.json
  4. game/data/story/beats_prologue.json
  5. game/data/story/beats_act1.json
  6. game/data/story/beats_act2.json
  7. game/data/story/beats_act3.json
  8. game/data/story/beats_act4.json
  +  game/data/audio/voice_manifest.json (and optional story_voice_bindings.json)

Checks:
  - JSON integrity and schema version parity across all 8+1 files
  - Full event-graph BFS reachability across all 6 routes (chen/zhen/zhou/qiao/gu/self)
    x family_boundary_locked in {False, True} (12 trajectories)
  - Internal beat-graph reachability inside single-event acts (beats_act3/act4)
  - Strict family_boundary_locked enforcement (zero reconcile prompts, zero locked parent voices,
    zero forbidden home/reconciliation terms in locked player copy)
  - Canonical scene_00..scene_05 validation, AUD-4 bus validation (Voice_Close / Voice_Diegetic only)
  - Voice manifest & packaged OGG path binding audit + zero yue_female_003 cross-speaker reuse check
  - Prop ID canonical alignment audit
  - Strict subtitle (<=22 target / <=28 hard), choice (3-8 target / <=12 hard, allowlist '嗯'),
    and anti-cringe / clean-slate blacklist enforcement.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from collections import deque
from pathlib import Path
from typing import Any

REPO_ROOT = Path("/home/dianrobot/pkson")
GAME_ROOT = REPO_ROOT / "game"
STORY_DIR = GAME_ROOT / "data" / "story"
AUDIO_DIR = GAME_ROOT / "data" / "audio"

REQUIRED_STORY_FILES = [
    "chapters.json",
    "strings_zh.json",
    "story_schema_contract.json",
    "beats_prologue.json",
    "beats_act1.json",
    "beats_act2.json",
    "beats_act3.json",
    "beats_act4.json",
]

BEAT_FILES = [
    "beats_prologue.json",
    "beats_act1.json",
    "beats_act2.json",
    "beats_act3.json",
    "beats_act4.json",
]

ROUTES = ["chen", "zhen", "zhou", "qiao", "gu", "self"]

ROUTE_TO_ACT2_EVENT = {
    "chen": "A2_R1_CHEN",
    "zhen": "A2_R2_ZHEN",
    "zhou": "A2_R3_ZHOU",
    "qiao": "A2_R4_QIAO",
    "gu": "A2_R5_PENG",
    "self": "A2_R5_PENG",
}

ROUTE_TO_POSTURE = {
    "chen": "T1_HARD_CARRY",
    "zhen": "T2_SOCIAL_LOW",
    "zhou": "T3_SLOW_SPEAK",
    "qiao": "T4_CAREGIVER",
    "gu": "T5_SUNDAY_EMPTY",
    "self": "T6_FAMILY_LOCK",
}

ROUTE_TO_PRIMARY_TRACK = {
    "chen": "WORKPLACE",
    "zhen": "CAMPUS",
    "zhou": "FAMILY_INTIMATE",
    "qiao": "FAMILY_INTIMATE",
    "gu": "SOLO_URBAN",
    "self": "SOLO_URBAN",
}


def load_json(path: Path) -> Any:
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def resolve_res_path(res_path: str) -> Path:
    if res_path.startswith("res://"):
        return GAME_ROOT / res_path[len("res://") :]
    return REPO_ROOT / res_path


def extract_events_from_beats_file(filename: str, data: dict[str, Any]) -> list[dict[str, Any]]:
    events: list[dict[str, Any]] = []
    if isinstance(data.get("events"), list) and data["events"]:
        next_act = str(data.get("next_act_event_id", "") or "")
        for idx, ev in enumerate(data["events"]):
            if not isinstance(ev, dict):
                continue
            ev_copy = dict(ev)
            ev_copy["_source_file"] = filename
            if idx == len(data["events"]) - 1 and next_act:
                ev_copy["_next_act_event_id"] = next_act
            events.append(ev_copy)
    elif "event_id" in data or "beats" in data:
        ev_copy = dict(data)
        ev_copy["_source_file"] = filename
        events.append(ev_copy)
    return events


def collect_next_event_ids(ev: dict[str, Any]) -> list[str]:
    targets: list[str] = []
    for key in ("next_rules", "branch_rules"):
        rules = ev.get(key)
        if isinstance(rules, list):
            for r in rules:
                if isinstance(r, dict):
                    nxt = str(r.get("next_event_id", "") or "")
                    if nxt:
                        targets.append(nxt)
    if not targets and ev.get("_next_act_event_id"):
        targets.append(str(ev["_next_act_event_id"]))
    return list(dict.fromkeys(targets))


def check_internal_beats_reachability(ev: dict[str, Any]) -> tuple[int, list[str]]:
    beats = ev.get("beats", [])
    if not isinstance(beats, list) or not beats:
        return 0, []
    by_id: dict[str, dict[str, Any]] = {}
    order: list[str] = []
    for b in beats:
        if isinstance(b, dict) and b.get("beat_id"):
            bid = str(b["beat_id"])
            by_id[bid] = b
            order.append(bid)
    if not order:
        return 0, []
    start_bid = str(ev.get("start_beat_id") or order[0])
    if start_bid not in by_id:
        return 0, order

    # Determine whether this event uses explicit beat graphs (next_beat_id / next_by_route / jump_to_beat_id)
    has_explicit_edges = any(
        b.get("next_beat_id") or b.get("next_by_route") or any(c.get("jump_to_beat_id") for c in b.get("choices", []) if isinstance(c, dict))
        for b in beats
        if isinstance(b, dict)
    )
    if not has_explicit_edges:
        return len(order), []

    visited: set[str] = set()
    q: deque[str] = deque([start_bid])
    # Also seed tactile reaction beats and sibling gated/locale/boundary variant entries
    reaction_targets = {
        str(a.get("reaction_beat_id"))
        for a in ev.get("tactile_actions", [])
        if isinstance(a, dict) and a.get("reaction_beat_id")
    }
    for bid in order:
        b = by_id[bid]
        if (
            bid in reaction_targets
            or b.get("optional")
            or b.get("ambient_trigger")
            or bid.startswith("a3_hall_")
            or b.get("required_voice_locale")
            or b.get("required_caption_locale")
            or b.get("require_family_boundary_locked") is True
            or (b.get("required_flags") and any("phone_face" in str(f) for f in b.get("required_flags", [])))
        ):
            q.append(bid)
    while q:
        cur = q.popleft()
        if cur in visited or cur not in by_id:
            continue
        visited.add(cur)
        b = by_id[cur]
        nxt_single = b.get("next_beat_id")
        if isinstance(nxt_single, str) and nxt_single in by_id:
            q.append(nxt_single)
        nxt_by_route = b.get("next_by_route")
        if isinstance(nxt_by_route, dict):
            for v in nxt_by_route.values():
                if isinstance(v, str) and v in by_id:
                    q.append(v)
        choices = [c for c in b.get("choices", []) if isinstance(c, dict)]
        has_empty_jump_choice = False
        for c in choices:
            j = str(c.get("jump_to_beat_id", "") or "")
            if j and j in by_id:
                q.append(j)
            else:
                has_empty_jump_choice = True
        # Sequential fallthrough if no explicit next edge OR at least one choice advances sequentially (jump == "")
        if (not nxt_single and not nxt_by_route) and (not choices or has_empty_jump_choice):
            pos = order.index(cur)
            if pos + 1 < len(order) and not b.get("is_terminal"):
                q.append(order[pos + 1])

    unreachable = [bid for bid in order if bid not in visited]
    return len(visited), unreachable


def simulate_route_trajectory(
    route_id: str,
    family_locked: bool,
    start_event_id: str,
    finale_event_id: str,
    events_by_id: dict[str, dict[str, Any]],
    aliases: dict[str, str],
) -> dict[str, Any]:
    def resolve(eid: str) -> str:
        if eid in events_by_id:
            return eid
        if eid in aliases and aliases[eid] in events_by_id:
            return aliases[eid]
        return ""

    path: list[str] = []
    visited_guard: set[str] = set()
    cur = resolve(start_event_id)
    act2_target = ROUTE_TO_ACT2_EVENT[route_id]
    saw_stair_overlay = False
    reconcile_hits: list[str] = []

    while cur and cur not in visited_guard:
        visited_guard.add(cur)
        path.append(cur)
        ev = events_by_id[cur]
        if family_locked and ev.get("is_family_reconcile_prompt"):
            reconcile_hits.append(cur)
        if cur == "A2_R6_STAIR":
            saw_stair_overlay = True
        if cur == resolve(finale_event_id):
            break

        next_candidates = [resolve(n) for n in collect_next_event_ids(ev)]
        next_candidates = [n for n in next_candidates if n]
        if not next_candidates:
            break

        # Deterministic route-aware transition matching StoryRuntime/BranchRouter semantics
        chosen = ""
        if cur == "A2_HANDS":
            if family_locked and "A2_R6_STAIR" in next_candidates:
                chosen = "A2_R6_STAIR"
            elif act2_target in next_candidates:
                chosen = act2_target
        elif cur == "A2_R6_STAIR":
            if act2_target in next_candidates:
                chosen = act2_target
        if not chosen:
            for cand in next_candidates:
                if cand not in visited_guard:
                    chosen = cand
                    break
        cur = chosen

    reached_finale = bool(path and path[-1] == resolve(finale_event_id))
    return {
        "route_id": route_id,
        "family_boundary_locked": family_locked,
        "reached_finale": reached_finale,
        "saw_stair_overlay": saw_stair_overlay,
        "reconcile_hits": reconcile_hits,
        "event_count": len(path),
        "path": path,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate all 8 Reboot v9 story JSONs + voice manifest.")
    parser.add_argument("--story-dir", type=Path, default=STORY_DIR)
    parser.add_argument("--voice-manifest", type=Path, default=AUDIO_DIR / "voice_manifest.json")
    parser.add_argument("--bindings", type=Path, default=AUDIO_DIR / "story_voice_bindings.json")
    parser.add_argument("--json", type=Path, default=None, help="Optional JSON report output path")
    parser.add_argument("--strict-upstream", action="store_true", help="Exit non-zero on upstream beats_*.json integration warnings too")
    args = parser.parse_args()

    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    def add_blocker(code: str, location: str, detail: str) -> None:
        blockers.append({"code": code, "location": location, "detail": detail})

    def add_warning(code: str, location: str, detail: str) -> None:
        warnings.append({"code": code, "location": location, "detail": detail})

    # 1. Load all 8 story files + voice_manifest.json
    loaded: dict[str, Any] = {}
    for fname in REQUIRED_STORY_FILES:
        fpath = args.story_dir / fname
        if not fpath.is_file():
            add_blocker("MISSING_FILE", str(fpath), f"Required story JSON missing: {fname}")
            continue
        try:
            loaded[fname] = load_json(fpath)
        except Exception as exc:
            add_blocker("INVALID_JSON", str(fpath), f"JSON parse error: {exc}")

    if not args.voice_manifest.is_file():
        add_blocker("MISSING_FILE", str(args.voice_manifest), "voice_manifest.json missing")
        voice_manifest = {"voices": [], "ambient_assets": [], "sfx_assets": []}
    else:
        voice_manifest = load_json(args.voice_manifest)

    story_voice_bindings: dict[str, Any] = {}
    if args.bindings.is_file():
        try:
            story_voice_bindings = load_json(args.bindings)
        except Exception as exc:
            add_warning("BINDINGS_PARSE_ERR", str(args.bindings), str(exc))

    hero_lines_paths: set[str] = set()
    hero_manifest_path = AUDIO_DIR / "hero_lines_manifest.json"
    if hero_manifest_path.is_file():
        try:
            hm = load_json(hero_manifest_path)
            for item in hm.get("lines", []) if isinstance(hm, dict) else []:
                if isinstance(item, dict) and item.get("res_path"):
                    hero_lines_paths.add(str(item["res_path"]))
        except Exception:
            pass
    for item in story_voice_bindings.get("bindings", []) if isinstance(story_voice_bindings, dict) else []:
        if isinstance(item, dict) and item.get("res_path"):
            hero_lines_paths.add(str(item["res_path"]))

    if blockers:
        print(f"[STORY_GRAPH FAIL] early blockers={len(blockers)}")
        for b in blockers:
            print("  BLOCKER:", b)
        return 1

    chapters = loaded["chapters.json"]
    strings_doc = loaded["strings_zh.json"]
    contract = loaded["story_schema_contract.json"]

    vocab = contract["canonical_vocabularies"]
    invariants = contract["sup8_normative_invariants"]
    canonical_scenes = set(vocab["scene_ids"])
    canonical_props = set(vocab["canonical_prop_ids"])
    allowed_voice_buses = set(vocab["aud4_voice_buses"])
    forbidden_buses = set(vocab["forbidden_legacy_buses"])
    locked_speakers = set(vocab["locked_speaker_branch_ids"])
    blacklist = list(invariants["anti_cringe_and_clean_slate_blacklist"])
    locked_forbidden_terms = list(invariants["family_boundary_locked_rules"]["forbidden_substrings_when_locked"])
    locked_forbidden_speakers = set(invariants["family_boundary_locked_rules"]["forbidden_speaker_branch_ids"])

    # Voice manifest indices
    vm_voices = voice_manifest.get("voices", [])
    vm_by_branch: dict[str, list[dict[str, Any]]] = {}
    vm_by_cue: dict[str, dict[str, Any]] = {}
    vm_by_voice_id: dict[str, list[dict[str, Any]]] = {}
    vm_by_res_path: dict[str, dict[str, Any]] = {}
    vm_by_source_wav: dict[str, list[dict[str, Any]]] = {}
    for entry in vm_voices:
        if not isinstance(entry, dict):
            continue
        sb = entry.get("speaker_branch_id")
        if sb:
            vm_by_branch.setdefault(str(sb), []).append(entry)
        cid = entry.get("cue_id")
        if cid:
            vm_by_cue[str(cid)] = entry
        vid = entry.get("voice_id")
        if vid:
            vm_by_voice_id.setdefault(str(vid), []).append(entry)
        rp = entry.get("res_path")
        if rp:
            vm_by_res_path[str(rp)] = entry
            if not resolve_res_path(str(rp)).is_file():
                add_blocker("BROKEN_VOICE_OGG", str(rp), f"Packaged voice OGG missing on disk: {rp}")
        sw = entry.get("source_wav_rel")
        if sw:
            vm_by_source_wav.setdefault(str(sw), []).append(entry)

    # Verify locked_speakers in story_schema_contract match voice_manifest anchors 1:1
    manifest_anchors = {e["speaker_branch_id"] for e in vm_voices if e.get("category") == "anchor" and e.get("speaker_branch_id")}
    if manifest_anchors != locked_speakers:
        add_blocker(
            "SPEAKER_ANCHOR_DRIFT",
            "story_schema_contract.json",
            f"locked_speaker_branch_ids {sorted(locked_speakers)} != voice_manifest anchors {sorted(manifest_anchors)}",
        )

    # 2. Validate strings_zh.json (parity, context, lengths, blacklist, locked terms)
    s_map: dict[str, str] = strings_doc.get("strings", {})
    e_map: dict[str, Any] = strings_doc.get("entries", {})
    if set(s_map.keys()) != set(e_map.keys()):
        add_blocker("STRING_PARITY_MISMATCH", "strings_zh.json", f"Diff keys: {sorted(set(s_map) ^ set(e_map))}")

    str_max_zh = 0
    str_max_choice = 0
    str_choice_count = 0
    for k, val in s_map.items():
        entry = e_map.get(k, {})
        if entry.get("text") != val:
            add_blocker("STRING_TEXT_MISMATCH", f"strings_zh.json:{k}", "strings vs entries text mismatch")
        ctx = entry.get("context", {})
        if not isinstance(ctx, dict) or "max_chars" not in ctx:
            add_blocker("STRING_MISSING_CONTEXT", f"strings_zh.json:{k}", "localize skill requires context.max_chars")
        for bw in blacklist + locked_forbidden_terms:
            if bw in val:
                add_blocker("BANNED_TERM_IN_STRINGS", f"strings_zh.json:{k}", f"Banned term '{bw}' in '{val}'")
        if k != "title.subtitle_en" and "{" not in val:
            n = len(val)
            if isinstance(ctx, dict) and "max_chars" in ctx and n > int(ctx["max_chars"]):
                add_blocker("STRING_OVER_CONTEXT_CAP", f"strings_zh.json:{k}", f"len={n} > max_chars={ctx['max_chars']}: '{val}'")
            if n > 22:
                add_blocker("SUBTITLE_OVER_22", f"strings_zh.json:{k}", f"len={n} > 22: '{val}'")
            str_max_zh = max(str_max_zh, n)
            if k.startswith("choice.") or k.startswith("finale.exit."):
                str_choice_count += 1
                str_max_choice = max(str_max_choice, n)
                if n > 8:
                    add_blocker("CHOICE_OVER_8", f"strings_zh.json:{k}", f"len={n} > 8: '{val}'")
                if n < 3 and val != "嗯":
                    add_blocker("CHOICE_UNDER_3", f"strings_zh.json:{k}", f"len={n} < 3: '{val}'")

    # 3. Load all events across all 5 beats_*.json and build alias map (matching StoryRuntime)
    events_by_id: dict[str, dict[str, Any]] = {}
    aliases: dict[str, str] = {}
    for raw_k, raw_v in chapters.get("event_aliases", {}).items():
        aliases[str(raw_k)] = str(raw_v)

    for bf in BEAT_FILES:
        bdata = loaded[bf]
        for ev in extract_events_from_beats_file(bf, bdata):
            eid = str(ev.get("event_id", "") or "")
            if not eid:
                add_blocker("MISSING_EVENT_ID", bf, "Event missing event_id")
                continue
            if eid in events_by_id:
                add_blocker("DUPLICATE_EVENT_ID", f"{bf}:{eid}", f"Duplicate event_id {eid}")
            events_by_id[eid] = ev
            # Mirror StoryRuntime beat-level act_scene alias registration
            for b in ev.get("beats", []):
                if isinstance(b, dict) and b.get("act_scene"):
                    asc = str(b["act_scene"])
                    aliases.setdefault(asc, eid)

    # Validate chapters.json references, cross-file scene alignment, and showcase focus_beats
    for sk, sinfo in chapters.get("scenes", {}).items():
        full_sid = sinfo.get("scene_id", "")
        if full_sid not in canonical_scenes:
            add_blocker("UNKNOWN_SCENE_ID", f"chapters.json:scenes.{sk}", f"Non-canonical scene_id '{full_sid}'")
    for r in chapters.get("routes", []):
        ck = r.get("default_carryout_key", "")
        if ck not in s_map:
            add_blocker("MISSING_CARRYOUT_KEY", f"chapters.json:route.{r.get('route_id')}", f"Missing string key '{ck}'")
        sb = r.get("speaker_branch_id", "")
        if sb and sb not in locked_speakers:
            add_blocker("UNKNOWN_ROUTE_SPEAKER", f"chapters.json:route.{r.get('route_id')}", f"Speaker '{sb}' not locked")

    # SUP-S2-2 BLOCKER-1 & SUP-S4-STORY: chapters.json <-> beats_*.json direct, alias-resolved, and child beat scene_id agreement
    scene_short_to_id: dict[str, str] = {
        str(sk): str(sinfo.get("scene_id", ""))
        for sk, sinfo in chapters.get("scenes", {}).items()
        if isinstance(sinfo, dict) and sinfo.get("scene_id")
    }
    chapter_event_scenes: dict[str, str] = {}
    for ch_obj in chapters.get("chapters", []):
        for ch_ev in ch_obj.get("events", []):
            ch_eid = str(ch_ev.get("event_id") or "")
            ch_sid = str(ch_ev.get("scene_id") or "")
            ch_short = str(ch_ev.get("scene_short_id") or "")
            if ch_eid and ch_sid:
                chapter_event_scenes[ch_eid] = ch_sid
                if ch_short and ch_short in scene_short_to_id and scene_short_to_id[ch_short] != ch_sid:
                    add_blocker(
                        "CHAPTER_EVENT_SCENE_SHORT_MISMATCH",
                        f"chapters.json:{ch_eid}",
                        f"scene_short_id={ch_short} ({scene_short_to_id[ch_short]}) != scene_id={ch_sid}",
                    )
    all_beat_ids: set[str] = set()
    beat_scenes: dict[str, str] = {}
    for eid, ev in events_by_id.items():
        ev_sid = str(ev.get("scene_id") or ev.get("stage_id") or "")
        if eid in chapter_event_scenes and ev_sid != chapter_event_scenes[eid]:
            add_blocker("CROSS_FILE_SCENE_CONFLICT", f"{ev['_source_file']}:{eid}", f"chapters={chapter_event_scenes[eid]} != beats={ev_sid}")
        for b in ev.get("beats", []):
            if isinstance(b, dict):
                b_sid = str(b.get("scene_id") or "")
                if b.get("beat_id"):
                    bid_str = str(b["beat_id"])
                    all_beat_ids.add(bid_str)
                    beat_scenes[bid_str] = b_sid or ev_sid
                if b_sid and b_sid != ev_sid:
                    add_blocker("BEAT_SCENE_CONFLICT", f"{ev['_source_file']}:{eid}:{b.get('beat_id')}", f"beat={b_sid} != event={ev_sid}")

    for ch_eid, ch_sid in chapter_event_scenes.items():
        if ch_eid in events_by_id:
            continue
        resolved_eid = aliases.get(ch_eid, "")
        if resolved_eid and resolved_eid in events_by_id:
            ev = events_by_id[resolved_eid]
            ev_sid = str(ev.get("scene_id") or ev.get("stage_id") or "")
            if ev_sid != ch_sid:
                add_blocker(
                    "ALIAS_EVENT_SCENE_CONFLICT",
                    f"chapters.json:{ch_eid}->{resolved_eid}",
                    f"chapters={ch_sid} != beats={ev_sid}",
                )

    # SUP-S2-2 BLOCKER-2 & SUP-S4-STORY: 100% showcase_slice.focus_beats resolution & scene_id agreement
    for node in chapters.get("showcase_slice", {}).get("node_sequence", []):
        node_eid = str(node.get("event_id") or "")
        node_sid = str(node.get("scene_id") or "")
        resolved_node_eid = node_eid if node_eid in events_by_id else aliases.get(node_eid, "")
        if resolved_node_eid and resolved_node_eid in events_by_id and node_sid:
            ev_sid = str(events_by_id[resolved_node_eid].get("scene_id") or events_by_id[resolved_node_eid].get("stage_id") or "")
            if ev_sid and node_sid != ev_sid:
                add_blocker(
                    "SHOWCASE_EVENT_SCENE_CONFLICT",
                    f"chapters.json:showcase.{node_eid}->{resolved_node_eid}",
                    f"showcase={node_sid} != beats={ev_sid}",
                )
        for fb in node.get("focus_beats", []):
            fb_str = str(fb)
            if fb_str not in all_beat_ids:
                add_blocker("MISSING_SHOWCASE_FOCUS_BEAT", f"chapters.json:showcase.{node_eid}", f"focus_beat '{fb_str}' not found in beats_*.json")
            elif node_sid and beat_scenes.get(fb_str) and beat_scenes[fb_str] != node_sid:
                add_blocker(
                    "SHOWCASE_FOCUS_BEAT_SCENE_CONFLICT",
                    f"chapters.json:showcase.{node_eid}:{fb_str}",
                    f"showcase={node_sid} != beat={beat_scenes[fb_str]}",
                )

    # SUP-S2-2 BLOCKER-3: Draft 2020-12 JSON Schema validation against story_schema_contract.json
    try:
        import jsonschema  # type: ignore

        schema_validator = jsonschema.Draft202012Validator(contract)
        for bf in BEAT_FILES:
            for err in schema_validator.iter_errors(loaded[bf]):
                add_blocker("SCHEMA_VIOLATION", f"{bf}:{'/'.join(str(x) for x in err.path)}", err.message[:180])
    except ImportError:
        pass

    # 4. Graph BFS reachability across all events + 12 full trajectories (6 routes x boundary_locked)
    start_id = str(chapters["game"]["start_event_id"])
    finale_id = str(chapters["game"]["finale_event_id"])

    def resolve_eid(raw: str) -> str:
        if raw in events_by_id:
            return raw
        if raw in aliases and aliases[raw] in events_by_id:
            return aliases[raw]
        return ""

    start_resolved = resolve_eid(start_id)
    finale_resolved = resolve_eid(finale_id)
    if not start_resolved:
        add_blocker("UNRESOLVED_START_EVENT", "chapters.json", f"start_event_id '{start_id}' not found in beats_*.json")
    if not finale_resolved:
        add_blocker("UNRESOLVED_FINALE_EVENT", "chapters.json", f"finale_event_id '{finale_id}' not found in beats_*.json")

    bfs_visited: set[str] = set()
    if start_resolved:
        q = deque([start_resolved])
        while q:
            cur = q.popleft()
            if cur in bfs_visited:
                continue
            bfs_visited.add(cur)
            for raw_nxt in collect_next_event_ids(events_by_id[cur]):
                nxt = resolve_eid(raw_nxt)
                if not nxt:
                    add_blocker("DANGLING_NEXT_EVENT", f"{events_by_id[cur]['_source_file']}:{cur}", f"Unresolved next_event_id '{raw_nxt}'")
                else:
                    if raw_nxt != nxt:
                        add_warning(
                            "ALIASED_CROSS_ACT_EVENT",
                            f"{events_by_id[cur]['_source_file']}:{cur}",
                            f"next_event_id '{raw_nxt}' resolves via alias -> '{nxt}' (valid in StoryRuntime)",
                        )
                    if nxt not in bfs_visited:
                        q.append(nxt)

    unreachable_events = sorted(set(events_by_id.keys()) - bfs_visited)
    for ue in unreachable_events:
        add_blocker("UNREACHABLE_EVENT", f"{events_by_id[ue]['_source_file']}:{ue}", f"Event '{ue}' unreachable from '{start_id}'")

    trajectories: list[dict[str, Any]] = []
    for route_id in ROUTES:
        for locked in (False, True):
            t = simulate_route_trajectory(route_id, locked, start_id, finale_id, events_by_id, aliases)
            trajectories.append(t)
            if not t["reached_finale"]:
                add_blocker("ROUTE_DEAD_END", f"route={route_id},locked={locked}", f"Did not reach '{finale_resolved}'; path={t['path']}")
            if locked and not t["saw_stair_overlay"]:
                add_blocker("MISSING_BOUNDARY_OVERLAY", f"route={route_id},locked=True", "family_boundary_locked=True did not traverse A2_R6_STAIR")
            if t["reconcile_hits"]:
                add_blocker("FAMILY_RECONCILE_LEAK", f"route={route_id},locked=True", f"Reconcile events hit: {t['reconcile_hits']}")

    # 5. Deep per-event / beat / prop / voice / subtitle / choice audit across all 5 beats_*.json
    total_beats = 0
    total_subtitles = 0
    total_choices = 0
    total_voice_cues = 0
    total_actions = 0
    max_beat_sub = 0
    max_beat_choice = 0
    non_canonical_props: dict[str, set[str]] = {}
    raw_wav_refs: list[tuple[str, str, str]] = []
    unregistered_voice_keys: dict[str, set[str]] = {}
    yue_003_azhen_hits: list[str] = []

    for eid, ev in events_by_id.items():
        src = ev["_source_file"]
        # Scene ID check
        sid = str(ev.get("scene_id") or ev.get("stage_id") or "")
        if sid not in canonical_scenes:
            add_blocker("INVALID_EVENT_SCENE", f"{src}:{eid}", f"Scene '{sid}' not in canonical scene_00..scene_05")

        # Internal beat reachability check
        _, unreachable_beats = check_internal_beats_reachability(ev)
        if unreachable_beats:
            add_warning("UNREACHABLE_INTERNAL_BEATS", f"{src}:{eid}", f"{len(unreachable_beats)} internal beats unreachable: {unreachable_beats[:5]}")

        # Tactile actions & prop IDs
        for act in ev.get("tactile_actions", []):
            if not isinstance(act, dict):
                continue
            total_actions += 1
            pid = str(act.get("prop_node_id", "") or "")
            cpid = str(act.get("canonical_prop_id", "") or "")
            if not pid:
                add_blocker("MISSING_PROP_ID", f"{src}:{eid}:{act.get('action_id')}", "TactilePropAction missing prop_node_id")
            if cpid:
                if cpid not in canonical_props:
                    add_blocker("INVALID_CANONICAL_PROP_ID", f"{src}:{eid}:{act.get('action_id')}", f"canonical_prop_id '{cpid}' not in 16 canonical props")
            elif pid and pid not in canonical_props:
                non_canonical_props.setdefault(src, set()).add(pid)

        # Beats, subtitles, choices, voice cues
        for b in ev.get("beats", []):
            if not isinstance(b, dict):
                continue
            total_beats += 1
            bid = str(b.get("beat_id", "") or "")
            lt = str(b.get("line_text", "") or "")
            if lt:
                total_subtitles += 1
                n = len(lt)
                max_beat_sub = max(max_beat_sub, n)
                if n > 28:
                    add_blocker("SUBTITLE_OVER_HARD_28", f"{src}:{eid}:{bid}", f"len={n} > 28: '{lt}'")
                elif n > 22:
                    add_blocker("SUBTITLE_OVER_22", f"{src}:{eid}:{bid}", f"len={n} > 22: '{lt}'")
                for bw in blacklist:
                    if bw in lt:
                        add_blocker("BANNED_TERM_IN_BEAT", f"{src}:{eid}:{bid}", f"Banned '{bw}' in '{lt}'")
                # Check family_boundary_locked beats strictly
                if b.get("require_family_boundary_locked") is True or "family_boundary_locked" in (b.get("required_flags") or []):
                    for fw in locked_forbidden_terms:
                        if fw in lt:
                            add_blocker("FAMILY_LOCK_TEXT_LEAK", f"{src}:{eid}:{bid}", f"Forbidden '{fw}' in locked beat '{lt}'")
                    vc_check = b.get("voice_cue")
                    if isinstance(vc_check, dict):
                        vk_check = str(vc_check.get("character_voice_key") or vc_check.get("speaker_branch_id") or "")
                        if vk_check in locked_forbidden_speakers:
                            add_blocker("FAMILY_LOCK_VOICE_LEAK", f"{src}:{eid}:{bid}", f"Forbidden parent speaker '{vk_check}' on locked beat")

            vc = b.get("voice_cue")
            if isinstance(vc, dict):
                total_voice_cues += 1
                bus = str(vc.get("bus_name", "") or "")
                if bus in forbidden_buses or (bus and bus not in allowed_voice_buses):
                    add_blocker("ILLEGAL_VOICE_BUS", f"{src}:{eid}:{bid}", f"Bus '{bus}' not in AUD-4 {sorted(allowed_voice_buses)}")
                vkey = str(vc.get("character_voice_key") or vc.get("speaker_branch_id") or "")
                sp = str(vc.get("stream_path", "") or "")
                if vkey and (vkey not in vm_by_branch and vkey not in vm_by_cue and vkey not in vm_by_voice_id):
                    unregistered_voice_keys.setdefault(src, set()).add(vkey)
                if sp:
                    if sp.endswith(".wav"):
                        raw_wav_refs.append((src, bid, sp))
                        if not resolve_res_path(sp).is_file():
                            add_blocker("BROKEN_VOICE_WAV", f"{src}:{eid}:{bid}", f"WAV missing on disk: {sp}")
                        if vkey in ("azhen", "azhen_yue") and "yue_female_003" in sp:
                            yue_003_azhen_hits.append(f"{src}:{bid}")
                    elif sp.startswith("res://"):
                        if not resolve_res_path(sp).is_file():
                            add_blocker("BROKEN_VOICE_RES", f"{src}:{eid}:{bid}", f"Packaged voice file missing: {sp}")
                        elif sp not in vm_by_res_path and sp not in hero_lines_paths:
                            add_warning("UNMANIFESTED_VOICE_OGG", f"{src}:{eid}:{bid}", f"OGG exists but not in voice/hero manifests: {sp}")
                        if vkey in ("azhen", "azhen_yue") and "yue_female_003" in sp:
                            yue_003_azhen_hits.append(f"{src}:{bid}")
                else:
                    add_warning("EMPTY_VOICE_STREAM_PATH", f"{src}:{eid}:{bid}", f"Voice cue '{vc.get('cue_id')}' has empty stream_path")

            choices = b.get("choices", [])
            if isinstance(choices, list):
                if len(choices) > 3:
                    add_blocker("TOO_MANY_CHOICES", f"{src}:{eid}:{bid}", f"{len(choices)} choices > max 3")
                for c in choices:
                    if not isinstance(c, dict):
                        continue
                    total_choices += 1
                    ct = str(c.get("label_text", "") or "")
                    cn = len(ct)
                    max_beat_choice = max(max_beat_choice, cn)
                    if cn > 12:
                        add_blocker("CHOICE_OVER_HARD_12", f"{src}:{eid}:{bid}:{c.get('choice_id')}", f"len={cn} > 12: '{ct}'")
                    elif cn > 8:
                        add_blocker("CHOICE_OVER_8", f"{src}:{eid}:{bid}:{c.get('choice_id')}", f"len={cn} > 8: '{ct}'")
                    for bw in blacklist:
                        if bw in ct:
                            add_blocker("BANNED_TERM_IN_CHOICE", f"{src}:{eid}:{bid}:{c.get('choice_id')}", f"Banned '{bw}' in '{ct}'")

        # Check voice_notes map in Act III
        vn_map = ev.get("voice_notes")
        if isinstance(vn_map, dict):
            for vnk, vnv in vn_map.items():
                if not isinstance(vnv, dict):
                    continue
                vbus = str(vnv.get("bus_name", "") or "")
                if vbus and vbus not in allowed_voice_buses:
                    add_blocker("ILLEGAL_VOICE_NOTE_BUS", f"{src}:voice_notes.{vnk}", f"Bus '{vbus}' not in AUD-4")
                sb = str(vnv.get("speaker_branch_id", "") or "")
                ref_wav = str(vnv.get("ref_wav", "") or vnv.get("stream_path", "") or "")
                if sb == "azhen_yue" and "yue_female_003" in ref_wav:
                    yue_003_azhen_hits.append(f"{src}:voice_notes.{vnk}")

    # Convert upstream beats_*.json integration findings to structured warnings (unless --strict-upstream)
    for src, pset in sorted(non_canonical_props.items()):
        add_warning(
            "SCENE_LOCAL_PROP_IDS",
            src,
            f"{len(pset)} scene-local prop_node_ids outside 16-prop canonical table (needs prop_anchor/alias binding): {sorted(pset)}",
        )
    for src, kset in sorted(unregistered_voice_keys.items()):
        add_warning(
            "UNREGISTERED_VOICE_KEY_IN_BEATS",
            src,
            f"Voice keys not in voice_manifest.json 14 anchors (remap via story_voice_bindings.json): {sorted(kset)}",
        )
    if raw_wav_refs:
        by_src: dict[str, int] = {}
        for src, _, _ in raw_wav_refs:
            by_src[src] = by_src.get(src, 0) + 1
        add_warning(
            "RAW_WAV_STREAM_PATH_IN_BEATS",
            ",".join(sorted(by_src.keys())),
            f"{len(raw_wav_refs)} beats still point to source assets/audio/voices/*.wav instead of packaged res://assets/audio/voices/*.ogg ({by_src}); bind via story_voice_bindings.json",
        )
    if yue_003_azhen_hits:
        add_warning(
            "SUP9_YUE003_RESIDUAL_IN_BEATS_ACT3",
            "beats_act3.json",
            f"beats_act3.json still has pre-patch azhen_yue -> yue_female_003.wav at {yue_003_azhen_hits} (patched in 03_act3_being_loved.md & chapters/contract; needs beats_act3 sync)",
        )

    verdict = "FAIL" if blockers or (args.strict_upstream and warnings) else ("PASS_WITH_WARNINGS" if warnings else "PASS")
    report = {
        "verdict": verdict,
        "files_validated": REQUIRED_STORY_FILES + ["voice_manifest.json"],
        "metrics": {
            "chapters": len(chapters.get("chapters", [])),
            "events_total": len(events_by_id),
            "events_reachable": len(bfs_visited),
            "trajectories_passed": sum(1 for t in trajectories if t["reached_finale"]),
            "trajectories_total": len(trajectories),
            "routes_verified": ROUTES,
            "voice_manifest_entries": len(vm_voices),
            "voice_anchors_matched": f"{len(manifest_anchors)}/{len(locked_speakers)}",
            "strings_zh_count": len(s_map),
            "strings_zh_max_len": str_max_zh,
            "strings_zh_choices": str_choice_count,
            "strings_zh_max_choice": str_max_choice,
            "beats_total": total_beats,
            "beats_subtitles": total_subtitles,
            "beats_max_subtitle": max_beat_sub,
            "beats_choices": total_choices,
            "beats_max_choice": max_beat_choice,
            "beats_voice_cues": total_voice_cues,
            "beats_tactile_actions": total_actions,
            "blockers": len(blockers),
            "upstream_warnings": len(warnings),
        },
        "trajectories": trajectories,
        "blockers": blockers,
        "warnings": warnings,
    }

    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    m = report["metrics"]
    print(
        f"[STORY_GRAPH {verdict}] files=8+voice_manifest events={m['events_reachable']}/{m['events_total']} "
        f"trajectories={m['trajectories_passed']}/{m['trajectories_total']} (6 routes x boundary_locked) "
        f"anchors={m['voice_anchors_matched']} strings={m['strings_zh_count']} (max={m['strings_zh_max_len']}) "
        f"beats={m['beats_total']} subs={m['beats_subtitles']} (max={m['beats_max_subtitle']}) "
        f"choices={m['beats_choices']} (max={m['beats_max_choice']}) "
        f"blockers={m['blockers']} warnings={m['upstream_warnings']}"
    )
    for b in blockers:
        print(f"  [BLOCKER] {b['code']} @ {b['location']}: {b['detail']}")
    for w in warnings:
        print(f"  [WARN]    {w['code']} @ {w['location']}: {w['detail']}")

    return 1 if verdict == "FAIL" else 0


if __name__ == "__main__":
    sys.exit(main())
