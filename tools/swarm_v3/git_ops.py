"""Safe Git operations, change budget enforcement, release snapshots, and changelog writer (stdlib only)."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Any

from .ledger import atomic_write_text

METADATA_BEGIN = "---SWARM_V3_METADATA_JSON---"
METADATA_END = "---END_SWARM_V3_METADATA_JSON---"

CHANGELOG_HEADER = """# 迭代更新日志（ITERATION_CHANGELOG）

> 由 `tools/swarm_v3/swarm_loop.py` 自动维护。最新版本位于最上方。

"""


class GitError(RuntimeError):
    """Raised when a Git command fails or violates safety preconditions."""


def _run_git(
    repo_root: str | Path,
    args: list[str],
    check: bool = True,
) -> subprocess.CompletedProcess[str]:
    cmd = ["git", *args]
    proc = subprocess.run(
        cmd,
        cwd=str(repo_root),
        shell=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if check and proc.returncode != 0:
        raise GitError(
            f"Git command failed ({proc.returncode}): {' '.join(cmd)}\n"
            f"stdout: {proc.stdout.strip()}\n"
            f"stderr: {proc.stderr.strip()}"
        )
    return proc


def get_head_commit(repo_root: str | Path, ref: str = "HEAD") -> str:
    return _run_git(repo_root, ["rev-parse", ref]).stdout.strip()


def get_current_branch(repo_root: str | Path) -> str:
    return _run_git(repo_root, ["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()


def tag_exists(repo_root: str | Path, tag_name: str) -> bool:
    proc = _run_git(repo_root, ["rev-parse", "-q", "--verify", f"refs/tags/{tag_name}"], check=False)
    return proc.returncode == 0


def branch_exists(repo_root: str | Path, branch_name: str) -> bool:
    proc = _run_git(repo_root, ["rev-parse", "-q", "--verify", f"refs/heads/{branch_name}"], check=False)
    return proc.returncode == 0


def ensure_clean_tree(repo_root: str | Path) -> None:
    """Raise GitError if working tree or index has uncommitted or untracked changes."""
    proc = _run_git(repo_root, ["status", "--porcelain"])
    dirty = [line for line in proc.stdout.splitlines() if line.strip()]
    if dirty:
        preview = "\n".join(dirty[:20])
        suffix = f"\n... ({len(dirty) - 20} more)" if len(dirty) > 20 else ""
        raise GitError(f"Working tree is not clean:\n{preview}{suffix}")


def _normalize_prefix(prefix: str) -> str:
    norm = prefix.replace("\\", "/").lstrip("./")
    if norm and not norm.endswith("/"):
        norm += "/"
    return norm


def check_change_budget(
    repo_root: str | Path,
    base_ref: str,
    head_ref: str,
    max_files: int,
    max_net_loc: int,
    ignore_prefixes: tuple[str, ...] = ("build/",),
) -> dict[str, Any]:
    """Check git diff --numstat against file and net-LOC change budgets."""
    proc = _run_git(repo_root, ["diff", "--numstat", base_ref, head_ref])
    norm_ignores = tuple(_normalize_prefix(p) for p in ignore_prefixes if p)

    files: list[dict[str, Any]] = []
    added_total = 0
    deleted_total = 0

    for raw_line in proc.stdout.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        parts = line.split("\t", 2)
        if len(parts) != 3:
            continue
        added_s, deleted_s, path_s = parts
        path_norm = path_s.replace("\\", "/")
        if any(path_norm.startswith(prefix) for prefix in norm_ignores):
            continue

        is_binary = added_s == "-" or deleted_s == "-"
        added = 0 if is_binary else int(added_s)
        deleted = 0 if is_binary else int(deleted_s)
        added_total += added
        deleted_total += deleted
        files.append({
            "path": path_norm,
            "added": added,
            "deleted": deleted,
            "binary": is_binary,
        })

    files_changed = len(files)
    signed_net_loc = added_total - deleted_total
    net_loc = abs(signed_net_loc)
    churn_loc = added_total + deleted_total

    violations: list[str] = []
    if files_changed > max_files:
        violations.append(f"files_changed {files_changed} exceeds max_files {max_files}")
    if net_loc > max_net_loc:
        violations.append(f"net_loc {net_loc} exceeds max_net_loc {max_net_loc}")

    return {
        "ok": len(violations) == 0,
        "base_ref": base_ref,
        "head_ref": head_ref,
        "files_changed": files_changed,
        "added": added_total,
        "deleted": deleted_total,
        "signed_net_loc": signed_net_loc,
        "net_loc": net_loc,
        "churn_loc": churn_loc,
        "max_files": max_files,
        "max_net_loc": max_net_loc,
        "violations": violations,
        "files": files,
    }


def _commit_with_file_message(repo_root: str | Path, message: str) -> None:
    fd, tmp_path = tempfile.mkstemp(prefix="swarm_commit_", suffix=".txt")
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(message.rstrip() + "\n")
        _run_git(repo_root, ["commit", "-F", tmp_path])
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def create_annotated_tag(
    repo_root: str | Path,
    tag_name: str,
    summary_text: str,
    metadata_dict: dict[str, Any] | None = None,
    target_ref: str = "HEAD",
) -> str:
    """Create an annotated tag containing a readable summary and JSON metadata block."""
    body = summary_text.strip()
    if metadata_dict is not None:
        meta_json = json.dumps(metadata_dict, indent=2, ensure_ascii=False)
        body = f"{body}\n\n{METADATA_BEGIN}\n{meta_json}\n{METADATA_END}\n"
    else:
        body = body + "\n"

    fd, tmp_path = tempfile.mkstemp(prefix="swarm_tag_", suffix=".txt")
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(body)
        _run_git(repo_root, ["tag", "-a", tag_name, "-F", tmp_path, target_ref])
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
    return get_head_commit(repo_root, f"refs/tags/{tag_name}")


def atomic_promote_squash(
    repo_root: str | Path,
    mainline: str,
    candidate_branch: str,
    tag_name: str,
    commit_msg: str,
    tag_metadata_dict: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Squash-merge candidate_branch into mainline, commit, and create annotated tag atomically."""
    ensure_clean_tree(repo_root)
    if not branch_exists(repo_root, mainline):
        raise GitError(f"Mainline branch does not exist: {mainline}")
    if not branch_exists(repo_root, candidate_branch):
        raise GitError(f"Candidate branch does not exist: {candidate_branch}")
    if tag_exists(repo_root, tag_name):
        raise GitError(f"Tag already exists: {tag_name}")

    orig_branch = get_current_branch(repo_root)
    orig_commit = get_head_commit(repo_root)
    checked_out_mainline = False
    squash_started = False

    try:
        if orig_branch != mainline:
            _run_git(repo_root, ["checkout", mainline])
        checked_out_mainline = True
        mainline_before = get_head_commit(repo_root)

        squash_started = True
        _run_git(repo_root, ["merge", "--squash", candidate_branch])

        staged = _run_git(repo_root, ["diff", "--cached", "--name-only"]).stdout.strip()
        if not staged:
            raise GitError(f"Squash merge of {candidate_branch} produced no staged changes")

        _commit_with_file_message(repo_root, commit_msg)
        squash_started = False

        summary_line = commit_msg.strip().splitlines()[0] if commit_msg.strip() else tag_name
        new_commit = get_head_commit(repo_root)
        meta = dict(tag_metadata_dict or {})
        meta.setdefault("tag", tag_name)
        meta.setdefault("mainline", mainline)
        meta.setdefault("candidate_branch", candidate_branch)
        meta.setdefault("parent_commit", mainline_before)
        meta.setdefault("commit", new_commit)
        create_annotated_tag(repo_root, tag_name, summary_line, meta, target_ref="HEAD")
        ensure_clean_tree(repo_root)

        return {
            "tag": tag_name,
            "commit": new_commit,
            "short_commit": new_commit[:7],
            "parent_commit": mainline_before,
            "mainline": mainline,
            "candidate_branch": candidate_branch,
        }
    except Exception:
        if squash_started:
            _run_git(repo_root, ["reset", "--hard", "HEAD"], check=False)
        if checked_out_mainline and orig_branch != mainline:
            target = orig_branch if orig_branch != "HEAD" else orig_commit
            _run_git(repo_root, ["checkout", target], check=False)
        raise


