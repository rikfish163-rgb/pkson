#!/usr/bin/env python3
"""Dual-Model Critic & Consensus Gate for Swarm v3.

Modes:
  --smoke-codex   Verify Codex CLI structured-output invocation works cleanly.
  --run-codex     Run Lens 1 (Blind Player, raw frames only) and Lens 2 (Blind A/B Critic).
  --finalize      Unmask A/B key, fuse Codex + optional Gemini judgments, apply
                  Dual-Model Consensus + Pareto Regression Latch, write critic_report.json.
"""
from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

CRITIC_DIR = Path(__file__).resolve().parent
BLIND_SCHEMA_PATH = CRITIC_DIR / "blind_schema.json"
AB_SCHEMA_PATH = CRITIC_DIR / "ab_critic_schema.json"

FALLBACK_CODEX_EXE = (
    r"C:\Program Files\WindowsApps"
    r"\OpenAI.Codex_26.1218.6710.0_x64__2p2nqsd0c76g0\app\resources\codex.exe"
)

BLIND_DIMS = ("orientation_3s", "affordance_3s", "feedback_clarity", "theme_resonance")
AB_DIMS = ("game_feel_responsiveness", "visual_art_integrity", "pacing_clarity", "emotional_warmth")
STRENGTH_RANK = {"NONE": 0, "SLIGHT": 1, "MODERATE": 2, "STRONG": 3}

BLIND_PROMPT = """你是一个第一次打开这款游戏的普通玩家。你没有任何攻略、代码、开发文档或遥测数据。
只看附带的 4 张连续原始实机截图，诚实、克制、毒舌地评分，禁止讨好开发者，禁止虚高打分（平庸/困惑必须打 4-6 分，严重缺陷打 1-3 分）。

评分维度（0-10，允许小数）：
- orientation_3s：3 秒内能否看懂自己身处什么空间与处境？
- affordance_3s：3 秒内能否一眼看出哪些物件可操作、该点/拖/交互什么？
- feedback_clarity：从前一张到后一张，操作带来的画面/状态反馈是否明显清晰？
- theme_resonance：仅靠画面本身，能否感受到游戏的主题与核心隐喻？
- avg_score：以上 4 项的算术平均分。

严格按 output schema 输出 JSON：
- first_impression_zh：第一眼真实感受
- what_i_think_to_do_zh：一句猜测“我以为这游戏要我做什么”
- top_confusions：最让人困惑的画面/交互点列表
- verdict：仅当 4 项均 >= 6 且 avg_score >= 6.5 时为 PASS，否则为 REJECT
"""

AB_PROMPT_TEMPLATE = """你是一名严苛的独立游戏美术与手感总监（Blind A/B Critic）。
你收到：
1. 一张左右对比拼图 `ab_sheet.png`（左侧=LEFT，右侧=RIGHT）。**你不知道哪一侧是新版本、哪一侧是基线**，严禁猜测版本号或作者意图。
2. 若干 2x2 动作连续条带图 `strip_*.png`，用于判断操作响应、动画连续性与交互反馈。
3. 可选的客观遥测摘要（不含分支/版本标识）。

你必须重点审查以下视觉与艺术完整性缺陷（写入 `art_defects`）：
- 模型穿模（clipping）
- 道具/物件悬浮（floating props）
- 字体方框/缺字（tofu glyphs）
- Z-fighting 闪烁/重面
- HUD/文字重叠遮挡（HUD overlap）
- 灰盒倒退/低质感几何占位（graybox regression）
- 2D 剪贴贴纸漂浮感或光照割裂

评分维度（0-10，允许小数；禁止通胀打分，平庸给 5-6 分）：
- game_feel_responsiveness：操作反馈、预期动作、状态响应的清晰度与手感
- visual_art_integrity：美术一致性、光照融合度与上述缺陷控制
- pacing_clarity：节奏明快度、目标可读性、有无停滞或无效帧
- emotional_warmth：画面氛围的温暖感、手作感与去报表化程度
- ab_avg_score：以上 4 项算术平均分

严格按 output schema 输出 JSON：
- preference：`PREFER_LEFT`、`PREFER_RIGHT` 或 `TIE`
- preference_strength：`STRONG`、`MODERATE`、`SLIGHT` 或 `NONE`
- preference_reason_zh：基于可见画面的具体左右对比依据
- art_defects：发现的具体美术/UI 缺陷列表（无则空数组）
- p0_blockers：阻塞发布的致命缺陷列表（无则空数组）
- next_highest_leverage_fix：下一轮最值得做的单点高杠杆修复
- verdict：若存在任意 p0_blockers、或 ab_avg_score < 6.5、或任一维度 < 5.5，必须为 REJECT；否则 PASS。

[客观遥测摘要]
{telemetry_summary}
"""

