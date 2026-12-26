<!-- module_id: M25 | pillar: 验证与发行 | priority: P0 核心骨架 | status: ISSUES | tags: 制片排期, 里程碑, 风险控制, 双人协作, 双轨封版 -->


# M25 执行制片：双轨制片排期、里程碑门禁与协作风控规格书

> **模块编号**：`M25`｜**所属支柱**：验证与发行｜**优先级**：`P0 核心骨架`  
> **当前时间锚点**：`2026-12-26 18:00 (+08:00)` → **P0 封版硬死线**：`2026-12-27 12:00 (+08:00)`（剩余 **18 小时**）  
> **状态判定**：`ISSUES`（实测核查发现 5 项当前工作区与宪章/导出/文档口径不一致及待闭环风险，详见第 6 节）

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升

v7.4 交付态（含当前工作区未提交的 `letter.gd` / `rehearse.gd`）属于典型的**黑客松单人冲刺工作流**：文档分散在 `README.md`、`HANDOFF_FOR_CODEX.md` 与 `docs/plans/2026-12-26_weipai_master_execution_plan.md`，缺少小时级硬门禁、Cut-Line 自动降级规则、双人改写 `main.gd`（1625 行）的物理文件锁，以及从路演 Demo 演进至商业级 5 幕 18 关独立游戏的 8 周生产管线。

| 制片维度 | 旧版原型状态（v7.4 工作区现状） | v8.0 M25 商业级执行制片规格 |
| :--- | :--- | :--- |
| **排期与节奏** | `docs/plans/2026-12-26_weipai_master_execution_plan.md` 仅有路演讲稿与待验清单，无小时级关键路径与 8 周里程碑 | **双轨同源制片表**：轨道 1（18h 赛前封版按 2–3 小时切块锁死 Go/No-Go）+ 轨道 2（8 周 M1–M5 商业独立游戏冲刺，绝不维护两套代码库） |
| **协作与合并保护** | `main.gd` 单文件达 1625 行，且当前工作区有 8 个已修改文件与多批未跟踪文件未 commit | **双人互斥文件锁矩阵（`LOCK_ZONE_A/B`）**：严格按目录与接口冻结线切分所有权，禁止双人同时触碰 `main.gd`、`project.godot` 与 `export_presets.cfg` |
| **降级与保底策略** | 无书面 Cut-Line，突发 bug 容易导致赛前打包崩盘或录像失效 | **三级熔断降级线（`CUT_L1`–`CUT_L3`）**：以 `feishu_48h_checklist.jsonl` 4 项硬交付为底线，明确何时冻结新特性并切向兜底分支与 74s/90s 实机视频 |
| **WBS 与飞书同步** | `feishu_48h_checklist.jsonl` 4 条交付项全部处于 `["未开始"]` | 输出可直接落入飞书《工程与原型任务》表的原子 WBS、前置依赖与 `Gate` 校验命令 |
| **风险管控** | 仅口头提示“字体/泄漏/真机未测” | 针对实测暴露的基线漂移、字体子集漏字、GL Compatibility 着色器与 `love_bar_fill` 残留等建立 **Top 10 风险矩阵 + 一键回退指令** |

---

## 2. 轨道 1：P0 冲刺排期（18 小时微派 π 客松封版 · `Gate-P0-00` 审批通过后 14 净工时窗口 → `12-27 12:00`）

> **P0 核心战略**：基于当前工作区已可运行的「三笔短笺（`letter.gd`）+ 六关故事（`main.gd` + `level_data.gd`）」双入口底座，**零重写**补齐真机实测、去硬编码手账与安全开关，确保 12:00 准时交付 `feishu_48h_checklist.jsonl` 全部 4 项硬产物。

### 2.1 18 小时关键路径（Critical Path）与小时级门禁

```mermaid
flowchart LR
    G0["前置硬门禁 Gate-P0-00<br/>Codex+Gemini 双审 PASS + 用户终审"] --> T0["0-2h Gate-P0-01<br/>基线提交+显式gl_compatibility+对比度/去水印/去love_bar"]
    T0 --> T1["2-5h Gate-P0-02<br/>soul_state v3 原子硬删+4便签+安全硬锁"]
    T1 --> T2["5-8h Gate-P0-03<br/>泄漏清零+WAV合规替换+三端导出"]
    T2 --> T3["休整缓冲 4h"]
    T3 --> T4["8-11h Gate-P0-04<br/>Win/Android真机实测+3人静音盲测"]
    T4 --> T5["11-13h Gate-P0-05<br/>90s实机高光录屏+LICENSE/AI_DISCLOSURE"]
    T5 --> T6["13-14h Gate-P0-06<br/>飞书4项交付提交与封版Tag"]
```

