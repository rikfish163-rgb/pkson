# 「我爱你」项目全量调研、跨模型辩论与设计蓝图索引

本目录汇总了围绕「我爱你」主题开展的四阶段深度调研、跨模型圆桌互辩、飞书多维表格对齐稿与 70 条真实用户调研 Dataset、2025 至 2026 年公开社会心理语料库、全量发言档案与结构化 JSON 原始产出。

## 一、核心蓝图（按演进阶段排序，推荐优先阅读 04）

| 编号 | 文件 | 参与模型与规模 | 核心结论 |
| :---: | :--- | :--- | :--- |
| **05（最新合流终稿）** | [05_ultimate_merged_blueprint.md](blueprints/05_ultimate_merged_blueprint.md) | Codex `gpt-6.3-astra` × 3 席 Gemini 独立子代理（两轮实名互辩） | 合流 `04` 伦理工程底板与「划掉与保留」唯一玩法，5 项决策 **4:0 全票收敛**：“一碗汤”贯穿 18 天、零填表 + 家庭伤害安全轨、词块划留实时可逆、真·零残留（含清旧 `.bak/.tmp`）、26h 离线可通与 90 秒路演脚本。 |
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
- [../specs/game_design_draft.md](../specs/game_design_draft.md)：Codex × 独立子代理三方 PASS 的「划掉与保留」内容对齐终稿。
- [../assets/free_assets_catalog.md](../assets/free_assets_catalog.md)：离线优先免费开源字体、图标、音效与 6 套 WCAG 配色合规清单。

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