SMOKE_SCHEMA = {
    "$schema": "http://json-schema.org/draft-07/schema#",
    "title": "SmokeCheck",
    "type": "object",
    "additionalProperties": False,
    "required": ["ok", "echo"],
    "properties": {
        "ok": {"type": "boolean"},
        "echo": {"type": "string"},
    },
}


def utc_now_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def discover_codex_exe(explicit: str | None = None) -> str | None:
    """Discover codex.exe dynamically without globbing WindowsApps."""
    if explicit:
        return explicit if os.path.exists(explicit) else None

    for candidate_name in ("codex.exe", "codex"):
        found = shutil.which(candidate_name)
        if found and os.path.exists(found):
            return found

    try:
        proc = subprocess.run(
            [
                "powershell",
                "-NoProfile",
                "-Command",
                '(Get-AppxPackage -Name "OpenAI.Codex" -ErrorAction SilentlyContinue).InstallLocation',
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
        )
        if proc.returncode == 0:
            for line in proc.stdout.splitlines():
                loc = line.strip()
                if not loc:
                    continue
                exe = os.path.join(loc, "app", "resources", "codex.exe")
                if os.path.exists(exe):
                    return exe
    except Exception:
        pass

    if os.path.exists(FALLBACK_CODEX_EXE):
        return FALLBACK_CODEX_EXE
    return None


def make_clean_codex_env() -> dict[str, str]:
    """Strip CODEX_WINDOWS_REGISTERED_CORE (ohmygame Windows fix)."""
    env = dict(os.environ)
    env.pop("CODEX_WINDOWS_REGISTERED_CORE", None)
    return env


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def extract_json_object(text: str) -> dict[str, Any]:
    cleaned = text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start == -1 or end == -1 or end <= start:
        raise ValueError(f"No JSON object found in model output:\n{text[:600]}")
    obj = json.loads(cleaned[start : end + 1])
    if not isinstance(obj, dict):
        raise ValueError("Parsed output is not a JSON object")
    return obj


def validate_against_schema(data: Any, schema: dict[str, Any], path: str = "$") -> list[str]:
    """Zero-dependency validator for the draft-07 subset used by our strict schemas."""
    errors: list[str] = []
    expected_type = schema.get("type")
    if expected_type == "object":
        if not isinstance(data, dict):
            return [f"{path}: expected object, got {type(data).__name__}"]
        props = schema.get("properties", {})
        for req in schema.get("required", []):
            if req not in data:
                errors.append(f"{path}: missing required key '{req}'")
        if schema.get("additionalProperties") is False:
            extra = set(data.keys()) - set(props.keys())
            if extra:
                errors.append(f"{path}: unexpected extra keys {sorted(extra)}")
        for k, sub_schema in props.items():
            if k in data:
                errors.extend(validate_against_schema(data[k], sub_schema, f"{path}.{k}"))
    elif expected_type == "array":
        if not isinstance(data, list):
            return [f"{path}: expected array, got {type(data).__name__}"]
        item_schema = schema.get("items")
        if item_schema:
            for idx, item in enumerate(data):
                errors.extend(validate_against_schema(item, item_schema, f"{path}[{idx}]"))
    elif expected_type == "string":
        if not isinstance(data, str):
            return [f"{path}: expected string, got {type(data).__name__}"]
    elif expected_type == "boolean":
        if not isinstance(data, bool):
            return [f"{path}: expected boolean, got {type(data).__name__}"]
    elif expected_type == "number":
        if isinstance(data, bool) or not isinstance(data, (int, float)):
            return [f"{path}: expected number, got {type(data).__name__}"]
        if "minimum" in schema and data < schema["minimum"]:
            errors.append(f"{path}: value {data} < minimum {schema['minimum']}")
        if "maximum" in schema and data > schema["maximum"]:
            errors.append(f"{path}: value {data} > maximum {schema['maximum']}")
    if "enum" in schema and data not in schema["enum"]:
        errors.append(f"{path}: value {data!r} not in enum {schema['enum']}")
    return errors


def sanitize_schema_for_codex(schema: dict[str, Any]) -> dict[str, Any]:
    """Return a copy of the schema with strict OpenAI/Codex fields preserved."""
    return json.loads(json.dumps(schema))


def run_codex_exec(
    codex_exe: str,
    prompt: str,
    schema_path: Path,
    out_msg_path: Path,
    images: list[Path] | None = None,
    effort: str = "medium",
    model: str | None = None,
    timeout: int = 240,
) -> tuple[bool, dict[str, Any] | None, str]:
    """Invoke codex exec read-only ephemeral with structured output schema."""
    out_msg_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        codex_exe,
        "exec",
        "--ephemeral",
        "--no-read-memories",
        "--skip-git-repo-check",
        "-s",
        "read-only",
        "--output-schema",
        str(schema_path.resolve()),
        "-o",
        str(out_msg_path.resolve()),
        "--effort",
        effort,
    ]
    if model:
        cmd.extend(["-m", model])
    for img in images or []:
        cmd.extend(["-i", str(img.resolve())])
    cmd.append("-")

    try:
        proc = subprocess.run(
            cmd,
            input=prompt,
            text=True,
            encoding="utf-8",
            errors="replace",
            capture_output=True,
            timeout=timeout,
            env=make_clean_codex_env(),
        )
    except subprocess.TimeoutExpired:
        return False, None, f"codex exec timed out after {timeout}s"
    except Exception as exc:
        return False, None, f"failed to spawn codex exec: {exc}"

    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout or "").strip()
        lower = detail.lower()
        hint = ""
        if "429" in lower or "rate limit" in lower or "quota" in lower:
            hint = " [hint: rate-limit / quota / 429]"
        elif "auth" in lower or "login" in lower or "401" in lower or "unauthorized" in lower:
            hint = " [hint: authentication required]"
        elif "sandbox" in lower or "access is denied" in lower:
            hint = " [hint: sandbox/permission error]"
        return False, None, f"codex exec rc={proc.returncode}{hint}: {detail[-1200:]}"

    raw_text = (
        out_msg_path.read_text(encoding="utf-8", errors="replace")
        if out_msg_path.is_file()
        else proc.stdout
    )
    try:
        parsed = extract_json_object(raw_text)
    except Exception as exc:
        return False, None, f"failed to parse structured JSON output: {exc}\nraw={raw_text[:600]}"

    schema = read_json(schema_path)
    errs = validate_against_schema(parsed, schema)
    if errs:
        return False, parsed, f"schema validation failed: {errs}"
    return True, parsed, ""