def _sanitize_ref_name(ref_name: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9._/\-]+", "-", ref_name).strip("-/.")
    cleaned = re.sub(r"\.\.+", ".", cleaned)
    if not cleaned:
        raise ValueError(f"Invalid rejected ref name: {ref_name!r}")
    return cleaned


def archive_rejected(
    repo_root: str | Path,
    candidate_branch: str,
    ref_name: str,
) -> dict[str, Any]:
    """Archive candidate branch commit under refs/swarm-rejected/<ref_name> and delete local branch."""
    if not branch_exists(repo_root, candidate_branch):
        raise GitError(f"Candidate branch does not exist: {candidate_branch}")
    current = get_current_branch(repo_root)
    if current == candidate_branch:
        raise GitError(f"Cannot delete currently checked-out branch: {candidate_branch}")

    commit = get_head_commit(repo_root, f"refs/heads/{candidate_branch}")
    safe_ref = _sanitize_ref_name(ref_name)
    full_ref = f"refs/swarm-rejected/{safe_ref}"
    _run_git(repo_root, ["update-ref", full_ref, commit])
    _run_git(repo_root, ["branch", "-D", candidate_branch])

    return {
        "archived_ref": full_ref,
        "commit": commit,
        "short_commit": commit[:7],
        "deleted_branch": candidate_branch,
    }


