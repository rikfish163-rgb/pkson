"""G6_BLIND_PLAYTEST: Zero-context multimodal VLM blind playtest gate.

Passes ONLY 2-4 sequential gameplay screenshots to a fresh, read-only, ephemeral
Codex CLI VLM session (no code, no story docs, no developer hints) and enforces:
  1. orientation_3s   (0-10)
  2. affordance_3s    (0-10)
  3. feedback_clarity (0-10)
  4. theme_resonance  (0-10)

Verdict is binary (PASS / REJECT):
  - PASS iff every dimension >= min_score (default 6) AND average >= min_avg (default 6.5).
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

DEFAULT_CODEX = r"C:\Program Files\WindowsApps\OpenAI.Codex_26.1218.6710.0_x64__2p2nqsd0c76g0\app\resources\codex.exe"

BLIND_PROMPT = """你是一个第一次打开这款游戏的普通玩家（完全没有任何攻略、代码或背景介绍）。
请只根据附带的实机截图，诚实、毒舌地回答，不要讨好开发者。

严格输出一个合法 JSON 对象（不要用 Markdown 代码块包裹之外的多余文字）：
{
  "what_i_think_im_doing": "一句话描述我以为这游戏要我干啥",
  "scores": {
    "orientation_3s": 0,
    "affordance_3s": 0,
    "feedback_clarity": 0,
    "theme_resonance": 0
  },
  "verdict": "PASS 或 REJECT",
  "top_confusions": ["最让人迷惑的点1", "最让人迷惑的点2"],
  "one_sentence_player_feeling": "一句话真实玩家观感"
}

评分标准（0-10 整数）：
- orientation_3s：只看画面，3 秒内我知道自己在哪、处于什么处境吗？
- affordance_3s：3 秒内我一眼能看出屏幕里哪些物件可以点/拖、该怎么操作吗？（如果只有文字按钮而看不出场景互动，给低分！）
- feedback_clarity：从前一张图到后一张图，我能看出操作/交互带来了什么明显的画面或状态变化吗？
- theme_resonance：只看这几张图，我能直观感受到这游戏的核心玩法隐喻和主题吗？
"""


def extract_json_object(text: str) -> dict:
    cleaned = text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    start = cleaned.find("{")
    end = cleaned.rfind("}")
    if start == -1 or end == -1 or end <= start:
        raise ValueError(f"No JSON object found in VLM output:\n{text[:500]}")
    return json.loads(cleaned[start : end + 1])


def main() -> int:
    parser = argparse.ArgumentParser(description="Zero-context VLM blind playtest gate (G6)")
    parser.add_argument("--images", nargs="+", required=True, help="2-4 sequential PNG screenshots")
    parser.add_argument("--out", required=True, help="Output JSON report path")
    parser.add_argument("--codex", default=DEFAULT_CODEX, help="Path to codex.exe")
    parser.add_argument("--effort", default="medium", choices=("low", "medium", "high"))
    parser.add_argument("--min-score", type=int, default=6)
    parser.add_argument("--min-avg", type=float, default=6.5)
    args = parser.parse_args()

    img_paths = [str(Path(p).resolve()) for p in args.images]
    for p in img_paths:
        if not Path(p).is_file():
            print(f"[ERROR] Missing image: {p}", file=sys.stderr)
            return 2

    out_path = Path(args.out).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)
    raw_msg_path = out_path.with_suffix(".raw.txt")

    cmd = [
        args.codex,
        "exec",
        "--sandbox",
        "read-only",
        "--ephemeral",
        "--no-read-memories",
        "--skip-git-repo-check",
        "--effort",
        args.effort,
        "-o",
        str(raw_msg_path),
    ]
    for p in img_paths:
        cmd.extend(["-i", p])
    cmd.append("-")

    proc = subprocess.run(
        cmd,
        input=BLIND_PROMPT,
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
        timeout=180,
    )
    if proc.returncode != 0:
        print(f"[ERROR] codex exec failed rc={proc.returncode}\n{proc.stderr[-1000:]}", file=sys.stderr)
        return 1

    raw_text = raw_msg_path.read_text(encoding="utf-8", errors="replace") if raw_msg_path.is_file() else proc.stdout
    parsed = extract_json_object(raw_text)
    scores = parsed.get("scores", {})
    dims = ("orientation_3s", "affordance_3s", "feedback_clarity", "theme_resonance")
    vals = [int(scores.get(d, 0)) for d in dims]
    avg = sum(vals) / float(len(dims))
    gate_pass = all(v >= args.min_score for v in vals) and avg >= args.min_avg
    verdict = "PASS" if gate_pass else "REJECT"

    report = {
        "schema": "swarm_v2.blind_playtest.v1",
        "images": [Path(p).name for p in img_paths],
        "thresholds": {"min_score": args.min_score, "min_avg": args.min_avg},
        "scores": {d: int(scores.get(d, 0)) for d in dims},
        "average": round(avg, 2),
        "gate_verdict": verdict,
        "vlm_verdict": str(parsed.get("verdict", "")),
        "what_i_think_im_doing": str(parsed.get("what_i_think_im_doing", "")),
        "top_confusions": parsed.get("top_confusions", []),
        "one_sentence_player_feeling": str(parsed.get("one_sentence_player_feeling", "")),
    }
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if gate_pass else 1


if __name__ == "__main__":
    raise SystemExit(main())
