#!/usr/bin/env python3
"""Reboot v9 Gate G1 & G3 Static Verifier: Subtitles, Choices, Copy Hygiene & Story Graph Reachability.

Enforces canonical Reboot v9 rules on:
  1) Production Markdown scripts (e.g. docs/reboot_v9/scripts/*.md)
  2) Runtime JSON story graphs / beat tables (e.g. game/data/**/*.json)

Checks:
  - Single-line subtitles: <= 22 visible chars target, <= 28 hard cap (configurable).
  - Choice pills: <= 8 visible chars target, <= 12 hard cap (configurable).
  - Zero banned chicken-soup / therapy-speak / AI-sycophancy / legacy word-tile / dev-leak strings
    (with properly escaped literal `\\[To be designed\\]`).
  - Zero `family_boundary_locked` violations (no parent warm-source routing, no forced reconciliation).
  - Real BFS/DFS reachability & dead-end check on JSON story graphs.
  - Built-in `--self-test` red-before-green negative probe proving every detector fails on violations.

Exit codes:
  0 = PASS (or PASS_WITH_FIXES unless --strict)
  1 = REJECT (blocking violation found)
  2 = Invalid CLI / missing input path
"""

from __future__ import annotations

import argparse
from collections import deque
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from typing import Any


REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_SCRIPTS_DIR = REPO_ROOT / "docs" / "reboot_v9" / "scripts"

# Hard caps aligned with Reboot v9 Canonical Lock (#20 / #21)
SUBTITLE_TARGET_CHARS = 22
SUBTITLE_HARD_CAP_CHARS = 28
CHOICE_TARGET_CHARS = 8
CHOICE_HARD_CAP_CHARS = 12

# Properly escaped legacy / dev-leak patterns (fixes SUP-7 R7 unescaped `[To be designed]`)
DEV_AND_LEGACY_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("legacy_title_unruly_words", re.compile(r"字不听话")),
    ("legacy_wordboard", re.compile(r"\b(?:WordBoard|WordTile|word_board|word_tile)\b")),
    ("legacy_word_tile_cn", re.compile(r"词块|字块棋盘|拼字格")),
    ("legacy_lvl_id", re.compile(r"\bLVL_\d+\b")),
    ("legacy_entry_id", re.compile(r"#e_[a-zA-Z0-9_]+")),
    ("dev_todo_marker", re.compile(r"\b(?:TODO|FIXME|TBD|PLACEHOLDER|Lorem\s+ipsum)\b")),
    ("unfilled_template_marker", re.compile(r"\[To be designed\]", re.IGNORECASE)),
]

# Anti-cringe blacklist from docs/reboot_v9/narrative/03_anti_cringe_writing_guide.md & #8/#20
BANNED_COPY_PHRASES: list[str] = [
    "一切都会好起来的",
    "你值得被温柔以待",
    "你值得被爱",
    "爱自己，是终身浪漫的开始",
    "学会爱自己",
    "先爱自己",
    "与原生家庭和解",
    "原生家庭创伤",
    "自我疗愈",
    "情绪价值",
    "建立边界感",
    "允许一切发生",
    "接纳自己",
    "内耗",
    "孤独碎成星河",
    "灵魂漏雨",
    "月光缝补伤口",
    "你真的已经很棒了",
    "我懂你的感受",
    "这是一个非常勇敢的选择",
    "谢谢你愿意和我分享",
    "我会一直陪着你",
    "你终于学会了爱自己",
    "原来一直有人爱着你",
    "这一刻，你与过去和解了",
    "正能量",
    "治愈系",
    "你必须原谅",
    "星辰大海",
]

# Forbidden reconciliation / toxic-parent triggers when family_boundary_locked == true
FAMILY_LOCK_FORBIDDEN_PHRASES: list[str] = [
    "回家和解",
    "回去和解",
    "与父母和解",
    "给父母打电话",
    "给家里打个电话",
    "联系父母",
    "原谅父母",
    "原谅他们",
    "他们其实也很爱你",
    "爸爸妈妈也是为你好",
    "父母都是为你好",
]

FAMILY_LOCK_FORBIDDEN_ROLES: set[str] = {
    "mother",
    "father",
    "home_voice_f",
    "home_voice_m",
    "parent",
    "parents",
}

TUTORIAL_BANNER_PATTERNS: list[re.Pattern[str]] = [
    re.compile(r"新手引导|操作指南|操作教程|提示：点击|按住此处以|请点击屏幕继续"),
]

# Markdown helper patterns
RE_SUB_BULLET = re.compile(
    r"^\s*[-*]\s+\*\*SUB\*\*\s*(?:`[^`]+`\s*)?[：:]\s*(.+?)\s*$"
)
RE_INLINE_SUB_TAG = re.compile(r"`([A-Z0-9_]+_S\d+[a-z]?)`\s*[：:]\s*`([^`]+)`")
RE_CODE_SPAN = re.compile(r"`([^`]+)`")
RE_QUOTED_CN = re.compile(r"[「“]([^」”]+)[」”]")
RE_BBCODE = re.compile(r"\[/?[a-zA-Z0-9_=,#\s-]+\]")
RE_MD_HEADING = re.compile(r"^(#{1,6})\s+(.+?)\s*$")
RE_TABLE_SEP = re.compile(r"^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)+\|?\s*$")

# Meta/non-dialogue phrases in Markdown script cells (not actual rendered subtitles)
NON_SUBTITLE_CELL_PREFIXES = (
    "无",
    "—",
    "-",
    "见 ",
    "见§",
    "见 ",
    "同上",
    "按",
    "空",
    "（无",
    "(无",
    "不配",
    "静音",
    "屏幕字不进字幕",
    "纸面自明",
)

