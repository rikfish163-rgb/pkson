#!/usr/bin/env python3
"""Zero-dependency local Mission Control v3 server for Swarm v3."""
from __future__ import annotations

import datetime
import hashlib
import json
import mimetypes
import os
import re
import subprocess
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import unquote, urlparse

HOST = "127.0.0.1"
PORT = int(os.environ.get("SWARM_DASH_PORT", "8765"))

BUILD_SUBDIR = os.environ.get("SWARM_BUILD_SUBDIR", "swarm_v3").strip() or "swarm_v3"
_RAW_EXPECTED = os.environ.get("SWARM_EXPECTED_SHOTS", "").strip()
EXPECTED_SHOTS_OVERRIDE: int | None = int(_RAW_EXPECTED) if _RAW_EXPECTED.isdigit() and int(_RAW_EXPECTED) > 0 else None

DASH_DIR = Path(__file__).resolve().parent
REPO_ROOT = DASH_DIR.parent.parent
BUILD_DIR = REPO_ROOT / "build" / BUILD_SUBDIR
LOGS_DIR = BUILD_DIR / "logs"
BASELINE_DIR = BUILD_DIR / "gallery_baseline"
LATEST_DIR = BUILD_DIR / "gallery_latest"
RELEASES_DIR = BUILD_DIR / "releases"
STATE_PATH = BUILD_DIR / "swarm_state.json"
GATE_REPORT_PATH = BUILD_DIR / "gate_report.json"

SAFE_NAME_RE = re.compile(r"^[A-Za-z0-9._-]+$")
RANGE_RE = re.compile(r"^bytes=(\d*)-(\d*)$")

MIME_MAP = {
    ".mp4": "video/mp4",
    ".webm": "video/webm",
    ".png": "image/png",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".webp": "image/webp",
    ".gif": "image/gif",
    ".svg": "image/svg+xml",
    ".json": "application/json; charset=utf-8",
    ".md": "text/markdown; charset=utf-8",
    ".txt": "text/plain; charset=utf-8",
    ".log": "text/plain; charset=utf-8",
    ".html": "text/html; charset=utf-8",
}


def utc_now_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def run_git(*args: str) -> str:
    try:
        proc = subprocess.run(
            ["git", "-C", str(REPO_ROOT), *args],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=5,
        )
        return proc.stdout.strip() if proc.returncode == 0 else ""
    except Exception:
        return ""


def read_json(path: Path) -> Any:
    if not path.is_file():
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"))
    except Exception:
        return None


def read_json_dict(path: Path) -> dict[str, Any] | None:
    data = read_json(path)
    return data if isinstance(data, dict) else None


def parse_worktrees() -> list[dict[str, str]]:
    raw = run_git("worktree", "list", "--porcelain")
    if not raw:
        return []
    wts: list[dict[str, str]] = []
    cur: dict[str, str] = {}
    for line in raw.splitlines():
        if not line.strip():
            if cur:
                wts.append(cur)
                cur = {}
            continue
        parts = line.split(" ", 1)
        key = parts[0]
        val = parts[1] if len(parts) > 1 else ""
        if key == "worktree":
            cur["path"] = val
        elif key == "HEAD":
            cur["head"] = val[:7]
        elif key == "branch":
            cur["branch"] = val.replace("refs/heads/", "")
    if cur:
        wts.append(cur)
    return wts


def normalize_lock(p: str) -> str:
    s = p.strip().replace("\\", "/").lstrip("./")
    if s and not s.endswith("/"):
        s += "/"
    return s


def detect_lock_conflicts(lanes: list[dict[str, Any]]) -> list[dict[str, Any]]:
    conflicts: list[dict[str, Any]] = []
    active = [ln for ln in lanes if str(ln.get("col", "")).lower() != "done"]
    for i in range(len(active)):
        a = active[i]
        for j in range(i + 1, len(active)):
            b = active[j]
            for la in a.get("locks", []) or []:
                na = normalize_lock(str(la))
                for lb in b.get("locks", []) or []:
                    nb = normalize_lock(str(lb))
                    if na and nb and (na.startswith(nb) or nb.startswith(na)):
                        conflicts.append({"a": a.get("id"), "b": b.get("id"), "path": f"{la} <-> {lb}"})
    return conflicts


