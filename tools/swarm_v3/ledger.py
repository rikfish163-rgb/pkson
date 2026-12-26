"""Persistent Design Ledger, compaction-safe active.md, and SHA-256 checkpoints (stdlib only)."""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import os
import re
import tempfile
from pathlib import Path
from typing import Any

LEDGER_SCHEMA_VERSION = "3.0"
VALID_PHASES = ("normal", "rethink", "converged", "halted")

_STOPWORDS = frozenset({
    "the", "and", "for", "with", "that", "this", "from", "into", "over", "under",
    "have", "has", "had", "not", "but", "are", "was", "were", "will", "would",
    "should", "could", "can", "all", "any", "one", "two", "use", "using", "used",
    "add", "make", "keep", "set", "run", "fix", "new", "old", "via", "per",
    "的", "了", "和", "与", "在", "是", "为", "把", "被", "让", "更", "不", "要",
})


def utc_now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def atomic_write_bytes(path: str | Path, data: bytes) -> Path:
    """Atomically write bytes to path using a temp file in the same directory."""
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", suffix=".tmp", dir=str(target.parent))
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_name, target)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return target


def atomic_write_text(path: str | Path, text: str) -> Path:
    """Atomically write UTF-8 text without BOM and with LF line endings."""
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    return atomic_write_bytes(path, normalized.encode("utf-8"))


def create_initial_ledger(
    config: dict[str, Any],
    baseline_tag: str = "iter-v0.0",
    notes: str = "",
) -> dict[str, Any]:
    """Build a fresh DESIGN_LEDGER.json structure from swarm_target.json."""
    decision_log: list[dict[str, Any]] = []
    if notes.strip():
        decision_log.append({
            "id": "DEC-001",
            "tag": baseline_tag,
            "decision": notes.strip(),
            "rationale": "Baseline initialization notes",
            "superseded": False,
        })
    return {
        "schema_version": LEDGER_SCHEMA_VERSION,
        "target_branch": config.get("mainline_branch", "swarm/ultimate-fusion"),
        "baseline_tag": baseline_tag,
        "current_tag": baseline_tag,
        "iteration_count": 0,
        "consecutive_rejects": 0,
        "phase": "normal",
        "locked_invariants": list(config.get("hard_invariants", [])),
        "pillars": list(config.get("falsifiable_pillars", [])),
        "anti_pillars": list(config.get("anti_pillars", [])),
        "decision_log": decision_log,
        "failed_hypotheses": [],
        "score_history": [],
        "deferred_work": [],
    }


def load_ledger(path: str | Path) -> dict[str, Any]:
    """Load DESIGN_LEDGER.json as UTF-8."""
    target = Path(path)
    with target.open("r", encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict):
        raise ValueError(f"Ledger at {target} must be a JSON object")
    return data


def save_ledger(path: str | Path, data: dict[str, Any]) -> Path:
    """Atomically save DESIGN_LEDGER.json (UTF-8 without BOM)."""
    phase = data.get("phase", "normal")
    if phase not in VALID_PHASES:
        raise ValueError(f"Invalid ledger phase: {phase!r}; expected one of {VALID_PHASES}")
    payload = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    return atomic_write_text(path, payload)


def _extract_keywords(text: str) -> set[str]:
    """Extract normalized English tokens and CJK 2-grams for lightweight overlap checks."""
    lowered = text.lower()
    keywords: set[str] = set()
    for word in re.findall(r"[a-z0-9_]{3,}", lowered):
        if word not in _STOPWORDS:
            keywords.add(word)
    for run in re.findall(r"[\u4e00-\u9fff]{2,}", text):
        if len(run) == 2:
            if run not in _STOPWORDS:
                keywords.add(run)
        else:
            for i in range(len(run) - 1):
                bg = run[i : i + 2]
                if bg not in _STOPWORDS:
                    keywords.add(bg)
    return keywords


def check_decision_conflict(ledger: dict[str, Any], proposal_text: str) -> list[dict[str, Any]]:
    """Surface active prior decisions whose keywords overlap with proposal_text."""
    prop_kw = _extract_keywords(proposal_text)
    if not prop_kw:
        return []

    conflicts: list[dict[str, Any]] = []
    for entry in ledger.get("decision_log", []):
        if entry.get("superseded"):
            continue
        haystack = f"{entry.get('decision', '')} {entry.get('rationale', '')}"
        dec_kw = _extract_keywords(haystack)
        overlap = sorted(prop_kw & dec_kw)
        if overlap:
            conflicts.append({
                "id": entry.get("id"),
                "tag": entry.get("tag"),
                "decision": entry.get("decision"),
                "rationale": entry.get("rationale"),
                "overlap_count": len(overlap),
                "matched_keywords": overlap,
            })

    conflicts.sort(key=lambda item: item["overlap_count"], reverse=True)
    return conflicts