# Headings that contain normative rules/constraints rather than authored dialogue lines
META_SECTION_KEYWORDS = (
    "硬约束",
    "交稿纪律",
    "强制不变量",
    "全局条件",
    "安全边界",
    "家庭边界锁叠加",
    "隐式姿态",
    "隐式轨",
    "六条路线",
    "跨幕物证",
    "声音与拟音",
    "场次总览",
    "视觉基调",
    "自检",
    "验收",
    "选角锁",
    "禁止项",
    "边界与禁区",
)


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


def strip_markup(text: str) -> str:
    cleaned = RE_BBCODE.sub("", text)
    cleaned = cleaned.replace("**", "").replace("`", "")
    return cleaned.strip()


def visible_char_count(text: str) -> int:
    """Count visible characters excluding BBCode and whitespace."""
    cleaned = strip_markup(text)
    cleaned = re.sub(r"\s+", "", cleaned)
    return len(cleaned)


def split_md_table_row(line: str) -> list[str]:
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|"):
        s = s[:-1]
    return [c.strip() for c in s.split("|")]


def is_meta_heading(heading_stack: list[str]) -> bool:
    joined = " / ".join(heading_stack)
    return any(kw in joined for kw in META_SECTION_KEYWORDS)


def extract_clean_subtitle_candidates(raw_cell: str) -> list[str]:
    """Extract actual authored subtitle strings from a Markdown table cell or bullet."""
    s = raw_cell.strip()
    if not s:
        return []
    # Strip trailing parenthetical stage notes like `（说完隐）` or `(可选)`
    for pref in NON_SUBTITLE_CELL_PREFIXES:
        if s == pref or s.startswith(pref + "。") or s.startswith(pref + "，") or s.startswith(pref + "（"):
            return []
    if s.startswith("见") and len(s) <= 18:
        return []

    # Case 1: explicit `ID`：`subtitle` pairs inside cell
    tagged = RE_INLINE_SUB_TAG.findall(s)
    if tagged:
        return [t[1].strip() for t in tagged if t[1].strip()]

    # Case 2: cell wrapped entirely in backticks or quotes
    if s.startswith("`") and s.endswith("`") and s.count("`") == 2:
        inner = s[1:-1].strip()
        return [inner] if inner else []

    # Case 3: quoted phrases `「...」` when cell also has stage directions
    quotes = RE_QUOTED_CN.findall(s)
    if quotes and ("（" in s or "：" in s or "/" in s or "或" in s):
        return [q.strip() for q in quotes if q.strip()]

    # Case 4: split alternative variants separated by ` / `
    if " / " in s and not s.startswith("http"):
        parts = [p.strip() for p in s.split(" / ") if p.strip()]
        out: list[str] = []
        for p in parts:
            if not any(p.startswith(pref) for pref in NON_SUBTITLE_CELL_PREFIXES):
                out.append(strip_markup(p))
        return [x for x in out if x]

    cleaned = strip_markup(s)
    # Remove trailing meta annotations like `（仅粤语）`
    cleaned = re.sub(r"（[^）]{1,18}）$", "", cleaned).strip()
    return [cleaned] if cleaned else []


def check_text_hygiene(
    text: str,
    location: str,
    kind: str,
    blockers: list[dict[str, Any]],
    warnings: list[dict[str, Any]],
    *,
    is_family_locked_context: bool = False,
    subtitle_target: int = SUBTITLE_TARGET_CHARS,
    subtitle_hard: int = SUBTITLE_HARD_CAP_CHARS,
    choice_target: int = CHOICE_TARGET_CHARS,
    choice_hard: int = CHOICE_HARD_CAP_CHARS,
    ironic_quote: bool = False,
) -> None:
    raw = text.strip()
    if not raw:
        return

    # 1. Single-line & length limits
    if kind == "subtitle":
        if "\n" in raw or "\\n" in raw:
            blockers.append({
                "rule": "G1.1_SINGLE_LINE",
                "location": location,
                "text": raw,
                "detail": "Subtitle spans multiple lines; canonical rule enforces exactly 1 line.",
            })
        n = visible_char_count(raw)
        if n > subtitle_hard:
            blockers.append({
                "rule": "G1.1_SUBTITLE_HARD_CAP",
                "location": location,
                "chars": n,
                "limit": subtitle_hard,
                "text": raw,
                "detail": f"Subtitle length {n} exceeds hard cap {subtitle_hard}.",
            })
        elif n > subtitle_target:
            warnings.append({
                "rule": "G1.1_SUBTITLE_TARGET",
                "location": location,
                "chars": n,
                "target": subtitle_target,
                "text": raw,
                "detail": f"Subtitle length {n} exceeds preferred target {subtitle_target} (within hard cap {subtitle_hard}).",
            })
    elif kind == "choice":
        if "\n" in raw or "\\n" in raw:
            blockers.append({
                "rule": "G1.1_CHOICE_SINGLE_LINE",
                "location": location,
                "text": raw,
                "detail": "Choice pill spans multiple lines.",
            })
        n = visible_char_count(raw)
        if n > choice_hard:
            blockers.append({
                "rule": "G1.1_CHOICE_HARD_CAP",
                "location": location,
                "chars": n,
                "limit": choice_hard,
                "text": raw,
                "detail": f"Choice label length {n} exceeds hard cap {choice_hard}.",
            })
        elif n > choice_target:
            warnings.append({
                "rule": "G1.1_CHOICE_TARGET",
                "location": location,
                "chars": n,
                "target": choice_target,
                "text": raw,
                "detail": f"Choice label length {n} exceeds preferred target {choice_target} (within hard cap {choice_hard}).",
            })

    # 2. Legacy / dev-leak patterns
    for pat_name, pat in DEV_AND_LEGACY_PATTERNS:
        m = pat.search(raw)
        if m:
            blockers.append({
                "rule": f"G1.4_DEV_OR_LEGACY_{pat_name.upper()}",
                "location": location,
                "match": m.group(0),
                "text": raw,
                "detail": f"Forbidden dev/legacy marker '{m.group(0)}' found in player-facing {kind}.",
            })

    # 3. Tutorial banner ban
    for tpat in TUTORIAL_BANNER_PATTERNS:
        m = tpat.search(raw)
        if m:
            blockers.append({
                "rule": "G1.3_TUTORIAL_BANNER",
                "location": location,
                "match": m.group(0),
                "text": raw,
                "detail": f"Cluttered tutorial banner wording '{m.group(0)}' is forbidden.",
            })

    # 4. Anti-cringe / chicken-soup / therapy-speak ban
    if not ironic_quote:
        for phrase in BANNED_COPY_PHRASES:
            if phrase in raw:
                blockers.append({
                    "rule": "G1.5_BANNED_CLICHE_OR_THERAPY",
                    "location": location,
                    "match": phrase,
                    "text": raw,
                    "detail": f"Forbidden chicken-soup/therapy-speak/AI-sycophancy phrase '{phrase}'.",
                })

    # 5. Family boundary safety valve check
    if is_family_locked_context:
        for phrase in FAMILY_LOCK_FORBIDDEN_PHRASES:
            if phrase in raw:
                blockers.append({
                    "rule": "G3.5_FAMILY_BOUNDARY_VIOLATION",
                    "location": location,
                    "match": phrase,
                    "text": raw,
                    "detail": f"Forbidden reconciliation/parent phrase '{phrase}' inside family_boundary_locked context.",
                })


