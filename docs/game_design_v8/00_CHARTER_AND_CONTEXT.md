# 《字不听话》（Unruly Words）v8.0 完整游戏设计总宪章（26 子代理统一基准）

> **基线 Git Commit**：`582e3ed`（本地工作区 `/home/dianrobot/pkson`）  
> **同步目标飞书 Base**：`Cdj8b6gazaFV82sLtbOconK9nsd`（`https://hustdian.feishu.cn/base/Cdj8b6gazaFV82sLtbOconK9nsd`）  
> **目标定位**：突破当前「三笔短笺 + 六关静态字块」极简原型的体量局限，设计一部**具备完整商业独立游戏水准**（对标 *Unpacking* × *Florence* × *Baba Is You* 的桌面触感与叙事深度）、同时可无损切出 3 分钟微派路演精剪切片的 **3D 物理文字叙事解谜完整作品**。

---

## 1. 为什么当前原型（v7.4）过于简单，v8.0 必须升级到什么级别

当前 `unruly_words/` 仅有：
- `letter.gd`：约 70 秒、3 次固定线性手势的动画短笺；
- `main.gd` + `level_data.gd`：6 道单一标准答案、单句写死台词的静态木桌字块题，无空间探索、无多人群无感分流、无真实 `soul.md` 状态机与物理零残留删除、无动态音乐与系统化声景、无完整 UI/设置/无障碍/存档槽/图鉴/多周目体系。

**v8.0 完整游戏目标规格**：
1. **双轨同源架构**：
   - **V1.0 完整正式版（Full Indie Release）**：完整 5 幕（序幕 + 幕 1 自爱 + 幕 2 被爱 + 幕 3 去爱 + 终幕与自由漫游后日谈），共 **18 个主线可玩章节场景 + 4 个空间探索幕间 + 6×(7+1) 生活境遇×心理冲突无感分流语境包**，一周目完整流程 **45–75 分钟**，多周目全收集与不同生活切片体验 **3+ 小时**。
   - **P0 路演精剪模式（Showcase / Demo Mode）**：与正式版共享 100% 同一引擎底座、同一套 3D 房间与物理词块内核，提供 3 分钟现场投屏直达入口（升级版三笔短笺 + 6 关代表关卡自由试玩），确保 2026-12-27 12:00 赛前封版与赛后完整开发平滑演进，绝不两套代码打架。
2. **不可动摇的核心创意红线（来自飞书 `tblZ1ooShkzO7lEO` & `tblKSPunZvaZff6c`）**：
   - **核心主题**：围绕「我爱你」完成三层递进——**自己爱自己 → 有人爱自己 → 自己爱别人**。保留剧情因果，彻底废除“必须先达标才配被爱”的资格考核。
   - **情绪基调**：清醒克制的轻微刺痛 + 温柔真实的回甘；拒绝塑料鸡汤、拒绝心理咨询室腔、拒绝强行原生家庭和解、拒绝赛博恋人代餐。
   - **叙事视角与主角**：隔一层、不点破是玩家自己；**无名红光标**（严禁肉麻昵称）作为陪伴与介入位置，从旁观代改者成长为终幕落笔的「我」。
   - **玩法核心哲学**：删除与保留具有同等价值；实时可逆（松手前反向拖回消退删除线）；合法多解（全删/半删/保留/沉默/行动均成立，不打好坏分、不设失败惩罚）；物理文字操作 × 桌面实物取证 × 跨周物件接力三位一体。
   - **白盒记忆与隐私主权**：`user://soul_state.json` 单一真相源 → 单向编译 `user://soul.md`；三域物理隔离（`story_fact` / `player_action` / 零 `model_inference` 持久化）；严禁偷记犹豫时长或撤回次数侧写人格；支持 5 步物理零残留硬删（含 3D 物件回滚与清理 `.bak/.tmp`）。
   - **伦理与安全硬锁**：内置低压开关 `do_not_prompt_reconcile`（避开原生家庭和解），四档防误伤本地响应护栏（Tier A 静音在场 / Tier B 具象轻推 / Tier C 东亚嘴笨套话接住递梯 / Tier D 明确伤害局部退半步与 1cm 修复台阶）；终幕提供体面“合上手账”硬退出与双轨平权无水印现实外带（发给某人 / 留给明早自己）。

---

## 2. 仓库现有真实资产与技术底座清单（严禁虚构不存在的文件）

- **引擎**：Godot **4.8.stable**（主工程 `unruly_words/project.godot`；根目录 `project.godot` 为旧原型资产参考库）。
- **核心代码现状**（`unruly_words/scripts/`）：
  - `main.gd`（1625 行，巨石单文件，需模块化拆解）
  - `desk_world.gd`（3D 书桌、灯光四相 `night/lamp/dusk/morning`、摄像头预设、纪念物槽位）
  - `still_life.gd`（程序化窗景、台灯、书堆、盆栽新芽、铅笔、茶杯）
  - `model_slots.gd`（13 个 `.glb` 热替换槽位加载器 + PBR 程序化兜底）
  - `letter.gd` + `letter_page.gd`（三笔短笺子系统）
  - `level_data.gd`（当前仅 6 关静态配置）
  - `soul_journal.gd`（当前仅静态三幕写入，缺 JSON 单一真相源与 5 步物理硬删）
  - `sfx.gd`（音效播放管理）
  - `tests/rehearse.gd` + `tests/rehearse.tscn`（自动化输入回放测试框架）