def summarize_telemetry(path: Path | None) -> str:
    """Extract compact, blind telemetry summary (strips identifying labels)."""
    if not path or not path.is_file():
        return "（无遥测摘要）"
    try:
        data = read_json(path)
    except Exception as exc:
        return f"（遥测读取失败: {exc}）"

    deny_keys = {"branch", "commit", "git_head_sha", "head", "sha", "tag", "iter", "iteration", "candidate", "baseline", "version", "label"}

    def scrub(obj: Any) -> Any:
        if isinstance(obj, dict):
            return {k: scrub(v) for k, v in obj.items() if str(k).lower() not in deny_keys}
        if isinstance(obj, list):
            return [scrub(x) for x in obj[:20]]
        return obj

    scrubbed = scrub(data)
    text = json.dumps(scrubbed, ensure_ascii=False, indent=2)
    return text[:2400]


def cmd_smoke_codex(args: argparse.Namespace) -> int:
    codex_exe = discover_codex_exe(args.codex)
    if not codex_exe:
        print(json.dumps({"ok": False, "error": "codex.exe not found via PATH, AppxPackage, or fallback"}, ensure_ascii=False))
        return 2

    with tempfile.TemporaryDirectory(prefix="swarm_v3_codex_smoke_") as td:
        tmp_dir = Path(td)
        schema_path = tmp_dir / "smoke_schema.json"
        out_path = tmp_dir / "smoke_out.json"
        write_json(schema_path, SMOKE_SCHEMA)
        ok, parsed, err = run_codex_exec(
            codex_exe=codex_exe,
            prompt='Return {"ok": true, "echo": "swarm_v3_smoke"} strictly matching the output schema.',
            schema_path=schema_path,
            out_msg_path=out_path,
            images=None,
            effort="low",
            model=args.model,
            timeout=args.timeout,
        )
        result = {
            "ok": ok,
            "codex_exe": codex_exe,
            "output": parsed,
            "error": err,
        }
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0 if ok else 1


