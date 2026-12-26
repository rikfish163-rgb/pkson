# Playbook · Gameplay Engineer（核心玩法工程师）

> 铁律：一切交互必须走真实输入链路与真实物理/状态变化，零作弊驱动、零假修复、零缺字回归。

## 1. 真实输入接线（Real Input Wiring）

- 所有玩家操作必须通过 Godot 标准输入事件（`InputEventMouseButton` / `InputEventMouseMotion` / `InputEventKey` / `Action`）与真实碰撞/射线检测（`raycast` / `Area3D` / `Control`）触发。
- **严禁在 playtest driver / 自动化测试脚本中使用 `force_*`、`skip_to_*`、直接篡改内部状态变量或伪造完成信号来“通关录帧”**。
- 测试脚本只允许模拟真实指针移动、点击、拖拽、按键与等待真实动画/帧推进，确保录出的 `playtest.mp4` 和 `strip_*.png` 真实反映玩家体验。

## 2. `HeartResourceCursor3D` 成长不变量

- `HeartResourceCursor3D` 是核心情感与资源状态的世界内具象化身，必须保持以下不变量：
  1. 资源/进度增加时，其可见体态、发光强度或缩放层级遵循单调、平滑且有上限的成长曲线，**严禁跳变、归零闪烁或反向缩水**（除非剧本明确触发消耗且有过渡动画）。
  2. 永远保持在主视线安全区内，不被 HUD、对话纸条或前景物件穿模遮挡。
  3. 悬停/交互时有即时且可辨识的反馈（如微缩放、柔光抬升、轻微音效钩子）。
  4. 任何重构不得绕过其统一更新入口，避免多处状态分叉。

## 3. 字体与缺字安全（Font Glyph Safety）

- 所有新增中文文案、标点、特殊符号必须存在于当前打包的字体子集（如 `subset_wordshop_font.py` 产物）中。
- **严禁使用冷僻 Emoji、特殊箭头或未经校验的 Unicode 装饰符**——防止在实机渲染成方框 `□`（tofu glyphs）。
- 修改文案或新增 UI Label 后，必须检查渲染截图与缺字扫描日志，发现任意 tofu 视为 `P0` 缺陷。

## 4. 工程卫生与可复现性

- 所有文本文件（`.py` / `.gd` / `.json` / `.md` / `.html`）统一使用 **UTF-8 无 BOM** 编码。
- Windows PowerShell 5.1 脚本禁写 `&&` / `||`；路径拼接用 `Path` / `os.path.join`。
- 严格遵守 Lane 文件所有权（`locks`），禁止触碰非本 Lane 的场景、资产或门禁脚本。
- 新增 `Godot 4.8` 脚本或资源时，留意同步提交生成的 `.uid` 文件，避免工作区 `DIRTY` 导致门禁误判 `STALE`。

## 5. 自测清单（提交前必过）

- [ ] 真实鼠标/键盘能否完整跑通本轮核心动作？无 `force_*` 捷径？
- [ ] `HeartResourceCursor3D` 在连续交互、场景切换、重开时无状态残留或异常缩放？
- [ ] 所有中文字符清晰无 tofu、无截断、无与 3D 热区重叠？
- [ ] 零未捕获报错、零 Shader/Material 缺失警告、零多余临时调试文件？