- **现有音频资产**（`unruly_words/assets/`）：
  - 环境音/拟音 `.ogg`：`rain_night_loop.ogg`, `room_warm_loop.ogg`, `morning_breeze_loop.ogg`, `sfx_ceramic_tap.ogg`, `sfx_lamp_click.ogg`, `sfx_paper_rustle.ogg`
  - 筛选人声：`curated_voices/rain_forecast.ogg`（Common Voice 25 zh-TW）
  - 音效 `.wav`：`boing`, `click`, `crack`, `key_slam`, `page_flip`, `printer`, `scratch`, `screech`, `slam_confetti`, `thud`, `unlock`（11 条）
- **现有 3D/纹理/字体/着色器资产**：
  - `unruly_words/assets/fonts/PaperDesk.ttf`（霞鹜文楷子集，OFL）+ `tools/subset_wordshop_font.py`
  - `unruly_words/assets/models/lamp.glb`（Kenney CC0）+ `MODEL_SLOTS.md`
  - `unruly_words/assets/external/polyhaven/dark_wood_diff_1k.jpg` + Kenney UI Pack（CC0）
  - 根目录 `assets/` 现有可迁移 CC0 资产：4 张 1K HDRI（night / interior / sunset / morning）、8 个 Poly Haven 3D 模型（`wooden_table_02`, `desk_lamp_arm_01`, `tea_set_01`, `alarm_clock_01`, `decorative_book_set_01`, `potted_plant_02`, `ornate_mirror_01`, `cardboard_box_01`）、5 套 PBR 贴图（木桌、皮革、亚麻、墙面）、3 个空间着色器（`rain_window`, `mirror_fog`, `light_shaft`）、Blender/gltfpack 资产归一化脚本（`tools/blender_normalize_glb.py`, `tools/optimize_glb.sh`）。
- **现有调研与契约底座**（`docs/research/`）：
  - 70 条核验真实用户访谈数据集（`datasets/feishu_70rows_dataset.jsonl` & `datasets/v61_70rows_binding_matrix.md`）
  - 40 篇 2024–2026 真实论坛田野语料（`datasets/real_world_forum_dossier_2024_2026.md`）
  - 机器可读核心契约（`scripts/script_v61_verified_core.json`）与自动化校验器（`scripts/validate_v61_contract.py`）
  - 三轨整合与历史蓝图（`blueprints/04`、`05`、`06`、`07`，`specs/game_design_draft.md`，`specs/soul_md_architecture.md`）。

---

## 3. 26 模块全景职责矩阵与统一接口契约

所有 26 个模块共享同一套**核心命名与状态契约**（严禁各自发明互相打架的字段名或日程）：
- **统一日历体系**：绝对单调日历（Prologue Day 1 → Act I Day 2–6 → Act II Day 10–15 → Act III Day 18–24 → Finale & Epilogue Day 25 / 跨月回望；P0 路演精剪路径为 Day 1 → Day 8 → Day 9 早晨，或 6 关压缩弧线）。
- **统一房间四象限 ID**：`QUAD_DESK`（书桌主编辑区）、`QUAD_WINDOW`（雨窗与窗台气象区）、`QUAD_KITCHEN_CORNER`（冰箱便签与热食角）、`QUAD_SHELF`（纪念物陈列架与手账抽屉）。
- **统一 6 大物理文字动词 ID**：`VERB_STRIKE`（划删与实时反向拖回）、`VERB_REORDER`（拖拽越障与语序重构）、`VERB_WEDGE`（插缝撑开与标点楔入）、`VERB_MARQUEE`（框选剥离与磁力剪断）、`VERB_CORRAL`（围捕逃逸词与稳态锚定）、`VERB_IMPRINT`（蓄意落笔/折叠翻面/实体压印）。
- **统一生活包 × 心理冲突包 ID**：`L1`–`L6`（6 组生活境遇）× `A`–`G` + `M`（7 组心理冲突 + 混合态），通过桌边无标签生活静物与自然行为无感路由，严禁开局简历问卷。
- **统一权威账本文件**：`user://soul_state.json`（`schema_version: 3`，支持多周目槽位与单局追踪）→ 单向编译 `user://soul.md`。
- **统一飞书标签词表**（用于全量同步打标）：
  - 支柱：`核心与叙事` | `玩法与系统` | `美术与镜头` | `音频与交互` | `技术与架构` | `验证与发行`
  - 轨道：`P0 赛前路演版` | `V1.0 完整正式版` | `全平台通用`
  - 优先级：`P0 核心骨架` | `P1 完整体验` | `P2 商业深化`
