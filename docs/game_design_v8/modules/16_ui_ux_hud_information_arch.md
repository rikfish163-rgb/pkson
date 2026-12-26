<!-- module_id: M16 | pillar: 音频与交互 | priority: P0 核心骨架 | status: ISSUES | tags: UI/UX, 信息架构, 空间内联界面, 安全区响应式, 白盒手账交互 -->

# M16｜商业级独立游戏 UI/UX 信息架构、空间内联界面与全端安全区规范（v8.0）

> **模块编号**：`M16`（支柱：`音频与交互`｜职责：`Lead UI/UX Designer`）  
> **对齐基准**：`00_CHARTER_AND_CONTEXT.md`（Git `582e3ed` · Godot `4.8.stable`）· `M01`–`M14` 冻结契约  
> **核心理念**：把界面还给书桌本身。游玩态常驻 2D HUD 画面占比严格控制在 **≤ 10%**（目标 **≤ 8.5%**），用桌面物理器物（纸面墨迹、缝底暖光、折角标签、实木回车、桌面边缘触发区）承载信息与引导，仅在“需要明确主权决策”的时刻滑出克制、高可读、零水印的白盒纸面抽屉。

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升对比

基于对当前工程 `unruly_words/` 的逐行审计，v7.4 原型 UI 停留在“单文件硬编码调试面板”阶段，距离商业级独立游戏（*Unpacking* × *Florence*）存在结构性代差：

| 维度 | v7.4 原型现状（仓库实测证据） | v8.0 M16 商业级完整规格 |
| :--- | :--- | :--- |
| **状态流转与入口** | `main.gd:8` 仅 5 个扁平枚举（`TITLE/PLAY/ENTER_READY/END/LETTER`），无冷启动、无继续/新档、无章节回顾、无暂停设置、无致谢页。 | **7 态层次化 UI 状态机**（`UI_SPLASH` → `UI_TITLE` → `UI_PLAY_HUD` ⇄ `UI_SOUL_DRAWER` / `UI_PAUSE_SETTINGS` → `UI_RECEIPT_EXPORT` → `UI_CREDITS_LICENSES`），双轨同源共享入口。 |
| **低噪沉浸与内联度** | `main.gd:269-296` 常驻顶栏堆砌 `合上/level_badge/框选/手账/提示/重试/声音开` 7 枚矩形按钮与 3D `seam_bar_root` 裸露血条（`738-749`）+ `love_bar_fill`（`desk_world.gd:195`）。 | 废除数值条与顶栏按钮墙；**游玩态常驻 HUD ≤ 10%**（仅保留微缩左上折角+右上静默图标）；进度、日历、三层提示前两阶与 8 大仪式全部内联至 `QUAD_*` 书桌与纸面。 |
| **手账与隐私控制** | `main.gd:405-437` 居中弹窗硬编码 `140px` 行距（超过 3 条必溢出）、`get_meta("act")` 未判空、无 `soul.md` 白盒透视与安全开关。 | **右侧滑白盒 `soul.md` 手账抽屉**：三栏对照 + `JetBrains Mono` 原文透视 + 5 阶装帧演化 + 可点击 `#ID` 镜头跳转 + 5 步物理零残留硬删确认 + `do_not_prompt_reconcile` 开关。 |
| **终幕与现实外带** | `main.gd:380` 硬编码复制 `「我爱你」`；`main.gd:1424,1459` 在回执单 PNG 印上 `"爱意回执单"` 与 `"字 不 听 话 · 私 人 手 账"` 水印。 | 对接 `M10` 22s 五拍终幕与 `N5_LINGER`，提供**「发给现实某人 / 留给明早自己」双轨平权导出**（0 水印纯文本 & `1024×1360` 明信片 PNG）、自愿句认领编辑与「合上手账」硬退出。 |
| **多端适配与无障碍** | `project.godot:28-29` 使用 `aspect="keep"`、`main.gd:247,256` 硬编码 `1280×720` 坐标、零 SafeArea 适配；`main.gd:215` 设 `FOCUS_NONE`；`main.gd:277` 副标题对比度 **1.10:1（FAIL）**。 | 切换 `aspect="expand"` + `DisplayServer.get_display_safe_area()` 动态吸收刘海/手势条；一套 `Anchor + SafeContainer` 兼容 16:9 / 21:9 / 移动横竖屏；全键盘/手柄焦点闭环与 WCAG AAA/AA 锁死。 |

