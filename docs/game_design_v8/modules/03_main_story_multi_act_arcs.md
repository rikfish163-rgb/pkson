<!-- module_id: M03 | pillar: 核心与叙事 | priority: P0 核心骨架 | status: ISSUES | tags: 剧情剧本, 跨周时间线, 核心主题, 无感分流, 物件接力 -->

# M03 核心与叙事设计规格书：五幕 18 场景主线剧作、跨周物件接力与无感分流架构

> **模块编号**：`M03`（核心与叙事）｜**基线**：`582e3ed`｜**对齐基准**：`00_CHARTER_AND_CONTEXT.md` × `06_out_of_drafts_v61_unified_script.md` × `05_ultimate_merged_blueprint.md` × `2026-12-26_weipai_master_execution_plan.md`

---

## 1. 模块定位与相对旧版（v7.4）的核心跃升

当前 `unruly_words/` 原型在叙事层仅具备两条彼此孤立的静态短线（`letter.gd` + `letter_page.gd` 的 70 秒三笔短笺，以及 `level_data.gd` 的 6 关单一标准答案静态题库），无法支撑完整独立游戏的跨周时间纵深与全年龄段情感共鸣。M03 的核心任务是建立一套**单调绝对日历驱动、废除资格考核、跨周物理物件强因果接力、且可无损切出 P0 路演切片**的五幕 18 场景商业级剧作引擎。

| 维度 | 旧版原型（v7.4 现状实测） | v8.0 M03 完整叙事架构（目标规格） |
| :--- | :--- | :--- |
| **结构体量** | 3 页固定短笺（`letter_page.gd:11`）+ 6 关静态单句（`level_data.gd:14-57`） | **5 幕 18 主线场景 + 4 幕间空间探索**（一周目 45–75 分钟，多周目 3+ 小时） |
| **时间轴与因果** | 短笺硬编码三时刻（周日/一周后/次日清晨）；6 关无跨日时间流逝 | **严格单调绝对日历（Day 1 → Day 25）**，未发草稿、拒绝/接受带饭均写入现实因果账本 |
| **人群覆盖与分流** | 单一都市青年视角（煮面加蛋/坐三站地铁），无分流 | **共同起点 `N0` → 桌边无标签便签无感路由 `L1–L6 × A–G/M`（64 格确定性表）** |
| **解谜哲学与多解** | `level_data.gd` 每关单一标准解；`JOURNAL_DEFAULTS` 写死回执文本 | **删除与保留等价、实时拖回可逆、静音/反扣/全删/半删均合法**，零打分、废除资格考核 |
| **跨周物件叙事** | 纪念物仅通关弹跳摆入 `SOUVENIR_SLOTS`（`desk_world.gd:16,382`），无状态演进 | **“一顿饭/一碗汤/馄饨与旧便签”物理接力脊柱**，跨 25 天呈现状态变迁与 5 步删除回滚 |
| **伦理与隐私边界** | 无家庭安全开关、无本地 `soul_state.json` 账本 | 内置 `do_not_prompt_reconcile` 硬锁、Tier A–D 零惩罚护栏、`soul_state.json` 三域隔离 |

---

## 2. 五幕 18 场景主线剧作架构与单调绝对日历

### 2.1 三大不可动摇的剧作铁律
1. **三层主题递进与废除资格考核**：围绕「我爱你」推进 **自爱（Act I）→ 被爱（Act II）→ 去爱（Act III）**。保留真实剧情因果（如 Act I 未发消息则 Act II 对方不知情），但**彻底废除“必须先学会爱自己才配被爱”的资格考核**——哪怕玩家在 Act I 选择沉默、反扣熄屏或未删尽自责，Act II 依然会有真实的善意抵达。
2. **克制回甘的 2026 真人口语与无名红光标视角**：隔一层不点破是玩家自己。**无名红光标**作为介入与陪伴位置，前四幕替主角划改草稿、翻看桌边物，直至 `LVL_17` 蓄力落笔成「我」。严禁咨询室腔、强行原生家庭和解、贬低 AI 工具与塑料鸡汤。
3. **跨周四象限与六动词耦合**：18 个场景不再锁死在单张纸面，而是按需流转于 `QUAD_DESK`（主编辑桌）、`QUAD_WINDOW`（雨窗气象）、`QUAD_KITCHEN_CORNER`（冰箱便签与热食角）与 `QUAD_SHELF`（手账抽屉与纪念物架），以 `VERB_STRIKE / REORDER / WEDGE / MARQUEE / CORRAL / IMPRINT` 承载对应心理动作。

