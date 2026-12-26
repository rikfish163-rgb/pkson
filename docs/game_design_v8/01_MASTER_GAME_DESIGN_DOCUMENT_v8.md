# 《字不听话》（Unruly Words）v8.0.6 完整商业级游戏设计总纲（Master GDD · 双模型独立审计 PASS 终稿）

> **版本**：`v8.0.6（Codex 6.2-sol + Gemini Neon 独立双审均已 PASS · 等待用户终审批准开工）`（26 专家子代理蜂群联合起草 · 历经 3 轮 Codex + Gemini 独立对抗审计，全部 BLOCKER / MAJOR / MINOR 100% 实证闭环）  
> **基准仓库**：`/home/dianrobot/pkson`（Git 基线 `582e3ed`，主工程 `unruly_words/` · Godot `4.8.stable`）  
> **机器可校验唯一真相源**：[02_CANONICAL_CONTRACTS_v8.json](02_CANONICAL_CONTRACTS_v8.json) + [validate_v8_design.py](validate_v8_design.py)（10 项全仓自动化契约与几何/代数/Schema 校验全绿）  
> **飞书同步主库**：[灵感与设计思路 Base (`Cdj8b6gazaFV82sLtbOconK9nsd`)](https://hustdian.feishu.cn/base/Cdj8b6gazaFV82sLtbOconK9nsd)（含总纲文档、26 模块全集飞书内嵌规格库目录、26 模块总表、22 节点矩阵与 31 条统一 WBS 任务，零 404 死链）

---

## 一、全局 8 项跨模块统一架构裁决（已全部回写闭合至 26 份子规格书）

所有 26 份子规格书（总计 **458,522 字符**）与 [02_CANONICAL_CONTRACTS_v8.json](02_CANONICAL_CONTRACTS_v8.json) 严格遵守以下 **8 项全仓唯一裁决**：

| 编号 | 裁决域 | 最终唯一口径（已回写 26 模块并通过脚本校验） | 废除的旧口径 |
| :---: | :--- | :--- | :--- |
| **R-01** | **视口与朝向** | **`1280×720` 横屏 3D 书桌主视角**（`orientation=0`，`stretch/mode="canvas_items"`，`stretch/aspect="expand"`），自适应 16:9 / 21:9 / 移动端横屏安全区；`emulate_mouse_from_touch` 在 P0 保持 `true`，V1.0 落地统一 `InputRouter` 后切为 `false` | 废除 `720×1280` / `9:16` 竖屏双布局分裂与 `aspect="keep"` |
| **R-02** | **渲染管线** | 承认现状实证：`unruly_words/project.godot:38` 仅设了 `.mobile="gl_compatibility"`，桌面缺省实际运行 **`Vulkan Forward+`**（`capture-real-verbose.log:53` 实测）；**裁决**：`Gate-P0-01` 显式补齐桌面默认 `renderer/rendering_method="gl_compatibility"` 统一全端着色器数学，提供可选桌面 High 档（Forward+）由 `AppRoot` 子服务 `RenderTierManager` 调度 | 修正首轮对桌面默认渲染器的误判，并废除把 `RenderTierManager` 设为独立 Autoload 的冲突 |
| **R-03** | **时间轴、节点与开场** | **22 个可玩节点唯一主键：`LVL_01`–`LVL_18`（18 主线关）+ `INT_01`–`INT_04`（4 空间幕间）**，严格单调 **Day 1 → Day 25**（`v61_node` `N0..N5` 作为兼容锚点）；统一开场 `LVL_01` 为 **Day 1 23:47「第六版，又退回来了。先｜改完第七版，再｜吃饭。」**（与 P0 三笔短笺 100% 同源）；终幕手账标题统一为 **《二十五天，留下来的三样东西》**（P0 六关切片称《这几晚，留下来的三样东西》）；V1.0 首发 `zh-CN`（兼容 `zh-TW`），`en-US`/`ja-JP` 明确划归 Post-V1.0 | 废除未被引用的 `C01–C18`、错位的旧 `S01–S18`、Day 18 残留标题与两套开场首句冲突 |
| **R-04** | **光标五阶与去数值化** | **无名红光标五阶演化（Lv.1 → Lv.5）**：唯一冻结几何/声学表置于 `02_CANONICAL_CONTRACTS_v8.json`（`Lv.1` 划删 → `Lv.2` 越障 → `Lv.3` 撑缝 → `Lv.4` 框选与围捕 → `Lv.5` 蓄意落笔成「我」）；彻底废除 `love_bar_fill` / `love_meter` 数值条，彻底解耦 `potted_plant` 与 `daylight`（仅绑定 `calendar_day` 与照料事实） | 废除三套冲突的 Lv.1–5 参数表、`Lv.1–4` 残留、`love_meter` 与天气评分隐喻 |
| **R-05** | **物理几何与 24 `.glb` 槽位** | 书桌脚印严格对齐 `desk_world.gd:121` 实测 **`4.10m × 2.08m`**（P0 桌板厚 `0.07m` 零拉伸，V1.0 含腿高 `0.80m` 同步改 `target_size.y`；半宽 `2.05m`/半深 `1.04m`，经旋转包围盒实算完整包覆 `2.12m × 1.24m` 棋盘、`enter_key`、`-24°` `printer`、`stamp`、全部 6 `SOUVENIR_SLOTS` 及 `still_life.gd` 静物，零悬空）；房间扩展为 4 象限（`QUAD_DESK / WINDOW / KITCHEN_CORNER / SHELF`）；明确区分 **24 个 `.glb` 模型槽位（M12）** 与 **22 件叙事纪念物 `prop_*`（M09）**，经 `props_catalog.json` 多对一外键完整映射（`prop_garlic_jar → mug_warm`、`prop_soup_bowl → noodle_bowl`（22 件 M09 纪念物 100% 映射至 M12 24 槽位） 等，0 断链） | 废除 M11 会撞穿棋盘的 `1.80m × 0.90m` 书桌尺寸与 R-05 虚假的 `2+22=24` 算术 |
| **R-06** | **三文件持久化、3 Autoload 与提交后发布硬删** | **严格 3 个用户文件**：`user://soul_state.json`（`schema_version: 3`，唯一顶层 `active_slot_id + slots{}`，`additionalProperties: false`，含 `slot_1..3` 与 `p0_showcase` 隔离槽，单向编译 `user://soul.md`）、`user://meta_codex.json`（跨周目纪念物陈列，零单局原话）、`user://settings.json`（无障碍/音画配置）。**严格 3 个 `Node` Autoload**：`EventBus`、`SoulLedger`（薄 `Node` 壳持有 4 个纯 `RefCounted` 领域对象 `StateLedgerDomain / MetaCodexDomain / SettingsDomain / ConfigRegistry`）、`AudioDirector`。**Commit-Before-Publish 5 步物理硬删**：所有玩家引发的 `confirmed_facts / counterpart_knows / coping_trace / observed_kindness / temporary_spaces / closed_boundaries` 均带 `source_entry_id`；删页时先在纯副本级联清除归属该 `source_entry_id` 的全部因果事实、回滚 `room_props`、原子移除含该 ID 的 `receipt_artifacts`（零 ID 残痕）并自增 `state_epoch`；**同步级联重置 `n0_snapshot`（若 `source_entry_id == entry_id`），以 **`rename_absolute(.tmp, soul_state.json)` 为唯一原子持久提交点**——提交前失败则原样中止，提交返回 `OK` 瞬间立即发布内存与 3D 回滚，随后对本事务 `.tmp/.bak`、受影响 PNG 与 `soul.md` 做幂等派生对账（内存与已落盘 JSON 永不分裂）**；写盘失败保持原态报错；损坏主文件隔离至 `soul_state.corrupt.<ts>.json` 绝不静默清空。章节回顾走只读沙箱 `ChapterReplayMode`；关内退回仅存节点入口检查点。 | 废除 5 套互不兼容的 Schema v3、多余的 `a11y_settings.json` 与 `demo_soul_state.json`、4/5 Autoload 冲突、`nudge_tier` 落盘与先改内存后写盘风险 |
| **R-07** | **视觉、6 总线音频与冻结交互参数** | **5 相唯一光相键**：`night / lamp / overcast / dusk / morning`（并在 `still_life.gd:148` / `sfx.gd:31` 补安全 `.get()` 防崩）；UI/纸面文字满足 WCAG ≥ 4.5:1。**6 条 AudioBus**（`Master/BGM/Ambience/SFX/UI/Voice`）+ **16 声道池** + **正式包 OGG-Only**（淘汰 `boing.wav`/`slam_confetti.wav` 并移除 `>4s` 闹钟滴答催促音）。**唯一静音字幕信号**：`AudioBridge.visual_audio_cue(cue_id, caption_text, quad_id, world_pos)`，`rain_forecast.ogg` 准确字幕 `更晚可能會有更大的雨勢`。**冻结物理与输入参数**：局域词块顿帧 `35ms`（禁 `Engine.time_scale=0`）、反向拖回消退 `45%`、废除划删速度下限（改覆盖跨度 `>=38%`）、触控热区 `+16px`、触控长按框选 `280ms`；**显式两段式提交**（划改只改实时草稿，须显式确认/落笔/反扣才推进）；无冲突键盘无障碍键位（`Tab/Space/Enter/Backspace/M/Q/R/J/Esc`，废除冲突 `E` 键）。**唯一 6 动词 × 8 障碍枚举**：`VERB_STRIKE/REORDER/WEDGE/MARQUEE/CORRAL/IMPRINT` × `OBS_REGEN/BOLT/ELASTIC_SEAM/MAGNET_CLING/SHY_FLEE/OVERWRITE/PARTICLE_BARRIER/ORIGAMI_FLIP`。 | 废除 4 套光相键名、4 总线/12 池冲突、3 套手势/顿帧参数、非法动词名、8 错 7 的 M20 障碍表、`E` 键双绑与错误雨声字幕 |
| **R-08** | **纯离线发布、伦理安全与合规统一** | **P0 与 V1.0 均坚持 100% 纯离线确定性运行（0% 运行时 LLM，`permissions/internet=false`）**，BYOK 联网微光架构明确延期至 **Post-V1.0 实验插件**；**2D 打包资产 100% 手绘/程序化/CC0**（AI 生图仅限内部概念草图参考，与 M26 商店披露完全一致）。**Stage 0 `CrisisSafetyGate`** 为最高优本地同步短路，命中极端危机词严禁落盘与外传，静默弹出 M18 离线热线卡。**统一 `do_not_prompt_reconcile` 过滤契约**：`topic="origin_family"` + 内容表 `reconcile_safe: bool` + `fallback_variant_id`。**无害沉默（`Route_Keep`）与伤害（`Tier D`）彻底解耦**：Tier A–D 仅驻内存用于即时回应，绝不落盘；`LVL_17` 诱饵轻柔滑回不惩罚，允「我在」平权入幕；双轨无水印外带 + 「合上手账」硬退出。 | 彻底解决 M21/M11 与 M26 的 AI/权限合规对撞、修复危机闸门绕过漏洞、统一家庭过滤键名与沉默误判问题 |

---

## 二、三轮 Codex + Gemini 双模型独立审计闭环总账（最终双绿 `VERDICT: PASS`）

本方案历经三轮严格独立双审（R1：`Codex 6.1-sol` 6 BLOCKER + 7 MAJOR & `Gemini Neon` 8 BLOCKER + 5 MAJOR + 5 MINOR；R2：`Codex 6.1-sol` 3 BLOCKER + 5 MAJOR `F1–F8` & `Gemini` 3 BLOCKER + 3 MAJOR；R3/终签：`Codex 6.2-sol ultrafast` 与独立 `Gemini Neon` 均在 `v8.0.6` 签发 **`VERDICT: PASS` · 0 BLOCKER / 0 MAJOR**，存档见 [audit_r3_codex_pass.md](audit_r3_codex_pass.md) 与 [audit_r3_gemini_pass.md](audit_r3_gemini_pass.md)）。以下为全部高危缺陷闭环总账：

| 审计编号 | 来源 | 问题核心 | 闭环修复与验证证据 |
| :--- | :--- | :--- | :--- |
| `B-01` / `MAJOR-07` | Gemini + Codex | 桌面端渲染后端误判 & 9 项基线缺陷诊断含不精确因果 | 重写第五节为**三档实证台账**（静态源码 / 历史运行日志 / 待实测），承认桌面当前跑 `Forward+`、纠正 `Engine.time_scale` 与 `create_tween()` 机理并新增 `still_life.gd:148`/`main.gd:435` 真实隐患 |
| `B-02` | Gemini | M21 可选联网通道绕过 M18 离线危机安全网 | R-08 锁定 P0 & V1.0 100% 纯离线零联网，并在 M18/M21 首层强制插入同步本地 **Stage 0 `CrisisSafetyGate`** |
| `B-03` | Gemini | `do_not_prompt_reconcile` 过滤键名断裂（`safety_tags` vs `reconcile_safe`；`origin_family` 缺失） | 全仓 M04/M05/M18/M20/M21 统一为 `topic="origin_family"` + `reconcile_safe: bool` + `fallback_variant_id` |
| `B-04` / `MAJOR-06` | Gemini + Codex | M21 联网 LLM / M11 AI 2D 贴图 vs M26 0% AI 零联网承诺对撞 | R-08 统一拍板：P0 & V1.0 **0% 运行时 LLM + `permissions/internet=false` + 0% AI 贴图入包**；BYOK 移至 Post-V1.0 实验插件 |
| `B-05` / `BLOCKER-02` / `MAJOR-02` | Gemini + Codex | 5 套不兼容 Schema v3、多余配置文件、Autoload 冲突与 RefCounted 误作 Autoload | 冻结 [02_CANONICAL_CONTRACTS_v8.json](02_CANONICAL_CONTRACTS_v8.json) 唯一 Schema v3、仅 3 用户文件、仅 3 个 `Node` Autoload（薄 `SoulLedger` 壳持有 4 个 `RefCounted` 域），已过 [validate_v8_design.py](validate_v8_design.py) Check 4 |
| `BLOCKER-03` & `BLOCKER-04` | Codex | 删页未级联清 `confirmed_facts` 致后续台词穿帮；先改内存后写盘；损坏存档静默清空 | 为所有玩家事实强制绑定 `source_entry_id`，落盘 **Commit-Before-Publish** 级联删除与损坏存档隔离，[validate_v8_design.py](validate_v8_design.py) Check 4 实跑删 `e_lvl04` 后 `n3_meal_received` 与回执残痕全清零 |
| `BLOCKER-05` | Codex | 无害沉默归入退缩并可触发 Tier D，`nudge_tier` 被持久化 | M07 彻底拆离 `Route_Keep`（平和留白）与 `Tier D`；M08/M09/M20/M21 全仓删尽持久化的 `nudge_tier` |
| `B-06` / `BLOCKER-01` / `MAJOR-01` / `MAJOR-03` | Gemini + Codex | 22 节点编号/日历/开场首句错位；M05 三场景代数不可达；M20 8 障碍错 7；光相与 `garlic_jar` 断链 | 全仓锁定 `LVL_01..18 + INT_01..04`（Day 1–25）、统一 `LVL_01` 开场与 Day 25 标题、统一 6 动词/8 障碍/`overcast`/22→24 槽位外键、修复 M05 三例代数并通过 `validate_v8_design.py` Check 1–3 |
| `B-07` | Gemini | M11 书桌 `1.80×0.90m` 小于现有 `2.12×1.24m` 棋盘 | M11/M12/M25/Contracts 统一对齐 `desk_world.gd:121` 实测 **`4.10m × 2.08m`**（P0 桌板 `0.07m` / V1.0 整桌 `0.80m`），`validate_v8_design.py` Check 2 几何断言通过 |
| `B-08` / `MAJOR-04` / `MAJOR-05` | Gemini + Codex | P0 14h 爆仓与降级线撤隐私；V1.0 M2/M3 依赖倒挂；WBS 编号/条数（31 vs 32）与盲测人数分裂 | 新增 `Gate-P0-00` 审批门禁；P0 收紧为 14h 零重写并禁裁隐私底线；V1.0 调至 8 周且 M1 先建四象限灰盒；统一 31 条 WBS ID、102→31 映射与 16 人 2 轮盲测 |
| `BLOCKER-06` / `M-03` / `N-01..05` | Codex + Gemini | 飞书缺 26 份完整正文且 GitHub 链接 404；临时文件残留；跨模块号/行号/音频/键位错乱 | 在飞书 Base 内建文件夹并发布 **全部 26 份完整规格书内嵌云文档**（彻底取代 404 GitHub 链接）、清理 7 份临时 manifest、补全 manifest `record_ids` 与 SHA-256、全文核验云文档、统一键位与静音字幕并清理错乱模块号 |

---

## 三、六大支柱 × 26 专家模块全景索引（本地与飞书 Base 26 文档 100% 同步）

- **支柱一 · 核心与叙事**：[M01 创意支柱](modules/01_creative_vision_pillars.md) · [M02 四象限空间叙事](modules/02_worldbuilding_spatial_narrative.md) · [M03 五幕主线剧作](modules/03_main_story_multi_act_arcs.md) · [M04 角色与红光标弧光](modules/04_characters_npcs_relationship_web.md) · [M05 词块代数与写作圣经](modules/05_dialogue_token_algebra_writing.md)
- **支柱二 · 玩法与系统**：[M06 核心循环与六大动词](modules/06_core_loop_physics_verbs.md) · [M07 22 节点关卡与多解](modules/07_level_progression_difficulty_curve.md) · [M08 八大空间触感仪式](modules/08_tactile_rituals_submechanics.md) · [M09 灵魂手账与零残留账本](modules/09_soul_memory_ledger_progression.md) · [M10 多周目与平权多结局](modules/10_replayability_branching_endings.md)
- **支柱三 · 美术与镜头**：[M11 美术圣经与色彩脚本](modules/11_art_direction_color_script.md) · [M12 3D 房间与 24 `.glb` 管线](modules/12_3d_environment_props_pipeline.md) · [M13 八机位镜头与 22s 分镜](modules/13_camera_cinematography_direction.md) · [M14 着色器特效与手感 Juice](modules/14_vfx_shaders_game_feel.md)
- **支柱四 · 音频与交互**：[M15 六总线动态音频与 Foley](modules/15_audio_music_soundscape.md) · [M16 UI/UX 与空间内联界面](modules/16_ui_ux_hud_information_arch.md) · [M17 跨端手势人体工学](modules/17_controls_input_ergonomics.md) · [M18 无障碍与伦理安全护栏](modules/18_accessibility_ethics_safety.md)
- **支柱五 · 技术与架构**：[M19 Godot 4.8 三 Autoload 架构](modules/19_godot_client_architecture.md) · [M20 八表配置与 v3 持久化引擎](modules/20_data_schema_save_serialization.md) · [M21 离线底座与 Post-V1.0 实验 AI](modules/21_ai_hybrid_offline_architecture.md) · [M22 四端性能预算与构建管线](modules/22_cross_platform_perf_build.md)
- **支柱六 · 验证与发行**：[M23 五层自动化 QA 门禁](modules/23_qa_automated_testing_telemetry.md) · [M24 跨年龄盲测与体验调优](modules/24_playtest_ux_research_metrics.md) · [M25 双轨制片排期与风控](modules/25_production_roadmap_milestones.md) · [M26 路演包装与开源合规](modules/26_pitch_demo_packaging_compliance.md)

---

## 四、统一 22 节点全主线关卡与空间幕间总表（唯一主键 `LVL_01..18` + `INT_01..04`，Day 1 → Day 25）

| 节点 ID | v6.1 锚点 | 日历 / 光相 | 象限 | 合法动词与障碍 | 核心体验与显式提交合法多解摘要 | 切片归属 |
| :---: | :---: | :--- | :--- | :--- | :--- | :--- |
| **`LVL_01`** | `N0` | Day 1 23:47 · `night` | `QUAD_DESK` | `VERB_STRIKE`（无障碍） | 共同起点「第六版，又退回来了。先｜改完第七版，再｜吃饭。」× 凉面；划删 / 折中 / 先热面 / 保留原句 / 反扣熄屏全合法 | ★P0-短笺① |
| **`INT_01`** | `N1, N2` | Day 2 21:05 · `lamp` | `QUAD_WINDOW`, `QUAD_KITCHEN_CORNER` | 空间自由互动 | 听雨窗天气、看冰箱贴与桌边 2–3 张普通便签，零问卷无感锁定 `L1–L6` 与 `n2_option` | V1.0 主线 |
| **`LVL_02`** | `ACT1` | Day 2 22:15 · `lamp` | `QUAD_DESK` | `VERB_STRIKE` + `OBS_REGEN` | 斩断再生词根「总觉得」；全斩 / 留局部事实 / 逆向整划均成立 | ◆P0-六关① |
| **`LVL_03`** | `ACT1` | Day 3 21:30 · `lamp` | `QUAD_DESK` | `VERB_REORDER`, `VERB_STRIKE` + `OBS_BOLT` | 拖「我」跨过铁钉「不」重构「不，我值得被爱」；允许局部退让与坦然停顿 | ◆P0-六关② |
| **`LVL_04`** | `N3` | Day 4 20:20 · `night` | `QUAD_DESK`, `QUAD_KITCHEN_CORNER` | `VERB_STRIKE`, `VERB_REORDER` + `OBS_OVERWRITE` | 回应小林「要不要带份饭」；行为分流 1（真发接受才写入带 `source_entry_id` 的 `n3_meal_received`） | V1.0 主线 |
| **`LVL_05`** | `ACT1` | Day 5 21:30 · `lamp` | `QUAD_DESK` | `VERB_STRIKE`, `VERB_WEDGE` + `OBS_PARTICLE_BARRIER` | 破除「但是/只是」虚词屏障；桌角是否摆保温袋严格核验 `n3_meal_received` | V1.0 主线 |
| **`LVL_06`** | `ACT1` | Day 6 23:47 · `lamp` | `QUAD_DESK`, `QUAD_KITCHEN_CORNER` | `VERB_REORDER`, `VERB_IMPRINT`, `VERB_STRIKE` + `OBS_ORIGAMI_FLIP` | 折纸双面字「懒惰/省电」+ 冲突线 Act I 首道边界（`F` 线显式免打扰折叠）+ 冷冻馄饨便签 | V1.0 主线 |
| **`INT_02`** | `ECHO` | Day 8 23:47 · `night` | `QUAD_KITCHEN_CORNER` | `VERB_IMPRINT`（下拉展纸） | 一周后拉开冰箱折叠便签，原向重现 Day 1 笔迹并落款「上周日的我」（未划删则沿筷套边切入） | ★P0-短笺② |
| **`LVL_07`** | `ACT2` | Day 10 20:15 · `overcast` | `QUAD_DESK` | `VERB_WEDGE` + `OBS_ELASTIC_SEAM` | 撑开紧咬的「没｜事」楔入「。」露出「其实我在等你」；或留体谅拼入「半碗汤」 | ◆P0-六关③ |
| **`LVL_08`** | `N4_PRE` | Day 11 20:15 · `dusk` | `QUAD_DESK` | `VERB_MARQUEE`, `VERB_STRIKE` + `OBS_MAGNET_CLING` | 框选剥离「不用麻烦了」+ 小林改天邀约；核验 `n3_meal_received` 锁定 64 格路由（`FULL_KEEP` 逐字不变） | ◆P0-六关④ |
| **`LVL_09`** | `ACT2` | Day 12 19:50 · `dusk` | `QUAD_DESK`, `QUAD_SHELF` | `VERB_MARQUEE`, `VERB_WEDGE` + `OBS_MAGNET_CLING`, `OBS_PARTICLE_BARRIER` | 拆解「顺手/客气」认出具体善意；`do_not_prompt_reconcile` 硬锁全切同辈/邻里 | V1.0 主线 |
| **`LVL_10`** | `ACT2_ALT` | Day 14 15:20 · `overcast` | `QUAD_WINDOW`, `QUAD_DESK` | `VERB_REORDER`, `VERB_STRIKE` + `OBS_BOLT`, `OBS_OVERWRITE` | 跨越固执与温柔承接；支持 Tier C 东亚嘴笨递梯与沉默收下善意 | V1.0 主线 |
| **`LVL_11`** | `ACT2` | Day 15 20:40 · `lamp` | `QUAD_KITCHEN_CORNER`, `QUAD_DESK` | `VERB_MARQUEE`, `VERB_STRIKE` + `OBS_ORIGAMI_FLIP`, `OBS_REGEN` | 洗净带水痕汤碗：「~~我吃过了~~，你别等我」保留体谅并接住「半碗汤」（或选「土豆丝」/「先放着」） | V1.0 主线 |
| **`INT_03`** | `SHELF` | Day 17 18:30 · `dusk` | `QUAD_SHELF` | 空间自由互动 | 整理陈列架已解锁纪念物，触发短事实回声并凝结 Act III 真心话细节词卡 | V1.0 主线 |
| **`LVL_12`** | `ACT3` | Day 18 21:10 · `dusk` | `QUAD_KITCHEN_CORNER`, `QUAD_DESK` | `VERB_CORRAL`, `VERB_REORDER` + `OBS_SHY_FLEE` | 汤碗旁多出第二只空碗；围捕逃逸词「想你」或拼入具象小事（含蓄与赤诚平权） | V1.0 主线 |
| **`LVL_13`** | `ACT3` | Day 19 20:30 · `lamp` | `QUAD_DESK` | `VERB_CORRAL`, `VERB_STRIKE` + `OBS_SHY_FLEE`, `OBS_REGEN` | 划断「算了/好肉麻」，围捕逃逸「爱」字嵌入句子或保留具体细节 | ◆P0-六关⑤ |
| **`LVL_14`** | `ACT3` | Day 21 21:15 · `lamp` | `QUAD_DESK` | `VERB_MARQUEE`, `VERB_WEDGE`, `VERB_CORRAL` + `OBS_MAGNET_CLING`, `OBS_ELASTIC_SEAM` | 划掉过度包办，留出平等低负担邀约；Tier D 1cm 修复台阶仅限明确伤害文本触发 | V1.0 主线 |
| **`LVL_15`** | `ACT3` | Day 23 19:00 · `dusk` | `QUAD_DESK` | `VERB_REORDER`, `VERB_IMPRINT` + `OBS_BOLT`, `OBS_ORIGAMI_FLIP`, `OBS_PARTICLE_BARRIER` | 折纸抉择「多做了一点 / 试了三次」，自主决定暴露多少用心 | V1.0 主线 |
| **`LVL_16`** | `ACT3` | Day 24 22:00 · `lamp` | `QUAD_DESK` | `VERB_STRIKE`, `VERB_IMPRINT` + `OBS_OVERWRITE`, `OBS_SHY_FLEE` | 去饰留真、三幕实物投影汇聚与终幕落笔前的情绪蓄能 | V1.0 主线 |
| **`INT_04`** | `DAWN` | Day 24 23:30 · `dusk` | 全四象限 | 空间自由互动 | 四象限巡礼本局所有亲手留下的实物与便签，支持进终幕前最后一次确认或 5 步硬删 | V1.0 主线 |
| **`LVL_17`** | `ACT3_CLIMAX` | Day 25 07:20 · `morning` | `QUAD_DESK` | `VERB_IMPRINT`（Lv.5 落笔） | 无名红光标按住 0.8s 落笔成「我」（诱饵轻柔滑回不惩罚，亦允「我在」平权入幕），砸实体回车或反扣 | ★P0-短笺③ ◆P0-六关⑥ |
| **`LVL_18`** | `N5_FINALE, N5_LINGER` | Day 25 07:35 · `morning` | 全四象限 | `VERB_IMPRINT` + 空间自由互动 | 22s 五拍真实账本匹配剪辑 → 温暖房间自由驻足回望《二十五天，留下来的三样东西》→ 双轨无水印外带 + 0.8s 蜡印 + 「合上手账」硬退出 | ★P0-短笺③ |

---

## 五、仓库基线三档实证台账（严格区分静态源码 / 历史日志 / 待实测）

### (A) 静态源码已确认（实施阶段确定性修复项）
1. **标题页低对比风险**（`unruly_words/scripts/main.gd:263,277`）：副标题使用深色 `COL_INK (#241A25)` 叠于深色半透明遮罩 `#0B1324` 之上（注：实际合成含 3D 透底背景，但视觉可读性明显不足，P0 必改浅暖米色确保实测 WCAG ≥ 4.5:1）。
2. **数值条与植物-光照评分耦合**（`desk_world.gd:35,195-202,289-290` `love_bar_fill`、`model_slots.gd:278-279`、`still_life.gd:140-145` `sprout.scale` 耦合 `daylight`）。
3. **写死结算文案与单解硬编码**（`level_data.gd:59-66` `JOURNAL_DEFAULTS`；`main.gd:706-855,1606`）。
4. **缺少 JSON 真相源与因果级联硬删**（`soul_journal.gd:1-43` 仅有 Markdown `.tmp` 重命名持久化，主控 `main.gd:434-436` 已有按 `act` 移除纪念物，但缺少 `soul_state.json` v3、`source_entry_id` 因果事实清除、损坏存档隔离与 `main.gd:435` 的 `has_meta("act")` 保护）。
5. **1625 行巨石 `main.gd` 与局部资源所有权隐患**：`main.gd:447` 词块 `SubViewport` 在 L1 反复再生时持续累积直至切关释放；`still_life.gd:148` 与 `sfx.gd:31` 对 `phase` 裸下标索引（接入第 5 光相 `overcast` 会直接崩溃，须改 `.get()`）；`main.gd:623` `Engine.time_scale = 0.0` 会冻结 `_physics_process` 与场景 `Tween`（注：Godot `AudioStreamPlayer` 不受 `time_scale` 影响，且 `hf/mi/cp.create_tween()` 本身已绑定节点）。
6. **桌面渲染器未显式锁定 GL Compatibility**：`unruly_words/project.godot:36-41` 仅配置了 `.mobile="gl_compatibility"`，缺桌面端显式声明；`export_presets.cfg:11,74,89,108` 排除的是当前未启用的旧灯与 UI 贴图，V1.0 启用新资产时须同步更新过滤白名单。
7. **开源合规与私有路径缺口**：根目录缺 `LICENSE` 与 `AI_DISCLOSURE.md`；`SOURCES.md:9` 缺 11 条 `.wav` 音效的精确来源凭证；`MODEL_SLOTS.md:3` 与 `HANDOFF_FOR_CODEX.md:6` 残留开发者本机路径。
8. **工作区基线未固定**：当前工作区存在未提交改动与新增未跟踪文件（含 `letter.gd`、`PaperDesk.ttf`、`rehearse.gd` 与 `docs/game_design_v8/`），需经用户审批后统一固定提交基线。

### (B) 历史运行日志已确认
- `build/wordshop/capture-real-verbose.log:53` 证实桌面端当前实际以 **`Vulkan 1.4.312 - Forward+`** 启动。
- `build/wordshop/replay--six.log:29-33` 证实当前六关手账删页已能移除关联 3D 纪念物并重绘回执。
- `build/wordshop/Wordshop.exe` 当前实测体积 **`106.2 MB`**（Godot 官方模板约 104 MB），因此 V1.0 若守 `<120 MB` 红线须采用自定义精简导出模板。

### (C) 待实施后真机与运行时实测（当前不做虚承诺）
- 尚未对 `v8.0` 改造后的代码执行 Godot 导入、四端真实帧率/显存、磁盘满写入故障注入、Windows/Android 物理真机触控、以及 3 人/16 人跨年龄真人盲测。一切性能与零泄漏承诺均须待实施后以真实运行输出验证。

---

## 六、31 条唯一统一 WBS（含 102 条子代理原始任务覆盖映射）与飞书同步清单

全仓与飞书《工程与原型任务》（`tblHzyMwgC3uun25`）100% 共用 **31 条稳定任务 ID**（`WBS-P0-01..08` 共 8 条 + `WBS-V1-01..23` 共 23 条，其中 `WBS-V1-18` 标为 `Post-V1.0 / P2 暂缓`）：

| WBS 归并组 | 唯一任务 ID 范围 | 覆盖的子代理原始任务数（合计 102 条） | 对应模块范围 |
| :--- | :--- | :---: | :--- |
| **P0 赛前 14 净工时必保（零重写）** | `WBS-P0-01` – `WBS-P0-08`（8 条） | 33 条 | M01, M02, M03, M06, M09, M10, M11, M15, M18, M19, M20, M22, M23, M24, M25, M26 |
| **V1.0 M1 架构重构 + 四象限灰盒（Week 1–2）** | `WBS-V1-01` – `WBS-V1-06`（6 条） | 18 条 | M02, M03, M05, M06, M07, M09, M13, M17, M19, M20 |
| **V1.0 M2 22 节点内容 + 8 仪式 + 无障碍（Week 3–4）** | `WBS-V1-07` – `WBS-V1-11`（5 条） | 16 条 | M03, M04, M05, M07, M08, M09, M10, M16, M18 |
| **V1.0 M3 3D 精模 + 色彩/着色器 + 6 总线音频（Week 5–6）** | `WBS-V1-12` – `WBS-V1-17`（6 条） | 18 条 | M02, M11, M12, M13, M14, M15, M16 |
| **V1.0 M4–M5 终幕/QA/16 人盲测/发行（Week 7–8）** | `WBS-V1-19` – `WBS-V1-23`（5 条） | 16 条 | M20, M22, M23, M24, M25, M26 |
| **Post-V1.0 延期实验插件（不入 V1.0 包）** | `WBS-V1-18`（1 条，`P2 暂缓`） | 1 条 | M21（BYOK 联网微光实验插件 + Stage 0 危机短路） |

> **102 条原任务逐条处置明细（关闭 Codex F8）**：全部 102 条子代理原始任务的逐条 1-to-1 目标 `WBS-P0/V1-XX` 与 `MAPPED_P0 / MAPPED_V1 / DEFERRED_POST_V1 / SUPERSEDED` 处置状态已机器固化于 [02_CANONICAL_CONTRACTS_v8.json](02_CANONICAL_CONTRACTS_v8.json) `canonical_wbs_102_to_31_mapping` 并经 `validate_v8_design.py` Check 10 校验 102/102 全覆盖。

### 飞书 Base `Cdj8b6gazaFV82sLtbOconK9nsd` 全量同步架构（100% 零 404 死链、零空标签）
1. **Base 内嵌总纲云文档**：`《字不听话》v8.0 完整游戏设计总纲（26子代理×双模型审计）`（`GDd3dIxP3o5z7NxW0uxcwA1GnAd`，与本文件全文一致）。
2. **新建 Base 目录文件夹：`v8.0 完整设计规格库（26模块全集）`** — 遵循飞书 Base 单目录内嵌 5 篇云文档的平台上限，以 **5 卷 Base 内嵌飞书云文档全集**（卷一 M01–M05 / 卷二 M06–M10 / 卷三 M11–M15 / 卷四 M16–M21 / 卷五 M22–M26）全文无删节收录全部 **26 份完整规格书**（总计 458,522 字符，逐份附 `SHA-256` 指纹并自动继承 Base 协作者权限），彻底消除未推送 GitHub 404 死链。
3. **`v8.0 完整游戏设计总表（26模块）`（`tbldVXzl3yWdwNix`）**：26 条记录，打满 **7 类**选择标签（所属支柱、专业标签、版本轨道、优先级、审计状态、同步状态、基线核查结论），每条直链对应飞书完整规格文档 URL + 仓库相对路径 + SHA-256。
4. **`v8.0 关卡与系统规格矩阵（22节点）`（`tblQxxvMm8mgCeuf`）**：22 条记录，打满 **7 类**选择标签（所属幕次、房间象限、物理文字动词、物理障碍类型、切片归属、光照氛围、校验状态），100% 与 `02_CANONICAL_CONTRACTS_v8.json` 一致。
5. **`工程与原型任务`（`tblHzyMwgC3uun25`）**：**31 条**唯一稳定 WBS 任务，打满 **4 类**选择标签（类别、优先级、状态、模块与轨道标签）并指派负责人，每条直链对应飞书模块规格文档。
6. **其余 4 张既有协作表（保留全部历史原文与 70 行 Dataset）**：`游戏内容对齐稿 (tblZ1ooShkzO7lEO)`（9 条）、`游戏方向与体验意图 (tblKSPunZvaZff6c)`（8 条）、`灵感与议题 (tblJDpfn517Uhx8J)`（5 条，补齐 2 条原空白行为 v8.0 架构议题）、`48h 交付与合规清单 (tbl5YHzgIzdhIcHM)`（5 条，指派负责人并更新交付状态与飞书文档链接）。