---

## 2. 完整界面状态机与页面线框规范

### 2.1 全局 UI 状态机（`UIManager`）

所有 UI 层运行于独立分层 `CanvasLayer`（Layer `10`：空间内联浮标；Layer `20`：游玩工作台 HUD；Layer `30`：侧滑抽屉/暂停设置；Layer `40`：模态确认与终幕导出），严禁与 3D 交互抢占射线（抽屉/设置展开时自动向 `CameraRig` 申请 `LOCK_UI_OVERLAY`）。

```mermaid
stateDiagram-v2
    [*] --> UI_SPLASH : 启动引擎 & 加载字体/账本
    UI_SPLASH --> UI_TITLE : 1.2s 自动淡入 / 点击跳过

    state UI_TITLE {
        [*] --> TitleHome
        TitleHome --> SlotDrawer : 点击「继续故事 / 新故事」(V1.0)
        TitleHome --> ChapterSelect : 点击「章节回顾」Day 1-25 (V1.0)
        TitleHome --> ShelfCodex : 点击「纪念物陈列」QUAD_SHELF
    }

    UI_TITLE --> UI_PLAY_HUD : 进入三笔短笺(P0) / 选关 / 新建或继续周目
    UI_TITLE --> UI_PAUSE_SETTINGS : 点击「设置」
    UI_TITLE --> UI_CREDITS_LICENSES : 点击「制作与素材声明」

    state UI_PLAY_HUD {
        [*] --> PlayingClean : 常驻 HUD <= 10%
        PlayingClean --> QuadrantEdgeFocus : 鼠标移近桌缘 / 轻触象限标 (QUAD_*)
        QuadrantEdgeFocus --> PlayingClean : 返回桌面主区 (QUAD_DESK)
        PlayingClean --> Tier3GentleHint : 停滞 >= 45s 或第 2 次点提示
        Tier3GentleHint --> PlayingClean : 玩家产生有效交互即消退
    }

    UI_PLAY_HUD --> UI_SOUL_DRAWER : 左下角拉签拨开 / 热键 J / 点手账折角
    UI_SOUL_DRAWER --> UI_PLAY_HUD : 收起抽屉 / 点击 #ID 触发镜头聚焦后自动微收

    UI_PLAY_HUD --> UI_PAUSE_SETTINGS : Esc / 安卓返回键 / 左上角「合上·停顿」
    UI_PAUSE_SETTINGS --> UI_PLAY_HUD : 继续回到桌边
    UI_PAUSE_SETTINGS --> UI_TITLE : 返回封面 (确认已原子保存)

    UI_PLAY_HUD --> FinaleCutscene : 砸下实体回车 / 终幕反扣 (UI 全退场 22.0s)
    FinaleCutscene --> UI_RECEIPT_EXPORT : N5_LINGER 驻足结束或打开桌角明信片

    state UI_RECEIPT_EXPORT {
        [*] --> DualTrackPreview
        DualTrackPreview --> RealityOptInEdit : 可选「改成适合自己生活的话」
        RealityOptInEdit --> DualTrackPreview : 确认或取消
        DualTrackPreview --> ExportDoneToast : 纯文本复制(0水印) / PNG保存(0水印)
    }

    UI_RECEIPT_EXPORT --> UI_SOUL_DRAWER : 终幕回看/5步硬删手账
    UI_RECEIPT_EXPORT --> UI_TITLE : 主按钮「合上手账」(0.8s 合本硬退出)
```

### 2.2 核心页面线框与信息结构规范

#### ① 冷启动页（`UI_SPLASH`）
- **布局**：深海夜蓝底 `#101E2E`（对齐 `M11` 序幕基准），中央微弱呼吸的朱砂红印泥方标 `48×48dp` + `霞鹜文楷` 竖/横排版《字不听话》+ 底部 `14px` 淡米灰离线校验小字（不显示假加载百分比）。
- **交互**：首帧完成 `user://soul_state.json` v3 校验与字体预热；支持任意点击/按键 `0.25s` 静默切入 `UI_TITLE`（无缝进入 3D 雨夜书桌 `CAM_TITLE_WIDE`）。

