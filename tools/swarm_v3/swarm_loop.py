"""Swarm V3 Control Plane CLI (stdlib only)."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from tools.swarm_v3.git_ops import (
    CHANGELOG_HEADER,
    GitError,
    append_changelog,
    archive_rejected,
    atomic_promote_squash,
    check_change_budget,
    create_annotated_tag,
    get_current_branch,
    get_head_commit,
    snapshot_release,
    tag_exists,
)
from tools.swarm_v3.ledger import (
    atomic_write_text,
    create_initial_ledger,
    load_ledger,
    record_promotion,
    record_rejection,
    save_ledger,
    utc_now_iso,
    write_active_md,
)

DEFAULT_REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CONFIG_PATH = Path(__file__).resolve().parent / "config" / "swarm_target.json"


def _load_json(path: str | Path) -> dict[str, Any]:
    with Path(path).open("r", encoding="utf-8") as handle:
        data = json.load(handle)
    if not isinstance(data, dict):
        raise ValueError(f"Expected JSON object in {path}")
    return data


def _save_state(build_dir: Path, ledger: dict[str, Any], extra: dict[str, Any] | None = None) -> Path:
    history = ledger.get("score_history", [])
    latest = history[-1] if history else None
    state = {
        "schema_version": "3.0",
        "updated_at": utc_now_iso(),
        "phase": ledger.get("phase", "normal"),
        "target_branch": ledger.get("target_branch"),
        "baseline_tag": ledger.get("baseline_tag"),
        "current_tag": ledger.get("current_tag"),
        "iteration_count": ledger.get("iteration_count", 0),
        "consecutive_rejects": ledger.get("consecutive_rejects", 0),
        "latest_score": latest.get("overall_avg") if latest else None,
        "latest_gates_status": latest.get("gates_status") if latest else None,
    }
    if extra:
        state.update(extra)
    out = build_dir / "swarm_state.json"
    atomic_write_text(out, json.dumps(state, indent=2, ensure_ascii=False) + "\n")
    return out


def _paths(repo_root: Path, config: dict[str, Any]) -> dict[str, Path]:
    build_dir = repo_root / config.get("build_subdir", "build/swarm_v3")
    return {
        "build_dir": build_dir,
        "ledger": build_dir / "DESIGN_LEDGER.json",
        "active_md": build_dir / "active.md",
        "changelog": build_dir / "ITERATION_CHANGELOG.md",
        "state": build_dir / "swarm_state.json",
    }


def _gates_all_passed(gate_report: dict[str, Any]) -> tuple[bool, list[str]]:
    reasons: list[str] = []
    if "all_passed" in gate_report:
        ok = bool(gate_report["all_passed"])
        if not ok:
            reasons.append("gate_report.all_passed is false")
        return ok, reasons
    if "ok" in gate_report:
        ok = bool(gate_report["ok"])
        if not ok:
            reasons.append("gate_report.ok is false")
        return ok, reasons
    status = str(gate_report.get("status", "")).upper()
    if status in ("PASS", "PASSED", "OK"):
        return True, []
    if status in ("FAIL", "FAILED", "REJECT", "ERROR"):
        return False, [f"gate_report.status is {status}"]

    gates = gate_report.get("gates")
    if isinstance(gates, dict):
        if not gates:
            return False, ["gate_report.gates is empty"]
        failed = [
            k for k, v in gates.items()
            if (isinstance(v, dict) and str(v.get("status", "")).upper() != "PASS" and not v.get("passed"))
            or (isinstance(v, bool) and not v)
            or (not isinstance(v, (dict, bool)))
        ]
        if failed:
            return False, [f"failed gates: {', '.join(failed)}"]
        return True, []
    if isinstance(gates, list):
        if not gates:
            return False, ["gate_report.gates is empty"]
        failed = [
            str(g.get("name", g.get("id", "unknown")))
            for g in gates
            if isinstance(g, dict) and str(g.get("status", "")).upper() != "PASS" and not g.get("passed")
        ]
        if failed:
            return False, [f"failed gates: {', '.join(failed)}"]
        return True, []

    return False, ["gate_report missing recognizable pass/fail status"]


def _extract_critic_metrics(critic: dict[str, Any]) -> dict[str, Any]:
    dims = critic.get("dims")
    if not isinstance(dims, dict):
        dims = critic.get("scores") if isinstance(critic.get("scores"), dict) else {}
    numeric_dims = {k: float(v) for k, v in dims.items() if isinstance(v, (int, float))}

    overall = critic.get("overall_avg")
    if overall is None:
        overall = critic.get("avg")
    if overall is None and numeric_dims:
        overall = sum(numeric_dims.values()) / len(numeric_dims)

    blind_avg = critic.get("blind_avg")
    ab_avg = critic.get("ab_avg")
    consensus = critic.get("consensus")
    return {
        "dims": numeric_dims,
        "overall_avg": float(overall) if isinstance(overall, (int, float)) else None,
        "blind_avg": float(blind_avg) if isinstance(blind_avg, (int, float)) else None,
        "ab_avg": float(ab_avg) if isinstance(ab_avg, (int, float)) else None,
        "consensus": consensus,
        "hard_fail": bool(critic.get("hard_fail", False)),
        "verdict": str(critic.get("verdict", "")).upper(),
    }


def cmd_init_baseline(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)
    p["build_dir"].mkdir(parents=True, exist_ok=True)

    if p["ledger"].is_file():
        ledger = load_ledger(p["ledger"])
    else:
        ledger = create_initial_ledger(config, baseline_tag=args.tag, notes=args.notes or "")
        save_ledger(p["ledger"], ledger)

    write_active_md(ledger, p["build_dir"])
    if not p["changelog"].is_file():
        atomic_write_text(p["changelog"], CHANGELOG_HEADER)

    snapshot_info = snapshot_release(repo_root, args.tag, p["build_dir"], release_files_dir=args.release_files_dir)

    head = get_head_commit(repo_root)
    tag_action = "existing"
    if tag_exists(repo_root, args.tag):
        tag_commit = get_head_commit(repo_root, f"refs/tags/{args.tag}^{{commit}}")
        if tag_commit != head:
            raise GitError(f"Tag {args.tag} already exists at {tag_commit}, not HEAD ({head})")
    else:
        create_annotated_tag(
            repo_root,
            args.tag,
            f"Swarm V3 baseline {args.tag}: {args.notes or 'initialized'}",
            metadata_dict={
                "tag": args.tag,
                "baseline": True,
                "commit": head,
                "notes": args.notes or "",
                "timestamp": utc_now_iso(),
            },
            target_ref="HEAD",
        )
        tag_action = "created"

    _save_state(p["build_dir"], ledger, {"last_action": "init-baseline"})
    print(json.dumps({
        "ok": True,
        "tag": args.tag,
        "tag_action": tag_action,
        "commit": head,
        "ledger": str(p["ledger"]),
        "active_md": str(p["active_md"]),
        "changelog": str(p["changelog"]),
        "snapshot": snapshot_info,
    }, indent=2, ensure_ascii=False))
    return 0


def cmd_check_budget(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    budget = config["change_budget_bootstrap"] if args.bootstrap else config["change_budget_iter"]
    result = check_change_budget(
        repo_root,
        base_ref=args.base,
        head_ref=args.head,
        max_files=int(budget["max_files"]),
        max_net_loc=int(budget["max_net_loc"]),
        ignore_prefixes=("build/",),
    )
    result["mode"] = "bootstrap" if args.bootstrap else "iter"
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return 0 if result["ok"] else 1


def cmd_evaluate_promotion(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)
    rules = config.get("promotion_rules", {})
    max_dim_drop = float(rules.get("max_dim_drop", 1.0))
    min_avg_gain = float(rules.get("min_avg_gain", 0.20))
    require_gates = bool(rules.get("require_all_gates_pass", True))

    gate_report = _load_json(args.gate_report)
    critic_report = _load_json(args.critic_json)
    ledger = load_ledger(p["ledger"]) if p["ledger"].is_file() else create_initial_ledger(config)

    reasons: list[str] = []
    gates_ok, gate_reasons = _gates_all_passed(gate_report)
    if require_gates and not gates_ok:
        reasons.extend(gate_reasons)

    curr = _extract_critic_metrics(critic_report)
    if curr["hard_fail"]:
        reasons.append("critic_report.hard_fail is true")
    if curr["verdict"] == "REJECT":
        reasons.append("critic_report.verdict is REJECT")
    if curr["overall_avg"] is None:
        reasons.append("critic_report missing numeric overall_avg/dims")

    history = ledger.get("score_history", [])
    prev = history[-1] if history else None
    avg_delta: float | None = None
    max_observed_drop = 0.0

    if prev and curr["overall_avg"] is not None:
        prev_avg = prev.get("overall_avg")
        if isinstance(prev_avg, (int, float)):
            avg_delta = curr["overall_avg"] - float(prev_avg)
            if not args.is_bootstrap and avg_delta < min_avg_gain:
                reasons.append(
                    f"overall_avg gain {avg_delta:+.2f} < min_avg_gain {min_avg_gain:.2f}"
                )

        prev_dims = prev.get("dims") or {}
        if not args.is_bootstrap and isinstance(prev_dims, dict):
            for dim_name, prev_val in prev_dims.items():
                if not isinstance(prev_val, (int, float)):
                    continue
                curr_val = curr["dims"].get(dim_name)
                if curr_val is None:
                    continue
                drop = float(prev_val) - curr_val
                if drop > max_observed_drop:
                    max_observed_drop = drop
                if drop > max_dim_drop:
                    reasons.append(
                        f"dimension '{dim_name}' dropped by {drop:.2f} > max_dim_drop {max_dim_drop:.2f}"
                    )

    decision = "KEEP" if not reasons else "REJECT"
    result = {
        "decision": decision,
        "is_bootstrap": bool(args.is_bootstrap),
        "reasons": reasons,
        "metrics": {
            "gates_ok": gates_ok,
            "overall_avg": curr["overall_avg"],
            "blind_avg": curr["blind_avg"],
            "ab_avg": curr["ab_avg"],
            "avg_delta": round(avg_delta, 4) if avg_delta is not None else None,
            "max_observed_drop": round(max_observed_drop, 4),
            "min_avg_gain": min_avg_gain,
            "max_dim_drop": max_dim_drop,
        },
    }
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return 0 if decision == "KEEP" else 1


def cmd_promote(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)
    summary = _load_json(args.summary_json)

    # P0 fail-closed verification: require explicit PASS/KEEP and enforced change budget!
    gates_status = str(summary.get("gates_status", "")).upper()
    if gates_status != "PASS":
        raise SystemExit(f"PROMOTE_REFUSED: explicit gates_status=='PASS' required, got {gates_status!r}")
    decision = str(summary.get("decision", "KEEP" if summary.get("verified_keep") else "")).upper()
    if decision != "KEEP":
        raise SystemExit(f"PROMOTE_REFUSED: explicit decision=='KEEP' required, got {decision!r}")

    ledger = load_ledger(p["ledger"]) if p["ledger"].is_file() else create_initial_ledger(config)
    prev_entry = ledger["score_history"][-1] if ledger.get("score_history") else None
    prev_tag = ledger.get("current_tag") or ledger.get("baseline_tag")

    budget_cfg = config.get("change_budget_bootstrap" if not prev_entry else "change_budget_iter", {})
    budget_res = check_change_budget(
        repo_root,
        prev_tag or "HEAD",
        args.candidate,
        max_files=int(budget_cfg.get("max_files", 10)),
        max_net_loc=int(budget_cfg.get("max_net_loc", 650)),
    )
    if not budget_res.get("ok"):
        raise SystemExit(f"PROMOTE_REFUSED: change budget exceeded: {budget_res.get('violations')}")

    mainline = config.get("mainline_branch", "swarm/ultimate-fusion")
    promo = atomic_promote_squash(
        repo_root,
        mainline=mainline,
        candidate_branch=args.candidate,
        tag_name=args.tag,
        commit_msg=args.message,
        tag_metadata_dict={
            "tag": args.tag,
            "overall_avg": summary.get("overall_avg"),
            "blind_avg": summary.get("blind_avg"),
            "ab_avg": summary.get("ab_avg"),
            "gates_status": gates_status,
            "decision": decision,
            "timestamp": utc_now_iso(),
        },
    )

    score_entry = {
        "tag": args.tag,
        "commit": promo["commit"],
        "timestamp": utc_now_iso(),
        "gates_status": gates_status,
        "blind_avg": summary.get("blind_avg"),
        "ab_avg": summary.get("ab_avg"),
        "overall_avg": summary.get("overall_avg"),
        "dims": summary.get("dims") or {},
        "telemetry_summary": summary.get("telemetry_summary") or {},
        "consensus": summary.get("consensus"),
    }
    record_promotion(ledger, score_entry, target_bar=config.get("target_bar"), increment_iteration=True)
    save_ledger(p["ledger"], ledger)
    write_active_md(ledger, p["build_dir"])

    snapshot_info = snapshot_release(
        repo_root,
        tag_name=args.tag,
        build_dir=p["build_dir"],
        release_files_dir=args.release_files_dir or summary.get("release_files_dir"),
    )

    changelog_entry = {
        "tag": args.tag,
        "commit": promo["commit"],
        "timestamp": score_entry["timestamp"],
        "player_changes": summary.get("player_changes") or [],
        "prev_dims": (prev_entry.get("dims") or {}) if prev_entry else {},
        "curr_dims": score_entry["dims"],
        "prev_avg": prev_entry.get("overall_avg") if prev_entry else None,
        "curr_avg": score_entry["overall_avg"],
        "telemetry_summary": score_entry["telemetry_summary"],
        "evidence_links": summary.get("evidence_links") or {},
        "critic_verbatim": summary.get("critic_verbatim", ""),
        "next_target": summary.get("next_target", ""),
        "rollback_tag": prev_tag or args.tag,
    }
    append_changelog(repo_root, p["changelog"], changelog_entry)
    _save_state(p["build_dir"], ledger, {"last_action": "promote", "last_commit": promo["commit"]})

    print(json.dumps({
        "ok": True,
        "promotion": promo,
        "phase": ledger["phase"],
        "iteration_count": ledger["iteration_count"],
        "snapshot": snapshot_info,
        "changelog": str(p["changelog"]),
    }, indent=2, ensure_ascii=False))
    return 0


def cmd_archive_reject(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)

    ref_name = f"{args.iter}-try{args.try_num}"
    archived = archive_rejected(repo_root, args.candidate, ref_name)

    ledger = load_ledger(p["ledger"]) if p["ledger"].is_file() else create_initial_ledger(config)
    files = [f.strip() for f in (args.files or "").split(",") if f.strip()]
    max_rej = int(config.get("max_consecutive_rejects", 2))
    record_rejection(
        ledger,
        iter_id=args.iter,
        try_num=args.try_num,
        hypothesis=args.hypothesis,
        root_cause=args.root_cause,
        files=files,
        max_consecutive_rejects=max_rej,
    )
    save_ledger(p["ledger"], ledger)
    write_active_md(ledger, p["build_dir"])
    _save_state(p["build_dir"], ledger, {"last_action": "archive-reject", "last_rejected_ref": archived["archived_ref"]})

    print(json.dumps({
        "ok": True,
        "archived": archived,
        "consecutive_rejects": ledger["consecutive_rejects"],
        "phase": ledger["phase"],
        "rethink_triggered": ledger["phase"] == "rethink",
    }, indent=2, ensure_ascii=False))
    return 0


def cmd_status(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)

    ledger = load_ledger(p["ledger"]) if p["ledger"].is_file() else None
    history = (ledger or {}).get("score_history", [])
    latest = history[-1] if history else None

    result = {
        "repo_root": str(repo_root),
        "branch": get_current_branch(repo_root),
        "head": get_head_commit(repo_root),
        "ledger_exists": ledger is not None,
        "phase": ledger.get("phase") if ledger else "uninitialized",
        "baseline_tag": ledger.get("baseline_tag") if ledger else None,
        "current_tag": ledger.get("current_tag") if ledger else None,
        "iteration_count": ledger.get("iteration_count", 0) if ledger else 0,
        "max_iterations": config.get("max_iterations", 5),
        "consecutive_rejects": ledger.get("consecutive_rejects", 0) if ledger else 0,
        "target_bar": config.get("target_bar"),
        "converged": (ledger or {}).get("phase") == "converged",
        "latest_score": latest,
        "failed_hypotheses_count": len((ledger or {}).get("failed_hypotheses", [])),
    }
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return 0


def cmd_rethink_brief(args: argparse.Namespace) -> int:
    repo_root = Path(args.repo_root).resolve()
    config = _load_json(args.config)
    p = _paths(repo_root, config)
    ledger = load_ledger(p["ledger"]) if p["ledger"].is_file() else create_initial_ledger(config)

    iter_count = int(ledger.get("iteration_count", 0))
    failed = ledger.get("failed_hypotheses", [])
    blacklisted = [
        fh for fh in failed if int(fh.get("cooldown_until_iter", 0)) >= iter_count
    ]
    recent_failures = failed[-int(config.get("max_consecutive_rejects", 2)):]

    brief = {
        "phase": ledger.get("phase"),
        "iteration_count": iter_count,
        "current_tag": ledger.get("current_tag"),
        "consecutive_rejects": ledger.get("consecutive_rejects", 0),
        "max_consecutive_rejects": config.get("max_consecutive_rejects", 2),
        "recent_consecutive_failures": recent_failures,
        "blacklisted_hypotheses": blacklisted,
        "locked_invariants": ledger.get("locked_invariants", []),
        "anti_pillars": ledger.get("anti_pillars", []),
        "soft_creative_territory": config.get("soft_creative_territory", []),
        "pivot_mandate": (
            "Consecutive rejections hit threshold. Do NOT retry blacklisted hypotheses or tweak "
            "the same patch parameters. Pick a structurally different approach inside "
            "soft_creative_territory that preserves all locked_invariants and advances the "
            "lowest-scoring critic dimension."
        ),
    }
    print(json.dumps(brief, indent=2, ensure_ascii=False))
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Swarm V3 Control Plane CLI")
    parser.add_argument("--repo-root", default=str(DEFAULT_REPO_ROOT), help="Path to git repository root")
    parser.add_argument("--config", default=str(DEFAULT_CONFIG_PATH), help="Path to swarm_target.json")
    sub = parser.add_subparsers(dest="command", required=True)

    p_init = sub.add_parser("init-baseline", help="Initialize ledger, active.md, changelog, and baseline tag")
    p_init.add_argument("--tag", default="iter-v0.0")
    p_init.add_argument("--notes", default="")
    p_init.add_argument("--release-files-dir", default=None)
    p_init.set_defaults(func=cmd_init_baseline)

    p_budget = sub.add_parser("check-budget", help="Check git diff change budget")
    p_budget.add_argument("--base", required=True)
    p_budget.add_argument("--head", required=True)
    p_budget.add_argument("--bootstrap", action="store_true")
    p_budget.set_defaults(func=cmd_check_budget)

    p_eval = sub.add_parser("evaluate-promotion", help="Evaluate gate report + critic report for KEEP/REJECT")
    p_eval.add_argument("--critic-json", required=True)
    p_eval.add_argument("--gate-report", required=True)
    p_eval.add_argument("--is-bootstrap", action="store_true")
    p_eval.set_defaults(func=cmd_evaluate_promotion)

    p_prom = sub.add_parser("promote", help="Atomically squash-merge, tag, snapshot, and update ledger/changelog")
    p_prom.add_argument("--candidate", required=True)
    p_prom.add_argument("--tag", required=True)
    p_prom.add_argument("--message", required=True)
    p_prom.add_argument("--summary-json", required=True)
    p_prom.add_argument("--release-files-dir", default=None)
    p_prom.set_defaults(func=cmd_promote)

    p_rej = sub.add_parser("archive-reject", help="Archive rejected candidate branch and update ledger")
    p_rej.add_argument("--candidate", required=True)
    p_rej.add_argument("--iter", required=True)
    p_rej.add_argument("--try-num", type=int, required=True)
    p_rej.add_argument("--hypothesis", required=True)
    p_rej.add_argument("--root-cause", required=True)
    p_rej.add_argument("--files", default="")
    p_rej.set_defaults(func=cmd_archive_reject)

    p_stat = sub.add_parser("status", help="Print concise JSON status summary")
    p_stat.set_defaults(func=cmd_status)

    p_rethink = sub.add_parser("rethink-brief", help="Emit structured rethink brief JSON")
    p_rethink.set_defaults(func=cmd_rethink_brief)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        return int(args.func(args))
    except (GitError, FileNotFoundError, ValueError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, indent=2, ensure_ascii=False), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