def normalize_visual_notes(raw_notes: Any) -> list[dict[str, str]]:
    """Accept BOTH list[str] and list[{sev, shot, msg}] safely."""
    if not isinstance(raw_notes, list):
        return []
    out: list[dict[str, str]] = []
    for item in raw_notes:
        if isinstance(item, str):
            text = item.strip()
            if text:
                sev = "P0" if text.upper().startswith("P0") else "NOTE"
                out.append({"sev": sev, "shot": "general", "msg": text})
        elif isinstance(item, dict):
            msg = str(item.get("msg") or item.get("message") or item.get("text") or "").strip()
            sev = str(item.get("sev") or item.get("severity") or "NOTE").strip().upper()
            shot = str(item.get("shot") or item.get("file") or "general").strip()
            if msg:
                out.append({"sev": sev, "shot": shot, "msg": msg})
    return out


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest().lower()


def verify_manifest(folder: Path, head_sha: str, expected_override: int | None = None) -> dict[str, Any]:
    mf = read_json_dict(folder / "gallery_manifest.json")
    if mf is None:
        return {
            "exists": False,
            "verified": False,
            "sha_ok": False,
            "count": 0,
            "expected_count": expected_override,
            "head_match": False,
            "git_head_sha": "",
            "shots": [],
        }
    shots = mf.get("shots") or []
    mf_expected = mf.get("expected_shots")
    if expected_override is not None:
        expected_count = expected_override
    elif isinstance(mf_expected, int) and mf_expected > 0:
        expected_count = mf_expected
    else:
        expected_count = len(shots)

    head_match = bool(head_sha) and mf.get("git_head_sha") == head_sha
    all_ok = bool(mf.get("ok")) and len(shots) > 0 and len(shots) == expected_count
    checked_shots = []
    for s in shots:
        if not isinstance(s, dict):
            all_ok = False
            continue
        fn = str(s.get("filename", ""))
        fp = folder / fn
        disk_ok = bool(fn) and SAFE_NAME_RE.match(fn) is not None and fp.is_file() and sha256_file(fp) == str(s.get("sha256", "")).lower()
        if not disk_ok:
            all_ok = False
        checked_shots.append({
            "filename": fn,
            "width": s.get("width", 0),
            "height": s.get("height", 0),
            "sha256": str(s.get("sha256", ""))[:12],
            "disk_ok": disk_ok,
        })
    return {
        "exists": True,
        "verified": all_ok and head_match,
        "sha_ok": all_ok,
        "head_match": head_match,
        "git_head_sha": str(mf.get("git_head_sha", "")),
        "count": len(shots),
        "expected_count": expected_count,
        "captured_at_utc": str(mf.get("captured_at_utc", "")),
        "shots": checked_shots,
    }


def _natural_tag_key(tag: str) -> tuple[Any, ...]:
    parts = re.split(r"(\d+)", tag)
    return tuple(int(p) if p.isdigit() else p.lower() for p in parts)


def _guess_mime(path: Path) -> str:
    ext = path.suffix.lower()
    if ext in MIME_MAP:
        return MIME_MAP[ext]
    guessed, _ = mimetypes.guess_type(str(path))
    return guessed or "application/octet-stream"


def resolve_safe_release_path(rel_path: str, releases_root: Path | None = None) -> Path | None:
    """Resolve /releases/<rel_path> strictly inside releases_root; return None on traversal."""
    root = (releases_root or RELEASES_DIR).resolve()
    decoded = unquote(rel_path)
    if not decoded or "\x00" in decoded or decoded.startswith(("/", "\\")):
        return None
    normalized = decoded.replace("\\", "/")
    if re.match(r"^[A-Za-z]:", normalized):
        return None
    parts = [p for p in normalized.split("/") if p]
    if not parts or any(p in (".", "..") for p in parts):
        return None
    candidate = (root / Path(*parts)).resolve()
    try:
        candidate.relative_to(root)
    except ValueError:
        return None
    return candidate