#### ② 主标题页（`UI_TITLE`）——实时 3D 书桌透视入口
废除旧版正中强压暗遮罩与低对比副标题（修复 `main.gd:277` `COL_INK` 叠暗底的 `1.10:1` 缺陷），采用**左轻右重非对称版式**，保留 70% 画面给雨夜 3D 书桌、`lamp.glb` 暖光锥与「字｜不｜听｜话」四枚斜倚木牌：

```text
+-------------------------------------------------------------------+
| [SafeTop]                                            [静音图标]   |
|  字 不 听 话                                                      |
|  有些话，要划掉几个字才说得出口。  (#F7F1E5 on #141D28, 15.1:1)   |
|                                                                   |
|  ┌──────────────────────┐                                         |
|  │ ▶ 继续故事 (Day 11)  │   ← 仅存在有效档位时置顶                |
|  │   三笔短笺 · 3分钟体验│   ← P0 主推朱砂高亮入口 (#B33727)       |
|  │   完整故事 · 新的一页 │   ← V1.0 (P0态标注「六关快速线」)      |
|  ├──────────────────────┤                                         |
|  │   章节回顾  │  陈列架 │   ← V1.0 解锁 (QUAD_SHELF 入口)         |
|  │   设置中心  │  声明   │                                         |
|  └──────────────────────┘          [3D 书桌：红光标 + 实体回车]   |
| [SafeBottom]              v8.0 · 本地离线手账 · 无云端侧写        |
+-------------------------------------------------------------------+
```
- **存档槽抽屉（点击「继续/新故事」展开）**：V1.0 提供 3 个独立槽位卡片（`slot_1..3`），仅显示 **当前幕次与绝对日历（如 `幕二 · Day 11`）、本局生活切片图标（无标签文字，严禁显露 `L2/D` 代码）、最后一次落笔时间与「导出/清除槽位」**，严禁显示百分比完成度或好感度数值。

#### ③ 游玩极简工作台 HUD（`UI_PLAY_HUD`）——画面占比 ≤ 10%
严格执行低噪沉浸原则，游玩期 2D UI 仅占据四角极边缘，桌面中央 90%+ 空间完全留给 3D 书桌与物理词块：
- **左上角（≤ 3.2% 面积）**：单枚半透明深夜青灰圆角胶囊 `合上`（或暂停图标 `⏸`）+ 极细折叠态日历小印 `Day 11`（点击展开微气泡显示当幕主题短语，日常自动收折）。
- **右上角（≤ 2.4% 面积）**：`🔊 声音` 与 `💡 轻提示` 两个 `44×44px`（移动端 `48×48dp`）极简描边图标按钮；**彻底移除旧版「重试」常驻大按钮**（移入暂停抽屉或长按 `R` / 桌面左下折角轻量复原，防止误触清盘）。
- **左下角（≤ 1.8% 面积）**：珊瑚红绸带质感**「手账折角拉签」**（带微弱折痕阴影），鼠标悬停或触控左滑/上拉即可拖出 `UI_SOUL_DRAWER`；当有新记录入账时仅轻轻呼吸闪烁 2 次，**零红点数字角标**。
- **底部安全区中心（按需出现，≤ 2.6% 面积）**：
  - 常态为空（0 像素占用）；仅在 `Tier 3` 提示（45s/主动点按）、短笺过渡轻引（`letter.gd` prompt）或触屏无障碍单点辅助条（如在需要 `VERB_MARQUEE` 的关卡向触屏端提供单指「框选切换」胶囊）时淡入 `1` 行文字（`#F7F1E5` 嵌于 `rgba(20,29,40,0.90)` 胶囊，字号 ≥ `22px`）。

#### ④ 侧滑白盒 `soul.md` 手账抽屉（`UI_SOUL_DRAWER`）
替代旧版 `main.gd:405` 居中固定溢出弹窗，改为**从屏幕左侧/右侧平滑滑出的 52% 宽度（竖屏 88% 高度上滑）活页纸张抽屉**（支持 `ScrollContainer` 弹性滚动，彻底解决 `>3` 条目溢出）：
- **顶栏切换 Tab（三页签）**：
  1. `活页记录`：按三栏「没有把自己丢下 / 有人为我留过位置 / 我也想留一点位置」展示真实 `kept_segments`（墨笔加粗）与 `struck_segments`（朱砂删除线），每条附带可点击 `#E003 · 关联物件` 徽章（触发 `ledger_trace_requested` 摇镜高亮 3D 物件）与 `[🔒 锁定]` 锁扣切换按钮（`toggle_user_lock`）。
  2. `soul.md 白盒`：使用 `JetBrains Mono` 等宽字体实时渲染单向编译后的 `user://soul.md` 五分区只读全文，顶部提供「复制文件路径 / 导出 `.md`」与清晰边界说明（“未记录你的犹豫时长与撤回次数”）。
  3. `边界与陈列`：内置 **`do_not_prompt_reconcile` 低压安全开关**（显式说明：“开启后，本局与后续节点不再出现原生家庭和解提示”）、本局已见证物件无数字图鉴。