| 时间段（+08:00） | 里程碑门禁 | 核心工项（按优先级序列） | 负责人（双人角色） | 硬性通过判据（命令/实测） |
| :--- | :--- | :--- | :--- | :--- |
| **12-26 18:00–20:00** | **Gate-P0-01**<br/>基线快照锁定 | 1. 审核并分批提交当前工作区 8 个已改文件与 `letter.gd`/`PaperDesk.ttf`/`rehearse.gd` 至 `main`（或 `feat/p0-rc1`），打基线 tag `p0-base-1226`。<br/>2. 显式补齐 `project.godot` 桌面 `renderer/rendering_method="gl_compatibility"`；修复 `main.gd:277` 标题对比度至 `>=4.5:1`、移除 `desk_world.gd` `love_bar_fill` 与 `main.gd:1459` 回执水印、为 `main.gd:435` 补 `has_meta("act")` 与 `still_life.gd:148`/`sfx.gd:31` 补 `.get()` 保护。 | Owner A（工程主控） | `git status` 干净；`godot --headless --path unruly_words --quit-after 5 -- --smoke-test` 输出 `ok:true` |
| **12-26 20:00–23:00** | **Gate-P0-02**<br/>核心差异化闭环 | 1. 在 `soul_journal.gd` 中落盘最小版 `user://soul_state.json`（含 `schema_version: 3`、`entries`、`do_not_prompt_reconcile` 锁与单向编译 `user://soul.md`），替换 `main.gd:825,827,854,855,1606` 引用的 `JOURNAL_DEFAULTS` 写死文案。<br/>2. 在 `level_data.gd` 接入 4 张桌边无标签便签快速包（对应 `L1/L2`、`L3/L4`、`L2/L6`、`L5` 语料）及终幕「留在这里 / 复制『我爱你』」双轨无水印出口。<br/>3. 若新增汉字，立即重跑 `tools/subset_wordshop_font.py` 更新 `PaperDesk.ttf`。 | Owner A（逻辑/手账）<br/>Owner B（语料/便签文案） | 删页后 `user://soul.md` 与纪念物同步移除；开启 `do_not_prompt_reconcile` 后 0 处原生家庭和解词条；无缺字方框 |
| **12-26 23:00–02:00** | **Gate-P0-03**<br/>零泄漏与三端构建 | 1. 排查并修复退出时 `ObjectDB` / `Resource` 泄漏（重点检查 `main.gd` 动态创建材质、tween 与 `SubViewport` 释放）。<br/>2. 执行 `Linux`、`Windows Desktop`、`Android` 三端导出，核对 `export_presets.cfg` 中 `OFL.txt`/`SOURCES.md`/`GODOT.txt` 完整打入包内。 | Owner A（内存与导出）<br/>Owner B（合规清单核验） | `--smoke-test` 与 `--rehearse` 4 条回放全 PASS 且退出 0 泄漏；产出 `Wordshop.x86_64`、`Wordshop.exe`、`Wordshop.apk` |
| **12-27 02:00–06:00** | 休整与护航窗口 | 强制睡眠 4 小时；避免疲劳改崩主干。 | 全员 | 禁止在此时段向主分支提交未经测试的重构 |
| **12-27 06:00–09:00** | **Gate-P0-04**<br/>真机与盲测验收 | 1. **物理真机实跑**：在 Windows 实机运行 `Wordshop.exe`，在 Android arm64 真机安装 `Wordshop.apk` 验证横屏触控、长按框选与复制剪贴板行为。<br/>2. **3 人无剧本盲测**（对齐 `weipai_master_execution_plan.md:62`）：关掉声音盲测三笔短笺，记录首次卡顿点；验证 ≥2/3 受试者认出「上周日的我」留饭与笔迹重现。微调虚线亮度或停顿时长。 | Owner B（盲测主持与文档）<br/>Owner A（真机缺陷热修） | Win/Android 真机 0 闪退；盲测 ≥2/3 达成认知目标；热修后重跑 `--storage-test` 通过 |
| **12-27 09:00–11:00** | **Gate-P0-05**<br/>录屏与开源文档 | 1. 录制 1–3 分钟实机演示视频（优先真人流畅实操 90s 高光版，保留 Godot Movie Maker 生成的 `三笔短笺.mp4` 作为现场断网/卡顿备用片）。<br/>2. 完善 `README.md` 与项目说明 PDF/Markdown（功能、痛点、创新、AI 使用范围与 `SOURCES.md` 开源素材清单），核查包体与仓库不含调研原话、个人凭据与未授权参考原型。 | Owner B（视频剪辑与文档）<br/>Owner A（仓库清理与 Tag） | MP4 可在 VLC/浏览器静音独立播放；`git status` 干净并打封版 Tag `v0.8-p0-weipai` |
| **12-27 11:00–12:00** | **Gate-P0-06**<br/>飞书与赛场提交 | 将 4 项交付上传并更新 `feishu_48h_checklist.jsonl` 对应飞书记录状态；现场投屏机提前做 1 次 16:9 预热与备用视频首帧暂停测试。 | 双人联合确认 | 11:30 前完成赛场系统提交，11:30–12:00 仅作预留缓冲 |

### 2.2 P0 必保交付物清单（对齐 `feishu_48h_checklist.jsonl`）

| 编号 | 飞书交付项 | 实体交付物与路径约定 | 验收底线 |
| :---: | :--- | :--- | :--- |
| **D1** | 可运行 Demo 原型 | `build/wordshop/Wordshop.exe`（Win x64）、`Wordshop.x86_64`（Linux）、`Wordshop.apk`（Android arm64-v8a） | 无需联网/登录；双入口（三笔短笺 + 六关故事）可一键直达；`--fullscreen -- --letter` 正常 |
| **D2** | 1–3 分钟实机演示视频 | `build/wordshop/demo_highlight_90s.mp4` + 备用 `三笔短笺.mp4`（73.6s 引擎回放） | 1080p/720p H.264，纯实机画面无 PPT 配音，静音可读懂 |
| **D3** | 项目说明文档 | `README.md` + 导出版 `docs/release/P0_Project_Brief.pdf`（或 `.md`） | 明示痛点/创新（物理文字 + `soul.md` 白盒删除 + 无感便签）、AI 使用边界与 `SOURCES.md` 开源素材声明 |
| **D4** | 公开代码仓库 | 公开仓库 `pkson`（`main` 分支 + `v0.8-p0-weipai` tag，待用户审批后统一提交推送） | 含完整 `README.md`、可复现运行与导出命令、不含本地隐私与超大临时构建产物 |

### 2.3 Cut-Line 三级熔断降级底线（时间告急时保命机制）

- **警戒线 `CUT_L1`（2026-12-27 00:00 若 `soul_state.json` 5 步硬删或 4 套便签包未通）**：立即停止新增便签文案与 3D 纪念物热替换，仅裁剪额外便签文案与 3D 热替换，**严禁裁剪 `user://soul_state.json` v3 与提交后发布的 5 步物理零残留硬删隐私底线**，保住 `Gate-P0-03` 准时出包。
- **警戒线 `CUT_L2`（2026-12-27 08:30 若 Android 真机触控或某端导出仍阻塞）**：Android 若 arm64 真机出现不可控渲染花屏，立即切保 Windows/Linux 桌面端实体包 + Android 模拟器实录兜底，并在提交说明中诚实标注已测平台。
- **绝对死线 `CUT_L3`（2026-12-27 10:30 若新改动引入崩溃或回放失败）**：**仅允许回退至已通过 `Gate-P0-02` 隐私与 5 步硬删门禁的全绿 Tag（`p0-privacy-green`）**，严禁回退至无 `soul_state.json` v3 的 `p0-base-1226`；若 `p0-privacy-green` 尚未达成则只交付已验证的 73.6s/90s 实机演示视频而绝不发布缺失隐私硬底线的可执行包；11:00 后封冻代码。