def cmd_run_codex(args: argparse.Namespace) -> int:
    codex_exe = discover_codex_exe(args.codex)
    if not codex_exe:
        print("[ERROR] codex.exe not found via PATH, AppxPackage, or fallback.", file=sys.stderr)
        return 2

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    blind_images = [Path(p).resolve() for p in (args.blind_images or [])][:4]
    if not blind_images:
        print("[ERROR] --blind-images requires 1-4 raw gameplay PNG frames.", file=sys.stderr)
        return 2
    for img in blind_images:
        if not img.is_file():
            print(f"[ERROR] Missing blind image: {img}", file=sys.stderr)
            return 2

    ab_sheet = Path(args.ab_sheet).resolve() if args.ab_sheet else None
    if not ab_sheet or not ab_sheet.is_file():
        print(f"[ERROR] Missing --ab-sheet image: {ab_sheet}", file=sys.stderr)
        return 2

    motion_strips = [Path(p).resolve() for p in (args.motion_strips or [])][:4]
    for st in motion_strips:
        if not st.is_file():
            print(f"[ERROR] Missing motion strip image: {st}", file=sys.stderr)
            return 2

    telemetry_path = Path(args.telemetry).resolve() if args.telemetry else None
    telemetry_summary = summarize_telemetry(telemetry_path)

    # Lens 1: Zero-context Blind Player (RAW frames ONLY — no labels, code, telemetry!)
    blind_out = out_dir / "codex_blind.json"
    blind_raw = out_dir / "_codex_blind.raw.txt"
    ok_blind, blind_data, err_blind = run_codex_exec(
        codex_exe=codex_exe,
        prompt=BLIND_PROMPT,
        schema_path=BLIND_SCHEMA_PATH,
        out_msg_path=blind_raw,
        images=blind_images,
        effort=args.effort,
        model=args.model,
        timeout=args.timeout,
    )
    if not ok_blind or blind_data is None:
        print(f"[ERROR] Lens 1 (codex_blind) failed: {err_blind}", file=sys.stderr)
        return 1
    write_json(blind_out, blind_data)

    # Lens 2: Comparative Blind A/B Critic (ab_sheet + up to 4 strips + blind telemetry summary)
    ab_out = out_dir / "codex_ab.json"
    ab_raw = out_dir / "_codex_ab.raw.txt"
    ab_images = [ab_sheet] + motion_strips
    ab_prompt = AB_PROMPT_TEMPLATE.format(telemetry_summary=telemetry_summary)
    ok_ab, ab_data, err_ab = run_codex_exec(
        codex_exe=codex_exe,
        prompt=ab_prompt,
        schema_path=AB_SCHEMA_PATH,
        out_msg_path=ab_raw,
        images=ab_images,
        effort=args.effort,
        model=args.model,
        timeout=args.timeout,
    )
    if not ok_ab or ab_data is None:
        print(f"[ERROR] Lens 2 (codex_ab) failed: {err_ab}", file=sys.stderr)
        return 1
    write_json(ab_out, ab_data)

    print(json.dumps({
        "ok": True,
        "codex_exe": codex_exe,
        "codex_blind": str(blind_out),
        "codex_ab": str(ab_out),
        "blind_avg": blind_data.get("avg_score"),
        "ab_avg": ab_data.get("ab_avg_score"),
        "ab_preference": ab_data.get("preference"),
    }, ensure_ascii=False, indent=2))
    return 0