- **5 步物理零残留硬删交互流**：点击条目旁极简「抹去这一页」→ 抽屉内原位展开二步确认卡片（明确告知：“将从 `soul_state.json`、`soul.md`、桌面 3D 物件及本地未发送回执中彻底移除，不留副本”）→ 确认后播放纸页抽离动画并同步刷新背景 3D 桌面物件（`state_epoch += 1`）。

#### ⑤ 暂停与完整设置中心（`UI_PAUSE_SETTINGS`）
从左上角 `合上/暂停` 或 `Esc` / 物理返回键呼出（左侧磨砂纸卡菜单，右侧保留半透微暗 3D 书桌呼吸）：
- **基础与声音**：主音量 / 环境雨声与风声 / 桌面拟音与语音播报独立推子（对接 `M15` 6 总线 `AudioDirector`），一键静音切换。
- **镜头与防眩晕（对接 `M13`）**：`减少动态与防眩晕 (reduce_motion)` 开关、微视差强度滑块（`0%–100%`）、微震屏强度滑块（`0%–100%`）、景深虚化开关（PC 默认开/移动默认关）。
- **阅读与无障碍（对接 `M17` 跨端输入 & `M18` 无障碍中心）**：`1.35× 清晰大字模式`、`高对比度护眼底衬`、`触屏单点辅助（替代长按/框选拖拽）`、全键盘方向键导航提示。
- **安全边界与存档**：`do_not_prompt_reconcile` 安全开关、当前章节重开本节、返回标题页（自动原子保存）。

#### ⑥ 终幕回执单与双轨平权导出页（`UI_RECEIPT_EXPORT`）
在 `M10` 22.0s 五拍演出落定进入 `N5_LINGER` 自由驻足后，点击桌角未封口明信片打开（P0 对应砸回车后 `END` 态）：
- **左侧（或竖屏上半区）**：实时 `SubViewport` 高清纸纹明信片预览（`1024×1360` 比例），**彻底移除旧版 `"爱意回执单"` 大标题与底部 `"字 不 听 话 · 私 人 手 账"` 硬编码水印**；提供可选「极淡日期微戳 开/关」与可选「改成适合自己生活的话」单行微调输入框（仅在玩家点击后激活，`opt_in_reality = true`）。
- **右侧（或竖屏下半区）**：**100% 视觉权重平权双轨卡片**：
  - **轨道 A｜「发给现实里的某个人」**：显示净句预览 + 可一键剔除的低压力后缀开关（如 `“不用急着回”`）+ 「仅复制纯文本」+ 「保存无水印明信片 PNG」。
  - **轨道 B｜「留给明早的自己」**：同尺寸、同字号、同配色卡片，支持自选备忘短句 + 「仅复制纯文本」+ 「保存无水印明信片 PNG」。
- **底部唯一收束主按钮**：**「合上手账」**（`0.8s` 合本动画 → 体面硬退出至静止 `UI_TITLE`，零 AI 续聊框、零挽留弹窗）。

#### ⑦ 制作人员与素材声明页（`UI_CREDITS_LICENSES`）
- **结构**：单栏手账活页卷轴，严格映射仓库 `unruly_words/assets/external/SOURCES.md`、`OFL.txt` 与 `GODOT.txt` 真实清单（Godot 4.8 MIT、霞鹜文楷 SIL OFL 1.1、Poly Haven CC0 1.0、Mozilla Common Voice 25.0 zh-TW CC0 1.0、Kenney UI Pack CC0 1.0、自制/SciPy+FFmpeg 拟音），并附第三方开源许可原文只读折叠面板，确保合规发布零遗漏。

---

## 3. 空间内联界面（Diegetic UI）与低噪沉浸规范

