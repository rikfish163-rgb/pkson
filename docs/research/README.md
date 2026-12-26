# 「我爱你」项目全量调研、跨模型辩论、设计蓝图与可玩游戏总索引

本目录汇总了围绕「我爱你」主题开展的七阶段深度调研、2024 至 2026 真实论坛田野语料、70 条核验用户调研、多模型圆桌与 `pstack` 审查档案、自动化契约校验脚本，以及已合入 `main` 的 Godot 4.8 3D 可玩游戏 [unruly_words/](../../unruly_words/)。

## 一、核心蓝图（按演进阶段排序，推荐优先阅读 07）

| 编号 | 文件 | 参与模型与规模 | 核心结论 |
| :---: | :--- | :--- | :--- |
| **07（最新三轨整合总纲）** | [07_grand_unified_master_synthesis.md](blueprints/07_grand_unified_master_synthesis.md) | 全仓三轨整合（`v6.1` × `05 合流` × `unruly_words v7.4`）+ Godot 4.8 与 Python 双实测 | 完成三轨 10 维度对比与合并整合：以实测跑通 13 项冒烟的 [unruly_words](../../unruly_words/) 为 3D 物理底座，套入 `05` 伦理与 5 步零残留硬删，嫁接 `v6.1` 共同起点 + 4 套全人群无感语境包；列出 2 项实测代码隐患修补与 18 小时封版清单。 |
| **06（全年龄全性格剧本定稿）** | [06_out_of_drafts_v61_unified_script.md](blueprints/06_out_of_drafts_v61_unified_script.md) | Gemini 4 Neon × `GPT-6.3-Astra` 共创 + 五模型（Astra / GPT-6.1-Sol / Grok 4.7 / DeepSeek / GLM）`pstack` 审查 | 《草稿箱外》v6.1：40 份真实论坛原帖 + 70/70 访谈绑定；全人群共同起点 N0 → 正交 `L1–L6 × A–G/M` 64 格路由 + `StateLedger v6.1` 因果账本 + 22 秒匹配剪辑终幕，[validate_v61_contract.py](scripts/validate_v61_contract.py) 6 项不变量实测全绿。 |
| **05（伦理与零残留合流蓝图）** | [05_ultimate_merged_blueprint.md](blueprints/05_ultimate_merged_blueprint.md) | Codex `gpt-6.3-astra` × 3 席 Gemini 独立子代理（两轮实名互辩） | 合流 `04` 伦理工程底板与「划掉与保留」唯一玩法，5 项决策 **4:0 全票收敛**：家庭伤害安全轨、词块划留实时可逆、真·物理零残留（含清旧 `.bak/.tmp`）、离线可通与 90 秒路演脚本。 |
| **04** | [04_feishu_aligned_master_blueprint.md](blueprints/04_feishu_aligned_master_blueprint.md) | `cursor/grok-4.7` × `magpie-codex/anyrouter/gpt-6.1-sol` × 16 席次 Gemini（两轮互辩） | 对齐飞书《游戏内容对齐稿》与 70 条 Dataset：定稿爱的真谛、9 模块外科升级、5 至 8 分钟四幕跨周剧情表、8 选 4 微游戏终审、四档防误伤轻推表与 Godot 4 三域隔离零残留用户建模架构。 |
| **03** | [03_warm_script_portrait_16gemini_blueprint.md](blueprints/03_warm_script_portrait_16gemini_blueprint.md) | 16 席 Gemini（7 Neon + 9 Hydrogen，两轮）+ 16 篇一手报道全文 | 温暖非说教路线《门缝里的 2.69 小时》：零问卷四维隐式心理画像、6 个当代灵魂原型与差异化剧情网、反油腻红队准则及序章样章。 |
| **02** | [02_societal_happiness_game_20gemini_blueprint.md](blueprints/02_societal_happiness_game_20gemini_blueprint.md) | 20 席 Gemini（8 Neon + 12 Hydrogen，两轮） | 解除时长限制的社会幸福感游戏构思《微隙·借檐》：体会到爱、明白爱、学会爱他人三段式力学与现实迁移机制。 |
| **01** | [01_hackathon_8agent_blueprint.md](blueprints/01_hackathon_8agent_blueprint.md) | 6 席 Gemini Neon × GPT-6.2-Sol × DeepSeek-V4.1-Flash（两轮） | 黑客松前期 8 席互辩：四大赛道成熟产品留存验尸、10 类人群需求图谱、《未出口·在场》与《留光》两套早期原型方向。 |

## 二、调研语料与真实用户数据集

