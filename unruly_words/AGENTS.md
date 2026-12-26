# unruly_words/AGENTS.md — 《字不听话》（Godot 4.8 GDScript）

## 唯一目标
以 `unruly_words/` 为唯一可写主工程，围绕一根红光标（Lv.1→Lv.5）物理改字核心玩法持续打磨进化。
`../game/`（《给明天留一份》）仅作**只读非人声素材池**（水彩图 / Shader / 环境音 / 生活拟音 / 配乐），严禁修改 `../game/`。

## 零语音硬红线（Zero Voice Acting）
- 全流程**禁止人声配音**、禁止引用 `game/assets/audio/voices/`、禁止接入微信语音条或开麦交互。
- 音频重心仅限：触感拟音（Foley）+ 细腻环境声 + 克制配乐。

## 冻结契约（未经人类签收禁止修改）
- `project.godot`、`default_bus_layout.tres`、`scenes/main_v8.tscn`
- `data/*`、`scripts/domain/*`、`scripts/core/*`
- 所有 `.import`、`.uid`、`.godot/` 缓存（必须由本机 Godot `--import` 生成，严禁手改或文本合并）

## Stage 1 三工位零重叠目录锁
- **WT1（GPT / Codex）**：`scripts/mechanics/*`、`tests/test_mechanics_v8.gd`
- **WT2（Gemini）**：`scripts/world/*`、`shaders/*`、`assets/reused_v9/visual/*`
- **WT3（Gemini）**：`scripts/ui/*`、`scripts/audio/*`、`assets/reused_v9/audio/*`、`tests/audio_director_smoke.gd`

## 必跑硬门禁（Windows PowerShell）
```powershell
powershell -ExecutionPolicy Bypass -File e:\hacker\pkson\tools\run_unruly_gates_win.ps1
```
- 仅认三态：`PASS` / `REJECT` / `NOT_RUN`（禁止 `PASS_WITH_FIXES`）。
- 失败判定：退出码 ≠ 0、命中 `SCRIPT ERROR:|Parse Error:|Compile Error:|^\s*ERROR:|leaked at exit|failed=[1-9]`、测试数低于基线、截图 manifest 缺失或 SHA-256 不符。

## 铁律与熔断线
1. 只信门禁退出码与 Godot 进程亲笔写入的 `gallery_manifest.json`（含 `git_head_sha` + 尺寸 + `sha256`）。
2. 禁止删减测试、降断言、吞异常返回 `0`、在新增 diff 中留 `TODO|HACK|workaround|FIXME`。
3. 归属外修改 > 8 文件、单任务净增 > 400 行、触碰冻结契约或缓存 → 立即停止并重置 `worktree`。
4. **Two-Strike 换模**：同一门禁连续失败 2 次，冻结原模型，保留最小 `diff`/日志/截图交另一家族模型（Gemini ↔ GPT）接手。
5. 默认零加载 Skill；仅在任务卡明确点名时读取 1 个 `.agents/skills/<name>/SKILL.md`。