### 2.4 双人协作文件锁与目录分工规范（防覆盖铁律）

由于当前 `unruly_words/scripts/main.gd` 为 1625 行单文件且 P0 阶段无时间完成大重构，P0 冲刺期间执行**严格单文件写锁（Single-Writer Lock）**：

| 所有权区域 | 锁定目录 / 文件 | 唯一写权限人 | 另一方操作规范 |
| :--- | :--- | :--- | :--- |
| **Zone A：引擎核心与导出** | `unruly_words/scripts/main.gd`、`desk_world.gd`、`soul_journal.gd`、`still_life.gd`、`letter.gd`、`project.godot`、`export_presets.cfg`、`tests/rehearse.gd` | **Owner A** | 严禁直接修改；如需改动文案或参数，向 Owner A 提 JSON/常量表 PR |
| **Zone B：数据文案、资产与发行文档** | `unruly_words/scripts/level_data.gd`（仅常量表区间）、`unruly_words/assets/external/SOURCES.md`、`README.md`、`docs/`、`tools/subset_wordshop_font.py`、`build/` 视频与说明书 | **Owner B** | 修改 `level_data.gd` 前先口头/消息锁占，改完立即 commit；新增汉字必顺手验证字集脚本 |
| **只读冻结区（禁止写入）** | 根目录旧原型（`project.godot`、`scenes/`、`scripts/`、`shaders/`）、`docs/research/datasets/` 原始访谈与论坛语料 | **双方只读** | 严禁删改，严禁打入发布包 |

> **Git 同步节拍**：P0 期间每 **90 分钟**或每个 `Gate` 完成时执行一次 `git pull --rebase && git push`，任何提交前必须通过 `--smoke-test`（耗时 < 5s）。

---

## 3. 轨道 2：V1.0 完整正式版 8 周冲刺排期（商业 / 独立游戏节规格）

P0 封版后，基于同一套 `unruly_words/` 代码库启动 **8 周（56 天，双人团队现实容量）V1.0 商业完整版开发（且开工硬前置为 Gate-P0-00：Codex+Gemini 双审通过 + 用户终审批准）**，分 **M1–M5 五大里程碑门禁**推进，实现从「3 笔短笺 + 6 关」到「5 幕 18 章（45–75 分钟）+ 4 空间幕间 + `L1–L6 × A–G/M` 64 格无感分流 + 22s 五拍终幕」的完整跃升。

```mermaid
gantt
    title 《字不听话》v8.0 V1.0 完整正式版 8 周制片排期（开工前置：Gate-P0-00 通过）
    dateFormat  YYYY-MM-DD
    section M1 架构重构与四象限灰盒 (W1-W2)
    拆解main.gd与3Autoload+StateLedger v3 :m1a, 2026-12-28, 7d
    四象限3D灰盒房间+8机位+Token代数切片  :m1b, 2027-01-04, 7d
    section M2 22节点内容与8仪式 (W3-W4)
    18主线关(LVL_01-18)+4幕间(INT_01-04)  :m2a, 2027-01-11, 7d
    64格稀疏覆写+8触感仪式+无障碍安全护栏 :m2b, 2027-01-18, 7d
    section M3 3D精模与6总线动态音频 (W5-W6)
    8模型4HDRI迁移与24槽位精模替换        :m3a, 2027-01-25, 7d
    5相色彩脚本+6着色器+6总线48条OGG音频  :m3b, 2027-02-01, 7d
    section M4 终幕与16人两轮盲测 (W7)
    22s匹配剪辑+6结局+16人2轮跨年龄盲测   :m4a, 2027-02-08, 7d
    section M5 QA与商店正式封版 (W8)
    五层QA回归+自定义裁剪模板+v1.0.0封版  :m5a, 2027-02-15, 7d
```

