# Swarm 2.0 研发工作室宪章（Godot 4.8 + Blender 5.3.1）

> 融合了 4 个开源标杆仓的核心实证机制：
> - **`WhiteTowerAI/ohmygame`**：Open-Act-Capture 实机闭环、SHA-256 指纹资产管线、Blender GLB JSON chunk 回读校验、短描述 `SKILL.md` 零常驻 token 按需路由。
> - **`bmad-code-org/bmad-module-game-dev-studio`（BMGD）**：强制前置阶段门禁（`stepsCompleted`）、Verbs Before Nouns、`gds-check-implementation-readiness`、三层对抗审查（Blind Hunter / Edge Case Hunter / Acceptance Auditor）。
> - **`Swih/godot-foundry`**：Creative Director / Game Designer 与编码代理硬隔离、`prototypes/` 沙盒隔离（禁被主干 import，3 天内 `PROCEED / PIVOT / KILL`）、`Q-1~Q-3` 拒收标尺。
> - **`gamedev-skills/awesome-gamedev-agent-skills`**：意图 → Skill 双层路由、`prototype-fast`（单动词 `BRIEF.md` + `KEEP IF / KILL IF`）、`eyes closed` / `passive play` 反“点点点播片”探针。

---

## 一、双阶段架构：严禁把“维修队”当“创意队”

```text
[Stage -1 · 创意发散 Swarm]  ← 脱离旧代码与旧测试，禁写生产代码
  ├── 3 路机制发明家并行 (Verbs Before Nouns + 3秒引导 + 核心取舍公式)
  ├── 毒舌创意总监 & 反播片评审 (剔除换皮点点点，选出 #1 方案)
  └── 人类制作人拍板 (签字 BRIEF.md + KEEP IF / KILL IF)
          │
          ▼
[Stage 0 · 独立灰盒竖切片]  ← 隔离在 game/scenes/prototype_v2/ 或 prototypes/
  ├── 禁止被旧主线 import，禁止背旧 VN 测试包袱
  ├── Blender 5.3.1 无头 bpy → .glb → Godot 4.8 实体物件（blender_prop_pipeline.py）
  ├── 实机录帧/抓连续操作图（Open-Act-Capture）
  └── 强制过 G6_BLIND_PLAYTEST（零上下文 VLM 盲测 4 问）
          │
          ▼  (盲测 PASS + 人类试玩点头)
[Stage 1+ · 工程收敛 Swarm] ← 仅此时才启用 Worktree 并行 + G0–G6 全硬闸门
  ├── Lane 隔离 + 三态门禁 (PASS / REJECT / NOT_RUN)
  └── 三层对抗审查 (Blind Hunter + Edge Case Hunter + Acceptance Auditor)
```

---

## 二、Skill 按需路由表（仿 `ohmygame` + `awesome-gamedev-skills`）

| 触发意图 / 文件信号 | 加载工艺卡（`tools/swarm_v2/skills/`） | 禁止加载 |
| --- | --- | --- |
| 提出新玩法、改核心循环、写 `BRIEF.md` | `creative-mechanic-invention.md` | 旧版 VN 测试与源码 |
| 做开场引导、交互高亮、手感反馈、视觉 QA | `three-second-onboarding.md` | 剧情文档/开发者注释 |
| 建 3D 物件、跑 Blender 脚本、导 `.glb` | `blender-to-godot-cozy3d.md` | 2D 剪贴贴图叠底图流程 |

---

## 三、硬性否决标准（防“换皮播片”与防“空壳测试全绿”）

1. **Verbs Before Nouns**：提案里没有清晰玩家动词（拖、折、分、刮、摆、称重、拨动）而只有“点击推进/选对话”→ 直接 **KILL**。
2. **闭眼乱点探针（Eyes-Closed Probe）**：如果无脑连点屏幕或挂机就能通关、且得失无差异 → 直接 **KILL**。
3. **无奖微循环检验**：把剧情文字和美术全挡住，核心 10–30 秒物理/空间操作本身不有趣、没因果反馈 → **KILL**。
4. **G6 零上下文盲测闸门（`blind_playtest_gate.py`）**：只喂 2–4 张连续实机 PNG，不喂代码/文档/说明；若 `orientation_3s`、`affordance_3s`、`feedback_clarity`、`theme_resonance` 任一低于门槛（默认 `< 6` 或均分 `< 6.5`），硬判 **`REJECT`**。
5. **三层对抗代码审查**：
   - `Blind Hunter`：无背景只读 diff 抓隐蔽回归；
   - `Edge Case Hunter`：专找绕过门禁、边界失配、异常二周目；
   - `Acceptance Auditor`：逐条核对制作人锁定决策。

---

## 四、工具链入口（Windows 本机已实测）

- **Blender 5.3.1 → Godot 4.8 `.glb` 管线**：
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python tools/swarm_v2/blender_prop_pipeline.py -- --prop warm_mug --out build/v9_swarm/blender_smoke/warm_mug_test.glb
  ```
- **G6 零上下文 VLM 盲测闸门**：
  ```powershell
  python tools/swarm_v2/blind_playtest_gate.py --images img1.png img2.png img3.png --out build/v9_swarm/blind_playtest_report.json
  ```
- **可选扩展**：若后续安装 `uv`/`uvx`，可按 `skills/blender-to-godot-cozy3d.md` 接入 `ahujasid/mcp-for-blender` 做交互式建模；当前默认走零依赖无头 `blender --background --factory-startup` 管线，最稳且可复现。