def record_rejection(
    ledger: dict[str, Any],
    iter_id: str,
    try_num: int,
    hypothesis: str,
    root_cause: str,
    files: list[str] | None = None,
    max_consecutive_rejects: int = 2,
    cooldown_iters: int = 2,
) -> dict[str, Any]:
    """Record a rejected candidate and enter 'rethink' phase on consecutive failure threshold."""
    consecutive = int(ledger.get("consecutive_rejects", 0)) + 1
    ledger["consecutive_rejects"] = consecutive

    current_iter = int(ledger.get("iteration_count", 0))
    record = {
        "iter": str(iter_id),
        "try": int(try_num),
        "hypothesis": hypothesis,
        "root_cause": root_cause,
        "cooldown_until_iter": current_iter + cooldown_iters,
        "files": list(files or []),
    }
    ledger.setdefault("failed_hypotheses", []).append(record)

    if consecutive >= max_consecutive_rejects:
        ledger["phase"] = "rethink"
    elif ledger.get("phase") not in ("converged", "halted"):
        ledger["phase"] = "normal"
    return ledger


def _meets_target_bar(entry: dict[str, Any], target_bar: dict[str, Any] | None) -> bool:
    if not target_bar:
        return False
    overall_avg = entry.get("overall_avg")
    if overall_avg is None:
        return False
    target_avg = float(target_bar.get("avg", 8.5))
    target_min_dim = float(target_bar.get("min_dim", 8.0))
    if float(overall_avg) < target_avg:
        return False
    dims = entry.get("dims") or {}
    if isinstance(dims, dict) and dims:
        numeric_dims = [float(v) for v in dims.values() if isinstance(v, (int, float))]
        if numeric_dims and min(numeric_dims) < target_min_dim:
            return False
    return True


def record_promotion(
    ledger: dict[str, Any],
    entry: dict[str, Any],
    target_bar: dict[str, Any] | None = None,
    increment_iteration: bool = True,
) -> dict[str, Any]:
    """Record a promoted iteration, reset rejection streak, and check convergence."""
    ledger["consecutive_rejects"] = 0
    ledger["phase"] = "normal"
    if increment_iteration:
        ledger["iteration_count"] = int(ledger.get("iteration_count", 0)) + 1

    tag = entry.get("tag")
    if tag:
        ledger["current_tag"] = tag

    normalized = {
        "tag": entry.get("tag"),
        "commit": entry.get("commit"),
        "timestamp": entry.get("timestamp") or utc_now_iso(),
        "gates_status": entry.get("gates_status", "PASS"),
        "blind_avg": entry.get("blind_avg"),
        "ab_avg": entry.get("ab_avg"),
        "overall_avg": entry.get("overall_avg"),
        "dims": dict(entry.get("dims") or {}),
        "telemetry_summary": dict(entry.get("telemetry_summary") or {}),
        "consensus": entry.get("consensus"),
    }
    ledger.setdefault("score_history", []).append(normalized)

    if _meets_target_bar(normalized, target_bar):
        ledger["phase"] = "converged"
    return ledger


def write_active_md(ledger: dict[str, Any], build_dir: str | Path) -> Path:
    """Write compaction-safe build/swarm_v3/active.md with STATUS markers."""
    target = Path(build_dir) / "active.md"
    history = ledger.get("score_history", [])
    latest = history[-1] if history else None
    latest_score = (
        f"overall={latest.get('overall_avg')} (blind={latest.get('blind_avg')}, ab={latest.get('ab_avg')}, gates={latest.get('gates_status')})"
        if latest
        else "none yet"
    )
    iter_count = int(ledger.get("iteration_count", 0))
    active_cooldowns = [
        fh for fh in ledger.get("failed_hypotheses", [])
        if int(fh.get("cooldown_until_iter", 0)) >= iter_count
    ]

    lines = [
        "# Swarm V3 Active State",
        "",
        "<!-- STATUS -->",
        f"- **Target Branch**: `{ledger.get('target_branch', '')}`",
        f"- **Baseline Tag**: `{ledger.get('baseline_tag', '')}`",
        f"- **Current Tag**: `{ledger.get('current_tag', '')}`",
        f"- **Phase**: `{ledger.get('phase', 'normal')}`",
        f"- **Iteration Count**: `{iter_count}`",
        f"- **Consecutive Rejects**: `{ledger.get('consecutive_rejects', 0)}`",
        f"- **Latest Score**: {latest_score}",
        f"- **Updated At**: `{utc_now_iso()}`",
        "<!-- /STATUS -->",
        "",
        "## Locked Invariants",
    ]
    for inv in ledger.get("locked_invariants", []):
        lines.append(f"- {inv}")

    lines.extend(["", "## Active Failed-Hypothesis Cooldowns"])
    if active_cooldowns:
        for fh in active_cooldowns[-6:]:
            lines.append(
                f"- `{fh.get('iter')}` try {fh.get('try')} (cooldown until iter {fh.get('cooldown_until_iter')}): "
                f"{fh.get('hypothesis')} — *root cause*: {fh.get('root_cause')}"
            )
    else:
        lines.append("- None")

    lines.extend(["", "## Recent Decisions"])
    decisions = [d for d in ledger.get("decision_log", []) if not d.get("superseded")]
    if decisions:
        for dec in decisions[-5:]:
            lines.append(f"- **{dec.get('id')}** (`{dec.get('tag')}`): {dec.get('decision')}")
    else:
        lines.append("- None")

    lines.extend(["", "## Deferred Work"])
    deferred = ledger.get("deferred_work", [])
    if deferred:
        for item in deferred[-8:]:
            lines.append(f"- {item}")
    else:
        lines.append("- None")

    lines.append("")
    return atomic_write_text(target, "\n".join(lines))