### 2.2 全局单调日历与五幕流转脊柱

```mermaid
flowchart LR
    P["Prologue · Day 1-2<br/>LVL_01(N0) + INT_01(N1,N2)"] --> A1["Act I 自爱 · Day 2-8<br/>LVL_02-06(含N3) + INT_02(ECHO)"]
    A1 --> A2["Act II 被爱 · Day 10-17<br/>LVL_07-11(含N4_PRE) + INT_03(SHELF)"]
    A2 --> A3["Act III 去爱 · Day 18-24<br/>LVL_12-16 + INT_04(DAWN)"]
    A3 --> F["Finale & Epilogue · Day 25<br/>LVL_17(落笔成我) → LVL_18(22s剪辑+自由驻足)"]
```

---

## 3. 跨周物理物件接力主脊柱（一顿饭 / 一碗汤 / 馄饨与旧便签）

为彻底消灭“黑屏字幕跳天 + 幻灯片回放”，M03 用一条连续演化的**物理物件接力链**贯穿 Day 1 至 Day 25，所有物件显隐与文案严格受 `actions_done` 与 `confirmed_facts` 约束：

| 日历跨度 | 核心接力物件 (`prop_id`) | 前置因果条件（`StateLedger` 真实校验） | 物件物理态与叙事语义 |
| :--- | :--- | :--- | :--- |
| **Day 1 (`LVL_01`)** | `prop_noodle_bowl` + `prop_chopsticks` | 无前置（所有人完全一致的起点） | 泛冷油花的碗 + 未拆筷。热面则冒微汽；未热则冷油凝固。 |
| **Day 4 (`LVL_04`)** | `prop_thermos_bag`（保温袋） | 仅 `LVL_04(N3)` 真发送接受带饭才写入 `n3_meal_received` | 小林送来的温热食盒/袋（若未接受带饭则桌上只有自煮空锅/外卖袋）。 |
| **Day 6 (`LVL_06`)** | `prop_sticky_note` + `prop_draft_box` | 若玩家于 `LVL_01/LVL_06` 划掉条件句并包/留一份 | 冷冻室第二层：十二只馄饨与一句叮嘱（“老规矩，醋多一点”），保留原划痕方向。 |
| **Day 8 (`INT_02`)** | `prop_sticky_note`（展纸态）/ `prop_thermos_bag` | `confirmed_facts` 含 `frozen_wonton` 或 `n3_meal_received` | **跨周高潮 1**：一周后拉开冰箱旧便签，原方向重现 Day 1 笔迹并落款「上周日的我」。 |
| **Day 11 (`LVL_08`)** | `prop_sticky_note`（消费小票） | 检查 `n3_meal_received` 真值（随删除级联清除） | 收过饭→点小票生成「上次那份我转你」；未收饭或已删记录→自动切「下回各付各的」，**零凭空生债**。 |
| **Day 15 (`LVL_11`)** | `prop_soup_bowl`（洗净带水痕的汤碗） | 承接 Act II 真实互动（含安全开关过滤） | 同一只碗洗净反光，承接「你别等我」与「给我留半碗汤吧 / 先放着」并存。 |
| **Day 18 (`LVL_12`)** | `prop_soup_bowl`（第二只空碗） | 承接前两周 `observed_kindness` | 从一人食转为两人份留位；漏馅的第一只馄饨被轻描淡写为「就当喝汤」。 |
| **Day 25 (`LVL_17`–`LVL_18`)** | 全桌旧物重聚 + `prop_wax_letter`（暖琥珀蜡印） | 严格逐拍读取 `n0_snapshot` 与各幕真实账本 | `LVL_17` 红光标长按 0.8s 落笔成「我」→ `LVL_18` 22 秒匹配剪辑只读真实痕迹，绝不伪造未做动作。 |