def _copy_if_exists(src: Path, dst_dir: Path, copied: list[str]) -> bool:
    if src.is_file():
        dst_dir.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst_dir / src.name)
        copied.append(str(dst_dir / src.name))
        return True
    return False


def _is_under_reserved(path: Path, build_root: Path) -> bool:
    reserved = ("releases", "checkpoints", "gallery_baseline")
    try:
        rel = path.resolve().relative_to(build_root.resolve())
    except ValueError:
        return False
    return bool(rel.parts) and rel.parts[0] in reserved


def snapshot_release(
    repo_root: str | Path,
    tag_name: str,
    build_dir: str | Path,
    release_files_dir: str | Path | None = None,
) -> dict[str, Any]:
    """Copy ledger, reports, PNG captures, and playtest.mp4 into releases/<tag_name>/ and gallery_baseline/."""
    _ = repo_root  # retained in signature for API consistency
    build_root = Path(build_dir)
    release_dir = build_root / "releases" / tag_name
    baseline_dir = build_root / "gallery_baseline"
    release_dir.mkdir(parents=True, exist_ok=True)
    baseline_dir.mkdir(parents=True, exist_ok=True)

    copied: list[str] = []
    baseline_copied: list[str] = []
    search_dirs: list[Path] = []
    if release_files_dir:
        rfd = Path(release_files_dir)
        if rfd.is_dir():
            search_dirs.append(rfd)
    if build_root.is_dir() and build_root not in search_dirs:
        search_dirs.append(build_root)

    key_files = (
        "DESIGN_LEDGER.json",
        "gate_report.json",
        "critic_report.json",
        "playtest_telemetry.json",
        "playtest.mp4",
    )
    seen_names: set[str] = set()
    for fname in key_files:
        for sdir in search_dirs:
            candidate = sdir / fname
            if fname not in seen_names and _copy_if_exists(candidate, release_dir, copied):
                seen_names.add(fname)
                break

    png_seen: set[str] = set()
    for sdir in search_dirs:
        for png in sorted(sdir.rglob("*.png")):
            if _is_under_reserved(png, build_root):
                continue
            if png.name in png_seen:
                continue
            png_seen.add(png.name)
            shutil.copy2(png, release_dir / png.name)
            copied.append(str(release_dir / png.name))
            shutil.copy2(png, baseline_dir / png.name)
            baseline_copied.append(str(baseline_dir / png.name))

    return {
        "tag": tag_name,
        "release_dir": str(release_dir),
        "gallery_baseline_dir": str(baseline_dir),
        "copied_count": len(copied),
        "baseline_png_count": len(baseline_copied),
        "copied_files": copied,
    }


def _format_scorecard_table(prev_dims: dict[str, Any], curr_dims: dict[str, Any], prev_avg: Any, curr_avg: Any) -> list[str]:
    keys = sorted(set(prev_dims.keys()) | set(curr_dims.keys()))
    lines = [
        "| 维度 | 上一轮 | 本轮 | 变化 |",
        "| --- | ---: | ---: | ---: |",
    ]
    for key in keys:
        p = prev_dims.get(key)
        c = curr_dims.get(key)
        p_str = f"{float(p):.2f}" if isinstance(p, (int, float)) else "-"
        c_str = f"{float(c):.2f}" if isinstance(c, (int, float)) else "-"
        if isinstance(p, (int, float)) and isinstance(c, (int, float)):
            d_str = f"{float(c) - float(p):+.2f}"
        else:
            d_str = "-"
        lines.append(f"| `{key}` | {p_str} | {c_str} | {d_str} |")

    p_avg_s = f"{float(prev_avg):.2f}" if isinstance(prev_avg, (int, float)) else "-"
    c_avg_s = f"{float(curr_avg):.2f}" if isinstance(curr_avg, (int, float)) else "-"
    if isinstance(prev_avg, (int, float)) and isinstance(curr_avg, (int, float)):
        d_avg_s = f"{float(curr_avg) - float(prev_avg):+.2f}"
    else:
        d_avg_s = "-"
    lines.append(f"| **综合均分** | **{p_avg_s}** | **{c_avg_s}** | **{d_avg_s}** |")
    return lines