为达成商业独立游戏级“桌面即界面”质感，所有能由 3D 世界物理表达的状态，**一律禁止升维成 2D 浮动窗口**：

| 信息 / 交互意图 | 旧版做法（v7.4） | v8.0 空间内联界面（Diegetic UI）规范 | 对接模块 |
| :--- | :--- | :--- | :--- |
| **当前天日与幕次** | 顶部 274px 蓝色矩形 `level_badge` | 桌右后/窗台边缘**实体撕页小挂历**（`Day 1–25`），仅在 HUD 折叠态保留极小日期字样 | `M02` / `M12` |
| **能力成长隐喻** | 桌沿发光条 `love_bar_fill`（`desk_world.gd:195`） | **彻底删除进度条**；改由无名红光标形态（Lv.1→Lv.5）+ `Halo1/2/3` 铜环 + 手账 5 阶装帧演化表达 | `M04` / `M09` |
| **字缝撑开张力** | 空中悬浮灰色方盒进度条 `seam_bar_root`（`main.gd:738`） | **沉入纸面字缝**：撑开「没｜事」时仅在字缝底槽显现一条 `2mm` 琥珀暖光缝与纸张纤维拉伸纹，松手即止 | `M06` / `M14` |
| **反向拖回可逆态** | 无（一划即 `queue_free` 销毁） | `VERB_STRIKE` 按住拖拽时仅在字面生成**湿润朱砂墨线**，反向拖回 `>= 45%` 实时淡化消退，不弹任何 UI 提示 | `M06` / `M14` |
| **三层渐进提示** | 点击 `提示` 直接弹窗剧透答案（`main.gd:284`） | **Tier 1 (14s)** 关键字块轻浮呼吸；**Tier 2 (28s)** 交互锚点（字缝/虚线/折角）金边微亮；仅 **Tier 3 (45s)** 出现 1 行 2D 观察轻句 | `M07` |
| **四象限漫游导航** | 无 | 幕间及 `N5_LINGER` 期间，鼠标移近画面左/上/右缘 48px 热区或轻点桌缘微缩描边浮标，显示 1 个词的指向标（`雨窗 / 餐角 / 陈列架`），点击即滑镜 | `M02` / `M13` |
| **随时喘息/暂停阀** | 仅顶栏 `合上` 退回标题 | 点击桌面左下角**反扣手机**（`0.38s` 笃一声熄屏）或长按温杯 `3s` 触发喘息态，零惩罚暂停当前高压回复 | `M08` |

### HUD 占比 ≤ 10% 像素级预算验证（`1280×720` 基准）
- 视口总像素：$1280 \times 720 = 921,600\text{ px}^2$（10% 红线 = $92,160\text{ px}^2$）。
- 常驻游玩控件面积精确配额：
  - 左上胶囊（`合上 · Day 11`）：`136 × 44 = 5,984 px²`
  - 右上双图标（`静音` + `提示`）：`2 × (44 × 44) + 12px 间距 ≈ 3,872 px²`
  - 左下红绸拉签（`手账`）：`96 × 40 = 3,840 px²`
  - 偶发底部单行轻提示条（仅触发时出现，最大 `760 × 52`）：`39,520 px²`
- **常态总占比**：`13,696 / 921,600 = 1.49%`；**含偶发提示条峰值占比**：`53,216 / 921,600 = 5.77%`（远低于 `10%` 上限，确保核心 3D 桌面剧场完整透出）。

---

## 4. 全端安全区（Safe Area）与响应式排版规范

### 4.1 工程底座改造（修复 `project.godot` 与 `export_presets.cfg`）
1. **视口缩放策略切换**：将 `unruly_words/project.godot:28-29` 由 `window/stretch/aspect="keep"` 调整为 `window/stretch/aspect="expand"`（基准设计分辨率维持 `1280×720`），消除 `21:9` 超宽屏与手机全面屏的黑边割裂。
2. **Android 沉浸式刘海配置**：将 `unruly_words/export_presets.cfg:55` 的 `screen/edge_to_edge` 改为 `true`，配合 Godot 运行时 `DisplayServer.get_display_safe_area()` 与 `get_window().size` 动态差值计算物理内边距（`margin_top/bottom/left/right`）。

### 4.2 四端安全区边距与排版矩阵