---

## 4. 桌边无感分流引擎（`N0` → `L1–L6 × A–G/M`）

1. **零问卷境遇路由（`INT_01` / `N1–N2`）**：在 `LVL_01` 共同起点后，Day 2 的 `QUAD_DESK` 滑出 2–3 张带生活毛边的普通便签（绝不出现“请选择你的年龄/职业”），自然路由到 `L1–L6`：
   - `L1 学业与同伴`（小组汇报/宿舍无灶自动将“带饭”转为“熟食与水果”）
   - `L2 工作与独居`（硬锁无室友/无伴侣，加班取件与独居就医底座）
   - `L3 多重家庭责任`（未明确点选子项时一律使用中性称谓「家里人」）
   - `L4 育儿与持续照护`（`L4_1` 托班幼儿夜醒 / `L4_2` 老人康复照护 / `L4_NEUTRAL`「家里那边」）
   - `L5 退休与关系变化`（`L5_3` 为唯一激活子女事实的入口；未选绝不自动生成子女，杜绝“空巢等孝顺”视角陷阱）
   - `L6 普通生活`（零职业、零婚育预设的纯粹关系线）
2. **双行为心理冲突解析（`LVL_04` `N3` × `LVL_08` `N4_PRE` → 64 格纯函数）**：玩家在面对熟人「小林」带饭邀约与改天提议时，通过划删口语片段或点选眼前物件（待办单→C、小票钱包→D、备忘页签→E、第二双筷→G 等），产生 `(tag_1, tag_2)` 写入 `coping_trace`，解析为单一态 `SINGLE(A–G)`（21 格）或混合态 `MIXED(primary, secondary)`（43 格，由 `M` 态承接双线未完成小事）：
   - **A 过度兜底开心果** / **B 沉默承担顶梁柱** / **C 个人时间反复被占** / **D 怕欠人情与受助羞耻（医疗安全前置）** / **E 受伤退守笔记与 AI（绝不踩 AI）** / **F 边界重建离开消耗（`temporary_spaces` 与 `closed_boundaries` 严格物理隔离）** / **G 渴望参与与被需要尊严（大字日历/纸质挂历双皮肤）** / **M 混合态（直接复用 `N3` 热饭与 Day 6/12 边界事件）**。
3. **安全硬锁与防误伤护栏**：
   - `safety_boundaries: ["do_not_prompt_reconcile"]` 在 `LVL_01` 桌角低调提供开关，开启后 `Act II` 与 `Act III` 渲染前硬过滤全部原生家庭和解词条，自动转向同辈好友或明天的自己。
   - **Tier A–D 零惩罚响应**：静音/不删/点物理动作（Tier A）、具象细节（Tier B）、东亚嘴笨套话（Tier C 接住善意并用物件递梯）、明确否定（Tier D 局部退半步 + 1cm 无羞耻修复台阶），均**不扣分、不锁下一幕**。

---

## 5. 完整五幕 18 场景节拍总表

> **切片标注说明**：`★P0-短笺` = P0 三笔短笺精剪线（3 场景压缩为周日晚 → 一周后 → 次日清晨）；`◆P0-六关` = P0 六关物理机制快速线（6 场景依次解锁 `VERB_STRIKE` → `VERB_IMPRINT`）。