| 里程碑 | 周期 | 核心建设目标（对齐上游 M01–M24 模块） | 强制准出验收门禁（Go / No-Go Gate） |
| :--- | :--- | :--- | :--- |
| **M1 · 核心底座重构与垂直切片** | **Week 1–2**<br/>(Day 1–14) | 1. 拆解 `main.gd`（1625 行）为 `PuzzleRunner`、`CursorController`（Lv.1→Lv.5）、`HudShell` 与 6 大 `VERB_*` 处理器；消除 `level_idx` 硬编码分支。<br/>2. `soul_journal.gd` 全面升级为 **StateLedger v8.0**（`user://soul_state.json` `schema_version: 3`、三域物理隔离、5 步级联硬删、3 存档槽）。<br/>3. 落盘「同一路由，四种现实」垂直切片 + **四象限 3D 灰盒房间与 8 机位原型**（为 M2 空间幕间与 8 仪式提供载体，彻底消除依赖倒挂）。 | 1. `main.gd` 降容至 ≤350 行协调壳；<br/>2. `VERB_STRIKE` 反向拖回 ≥45% 实时消退实测通过；<br/>3. 5 步硬删后 `user://soul_state.json`、`user://soul.md`、`.bak/.tmp` 与 3D `bound_entry_id` 物件 100% 同步回滚；<br/>4. `validate_v61_contract.py` + Godot 自动化用例全绿。 |
| **M2 · 五幕 18 关与 6 生活包量产** | **Week 3–4**<br/>(Day 15–28) | 1. 量产 **18 主线关（`LVL_01`–`LVL_18`）+ 4 空间探索幕间（`INT_01`–`INT_04`）**，严格绑定 Day 1–25 绝对单调日历，配置每关 2–3 条平等成立的多解路径与退缩余波（`retreat_aftermath`）。<br/>2. 接入 `L1–L6 × A–G/M` 64 格无感分流数据包，实装四档防误伤本地护栏（Tier A–D）与 `do_not_prompt_reconcile` 渲染前硬过滤。<br/>3. 实装 M08 四象限 8 大触感仪式（含提前松手温柔接住与 6s/8s 静置等价）。 | 1. Python 静态脚本校验 18 关 × 6 生活包零死锁、零咨询室黑名单禁用词、零唯一正解判定；<br/>2. 70 条访谈与 40 篇论坛语料边界覆盖率 100%；<br/>3. 开启 `do_not_prompt_reconcile` 全流程跑通且 0 处和解诱导词条触发。 |
| **M3 · 3D 美术与动态音频升级** | **Week 5–6**<br/>(Day 29–42) | 1. 执行 M12 资产迁移：将根目录 `assets/` 的 8 个 Poly Haven CC0 模型、4 张 1K HDRI、5 套 PBR 贴图与 `rain_window` / `mirror_fog` / `light_shaft` 迁入 `unruly_words/assets/`；按 `4.10m × 2.08m` 书桌脚印基准（P0 桌板 `0.07m` 对齐 `desk_world.gd:121`，V1.0 含腿 `0.80m`）扩编至 24 个 `.glb` 槽位（覆盖 `QUAD_DESK/WINDOW/KITCHEN_CORNER/SHELF`）。<br/>2. 落盘 M11「五幕+4+1相」色彩光照状态机、M13 8 机位指数阻尼导轨（16:9 / 21:9 横屏主视角自适应）与 M14 `GL Compatibility` 安全着色器/35ms 局域顿帧。<br/>3. 升级 M15–M17 垂直分层动态音景、语音过滤与触觉反馈。 | 1. 废除 `desk_world.gd` 中 `love_bar_fill` 与偏紫基调 `#1B1523`；<br/>2. `QUAD_SHELF`（22 件叙事纪念物映射至 24 `.glb` 槽位）无数字陈列正常工作；<br/>3. 副标题及全部 UI 对比度满足 WCAG ≥4.5:1；<br/>4. 桌面 Forward+ 与移动端 GL Compatibility 帧率均达标且无字面颗粒噪点。 |
| **M4 · 跨端优化与盲测打磨** | **Week 7**<br/>(Day 43–49) | 1. 实装 M10 **22.0s 五拍《同一张桌子，三个晚上》**匹配剪辑（零黑屏 `fade_to_black`）、6 种平权终幕变体确定性解析与 `N5_LINGER` 自由驻足。<br/>2. 组织 **16 名跨年龄（18–70 岁）真实受试者两轮分层盲测**（每轮 8 人，与 M24 100% 统一）（覆盖都市独居、照护者、边界重建、退休长辈等），收集首日卡点、文字可读性与情感余韵反馈并迭代调优。<br/>3. 全端压力测试（Android arm64 真机热耗与内存、触控手势容错、自动化全结局回归）。 | 1. 16 人两轮盲测通关率 100%，无一人被卡死或感到被说教/侧写；<br/>2. 6 种平权结局均通过自动回归校验（`resolve_finale_variant`）；<br/>3. 全流程连续运行 75 分钟 0 崩溃、退出 0 ObjectDB / 0 Resource 泄漏。 |
| **M5 · 发行与开源封版** | **Week 8**<br/>(Day 50–56) | 1. 按全量 18 关汉字集自动重跑 `tools/subset_wordshop_font.py` 并纳入 CI 缺字零容忍检查。<br/>2. 制作 Steam / TapTap / itch.io 商店页面物料、60s/120s 商业预告片与媒体包。<br/>3. 完成双轨无水印现实导出（「发给某人 / 留给明早自己」）终验、MIT/CC0/OFL 开源声明复核与 `v1.0.0` 正式封版。 | 1. Win / Linux / Android（及待定 macOS）发布包均在真实目标设备上签验通关；<br/>2. 法律与素材清单 100% 闭环，无未声明 AI/第三方资产；<br/>3. 同步打通 Steam/TapTap 提审包与 GitHub `v1.0.0` Release。 |

---

## 4. 全域模块接口契约（M25 ↔ 上下游模块）

| 交互方向 | 对接模块 | 契约名称 / 文件位置 | 严格数据结构与制片约束 |
| :--- | :--- | :--- | :--- |
| **上游输入** | M01 / M03 / M05 / M07 | `TokenScene` / `LevelSpec` 静态校验契约 | 消费 `node_id`（`LVL_01`–`LVL_18` + `INT_01`–`INT_04`）、`day`（`1..25`）、`quadrant`（`QUAD_*`）、`verb_id`（`VERB_*`）、`L1–L6 × A–G/M` 路由表；任何文案合入前必须通过 Python 字集覆盖与代数无漂移检查。 |
| **上游输入** | M09 / M10 | `user://soul_state.json`（`schema_version: 3`） | 校验 P0/V1.0 共用 `run_mode`（`"p0_showcase"` \| `"v1_full"`），禁止两套不兼容存档格式；检查 `model_inference` 字段持久化数为 0。 |
| **上游输入** | M12 / M14 | 资产迁移与 `export_presets.cfg` 白名单 | M3 阶段迁移根目录 `assets/` 后，必须同步修订 `export_presets.cfg` 的 `include_filter`/`exclude_filter`，确保正式包包含全部 `.glb`、`.ogg`、字体与许可文件，同时剔除 `tests/` 与开发截图。 |
| **下游输出** | 飞书 Base `Cdj8b6gazaFV82sLtbOconK9nsd` | WBS 任务同步载荷 | 向《工程与原型任务》表输出标准化字段：`task_name`、`category`、`priority`（`P0 必做`/`P1 加分`/`P2 暂缓`）、`track`、`deliverable` 与完成判据。 |
| **下游输出** | GitHub & 发布管线 | `Gate` 校验清单与构建产物 | 规范构建命令：`godot --headless --path unruly_words --export-release Linux / "Windows Desktop"` 与 `--export-debug Android`（V1.0 升级为 `--export-release Android` 签名）。 |

---

## 5. 与飞书《工程与原型任务》（`tblHzyMwgC3uun25`）100% 同源的 31 条统一 WBS 表