| 目标设备形态 | 典型分辨率 / 比例 | 安全区硬避让规则（SafeArea Insets） | 3D/2D 布局与 `CameraRig` 联动策略 |
| :--- | :--- | :--- | :--- |
| **桌面标准屏** | `1280×720` / `1920×1080` (`16:9`) | 四边物理安全边距 `24px`（720p 基准）；防投影裁切内缩 `32px` | `UI_PLAY_HUD` 贴四角；`UI_SOUL_DRAWER` 宽 `46%`（`max_width = 640px`）；活字投影高度 `>= 44px` |
| **桌面超宽屏** | `2560×1080` / `3440×1440` (`21:9`) | HUD 外框最大宽度钳位在 `1680px` 居中锚点内，避免颈部横向扫视疲劳 | 3D 房间左右两侧自然延展露出 `QUAD_KITCHEN_CORNER` 与 `QUAD_SHELF` 氛围壁景，禁止拉伸 UI 按钮 |
| **移动端横屏** | `2400×1080` (`20:9`) | 严格读取 `get_display_safe_area()`：挖孔/刘海侧 `>= 48dp`，底部手势横条 `>= 24dp` | 触控热区放大至 `>= 48×48dp`；右下角为拇指单手舒适区挂载 `框选切换`（仅需 `VERB_MARQUEE`/`CORRAL` 关卡显式浮现） |
| **移动端横屏安全区** | `1280×720` / `2340×1080`（R-01 全端统一横屏 `orientation=0`，废除竖屏双布局） | 顶部状态栏/灵动岛避让 `>= 44–54dp`；底部 Home Indicator 避让 `>= 34dp` | 订阅 `M13` `camera_safe_rect_updated(rect_2d)`：3D 核心桌面聚焦上屏 `60%`，下屏 `40%` 承载手账抽屉、双轨出口与提示胶囊，**零重叠** |

### 4.3 三阶字体与无障碍排版铁律（对接 `M11`）
- **字体映射**：`PaperDesk.ttf`（霞鹜文楷，叙事/活字/按钮主文）+ `Inter`（`Day 01` 日历编号/数值）+ `JetBrains Mono`（`soul.md` 白盒源码视图）。
- **WCAG 2.1 对比度硬锁**：继承 `M11` 实测 Token——深青灰面板 `#141D28` 配暖米白字 `#F7F1E5`（`15.10:1` AAA）或琥珀字 `#F2BE5A`（`9.94:1` AAA）；棉纸底 `#F7F1E5` 配炭墨 `#26211D`（`14.17:1` AAA）与朱砂红 `#A83124`（`5.96:1` AA）。
- **动态排版与防截断**：废除 `main.gd:413` 固定像素坐标定位，全面改用 `VBoxContainer / MarginContainer / ScrollContainer` 流式布局；开启 **1.35× 清晰大字模式** 时，所有卡片自动撑高折行，焦点导航取消 `FOCUS_NONE`（修复 `main.gd:215`），完整支持 `Tab / 方向键 / Enter / Esc` 与手柄十字键环形高亮框。

---

## 5. 上下游模块精确接口契约（Interfaces）

### 5.1 上游输入契约（`UIManager` 消费谁）
| 上游模块 | 订阅信号 / 读取数据 | UI 响应与严格约束 |
| :--- | :--- | :--- |
| **`M03` / `M05` 剧本与路由** | `SceneDescriptor {scene_id, day, act, chapter_title, life_pack, route_mode}` | 更新折叠态日历 `Day D` 与标题页继续按钮文案；**严禁在任何 UI 界面打印 `L1–L6`、`A–G/M` 分类标签或心理诊断词** |
| **`M06` / `M07` 动词与提示** | `hint_tier_changed(tier: 0..3, gentle_text: String)`、`verb_mode_changed(active_verbs)`、`lock_gesture_changed(is_locked)` | `tier 0..2` 零 2D 弹窗；`tier 3` 淡入底部 1 行观测轻句；拖拽中锁定 HUD 抽屉滑出，防误触 |
| **`M08` 空间触感仪式** | `ritual_prompt_requested(text)`、`phone_flipped_state(is_paused)` | 手机反扣即同步将静音/喘息提示置入非侵入轻状态；仪式进度由 3D 物件自表达，禁出圆形百分比读条 |
| **`M09` 权威账本 (`SoulLedger`)** | `user://soul_state.json` (`schema_version: 3`)、`soul_md_recompiled(md_text)`、`ledger_updated(entries, stage)` | 抽屉打开时只读渲染；点击移除调用 `SoulLedger.delete_memory(entry_id)` 后等待 `state_epoch` 确认刷新界面 |
| **`M10` 终幕与导出** | `finale_completed(variant_id, replay_beats)`、`export_ready(clean_text, track)` | 22s 演出期间强制隐藏全部 2D UI；进入 `N5_LINGER` 后激活桌角明信片双轨导出页与「合上手账」按钮 |
| **`M11` & `M13` 视觉与镜头** | `ArtPaletteTokens`、`camera_safe_rect_updated(rect_2d)`、`quadrant_focused(quad_id)` | 实时将核心编辑安全框写入 UI 避让盒；切换象限 (`QUAD_*`) 时更新边缘微缩返回标 |

