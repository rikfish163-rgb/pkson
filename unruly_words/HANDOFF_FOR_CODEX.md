> 本文保留 v7 的历史设计与交接背景。当前双模式入口、安卓操作、素材和交付以[项目说明](../README.md)及[路演计划](../docs/plans/2026-12-26_weipai_master_execution_plan.md)为准。

# 《字不听话》v7.2 — Codex 交接说明

## 1. 运行与自动验证命令（Windows / Godot 4.8）
- **Godot 4.8 路径**：`C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe`
- **正常启动**：双击 `运行字不听话.bat`，或运行：
  `& $godot --path "<本项目路径>"`
- **无头语法检查（须 0 error / 0 warning）**：
  `& $godot --headless --path "<本项目路径>" --quit-after 5`
- **13 项全关卡因果冒烟测试**：
  `& $godot --headless --path "<本项目路径>" --quit-after 5 -- --smoke-test`
  （应输出 `V7_SMOKE_JSON:{...,"ok":true,"receipt_rows":3}`）
- **导出 8 张 1280×720 Forward+ 实机截图**：
  `& $godot --path "<本项目路径>" -- --capture-shots`

## 2. 不可违背的锁定需求
- **比赛**：2026 微派 π 客松（Demo 冻结 2026-12-27 12:00；评委含《贪吃蛇大作战》游戏经理；权重：创新性 > 可玩性 > 完成度 > 主题契合度 > 技术难度）。
- **主题**：「我爱你」三层——① 自爱（看见闪光点）→ ② 被爱（认出别人对自己的爱）→ ③ 去爱（敢说出口）。
- **操控**：**纯鼠标游玩，禁止 WASD**。
- **主角**：**无名字的红光标**（严禁起小红芽等肉麻昵称），随收到的爱意从 Lv.1 变粗变亮套金环升至 Lv.4 并解锁物理编辑能力（快划斩断 → 插缝撑开 → 右键拖红框抓捕 → 落笔成「我」）。
- **美术槽位**：保留 `scripts/model_slots.gd` 与 `assets/models/MODEL_SLOTS.md` 的 13 个 `.glb` 自动替换槽位，供同学后续放 3D 模型零改代码替换。

## 3. 核心文件结构
- `project.godot`：Godot 4.8 `Forward+` Vulkan 1.4，1280×720，Autoload：`Sfx`、`SoulJournal`。
- `scripts/main.gd`：主控、纯鼠标物理交互（快划 3 子步扫掠、拖拽、插缝撑开 5s 缓合+句号暂停、右键拖框）、6 关谜题状态机、高清《爱意回执单》导出、`--smoke-test` 与 `--capture-shots`。
- `scripts/desk_world.gd`：3D 暖木书桌与米白信纸、ACES/SSAO/Bloom 光影、台灯浮尘、拍立得、实体回车键、纪念物生成。
- `scripts/level_data.gd`：Lv.1–Lv.4 成长配置、6 关文案/灵感提示、回执单文案。
- `scripts/model_slots.gd`：13 个 `.glb` 自动加载器（`Pivot` 包裹防缩放错位）+ PBR 程序化兜底模型。
- `scripts/sfx.gd` + `assets/sfx/*.wav`：11 条音效。
- `scripts/soul_journal.gd`：三幕记录、剪贴板复制与 `user://soul.md` 写入。

## 4. 建议重点继续优化的方向
1. **第 1–6 关手感与物理细腻度**：快划切开瞬间的刀光/纸屑反馈、拖字时的阻尼与微倾、第 3 关撑开「没｜事」时的弹性吱呀声与「。」卡入瞬间的咔哒锁定感、第 4 关磁力连线可视化（让玩家一眼看出是「不用麻烦了」在吸住「顺」「路」）。
2. **第 5 关「爱」逃跑与红框圈捕的视觉提示**：被红框圈住后增加持续的红色边框包围效果，明确区分“已圈住可拖走”和“未圈住”。
3. **3D 视觉进一步精修**：消除纸面软阴影颗粒感、让「扔出桌边」做成更精致的信纸虚线框/废纸角标。

## 5. 全局视觉系统（v7.3）
- **设计方向**：夜间私人文字编辑室。深紫墙面、暖纸张、珊瑚红光标和黄铜提示色贯穿标题页、HUD、桌面与回执单。
- **标题页**：加入 `字不听话 / PRIVATE TYPE DESK` 品牌栏、`01 / 03` 章节标记和「把一句“我爱你”，写回自己身上」主副标题。
- **HUD**：顶部统一成单条工作台，三幕进度、成长等级、关卡提示和操作按钮在同一视觉容器内。
- **桌面**：降低纸张曝光，改为暖米色纸面并增加一条珊瑚色页边线，背景切换到深紫夜景，保证文字方块和红光标成为画面焦点。
- **素材合规**：程序化材质仍用于纸张和交互特效，公开外部素材统一放在 `assets/external/`，来源与许可证记录在 `assets/external/SOURCES.md`。后续若加入 AI 生成素材，请在提交说明中列出使用范围。

## 6. 外部设计素材（v7.4）
- **Kenney UI Pack**：`assets/external/ui_selected/` 中的红、灰、黄按钮皮肤已经接入 HUD，许可为 CC0，来源与许可证记录在 `assets/external/SOURCES.md`。
- **Poly Haven Dark Wood**：`assets/external/polyhaven/dark_wood_diff_1k.jpg` 已用于桌面木质结构，许可为 CC0。
- **Kenney Lamp Round Floor**：`assets/models/lamp.glb` 已覆盖原灯具槽位，许可为 CC0。
- **LXGW WenKai GB Lite**：`assets/fonts/LXGWWenKaiGBLite-Regular.ttf` 已用于标题和所有可操作文字块，许可证文件随字体保留。
- **字块层次**：每个文字块增加实体面板和抬高的文字面，避免文字像平面贴图贴在方块上。
- **提交说明**：比赛规则允许使用公开素材库，但提交文档需标注来源。当前项目已保留来源清单，提交时把 `assets/external/SOURCES.md` 的内容复制到项目说明文档即可。
