#!/usr/bin/env python3
"""Paired Godot stdout/stderr log parser for Swarm v3 gates.

Inspired by WhiteTowerAI/ohmygame paired error extraction:
- Matches SCRIPT ERROR:, ERROR:, Parse Error:, Compile Error:, USER ERROR:
  and attaches the immediately following `at:` / GDScript stack line if present.
- Explicitly flags:
  * ObjectDB instances leaked
  * RID allocations leaked
  * resources still in use at exit
  * Parameter "fd" is null (missing font glyph)
  * Shader compilation failures
- Supports repeatable --ignore-pattern for known benign warnings/errors,
  while NEVER ignoring script_error, parse_error, missing_font_glyph,
  objectdb_leak, rid_leak, or shader_error.

Exit codes:
  0 = clean (no fatal issues)
  1 = fatal issue(s) found
  2 = usage / missing file error
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

ANSI_RE = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")

# Categories that --ignore-pattern is NEVER allowed to suppress.
NON_IGNORABLE_CATEGORIES = frozenset({
    "script_error",
    "parse_error",
    "shader_error",
    "missing_font_glyph",
    "objectdb_leak",
    "rid_leak",
    "resource_leak",
})

# Regexes evaluated in priority order.
PATTERN_RULES: list[tuple[str, re.Pattern[str]]] = [
    ("missing_font_glyph", re.compile(r'Parameter\s+"fd"\s+is\s+null', re.IGNORECASE)),
    ("objectdb_leak", re.compile(r"ObjectDB instances (?:were )?leaked", re.IGNORECASE)),
    ("rid_leak", re.compile(r"RID allocations (?:of type .* )?(?:were )?leaked", re.IGNORECASE)),
    ("resource_leak", re.compile(r"\bresources? still in use at exit", re.IGNORECASE)),
    (
        "shader_error",
        re.compile(
            r"(?:SHADER ERROR:|Shader compilation failed|Failed to compile shader|Error compiling shader|Shader\s+['\"].*['\"]\s+failed)",
            re.IGNORECASE,
        ),
    ),
    ("script_error", re.compile(r"^\s*SCRIPT ERROR:")),
    ("parse_error", re.compile(r"^\s*(?:Parse Error:|Compile Error:|GDScript::reload:.*Parse Error)", re.IGNORECASE)),
    ("user_error", re.compile(r"^\s*USER ERROR:")),
    ("error", re.compile(r"^\s*ERROR:")),
]

AT_LINE_RE = re.compile(r"^\s*(?:at:|GDScript backtrace|\[[0-9]+\]\s+)", re.IGNORECASE)
EXPLICIT_AT_RE = re.compile(r"^\s*at:\s*(.+)$", re.IGNORECASE)


def _configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="backslashreplace")


def classify_line(line: str) -> str | None:
    """Return the fatal category for a log line, or None if benign."""
    for category, pattern in PATTERN_RULES:
        if pattern.search(line):
            return category
    return None


def parse_log_file(
    path: Path,
    ignore_patterns: list[re.Pattern[str]],
) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    raw_bytes = path.read_bytes()
    text = raw_bytes.decode("utf-8", errors="replace")
    if text.startswith("\ufeff"):
        text = text[1:]
    text = ANSI_RE.sub("", text)
    lines = text.splitlines()

    findings: list[dict[str, Any]] = []
    ignored: list[dict[str, Any]] = []

    i = 0
    n = len(lines)
    while i < n:
        line = lines[i]
        category = classify_line(line)
        if category is None:
            i += 1
            continue

        message = line.strip()
        at_location: str | None = None
        extra_context: list[str] = []

        # Paired extraction: attach immediately following `at:` line (and any continuation backtrace line).
        j = i + 1
        while j < n:
            nxt = lines[j]
            m_at = EXPLICIT_AT_RE.match(nxt)
            if m_at:
                if at_location is None:
                    at_location = m_at.group(1).strip()
                else:
                    extra_context.append(nxt.strip())
                j += 1
                continue
            if AT_LINE_RE.match(nxt):
                extra_context.append(nxt.strip())
                j += 1
                continue
            break

        # If a generic ERROR: line has `Parameter "fd" is null`, upgrade to missing_font_glyph.
        combined_text = f"{message} {at_location or ''} {' '.join(extra_context)}"
        if re.search(r'Parameter\s+"fd"\s+is\s+null', combined_text, re.IGNORECASE):
            category = "missing_font_glyph"
        elif re.search(r"SHADER ERROR:|Shader compilation failed|Failed to compile shader", combined_text, re.IGNORECASE):
            category = "shader_error"
        elif re.search(r"\bParse Error:|\bCompile Error:", combined_text, re.IGNORECASE) and category == "error":
            category = "parse_error"

        ignorable = category not in NON_IGNORABLE_CATEGORIES
        entry: dict[str, Any] = {
            "category": category,
            "ignorable": ignorable,
            "file": path.as_posix(),
            "line": i + 1,
            "message": message,
        }
        if at_location is not None:
            entry["at"] = at_location
        if extra_context:
            entry["context"] = extra_context[:4]

        matched_ignore = None
        if ignorable and ignore_patterns:
            for pat in ignore_patterns:
                if pat.search(combined_text):
                    matched_ignore = pat.pattern
                    break

        if matched_ignore is not None:
            entry["ignored_by"] = matched_ignore
            ignored.append(entry)
        else:
            findings.append(entry)

        i = j if j > i + 1 else i + 1

    return findings, ignored


def build_summary(
    log_paths: list[Path],
    ignore_patterns: list[re.Pattern[str]],
) -> dict[str, Any]:
    counts: dict[str, int] = {
        "script_error": 0,
        "parse_error": 0,
        "shader_error": 0,
        "missing_font_glyph": 0,
        "objectdb_leak": 0,
        "rid_leak": 0,
        "resource_leak": 0,
        "user_error": 0,
        "error": 0,
    }
    all_findings: list[dict[str, Any]] = []
    all_ignored: list[dict[str, Any]] = []

    for lp in log_paths:
        f, ig = parse_log_file(lp, ignore_patterns)
        all_findings.extend(f)
        all_ignored.extend(ig)

    for item in all_findings:
        cat = item["category"]
        counts[cat] = counts.get(cat, 0) + 1

    ok = len(all_findings) == 0
    return {
        "tool": "godot_log_parser",
        "ok": ok,
        "status": "PASS" if ok else "REJECT",
        "logs_scanned": [p.as_posix() for p in log_paths],
        "total_fatal": len(all_findings),
        "total_ignored": len(all_ignored),
        "counts": counts,
        "findings": all_findings,
        "ignored": all_ignored,
    }


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    parser = argparse.ArgumentParser(
        description="Parse Godot stdout/stderr logs with paired error+at: extraction.",
    )
    parser.add_argument("logs", nargs="+", type=Path, help="Godot UTF-8 log file(s) to parse.")
    parser.add_argument(
        "--ignore-pattern",
        action="append",
        default=[],
        metavar="REGEX",
        help="Regex for known benign ERROR/USER ERROR lines (never suppresses script/parse/fd-null/shader/leak errors).",
    )
    parser.add_argument(
        "--json",
        type=Path,
        default=None,
        metavar="OUT_JSON",
        help="Optional file path to write the JSON summary.",
    )
    parser.add_argument(
        "--quiet",
        action="store_true",
        help="Suppress stdout JSON when --json is provided.",
    )
    args = parser.parse_args(argv)

    missing = [p for p in args.logs if not p.is_file()]
    if missing:
        print(f"error: missing log file(s): {', '.join(str(p) for p in missing)}", file=sys.stderr)
        return 2

    compiled_ignores: list[re.Pattern[str]] = []
    for raw in args.ignore_pattern:
        try:
            compiled_ignores.append(re.compile(raw, re.IGNORECASE))
        except re.error as exc:
            print(f"error: invalid --ignore-pattern {raw!r}: {exc}", file=sys.stderr)
            return 2

    summary = build_summary([p.resolve() for p in args.logs], compiled_ignores)
    payload = json.dumps(summary, ensure_ascii=False, indent=2)

    if args.json is not None:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(payload + "\n", encoding="utf-8")
    if not (args.quiet and args.json is not None):
        print(payload)

    return 0 if summary["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
