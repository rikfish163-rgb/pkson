#!/usr/bin/env python3
"""BMGD-style 3-layer fresh-context adversarial code review helper.

Modes:
  --prepare    Export diff.patch, changed_files.json, triage_schema.json, and 3
               tight review briefs (blind_hunter.md, edge_case_hunter.md,
               acceptance_auditor.md).
  --summarize  Merge completed review JSON files into review_summary.json sorted
               by severity (P0 -> P3) and bucketed into patch/defer/reject.
"""
from __future__ import annotations

import argparse
import datetime
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

SEVERITY_ORDER = {"P0": 0, "P1": 1, "P2": 2, "P3": 3}
BUCKETS = ("patch", "defer", "reject")

TRIAGE_SCHEMA: dict[str, Any] = {
    "$schema": "http://json-schema.org/draft-07/schema#",
    "title": "AdversarialReviewTriage",
    "type": "object",
    "additionalProperties": False,
    "required": ["reviewer", "summary_zh", "findings", "verdict"],
    "properties": {
        "reviewer": {
            "type": "string",
            "enum": ["blind_hunter", "edge_case_hunter", "acceptance_auditor"],
        },
        "summary_zh": {"type": "string"},
        "verdict": {"type": "string", "enum": ["PASS", "PATCH_REQUIRED", "REJECT"]},
        "findings": {
            "type": "array",
            "items": {
                "type": "object",
                "additionalProperties": False,
                "required": [
                    "id",
                    "severity",
                    "bucket",
                    "file",
                    "line_hint",
                    "title",
                    "evidence",
                    "fix_hint",
                ],
                "properties": {
                    "id": {"type": "string"},
                    "severity": {"type": "string", "enum": ["P0", "P1", "P2", "P3"]},
                    "bucket": {"type": "string", "enum": ["patch", "defer", "reject"]},
                    "file": {"type": "string"},
                    "line_hint": {"type": "string"},
                    "title": {"type": "string"},
                    "evidence": {"type": "string"},
                    "fix_hint": {"type": "string"},
                },
            },
        },
    },
}

BLIND_HUNTER_BRIEF = """# Layer 1 · Blind Hunter（仅看 Diff，零上下文）

- **输入限制**：只读 `diff.patch`。禁止读取仓库历史、对话记录或策划文档。
- **审查范围**：`{base}..{head}`（共 {file_count} 个变更文件）
- **职责**：用陌生人视角猎杀：
  1. 隐蔽回归、死逻辑、空引用、未初始化变量、单位/坐标系混用；
  2. 假修复（如硬编码 `force_*`、注释掉断言、吞异常）；
  3. 资源/信号泄露、UTF-8 编码/BOM 错误、字体缺字风险。
- **输出要求**：严格遵循 `triage_schema.json`，`reviewer="blind_hunter"`。
  - `patch`：本轮必须立即修复的真实缺陷
  - `defer`：低风险改进，延后迭代处理
  - `reject`：疑点经自查不成立或属于刻意权衡（说明依据）
"""

EDGE_CASE_HUNTER_BRIEF = """# Layer 2 · Edge Case Hunter（Diff + 只读仓库）

- **输入权限**：可读 `diff.patch`、`changed_files.json` 及受影响模块的只读源码。
- **审查范围**：`{base}..{head}`（共 {file_count} 个变更文件）
- **职责**：专攻边界条件与跨模块契约：
  1. 绕过门禁、Stale SHA、缺失/损坏 JSON、路径穿越；
  2. 多次重试/二周目/热重载状态残留与并发竞争；
  3. Windows 路径分隔符、PowerShell 5.1 兼容性、进程超时/异常退出；
  4. `HeartResourceCursor3D` 成长不变量、真实输入事件接线、SubViewport 透明融合边界。
- **输出要求**：严格遵循 `triage_schema.json`，`reviewer="edge_case_hunter"`，每条发现附具体 `file`、`line_hint`、`evidence` 与 `fix_hint`。
"""