def audit_markdown_script(
    md_path: Path,
    blockers: list[dict[str, Any]],
    warnings: list[dict[str, Any]],
    *,
    subtitle_target: int,
    subtitle_hard: int,
    choice_target: int,
    choice_hard: int,
) -> dict[str, Any]:
    lines = md_path.read_text(encoding="utf-8").splitlines()
    rel = str(md_path.relative_to(REPO_ROOT)) if md_path.is_relative_to(REPO_ROOT) else str(md_path)

    heading_stack: list[tuple[int, str]] = []
    in_code_block = False
    in_choice_list = False
    table_headers: list[str] = []
    table_sub_cols: list[int] = []
    table_choice_cols: list[int] = []
    table_route_col: int | None = None
    in_table = False

    subtitles_checked = 0
    choices_checked = 0
    max_sub_chars = 0
    max_choice_chars = 0
    silent_beat_mentions = 0
    total_beat_headings = 0

    for idx, line in enumerate(lines, start=1):
        stripped = line.strip()
        if stripped.startswith("```"):
            in_code_block = not in_code_block
            in_table = False
            in_choice_list = False
            continue
        if in_code_block:
            headings_text = [h[1] for h in heading_stack]
            if is_meta_heading(headings_text) or any("附录" in h for h in headings_text):
                continue
            # Support Act IV fenced `字幕：...` blocks
            if re.match(r"^字幕[：:]", stripped):
                rhs = re.sub(r"^字幕[：:]\s*", "", stripped)
                rhs = re.split(r"\s+—\s+\d+", rhs, maxsplit=1)[0].strip()
                for cand in extract_clean_subtitle_candidates(rhs):
                    subtitles_checked += 1
                    max_sub_chars = max(max_sub_chars, visible_char_count(cand))
                    check_text_hygiene(
                        cand,
                        f"{rel}:{idx}",
                        "subtitle",
                        blockers,
                        warnings,
                        is_family_locked_context=any(
                            k in " ".join(headings_text) for k in ("T6", "family_boundary_locked", "保护")
                        ),
                        subtitle_target=subtitle_target,
                        subtitle_hard=subtitle_hard,
                        choice_target=choice_target,
                        choice_hard=choice_hard,
                    )
            # Support universal ledger entries under 实事手账 (must be safe under family_boundary_locked!)
            elif any("手账" in h for h in headings_text) and re.match(r"^[-*]\s+", stripped):
                entry_txt = re.sub(r"^[-*]\s+", "", stripped).strip()
                check_text_hygiene(
                    entry_txt,
                    f"{rel}:{idx}",
                    "ledger",
                    blockers,
                    warnings,
                    is_family_locked_context=True,
                    subtitle_target=subtitle_target,
                    subtitle_hard=subtitle_hard,
                    choice_target=choice_target,
                    choice_hard=choice_hard,
                )
                if "回家" in entry_txt:
                    blockers.append({
                        "rule": "G3.5_FAMILY_BOUNDARY_LEDGER_TERM",
                        "location": f"{rel}:{idx}",
                        "match": "回家",
                        "text": entry_txt,
                        "detail": "Universal ledger entry contains forbidden '回家' term reachable under family_boundary_locked=true.",
                    })
            continue

        hm = RE_MD_HEADING.match(stripped)
        if hm:
            lvl = len(hm.group(1))
            title = hm.group(2)
            while heading_stack and heading_stack[-1][0] >= lvl:
                heading_stack.pop()
            heading_stack.append((lvl, title))
            in_table = False
            in_choice_list = False
            if re.search(r"拍\s*\d+|BEAT", title):
                total_beat_headings += 1
                if "无字" in title or "沉默" in title or "呼吸" in title:
                    silent_beat_mentions += 1
            continue

        headings_text = [h[1] for h in heading_stack]
        meta_section = is_meta_heading(headings_text)
        family_locked_heading = any(
            k in " ".join(headings_text) for k in ("T6", "family_boundary_locked", "A2_R6_STAIR", "保护轨")
        )

        # Detect `选项：` bullet list in Act IV style scripts
        if not meta_section and re.match(r"^(?:\*\*)?(?:选项|胶囊|玩家选择|可点胶囊)(?:\*\*)?[：:]\s*$", stripped):
            in_choice_list = True
            in_table = False
            continue

        if in_choice_list:
            bm = re.match(r"^[-*]\s+(.+?)\s*$", stripped)
            if bm:
                raw_choice = bm.group(1)
                # Strip trailing explanation after `：` / `—` / `（`
                choice_txt = re.split(r"[：:—–]|（|\(", raw_choice, maxsplit=1)[0].strip()
                choice_txt = strip_markup(choice_txt)
                if choice_txt:
                    choices_checked += 1
                    max_choice_chars = max(max_choice_chars, visible_char_count(choice_txt))
                    check_text_hygiene(
                        choice_txt,
                        f"{rel}:{idx}",
                        "choice",
                        blockers,
                        warnings,
                        is_family_locked_context=family_locked_heading,
                        subtitle_target=subtitle_target,
                        subtitle_hard=subtitle_hard,
                        choice_target=choice_target,
                        choice_hard=choice_hard,
                    )
                continue
            elif stripped:
                in_choice_list = False

        # Explicit `- **SUB** ...` bullet lines
        sm = RE_SUB_BULLET.match(line)
        if sm and not meta_section:
            for cand in extract_clean_subtitle_candidates(sm.group(1)):
                subtitles_checked += 1
                max_sub_chars = max(max_sub_chars, visible_char_count(cand))
                check_text_hygiene(
                    cand,
                    f"{rel}:{idx}",
                    "subtitle",
                    blockers,
                    warnings,
                    is_family_locked_context=family_locked_heading,
                    subtitle_target=subtitle_target,
                    subtitle_hard=subtitle_hard,
                    choice_target=choice_target,
                    choice_hard=choice_hard,
                )
            continue

        # Explicit standalone `字幕：...` lines (excluding meta-constraint lines)
        if not meta_section and re.match(r"^(?:\*\*)?字幕(?:\*\*)?[：:]", stripped):
            rhs = re.sub(r"^(?:\*\*)?字幕(?:\*\*)?[：:]\s*", "", stripped)
            for cand in extract_clean_subtitle_candidates(rhs):
                subtitles_checked += 1
                max_sub_chars = max(max_sub_chars, visible_char_count(cand))
                check_text_hygiene(
                    cand,
                    f"{rel}:{idx}",
                    "subtitle",
                    blockers,
                    warnings,
                    is_family_locked_context=family_locked_heading,
                    subtitle_target=subtitle_target,
                    subtitle_hard=subtitle_hard,
                    choice_target=choice_target,
                    choice_hard=choice_hard,
                )
            continue

        # Markdown tables
        if "|" in stripped and stripped.count("|") >= 2:
            if not in_table:
                cells = split_md_table_row(stripped)
                # Look ahead: next line must be separator row
                if idx < len(lines) and RE_TABLE_SEP.match(lines[idx]):
                    table_headers = cells
                    table_sub_cols = []
                    table_choice_cols = []
                    table_route_col = None
                    for ci, h in enumerate(cells):
                        hl = h.lower()
                        if any(k in h for k in ("字幕", "对白", "台词", "文本")) and "参考文本" not in h:
                            table_sub_cols.append(ci)
                        if any(k in h for k in ("胶囊", "选项文案", "按钮")) or hl in ("choice", "label"):
                            table_choice_cols.append(ci)
                        if any(k in h for k in ("轨", "route", "条件")):
                            table_route_col = ci
                    in_table = True
                    continue
            else:
                if RE_TABLE_SEP.match(stripped):
                    continue
                if meta_section:
                    continue
                cells = split_md_table_row(stripped)
                row_family_locked = family_locked_heading
                if table_route_col is not None and table_route_col < len(cells):
                    rcell = cells[table_route_col]
                    if "T6" in rcell or "family_boundary_locked" in rcell or "保护" in rcell:
                        row_family_locked = True
                for ci in table_sub_cols:
                    if ci < len(cells):
                        # Skip ambience-only rows in sound tables (`bus == Ambience`)
                        if any("Ambience" in c or "无声" in c for c in cells) and any(
                            "bus" in h.lower() for h in table_headers
                        ):
                            continue
                        for cand in extract_clean_subtitle_candidates(cells[ci]):
                            subtitles_checked += 1
                            max_sub_chars = max(max_sub_chars, visible_char_count(cand))
                            check_text_hygiene(
                                cand,
                                f"{rel}:{idx}",
                                "subtitle",
                                blockers,
                                warnings,
                                is_family_locked_context=row_family_locked,
                                subtitle_target=subtitle_target,
                                subtitle_hard=subtitle_hard,
                                choice_target=choice_target,
                                choice_hard=choice_hard,
                            )
                for ci in table_choice_cols:
                    if ci < len(cells):
                        c_raw = strip_markup(cells[ci])
                        if c_raw and not any(c_raw.startswith(p) for p in NON_SUBTITLE_CELL_PREFIXES):
                            for part in re.split(r"\s*/\s*", c_raw):
                                part = re.sub(r"（[^）]{1,18}）$", "", part).strip()
                                if part:
                                    choices_checked += 1
                                    max_choice_chars = max(max_choice_chars, visible_char_count(part))
                                    check_text_hygiene(
                                        part,
                                        f"{rel}:{idx}",
                                        "choice",
                                        blockers,
                                        warnings,
                                        is_family_locked_context=row_family_locked,
                                        subtitle_target=subtitle_target,
                                        subtitle_hard=subtitle_hard,
                                        choice_target=choice_target,
                                        choice_hard=choice_hard,
                                    )
        else:
            in_table = False

        # Scan full authored script lines outside meta-rules for dev/legacy markers like [To be designed], TODO, 字不听话
        if not meta_section:
            for pat_name, pat in DEV_AND_LEGACY_PATTERNS:
                if pat_name in ("legacy_word_tile_cn", "legacy_title_unruly_words") and (
                    "零字块" in stripped or "零拼字格" in stripped or "替代" in stripped or "禁用" in stripped
                ):
                    continue
                m = pat.search(stripped)
                if m:
                    blockers.append({
                        "rule": f"G1.4_DEV_OR_LEGACY_{pat_name.upper()}",
                        "location": f"{rel}:{idx}",
                        "match": m.group(0),
                        "text": stripped[:120],
                        "detail": f"Forbidden marker '{m.group(0)}' in production script.",
                    })

    return {
        "file": rel,
        "subtitles_checked": subtitles_checked,
        "choices_checked": choices_checked,
        "max_subtitle_chars": max_sub_chars,
        "max_choice_chars": max_choice_chars,
        "beat_headings": total_beat_headings,
        "silent_beat_headings": silent_beat_mentions,
    }


