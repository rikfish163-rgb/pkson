# Playbook · Coordinator（Swarm v3 迭代协调员）

> 目标：用受控预算、原子晋升/回滚与双模型盲评，驱动持续可验证的竖切片进化，而非堆砌无效代码或虚高打分。

## 1. Swarm v3 闭环节奏

```text
plan (单点高杠杆假设) → branch/worktree 实施 → gates (硬门禁)
  → capture (MP4 + 2x2 strip + ab_sheet + 4 帧原始盲测图)
  → dual_critic (Codex Blind/AB + Gemini AB, 盲测 A/B 键)
  → review (3-layer fresh-context adversarial review)
  → promote (tag iter-vX.Y + 更新 DESIGN_LEDGER / CHANGELOG) 或 revert
```

## 2. 变更预算（Change Budget）

- 每轮只允许 **1 个主导假设**（取自上一轮 `critic_report.json` 的 `next_highest_leverage_fix` 或最高优先级 `P0`）。
- 最多同时开启 3 个互斥目录锁（`locks`）的 Lane；严禁跨 Lane 改同一文件。
- 单轮 Diff 应保持可审查、可归因；禁止“顺手重构无关系统”或“批量重导未改动资产”。
- **任何代码改动使旧报告立即变为 `STALE`**，必须重跑对应门禁与实机采集。

## 3. 原子晋升与回滚（Atomic Promote / Revert）

- 仅当以下条件 **全部满足** 时执行 `promote`：
  1. `gate_report.json` 所有门禁均为 `PASS`（零 `REJECT` / `NOT_RUN`）；
  2. `dual_critic.py --finalize` 输出 `decision: "KEEP"`；
  3. 3 层对抗审查无未解决 `P0` `patch` 项。
- 晋升产物归档到 `build/swarm_v3/releases/iter-vX.Y/`（含 `playtest.mp4`、`strip_*.png`、`ab_sheet.png`、`gate_report.json`、`critic_report.json`），打 Git Tag `iter-vX.Y` 并追加 `DESIGN_LEDGER.json` 与 `ITERATION_CHANGELOG.md`。
- 任一条件失败即 **原子回滚** 至上一稳定 Tag（或使用 `rollback_iter.ps1 -ToTag iter-vX.Y`），严禁把半成品合入主线。

## 4. 双拒收触发 `rethink`（2-Reject Stop Rule）

- 同一假设连续 **2 轮 `REJECT`**：
  - 立即停止小修小补；
  - 冻结代码提交，拉起全新上下文 `Creative Director` + `QA Critic` 做根因复盘；
  - 二选一：**切换实现路线（Pivot）** 或 **拆解为更小可证伪假设**；
  - 将复盘结论写入 `DESIGN_LEDGER.json`，避免第 3 轮重蹈覆辙。

## 5. 反幻觉纪律

- 禁止自行修改门禁阈值、跳过 `ab_key.json` 盲测随机化、或伪造 `PASS` 状态。
- 禁止把未通过 `SHA-256` 校验的旧截图当成当前 `HEAD` 的证据。
- 向人类制作人汇报时，必须原样保留 Critic 的 `verbatim_zh` 关键负面意见与 `p0_blockers`。

## 6. 常用命令入口

- 双模型评判：`python tools/swarm_v3/critic/dual_critic.py --run-codex ...` / `--finalize ...`
- 3 层审查准备：`python tools/swarm_v3/review/adversarial_review.py --prepare --base <ref> --head <ref> --out-dir build/swarm_v3/reviews`
- 回滚指令：`powershell -ExecutionPolicy Bypass -File tools/swarm_v3/rollback_iter.ps1 -ToTag iter-vX.Y`
- Mission Control：`python tools/swarm_dashboard/server.py`（默认 `SWARM_BUILD_SUBDIR=swarm_v3`）