def parse_range_header(range_header: str | None, file_size: int) -> tuple[int, int] | None | str:
    """Parse single HTTP byte Range header.

    Returns:
      - None: no Range header (serve full 200)
      - (start, end): inclusive byte range for 206 Partial Content
      - "INVALID": malformed or unsatisfiable range (serve 416)
    """
    if not range_header:
        return None
    header = range_header.strip()
    if "," in header:
        return "INVALID"
    m = RANGE_RE.match(header)
    if not m or file_size <= 0:
        return "INVALID"
    start_s, end_s = m.group(1), m.group(2)
    if not start_s and not end_s:
        return "INVALID"
    if not start_s:
        # Suffix range: bytes=-N
        suffix_len = int(end_s)
        if suffix_len <= 0:
            return "INVALID"
        start = max(0, file_size - suffix_len)
        end = file_size - 1
    else:
        start = int(start_s)
        end = int(end_s) if end_s else file_size - 1
        if start >= file_size or end < start:
            return "INVALID"
        end = min(end, file_size - 1)
    return (start, end)


def _find_build_or_repo_file(filename: str) -> Path | None:
    for candidate in (BUILD_DIR / filename, REPO_ROOT / filename):
        if candidate.is_file():
            return candidate
    return None


def _extract_ledger_entries(ledger_data: Any) -> list[dict[str, Any]]:
    if isinstance(ledger_data, list):
        return [x for x in ledger_data if isinstance(x, dict)]
    if isinstance(ledger_data, dict):
        for key in ("iterations", "entries", "history", "ledger"):
            val = ledger_data.get(key)
            if isinstance(val, list):
                return [x for x in val if isinstance(x, dict)]
    return []