def parse_ab_key(ab_key: dict[str, Any]) -> dict[str, str]:
    """Normalize ab_key.json into {'LEFT': 'candidate'|'baseline', 'RIGHT': 'baseline'|'candidate'}."""
    left = str(ab_key.get("left", ab_key.get("LEFT", ab_key.get("left_is", "")))).strip().lower()
    right = str(ab_key.get("right", ab_key.get("RIGHT", ab_key.get("right_is", "")))).strip().lower()
    if left in ("candidate", "baseline") and right in ("candidate", "baseline") and left != right:
        return {"LEFT": left, "RIGHT": right}
    side_map = ab_key.get("side_map")
    if isinstance(side_map, dict):
        sl = str(side_map.get("LEFT", side_map.get("left", ""))).strip().lower()
        sr = str(side_map.get("RIGHT", side_map.get("right", ""))).strip().lower()
        if sl in ("candidate", "baseline") and sr in ("candidate", "baseline") and sl != sr:
            return {"LEFT": sl, "RIGHT": sr}
    cand_side = str(ab_key.get("candidate_side", "")).strip().upper()
    if cand_side == "LEFT":
        return {"LEFT": "candidate", "RIGHT": "baseline"}
    if cand_side == "RIGHT":
        return {"LEFT": "baseline", "RIGHT": "candidate"}
    raise ValueError(f"Unrecognized ab_key.json structure: {ab_key}")


def unmask_preference(pref: str, side_map: dict[str, str]) -> str:
    pref_u = str(pref or "TIE").strip().upper()
    if pref_u == "PREFER_LEFT":
        return "PREFER_CANDIDATE" if side_map["LEFT"] == "candidate" else "PREFER_BASELINE"
    if pref_u == "PREFER_RIGHT":
        return "PREFER_CANDIDATE" if side_map["RIGHT"] == "candidate" else "PREFER_BASELINE"
    return "TIE"


def resolve_dual_consensus(votes: list[dict[str, Any]]) -> str:
    """Resolve unmasked AB votes into PREFER_CANDIDATE / PREFER_BASELINE / TIE / SPLIT."""
    if not votes:
        return "TIE"
    if len(votes) == 1:
        return votes[0]["unmasked_preference"]

    cand_votes = [v for v in votes if v["unmasked_preference"] == "PREFER_CANDIDATE"]
    base_votes = [v for v in votes if v["unmasked_preference"] == "PREFER_BASELINE"]

    if cand_votes and not base_votes:
        return "PREFER_CANDIDATE"
    if base_votes and not cand_votes:
        return "PREFER_BASELINE"
    if not cand_votes and not base_votes:
        return "TIE"

    # Both sides received preference votes: compare aggregate strength rank.
    cand_str = sum(STRENGTH_RANK.get(str(v.get("strength", "NONE")).upper(), 0) for v in cand_votes)
    base_str = sum(STRENGTH_RANK.get(str(v.get("strength", "NONE")).upper(), 0) for v in base_votes)
    if cand_str > base_str:
        return "PREFER_CANDIDATE"
    if base_str > cand_str:
        return "PREFER_BASELINE"
    return "SPLIT"


def dedupe_preserve(items: list[str]) -> list[str]:
    seen: set[str] = set()
    out: list[str] = []
    for raw in items:
        s = str(raw).strip()
        if s and s not in seen:
            seen.add(s)
            out.append(s)
    return out


def extract_prev_scores(prev: dict[str, Any] | None) -> tuple[float | None, dict[str, float], int]:
    if not prev:
        return None, {}, 0
    scores_block = prev.get("scores", prev) if isinstance(prev.get("scores"), dict) else prev
    prev_overall = scores_block.get("overall_avg")
    if prev_overall is None:
        prev_overall = prev.get("overall_avg")
    prev_overall_f = float(prev_overall) if isinstance(prev_overall, (int, float)) and not isinstance(prev_overall, bool) else None

    dims_src = scores_block.get("dims") if isinstance(scores_block.get("dims"), dict) else {}
    dims: dict[str, float] = {}
    for d in BLIND_DIMS + AB_DIMS:
        val = dims_src.get(d, scores_block.get(d))
        if isinstance(val, (int, float)) and not isinstance(val, bool):
            dims[d] = float(val)

    prev_p0 = prev.get("p0_blockers")
    p0_count = len(prev_p0) if isinstance(prev_p0, list) else 0
    return prev_overall_f, dims, p0_count


