#!/usr/bin/env python3
"""Zero-dependency local Mission Control server for unruly_words Swarm."""
from __future__ import annotations

import datetime
import hashlib
import json
import os
import re
import subprocess
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

HOST = "127.0.0.1"
PORT = int(os.environ.get("SWARM_DASH_PORT", "8765"))

BUILD_SUBDIR = os.environ.get("SWARM_BUILD_SUBDIR", "unruly_stage0").strip() or "unruly_stage0"
EXPECTED_SHOTS = int(os.environ.get("SWARM_EXPECTED_SHOTS", "14"))

DASH_DIR = Path(__file__).resolve().parent
REPO_ROOT = DASH_DIR.parent.parent
BUILD_DIR = REPO_ROOT / "build" / BUILD_SUBDIR
LOGS_DIR = BUILD_DIR / "logs"
BASELINE_DIR = BUILD_DIR / "gallery_baseline"
LATEST_DIR = BUILD_DIR / "gallery_latest"
STATE_PATH = BUILD_DIR / "swarm_state.json"
GATE_REPORT_PATH = BUILD_DIR / "gate_report.json"

SAFE_NAME_RE = re.compile(r"^[A-Za-z0-9._-]+$")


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


def read_json(path: Path) -> dict | None:
    if not path.is_file():
        return None
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        return data if isinstance(data, dict) else None
    except Exception:
        return None


def parse_worktrees() -> list[dict]:
    raw = run_git("worktree", "list", "--porcelain")
    if not raw:
        return []
    wts: list[dict] = []
    cur: dict = {}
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


def detect_lock_conflicts(lanes: list[dict]) -> list[dict]:
    conflicts: list[dict] = []
    active = [ln for ln in lanes if ln.get("col") != "done"]
    for i in range(len(active)):
        a = active[i]
        for j in range(i + 1, len(active)):
            b = active[j]
            for la in a.get("locks", []):
                na = normalize_lock(la)
                for lb in b.get("locks", []):
                    nb = normalize_lock(lb)
                    if na and nb and (na.startswith(nb) or nb.startswith(na)):
                        conflicts.append({"a": a.get("id"), "b": b.get("id"), "path": f"{la} <-> {lb}"})
    return conflicts


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest().lower()


def verify_manifest(folder: Path, head_sha: str) -> dict:
    mf = read_json(folder / "gallery_manifest.json")
    if mf is None:
        return {"exists": False, "verified": False, "count": 0, "head_match": False, "shots": []}
    shots = mf.get("shots") or []
    head_match = bool(head_sha) and mf.get("git_head_sha") == head_sha
    all_ok = bool(mf.get("ok")) and len(shots) == EXPECTED_SHOTS
    checked_shots = []
    for s in shots:
        fn = s.get("filename", "")
        fp = folder / fn
        disk_ok = fp.is_file() and sha256_file(fp) == str(s.get("sha256", "")).lower()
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
        "git_head_sha": mf.get("git_head_sha", ""),
        "count": len(shots),
        "captured_at_utc": mf.get("captured_at_utc", ""),
        "shots": checked_shots,
    }


def build_state() -> dict:
    head = run_git("rev-parse", "--short", "HEAD") or "UNKNOWN"
    porcelain = [ln for ln in run_git("status", "--porcelain").splitlines() if ln.strip()]
    dirty = len(porcelain) > 0
    diff_stat = run_git("diff", "--shortstat")
    worktrees = parse_worktrees()

    saved = read_json(STATE_PATH) or {
        "schema": "swarm.mc.v1",
        "human_lock": {"signed": False, "by": "", "build_sha": "", "signed_at": ""},
        "lanes": [],
        "visual_notes": [],
    }
    lanes = saved.get("lanes", [])
    lock_conflicts = detect_lock_conflicts(lanes)

    report = read_json(GATE_REPORT_PATH)
    baseline_mf = verify_manifest(BASELINE_DIR, head)
    latest_mf = verify_manifest(LATEST_DIR, head)

    if report is None:
        effective_status = "NOT_RUN"
        stale = False
        raw_status = "NOT_RUN"
        gates = {}
        failed_items = []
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

    return {
        "schema": "swarm.mc.v1",
        "ts": datetime.datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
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
        "visual_notes": saved.get("visual_notes", []),
        "human_lock": {
            "signed": human_signed,
            "raw_signed": bool(human_lock.get("signed")),
            "by": human_lock.get("by", ""),
            "build_sha": human_lock.get("build_sha", ""),
            "signed_at": human_lock.get("signed_at", ""),
        },
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args) -> None:
        return

    def _send_json(self, code: int, obj: dict) -> None:
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, path: Path, content_type: str) -> None:
        if not path.is_file():
            self.send_error(404)
            return
        body = path.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        p = parsed.path
        if p == "/" or p == "/index.html":
            self._send_file(DASH_DIR / "index.html", "text/html; charset=utf-8")
            return
        if p == "/api/state":
            self._send_json(200, build_state())
            return
        if p.startswith("/api/log/"):
            name = p[len("/api/log/"):]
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
            name = p[len("/img/baseline/"):] if is_base else p[len("/img/latest/"):]
            if not SAFE_NAME_RE.match(name) or not name.endswith(".png"):
                self.send_error(400)
                return
            folder = BASELINE_DIR if is_base else LATEST_DIR
            self._send_file(folder / name, "image/png")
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
        saved = read_json(STATE_PATH) or {
            "schema": "swarm.mc.v1",
            "lanes": [],
            "visual_notes": [],
        }
        saved["ts"] = datetime.datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
        saved["head"] = head
        saved["human_lock"] = {
            "signed": signed,
            "by": by if signed else "",
            "build_sha": head if signed else "",
            "signed_at": saved["ts"] if signed else "",
        }
        BUILD_DIR.mkdir(parents=True, exist_ok=True)
        STATE_PATH.write_text(json.dumps(saved, ensure_ascii=False, indent=2), encoding="utf-8")
        self._send_json(200, build_state())


if __name__ == "__main__":
    print(f"Mission Control running at http://{HOST}:{PORT} (repo={REPO_ROOT})", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
