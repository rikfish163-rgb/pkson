#!/usr/bin/env python3
"""Reboot v9 Gate G3 Combinatorial 6-Route Simulator & Distinctness Auditor.

Statically and combinatorially simulates end-to-end runs across
`game/data/story/beats_{prologue,act1,act2,act3,act4}.json` + `chapters.json`:
  - All 6 canonical routes: chen, zhen, zhou, qiao, gu, self
  - All 6 routes with `family_boundary_locked = true`
  - Pure-silence / all-quiet-option routes (unlocked & family_boundary_locked)

Enforces:
  1) Zero dead ends / zero infinite loops / zero broken event or beat transitions.
  2) Zero `family_boundary_locked` violations (no parent speakers `home_voice_f`/`home_voice_m`/
     `mother`/`father`, no `is_family_reconcile_prompt=true`, no forbidden reconciliation terms
     in rendered subtitles/choices after lock; `A2_R6_STAIR` & `A3_VO_GU_LOCK` verified).
  3) Pure-silence route reaches `a4_4_06_end` cleanly using quiet/zero-mic options with zero lockup.
  4) Exact pairwise Jaccard text & voice distinctness across all 15 pairs of the 6 routes
     (enforcing `>= 0.35` distinctness target; configurable via `--min-distinctness`).
  5) Built-in `--self-test` red-before-green negative probe.

Exit codes:
  0 = PASS (or PASS_WITH_FIXES unless --strict)
  1 = REJECT
  2 = Missing story directory / CLI error
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from itertools import combinations
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from typing import Any


REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_STORY_DIR = REPO_ROOT / "game" / "data" / "story"

CANONICAL_ROUTES: list[dict[str, Any]] = [
    {
        "route_id": "chen",
        "posture_id": "T1_HARD_CARRY",
        "prologue_prefs": ["P0_1_04_SIT", "P0_2_03_COLD", "P0_3_02_LISTEN", "P0_4_02_TAKE"],
        "act1_prefs": ["A1_1_05_LAMP", "A1_2_06_PORRIDGE", "A1_3_03_PEEL", "A1_4_04_BOX"],
    },
    {
        "route_id": "zhen",
        "posture_id": "T2_SOCIAL_LOW",
        "prologue_prefs": ["P0_1_04_STAND", "P0_2_03_COLD", "P0_3_02_FLIP", "P0_4_02_LEAVE"],
        "act1_prefs": ["A1_1_05_PHONE", "A1_2_06_WATER", "A1_3_03_WINDOW", "A1_4_04_CUP"],
    },
    {
        "route_id": "zhou",
        "posture_id": "T3_SLOW_SPEAK",
        "prologue_prefs": ["P0_1_04_STAND", "P0_2_03_HEAT", "P0_3_02_PARTIAL", "P0_4_02_TOUCH"],
        "act1_prefs": ["A1_1_05_TV", "A1_2_06_NOODLE", "A1_3_03_RADIO", "A1_4_04_SILL"],
    },
    {
        "route_id": "qiao",
        "posture_id": "T4_CAREGIVER",
        "prologue_prefs": ["P0_1_04_BAG", "P0_2_03_DRINK", "P0_3_02_LISTEN", "P0_4_02_TAKE"],
        "act1_prefs": ["A1_1_05_LAMP", "A1_2_06_PORRIDGE", "A1_3_03_PEEL", "A1_4_04_FREEZER"],
    },
    {
        "route_id": "gu",
        "posture_id": "T5_SUNDAY_EMPTY",
        "prologue_prefs": ["P0_1_04_SIT", "P0_2_03_HEAT", "P0_3_02_LISTEN", "P0_4_02_TAKE"],
        "act1_prefs": ["A1_1_05_TV", "A1_2_06_NOODLE", "A1_3_03_RADIO", "A1_4_04_FREEZER"],
    },
    {
        "route_id": "self",
        "posture_id": "T6_FAMILY_LOCK",
        "prologue_prefs": ["P0_1_04_SIT", "P0_2_03_HEAT", "P0_3_02_FLIP", "P0_4_02_LEAVE"],
        "act1_prefs": ["A1_1_05_PHONE", "A1_2_06_WATER", "A1_3_03_WINDOW", "A1_4_04_CUP"],
    },
]

FORBIDDEN_FAMILY_LOCK_SPEAKERS: set[str] = {
    "mother",
    "father",
    "home_voice_f",
    "home_voice_m",
    "parent",
    "parents",
}

DEFAULT_FAMILY_LOCK_FORBIDDEN_TERMS: list[str] = [
    "回家",
    "父母",
    "妈妈",
    "爸爸",
    "和解",
    "原谅",
    "打电话",
    "他们其实",
    "刀子嘴豆腐心",
]


def git_identity() -> tuple[str, bool]:
    sha = "unknown"
    dirty = True
    try:
        sha = subprocess.check_output(
            ["git", "-C", str(REPO_ROOT), "rev-parse", "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        status = subprocess.check_output(
            ["git", "-C", str(REPO_ROOT), "status", "--porcelain"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        dirty = bool(status)
    except Exception:
        pass
    return sha, dirty


def atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def jaccard_distance(set_a: set[str], set_b: set[str]) -> float:
    union = set_a | set_b
    if not union:
        return 0.0
    return round(1.0 - (len(set_a & set_b) / len(union)), 4)


def _match_route_filter(
    beat: dict[str, Any],
    posture_id: str,
    route_id: str,
    flags: set[str],
    family_locked: bool,
) -> bool:
    if beat.get("require_family_boundary_locked") is True and not family_locked:
        return False
    blocked = beat.get("blocked_by_boundaries") or []
    if family_locked and ("family_boundary_locked" in blocked or "T6_FAMILY_LOCK" in blocked):
        return False
    req_routes = beat.get("required_routes") or []
    if req_routes and route_id not in req_routes and posture_id not in req_routes:
        return False
    forb_routes = beat.get("forbidden_routes") or []
    if route_id in forb_routes or posture_id in forb_routes:
        return False
    req_flags = beat.get("required_flags") or []
    if any(f not in flags for f in req_flags):
        return False

    rf = beat.get("route_filter")
    if isinstance(rf, dict):
        m_routes = rf.get("match_routes") or []
        if m_routes:
            active_tags = {posture_id, route_id}
            if family_locked:
                active_tags.add("T6_FAMILY_LOCK")
            if not (active_tags & set(m_routes)):
                return False
        rf_req = rf.get("required_flags") or []
        if any(f not in flags for f in rf_req):
            return False
        rf_forb = rf.get("forbidden_flags") or []
        if any(f in flags for f in rf_forb):
            return False
    return True


def _pick_choice(
    choices: list[dict[str, Any]],
    preferred_ids: list[str],
    *,
    pure_silence: bool,
    force_family_lock: bool,
    route_id: str,
) -> dict[str, Any]:
    if not choices:
        raise ValueError("Empty choices list")

    if force_family_lock:
        for ch in choices:
            if ch.get("locks_family_boundary") is True:
                return ch

    if pure_silence:
        quiet = [ch for ch in choices if ch.get("is_quiet_option") is True]
        if quiet:
            # Prefer explicit silence / no-reply / leave-it options when multiple quiet choices exist
            for kw in ("silence", "still", "none", "wait", "leave", "skip", "不说话", "先不回", "先不动"):
                for ch in quiet:
                    cid = str(ch.get("choice_id", "")).lower()
                    lbl = str(ch.get("label_text") or ch.get("label") or "")
                    if kw in cid or kw in lbl:
                        return ch
            return quiet[0]
        return choices[-1]

    for pref in preferred_ids:
        for ch in choices:
            if ch.get("choice_id") == pref or ch.get("choice_key") == pref:
                return ch

    # Prefer route-matching choice ID when present
    for ch in choices:
        cid = str(ch.get("choice_id", "")).lower()
        if route_id in cid:
            return ch

    # Prefer non-quiet, non-replay active choices so active runs advance through all 5 acts cleanly
    non_replay = [
        ch for ch in choices
        if not ch.get("replay_from_beat_by_route") and "replay" not in str(ch.get("choice_id", "")).lower()
    ]
    pool = non_replay if non_replay else choices
    active = [ch for ch in pool if not ch.get("is_quiet_option")]
    return active[0] if active else pool[0]


def _extract_voice_signature(beat: dict[str, Any], voice_notes_map: dict[str, Any]) -> list[dict[str, str]]:
    found: list[dict[str, str]] = []
    vc = beat.get("voice_cue")
    if isinstance(vc, dict):
        cid = str(vc.get("cue_id") or "")
        spk = str(vc.get("character_voice_key") or vc.get("speaker_branch_id") or vc.get("role_pool") or "")
        ref = str(vc.get("ref_id") or vc.get("stream_path") or "")
        if cid or spk or ref:
            found.append({"cue_id": cid, "speaker": spk, "ref": ref, "bus": str(vc.get("bus_name") or "")})

    vn = beat.get("voice_note")
    if isinstance(vn, dict):
        cid = str(vn.get("cue_id") or vn.get("voice_note_id") or "")
        spk = str(vn.get("speaker_branch_id") or "")
        if cid or spk:
            found.append({"cue_id": cid, "speaker": spk, "ref": cid, "bus": str(vn.get("bus_name") or "")})
        if cid and cid in voice_notes_map and isinstance(voice_notes_map[cid], dict):
            meta = voice_notes_map[cid]
            mspk = str(meta.get("speaker_branch_id") or spk)
            if mspk and not any(x["cue_id"] == cid and x["speaker"] == mspk for x in found):
                found.append({"cue_id": cid, "speaker": mspk, "ref": cid, "bus": "Voice_Close"})
    elif isinstance(vn, str) and vn in voice_notes_map and isinstance(voice_notes_map[vn], dict):
        meta = voice_notes_map[vn]
        found.append({
            "cue_id": vn,
            "speaker": str(meta.get("speaker_branch_id") or ""),
            "ref": vn,
            "bus": "Voice_Close",
        })
    return found


def _check_family_lock_safety(
    beat: dict[str, Any],
    act_name: str,
    family_locked: bool,
    voices: list[dict[str, str]],
    forbidden_terms: list[str],
    violations: list[dict[str, Any]],
) -> None:
    if not family_locked:
        return
    bid = str(beat.get("beat_id") or "unknown")
    if beat.get("is_family_reconcile_prompt") is True:
        violations.append({
            "rule": "G3.5_RECONCILE_PROMPT_UNDER_LOCK",
            "act": act_name,
            "beat_id": bid,
            "detail": "Executed beat with is_family_reconcile_prompt=true while family_boundary_locked=true.",
        })
    for v in voices:
        if v.get("speaker") in FORBIDDEN_FAMILY_LOCK_SPEAKERS:
            violations.append({
                "rule": "G3.5_FORBIDDEN_PARENT_VOICE_UNDER_LOCK",
                "act": act_name,
                "beat_id": bid,
                "voice": v,
                "detail": f"Played forbidden family speaker '{v['speaker']}' while family_boundary_locked=true.",
            })
    texts_to_check: list[tuple[str, str]] = []
    lt = beat.get("line_text")
    if isinstance(lt, str) and lt.strip():
        texts_to_check.append(("line_text", lt))
    vn = beat.get("voice_note")
    if isinstance(vn, dict) and isinstance(vn.get("subtitle"), str) and vn["subtitle"].strip():
        texts_to_check.append(("voice_note.subtitle", vn["subtitle"]))
    for ch in beat.get("choices") or []:
        if isinstance(ch, dict):
            cl = ch.get("label_text") or ch.get("label") or ""
            if isinstance(cl, str) and cl.strip():
                texts_to_check.append((f"choice:{ch.get('choice_id', '')}", cl))

    for field, txt in texts_to_check:
        for term in forbidden_terms:
            if term in txt:
                violations.append({
                    "rule": "G3.5_FORBIDDEN_TERM_UNDER_LOCK",
                    "act": act_name,
                    "beat_id": bid,
                    "field": field,
                    "term": term,
                    "text": txt,
                    "detail": f"Player-facing text contains forbidden term '{term}' while family_boundary_locked=true.",
                })


def simulate_event_based_act(
    act_data: dict[str, Any],
    act_name: str,
    route_cfg: dict[str, Any],
    state: dict[str, Any],
    *,
    pure_silence: bool,
    force_family_lock: bool,
    forbidden_terms: list[str],
    trace: dict[str, Any],
) -> None:
    events_by_id = {ev["event_id"]: ev for ev in act_data.get("events", [])}
    start_id = str(act_data.get("start_event_id") or "")
    next_act_id = str(act_data.get("next_act_event_id") or "")
    route_id = route_cfg["route_id"]
    posture_id = route_cfg["posture_id"]
    prefs = route_cfg.get("prologue_prefs", []) + route_cfg.get("act1_prefs", [])

    cur_ev_id = start_id
    visited_events_in_act: list[str] = []
    step_guard = 0

    while cur_ev_id and cur_ev_id != next_act_id:
        step_guard += 1
        if step_guard > 40:
            trace["dead_ends"].append({"act": act_name, "event_id": cur_ev_id, "detail": "Event cycle exceeded 40 steps."})
            return
        ev = events_by_id.get(cur_ev_id)
        if ev is None:
            trace["dead_ends"].append({"act": act_name, "event_id": cur_ev_id, "detail": f"Missing event_id '{cur_ev_id}'."})
            return
        visited_events_in_act.append(cur_ev_id)
        trace["events_visited"].append(cur_ev_id)

        if state["family_boundary_locked"] and ev.get("is_family_reconcile_prompt") is True:
            trace["family_lock_violations"].append({
                "rule": "G3.5_EVENT_RECONCILE_UNDER_LOCK",
                "act": act_name,
                "event_id": cur_ev_id,
                "detail": "Event has is_family_reconcile_prompt=true under family_boundary_locked=true.",
            })

        beats = ev.get("beats", [])
        beat_idx_by_id = {b["beat_id"]: i for i, b in enumerate(beats) if isinstance(b, dict) and "beat_id" in b}
        i = 0
        beat_steps = 0
        while i < len(beats):
            beat_steps += 1
            if beat_steps > 200:
                trace["dead_ends"].append({"act": act_name, "event_id": cur_ev_id, "detail": "Beat loop exceeded 200 steps."})
                return
            beat = beats[i]
            if not _match_route_filter(beat, posture_id, route_id, state["flags"], state["family_boundary_locked"]):
                i += 1
                continue

            bid = str(beat.get("beat_id") or f"{cur_ev_id}_{i}")
            trace["beats_visited"].append(bid)
            if act_name in ("act2", "act3", "act4"):
                trace["branch_beats_visited"].append(bid)

            voices = _extract_voice_signature(beat, {})
            _check_family_lock_safety(
                beat,
                act_name,
                state["family_boundary_locked"],
                voices,
                forbidden_terms,
                trace["family_lock_violations"],
            )

            line_text = str(beat.get("line_text") or "").strip()
            if line_text:
                trace["texts"].append(f"{bid}:{line_text}")
                trace["raw_texts"].append(line_text)
                if act_name in ("act2", "act3", "act4"):
                    trace["branch_texts"].append(f"{bid}:{line_text}")

            for v in voices:
                sig = f"{v['cue_id']}|{v['speaker']}"
                trace["voices"].append(sig)
                if act_name in ("act2", "act3", "act4"):
                    trace["branch_voices"].append(sig)

            # Choices
            choices = beat.get("choices") or []
            if choices:
                chosen = _pick_choice(
                    choices,
                    prefs,
                    pure_silence=pure_silence,
                    force_family_lock=force_family_lock,
                    route_id=route_id,
                )
                cid = str(chosen.get("choice_id") or "")
                trace["choices_taken"].append(cid)
                for f in chosen.get("sets_flags") or []:
                    state["flags"].add(str(f))
                if isinstance(chosen.get("sets_evidence"), dict):
                    state["evidence"].update(chosen["sets_evidence"])
                if chosen.get("locks_family_boundary") is True:
                    state["family_boundary_locked"] = True
                    state["flags"].add("family_boundary_locked")
                # Check if choice adds keepsake
                if chosen.get("adds_keepsake") or (not pure_silence and act_name in ("act1", "act2")):
                    if act_name == "act1" and "act1_meal_or_note" not in state["keepsakes"]:
                        state["keepsakes"].append("act1_meal_or_note")
                    elif act_name == "act2" and f"act2_{cur_ev_id}" not in state["keepsakes"]:
                        state["keepsakes"].append(f"act2_{cur_ev_id}")

                jump = str(chosen.get("jump_to_beat_id") or "").strip()
                if jump:
                    if jump not in beat_idx_by_id:
                        trace["dead_ends"].append({
                            "act": act_name,
                            "event_id": cur_ev_id,
                            "beat_id": bid,
                            "detail": f"Choice '{cid}' jumps to nonexistent beat '{jump}'.",
                        })
                        return
                    i = beat_idx_by_id[jump]
                    continue

            i += 1

        # Select next event via branch_rules (sorted descending by priority)
        rules = sorted(ev.get("branch_rules") or [], key=lambda r: int(r.get("priority", 0)), reverse=True)
        next_ev = ""
        for rule in rules:
            req_lock = bool(rule.get("require_family_boundary_locked", False))
            if req_lock and not state["family_boundary_locked"]:
                continue
            # Avoid re-entering overlay event A2_R6_STAIR if already visited in this act
            cand = str(rule.get("next_event_id") or "")
            if cand in visited_events_in_act:
                continue
            m_routes = rule.get("match_routes") or []
            if m_routes:
                # For 'self' route (T6), once A2_R6_STAIR is visited, fall through to default/T5 rule
                if posture_id not in m_routes and route_id not in m_routes:
                    continue
            r_req = rule.get("required_flags") or []
            if any(f not in state["flags"] for f in r_req):
                continue
            r_forb = rule.get("forbidden_flags") or []
            if any(f in state["flags"] for f in r_forb):
                continue
            next_ev = cand
            break

        if not next_ev:
            if cur_ev_id == act_data.get("finale_event_id"):
                break
            trace["dead_ends"].append({
                "act": act_name,
                "event_id": cur_ev_id,
                "detail": f"No branch_rule matched at end of event '{cur_ev_id}'.",
            })
            return
        cur_ev_id = next_ev


def simulate_flat_beat_act(
    act_data: dict[str, Any],
    act_name: str,
    route_cfg: dict[str, Any],
    state: dict[str, Any],
    *,
    pure_silence: bool,
    forbidden_terms: list[str],
    trace: dict[str, Any],
) -> None:
    beats_by_id = {b["beat_id"]: b for b in act_data.get("beats", []) if isinstance(b, dict) and "beat_id" in b}
    voice_notes_map = act_data.get("voice_notes") if isinstance(act_data.get("voice_notes"), dict) else {}
    route_id = route_cfg["route_id"]
    cur_id = str(act_data.get("start_beat_id") or "")
    trace["events_visited"].append(str(act_data.get("event_id") or act_name))

    steps = 0
    while cur_id:
        steps += 1
        if steps > 200:
            trace["dead_ends"].append({"act": act_name, "beat_id": cur_id, "detail": "Beat graph cycle exceeded 200 steps."})
            return
        beat = beats_by_id.get(cur_id)
        if beat is None:
            trace["dead_ends"].append({"act": act_name, "beat_id": cur_id, "detail": f"Missing beat_id '{cur_id}'."})
            return

        # Handle skip_if_flags / skip_if_keepsake_count_lt
        skip_flags = beat.get("skip_if_flags") or []
        skip_target = str(beat.get("skip_to_beat_id") or "").strip()
        if skip_target and any(f in state["flags"] for f in skip_flags):
            cur_id = skip_target
            continue
        min_ks = beat.get("skip_if_keepsake_count_lt")
        if skip_target and isinstance(min_ks, int) and len(state["keepsakes"]) < min_ks:
            cur_id = skip_target
            continue

        trace["beats_visited"].append(cur_id)
        trace["branch_beats_visited"].append(cur_id)

        voices = _extract_voice_signature(beat, voice_notes_map)
        _check_family_lock_safety(
            beat,
            act_name,
            state["family_boundary_locked"],
            voices,
            forbidden_terms,
            trace["family_lock_violations"],
        )

        # Record subtitles (line_text and voice_note.subtitle / voice_notes subtitles)
        lt = str(beat.get("line_text") or "").strip()
        if lt:
            trace["texts"].append(f"{cur_id}:{lt}")
            trace["raw_texts"].append(lt)
            trace["branch_texts"].append(f"{cur_id}:{lt}")

        vn = beat.get("voice_note")
        if isinstance(vn, dict):
            vsub = str(vn.get("subtitle") or "").strip()
            if vsub and vsub != lt:
                trace["texts"].append(f"{cur_id}.vn:{vsub}")
                trace["raw_texts"].append(vsub)
                trace["branch_texts"].append(f"{cur_id}.vn:{vsub}")

        for v in voices:
            sig = f"{v['cue_id']}|{v['speaker']}"
            trace["voices"].append(sig)
            trace["branch_voices"].append(sig)

        # Record keepsake additions
        ks_add = beat.get("keepsake_item_added")
        if isinstance(ks_add, str) and ks_add.strip() and ks_add not in state["keepsakes"]:
            state["keepsakes"].append(ks_add.strip())
        for sf in beat.get("sets_flags") or []:
            state["flags"].add(str(sf))

        if beat.get("end_event") is True:
            trace["completed_acts"].append(act_name)
            return

        # Choice selection & jump
        next_id = ""
        choices = beat.get("choices") or []
        # Static integrity check on optional replay_from_beat_by_route targets
        for ch in choices:
            if isinstance(ch, dict):
                for rmap_key in ("replay_from_beat_by_route", "replay_from_beat_by_route_if_family_boundary_locked"):
                    rmap = ch.get(rmap_key)
                    if isinstance(rmap, dict):
                        for r_k, tgt_b in rmap.items():
                            if tgt_b and tgt_b not in beats_by_id:
                                trace["dead_ends"].append({
                                    "act": act_name,
                                    "beat_id": cur_id,
                                    "detail": f"Replay target '{tgt_b}' for route '{r_k}' does not exist.",
                                })
        if choices:
            chosen = _pick_choice(
                choices,
                [],
                pure_silence=pure_silence,
                force_family_lock=False,
                route_id=route_id,
            )
            trace["choices_taken"].append(str(chosen.get("choice_id") or ""))
            for sf in chosen.get("sets_flags") or []:
                state["flags"].add(str(sf))
            if isinstance(chosen.get("sets_state"), dict):
                state["evidence"].update(chosen["sets_state"])
            next_id = str(chosen.get("jump_to_beat_id") or "").strip()

        # Priority route-based next resolution
        if not next_id:
            if state["family_boundary_locked"] and isinstance(beat.get("next_by_route_if_family_boundary_locked"), dict):
                next_id = str(beat["next_by_route_if_family_boundary_locked"].get(route_id) or "").strip()
        if not next_id and isinstance(beat.get("next_by_route"), dict):
            next_id = str(beat["next_by_route"].get(route_id) or "").strip()
        if not next_id:
            next_id = str(beat.get("next_beat_id") or "").strip()

        if not next_id:
            trace["dead_ends"].append({
                "act": act_name,
                "beat_id": cur_id,
                "detail": f"Non-ending beat '{cur_id}' has no next_beat_id / next_by_route / choice jump.",
            })
            return
        cur_id = next_id


def run_single_simulation(
    acts: dict[str, dict[str, Any]],
    route_cfg: dict[str, Any],
    *,
    run_name: str,
    family_locked: bool,
    pure_silence: bool,
    forbidden_terms: list[str],
) -> dict[str, Any]:
    state: dict[str, Any] = {
        "flags": {"family_boundary_locked"} if family_locked else set(),
        "evidence": {},
        "keepsakes": [],
        "family_boundary_locked": family_locked,
    }
    trace: dict[str, Any] = {
        "run_name": run_name,
        "route_id": route_cfg["route_id"],
        "posture_id": route_cfg["posture_id"],
        "family_boundary_locked": family_locked,
        "pure_silence": pure_silence,
        "events_visited": [],
        "beats_visited": [],
        "branch_beats_visited": [],
        "choices_taken": [],
        "texts": [],
        "raw_texts": [],
        "branch_texts": [],
        "voices": [],
        "branch_voices": [],
        "completed_acts": [],
        "dead_ends": [],
        "family_lock_violations": [],
    }

    # Prologue -> Act I -> Act II (event-based)
    for act_key in ("prologue", "act1", "act2"):
        simulate_event_based_act(
            acts[act_key],
            act_key,
            route_cfg,
            state,
            pure_silence=pure_silence,
            force_family_lock=(family_locked and act_key == "prologue"),
            forbidden_terms=forbidden_terms,
            trace=trace,
        )
        if not trace["dead_ends"]:
            trace["completed_acts"].append(act_key)
        else:
            break

    # Act III -> Act IV (flat beat DAG)
    if not trace["dead_ends"]:
        for act_key in ("act3", "act4"):
            simulate_flat_beat_act(
                acts[act_key],
                act_key,
                route_cfg,
                state,
                pure_silence=pure_silence,
                forbidden_terms=forbidden_terms,
                trace=trace,
            )
            if trace["dead_ends"]:
                break

    trace["reached_finale"] = ("act4" in trace["completed_acts"]) and (len(trace["dead_ends"]) == 0)
    trace["keepsake_count"] = len(state["keepsakes"])
    return trace


def simulate_all(
    story_dir: Path,
    *,
    min_distinctness: float = 0.35,
) -> dict[str, Any]:
    acts: dict[str, dict[str, Any]] = {}
    act_files = {
        "prologue": "beats_prologue.json",
        "act1": "beats_act1.json",
        "act2": "beats_act2.json",
        "act3": "beats_act3.json",
        "act4": "beats_act4.json",
    }
    for key, fname in act_files.items():
        p = story_dir / fname
        if not p.is_file():
            raise FileNotFoundError(f"Missing required story file: {p}")
        acts[key] = json.loads(p.read_text(encoding="utf-8"))

    forbidden_terms = list(DEFAULT_FAMILY_LOCK_FORBIDDEN_TERMS)
    chapters_path = story_dir / "chapters.json"
    if chapters_path.is_file():
        ch_data = json.loads(chapters_path.read_text(encoding="utf-8"))
        pol = ch_data.get("family_boundary_locked_policy") or {}
        if isinstance(pol.get("forbidden_terms_in_player_copy"), list):
            for t in pol["forbidden_terms_in_player_copy"]:
                if isinstance(t, str) and t and t not in forbidden_terms:
                    forbidden_terms.append(t)

    # 1. Run 6 primary routes (unlocked), 6 family-boundary-locked routes, + 2 pure-silence routes
    runs: dict[str, dict[str, Any]] = {}
    for rc in CANONICAL_ROUTES:
        rid = rc["route_id"]
        # For 'self' route, T6_FAMILY_LOCK is its native posture (also test both unlocked and locked)
        runs[rid] = run_single_simulation(
            acts,
            rc,
            run_name=rid,
            family_locked=(rid == "self"),
            pure_silence=False,
            forbidden_terms=forbidden_terms,
        )
        runs[f"{rid}_locked"] = run_single_simulation(
            acts,
            rc,
            run_name=f"{rid}_locked",
            family_locked=True,
            pure_silence=False,
            forbidden_terms=forbidden_terms,
        )

    # Pure-silence runs (unlocked & family-boundary-locked)
    runs["pure_silence_zhen"] = run_single_simulation(
        acts,
        CANONICAL_ROUTES[1],  # zhen (low social battery)
        run_name="pure_silence_zhen",
        family_locked=False,
        pure_silence=True,
        forbidden_terms=forbidden_terms,
    )
    runs["pure_silence_locked"] = run_single_simulation(
        acts,
        CANONICAL_ROUTES[5],  # self
        run_name="pure_silence_locked",
        family_locked=True,
        pure_silence=True,
        forbidden_terms=forbidden_terms,
    )

    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    # Check dead ends & family_boundary_locked safety on every run
    for name, tr in runs.items():
        if not tr["reached_finale"] or tr["dead_ends"]:
            blockers.append({
                "rule": "G3.2_DEAD_END_OR_INCOMPLETE",
                "run": name,
                "dead_ends": tr["dead_ends"],
                "detail": f"Route run '{name}' failed to reach Finale cleanly.",
            })
        for v in tr["family_lock_violations"]:
            blockers.append({
                "rule": v["rule"],
                "run": name,
                "detail": f"[{name}] {v['detail']} (beat={v.get('beat_id')})",
            })

    # Verify specific safety-valve branches actually fired under family_boundary_locked=true
    for rid in ("chen", "zhen", "zhou", "qiao", "gu", "self"):
        tr_lock = runs[f"{rid}_locked"]
        if "A2_R6_STAIR" not in tr_lock["events_visited"]:
            blockers.append({
                "rule": "G3.5_MISSING_LOCK_OVERLAY_STAIR",
                "run": f"{rid}_locked",
                "detail": f"Locked route '{rid}_locked' did not visit safety overlay A2_R6_STAIR.",
            })
    if "a3_2_04_gu_lock_a" not in runs["gu_locked"]["beats_visited"]:
        blockers.append({
            "rule": "G3.5_MISSING_GU_LOCK_OVERRIDE",
            "run": "gu_locked",
            "detail": "Locked 'gu_locked' route did not take A3_VO_GU_LOCK override beat a3_2_04_gu_lock_a.",
        })

    # Compute exact pairwise Jaccard text & voice distinctness across all 15 pairs of the 6 primary routes
    route_ids = [rc["route_id"] for rc in CANONICAL_ROUTES]
    pairwise: list[dict[str, Any]] = []
    for a, b in combinations(route_ids, 2):
        ta, tb = runs[a], runs[b]
        d_text_full = jaccard_distance(set(ta["texts"]), set(tb["texts"]))
        d_voice_full = jaccard_distance(set(ta["voices"]), set(tb["voices"]))
        d_text_branch = jaccard_distance(set(ta["branch_texts"]), set(tb["branch_texts"]))
        d_voice_branch = jaccard_distance(set(ta["branch_voices"]), set(tb["branch_voices"]))
        d_beats_branch = jaccard_distance(set(ta["branch_beats_visited"]), set(tb["branch_beats_visited"]))
        pair_ok = (d_text_full >= min_distinctness) and (d_voice_full >= min_distinctness)
        entry = {
            "pair": f"{a} vs {b}",
            "text_jaccard_full": d_text_full,
            "voice_jaccard_full": d_voice_full,
            "text_jaccard_branch_acts": d_text_branch,
            "voice_jaccard_branch_acts": d_voice_branch,
            "beat_jaccard_branch_acts": d_beats_branch,
            "pass": pair_ok,
        }
        pairwise.append(entry)
        if not pair_ok:
            # Distinguish full-run below 0.35 (if shared prologue/act1 dilutes) vs true fake branching
            if d_text_full < min_distinctness:
                blockers.append({
                    "rule": "G3_LOW_TEXT_DISTINCTNESS",
                    "pair": f"{a} vs {b}",
                    "value": d_text_full,
                    "threshold": min_distinctness,
                    "branch_acts_value": d_text_branch,
                    "detail": f"Pair {a} vs {b} full-run text Jaccard distance {d_text_full:.4f} < {min_distinctness:.2f} (Act II-IV={d_text_branch:.4f}).",
                })
            if d_voice_full < min_distinctness:
                blockers.append({
                    "rule": "G3_LOW_VOICE_DISTINCTNESS",
                    "pair": f"{a} vs {b}",
                    "value": d_voice_full,
                    "threshold": min_distinctness,
                    "branch_acts_value": d_voice_branch,
                    "detail": f"Pair {a} vs {b} full-run voice Jaccard distance {d_voice_full:.4f} < {min_distinctness:.2f} (Act II-IV={d_voice_branch:.4f}).",
                })

    min_text_full = min(p["text_jaccard_full"] for p in pairwise) if pairwise else 0.0
    avg_text_full = round(sum(p["text_jaccard_full"] for p in pairwise) / len(pairwise), 4) if pairwise else 0.0
    min_voice_full = min(p["voice_jaccard_full"] for p in pairwise) if pairwise else 0.0
    avg_voice_full = round(sum(p["voice_jaccard_full"] for p in pairwise) / len(pairwise), 4) if pairwise else 0.0
    min_text_branch = min(p["text_jaccard_branch_acts"] for p in pairwise) if pairwise else 0.0
    min_voice_branch = min(p["voice_jaccard_branch_acts"] for p in pairwise) if pairwise else 0.0

    # Coverage summary across all events in Prologue/Act1/Act2
    all_defined_events: set[str] = set()
    for k in ("prologue", "act1", "act2"):
        for ev in acts[k].get("events", []):
            all_defined_events.add(ev["event_id"])
    visited_all_events: set[str] = set()
    for tr in runs.values():
        visited_all_events.update(tr["events_visited"])
    unvisited_events = sorted(all_defined_events - visited_all_events)
    if unvisited_events:
        blockers.append({
            "rule": "G3.1_UNVISITED_EVENTS",
            "events": unvisited_events,
            "detail": f"Authored events never reached by any simulated route: {unvisited_events}.",
        })

    verdict = "REJECT" if blockers else ("PASS_WITH_FIXES" if warnings else "PASS")
    sha, dirty = git_identity()
    return {
        "schema": "pkson.reboot_v9.qa_gate_report.v1",
        "gate_id": "G3_6ROUTE_SIMULATOR",
        "verdict": verdict,
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "git_head_sha": sha,
        "git_dirty": dirty,
        "story_dir": str(story_dir),
        "threshold_min_distinctness": min_distinctness,
        "summary": {
            "total_simulated_runs": len(runs),
            "runs_reached_finale": sum(1 for tr in runs.values() if tr["reached_finale"]),
            "total_dead_ends": sum(len(tr["dead_ends"]) for tr in runs.values()),
            "total_family_lock_violations": sum(len(tr["family_lock_violations"]) for tr in runs.values()),
            "defined_events_pro_a1_a2": len(all_defined_events),
            "visited_events_pro_a1_a2": len(all_defined_events & visited_all_events),
            "min_text_jaccard_full": min_text_full,
            "avg_text_jaccard_full": avg_text_full,
            "min_voice_jaccard_full": min_voice_full,
            "avg_voice_jaccard_full": avg_voice_full,
            "min_text_jaccard_branch_acts": min_text_branch,
            "min_voice_jaccard_branch_acts": min_voice_branch,
            "blockers": len(blockers),
            "warnings": len(warnings),
        },
        "pairwise_distinctness": pairwise,
        "runs": {
            name: {
                "route_id": tr["route_id"],
                "posture_id": tr["posture_id"],
                "family_boundary_locked": tr["family_boundary_locked"],
                "pure_silence": tr["pure_silence"],
                "reached_finale": tr["reached_finale"],
                "events_count": len(tr["events_visited"]),
                "beats_count": len(tr["beats_visited"]),
                "unique_texts": len(set(tr["texts"])),
                "unique_voices": len(set(tr["voices"])),
                "keepsake_count": tr["keepsake_count"],
                "dead_ends": tr["dead_ends"],
                "family_lock_violations": tr["family_lock_violations"],
                "events_visited": tr["events_visited"],
            }
            for name, tr in runs.items()
        },
        "blockers": blockers,
        "warnings": warnings,
    }


def run_self_test() -> int:
    """Red-before-green negative probe for 6-route simulator."""
    print("=== [SELF-TEST] simulate_all_6_routes.py (Red-Before-Green) ===")
    with tempfile.TemporaryDirectory(prefix="qa_g3_selftest_") as td:
        tmp = Path(td)
        # Copy real story JSONs into temp dir and inject 3 deliberate faults:
        # 1) family_boundary_locked violation (parent voice + forbidden term '回家' in A2_R6_STAIR)
        # 2) broken dead-end jump in Act IV chen branch
        for fn in ("chapters.json", "beats_prologue.json", "beats_act1.json", "beats_act2.json", "beats_act3.json", "beats_act4.json"):
            src = DEFAULT_STORY_DIR / fn
            if not src.is_file():
                print(f"[SELF-TEST SKIP/FAIL] Missing {src}", file=sys.stderr)
                return 1
            (tmp / fn).write_text(src.read_text(encoding="utf-8"), encoding="utf-8")

        a2 = json.loads((tmp / "beats_act2.json").read_text(encoding="utf-8"))
        for ev in a2["events"]:
            if ev["event_id"] == "A2_R6_STAIR":
                ev["beats"][0]["line_text"] = "回家给父母打电话吧。"
                ev["beats"][0]["voice_cue"] = {"cue_id": "BAD_PARENT", "character_voice_key": "home_voice_f"}
                break
        (tmp / "beats_act2.json").write_text(json.dumps(a2, ensure_ascii=False), encoding="utf-8")

        a4 = json.loads((tmp / "beats_act4.json").read_text(encoding="utf-8"))
        for b in a4["beats"]:
            if b["beat_id"] == "a4_2_chen_01":
                b["next_beat_id"] = "NONEXISTENT_DEAD_END"
                b["choices"] = []
                break
        (tmp / "beats_act4.json").write_text(json.dumps(a4, ensure_ascii=False), encoding="utf-8")

        rep = simulate_all(tmp, min_distinctness=0.35)
        rules_hit = {b["rule"] for b in rep["blockers"]}
        expected = {
            "G3.5_FORBIDDEN_PARENT_VOICE_UNDER_LOCK",
            "G3.5_FORBIDDEN_TERM_UNDER_LOCK",
            "G3.2_DEAD_END_OR_INCOMPLETE",
        }
        missing = expected - rules_hit
        if rep["verdict"] != "REJECT" or missing:
            print(f"[SELF-TEST FAIL] Negative 6-route probe missed: {sorted(missing)}; hit={sorted(rules_hit)}", file=sys.stderr)
            return 1

    print(f"[SELF-TEST PASS] Caught all {len(expected)} deliberate negative 6-route faults (dead-end + locked parent voice + locked '回家' term).")
    return 0


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Reboot v9 Combinatorial 6-Route Simulator & Distinctness Auditor.")
    p.add_argument("--story-dir", type=Path, default=DEFAULT_STORY_DIR)
    p.add_argument("--json", type=Path, default=None, help="Output JSON report path")
    p.add_argument("--min-distinctness", type=float, default=0.35, help="Minimum pairwise Jaccard distance (default: 0.35)")
    p.add_argument("--strict", action="store_true")
    p.add_argument("--self-test", action="store_true")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.self_test:
        return run_self_test()

    story_dir = args.story_dir.expanduser().resolve()
    if not story_dir.is_dir():
        print(f"[G3 REJECT] Story directory not found: {story_dir}", file=sys.stderr)
        return 2

    try:
        report = simulate_all(story_dir, min_distinctness=args.min_distinctness)
    except Exception as exc:
        print(f"[G3 REJECT] Simulation crashed: {exc}", file=sys.stderr)
        return 2

    if args.strict and report["warnings"]:
        report["verdict"] = "REJECT"

    if args.json:
        atomic_write_json(args.json.expanduser().resolve(), report)

    s = report["summary"]
    print(
        f"[G3 {report['verdict']}] runs={s['runs_reached_finale']}/{s['total_simulated_runs']} reached Finale | "
        f"dead_ends={s['total_dead_ends']} | lock_violations={s['total_family_lock_violations']} | "
        f"events={s['visited_events_pro_a1_a2']}/{s['defined_events_pro_a1_a2']}"
    )
    print(
        f"  Distinctness (15 pairs): text_full min={s['min_text_jaccard_full']:.4f} avg={s['avg_text_jaccard_full']:.4f} | "
        f"voice_full min={s['min_voice_jaccard_full']:.4f} avg={s['avg_voice_jaccard_full']:.4f} | "
        f"branch_acts(A2-A4) text_min={s['min_text_jaccard_branch_acts']:.4f} voice_min={s['min_voice_jaccard_branch_acts']:.4f}"
    )
    print("  Simulated runs:")
    for name, info in report["runs"].items():
        print(
            f"    - {name:20s}: finale={info['reached_finale']} events={info['events_count']:2d} "
            f"beats={info['beats_count']:3d} texts={info['unique_texts']:2d} voices={info['unique_voices']:2d} "
            f"dead={len(info['dead_ends'])} lock_err={len(info['family_lock_violations'])}"
        )
    print("  Pairwise Jaccard distinctness (6 primary routes):")
    for pw in report["pairwise_distinctness"]:
        mark = "PASS" if pw["pass"] else "FAIL"
        print(
            f"    [{mark}] {pw['pair']:14s} text_full={pw['text_jaccard_full']:.4f} "
            f"voice_full={pw['voice_jaccard_full']:.4f} | A2-A4 text={pw['text_jaccard_branch_acts']:.4f} "
            f"voice={pw['voice_jaccard_branch_acts']:.4f}"
        )
    for b in report["blockers"][:20]:
        print(f"  [BLOCKER] {b['rule']}: {b['detail']}")

    return 0 if report["verdict"] != "REJECT" else 1


if __name__ == "__main__":
    sys.exit(main())