ACCEPTANCE_AUDITOR_BRIEF = """# Layer 3 · Acceptance Auditor（Diff + 契约/Spec 逐条核对）

- **输入权限**：`diff.patch`、`changed_files.json` 与指定的规格/Playbook 文件：
{specs_block}
- **审查范围**：`{base}..{head}`（共 {file_count} 个变更文件）
- **职责**：
  1. 逐条核对本轮目标、变更预算与锁定不变量是否真正达成；
  2. 抓出“超出Owned路径越界修改”“顺手重构无关模块”“灰盒倒退”；
  3. 确认可验证证据齐全（无虚报 PASS、无伪造遥测）。
- **输出要求**：严格遵循 `triage_schema.json`，`reviewer="acceptance_auditor"`，若存在任意 `P0` 或越界改动，`verdict` 必须为 `REJECT` 或 `PATCH_REQUIRED`。
"""


def run_git(repo: Path, *args: str) -> str:
    proc = subprocess.run(
        ["git", "-C", str(repo), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=30,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)} failed (rc={proc.returncode}): {proc.stderr.strip()}")
    return proc.stdout


def cmd_prepare(args: argparse.Namespace) -> int:
    repo = Path(args.repo).resolve()
    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    diff_text = run_git(repo, "diff", "--no-color", f"{args.base}..{args.head}")
    name_status_raw = run_git(repo, "diff", "--name-status", f"{args.base}..{args.head}")
    numstat_raw = run_git(repo, "diff", "--numstat", f"{args.base}..{args.head}")

    stats_map: dict[str, dict[str, Any]] = {}
    for line in numstat_raw.splitlines():
        parts = line.split("\t")
        if len(parts) >= 3:
            add_s, del_s, path_s = parts[0], parts[1], parts[2]
            stats_map[path_s] = {
                "added": None if add_s == "-" else int(add_s),
                "deleted": None if del_s == "-" else int(del_s),
                "binary": add_s == "-" or del_s == "-",
            }

    changed_files: list[dict[str, Any]] = []
    for line in name_status_raw.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        status = parts[0]
        path_s = parts[-1]
        st = stats_map.get(path_s, {"added": 0, "deleted": 0, "binary": False})
        changed_files.append({"status": status, "path": path_s, **st})

    (out_dir / "diff.patch").write_text(diff_text, encoding="utf-8")
    (out_dir / "changed_files.json").write_text(
        json.dumps(
            {
                "base": args.base,
                "head": args.head,
                "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                "file_count": len(changed_files),
                "files": changed_files,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    (out_dir / "triage_schema.json").write_text(
        json.dumps(TRIAGE_SCHEMA, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    specs = args.specs or []
    specs_block = "\n".join(f"  - `{s}`" for s in specs) if specs else "  - （未指定额外 spec，以本轮任务目标与 playbooks 为准）"

    (out_dir / "blind_hunter.md").write_text(
        BLIND_HUNTER_BRIEF.format(base=args.base, head=args.head, file_count=len(changed_files)),
        encoding="utf-8",
    )
    (out_dir / "edge_case_hunter.md").write_text(
        EDGE_CASE_HUNTER_BRIEF.format(base=args.base, head=args.head, file_count=len(changed_files)),
        encoding="utf-8",
    )
    (out_dir / "acceptance_auditor.md").write_text(
        ACCEPTANCE_AUDITOR_BRIEF.format(
            base=args.base,
            head=args.head,
            file_count=len(changed_files),
            specs_block=specs_block,
        ),
        encoding="utf-8",
    )

    print(json.dumps({
        "ok": True,
        "out_dir": str(out_dir),
        "file_count": len(changed_files),
        "diff_bytes": len(diff_text.encode("utf-8")),
        "artifacts": [
            "diff.patch",
            "changed_files.json",
            "triage_schema.json",
            "blind_hunter.md",
            "edge_case_hunter.md",
            "acceptance_auditor.md",
        ],
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_summarize(args: argparse.Namespace) -> int:
    reviews_dir = Path(args.reviews_dir).resolve()
    if not reviews_dir.is_dir():
        print(f"[ERROR] reviews-dir does not exist: {reviews_dir}", file=sys.stderr)
        return 2

    skip_names = {"changed_files.json", "triage_schema.json", "review_summary.json"}
    all_findings: list[dict[str, Any]] = []
    reviewers_seen: list[str] = []
    verdicts: dict[str, str] = {}
    summaries_zh: dict[str, str] = {}

    for fp in sorted(reviews_dir.glob("*.json")):
        if fp.name in skip_names:
            continue
        try:
            data = json.loads(fp.read_text(encoding="utf-8-sig"))
        except Exception as exc:
            print(f"[WARN] skipping unreadable JSON {fp.name}: {exc}", file=sys.stderr)
            continue
        if not isinstance(data, dict) or "findings" not in data:
            continue
        reviewer = str(data.get("reviewer") or fp.stem)
        reviewers_seen.append(reviewer)
        verdicts[reviewer] = str(data.get("verdict", "PASS")).upper()
        summaries_zh[reviewer] = str(data.get("summary_zh", ""))

        for idx, item in enumerate(data.get("findings") or []):
            if not isinstance(item, dict):
                continue
            sev = str(item.get("severity", "P2")).upper()
            if sev not in SEVERITY_ORDER:
                sev = "P2"
            bucket = str(item.get("bucket", "patch")).lower()
            if bucket not in BUCKETS:
                bucket = "patch"
            all_findings.append({
                "reviewer": reviewer,
                "id": str(item.get("id") or f"{reviewer}-{idx+1}"),
                "severity": sev,
                "bucket": bucket,
                "file": str(item.get("file", "")),
                "line_hint": str(item.get("line_hint", "")),
                "title": str(item.get("title", "")),
                "evidence": str(item.get("evidence", "")),
                "fix_hint": str(item.get("fix_hint", "")),
            })

    all_findings.sort(
        key=lambda f: (
            SEVERITY_ORDER.get(f["severity"], 9),
            BUCKETS.index(f["bucket"]) if f["bucket"] in BUCKETS else 9,
            f["file"],
            f["title"],
        )
    )

    by_bucket: dict[str, list[dict[str, Any]]] = {b: [] for b in BUCKETS}
    by_severity: dict[str, int] = {"P0": 0, "P1": 0, "P2": 0, "P3": 0}
    for f in all_findings:
        by_bucket[f["bucket"]].append(f)
        by_severity[f["severity"]] = by_severity.get(f["severity"], 0) + 1

    patch_p0 = [f for f in by_bucket["patch"] if f["severity"] == "P0"]
    overall_verdict = (
        "REJECT"
        if patch_p0 or any(v == "REJECT" for v in verdicts.values())
        else ("PATCH_REQUIRED" if by_bucket["patch"] else "PASS")
    )

    summary = {
        "schema": "swarm_v3.review_summary.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "overall_verdict": overall_verdict,
        "reviewers": reviewers_seen,
        "reviewer_verdicts": verdicts,
        "reviewer_summaries_zh": summaries_zh,
        "counts": {
            "total": len(all_findings),
            "by_severity": by_severity,
            "by_bucket": {b: len(by_bucket[b]) for b in BUCKETS},
        },
        "findings": all_findings,
        "buckets": by_bucket,
    }

    out_path = Path(args.out).resolve() if args.out else (reviews_dir / "review_summary.json")
    out_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0 if overall_verdict == "PASS" else 1


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Swarm v3 3-layer adversarial code review helper")
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--prepare", action="store_true", help="Export diff, schema, and 3 reviewer briefs")
    mode.add_argument("--summarize", action="store_true", help="Merge reviewer JSON files into review_summary.json")

    p.add_argument("--repo", default=".", help="Git repository path")
    p.add_argument("--base", default="HEAD~1", help="Base git ref for diff")
    p.add_argument("--head", default="HEAD", help="Head git ref for diff")
    p.add_argument("--specs", nargs="*", default=[], help="Spec/playbook paths for acceptance_auditor")
    p.add_argument("--out-dir", default="build/swarm_v3/reviews", help="Output directory for --prepare")

    p.add_argument("--reviews-dir", default="build/swarm_v3/reviews", help="Input directory for --summarize")
    p.add_argument("--out", default=None, help="Optional output path for review_summary.json")
    return p


def main() -> int:
    args = build_parser().parse_args()
    if args.prepare:
        return cmd_prepare(args)
    return cmd_summarize(args)


if __name__ == "__main__":
    raise SystemExit(main())
