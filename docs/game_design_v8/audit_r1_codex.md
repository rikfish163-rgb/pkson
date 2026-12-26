[VERDICT]

**VERDICT: FAIL_NEEDS_FIX**

本次发现 **6 项 BLOCKER、7 项 MAJOR**。v8.0 已覆盖玩法、叙事、空间、存档、UI、无障碍、音频、测试、跨端与发行等主要系统，但关键契约尚未闭合，不能作为已通过 Codex 审计的实施依据，也不能标记“双模型审计通过”。

[FINDINGS / CHANGES]

**BLOCKER-01｜主线编号与内容没有形成唯一映射，按不同模块实现会接入错误剧情。**

[总纲:18](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:18)规定 `C01–C18 ↔ LVL_01–LVL_18`，废除错位的旧 `Sxx` 序号；但 [M20:30](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:30)仍将 `S01–S18` 定为唯一章节键，并在同一文档 [M20:99](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:99)把 `LVL_03` 绑定到 `S06`。M03、M05 的 `S06` 又分别对应不同内容。与此同时，[M23:56](/home/dianrobot/pkson/docs/game_design_v8/modules/23_qa_automated_testing_telemetry.md:56)仍强制校验旧日历序列，会拒绝总纲的新拓扑。

**最小修复：**建立一份包含章节、关卡、短语场景、日历、前置事实和切片归属的权威注册表，逐项按语义迁移所有示例与 QA 规则。不能机械执行 `S→C` 替换。

**BLOCKER-02｜三个“Schema v3 权威契约”无法通过 M20 的 Schema，存档与安全锁接口不能互通。**

[M09:37](/home/dianrobot/pkson/docs/game_design_v8/modules/09_soul_memory_ledger_progression.md:37)采用平铺 `entries/context_route`；[M10:142](/home/dianrobot/pkson/docs/game_design_v8/modules/10_replayability_branching_endings.md:142)采用 `active_run_id/runs`；[M19:166](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:166)采用 `active_slot: 0` 与对象式安全边界；[M20:321](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:321)要求 `active_slot_id/slots`，并禁止额外字段。

**实测：**三个上游示例各产生三类顶层校验错误：缺 `active_slot_id`、缺 `slots`、存在禁止的额外字段。条目 `id/entry_id`、`act` 类型和安全边界形状也没有统一。

**最小修复：**指定唯一 Schema 与唯一存档所有者；直接改净未发布的其他契约，所有示例必须通过同一校验器，不增加兼容垫片。

**BLOCKER-03｜删页没有清除因果事实，已删除记忆仍能驱动后续台词。**

[M20:539](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:539)删除条目及部分关联引用，却没有清除该条目产生的 `story_fact.confirmed_facts` 等因果状态；这些事实也缺少来源条目映射。实际触发链为：

接受带饭 → 写入 `n3_meal_received` → 删除相关记忆 → 事实仍存在 → [M03:53](/home/dianrobot/pkson/docs/game_design_v8/modules/03_main_story_multi_act_arcs.md:53)继续生成“上次那份我转你”。

这直接违反 [M09:149](/home/dianrobot/pkson/docs/game_design_v8/modules/09_soul_memory_ledger_progression.md:149)“跨周台词生成器禁止回指被删记录”的硬要求。

**最小修复：**为玩家行为产生的事实建立来源 ID；删除时级联清除或从剩余权威事件重算事实、物件和终幕素材，保留与该条目无关的客观剧情事实。

**BLOCKER-04｜删除事务先改内存与场景，恢复流程又会静默清空损坏存档。**

[M20:539–543](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:539)先剔除条目、回滚物件、发出场景信号，最后才写盘；没有定义写盘失败后的恢复契约。磁盘满或写入失败时，玩家会看到记录消失，重启后旧记录又回来。