| WBS 编号 | 任务名称 | 类别 | 优先级 | 模块与轨道标签 | 可验证交付物 |
| :--- | :--- | :--- | :---: | :--- | :--- |
| **`WBS-P0-01`** | 基线清理、提交工作区脏文件、显式补齐桌面 gl_compatibility 并统一渲染口径 | 基建与部署 | `P0 必做` | P0 赛前路演版 / 技术与架构 / M19/M25 | 通过 Gate-P0-00 审批后锁定 p0-base-1226 Tag，显式设置桌面 renderer/rendering_method="gl_compatibility"，补齐 still_life/sfx .get() 与 main.gd:435 has_meta 防护 |
| **`WBS-P0-02`** | 修复主标题副标题对比度缺陷、移除 love_bar_fill 数值条与回执 PNG 水印 | 前端交互 | `P0 必做` | P0 赛前路演版 / 美术与镜头 / M02/M11 | 修复 main.gd:277 文字对比度至 >=4.5:1，移除 desk_world.gd love_bar_fill、still_life.gd 植物-光照评分耦合与 main.gd:1459 水印 |
| **`WBS-P0-03`** | 升级 soul_journal.gd 为 user://soul_state.json(v3) 与 Commit-Before-Publish 5 步硬删 | 后端数据 | `P0 必做` | P0 赛前路演版 / 玩法与系统 / M09/M20 | 废除 JOURNAL_DEFAULTS 静态文案，单向编译 soul.md，删页按 source_entry_id 级联清因果事实并先落盘再广播 3D 回滚（严禁纳入 CUT_L1） |
| **`WBS-P0-04`** | 接入家庭伤害安全硬锁 do_not_prompt_reconcile(origin_family) 与 4 套桌边无感便签 | AI与灵魂引擎 | `P0 必做` | P0 赛前路演版 / 核心与叙事 / M03/M18 | 统一 reconcile_safe + fallback_variant_id 过滤契约与 Stage 0 危机安全网；4 张无标签日常便签接入六关 |
| **`WBS-P0-05`** | 实现 VERB_STRIKE 松手前 45% 反向拖回可逆与双轨无水印现实外带 | 前端交互 | `P0 必做` | P0 赛前路演版 / 玩法与系统 / M06/M10 | 松手前反向拖回 >=45% 实时消退删线，采用显式提交；终幕平权提供发给某人/留给明早自己纯净复制与合上手账硬退出 |
| **`WBS-P0-06`** | 根治退出资源泄漏载体并跑通 Win/Linux/Android 三端纯离线导出与真机烟测 | 基建与部署 | `P0 必做` | P0 赛前路演版 / 验证与发行 / M19/M22/M23 | 修复 SubViewport/缓存/退出清理泄漏，headless 0 Warning/0 Error，重跑 PaperDesk.ttf 子集并输出三端离线包（permissions/internet=false） |
| **`WBS-P0-07`** | 补齐根 LICENSE、AI_DISCLOSURE.md 与 11 条 WAV 音效合规溯源/CC0 OGG 替换 | 调研文档 | `P0 必做` | P0 赛前路演版 / 验证与发行 / M15/M26 | 淘汰 boing.wav/slam_confetti.wav，核验或用 CC0 OGG 替换历史 WAV，将 OFL/MIT/SOURCES/AI_DISCLOSURE 纳入导出白名单 |
| **`WBS-P0-08`** | 开展 3 人静音无剧本走廊盲测、录制 90s 实机高光视频并完成赛场 4 项交付 | 调研文档 | `P0 必做` | P0 赛前路演版 / 验证与发行 / M24/M26 | 验证 >=2/3 盲测者认出上周日的我；产出 90s 高光实机 MP4 + 73.6s 备播视频 + 180s 投屏讲稿与 Q&A 手册 |
| **`WBS-V1-01`** | [M1 W1-2] 拆解 main.gd(1625行) 为 7 层架构与严格 3 Node Autoload(EventBus/SoulLedger/AudioDirector) | 前端交互 | `P0 必做` | V1.0 完整正式版 / 技术与架构 / M19 | 单文件 <=350 行；落地 RoomBridge/LedgerBridge/AudioBridge 三信号桥、AppRoot 子服务与 LifecycleGuard 零泄漏看门狗 |
| **`WBS-V1-02`** | [M1 W1-2] 建立 8 张 res://data/*.json 静态配置管线与 ConfigRegistry(RefCounted) 只读加载器 | 后端数据 | `P0 必做` | V1.0 完整正式版 / 技术与架构 / M20 | 落地 chapters/levels/phrases_algebra/life_packs/conflict_arcs/props_catalog/audio_cues/localization_zh 8 表与外键校验 |
| **`WBS-V1-03`** | [M1 W1-2] 实现三文件物理隔离存档(soul_state v3/meta_codex/settings)、损坏隔离与只读章节沙箱 | 后端数据 | `P0 必做` | V1.0 完整正式版 / 玩法与系统 / M09/M20 | 3 正式槽+1 P0 槽，损坏主文件隔离至 .corrupt.<ts>.json，严禁落盘 nudge_tier/model_inference；实现 ChapterReplayMode |
| **`WBS-V1-04`** | [M1 W1-2] 实现纯 RefCounted 领域层与四象限 3D 灰盒房间原型（解决 M2 依赖倒挂） | AI与灵魂引擎 | `P0 必做` | V1.0 完整正式版 / 核心与叙事 / M02/M03/M05 | TokenAlgebra 词块代数、64 格路由、Day 1-25 单调日历 + QUAD_* 4.10m × 2.08m 四象限灰盒与 8 机位原型先行就位 |
| **`WBS-V1-05`** | [M1 W1-2] 插件化实现 6 大物理动词(VERB_*)与 8 类模块化障碍(OBS_*)（统一 letter.gd 与 WordBoard） | 前端交互 | `P0 必做` | V1.0 完整正式版 / 玩法与系统 / M06/M07 | 6 动词 × 8 障碍插件化、显式两段式提交与 5 项零死锁不变量；收编 P0 独立 letter.gd 进统一 WordBoard |
| **`WBS-V1-06`** | [M1 W1-2] 实现统一跨端 InputRouter 手势仲裁状态机（关闭 emulate_mouse_from_touch，无冲突键盘映射） | 前端交互 | `P0 必做` | V1.0 完整正式版 / 音频与交互 / M17 | +16px 触控热区、280ms 框选、0 速度下限 (>=38% 跨度)、Tab/Space/Enter/Backspace/M/Q/R/J/Esc 无冲突键位 |
| **`WBS-V1-07`** | [M2 W3-4] 在四象限灰盒上生产 22 节点(LVL_01-18 + INT_01-04)全量数据与平等多解分支 | AI与灵魂引擎 | `P0 必做` | V1.0 完整正式版 / 核心与叙事 / M03/M07 | 基于 M1 四象限灰盒跑通 22 节点、每关 >=2-3 条合法路径与跨周物件接力；沉默 Route_Keep 与 Tier D 彻底解耦 |
| **`WBS-V1-08`** | [M2 W3-4] 完成 L1-L6 × A-G/M 稀疏覆写中文语料库与 70 行访谈/40 论坛全绑定 | 调研文档 | `P0 必做` | V1.0 完整正式版 / 核心与叙事 / M04/M05 | V1.0 聚焦 zh-CN（兼容 zh-TW），基线句+关键 6-8 节点稀疏覆写，通过反鸡汤黑名单与 Token 代数校验 |
| **`WBS-V1-09`** | [M2 W3-4] 实装 8 大四象限空间触感仪式（台灯/擦雾/热面/反扣/折纸/微光/回车/蜡封） | 前端交互 | `P1 加分` | V1.0 完整正式版 / 玩法与系统 / M08 | 全部融入四象限灰盒与精模空间，提前松手温柔接住且 6s/8s 静置等价推进，拒绝小游戏拼盘 |
| **`WBS-V1-10`** | [M2 W3-4] 实装红光标 Lv.1-Lv.5 唯一冻结演化表、活页手账 5 阶装帧与 6 种平权终幕变体 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 玩法与系统 / M04/M09/M10 | 红光标严格匹配 canonical_contracts 尺寸/音高表；手账支持 #ID 镜头溯源与 Commit-Before-Publish 硬删 |
| **`WBS-V1-11`** | [M2 W3-4] 实装全链路无障碍中心（1.35x 大字双行折排/色盲双编码/静音字幕/Stage 0 离线危机热线） | 前端交互 | `P0 必做` | V1.0 完整正式版 / 音频与交互 / M16/M18 | 统一 AudioBridge.visual_audio_cue 四参签名与 rain_forecast 准确字幕；Stage 0 危机短路与安全护栏 100% 实测 |
| **`WBS-V1-12`** | [M3 W5-6] 精模替换四象限 3D 空间：迁入 8 个 Poly Haven CC0 模型、4 张 HDRI 与 24 .glb 槽位 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 美术与镜头 / M02/M12 | 锁定 4.10m × 2.08m 书桌基准（P0 桌板 0.07m 对齐 desk_world.gd:121，V1.0 含腿 0.80m 同步改 target_size.y）、22 prop_* -> 24 glb_slot 零断链外键、Blender+gltfpack 轻量化压缩 |
| **`WBS-V1-13`** | [M3 W5-6] 落地五幕 5 相色彩光照脚本(night/lamp/overcast/dusk/morning)与手绘/CC0 2D 纸面 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 美术与镜头 / M11 | 五幕手工微缩胶片风，WCAG>=4.5:1，100% 手绘/程序化/CC0 2D 纸面资产（0% AI 直出图入包） |
| **`WBS-V1-14`** | [M3 W5-6] 实现 CameraRig 8 机位指数阻尼导轨、16:9/21:9 横屏适配与 22s 五拍终幕匹配剪辑 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 美术与镜头 / M13 | 拖拽射线矩阵锁、防眩晕开关与严格只读真实账本的《同一张桌子，三个晚上》22s 五拍匹配剪辑 |
| **`WBS-V1-15`** | [M3 W5-6] 开发 6 个 GL Compatibility 安全着色器与 35ms 局域词块顿帧/Haptics 手感系统 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 美术与镜头 / M14 | 彻底移除 Engine.time_scale=0；完成墨迹删线、拖回淡痕、热雾、磁力红线、蜡封与胶片晕影 Shader |
| **`WBS-V1-16`** | [M3 W5-6] 建设 6 总线动态混音、16 声道池、4 层自适应配乐与 48 条 OGG-Only Foley 库 | 前端交互 | `P1 加分` | V1.0 完整正式版 / 音频与交互 / M15 | Master/BGM/Ambience/SFX/UI/Voice 6 总线 + 16 声道池，全包 OGG-Only，移除 >4s 闹钟催促音，静音视觉 1:1 映射 |
| **`WBS-V1-17`** | [M3 W5-6] 建设完整商业游戏 UI 流（主菜单/多存档槽/只读章节回看/图鉴陈列/设置/合规声明页） | 前端交互 | `P0 必做` | V1.0 完整正式版 / 音频与交互 / M16 | 游玩态 HUD 占比 <=10%，aspect=expand 横屏安全区避让、三层非剧透提示与手账侧滑抽屉 |
| **`WBS-V1-18`** | [Post-V1.0 延期] 可选实验性 BYOK 联网微光插件（不入 P0/V1.0 发布包，不占 8 周主线） | AI与灵魂引擎 | `P2 暂缓` | V1.0 完整正式版 / 技术与架构 / M21 | 仅作 Post-V1.0 独立实验插件：前置 Stage 0 危机短路 + 3.5s 静默降级；V1.0 本体 0% 运行时 LLM 且 permissions/internet=false |
| **`WBS-V1-19`** | [M4 W7] 构建 tools/validate_v8_data.py 静态契约门禁与自动全字集 PaperDesk.ttf 子集 CI | 基建与部署 | `P0 必做` | V1.0 完整正式版 / 验证与发行 / M20/M22/M23 | 校验 8 张 JSON 外键、22 节点 Day 1-25 单调、64 格路由、Token 代数、禁用词与字体 100% 字形覆盖 |
| **`WBS-V1-20`** | [M5 W8] 建设五层自动化 QA 门禁（V8_SMOKE_JSON + 磁盘满故障注入 + 视觉截图回归 + 0 泄漏断言） | 基建与部署 | `P0 必做` | V1.0 完整正式版 / 验证与发行 / M23 | 覆盖 22 节点全多解、鼠/触/键/静音/大字/安全锁/磁盘满与损坏存档隔离压测，严格 0 ObjectDB / 0 Resource 泄漏 |
| **`WBS-V1-21`** | [M4-M5 W7-8] 四端性能优化、Windows 自定义裁剪导出模板（<120MB）与包体/显存/60fps 实机压测 | 基建与部署 | `P1 加分` | V1.0 完整正式版 / 技术与架构 / M22 | 编译裁剪版 Windows 导出模板控制包体 <120MB；Android <65MB/<400MB 内存；AppRoot RenderTierManager 双档达标 |
| **`WBS-V1-22`** | [M4 W7] 组织 16 人跨年龄（18-70 岁）两轮分层真机盲测与 8 项体验指标闭环调优 | 调研文档 | `P1 加分` | V1.0 完整正式版 / 验证与发行 / M24 | 严格零遥测；2 轮 × 8 人分层盲测，按 8 项量化门槛完成首停点、静音可读率、1.35x 大字与非说教体感迭代 |
| **`WBS-V1-23`** | [M5 W8] 制作 90s 商业预告片、Steam/TapTap/itch.io 零联网合规商店物料并完成 v1.0.0 封版 | 调研文档 | `P2 暂缓` | V1.0 完整正式版 / 验证与发行 / M25/M26 | 多平台胶囊图、独立 p0_showcase 试玩槽、四层开源许可与 0% 运行时 AI 合规核验及 SHA256SUMS 发布 |