### 5.2 下游输出契约（`UIManager` 驱动谁）
| 下游模块 | 发出信号 / 调用方法 | 载荷与语义约束 |
| :--- | :--- | :--- |
| **`M09` 账本控制** | `SoulLedger.delete_memory(entry_id)` / `toggle_user_lock(entry_id)` / `set_safety_boundary("do_not_prompt_reconcile", bool)` / `opt_in_to_reality(entry_id, text)` | 任何删除/修改操作必须先经由抽屉二次确认并触发 5 步零残留硬删，严禁 UI 自行拼接覆盖 `soul.md` |
| **`M10` 导出与硬退出** | `export_clean_text(track, text)` / `export_postcard_png(track, text, include_date)` / `close_journal_hard_exit()` | 剪贴板仅传净句字符串；导出 PNG 默认 `watermark = false`；硬退出销毁内存易失草稿并归位 `UI_TITLE` |
| **`M13` 镜头调度** | `CameraRig.request_quadrant(quad_id)` / `CameraRig.focus_prop(entry_id, prop_id, quad_id)` / `CameraRig.set_ui_overlay_lock(bool)` | 点击手账 `#ID` 徽章或边缘象限标时发出；抽屉打开时冻结视差 |
| **`M15` 音频与拟音** | `ui_sfx_requested(sfx_id: String)`（`"paper_slide" / "tab_tick" / "wax_seal" / "book_close" / "toggle_soft"`） | 所有 UI 反馈走纸张/木质/轻拨拟音，禁用廉价电子蜂鸣声 |
| **`M20` 设置持久化（`SoulLedger.settings`）** | `SoulLedger.settings.save_user_prefs(dict)` | 存储音量、防眩晕开关、大字/高对比模式、触控辅助模式，独立于局内 `soul_state.json` |

---

## 6. 双轨范围切分：P0 赛前路演版 vs V1.0 完整正式版

| 功能子项 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（Full Indie Release） |
| :--- | :--- | :--- |
| **启动与标题页** | 冷启动 0.8s + 修复 `1.10:1` 对比度的 `UI_TITLE`，突出「三笔短笺」与「六关故事」双入口 + 「继续/设置/声明」 | 完整接入 3 独立存档槽位卡片、Day 1–25 章节回顾、直达 `QUAD_SHELF` 纪念物陈列架入口 |
| **游玩 HUD 与内联** | 顶角极简胶囊 + 左下角 `手账` 折角（常驻占比 `<= 10%`），移除 `love_bar_fill` 与常驻 `重试` 按钮；字缝暖光替代悬浮血条 | 补齐四象限桌缘微缩导览锚点（`QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`）与三层提示全链路 |
| **侧滑手账抽屉** | `ScrollContainer` 侧滑抽屉，接入 `user://soul_state.json` 真实数据、三栏显示、5 步硬删确认、`soul.md` 只读页与 `do_not_prompt_reconcile` 开关 | 新增手账 5 阶装帧动态视觉皮肤、`#ID` 点击摇镜聚焦 3D 物件、`[user-locked]` 锁扣与单局档案切换 |
| **设置与声明页** | 轻量暂停抽屉：音量/静音、防眩晕 `reduce_motion` 开关、重开本节、返回标题；挂载 `SOURCES.md` 离线署名页 | 完整设置中心：三路音频独立推子、视差/震屏/DOF 滑块、1.35× 清晰大字、高对比模式、全键盘/手柄焦点导航 |
| **终幕与全端安全区** | 去掉回执单 PNG 水印，上线「发给某人 / 留给明早自己」双轨纯文本复制与 PNG 保存 + 「合上手账」硬退出；实装 `aspect="expand"` + SafeArea 边距 | 衔接 22s 五拍终幕与 `N5_LINGER`，新增「改成适合自己生活的话」认领编辑、明信片正反预览与 1280×720 及 21:9/移动端横屏 `aspect="expand"` 安全区响应式布局（R-01 全端统一横屏） |