def _collect_edge_targets(obj: Any) -> list[str]:
    targets: list[str] = []
    if not isinstance(obj, dict):
        return targets
    for key in ("next_scene_id", "target_scene_id", "next_event_id", "target_event_id", "next_id", "to", "target"):
        val = obj.get(key)
        if isinstance(val, str) and val.strip():
            targets.append(val.strip())
    for list_key in ("branches", "transitions", "edges", "choices", "options", "branch_rules"):
        arr = obj.get(list_key)
        if isinstance(arr, list):
            for item in arr:
                targets.extend(_collect_edge_targets(item))
    return targets


def _is_family_locked_node(node: dict[str, Any]) -> bool:
    cond = node.get("conditions") or node.get("condition") or {}
    if isinstance(cond, dict) and cond.get("family_boundary_locked") is True:
        return True
    if node.get("family_boundary_locked") is True:
        return True
    rf = node.get("route_filter")
    if isinstance(rf, dict):
        req = rf.get("required_flags") or []
        if isinstance(req, list) and "family_boundary_locked" in req:
            return True
        routes = rf.get("match_routes") or []
        if isinstance(routes, list) and any(str(r).upper() in ("T6", "T6_FAMILY_LOCK", "F-C") for r in routes):
            return True
    req_flags = node.get("required_flags") or []
    if isinstance(req_flags, list) and "family_boundary_locked" in req_flags:
        return True
    track = str(node.get("track_id") or node.get("route") or "").upper()
    if track in ("T6", "T6_FAMILY_LOCK", "F-C"):
        return True
    return False