---

## 6. 仓库实测差距审计（`ISSUES` 依据）与 Top 10 风险熔断矩阵

### 6.1 本次核查发现的 5 项真实差距（`status: ISSUES`）
1. **工作区未提交与基线文档口径脱节**：`00_CHARTER_AND_CONTEXT.md` 基于 `582e3ed`，`07_grand_unified_master_synthesis.md` 仍记录“缺少 `.ttf` 字体、`main.gd:133-135` 硬编码 `C:/Windows/Fonts/msyh.ttc`”；但实测当前工作区已有 8 个未提交改动及未跟踪文件，`unruly_words/assets/fonts/PaperDesk.ttf`（165KB）与 `main.gd:136` 已改为 `preload("res://assets/fonts/PaperDesk.ttf")`，且 `letter.gd`、`rehearse.gd` 已在本地存在但未纳入任何 Git Commit。
2. **渲染后端未显式锁定与导出过滤配置冲突**：`unruly_words/project.godot:38` 仅配置了 `.mobile="gl_compatibility"`，桌面端缺省实际运行 `Vulkan 1.4.312 - Forward+`（`capture-real-verbose.log:53` 实测），须在 `Gate-P0-01` 显式补齐桌面 `renderer/rendering_method="gl_compatibility"`；同时 `unruly_words/export_presets.cfg:11,74,89,108` 将 `assets/models/lamp.glb` 与 `assets/external/ui_selected/*` 列入 `exclude_filter`，后续若恢复或迁入 `.glb` 极易被静音剔除。
3. **P0 核心体验仍留有 3 处原型硬编码残留**：
   - `unruly_words/scripts/level_data.gd:59-66` 仍存在静态 `JOURNAL_DEFAULTS`，`main.gd:825,827,854,855,1606` 仍将其直接写入 `SoulJournal`；
   - `unruly_words/scripts/soul_journal.gd:1-43` 尚未实现 `user://soul_state.json`（`schema_version: 3`）、5 步硬删与 `do_not_prompt_reconcile`；
   - `unruly_words/scripts/desk_world.gd:35,195-202,289-290` 仍保留并动画驱动 `love_bar_fill` 数值进度条。