---

## 7. 仓库现状核查（`ISSUES` 清单）与可验证验收标准

### 7.1 实测发现的仓库 UI/UX 缺陷（基于已读文件）
1. **`unruly_words/project.godot:28-29` 与 `main.gd:247,256`、`export_presets.cfg:55`**：全局视口设为 `aspect="keep"`，HUD 根节点写死 `Vector2(1280, 720)` 与全绝对像素坐标，且 Android `screen/edge_to_edge=false`、无 `DisplayServer.get_display_safe_area()` 避让，无法适配 21:9 超宽屏与异形屏手机安全区。
2. **`unruly_words/scripts/main.gd:277` 与 `main.gd:215`**：标题副文案用 `COL_INK`（`#241A25`）压在 `#0B1324` 暗渐变遮罩（第 263 行）上，对比度实测 `1.10:1` 严重失效；`_btn()` 工厂统一写死 `focus_mode = Control.FOCUS_NONE`，彻底阻断键盘/手柄焦点操作。
3. **`unruly_words/scripts/main.gd:405-437`**：`_open_journal()` 在 `605px` 高面板中以固定 `140px` 行距排布条目且无 `ScrollContainer`，超过 3 条必然溢出；`_confirm_removal()` 直接调用 `child.get_meta("act")`（未先校验 `has_meta`）且未清理 `.bak/.tmp` 或作废旧回执 PNG。
4. **`unruly_words/scripts/main.gd:380, 1424, 1459`**：`_take_letter()` 硬编码复制 `"我爱你"`；`_render_receipt_content()` 在导出的 `1024×1360` PNG 上强制绘制 `"爱意回执单"` 与 `"字 不 听 话    ·    私 人 手 账"` 水印，违背零水印平权导出红线。
5. **`unruly_words/scripts/main.gd:280-296`**：缺少独立暂停/设置界面、存档槽与署名展示页，游玩态顶栏常驻 6–7 枚按钮及 `desk_world.gd:195` 数值进度条 `love_bar_fill` 违背低噪空间内联原则。

### 7.2 可验证验收标准（待工程落地后实跑断言）
- [ ] **HUD 面积预算实测**：在 `1280×720` 与 `1920×1080` 下通过自动化脚本遍历 `UI_PLAY_HUD` 所有可见 `Control.get_global_rect()`，确认常态总覆盖率 `<= 5%`、含 `Tier 3` 轻提示峰值 `<= 10%`，且与 `camera_safe_rect_updated` 零交集。
- [ ] **WCAG 与焦点导航实测**：运行配色对比度校验断言主标题副文、提示胶囊、手账与设置页全部正文 `>= 7.0:1`；纯键盘（禁用鼠标）完成「标题启动 → 打开设置开启防眩晕 → 打开手账执行 5 步移除 → 终幕复制与合上手账」全链路无死胡同。
- [ ] **零溢出与零水印实测**：在 `user://soul_state.json` 注入 10 条手账记录并开启 `1.35×` 大字模式，验证 `UI_SOUL_DRAWER` 可完整滚动无截断；触发双轨导出后校验 `DisplayServer.clipboard_get()` 与输出 PNG 图像均不含游戏名与广告水印。
- [ ] **四端 SafeArea 截图回归**：通过 `--capture-shots` 模拟 `16:9`、`21:9`、`20:9`（含模拟左侧刘海 64px）与 `16:10` 平板横屏（含顶部 54px/底部 34px 安全区），人工及脚本校验全页面无按钮贴边遮挡、无文字压进 3D 核心字块区。


---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 审计闭环）

- **章节回顾隔离**：标题页「章节回顾」进入只读沙箱 `ChapterReplayMode`（克隆对应节点入口快照），绝不污染 `slots[active_slot_id]` 主线因果账本。
- **关内退回标题**：仅保存 `current_node_id` 节点入口检查点并清空未提交划痕，避免与显式提交语义冲突。