def build_iterations_payload(build_dir: Path | None = None, repo_root: Path | None = None) -> dict[str, Any]:
    bdir = build_dir or BUILD_DIR
    rroot = repo_root or REPO_ROOT
    releases_root = bdir / "releases"

    ledger_path = None
    for cand in (bdir / "DESIGN_LEDGER.json", rroot / "DESIGN_LEDGER.json"):
        if cand.is_file():
            ledger_path = cand
            break
    ledger_raw = read_json(ledger_path) if ledger_path else None
    ledger_entries = _extract_ledger_entries(ledger_raw)
    ledger_by_tag: dict[str, dict[str, Any]] = {}
    for entry in ledger_entries:
        tag = str(entry.get("tag") or entry.get("iter") or entry.get("version") or "").strip()
        if tag:
            ledger_by_tag[tag] = entry

    release_map: dict[str, dict[str, Any]] = {}
    if releases_root.is_dir():
        for child in sorted(releases_root.iterdir(), key=lambda p: _natural_tag_key(p.name)):
            if not child.is_dir():
                continue
            tag = child.name
            all_files = sorted(
                str(fp.relative_to(child)).replace("\\", "/")
                for fp in child.rglob("*")
                if fp.is_file()
            )
            mp4_files = [f for f in all_files if f.lower().endswith(".mp4")]
            mp4_url = f"/releases/{tag}/playtest.mp4" if "playtest.mp4" in mp4_files else (f"/releases/{tag}/{mp4_files[0]}" if mp4_files else "")
            strips = [
                f"/releases/{tag}/{f}"
                for f in all_files
                if f.lower().endswith(".png") and Path(f).name.lower().startswith("strip_")
            ]
            compare_candidates = [
                f for f in all_files
                if Path(f).name.lower() in ("ab_sheet.png", "compare_sheet.png", "ab_compare.png")
            ]
            compare_url = f"/releases/{tag}/{compare_candidates[0]}" if compare_candidates else ""

            gate_data = read_json_dict(child / "gate_report.json")
            critic_data = read_json_dict(child / "critic_report.json")

            release_map[tag] = {
                "tag": tag,
                "mp4_url": mp4_url,
                "motion_strips": strips,
                "compare_sheet_url": compare_url,
                "gate_report": gate_data,
                "critic_report": critic_data,
                "files": all_files,
            }

    all_tags = sorted(set(ledger_by_tag.keys()) | set(release_map.keys()), key=_natural_tag_key)
    iterations: list[dict[str, Any]] = []
    trend: list[dict[str, Any]] = []

    for tag in all_tags:
        led = ledger_by_tag.get(tag, {})
        rel = release_map.get(tag, {})
        critic = rel.get("critic_report") or led.get("critic_report") or {}
        scores = critic.get("scores") if isinstance(critic, dict) and isinstance(critic.get("scores"), dict) else {}

        overall_avg = scores.get("overall_avg", led.get("overall_avg"))
        blind_avg = scores.get("blind_avg", led.get("blind_avg"))
        ab_avg = scores.get("ab_avg", led.get("ab_avg"))
        decision = str(critic.get("decision") or led.get("decision") or ("KEEP" if rel else "UNKNOWN")).upper()
        gate_status = str(
            (rel.get("gate_report") or {}).get("overall_status")
            or critic.get("gate_overall_status")
            or led.get("gate_status")
            or "NOT_RUN"
        ).upper()
        summary_zh = str(
            led.get("summary_zh")
            or led.get("hypothesis")
            or led.get("title")
            or (critic.get("next_highest_leverage_fix") if isinstance(critic, dict) else "")
            or ""
        )
        rollback_cmd = f"powershell -ExecutionPolicy Bypass -File tools/swarm_v3/rollback_iter.ps1 -ToTag {tag}"

        item = {
            "tag": tag,
            "has_release": bool(rel),
            "decision": decision,
            "gate_status": gate_status,
            "summary_zh": summary_zh,
            "git_sha": str(led.get("git_sha") or led.get("commit") or ""),
            "ts": str(led.get("ts") or critic.get("generated_at_utc") or ""),
            "overall_avg": overall_avg,
            "blind_avg": blind_avg,
            "ab_avg": ab_avg,
            "delta_overall": scores.get("delta_overall"),
            "dims": scores.get("dims") or {},
            "dual_votes": critic.get("dual_votes") or {},
            "art_defects": critic.get("art_defects") or [],
            "p0_blockers": critic.get("p0_blockers") or [],
            "reasons": critic.get("reasons") or [],
            "next_highest_leverage_fix": str(critic.get("next_highest_leverage_fix") or ""),
            "verbatim_zh": critic.get("verbatim_zh") or {},
            "mp4_url": rel.get("mp4_url", ""),
            "motion_strips": rel.get("motion_strips", []),
            "compare_sheet_url": rel.get("compare_sheet_url", ""),
            "files": rel.get("files", []),
            "rollback_cmd": rollback_cmd,
        }
        iterations.append(item)

        if any(isinstance(v, (int, float)) and not isinstance(v, bool) for v in (overall_avg, blind_avg, ab_avg)):
            trend.append({
                "tag": tag,
                "decision": decision,
                "overall_avg": overall_avg,
                "blind_avg": blind_avg,
                "ab_avg": ab_avg,
            })

    return {
        "schema": "swarm.mc.iterations.v3",
        "ts": utc_now_iso(),
        "build_subdir": bdir.name,
        "ledger_found": ledger_path is not None,
        "ledger_meta": {
            k: v for k, v in (ledger_raw.items() if isinstance(ledger_raw, dict) else [])
            if k not in ("iterations", "entries", "history", "ledger")
        },
        "iterations": iterations,
        "trend": trend,
    }


def read_changelog_payload(build_dir: Path | None = None, repo_root: Path | None = None) -> dict[str, Any]:
    bdir = build_dir or BUILD_DIR
    rroot = repo_root or REPO_ROOT
    for cand in (bdir / "ITERATION_CHANGELOG.md", rroot / "ITERATION_CHANGELOG.md"):
        if cand.is_file():
            try:
                content = cand.read_text(encoding="utf-8-sig")
                try:
                    rel_label = str(cand.relative_to(rroot)).replace("\\", "/")
                except ValueError:
                    rel_label = str(cand).replace("\\", "/")
                return {"exists": True, "path": rel_label, "content": content}
            except Exception as exc:
                return {"exists": False, "path": "", "content": f"Error reading changelog: {exc}"}
    return {"exists": False, "path": "", "content": ""}


