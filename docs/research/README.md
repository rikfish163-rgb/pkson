# 「我爱你」项目全量调研、跨模型辩论与设计蓝图索引

本目录汇总了围绕「我爱你」主题开展的四轮深度调研、跨模型圆桌互辩、70 条飞书真实用户调研 Dataset、2025 至 2026 年公开社会心理语料库，以及面向 Godot 4 落地的最终主蓝图。

## 一、核心蓝图（按演进阶段排序，推荐优先阅读 04）

| 编号 | 文件 | 参与模型与规模 | 核心结论 |
| :---: | :--- | :--- | :--- |
| **04（最新终稿）** | [04_feishu_aligned_master_blueprint.md](blueprints/04_feishu_aligned_master_blueprint.md) | `cursor/grok-4.7` × `magpie-codex/anyrouter/gpt-6.1-sol` × 16 席次 Gemini（两轮互辩） | 对齐飞书《游戏内容对齐稿》与 70 条 Dataset：定稿爱的真谛、9 模块外科升级、5 至 8 分钟四幕跨周剧情表、8 选 4 微游戏终审、四档防误伤轻推表与 Godot 4 三域隔离零残留用户建模架构。 |
| **03** | [03_warm_script_portrait_16gemini_blueprint.md](blueprints/03_warm_script_portrait_16gemini_blueprint.md) | 16 席 Gemini（7 Neon + 9 Hydrogen，两轮）+ 16 篇一手报道全文 | 温暖非说教路线《门缝里的 2.69 小时》：零问卷四维隐式心理画像、6 个当代灵魂原型与差异化剧情网、反油腻红队准则及序章样章。 |
| **02** | [02_societal_happiness_game_20gemini_blueprint.md](blueprints/02_societal_happiness_game_20gemini_blueprint.md) | 20 席 Gemini（8 Neon + 12 Hydrogen，两轮） | 解除时长限制的社会幸福感游戏构思《微隙·借檐》：体会到爱、明白爱、学会爱他人三段式力学与现实迁移机制。 |
| **01** | [01_hackathon_8agent_blueprint.md](blueprints/01_hackathon_8agent_blueprint.md) | 6 席 Gemini Neon × GPT-6.2-Sol × DeepSeek-V4.1-Flash（两轮） | 黑客松前期 8 席互辩：四大赛道成熟产品留存验尸、10 类人群需求图谱、《未出口·在场》与《留光》两套早期原型方向。 |

## 二、调研语料与真实用户数据集

- [feishu_alignment_and_70rows_dataset.md](datasets/feishu_alignment_and_70rows_dataset.md)：飞书《游戏内容对齐稿》9 模块、技术锚点与 70 条真实调研全文整理（大学生 14、职场青年 13、独居 12、亲密关系与 AI 倦怠 17、家庭 14）。
- [feishu_70rows_dataset.jsonl](datasets/feishu_70rows_dataset.jsonl)：结构化脱敏版 70 条调研数据（JSONL，可直接用于程序读取与剧本插槽测试）。
- [social_research_2025_2026_corpus.md](datasets/social_research_2025_2026_corpus.md)：16 篇 2025 至 2026 年公开报道、疲劳与孤独报告、心理学文章及游戏隐式侧写资料全文摘录（含原始出处 URL）。

## 三、跨模型与多代理原始辩论档案

### 阶段四：对齐飞书与 70 条 Dataset（Grok 4.7 × GPT-6.1-Sol × Gemini）
- [phase4_feishu_grok47_r1.md](debates/phase4_feishu_grok47_r1.md) / [phase4_feishu_grok47_r2.md](debates/phase4_feishu_grok47_r2.md)
- [phase4_feishu_gpt61sol_r1.md](debates/phase4_feishu_gpt61sol_r1.md) / [phase4_feishu_gpt61sol_r2.md](debates/phase4_feishu_gpt61sol_r2.md)
- [phase4_feishu_12gemini_r1_digest.md](debates/phase4_feishu_12gemini_r1_digest.md)
- [phase4_feishu_4neon_r2_panel.md](debates/phase4_feishu_4neon_r2_panel.md)

### 阶段三：当代社会人心理与温暖多分支剧本（16 席 Gemini）
- [phase3_16gemini_warm_script_digest.md](debates/phase3_16gemini_warm_script_digest.md)

### 阶段二：社会幸福感与三段式游戏力学（20 席 Gemini）
- [phase2_20gemini_happiness_game_digest.md](debates/phase2_20gemini_happiness_game_digest.md)

### 阶段一：早期黑客松跨模型盲行与互辩（Gemini Neon × GPT-6.2-Sol × DeepSeek-V4.1-Flash）
- [phase1_hackathon_gpt62sol_r1_r2.md](debates/phase1_hackathon_gpt62sol_r1_r2.md)
- [phase1_hackathon_deepseek_r1.md](debates/phase1_hackathon_deepseek_r1.md) / [phase1_hackathon_deepseek_r2.md](debates/phase1_hackathon_deepseek_r2.md)
- [phase1_hackathon_neon1_r1.md](debates/phase1_hackathon_neon1_r1.md)
- [phase1_hackathon_neon6_r1.md](debates/phase1_hackathon_neon6_r1.md)