| Node ID (`v6.1` 锚点) | Day / 时段 / 光相 | 象限 & 核心动词 | 核心心理卡点与物理实景 | 合法多解（零失败，须显式提交） | 跨周余波 & 账本写入 | 切片归属 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`LVL_01`** (`N0`) | Day 1 23:47 · `night` | `QUAD_DESK` · `VERB_STRIKE` | 共同起点「第六版，又退回来了。先｜改完第七版，再｜吃饭。」× 凉面与未拆筷 | ①划 `[1]` 留「先吃饭。」②划部分条件 ③保留原句 ④直接热面或反扣熄屏 | 写入 `n0_snapshot` 与 `soul.md` 首条客观事实；桌角低调提供安全开关 | **★P0-短笺①** |
| **`INT_01`** (`N1,N2`) | Day 2 21:05 · `lamp` | `QUAD_WINDOW`, `QUAD_KITCHEN_CORNER` · 空间互动 | 听雨窗天气、看冰箱贴与桌边 2–3 张普通便签，零问卷锚定现实处境 | 任选便签锁定 `L1–L6` 与 `n2_option`；或长按温杯 3s 静音留白 | 写入 `life_pack` 与 `n2_option`；未选 `L5_3/L4_1` 严禁补造子女 | V1.0 主线 |
| **`LVL_02`** (`ACT1`) | Day 2 22:15 · `lamp` | `QUAD_DESK` · `VERB_STRIKE` (`OBS_REGEN`) | 退稿苛责下斩断再生词根「总觉得」 | ①先斩词根留事实 ②保留局部 ③保留原句显式提交 | 真实保留/划删写入 `entries`（废除 `JOURNAL_DEFAULTS`） | **◆P0-六关①** |
| **`LVL_03`** (`ACT1`) | Day 3 21:30 · `lamp` | `QUAD_DESK` · `VERB_REORDER`, `VERB_STRIKE` (`OBS_BOLT`) | 拖「我」越过铁钉「不」重构「不，我值得被爱」 | ①拖越成肯定句 ②留局部退让「我不确定，但值得」③坦然停顿 | 解锁光标 Lv.2；更新桌边纪念物状态 | **◆P0-六关②** |
| **`LVL_04`** (`N3`) | Day 4 20:20 · `night` | `QUAD_DESK`, `QUAD_KITCHEN_CORNER` · `VERB_STRIKE`, `VERB_REORDER` (`OBS_OVERWRITE`) | 熟人小林问「要不要带份饭？」：`不用不用，\|我自己\|能弄。\|你别绕了。` | A–G 划删/物件析出或反扣手机；仅真实发送接受才生成带饭事实 | 写 `coping_trace[0]`；接受则写带 `source_entry_id` 的 `n3_meal_received` | V1.0 主线 |
| **`LVL_05`** (`ACT1`) | Day 5 21:30 · `lamp` | `QUAD_DESK` · `VERB_STRIKE`, `VERB_WEDGE` (`OBS_PARTICLE_BARRIER`) | 破除「但是/只是」单向虚词屏障；桌角是否摆保温袋严格看 `n3_meal_received` | ①破屏障划掉自我否定 ②撑缝楔入「今天」③静音保留（Route_Keep） | 若收过饭则更新 `prop_thermos_bag` 为已食用态 | V1.0 主线 |
| **`LVL_06`** (`ACT1`) | Day 6 23:47 · `lamp` | `QUAD_DESK`, `QUAD_KITCHEN_CORNER` · `VERB_REORDER`, `VERB_IMPRINT`, `VERB_STRIKE` (`OBS_ORIGAMI_FLIP`) | 折纸双面字「懒惰/省电」+ 冲突线 Act I 首道边界 + 冰箱冷冻馄饨便签 | ①翻面重构 ②`F` 线显式 `[免打扰并折叠]` ③留稿不发 | 写入 `closed_boundaries`（仅显式动作）与 `prop_sticky_note` 冻结态 | V1.0 主线 |
| **`INT_02`** (`ECHO`) | Day 8 23:47 · `night` | `QUAD_KITCHEN_CORNER` · `VERB_IMPRINT` | 一周后拉开冰箱折叠便签（十二只馄饨、多放醋） | 下拉展开重现 Day 1 笔迹落款「上周日的我」（未划删则沿筷套边切入） | 激活跨周情感锚点；拉短不惩罚、允许随时重试 | **★P0-短笺②** |
| **`LVL_07`** (`ACT2`) | Day 10 20:15 · `overcast` | `QUAD_DESK` · `VERB_WEDGE` (`OBS_ELASTIC_SEAM`) | 撑开紧咬的「没｜事」楔入句号「。」露出「其实我在等你」 | ①楔入「。」②保留体谅拼入「半碗汤」③静置 3s 留白 | 解锁光标 Lv.3；`observed_kindness` 记录客观善意 | **◆P0-六关③** |
| **`LVL_08`** (`N4_PRE`) | Day 11 20:15 · `dusk` | `QUAD_DESK` · `VERB_MARQUEE`, `VERB_STRIKE` (`OBS_MAGNET_CLING`) | 框选剥离客套 + 小林改天邀约：`行，\|早点睡。\|咱们改天再约。` | ①收过饭→划 `[2]` 拼入「上次那份我转你。」②未收饭→「下回各付各的」③原句逐字保留 | 写 `coping_trace[1]` 锁定 64 格 `route_resolution` | **◆P0-六关④** |
| **`LVL_09`** (`ACT2`) | Day 12 19:50 · `dusk` | `QUAD_DESK`, `QUAD_SHELF` · `VERB_MARQUEE`, `VERB_WEDGE` (`OBS_MAGNET_CLING`, `OBS_PARTICLE_BARRIER`) | 拆解「顺手/客气」认出绕路三站/小票找零的具体善意 | ①框走客套认出善意 ②标「这对我还不算爱」③收进桌角 | `do_not_prompt_reconcile=true` 时 100% 切同辈/邻里 | V1.0 主线 |
| **`LVL_10`** (`ACT2_ALT`) | Day 14 15:20 · `overcast` | `QUAD_WINDOW`, `QUAD_DESK` · `VERB_REORDER`, `VERB_STRIKE` (`OBS_BOLT`, `OBS_OVERWRITE`) | 承接前序硬扛，窗光下读平实小事不靠说教 | ①接住具体小事 ②Tier C 东亚嘴笨递梯 ③沉默收下 | 仅由安全对象承接，绝不替伤害关系找借口 | V1.0 主线 |
| **`LVL_11`** (`ACT2`) | Day 15 20:40 · `lamp` | `QUAD_KITCHEN_CORNER`, `QUAD_DESK` · `VERB_MARQUEE`, `VERB_STRIKE` (`OBS_ORIGAMI_FLIP`, `OBS_REGEN`) | 洗净汤碗 + 晚饭回应：`随便，\|你们先吃，\|我马上到。` / `~~我吃过了~~，你别等我。` | ①划 `[0,2]` 拼入「我想吃土豆丝。」②保留体谅+留半碗汤 ③保留原句 | 写入手账第二栏「有人为我留过一点位置」，更新 `prop_soup_bowl` | V1.0 主线 |
| **`INT_03`** (`SHELF`) | Day 17 18:30 · `dusk` | `QUAD_SHELF` · 空间互动 | 整理陈列架已解锁纪念物，无百分比无分数 | 自由点击纪念物听短事实回声，凝结 Act III 细节词卡 | 每个物件绑定 `bound_entry_id` 支持硬删回滚 | V1.0 主线 |
| **`LVL_12`** (`ACT3`) | Day 18 21:10 · `dusk` | `QUAD_KITCHEN_CORNER`, `QUAD_DESK` · `VERB_CORRAL`, `VERB_REORDER` (`OBS_SHY_FLEE`) | 汤碗旁多出第二只空碗；围捕逃逸词「想你」或拼具体小事 | ①围捕赤诚表达 ②拼具象细节（含蓄与赤诚平权）③折草稿 | 解锁光标 Lv.4；划删语义反转为「给对方留余地」 | V1.0 主线 |
| **`LVL_13`** (`ACT3`) | Day 19 20:30 · `lamp` | `QUAD_DESK` · `VERB_CORRAL`, `VERB_STRIKE` (`OBS_SHY_FLEE`, `OBS_REGEN`) | 划断「算了/好肉麻」，围捕害羞逃逸的「爱」嵌入句子 | ①围捕入句 ②留具体细节 ③保留薄外套不拆穿 | 写入 Act III 核心 `kept_segments` | **◆P0-六关⑤** |
| **`LVL_14`** (`ACT3`) | Day 21 21:15 · `lamp` | `QUAD_DESK` · `VERB_MARQUEE`, `VERB_WEDGE`, `VERB_CORRAL` (`OBS_MAGNET_CLING`, `OBS_ELASTIC_SEAM`) | 划掉过度包办，留出平等低负担邀约「八点下楼散步」 | ①删包办留邀约 ②留冷静陪护 ③折草稿（对方可真实回「我想想」） | Tier D 1cm 修复台阶仅限明确伤害文本触发且不落盘 | V1.0 主线 |
| **`LVL_15`** (`ACT3`) | Day 23 19:00 · `dusk` | `QUAD_DESK` · `VERB_REORDER`, `VERB_IMPRINT` (`OBS_BOLT`, `OBS_ORIGAMI_FLIP`, `OBS_PARTICLE_BARRIER`) | 折纸抉择「多做了一点 / 试了三次」，自主决定暴露多少用心 | ①翻出用心 ②留温和客套 ③反复拖回后显式提交 | 绝不持久化撤回次数、犹豫时长或暴露度 | V1.0 主线 |
| **`LVL_16`** (`ACT3`) | Day 24 22:00 · `lamp` | `QUAD_DESK` · `VERB_STRIKE`, `VERB_IMPRINT` (`OBS_OVERWRITE`, `OBS_SHY_FLEE`) | 去饰留真、三幕实物投影汇聚与终幕落笔前蓄能 | ①删垫话留真心 ②留薄外套 ③安静收好便签 | 为 Day 25 晨光终幕准备真实账本快照 | V1.0 主线 |
| **`INT_04`** (`DAWN`) | Day 24 23:30 · `dusk` | 全四象限 · 空间互动 | 破晓前四象限巡礼本局全部亲手留下的实物与便签 | 自由回看或执行 Commit-Before-Publish 5 步硬删 | 删除任意记忆即同步级联清因果事实与回滚 3D 物件 | V1.0 主线 |
| **`LVL_17`** (`ACT3_CLIMAX`) | Day 25 07:20 · `morning` | `QUAD_DESK` · `VERB_IMPRINT` | 晨光下红光标升至 Lv.5 在「【　】爱你」空格长按 0.8s 落笔成「我」 | ①落笔「我爱你」②诱饵轻柔滑回不惩罚，允克制落款「我在」③反扣留给自己 | 写入第三栏「我也想给谁留一点位置」，触发电影终幕 | **★P0-短笺③ ◆P0-六关⑥** |
| **`LVL_18`** (`N5_FINALE,N5_LINGER`) | Day 25 07:35 · `morning` | 全四象限 · `VERB_IMPRINT` + 空间互动 | 22s 五拍真实账本匹配剪辑 → 温暖房间自由驻足回望《二十五天，留下来的三样东西》 | ①发给某人 ②留给明早的自己（无水印平权）③合上手账硬退出 | 0.8s 暖琥珀蜡印；绝不强塞游戏名进剪贴板 | **★P0-短笺③** |