def append_changelog(
    repo_root: str | Path,
    changelog_path: str | Path,
    entry_dict: dict[str, Any],
) -> Path:
    """Prepend a structured Chinese Markdown iteration entry to ITERATION_CHANGELOG.md."""
    _ = repo_root
    target = Path(changelog_path)
    tag = entry_dict.get("tag", "iter-unknown")
    commit = str(entry_dict.get("commit", ""))
    short_commit = commit[:7] if commit else "unknown"
    timestamp = entry_dict.get("timestamp", "")
    changes = entry_dict.get("player_changes") or []
    prev_dims = entry_dict.get("prev_dims") or {}
    curr_dims = entry_dict.get("curr_dims") or {}
    prev_avg = entry_dict.get("prev_avg")
    curr_avg = entry_dict.get("curr_avg")
    telemetry = entry_dict.get("telemetry_summary") or {}
    evidence = entry_dict.get("evidence_links") or {}
    critic_verbatim = entry_dict.get("critic_verbatim", "（暂无）")
    next_target = entry_dict.get("next_target", "（待定）")
    rollback_tag = entry_dict.get("rollback_tag") or tag

    lines = [
        f"## {tag} (`{short_commit}`)" + (f" · {timestamp}" if timestamp else ""),
        "",
        f"- **版本与标签**：`{tag}`",
        f"- **Commit SHA**：`{commit or 'unknown'}`",
        "",
        "### 玩家可见改动",
    ]
    if changes:
        for item in changes:
            lines.append(f"- {item}")
    else:
        lines.append("- （未提供玩家改动说明）")

    lines.extend(["", "### 评分变化（Prev → Curr）", ""])
    lines.extend(_format_scorecard_table(prev_dims, curr_dims, prev_avg, curr_avg))

    lines.extend([
        "",
        "### 遥测摘要",
        f"- 幕数（acts）：`{telemetry.get('acts', '-')}`",
        f"- 交互次数（interactions）：`{telemetry.get('interactions', '-')}`",
        f"- 动词数（verbs）：`{telemetry.get('verbs', '-')}`",
        f"- 实机时长（duration_s）：`{telemetry.get('duration_s', '-')}` s",
        f"- 音频峰值（audio_peak_db）：`{telemetry.get('audio_peak_db', '-')}` dB",
        f"- 帧耗时 P95（frame_p95_ms）：`{telemetry.get('frame_p95_ms', '-')}` ms",
        "",
        "### 证据链接",
    ])
    compare_sheet = evidence.get("compare_sheet", f"releases/{tag}/compare_sheet.png")
    motion_strips = evidence.get("motion_strips") or []
    playtest_mp4 = evidence.get("playtest_mp4", f"releases/{tag}/playtest.mp4")
    lines.append(f"- 对比图：[{Path(compare_sheet).name}]({compare_sheet})")
    if motion_strips:
        for strip in motion_strips:
            lines.append(f"- 动作条带：[{Path(strip).name}]({strip})")
    lines.append(f"- 实机录像：[{Path(playtest_mp4).name}]({playtest_mp4})")

    lines.extend([
        "",
        "### Critic 原话与下一轮目标",
        f"> {critic_verbatim}",
        "",
        f"- **下一轮目标**：{next_target}",
        "",
        "### 一键回滚命令（PowerShell）",
        "```powershell",
        f"powershell -ExecutionPolicy Bypass -File tools/swarm_v3/rollback_iter.ps1 -ToTag {rollback_tag}",
        "```",
        "",
        "---",
        "",
    ])
    entry_block = "\n".join(lines)

    if target.is_file():
        existing = target.read_text(encoding="utf-8")
    else:
        existing = CHANGELOG_HEADER

    if existing.startswith("# "):
        header_end = existing.find("\n\n")
        if header_end != -1:
            # Keep title and blockquote header at top, prepend newest entry beneath it.
            split_at = existing.find("\n## ")
            if split_at != -1:
                updated = existing[: split_at + 1] + "\n" + entry_block + existing[split_at + 1 :]
            else:
                updated = existing.rstrip() + "\n\n" + entry_block
        else:
            updated = existing.rstrip() + "\n\n" + entry_block
    else:
        updated = CHANGELOG_HEADER + entry_block + existing

    return atomic_write_text(target, updated)