def build_state() -> dict[str, Any]:
    head = run_git("rev-parse", "--short", "HEAD") or "UNKNOWN"
    porcelain = [ln for ln in run_git("status", "--porcelain").splitlines() if ln.strip()]
    dirty = len(porcelain) > 0
    diff_stat = run_git("diff", "--shortstat")
    worktrees = parse_worktrees()

    saved = read_json_dict(STATE_PATH) or {
        "schema": "swarm.mc.v3",
        "human_lock": {"signed": False, "by": "", "build_sha": "", "signed_at": ""},
        "lanes": [],
        "visual_notes": [],
    }
    lanes = saved.get("lanes", []) if isinstance(saved.get("lanes"), list) else []
    lock_conflicts = detect_lock_conflicts(lanes)

    report = read_json_dict(GATE_REPORT_PATH)
    baseline_mf = verify_manifest(BASELINE_DIR, head, EXPECTED_SHOTS_OVERRIDE)
    latest_mf = verify_manifest(LATEST_DIR, head, EXPECTED_SHOTS_OVERRIDE)

    if report is None:
        effective_status = "NOT_RUN"
        stale = False
        raw_status = "NOT_RUN"
        gates: dict[str, Any] = {}
        failed_items: list[Any] = []
        report_sha = ""
        report_ts = ""
        gpu_verified = False
    else:
        raw_status = str(report.get("overall_status", "NOT_RUN"))
        if raw_status not in ("PASS", "REJECT", "NOT_RUN"):
            raw_status = "NOT_RUN"
        report_sha = str(report.get("git_head_sha", ""))
        report_ts = str(report.get("ts", ""))
        gates = report.get("gates", {}) or {}
        failed_items = report.get("failed_items", []) or []
        stale = (report_sha != head) or dirty
        gpu_verified = bool(report.get("gpu_verified")) and latest_mf["verified"]
        effective_status = "NOT_RUN" if stale else raw_status

    human_lock = saved.get("human_lock") or {}
    human_signed = bool(human_lock.get("signed")) and human_lock.get("build_sha") == head

    shot_names = sorted({
        s["filename"] for s in baseline_mf.get("shots", [])
    } | {
        s["filename"] for s in latest_mf.get("shots", [])
    })

    expected_shots = latest_mf.get("expected_count") or baseline_mf.get("expected_count") or EXPECTED_SHOTS_OVERRIDE
    project_label = str(saved.get("project") or BUILD_SUBDIR)

    return {
        "schema": "swarm.mc.v3",
        "ts": utc_now_iso(),
        "project": project_label,
        "build_subdir": BUILD_SUBDIR,
        "expected_shots": expected_shots,
        "head": head,
        "git_dirty": dirty,
        "dirty_count": len(porcelain),
        "diff_stat": diff_stat or "0 changes",
        "worktrees": worktrees,
        "lock_conflicts": lock_conflicts,
        "lanes": lanes,
        "gate": {
            "status": effective_status,
            "raw_status": raw_status,
            "stale": stale,
            "sha": report_sha,
            "ts": report_ts,
            "failed_items": failed_items,
            "gpu_verified": gpu_verified,
            "gates": gates,
        },
        "gallery": {
            "baseline": baseline_mf,
            "latest": latest_mf,
            "shot_names": shot_names,
        },
        "visual_notes": normalize_visual_notes(saved.get("visual_notes", [])),
        "human_lock": {
            "signed": human_signed,
            "raw_signed": bool(human_lock.get("signed")),
            "by": human_lock.get("by", ""),
            "build_sha": human_lock.get("build_sha", ""),
            "signed_at": human_lock.get("signed_at", ""),
        },
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args: Any) -> None:
        return

    def _send_json(self, code: int, obj: Any) -> None:
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, path: Path, content_type: str, support_range: bool = False) -> None:
        if not path.is_file():
            self.send_error(404)
            return
        file_size = path.stat().st_size
        range_hdr = self.headers.get("Range") if support_range else None
        parsed_range = parse_range_header(range_hdr, file_size)

        if parsed_range == "INVALID":
            self.send_response(416)
            self.send_header("Content-Range", f"bytes */{file_size}")
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        if parsed_range is None:
            start, end = 0, file_size - 1
            self.send_response(200)
            self.send_header("Content-Length", str(file_size))
        else:
            start, end = parsed_range
            length = end - start + 1
            self.send_response(206)
            self.send_header("Content-Range", f"bytes {start}-{end}/{file_size}")
            self.send_header("Content-Length", str(length))

        self.send_header("Content-Type", content_type)
        if support_range:
            self.send_header("Accept-Ranges", "bytes")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()

        if file_size == 0 or self.command == "HEAD":
            return

        remaining = end - start + 1
        try:
            with path.open("rb") as f:
                f.seek(start)
                while remaining > 0:
                    chunk = f.read(min(65536, remaining))
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    remaining -= len(chunk)
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            return

    def do_HEAD(self) -> None:
        self._handle_get_or_head()

    def do_GET(self) -> None:
        self._handle_get_or_head()

    def _handle_get_or_head(self) -> None:
        parsed = urlparse(self.path)
        p = parsed.path
        if p == "/" or p == "/index.html":
            self._send_file(DASH_DIR / "index.html", "text/html; charset=utf-8")
            return
        if p == "/api/state":
            self._send_json(200, build_state())
            return
        if p == "/api/iterations":
            self._send_json(200, build_iterations_payload())
            return
        if p == "/api/changelog":
            self._send_json(200, read_changelog_payload())
            return
        if p.startswith("/api/log/"):
            name = unquote(p[len("/api/log/"):])
            if not SAFE_NAME_RE.match(name):
                self.send_error(400)
                return
            log_path = LOGS_DIR / name
            if not log_path.is_file():
                self._send_json(404, {"error": "log not found", "name": name})
                return
            lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()[-150:]
            self._send_json(200, {"name": name, "tail": "\n".join(lines)})
            return
        if p.startswith("/img/baseline/") or p.startswith("/img/latest/"):
            is_base = p.startswith("/img/baseline/")
            name = unquote(p[len("/img/baseline/"):] if is_base else p[len("/img/latest/"):])
            if not SAFE_NAME_RE.match(name) or not name.lower().endswith(".png"):
                self.send_error(400)
                return
            folder = BASELINE_DIR if is_base else LATEST_DIR
            self._send_file(folder / name, "image/png")
            return
        if p.startswith("/releases/"):
            rel_part = p[len("/releases/"):]
            target = resolve_safe_release_path(rel_part)
            if target is None:
                self.send_error(403)
                return
            if not target.is_file():
                self.send_error(404)
                return
            self._send_file(target, _guess_mime(target), support_range=True)
            return
        self.send_error(404)

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path != "/api/human-lock":
            self.send_error(404)
            return
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(min(length, 8192)).decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw) if raw else {}
        except Exception:
            self._send_json(400, {"error": "invalid json"})
            return
        head = run_git("rev-parse", "--short", "HEAD") or "UNKNOWN"
        signed = bool(payload.get("signed", False))
        by = str(payload.get("by", "human")).strip()[:40] or "human"
        saved = read_json_dict(STATE_PATH) or {
            "schema": "swarm.mc.v3",
            "lanes": [],
            "visual_notes": [],
        }
        saved["ts"] = utc_now_iso()
        saved["head"] = head
        saved["human_lock"] = {
            "signed": signed,
            "by": by if signed else "",
            "build_sha": head if signed else "",
            "signed_at": saved["ts"] if signed else "",
        }
        BUILD_DIR.mkdir(parents=True, exist_ok=True)
        STATE_PATH.write_text(json.dumps(saved, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        self._send_json(200, build_state())


if __name__ == "__main__":
    print(
        f"Mission Control v3 running at http://{HOST}:{PORT} "
        f"(repo={REPO_ROOT}, subdir={BUILD_SUBDIR})",
        flush=True,
    )
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