def audit_json_story_graph(
    json_path: Path,
    blockers: list[dict[str, Any]],
    warnings: list[dict[str, Any]],
    *,
    subtitle_target: int,
    subtitle_hard: int,
    choice_target: int,
    choice_hard: int,
) -> dict[str, Any]:
    rel = str(json_path.relative_to(REPO_ROOT)) if json_path.is_relative_to(REPO_ROOT) else str(json_path)
    try:
        data = json.loads(json_path.read_text(encoding="utf-8"))
    except Exception as exc:
        blockers.append({
            "rule": "G1_JSON_PARSE_ERROR",
            "location": rel,
            "detail": f"Invalid JSON: {exc}",
        })
        return {"file": rel, "error": str(exc)}

    # Skip non-story manifests (audio manifests, schema contracts, etc.)
    if isinstance(data, dict) and (
        "canonical_buses" in data
        or "schema_contract" in json_path.name
        or "voice_manifest" in json_path.name
    ):
        return {"file": rel, "skipped": True, "reason": "non_story_manifest"}

    scenes_raw: list[dict[str, Any]] = []
    if isinstance(data, dict):
        for arr_key in ("scenes", "events", "nodes"):
            if isinstance(data.get(arr_key), list):
                scenes_raw = [s for s in data[arr_key] if isinstance(s, dict)]
                break
        if not scenes_raw and ("scene_id" in data or "event_id" in data or "beats" in data):
            scenes_raw = [data]
    elif isinstance(data, list):
        scenes_raw = [
            s for s in data
            if isinstance(s, dict) and ("scene_id" in s or "event_id" in s or "id" in s or "beats" in s)
        ]

    if not scenes_raw:
        return {"file": rel, "skipped": True, "reason": "not_a_story_graph"}

    nodes_by_id: dict[str, dict[str, Any]] = {}
    subtitles_checked = 0
    choices_checked = 0
    max_sub_chars = 0
    max_choice_chars = 0
    silent_beats = 0
    total_beats = 0

    for i, sc in enumerate(scenes_raw):
        sid = str(sc.get("event_id") or sc.get("scene_id") or sc.get("id") or f"scene_{i}")
        if sid in nodes_by_id:
            blockers.append({
                "rule": "G3.1_DUPLICATE_SCENE_ID",
                "location": f"{rel}#{sid}",
                "detail": f"Duplicate scene/event id '{sid}'.",
            })
        nodes_by_id[sid] = sc

        sc_locked = _is_family_locked_node(sc)
        if sc_locked and sc.get("is_family_reconcile_prompt") is True:
            blockers.append({
                "rule": "G3.5_FAMILY_BOUNDARY_RECONCILE_PROMPT",
                "location": f"{rel}#{sid}",
                "detail": "Scene sets is_family_reconcile_prompt=true under family_boundary_locked=true.",
            })

        # Audit beats
        beats = sc.get("beats") if isinstance(sc.get("beats"), list) else []
        for bi, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            total_beats += 1
            bid = str(beat.get("beat_id") or beat.get("id") or f"beat_{bi}")
            loc = f"{rel}#{sid}.{bid}"
            beat_locked = sc_locked or _is_family_locked_node(beat)

            # Check voice role routing under family_boundary_locked
            voice_obj = beat.get("voice_cue") if isinstance(beat.get("voice_cue"), dict) else {}
            role_keys = [
                str(beat.get("speaker_branch_id") or ""),
                str(beat.get("role_pool") or ""),
                str(voice_obj.get("speaker_branch_id") or ""),
                str(voice_obj.get("role_pool") or ""),
                str(voice_obj.get("character_voice_key") or ""),
            ]
            if beat_locked and any(rk in FAMILY_LOCK_FORBIDDEN_ROLES for rk in role_keys):
                blockers.append({
                    "rule": "G3.5_FAMILY_BOUNDARY_VOICE_ROUTE",
                    "location": loc,
                    "roles": [r for r in role_keys if r],
                    "detail": "Forbidden parent/home voice routed inside family_boundary_locked beat.",
                })

            sub_keys = ("line_text", "subtitle_text", "subtitle", "text", "text_zh", "line_text_yue")
            found_sub = False
            for sk in sub_keys:
                sub = beat.get(sk)
                if isinstance(sub, str) and sub.strip():
                    found_sub = True
                    subtitles_checked += 1
                    max_sub_chars = max(max_sub_chars, visible_char_count(sub))
                    check_text_hygiene(
                        sub,
                        f"{loc}.{sk}",
                        "subtitle",
                        blockers,
                        warnings,
                        is_family_locked_context=beat_locked,
                        subtitle_target=subtitle_target,
                        subtitle_hard=subtitle_hard,
                        choice_target=choice_target,
                        choice_hard=choice_hard,
                        ironic_quote=bool(beat.get("ironic_quote", False)),
                    )
            if not found_sub:
                silent_beats += 1

            choices = beat.get("choices") if isinstance(beat.get("choices"), list) else []
            for ci, ch in enumerate(choices):
                if not isinstance(ch, dict):
                    continue
                ctext = ch.get("label") or ch.get("label_text") or ch.get("pill_text") or ch.get("text") or ch.get("choice_text") or ""
                if isinstance(ctext, str) and ctext.strip():
                    choices_checked += 1
                    max_choice_chars = max(max_choice_chars, visible_char_count(ctext))
                    check_text_hygiene(
                        ctext,
                        f"{loc}.choice[{ci}]",
                        "choice",
                        blockers,
                        warnings,
                        is_family_locked_context=beat_locked,
                        subtitle_target=subtitle_target,
                        subtitle_hard=subtitle_hard,
                        choice_target=choice_target,
                        choice_hard=choice_hard,
                    )

        # Scene-level choices
        for ci, ch in enumerate(sc.get("choices", []) if isinstance(sc.get("choices"), list) else []):
            if isinstance(ch, dict):
                ctext = ch.get("label") or ch.get("label_text") or ch.get("pill_text") or ch.get("text") or ch.get("choice_text") or ""
                if isinstance(ctext, str) and ctext.strip():
                    choices_checked += 1
                    max_choice_chars = max(max_choice_chars, visible_char_count(ctext))
                    check_text_hygiene(
                        ctext,
                        f"{rel}#{sid}.choice[{ci}]",
                        "choice",
                        blockers,
                        warnings,
                        is_family_locked_context=sc_locked,
                        subtitle_target=subtitle_target,
                        subtitle_hard=subtitle_hard,
                        choice_target=choice_target,
                        choice_hard=choice_hard,
                    )

    # Real BFS reachability + dead-end check (when graph has > 1 node or explicit start id)
    unreachable: list[str] = []
    broken_edges: list[str] = []
    dead_ends: list[str] = []
    next_act_id = str(data.get("next_act_event_id") or "") if isinstance(data, dict) else ""
    finale_id = str(data.get("finale_event_id") or "") if isinstance(data, dict) else ""
    if len(nodes_by_id) > 1 or (isinstance(data, dict) and (data.get("start_scene_id") or data.get("start_event_id"))):
        start_id = (
            str(data.get("start_scene_id") or data.get("start_event_id"))
            if isinstance(data, dict) and (data.get("start_scene_id") or data.get("start_event_id"))
            else next(iter(nodes_by_id.keys()))
        )
        if start_id not in nodes_by_id:
            blockers.append({
                "rule": "G3.1_MISSING_START_SCENE",
                "location": rel,
                "start_scene_id": start_id,
                "detail": f"start_scene_id/start_event_id '{start_id}' not found in scenes/events.",
            })
        else:
            # Also seed any declared overlay/route entry events if top-level routes map exists
            visited: set[str] = {start_id}
            q: deque[str] = deque([start_id])
            if isinstance(data, dict) and isinstance(data.get("routes"), dict):
                for rmeta in data["routes"].values():
                    if isinstance(rmeta, dict):
                        reid = str(rmeta.get("event_id") or "")
                        if reid in nodes_by_id and reid not in visited:
                            visited.add(reid)
                            q.append(reid)
            while q:
                cur = q.popleft()
                sc = nodes_by_id[cur]
                targets = _collect_edge_targets(sc)
                is_ending = bool(
                    sc.get("is_ending")
                    or sc.get("ending_id")
                    or sc.get("kind") == "ending"
                    or (finale_id and cur == finale_id)
                )
                if not targets and not is_ending:
                    dead_ends.append(cur)
                for tgt in targets:
                    if next_act_id and tgt == next_act_id:
                        continue  # valid cross-act handoff
                    if tgt not in nodes_by_id:
                        broken_edges.append(f"{cur} -> {tgt}")
                    elif tgt not in visited:
                        visited.add(tgt)
                        q.append(tgt)
            unreachable = sorted(set(nodes_by_id.keys()) - visited)

        for node_id in unreachable:
            blockers.append({
                "rule": "G3.1_UNREACHABLE_SCENE",
                "location": f"{rel}#{node_id}",
                "detail": f"Scene/event '{node_id}' is unreachable from start node.",
            })
        for edge in broken_edges:
            blockers.append({
                "rule": "G3.2_BROKEN_TRANSITION_TARGET",
                "location": rel,
                "edge": edge,
                "detail": f"Transition targets nonexistent scene/event: {edge}.",
            })
        for node_id in dead_ends:
            blockers.append({
                "rule": "G3.2_DEAD_END_SCENE",
                "location": f"{rel}#{node_id}",
                "detail": f"Non-ending scene/event '{node_id}' has zero outgoing transitions.",
            })

    return {
        "file": rel,
        "scenes": len(nodes_by_id),
        "beats": total_beats,
        "silent_beats": silent_beats,
        "subtitles_checked": subtitles_checked,
        "choices_checked": choices_checked,
        "max_subtitle_chars": max_sub_chars,
        "max_choice_chars": max_choice_chars,
        "unreachable_count": len(unreachable),
        "broken_edges_count": len(broken_edges),
        "dead_ends_count": len(dead_ends),
    }