- [feishu_alignment_and_70rows_dataset.md](datasets/feishu_alignment_and_70rows_dataset.md)：飞书多维表格全量脱敏导出（游戏内容对齐稿 9 模块、灵感与议题 5 条、48h 交付与合规清单 5 条及 70 条真实用户调研全文）。
- [feishu_70rows_dataset.jsonl](datasets/feishu_70rows_dataset.jsonl)：结构化脱敏版 70 条调研数据（大学生 14、职场青年 13、独居 12、亲密关系与 AI 倦怠 17、家庭 14）。
- [feishu_alignment_table.jsonl](datasets/feishu_alignment_table.jsonl)：飞书《游戏内容对齐稿》9 模块结构化数据。
- [feishu_ideas.jsonl](datasets/feishu_ideas.jsonl)：飞书《灵感与议题》5 条核心讨论记录。
- [feishu_48h_checklist.jsonl](datasets/feishu_48h_checklist.jsonl)：飞书《48h 交付与合规清单》5 条交付约束。
- [social_research_2025_2026_corpus.md](datasets/social_research_2025_2026_corpus.md)：16 篇 2025 至 2026 年公开报道、疲劳与孤独报告、心理学文章及游戏隐式侧写资料全文摘录（含原始出处 URL）。
- [search_hits_15q.json](datasets/search_hits_15q.json)：15 组公开网络检索原始命中索引。
- [love_deficit_and_ai_pressure_report.md](love_deficit_and_ai_pressure_report.md) / [love_deficit_dataset.csv](love_deficit_dataset.csv) / [love_deficit_dataset.json](love_deficit_dataset.json)：70 条真实核验原声（30 篇 HTTP 200 原文直链）与专题报告。
- [real_world_forum_dossier_2024_2026.md](datasets/real_world_forum_dossier_2024_2026.md)：40 份 2024 至 2026 年豆瓣、知乎、虎扑、值得买、亲子与退休真实论坛语料与 Steam 负评证据卷（含出处 URL）。
- [v61_70rows_binding_matrix.md](datasets/v61_70rows_binding_matrix.md)：70/70 条核验受访者原声分簇绑定表与长辈视角陷阱纠偏清单。
- [script_v61_verified_core.json](scripts/script_v61_verified_core.json) / [validate_v61_contract.py](scripts/validate_v61_contract.py)：v6.1 机器可读核心契约表与可执行不变量校验器（单调日历、31/31 短语代数、64 格路由、`L2 × M(D,F)` 四种现实仿真）。
- [../specs/game_design_draft.md](../specs/game_design_draft.md) / [../specs/soul_md_architecture.md](../specs/soul_md_architecture.md)：Codex × 独立子代理三方 PASS 的「划掉与保留」内容对齐稿与 `soul.md` 五步物理零残留架构。
- [../assets/free_assets_catalog.md](../assets/free_assets_catalog.md)：离线优先免费开源字体、图标、音效与 6 套 WCAG 配色合规清单。
- [../../unruly_words/HANDOFF_FOR_CODEX.md](../../unruly_words/HANDOFF_FOR_CODEX.md)：已合入 `main` 的 Godot 4.8 3D 可玩游戏《字不听话》v7.2 至 v7.4 运行、冒烟验证与 13 个 `.glb` 槽位交接说明。

## 三、跨模型与多代理全量辩论档案

### 阶段五：合流 `04` 蓝图与「划掉与保留」核心玩法（Codex × 3 席 Gemini）
- [phase5_4seat_codex_gemini_merge_debate.md](debates/phase5_4seat_codex_gemini_merge_debate.md)

### 阶段四：对齐飞书与 70 条 Dataset（Grok 4.7 × GPT-6.1-Sol × Gemini）
- [phase4_feishu_grok47_r1.md](debates/phase4_feishu_grok47_r1.md) / [phase4_feishu_grok47_r2.md](debates/phase4_feishu_grok47_r2.md)
- [phase4_feishu_gpt61sol_r1.md](debates/phase4_feishu_gpt61sol_r1.md) / [phase4_feishu_gpt61sol_r2.md](debates/phase4_feishu_gpt61sol_r2.md)
- [phase4_feishu_12gemini_r1_digest.md](debates/phase4_feishu_12gemini_r1_digest.md)
- [phase4_feishu_4neon_r2_panel.md](debates/phase4_feishu_4neon_r2_panel.md)

### 阶段三：当代社会人心理与温暖多分支剧本（16 席 Gemini）
- [phase3_16gemini_warm_script_digest.md](debates/phase3_16gemini_warm_script_digest.md)

### 阶段二：社会幸福感与三段式游戏力学（20 席 Gemini）
- [phase2_20gemini_happiness_game_digest.md](debates/phase2_20gemini_happiness_game_digest.md)

### 阶段一：早期黑客松 8 席跨模型盲行与互辩（全部 8 席完整两轮）
- [phase1_hackathon_gpt62sol_r1_r2.md](debates/phase1_hackathon_gpt62sol_r1_r2.md)
- [phase1_hackathon_deepseek_r1.md](debates/phase1_hackathon_deepseek_r1.md) / [phase1_hackathon_deepseek_r2.md](debates/phase1_hackathon_deepseek_r2.md)
- [phase1_hackathon_neon1_r1.md](debates/phase1_hackathon_neon1_r1.md) / [phase1_hackathon_neon1_r2.md](debates/phase1_hackathon_neon1_r2.md)
- [phase1_hackathon_neon2_r1_r2.md](debates/phase1_hackathon_neon2_r1_r2.md)
- [phase1_hackathon_neon3_r1_r2.md](debates/phase1_hackathon_neon3_r1_r2.md)
- [phase1_hackathon_neon4_r1_r2.md](debates/phase1_hackathon_neon4_r1_r2.md)
- [phase1_hackathon_neon5_r1_r2.md](debates/phase1_hackathon_neon5_r1_r2.md)
- [phase1_hackathon_neon6_r1.md](debates/phase1_hackathon_neon6_r1.md) / [phase1_hackathon_neon6_r2.md](debates/phase1_hackathon_neon6_r2.md)

## 四、多代理蜂群结构化 JSON 原始产出

- [phase2_20gemini_results.json](raw/phase2_20gemini_results.json)：20 席 Gemini 两轮提案与 Borda 排序原始 JSON。
- [phase3_16gemini_results.json](raw/phase3_16gemini_results.json)：16 席 Gemini 温暖剧本与隐式画像原始 JSON。
- [phase4_feishu_12gemini_r1.json](raw/phase4_feishu_12gemini_r1.json)：12 席 Gemini 飞书对齐第一轮调研原始 JSON。
- [phase4_feishu_4neon_r2.json](raw/phase4_feishu_4neon_r2.json)：4 席 Gemini 4 Neon 终审合体第二轮原始 JSON。