更直接的是 [M20:534](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:534)：主文件损坏且临时文件不可恢复时，静默从干净槽启动；下一次提交会覆盖旧存档，掩盖故障并造成进度损失。回执 `stale` 状态还在写盘之后修改，未再次持久化。

**最小修复：**准备完整下一状态，确认持久化成功后再发布内存与场景变化；失败时保留原状态并明确报错。损坏文件隔离保留，恢复失败不得自动覆盖。清理限定为本事务拥有的文件，回执状态纳入同一提交。

**BLOCKER-05｜无害沉默被归为“退缩”，可触发明确伤害护栏并落盘负面标签。**

[M07:170](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:170)将“不删、不挪、沉默跳过”统一归入 Route C；[M07:147](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:147)写入退缩余波；[M07:90](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:90)允许前序退缩余波触发 Tier D。

这与 [M18:155](/home/dianrobot/pkson/docs/game_design_v8/modules/18_accessibility_ethics_safety.md:155)“静音在场绝不判退缩”、Tier D 仅用于明确伤害的规则冲突。[M20:480](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:480)还强制存储 `nudge_tier`，允许持久化 `tier_d_harm`，违反“零记录负面标签”。

**最小修复：**将可选文字回应的安全判定与关卡行为分支分开；沉默不能作为伤害触发条件。持久化玩家显式动作及原话，Tier 判定只用于即时回应，不进入账本。

**BLOCKER-06｜飞书全量同步验收未完成，26 份完整规格不能通过当前入口完整阅读。**

实时核验确认：Base 中只有一个云文档，正文是总纲，修订号为 **4**；26 模块表保存摘要、接口、验收说明及 GitHub 路径，没有26份完整规格正文。

抽查模块表 `仓库规格路径` 中的 M01、M20 链接，均返回 **HTTP 404**。本地 `docs/game_design_v8/` 又全部处于未跟踪状态，不能用当前提交证明这些规格已经发布。[同步清单:8](/home/dianrobot/pkson/docs/game_design_v8/feishu_sync_manifest.json:8)与第13行的模块、节点 `record_ids` 也都是空数组。

**最小修复：**将26份完整规格发布为飞书文档或可读取附件，并在模块表关联；补齐文件、版本、内容哈希、飞书记录与文档 ID 的映射，再逐份验收。GitHub 引用须验证预期读者实际可访问。

**MAJOR-01｜M05 场景表的操作与结果不符合自身代数，保留操作甚至改写原句。**

[M05:99](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:99)规定 S04 半删只删除 `[1,2]`，却在结果中同时消除了索引0的“不用不用，”；[M05:103](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:103)的 S08 `FULL_KEEP` 把原句改成另一句话；[M05:106](/home/dianrobot/pkson/docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md:106)的 S11 半删漏掉仍保留的“我马上到。”，结果还以逗号结尾。

**实测：**上述三例遍历全部合法插入位置，均无法得到所写结果。S04 的 JSON 示例却能通过，说明场景表和机器示例也不一致。

**最小修复：**逐例修正删除索引、插入位置与结果；原句保留必须逐字保留。展示表由校验通过的数据生成。

**MAJOR-02｜Autoload 与纯领域层的边界不可直接执行。**

[M19:51](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:51)规定领域层全部 `extends RefCounted`、零 Node，同时把其中的 `state_ledger.gd` 标为 Autoload 核心。按该目录直接注册会违反 Godot 的 Node Autoload 要求。

此外，[M19:116](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:116)限定 `EventBus/SoulLedger/AudioDirector` 三个单例，而 [M20:549](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:549)改为 `ConfigRegistry/SoulLedger/MetaCodexStore/SettingsStore`，所有权没有统一。

**最小修复：**明确薄 Node 入口 `SoulLedger`，内部持有纯 `RefCounted` 领域对象；统一单例清单，其他存储组件由明确的所有者管理。

**MAJOR-03｜障碍枚举、光照键和模型槽位会造成配置拒绝或缺失查找。**

