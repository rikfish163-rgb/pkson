# Codex Round-2 Independent Re-Audit (`anyrouter/gpt-6.1-sol`)

VERDICT: FAIL_NEEDS_FIX

权威校验器的 **7 项检查全部 PASS**，但独立复核仍发现 **3 项 BLOCKER、5 项 MAJOR**。首轮的存档示例、Autoload 边界、家庭过滤字段等修复已经生效；节点正文、删除事务、模型槽位和飞书同步仍未完全闭合，当前不能进入实施准出。

以下 `CLOSED` 指设计契约问题已关闭，不代表尚未实施的游戏代码已经通过运行验证。

**实时飞书证据**

总纲及五卷均成功读取，版本分别为：

| 证据代号 | 飞书文档 | 修订号 |
|---|---|---:|
| Master | [总纲](https://hustdian.feishu.cn/docx/GDd3dIxP3o5z7NxW0uxcwA1GnAd) | 8 |
| V1 | [M01–M05](https://hustdian.feishu.cn/docx/DRtrdLmpIoRdIfxu8UkcpslMnIb) | 9 |
| V2 | [M06–M10](https://hustdian.feishu.cn/docx/HsD6dfxjsoautAxJkqEcXdB6n9R) | 11 |
| V3 | [M11–M15](https://hustdian.feishu.cn/docx/CNsJd9wEWoODPxxC6recU461nAc) | 11 |
| V4 | [M16–M21](https://hustdian.feishu.cn/docx/E3H5dLID7oKkh3x3e7FcDB3Xn7x) | 12 |
| V5 | [M22–M26](https://hustdian.feishu.cn/docx/MnpHd0GpMo49wlxjGj3cadlJnLc) | 11 |

Base 实际有 **15 个 Block**，五卷均位于指定文件夹。**26/26 模块 SHA256 前16位标记匹配本地，23/23 JSON 块与本地对象一致**。但标记匹配不能证明正文完整，实际存在公式缺失，见 F7。

**Codex 首轮关闭矩阵**

| 首轮编号 | 状态 | 本轮证据与结论 |
|---|---|---|
| BLOCKER-01 | PARTIAL | 主键和开场已统一；[M07:80](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:80)仍为 Day13，M03、Master及实时节点表为 Day14；场景机制与词块仍错位。V2 同样存在。见 F1。 |
| BLOCKER-02 | CLOSED | 七份 v3 示例均通过 **M20 实际嵌入 Schema**，其验证语义与权威 JSON 相同；对应实时 JSON 块一致。见 [M20:545](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:545)。新增玩法字段缺口另列 F5。 |
| BLOCKER-03 | PARTIAL | `n3_meal_received`及来源数组已级联清除；[M20:1196](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1196)遗漏 `n0_snapshot`，删除开场页后终幕仍读取动作事实。V4 同样存在。见 F2。 |
| BLOCKER-04 | PARTIAL | 损坏存档隔离已修复；[M20:1198](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1198)仍可能在主文件提交后、发布内存前失败。V4 同样存在。见 F3。 |
| BLOCKER-05 | PARTIAL | 沉默触发 Tier D、持久化 `nudge_tier`已修复；[M07:59](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:59)、[M07:77](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:77)仍让原句保留触发退缩余波或后关防备句。V2 同样存在。见 F1。 |
| BLOCKER-06 | PARTIAL | 五卷、链接、记录映射已补齐；实时 XML 证明核心公式仍缺失，与“全文无删节”验收相冲突。见 [验证清单:16](/home/dianrobot/pkson/docs/game_design_v8/feishu_live_verification.json:16)、F7。 |
| MAJOR-01 | PARTIAL | 首轮列出的三例已修；[M05:203](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:203)、[M05:206](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:206)仍有两例不可达，V1一致。见 F4。 |
| MAJOR-02 | CLOSED | [M19:54](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:54)、[M20:1206](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1206)明确薄 Node 壳持有 RefCounted 领域对象，严格三个 Autoload；V4存在相同规则。 |
| MAJOR-03 | PARTIAL | 八障碍和五光相注册表已统一；M07仍有动词/四相输出漂移，M12实际槽位表仍不匹配。见 [M07:181](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:181)、F1、F6。 |
| MAJOR-04 | PARTIAL | Gate00、审批后 T0、14净工时及V1延期已明确；[M25:66](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:66)仍允许回退到隐私修复前的基线。V5一致。见 F8。 |
| MAJOR-05 | PARTIAL | 实时31条WBS的名称、类别、优先级、标签、交付物均匹配权威数据，16人两轮已统一；[Master:113](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:113)只有分组数量，没有102条原任务逐项映射。见 F8。 |
| MAJOR-06 | PARTIAL | M11/M21/M26正文已选定零运行时LLM、零AI贴图入包；索引与实时模块表仍保留AI纸品和V1 BYOK规则。见 [索引:874](/home/dianrobot/pkson/docs/game_design_v8/swarm_index.json:874)、[索引:1744](/home/dianrobot/pkson/docs/game_design_v8/swarm_index.json:1744)、F7。 |
| MAJOR-07 | PARTIAL | [Master:87](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:87)已改为三档实证台账；[M19:283](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:283)仍称全局顿帧阻塞音频回调，实时M22摘要仍误称基线全局写死GL。见 F7。 |

**Gemini 首轮关闭矩阵**

| 首轮编号 | 状态 | 本轮证据与结论 |
|---|---|---|
| B-01 | PARTIAL | [Master:17](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:17)及实时Master正确承认桌面Forward+；实时M22记录 `reczz28q8iIllMlb`摘要仍保留“当前全局写死GL”的误判。见 F7。 |
| B-02 | CLOSED | [M18:240](/home/dianrobot/pkson/docs/game_design_v8/modules/18_accessibility_ethics_safety.md:240)、[M21:217](/home/dianrobot/pkson/docs/game_design_v8/modules/21_ai_hybrid_offline_architecture.md:217)已强制所有自由文本先经过Stage0，且P0/V1无联网LLM；V4存在相同规则。旧流程图尚未画入Stage0，不单独认定为当前发行范围内仍可绕过的漏洞。 |
| B-03 | CLOSED | [M18:239](/home/dianrobot/pkson/docs/game_design_v8/modules/18_accessibility_ethics_safety.md:239)、M05/M20统一 `origin_family`、`reconcile_safe`、`fallback_variant_id`；实际Schema及实时JSON一致。 |
| B-04 | PARTIAL | 正文发布规则已统一；索引原任务和实时模块表未清除相反规则。见 F7。 |
| B-05 | PARTIAL | 七份Schema示例、三个Autoload、回执来源清除已修；仍有F3/F5，且[索引:1503](/home/dianrobot/pkson/docs/game_design_v8/swarm_index.json:1503)仍要求独立 `a11y_settings.json`。 |
| B-06 | PARTIAL | 22节点主键、Day25终幕、开场已修；[M20:150](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:150)仍声明另一套node_type，M07/M05语义错位。V1/V2/V4一致。见 F1。 |
| B-07 | PARTIAL | 书桌尺寸和22纪念物/24槽位概念已修；实际槽位名单不一致，现有英雄锚点也未被新桌面完整包覆。见 F6。 |
| B-08 | PARTIAL | [M25:205](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:205)已改为审批后启动、八周排期和灰盒先行；保底回退及任务覆盖仍未闭合。见 F8。 |
| M-01 | PARTIAL | 六总线、16池、OGG和正确天气字幕已修；实时M15仍发布五参数字幕信号，M07输出仍漏overcast。见 F1、F7。 |
| M-02 | CLOSED | [Master:16](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:16)、R07及M17/M18统一横屏expand、P0/V1触控模拟阶段、35ms/45%/280ms和键位；实时Master/V4一致。 |
| M-03 | PARTIAL | 数量、负责人、链接、记录ID已修；全文公式缺失及模块摘要漂移仍存在。见 F7。 |
| M-04 | CLOSED | [M06:216](/home/dianrobot/pkson/docs/game_design_v8/modules/06_core_loop_physics_verbs.md:216)明确两段提交，第217行给出 `SheetSurfaceAdapter`收编路线；[M16:244](/home/dianrobot/pkson/docs/game_design_v8/modules/16_ui_ux_hud_information_arch.md:244)明确只读章节沙箱；Master R08明确诱饵不惩罚。实时正文均存在。 |
| M-05 | PARTIAL | 数值条和植物天气评分规则已删除，五阶成长已明确；实时M06摘要仍是Lv1–Lv4，冻结参数表也未完全回写。见 [索引:452](/home/dianrobot/pkson/docs/game_design_v8/swarm_index.json:452)、F7。 |

**剩余实质问题与最小修复**

1. **F1 — BLOCKER：节点表、词块表与分支规则仍不能共同实现。**

   玩家进入LVL05时，M07要求操作“但是/只是”，但[M05:201](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:201)的基础词块没有这些词；LVL08的[M07:78](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:78)要求删除“不用麻烦了”，M05对应词块也不存在。LVL10日期、象限及允许动词仍不同；M20声明 `SPATIAL_INTERLUDE`，权威节点实际为 `INTERLUDE`，按该约束加载会拒绝四个幕间。

   原句保留分支也仍存在实质冲突：M07:59让原句保留导致台灯变暗，M07:77让其产生后续防备句，违反权威JSON明确的“Route_Keep永不触发retreat_aftermath”。

   **最小修复：**将节点、基础词块、允许操作、分支结果合并为可校验的数据源，生成M03/M05/M07/M20正文和飞书节点字段；删除上述相反分支，而非继续追加覆盖说明。

2. **F2 — BLOCKER：删除开场条目后，终幕仍回放已删除动作。**

   [M20:872](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:872)的 `n0_snapshot`没有来源ID；五步删除及参考模拟均不清除它。[M10:57](/home/dianrobot/pkson/docs/game_design_v8/modules/10_replayability_branching_endings.md:57)、第112行仍直接读取该快照。

   已用“LVL01划掉条件句、热面拆筷、提交、删页”的有效状态复现：删除前后均通过Schema，`entries=[]`、面碗已复位，但 `heated_noodle=true`、`opened_chopsticks=true`、`struck_tokens=[1]`仍保留。终幕因此继续展示被删动作。

   **最小修复：**从存活开场事件推导快照，或明确绑定来源并级联清除；复验应同时断言终幕素材消失。

3. **F3 — BLOCKER：删除事务的 durable commit 与内存发布边界仍分裂。**

   [M20:1198](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1198)先rename主JSON，再删除PNG、重编译Markdown；第1199行要求整个Step3成功才发布内存，第1200行要求任何I/O失败保留旧内存。

   可达路径是：JSON已成功rename → PNG删除或Markdown写入失败 →磁盘是新状态，内存及3D仍是旧状态；重启后行为再次变化。现有纯函数删除测试不覆盖此故障。

   **最小修复：**明确rename为提交点，成功后发布对应内存；派生文件和回执清理采用明确的恢复流程。并清除[M20:1185](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1185)“扫描全部tmp/bak”与事务限定清理的冲突。

4. **F4 — MAJOR：M05仍有两条操作结果不可达。**

   - **LVL07，M05:203：**删除 `[2,3]`后留下 `没|事，`，任何插入位置都不能把已有逗号变成期望的句号；实际会出现“没事，。……”。
   - **LVL10，M05:206：**只删除 `[1]`，末尾“我自己看着办就行。”仍保留，期望结果却删除了它。

   已分别遍历全部3个、4个插入位置，均不匹配期望。

   **最小修复：**LVL07拆分标点并显式删除逗号；LVL10补删末尾索引3。校验全部展示案例，不能只验证权威JSON选出的7例。

5. **F5 — MAJOR：真实终幕动作仍无法写入严格Schema。**

   [M10:121](/home/dianrobot/pkson/docs/game_design_v8/modules/10_replayability_branching_endings.md:121)要求玩家认领改写后设置条目 `opt_in_reality=true`；实际M20条目Schema禁止该字段。向有效示例加入此字段，实测报：

   `Additional properties are not allowed ('opt_in_reality' was unexpected)`

   同时[M10:53](/home/dianrobot/pkson/docs/game_design_v8/modules/10_replayability_branching_endings.md:53)以草稿 `status=="folded"`选择结局，而[M20:1033](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:1033)的草稿结构禁止 `status`。照正文实施会保存失败或无法命中该结局。

   **最小修复：**明确哪些字段持久化、哪些从已有动作推导，统一Schema与结局resolver；补充认领改写和折叠草稿的有效实例。

6. **F6 — MAJOR：实际模型槽位仍断链，桌面几何验收也不成立。**

   [M12:66](/home/dianrobot/pkson/docs/game_design_v8/modules/12_3d_environment_props_pipeline.md:66)的24槽位表缺少权威注册表中的：

   `phone_prop / polaroid_frame / soup_bowl / tea_canister / thermos_bag`

   它却包含另五个名称。按M12制作资产后，[M20:373](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:373)的汤碗、第398行的蒜罐映射无法找到指定槽位。

   此外，新桌面半宽1.30m、半深0.675m；保留的[回车锚点:241](/home/dianrobot/pkson/unruly_words/scripts/desk_world.gd:241)外沿达到x=1.34m，[打印机锚点:249](/home/dianrobot/pkson/unruly_words/scripts/desk_world.gd:249)中心已在 `(1.32,-0.72)`。仅比较棋盘尺寸不能证明“周边锚点零悬空”。

   **最小修复：**统一实际资产表及prop映射，并校验锚点与模型包围盒；调整位置、支撑面或桌面尺寸。

7. **F7 — MAJOR：飞书正文缺公式，索引与模块表仍发布旧契约。**

   实时Markdown及完整XML均确认：

   - V1缺失[M05:166](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:166)的完整Build定义。
   - V3缺失[M13:106](/home/dianrobot/pkson/docs/game_design_v8/modules/13_camera_cinematography_direction.md:106)指数阻尼公式。
   - V4缺失[M17:111](/home/dianrobot/pkson/docs/game_design_v8/modules/17_controls_input_ergonomics.md:111)反向拖回公式及第131行自适应substeps公式。

   这不是Markdown空白或表格分隔符差异：XML相应位置为空，关键表达式不存在。因此[验证清单:16](/home/dianrobot/pkson/docs/game_design_v8/feishu_live_verification.json:16)的26模块“verbatim”与第234行 `all_checks_passed=true`不能成立。

   实时模块表还保留旧规则：M03 `reczz28q8iIllKcn`使用S01/S05/S09映射；M15 `reczz28q8iIlmldw`发布五参数字幕信号；M11 `reczz28q8iIlmWVB`允许AI生成纸品；M21 `reczz28q8iIllk0l`仍描述V1 BYOK。它们对应的索引原文也未修正。

   **最小修复：**以受支持的公式或代码文本重新发布，逐段比较正文；从修正后的契约重生成索引摘要、接口、验收和原任务，再同步模块表并重做诚实验收。

8. **F8 — MAJOR：P0保底策略仍可能撤掉隐私底线，102→31覆盖无法追踪。**

   [M25:45](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:45)在Gate01创建 `p0-base-1226`，v3和硬删在Gate02才接入；第66行CUT_L3却允许最后回退到这个基线。触发末期回归时，会撤掉文档宣称不可裁剪的隐私能力。

   102→31表只有分组计数，未指明每条原任务的归属、删除或延期状态；索引仍有AI纸品、独立a11y文件等相反交付物，不能据此证明全部任务已经覆盖。

   **最小修复：**只允许回退到通过隐私门禁的版本；否则交付视频。补齐102条原任务逐项到31条WBS的映射或明确取消/延期理由。

**实际执行与验证缺口**

已执行的只读检查包括：

```text
python3 /home/dianrobot/pkson/docs/game_design_v8/validate_v8_design.py

lark-cli base +base-block-list
  --base-token Cdj8b6gazaFV82sLtbOconK9nsd --as user

lark-cli docs +fetch
  --doc <Master及全部五卷token> --doc-format markdown --as user

lark-cli docs +fetch
  --doc <V1/V3/V4 token> --doc-format xml --detail full --as user

lark-cli base +record-list
  --base-token Cdj8b6gazaFV82sLtbOconK9nsd
  --table-id <七张业务表ID> --format json --limit 200 --as user
```

使用的CLI为指定绝对路径。另执行了本地文件/行号读取、`git status --short`及独立内存验证：实际M20 Schema校验、全部JSON解析、Token插入位置枚举、有效开场状态删除、终幕字段拒绝、槽位集合差异、实时WBS逐字段比对及文档指纹/JSON比较。

七表记录数为 **26 / 22 / 31 / 9 / 8 / 5 / 5**，全部 `has_more=false`；**空选择标签0、WBS与Checklist空负责人0、旧v8 GitHub链接0**。模块及节点审计状态均诚实保持 **“待双模型审计”**，没有提前标PASS。

未执行游戏实现、Godot运行/导出、真实磁盘故障注入、真机操作或真人盲测，也未重新认证调研原始来源。F3是事务步骤上的确定性失败路径，未声称做过实际文件系统故障实验。全过程未修改仓库文件、未写飞书、未提交或推送。