def check_gates_passed(gate_report: dict[str, Any]) -> tuple[bool, str, list[str]]:
    failed: list[str] = []
    overall = str(gate_report.get("overall_status", "NOT_RUN")).upper()
    gates = gate_report.get("gates", {})
    if isinstance(gates, dict):
        for name, info in gates.items():
            if isinstance(info, dict):
                st = str(info.get("status", "NOT_RUN")).upper()
            else:
                st = str(info).upper()
            if st != "PASS":
                failed.append(f"gate {name}={st}")
    if overall != "PASS":
        if not failed:
            failed.append(f"overall_status={overall}")
    return (overall == "PASS" and not failed), overall, failed


def cmd_finalize(args: argparse.Namespace) -> int:
    codex_blind_path = Path(args.codex_blind_json).resolve()
    codex_ab_path = Path(args.codex_ab_json).resolve()
    ab_key_path = Path(args.ab_key).resolve()
    gate_path = Path(args.gate_report).resolve()
    out_path = Path(args.out).resolve()

    for req_path, label in (
        (codex_blind_path, "codex_blind.json"),
        (codex_ab_path, "codex_ab.json"),
        (ab_key_path, "ab_key.json"),
        (gate_path, "gate_report.json"),
    ):
        if not req_path.is_file():
            print(f"[ERROR] Missing required {label}: {req_path}", file=sys.stderr)
            return 2

    codex_blind = read_json(codex_blind_path)
    codex_ab = read_json(codex_ab_path)
    ab_key_raw = read_json(ab_key_path)
    side_map = parse_ab_key(ab_key_raw)
    gate_report = read_json(gate_path)

    gemini_blind = read_json(Path(args.gemini_blind_json).resolve()) if args.gemini_blind_json else None
    gemini_ab = read_json(Path(args.gemini_ab_json).resolve()) if args.gemini_ab_json else None
    prev_scores = read_json(Path(args.prev_scores_json).resolve()) if args.prev_scores_json and Path(args.prev_scores_json).is_file() else None

    blind_judges: list[tuple[str, dict[str, Any]]] = [("codex", codex_blind)]
    if gemini_blind:
        blind_judges.append(("gemini", gemini_blind))

    ab_judges: list[tuple[str, dict[str, Any]]] = [("codex", codex_ab)]
    if gemini_ab:
        ab_judges.append(("gemini", gemini_ab))

    dims: dict[str, float] = {}
    for d in BLIND_DIMS:
        vals = [float(j[d]) for _, j in blind_judges if d in j]
        dims[d] = round(sum(vals) / len(vals), 3) if vals else 0.0
    for d in AB_DIMS:
        vals = [float(j[d]) for _, j in ab_judges if d in j]
        dims[d] = round(sum(vals) / len(vals), 3) if vals else 0.0

    blind_avg = round(sum(dims[d] for d in BLIND_DIMS) / len(BLIND_DIMS), 3)
    ab_avg = round(sum(dims[d] for d in AB_DIMS) / len(AB_DIMS), 3)
    overall_avg = round((blind_avg + ab_avg) / 2.0, 3)

    votes: list[dict[str, Any]] = []
    dual_votes: dict[str, Any] = {"ab_key": side_map}
    for name, j in ab_judges:
        raw_pref = str(j.get("preference", "TIE")).upper()
        strength = str(j.get("preference_strength", "NONE")).upper()
        unmasked = unmask_preference(raw_pref, side_map)
        entry = {
            "judge": name,
            "raw_preference": raw_pref,
            "unmasked_preference": unmasked,
            "strength": strength,
            "verdict": str(j.get("verdict", "")).upper(),
            "ab_avg_score": round(float(j.get("ab_avg_score", sum(float(j.get(d, 0)) for d in AB_DIMS) / len(AB_DIMS))), 3),
        }
        votes.append(entry)
        dual_votes[f"{name}_ab"] = entry

    consensus = resolve_dual_consensus(votes)
    dual_votes["consensus"] = consensus

    art_defects = dedupe_preserve([item for _, j in ab_judges for item in (j.get("art_defects") or [])])
    p0_blockers = dedupe_preserve([item for _, j in ab_judges for item in (j.get("p0_blockers") or [])])

    fixes = [str(j.get("next_highest_leverage_fix", "")).strip() for _, j in ab_judges if str(j.get("next_highest_leverage_fix", "")).strip()]
    next_fix = " | ".join(dedupe_preserve(fixes))

    prev_overall, prev_dims, prev_p0_count = extract_prev_scores(prev_scores)
    is_bootstrap = bool(args.bootstrap or prev_overall is None)
    p0_fixed = bool(args.p0_fixed or (prev_p0_count > 0 and len(p0_blockers) < prev_p0_count))

    delta_overall = round(overall_avg - prev_overall, 3) if prev_overall is not None else None
    dim_deltas: dict[str, float] = {}
    for d in BLIND_DIMS + AB_DIMS:
        if d in prev_dims:
            dim_deltas[d] = round(dims[d] - prev_dims[d], 3)

    reasons: list[str] = []
    gates_ok, gate_overall, gate_failures = check_gates_passed(gate_report)
    if not gates_ok:
        reasons.append(f"HARD_GATE_FAIL: {', '.join(gate_failures)}")

    # P0 Dual-Critic hardening: require BOTH independent judges unless explicitly waived for debug
    if not args.allow_single_judge and len(ab_judges) < 2:
        reasons.append(f"MISSING_SECOND_JUDGE: got {len(ab_judges)} AB judge(s), production requires 2")

    # P0 Verdict enforcement: never silently KEEP when a judge returned REJECT unless explicit iterative override
    rejected_judges = [
        f"{name}:{str(j.get('verdict', '')).upper()}"
        for name, j in (blind_judges + ab_judges)
        if str(j.get("verdict", "")).upper() != "PASS"
    ]
    if rejected_judges and not args.allow_iterative_ab_keep:
        reasons.append(f"JUDGE_VERDICT_REJECT: {', '.join(rejected_judges)}")

    for d, delta in dim_deltas.items():
        if delta < -abs(args.max_dim_drop):
            reasons.append(f"PARETO_DIM_DROP: {d} dropped {delta:+.3f} (limit -{abs(args.max_dim_drop):.2f})")

    if consensus == "PREFER_BASELINE":
        reasons.append("DUAL_CONSENSUS_PREFER_BASELINE")

    if not is_bootstrap and not p0_fixed and delta_overall is not None and delta_overall < args.min_avg_gain:
        reasons.append(
            f"INSUFFICIENT_GAIN: overall_avg delta {delta_overall:+.3f} < min_avg_gain {args.min_avg_gain:.2f} (and no P0 blocker fixed)"
        )

    decision = "KEEP" if not reasons else "REJECT"
    if decision == "KEEP":
        reasons.append("ALL_GATES_PASS_AND_NO_PARETO_REGRESSION")

    verbatim_zh: dict[str, Any] = {}
    for name, j in blind_judges:
        verbatim_zh[f"{name}_blind"] = {
            "first_impression_zh": j.get("first_impression_zh", ""),
            "what_i_think_to_do_zh": j.get("what_i_think_to_do_zh", ""),
            "top_confusions": j.get("top_confusions", []),
            "verdict": j.get("verdict", ""),
        }
    for name, j in ab_judges:
        verbatim_zh[f"{name}_ab"] = {
            "preference_reason_zh": j.get("preference_reason_zh", ""),
            "art_defects": j.get("art_defects", []),
            "p0_blockers": j.get("p0_blockers", []),
            "next_highest_leverage_fix": j.get("next_highest_leverage_fix", ""),
            "verdict": j.get("verdict", ""),
        }

    per_judge = {
        "blind": {
            name: {
                "dims": {d: float(j.get(d, 0.0)) for d in BLIND_DIMS},
                "avg_score": round(float(j.get("avg_score", sum(float(j.get(d, 0.0)) for d in BLIND_DIMS) / len(BLIND_DIMS))), 3),
                "verdict": str(j.get("verdict", "")).upper(),
            }
            for name, j in blind_judges
        },
        "ab": {
            name: {
                "dims": {d: float(j.get(d, 0.0)) for d in AB_DIMS},
                "ab_avg_score": round(float(j.get("ab_avg_score", sum(float(j.get(d, 0.0)) for d in AB_DIMS) / len(AB_DIMS))), 3),
                "verdict": str(j.get("verdict", "")).upper(),
            }
            for name, j in ab_judges
        },
    }

    report = {
        "schema": "swarm_v3.critic_report.v1",
        "generated_at_utc": utc_now_iso(),
        "decision": decision,
        "reasons": reasons,
        "gate_overall_status": gate_overall,
        "bootstrap": is_bootstrap,
        "p0_blocker_fixed": p0_fixed,
        "thresholds": {
            "max_dim_drop": args.max_dim_drop,
            "min_avg_gain": args.min_avg_gain,
        },
        "scores": {
            "overall_avg": overall_avg,
            "blind_avg": blind_avg,
            "ab_avg": ab_avg,
            "prev_overall_avg": prev_overall,
            "delta_overall": delta_overall,
            "dims": dims,
            "dim_deltas": dim_deltas,
            "per_judge": per_judge,
        },
        "dual_votes": dual_votes,
        "art_defects": art_defects,
        "p0_blockers": p0_blockers,
        "next_highest_leverage_fix": next_fix,
        "verbatim_zh": verbatim_zh,
    }
    write_json(out_path, report)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if decision == "KEEP" else 1


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Swarm v3 Dual-Model Critic & Pareto Consensus Gate")
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--smoke-codex", action="store_true", help="Run minimal text-only Codex structured-output smoke test")
    mode.add_argument("--run-codex", action="store_true", help="Run Lens 1 (Blind) and Lens 2 (A/B Critic) via Codex")
    mode.add_argument("--finalize", action="store_true", help="Unmask A/B key and compute dual-model consensus decision")

    p.add_argument("--codex", default=None, help="Explicit path to codex.exe")
    p.add_argument("--model", default=None, help="Optional Codex model override")
    p.add_argument("--effort", default="medium", choices=("low", "medium", "high"))
    p.add_argument("--timeout", type=int, default=240, help="Subprocess timeout in seconds")

    # --run-codex options
    p.add_argument("--blind-images", nargs="+", help="Up to 4 clean raw gameplay PNG frames for Lens 1")
    p.add_argument("--ab-sheet", help="Side-by-side blind ab_sheet.png for Lens 2")
    p.add_argument("--motion-strips", nargs="*", default=[], help="Up to 4 strip_*.png motion strips for Lens 2")
    p.add_argument("--telemetry", default=None, help="Optional playtest_telemetry.json for Lens 2 summary")
    p.add_argument("--out-dir", default=".", help="Output directory for codex_blind.json & codex_ab.json")

    # --finalize options
    p.add_argument("--codex-blind-json", default="codex_blind.json")
    p.add_argument("--codex-ab-json", default="codex_ab.json")
    p.add_argument("--gemini-blind-json", default=None)
    p.add_argument("--gemini-ab-json", default=None)
    p.add_argument("--ab-key", default="ab_key.json")
    p.add_argument("--gate-report", default="gate_report.json")
    p.add_argument("--prev-scores-json", default=None)
    p.add_argument("--out", default="critic_report.json")
    p.add_argument("--max-dim-drop", type=float, default=1.0)
    p.add_argument("--min-avg-gain", type=float, default=0.20)
    p.add_argument("--bootstrap", action="store_true", help="Disable min_avg_gain check for initial baseline")
    p.add_argument("--p0-fixed", action="store_true", help="Declare that a previous P0 blocker was resolved")
    p.add_argument("--allow-single-judge", action="store_true", help="Debug only: allow <2 AB judges")
    p.add_argument("--allow-iterative-ab-keep", action="store_true", help="Allow iterative A/B promotion even if absolute target verdict is still REJECT")
    return p


def main() -> int:
    args = build_parser().parse_args()
    if args.smoke_codex:
        return cmd_smoke_codex(args)
    if args.run_codex:
        return cmd_run_codex(args)
    return cmd_finalize(args)


if __name__ == "__main__":
    raise SystemExit(main())