- [M20:122](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:122)声称匹配 M07，却使用另一套障碍枚举，缺少 M07 的叠加涂改、虚词屏障等机制；[M07:91](/home/dianrobot/pkson/docs/game_design_v8/modules/07_level_progression_difficulty_curve.md:91)还使用了六动词契约之外的 `VERB_ORIGAMI_FLIP/VERB_PARTICLE`。
- [M15:176](/home/dianrobot/pkson/docs/game_design_v8/modules/15_audio_music_soundscape.md:176)接收 `overcast`，M20 音频字典使用 `transition_gray`，没有对应键。
- [M20:255](/home/dianrobot/pkson/docs/game_design_v8/modules/20_data_schema_save_serialization.md:255)引用 `garlic_jar`，但 [M12:68](/home/dianrobot/pkson/docs/game_design_v8/modules/12_3d_environment_props_pipeline.md:68)起的24槽位表没有该槽位。该表还包含建筑和设备，并不等于总纲所称“2主体＋22纪念物”。

**最小修复：**统一枚举；建立完整 `prop_id→glb_slot` 映射，允许显式复用；全配置执行外键检查。同步修正 M06 残留四阶光标与光照输出契约。

**MAJOR-04｜P0 的18小时范围存在互斥要求，降级线还撤掉隐私硬底线。**

[M25:28](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:28)承诺零重写；[M19:245](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:245)要求 P0 上线三桥、完整账本与纯领域层，[M19:259](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:259)要求六个动词插件实体化；M20 又要求完整八表配置管线。

[M25:63](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:63)的 `CUT_L1` 回退到纯 Markdown，撤掉权威 JSON 与完整硬删；第164行允许残留泄漏，又与第46行零泄漏门禁冲突。

**最小修复：**只保留一个 P0 必做矩阵，明确将大重构移到 V1；隐私与删除契约不进入可裁剪项。把“双审通过＋用户终审”列为实施前置门禁，并据实际通过时间重排。六周计划须补人员容量、工时与依赖，当前不能据文档证明可承诺交付。

**MAJOR-05｜WBS 同号异义，不能可靠认领或追踪依赖。**

[M25:133](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:133)中 `WBS-P0-02` 是手账与语境包，飞书同号任务是视觉对比修复；V1 编号也存在同类冲突。本地 M25 只有8条 WBS，索引累计102条，飞书为31条，而 [总纲:133](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:133)声明32条，缺少合并映射。

盲测验收也分裂：[M25:111](/home/dianrobot/pkson/docs/game_design_v8/modules/25_production_roadmap_milestones.md:111)要求10人，[M24:64](/home/dianrobot/pkson/docs/game_design_v8/modules/24_playtest_ux_research_metrics.md:64)与飞书要求15–20人。

**最小修复：**统一稳定任务 ID，建立102条模块任务到最终 WBS 的覆盖映射，修正数量、依赖与盲测准出门槛。

**MAJOR-06｜V1 联网功能与发行披露互相否定。**

[M21:191](/home/dianrobot/pkson/docs/game_design_v8/modules/21_ai_hybrid_offline_architecture.md:191)明确 V1 开放 BYOK 联网增强，飞书也保留对应 V1 任务；[M26:90](/home/dianrobot/pkson/docs/game_design_v8/modules/26_pitch_demo_packaging_compliance.md:90)却要求声明“运行时无任何生成式 AI”，第130行承诺绝不调用外部 LLM。TapTap 的零联网权限声明也与该功能冲突。

[M11:118](/home/dianrobot/pkson/docs/game_design_v8/modules/11_art_direction_color_script.md:118)允许定稿 AI 图像入纸面层，M26 又要求最终资产人工重制。

**最小修复：**选定 V1 发布范围：若延期联网，所有 V1 功能、WBS 和声明同步排除；若保留，则统一权限、授权提示和真实披露。美术最终入包规则同样只保留一套。