4. **真机与盲测尚未执行**：`docs/plans/2026-12-26_weipai_master_execution_plan.md:62-64` 明确记录 Windows 导出包与 Android arm64 验签包尚未在对应物理真机运行，3 人无剧本盲测尚未实施；`feishu_48h_checklist.jsonl:1-4` 4 项交付均显示 `["未开始"]`。
5. **`main.gd` 巨石耦合与字体子集容量风险**：`main.gd`（1625 行）耦合全部输入、状态机、UI 与回执导出；`PaperDesk.ttf` 仅 165KB 子集，V1.0 扩充 18 关与 6 生活包时若忘记重跑 `tools/subset_wordshop_font.py` 将出现中文方框。

### 6.2 Top 10 项目风险矩阵与熔断回退策略

| 编号 | 风险事件 | 轨道 | 概率 / 影响 | 早期预警信号 | 预防措施 | 一键熔断 / 回退策略 |
| :---: | :--- | :---: | :---: | :--- | :--- | :--- |
| **R01** | 工作区未提交改动覆盖或双人同时改 `main.gd` 冲突 | P0 | 高 / 致命 | `git status` 大量脏文件；双人修改同一脚本 | 立即在 `Gate-P0-01` 提交基线；严格执行 `LOCK_ZONE_A/B` 单文件写锁 | `git stash` 隔离冲突并保留 Owner A 的已过冒烟版本，Owner B 通过独立数据表重放改动 |
| **R02** | `PaperDesk.ttf` 字符子集漏字导致新增关卡/便签出现方框 | 全 | 高 / 高 | 界面或 3D 字块出现 `□` 缺字 | 任何修改中文文本的提交必须同步运行 `tools/subset_wordshop_font.py` 并进 CI 检查 | 临时替换回受支持的已有常用字，或应急从全量 `LXGWWenKai` 重新生成子集并 `--import` |
| **R03** | Windows / Android arm64 真机首跑闪退、花屏或触控偏移 | P0 | 中 / 致命 | 导出包仅在 Linux/模拟器跑过，真机未验 | 12-27 06:00 前完成出包并预留 3 小时真机热修窗口；坚守 `GL Compatibility` 底座 | 触发 `CUT_L2`：Android 若 08:30 仍阻塞，现场用 Windows/Linux 桌面实机 + 模拟器演示包兜底并如实说明 |
| **R04** | 12-27 12:00 前新加手账 JSON / 多便签功能引入回归崩盘 | P0 | 中 / 致命 | `--smoke-test` 或 `--rehearse` 出现 FAIL | 设 `CUT_L1`（00:00）与 `CUT_L3`（10:30）硬截止线 | 10:30 未全绿即强制 `git checkout` 回退至最近全绿 Tag，11:00 后封冻代码仅用保底包 + 备用 MP4 |
| **R05** | 现场投屏无声、HDMI 掉帧或评委首次操作找不到位置 | P0 | 中 / 高 | 盲测中受试者前 15 秒找不到划线起止点 | 06:00–09:00 做 3 人无声盲测校准虚线对比度；开场前把 `三笔短笺.mp4` 暂停在首帧 | 无声继续纯画面推进；卡顿时秒切 73.6s 引擎实录 MP4；信号丢失切本地电脑屏或安卓设备 |
| **R06** | 退出时 `ObjectDB` / `Resource` 泄漏在长时间游玩后累积崩溃 | 全 | 高 / 中 | headless 退出输出 `ObjectDB instances were leaked` | `Gate-P0-03` 专项清理动态材质、Tween 与 Viewport 释放并加入 `--quit-after` 门禁 | 严格守住 `Gate-P0-03` 退出 0 泄漏红线（重点修复 `SubViewport` 与退出清理）；若某次改动引入新泄漏，触发 `CUT_L3` 回退至最近 0 泄漏全绿 Tag |
| **R07** | `export_presets.cfg` 的 `exclude_filter` 误删新迁入的 `.glb` / UI 资源 | V1.0 | 中 / 高 | 编辑器运行正常但导出包模型/按钮缺失 | M3 资产迁入时同步审计 `export_presets.cfg:11` 并强制用导出包跑 `--rehearse` | 立即移除对应 `exclude_filter` 条目并补全 `OFL.txt`/`SOURCES.md` 随包声明 |
| **R08** | V1.0 18 关 × 6 生活包内容膨胀导致语料失真或出现咨询室说教腔 | V1.0 | 中 / 高 | 台词出现情绪标签、强行和解或黑名单词汇 | M05 Python 代数校验器 + 黑名单词表接入每次 PR 检查，严格绑定 70 访谈与 40 论坛语料 | 对不通过校验的章节直接阻断合入，回退至已核验的 `L2 × M(D,F)` 标准模板重填 |
| **R09** | `StateLedger` 删除竞态或无意记录游玩时长/撤回次数触犯伦理红线 | 全 | 低 / 致命 | 磁盘 JSON 出现 `hesitation`、`score` 或删页后残余 `.tmp`/旧道具 | 坚持单向编译、`state_epoch` 丢弃迟到回包与 5 步物理硬删事务；禁止落盘 `model_inference` | 触发持久化白名单静态断言失败即拒批构建，执行全量 `user://` 清理脚本 |
| **R10** | 根目录 `assets/` 高面数模型与后处理在移动端降帧或包体超限 | V1.0 | 中 / 中 | Android 帧率低于 30fps 或 `.apk` 超出分发上限 | 执行 `tools/blender_normalize_glb.py` 与 `optimize_glb.sh`；移动端禁用高开销 SSAO 与折射 | 按设备档位自动降级 `msaa_3d` 与粒子密度，保持 GL Compatibility 像素安全核心体验 |
---

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **新增强制前置门禁 `Gate-P0-00`**：必须满足 **Codex + Gemini 独立双审全部 `PASS` + 用户最终审批通过**，方可启动代码实施与发布打包；实际 P0 冲刺以审批通过时刻为 `T0`，确保 14 净工时内零重写闭环：必含 `main.gd:277` 对比度修复、`main.gd:435` `has_meta("act")`、`still_life.gd:148`/`sfx.gd:31` 安全字典读取、显式桌面 `gl_compatibility`、`main.gd:1459` 去回执水印、最小 `soul_state.json` v3 + Commit-Before-Publish 5 步硬删（**严禁纳入 `CUT_L1` 裁剪**）、`do_not_prompt_reconcile` 开关与 4 便签包、`LICENSE`/`AI_DISCLOSURE`/11 条 WAV 溯源或 CC0 OGG 替换、双端真机冒烟与 3 人静音盲测。
2. **V1.0 修正为现实 8 周排期并修复 M1/M2/M3 依赖倒挂（关闭 Gemini B-08 & Codex MAJOR-04/05）**：
   - **M1（Week 1–2）**：核心架构拆解（`main.gd` 7 层重构 + 3 Autoload + `StateLedger` v3 + 8 表 JSON）+ **四象限 3D 灰盒房间与 8 机位原型**（先搭空间载体，彻底消除 M2 依赖倒挂）。
   - **M2（Week 3–4）**：在灰盒四象限上实现全部 22 节点（`LVL_01..18` + `INT_01..04`）、6 动词、8 障碍、8 触感仪式与稀疏覆写 `L1–L6 × A–G/M`（`zh-CN` 首发）。
   - **M3（Week 5–6）**：3D 精模替换（8 Poly Haven 模型 + 4 HDRI + 24 `.glb` 槽位，`4.10m × 2.08m` 书桌（P0 桌板 `0.07m` / V1.0 含腿 `0.80m`））、5 相色彩脚本、6 着色器、6 总线 16 池自适应音频与 48 条 OGG Foley。
   - **M4（Week 7）**：22s 五拍终幕匹配剪辑 + 6 平权结局 + **16 人 2 轮跨年龄分层盲测与闭环调优（与 M24 100% 统一）** + Windows 自定义裁剪模板（稳控 `<120MB`）。
   - **M5（Week 8）**：五层 QA 全量回归、商店物料与合规终审、`v1.0.0` 正式封版（BYOK 联网插件延期至 Post-V1.0，不占 V1.0 关键路径）。
3. **唯一统一 WBS 编码与 102→31 归并映射（关闭 Codex MAJOR-05）**：废除上文旧 8 行示例编号，全仓与飞书《工程与原型任务》（`tblHzyMwgC3uun25`）100% 共享 **31 条唯一稳定 WBS ID**（`WBS-P0-01..08` 共 8 条、`WBS-V1-01..23` 共 23 条；其中 `WBS-V1-18` 标为 `Post-V1.0 / P2 暂缓`），102 条子代理原子任务按模块归属 100% 覆盖映射至这 31 条 WBS（102 条子代理原任务逐条 1-to-1 映射与 `DEFERRED_POST_V1` / `SUPERSEDED` 处置明细详见 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json) `canonical_wbs_102_to_31_mapping` 及 [01_MASTER_GAME_DESIGN_DOCUMENT_v8.md](../01_MASTER_GAME_DESIGN_DOCUMENT_v8.md) 第六节）。