def _sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _checkpoint_dirs(repo_root: str | Path, build_subdir: str = "build/swarm_v3") -> tuple[Path, Path]:
    ckpt_root = Path(repo_root) / build_subdir / "checkpoints"
    return ckpt_root / "objects", ckpt_root / "manifests"


def _blob_path(objects_dir: Path, digest: str) -> Path:
    return objects_dir / digest[:2] / digest[2:]


def _iter_target_files(repo_root: Path, paths: list[str | Path]) -> list[Path]:
    resolved_root = repo_root.resolve()
    out: list[Path] = []
    seen: set[str] = set()
    for raw in paths:
        p = Path(raw)
        full = (resolved_root / p).resolve() if not p.is_absolute() else p.resolve()
        try:
            full.relative_to(resolved_root)
        except ValueError as exc:
            raise ValueError(f"Checkpoint path escapes repo_root: {full}") from exc
        if full.is_file():
            key = full.as_posix().lower()
            if key not in seen:
                seen.add(key)
                out.append(full)
        elif full.is_dir():
            for child in sorted(full.rglob("*")):
                if child.is_file():
                    key = child.resolve().as_posix().lower()
                    if key not in seen:
                        seen.add(key)
                        out.append(child.resolve())
    return out


def create_checkpoint(
    repo_root: str | Path,
    label: str,
    paths: list[str | Path],
    build_subdir: str = "build/swarm_v3",
) -> dict[str, Any]:
    """Create a SHA-256 content-addressed checkpoint under build/swarm_v3/checkpoints/."""
    root = Path(repo_root).resolve()
    objects_dir, manifests_dir = _checkpoint_dirs(root, build_subdir=build_subdir)
    objects_dir.mkdir(parents=True, exist_ok=True)
    manifests_dir.mkdir(parents=True, exist_ok=True)

    safe_label = re.sub(r"[^a-zA-Z0-9._-]+", "-", label).strip("-") or "checkpoint"
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    checkpoint_id = f"{stamp}-{safe_label}"

    entries: list[dict[str, Any]] = []
    for file_path in _iter_target_files(root, paths):
        data = file_path.read_bytes()
        digest = _sha256_bytes(data)
        blob = _blob_path(objects_dir, digest)
        if not blob.is_file():
            atomic_write_bytes(blob, data)
        rel = file_path.relative_to(root).as_posix()
        entries.append({
            "path": rel,
            "sha256": digest,
            "size": len(data),
        })

    manifest = {
        "checkpoint_id": checkpoint_id,
        "label": label,
        "created_at": utc_now_iso(),
        "file_count": len(entries),
        "files": entries,
    }
    manifest_path = manifests_dir / f"{checkpoint_id}.json"
    atomic_write_text(manifest_path, json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
    return manifest


def restore_checkpoint(
    repo_root: str | Path,
    checkpoint_id: str,
    build_subdir: str = "build/swarm_v3",
) -> dict[str, Any]:
    """Verify hashes and atomically restore all files from a checkpoint manifest."""
    root = Path(repo_root).resolve()
    objects_dir, manifests_dir = _checkpoint_dirs(root, build_subdir=build_subdir)
    manifest_path = manifests_dir / f"{checkpoint_id}.json"
    if not manifest_path.is_file():
        raise FileNotFoundError(f"Checkpoint manifest not found: {manifest_path}")

    with manifest_path.open("r", encoding="utf-8") as handle:
        manifest = json.load(handle)

    restored: list[str] = []
    for entry in manifest.get("files", []):
        rel = entry["path"]
        expected_hash = entry["sha256"]
        blob = _blob_path(objects_dir, expected_hash)
        if not blob.is_file():
            raise FileNotFoundError(f"Checkpoint blob missing for {rel}: {blob}")
        data = blob.read_bytes()
        actual_hash = _sha256_bytes(data)
        if actual_hash != expected_hash:
            raise ValueError(
                f"Checkpoint integrity mismatch for {rel}: expected {expected_hash}, got {actual_hash}"
            )
        dest = (root / rel).resolve()
        dest.relative_to(root)
        atomic_write_bytes(dest, data)
        restored.append(rel)

    return {
        "checkpoint_id": checkpoint_id,
        "label": manifest.get("label"),
        "restored_count": len(restored),
        "restored_files": restored,
    }