**MAJOR-07｜“9项全部实测真实缺陷”的结论包含错误诊断，会引导不必要的工程改造。**

对 [总纲:113](/home/dianrobot/pkson/docs/game_design_v8/01_MASTER_GAME_DESIGN_DOCUMENT_v8.md:113)九项逐条核对：

| 项目 | 核验结论 |
|---|---|
| 1．副标题1.1:1 | 对比度问题有依据；但背景是透明渐变叠加3D画面，两个不透明色值不能证明实际渲染对比度恰为1.1。 |
| 2．数值条与新芽耦合 | 字段和绑定确实存在：[desk_world:195](/home/dianrobot/pkson/unruly_words/scripts/desk_world.gd:195)、[still_life:145](/home/dianrobot/pkson/unruly_words/scripts/still_life.gd:145)。 |
| 3．写死回执与单解 | 成立：[level_data:59](/home/dianrobot/pkson/unruly_words/scripts/level_data.gd:59)及主控硬编码存在。 |
| 4．缺权威JSON与完整硬删 | 成立，当前 `soul_journal.gd` 只有 Markdown 持久化。 |
| 5．四类泄漏 | 巨石和词块 SubViewport 延迟释放成立；静态有限缓存不等于持续泄漏。`hf/mi/cp.create_tween()` 已绑定节点，[M19:190](/home/dianrobot/pkson/docs/game_design_v8/modules/19_godot_client_architecture.md:190)的“未绑定”判断错误。 |
| 6．顿帧冻结音频与输入 | 音频结论错误。Godot 文档明确 `time_scale` 不影响音频播放；输入卡死也没有端到端证明。[main:624](/home/dianrobot/pkson/unruly_words/scripts/main.gd:624)的恢复计时器已忽略 time scale。 |
| 7．GL与导出冲突 | 桌面 renderer 未显式配置，只有 `.mobile`；不能以 feature 标签证明桌面 GL。被排除的旧灯与UI，素材说明明确当前版本未使用，并非已证实导出缺陷。 |
| 8．许可来源缺口 | 成立：根目录两份声明缺失；[SOURCES:9](/home/dianrobot/pkson/unruly_words/assets/external/SOURCES.md:9)未给11条 WAV 精确来源凭证。 |
| 9．未提交工作区 | 状态属实；它是待固定的基线状态，不能直接当作游戏缺陷或清理授权。 |

**最小修复：**将基线总账改为“静态确认／历史运行结果／待实测”，删除错误因果。生命周期改造只针对已证明的所有权与增长问题；桌面渲染设置和高画质启动条件须明确。

[VERIFIED / GAPS]

实际完成的只读验证：

- `git status --short`、指定文件与直接上下游契约读取；未修改仓库或调用飞书写命令。
- `godot --version`：`4.8.stable.official.6b1d9928d`。
- Python 内存校验：M20 Schema 本身合法；M09/M10/M19 示例不兼容；M05 三个场景表结果不可达，其四条 JSON 示例可通过。
- 飞书 `+record-list`、`+field-list`、`+base-block-list`、`docs +fetch`：8张表均完整返回，`has_more=false`；记录数为模块26、节点22、WBS31、内容9、意图8、议题5、交付5、Dataset70。
- **全部记录的选择标签字段均非空**，模块和节点正确保持“待双模型审计”。没有证据支持“漏打标签”或“提前标记双审通过”。
- 云文档正文核验与两条规格链接 HTTP 检查；Godot 官方文档与 Context7 契约核对。

未覆盖：Godot导入、运行、导出、真机、磁盘故障注入和玩家盲测；未重新认证70条访谈及40篇论坛语料的原始来源真实性。当前没有实测依据承诺四端性能、零泄漏或六周商业发行。

**裁决保持：FAIL_NEEDS_FIX。** 必须先关闭上述阻断项、统一严重项并重做飞书全量验收，再提交独立复审；本回执不构成实施授权。