---

## 6. 上游 / 下游模块精确接口契约

### 6.1 唯一真相源 `user://soul_state.json`（`schema_version: 3`）→ 单向编译 `user://soul.md`
M03 严禁将任何心理侧写、耗时、误触次数写入持久化层，所有场景文案插值与物件显隐仅消费以下三域隔离结构：

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 12,
      "calendar_day": 18,
      "current_node_id": "LVL_12",
      "safety_boundaries": [
        {
          "id": "sb_family",
          "topic": "origin_family",
          "rule": "do_not_prompt_reconcile",
          "enabled": true
        }
      ],
      "story_fact": {
        "life_pack": "L2",
        "n2_option": "L2_1",
        "route_resolution": {
          "mode": "MIXED",
          "primary": "D",
          "secondary": "F"
        },
        "confirmed_facts": [
          {
            "fact_id": "n3_meal_received",
            "source_entry_id": "e_lvl04",
            "day": 4
          }
        ],
        "counterpart_knows": [
          {
            "target": "xiaolin",
            "fact_id": "n3_meal_received",
            "source_entry_id": "e_lvl04",
            "day": 4
          }
        ],
        "temporary_spaces": [],
        "closed_boundaries": []
      },
      "player_action": {
        "n0_snapshot": {
          "source_entry_id": "e_lvl01",
          "heated_noodle": true,
          "opened_chopsticks": true,
          "struck_tokens": [
            1
          ],
          "phone_flipped": false
        },
        "coping_trace": [
          {
            "node_id": "LVL_12",
            "tag": "D",
            "delivery": "sent",
            "source_entry_id": "e_lvl04"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl04",
            "node_id": "LVL_12",
            "act": 1,
            "day": 18,
            "column": "self_care",
            "quadrant": "QUAD_DESK",
            "verb": "VERB_STRIKE",
            "kept_segments": [
              "行，带一份就行，",
              "你别绕了。"
            ],
            "struck_segments": [
              "不用不用，",
              "我自己",
              "能弄。"
            ],
            "bound_prop_id": "prop_sticky_note",
            "delivery_state": "sent",
            "opt_in_reality": false
          }
        ],
        "withdrawn_drafts": [],
        "observed_kindness": [
          {
            "kindness_id": "k_lvl09",
            "source": "xiaolin",
            "fact": "按小票退回零头",
            "source_entry_id": "e_lvl04",
            "day": 12,
            "attitude": "accepted"
          }
        ]
      },
      "room_props": {
        "prop_sticky_note": {
          "state": "unfolded_echo",
          "bound_entry_id": "e_lvl04"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```
> **派生铁律**：是否有子女一律实时由 `n2_option in ("L5_3", "L4_1")` 推导；当某条 `entry_id` 触发 **5 步物理零残留删除**时，`M03` 负责保证关联 `bound_prop_id` 恢复中立基线态且后续场景文案不再回指该事实。

### 6.2 上游/下游模块契约矩阵
- **下游 → M06–M08（物理文字动词与触感仪式系统）**：M03 向 `level_data` / 剧本资源表输出每场景的 `tokens[]`（严格满足 Token 代数规则，保留块 + 实景插入句逐字拼合零漂移）、`verb_id`（`VERB_*`）、`valid_outcomes[]`（均标明 `legal: true` 无惩罚）与 `drag_back_reversible: true`。
- **下游 → M02/M12/M13（3D 空间象限、资产槽位与镜头系统）**：M03 通过 `quadrant`（`QUAD_DESK / WINDOW / KITCHEN_CORNER / SHELF`）、`light_phase`（`night / lamp / overcast / dusk / morning`）与 `room_props` 状态枚举驱动 `desk_world.gd` 镜头平滑切换与 `model_slots.gd` 物件演进。
- **下游 → M09/M18/M20（`soul.md`、伦理护栏与持久化引擎）**：严格执行 `safety_boundaries` 前置过滤与 `Tier A–D` 词表回执；`user://soul.md` 仅由 `user://soul_state.json` 单向编译，保留最近编辑痕迹与客观短句。

---

## 7. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 对比维度 | P0 赛前路演版（3 分钟现场投屏 + 自由试玩） | V1.0 完整正式版（商业级独立游戏） |
| :--- | :--- | :--- |
| **引擎同源性** | 100% 共用同一套 `QUAD_*`、`VERB_*`、`soul_state.json` 与 `PaperDesk.ttf` 渲染管线 | 与 P0 共用同一底层架构，绝不维护两套分叉逻辑 |
| **叙事路径** | **双直达入口**：① **三笔短笺精剪线**（`LVL_01 → INT_02 → LVL_17/LVL_18`，约 75s 交互留足 2 分钟口播）；② **六关快速线**（`LVL_02→LVL_03→LVL_07→LVL_08→LVL_13→LVL_17`）+ 桌边 4 张极简语境便签切换演示 | **全量 5 幕 18 场景 + 4 空间探索幕间**，`L1–L6 × A–G/M` 64 格完整动态路由，Day 1–Day 25 单调跨周因果网 |
| **离线与AI边界** | 100% 确定性离线句库直出，零网络依赖，无 LLM 等待风险 | 按 R-08 保持 P0 与 V1.0 **100% 纯离线确定性通关**（`permissions/internet=false`）；BYOK 联网短回响明确延期至 Post-V1.0 实验插件 |
| **终幕与外带** | 无水印双轨（发给某人 / 留给明早自己）复制/存图 + 「合上手账」硬退出 | 增加 22 秒 5-Beat 动态匹配剪辑 + 多周目图鉴回望 + 多存档槽位 |

---

## 8. 基线核验与可验证验收标准

### 8.1 仓库基线核验事实（需协同下游修正的真实缺口）
1. **跨文档日历口径分歧（已核实）**：`00_CHARTER_AND_CONTEXT.md:62` 要求 `Day 1 / 2–6 / 10–15 / 18–24 / 25` 五幕日历，而 `docs/research/scripts/script_v61_verified_core.json:3-14` 与 `06_out_of_drafts_v61_unified_script.md:20-30` 锁定 `Day 1, 2, 2, 4, 11, 12, 15, 16, 18`（8 节点），`2026-12-26_weipai_master_execution_plan.md:15-17` 短笺使用 `周日/一周后/次日清晨`（Day 1/8/9）。**解法**：V1.0 以本规格书 18 场景单调日历 `[1..25]` 为唯一主干，更新 `script_v61_verified_core.json` 与 `validate_v61_contract.py`；P0 三笔短笺显式标为 Day 1→8→9 精剪压缩切片。
2. **代码底座叙事能力缺口（已核实）**：`unruly_words/scripts/soul_journal.gd:3-43` 仅直接写 `user://soul.md`，缺少 `user://soul_state.json (schema_version: 3)` 与三域隔离；`unruly_words/scripts/level_data.gd:59-66` 仍存在写死的 `JOURNAL_DEFAULTS`，且 `main.gd:825-827,854-855,1606` 直接调用它写入手账；`unruly_words/project.godot:26-30` 当前为 `1280×720` 横屏（`orientation=0`），与 `v6.1` 文档假设的 `720×1280` 竖屏存在差异，文本排版须自适应容器宽度防溢出。

### 8.2 可执行验收标准
- **剧本与状态机静态校验（CI）**：扩展 `validate_v61_contract.py` 至 v8.0 18 场景表，断言：① 18 场景 `day` 严格单调；② 全部短语断点拼接与 `expected` 0 字符漂移；③ 64 格 `(N3, N4_PRE)` 路由 100% 确定性映射；④ 开启 `do_not_prompt_reconcile` 后任意 `L1–L6` 组合下原生家庭和解词条命中数为 `0`。
- **因果与零残留真机/无头验收（Godot `rehearse.gd`）**：跑通 `L2 × M(D,F)` 四种现实对照用例（`{LVL_01热面 vs 划删反扣} × {LVL_04收饭 vs 反扣未发}`），验证 `INT_02/LVL_08` 保温袋与小票台词 100% 一致；随后在手账执行单条删除，断言关联 3D `room_props` 回滚至基线态且磁盘无 `.bak/.tmp` 残留。
- **P0 盲测与双轨外带验收**：关掉声音请 3 名未读剧本试玩者体验 P0 三笔短笺与六关线，确认可独立识别「上周日的我」且无口头提示卡死；终幕点击「留给明早的自己」或「发给某个人」复制，剪贴板仅含净文本且无游戏名/强迫水印。