def run_self_test() -> int:
    """Red-before-green negative probe proving every detector catches deliberate violations."""
    print("=== [SELF-TEST] check_subtitles_and_scripts.py (Red-Before-Green) ===")
    with tempfile.TemporaryDirectory(prefix="qa_g1_selftest_") as td:
        tmp = Path(td)
        # 1. Negative JSON story graph triggering all major rules
        bad_graph = {
            "start_scene_id": "sc_open",
            "scenes": [
                {
                    "scene_id": "sc_open",
                    "next_scene_id": "sc_locked",
                    "beats": [
                        {"beat_id": "b1", "subtitle_text": "这是一条故意超过二十八个汉字硬上限的超级啰嗦电影字幕用来验证红灯捕获。"},
                        {"beat_id": "b2", "subtitle_text": "你值得被温柔以待。"},
                        {"beat_id": "b3", "subtitle_text": "[To be designed]"},
                        {"beat_id": "b4", "subtitle_text": "字不听话词块"},
                        {
                            "beat_id": "b5",
                            "subtitle_text": "热面好了。",
                            "choices": [{"label": "这是一个故意超过十二个字的超级长选项按钮"}],
                        },
                    ],
                },
                {
                    "scene_id": "sc_locked",
                    "conditions": {"family_boundary_locked": True},
                    "is_family_reconcile_prompt": True,
                    "is_ending": True,
                    "beats": [
                        {
                            "beat_id": "b_lock",
                            "role_pool": "mother",
                            "subtitle_text": "给父母打电话吧。",
                        }
                    ],
                },
                {
                    "scene_id": "sc_orphan_dead",
                    "is_ending": True,
                    "beats": [{"beat_id": "b_dead", "subtitle_text": "孤岛。"}],
                },
            ],
        }
        bad_path = tmp / "bad_story.json"
        bad_path.write_text(json.dumps(bad_graph, ensure_ascii=False, indent=2), encoding="utf-8")

        blockers: list[dict[str, Any]] = []
        warnings: list[dict[str, Any]] = []
        audit_json_story_graph(
            bad_path,
            blockers,
            warnings,
            subtitle_target=SUBTITLE_TARGET_CHARS,
            subtitle_hard=SUBTITLE_HARD_CAP_CHARS,
            choice_target=CHOICE_TARGET_CHARS,
            choice_hard=CHOICE_HARD_CAP_CHARS,
        )
        rules_hit = {b["rule"] for b in blockers}
        expected_rules = {
            "G1.1_SUBTITLE_HARD_CAP",
            "G1.1_CHOICE_HARD_CAP",
            "G1.4_DEV_OR_LEGACY_UNFILLED_TEMPLATE_MARKER",
            "G1.4_DEV_OR_LEGACY_LEGACY_TITLE_UNRULY_WORDS",
            "G1.5_BANNED_CLICHE_OR_THERAPY",
            "G3.5_FAMILY_BOUNDARY_RECONCILE_PROMPT",
            "G3.5_FAMILY_BOUNDARY_VOICE_ROUTE",
            "G3.5_FAMILY_BOUNDARY_VIOLATION",
            "G3.1_UNREACHABLE_SCENE",
        }
        missing = expected_rules - rules_hit
        if missing:
            print(f"[SELF-TEST FAIL] Negative graph missed rules: {sorted(missing)}", file=sys.stderr)
            return 1

        # 2. Positive clean graph (also verifies escaped `\[To be designed\]` does NOT flag normal English!)
        good_graph = {
            "start_scene_id": "sc_01",
            "scenes": [
                {
                    "scene_id": "sc_01",
                    "next_scene_id": "sc_02",
                    "beats": [
                        {"beat_id": "b1", "subtitle_text": "下一站，巷口。"},
                        {"beat_id": "b2", "subtitle_text": "Open the window."},
                        {
                            "beat_id": "b3",
                            "subtitle_text": "饭团要加热吗？",
                            "choices": [{"label": "热一下"}, {"label": "不用了"}],
                        },
                    ],
                },
                {
                    "scene_id": "sc_02",
                    "is_ending": True,
                    "beats": [{"beat_id": "b4", "subtitle_text": "天亮了。"}],
                },
            ],
        }
        good_path = tmp / "good_story.json"
        good_path.write_text(json.dumps(good_graph, ensure_ascii=False, indent=2), encoding="utf-8")
        g_blockers: list[dict[str, Any]] = []
        g_warnings: list[dict[str, Any]] = []
        audit_json_story_graph(
            good_path,
            g_blockers,
            g_warnings,
            subtitle_target=SUBTITLE_TARGET_CHARS,
            subtitle_hard=SUBTITLE_HARD_CAP_CHARS,
            choice_target=CHOICE_TARGET_CHARS,
            choice_hard=CHOICE_HARD_CAP_CHARS,
        )
        if g_blockers or g_warnings:
            print(f"[SELF-TEST FAIL] Clean graph raised false positives: {g_blockers} {g_warnings}", file=sys.stderr)
            return 1

    print(f"[SELF-TEST PASS] Caught all {len(expected_rules)} deliberate negative rules; 0 false positives on clean graph (incl. escaped [To be designed] check).")
    return 0


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Reboot v9 Subtitle, Copy Hygiene & Story Graph Verifier.")
    p.add_argument(
        "paths",
        nargs="*",
        type=Path,
        help=f"Markdown script or JSON story-graph files/directories (default: {DEFAULT_SCRIPTS_DIR})",
    )
    p.add_argument("--json", type=Path, default=None, help="Output path for JSON gate report")
    p.add_argument("--subtitle-target", type=int, default=SUBTITLE_TARGET_CHARS)
    p.add_argument("--subtitle-hard", type=int, default=SUBTITLE_HARD_CAP_CHARS)
    p.add_argument("--choice-target", type=int, default=CHOICE_TARGET_CHARS)
    p.add_argument("--choice-hard", type=int, default=CHOICE_HARD_CAP_CHARS)
    p.add_argument("--strict", action="store_true", help="Fail (exit 1) on target-exceeded warnings too")
    p.add_argument("--self-test", action="store_true", help="Run red-before-green negative/positive self-test")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.self_test:
        return run_self_test()

    input_paths = args.paths if args.paths else [DEFAULT_SCRIPTS_DIR]
    md_files: list[Path] = []
    json_files: list[Path] = []

    for raw_p in input_paths:
        p = raw_p.expanduser().resolve()
        if not p.exists():
            print(f"[G1 REJECT] Input path does not exist: {p}", file=sys.stderr)
            return 2
        if p.is_file():
            if p.suffix.lower() == ".md":
                md_files.append(p)
            elif p.suffix.lower() == ".json":
                json_files.append(p)
        else:
            md_files.extend(sorted(p.rglob("*.md")))
            json_files.extend(sorted(p.rglob("*.json")))

    if not md_files and not json_files:
        print("[G1 REJECT] No .md or .json files found to audit.", file=sys.stderr)
        return 2

    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    file_summaries: list[dict[str, Any]] = []

    for mf in md_files:
        file_summaries.append(
            audit_markdown_script(
                mf,
                blockers,
                warnings,
                subtitle_target=args.subtitle_target,
                subtitle_hard=args.subtitle_hard,
                choice_target=args.choice_target,
                choice_hard=args.choice_hard,
            )
        )
    for jf in json_files:
        file_summaries.append(
            audit_json_story_graph(
                jf,
                blockers,
                warnings,
                subtitle_target=args.subtitle_target,
                subtitle_hard=args.subtitle_hard,
                choice_target=args.choice_target,
                choice_hard=args.choice_hard,
            )
        )

    total_subs = sum(int(s.get("subtitles_checked", 0)) for s in file_summaries)
    total_choices = sum(int(s.get("choices_checked", 0)) for s in file_summaries)

    if blockers or (args.strict and warnings):
        verdict = "REJECT"
        rc = 1
    elif warnings:
        verdict = "PASS_WITH_FIXES"
        rc = 0
    else:
        verdict = "PASS"
        rc = 0

    sha, dirty = git_identity()
    report = {
        "schema": "pkson.reboot_v9.qa_gate_report.v1",
        "gate_id": "G1_G3_STATIC",
        "verdict": verdict,
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "git_head_sha": sha,
        "git_dirty": dirty,
        "limits": {
            "subtitle_target_chars": args.subtitle_target,
            "subtitle_hard_cap_chars": args.subtitle_hard,
            "choice_target_chars": args.choice_target,
            "choice_hard_cap_chars": args.choice_hard,
        },
        "summary": {
            "files_audited": len(file_summaries),
            "subtitles_checked": total_subs,
            "choices_checked": total_choices,
            "blockers": len(blockers),
            "warnings": len(warnings),
        },
        "files": file_summaries,
        "blockers": blockers,
        "warnings": warnings,
    }

    if args.json:
        atomic_write_json(args.json.expanduser().resolve(), report)

    print(
        f"[G1/G3 {verdict}] files={len(file_summaries)} subtitles={total_subs} choices={total_choices} "
        f"blockers={len(blockers)} warnings={len(warnings)}"
    )
    for s in file_summaries:
        if s.get("skipped"):
            continue
        print(
            f"  - {s['file']}: subs={s.get('subtitles_checked', 0)} (max={s.get('max_subtitle_chars', 0)}), "
            f"choices={s.get('choices_checked', 0)} (max={s.get('max_choice_chars', 0)})"
        )
    for b in blockers[:25]:
        print(f"  [BLOCKER] {b['rule']} @ {b['location']}: {b['detail']} ({b.get('text', '')[:60]})")
    if len(blockers) > 25:
        print(f"  ... (+{len(blockers) - 25} more blockers)")
    for w in warnings[:15]:
        print(f"  [WARN]    {w['rule']} @ {w['location']}: {w['detail']} ({w.get('text', '')[:60]})")
    if len(warnings) > 15:
        print(f"  ... (+{len(warnings) - 15} more warnings)")

    return rc


if __name__ == "__main__":
    sys.exit(main())
