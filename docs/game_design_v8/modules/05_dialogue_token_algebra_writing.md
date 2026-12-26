<!-- module_id: M05 | pillar: 核心与叙事 | priority: P0 核心骨架 | status: ISSUES | tags: 文案代数, 语料绑定, 反说教规范, 无障碍大字, 多语言预算 -->

# M05｜互动文本、短语词块代数引擎与反说教写作圣经（v8.0 设计规格书）

> **模块归属**：`M05` · 核心与叙事（`P0 核心骨架`）  
> **适用轨道**：`P0 赛前路演版` / `V1.0 完整正式版` / `全平台通用`  
> **权威基线**：`00_CHARTER_AND_CONTEXT.md`、`script_v61_verified_core.json`、`validate_v61_contract.py`、`v61_70rows_binding_matrix.md`、`real_world_forum_dossier_2024_2026.md`

---

## 一、模块目标与相对旧版（v7.4）的核心跃升

当前 `unruly_words/`（v7.4）的文本层仅由 `level_data.gd`（69 行硬编码 6 关静态词块与写死 `JOURNAL_DEFAULTS`）和 `letter_page.gd`（固定 3 页馄饨短笺）构成。M05 将其重构为**商业级独立游戏水准的「纯数据驱动短语代数叙事引擎」**：

| 对比维度 | v7.4 原型现状（已实测代码） | v8.0 M05 目标规格 |
| :--- | :--- | :--- |
| **叙事体量与分流** | 单线 6 关静态青年题库，无年龄/境遇差异 | **5 幕 18 主线关（`LVL_01`–`LVL_18`）+ 4 空间幕间（`INT_01`–`INT_04`）**，正交路由 `L1–L6`（生活包）× `A–G / M`（心理冲突包） |
| **交互解构与容错** | 每关仅 1 个标准物理答案；无反向拖回；无静音合法出口 | **四态合法多解**（全删 / 半删+拼入 / 保留 / 静音反扣），`VERB_STRIKE` 支持松手前实时向左反向拖回；零好坏评分 |
| **文本拼接引擎** | `main.gd` 直接拼装写死词块字符串，无语义校验 | **严格 Token Algebra 引擎**：任何保留子集 + 实景词卡插入由 Python 自动化校验零语法漂移、零悬空标点 |
| **手账真值与隐私** | `main.gd:824-828, 854` 写入写死的 `JOURNAL_DEFAULTS` | 仅记录玩家真实编辑的 `kept_segments / struck_segments / evidence_refs` 至 `user://soul_state.json` (`schema_version: 3`)，单向编译 `user://soul.md` |
| **社会实证与适老化** | 无调研索引；`subset_wordshop_font.py` 仅扫描 `*.gd` | 70 条飞书原声 + 40 篇论坛语料全量结构化绑定；内置长辈 `1.35×` 大字口吻与多语言字长预算；`subset_wordshop_font.py` 联扫 JSON |

---

## 二、短语分词与语义拼接代数引擎（Token Algebra）

### 1. 数据结构定义（`TokenScene` 与 `OutcomeRule`）

每个可编辑互动场景在 JSON 中严格定义为一条 `TokenScene`，与 `script_v61_verified_core.json` 保持向后兼容并扩展 v8.0 物理动词字段：

```json
{
  "phrase_scene_id": "LVL_04_N3_MEAL_OFFER",
  "node_id": "LVL_04",
  "act": 1,
  "v61_anchor": "N3",
  "day": 4,
  "quadrant": "QUAD_KITCHEN_CORNER",
  "verbs": [
    "VERB_STRIKE",
    "VERB_REORDER"
  ],
  "tokens": [
    "不用不用，",
    "我自己",
    "能弄。",
    "你别绕了。"
  ],
  "token_flags": [
    {
      "idx": 0,
      "role": "buffer_polite",
      "strikeable": true,
      "bolted": false
    },
    {
      "idx": 1,
      "role": "self_carry",
      "strikeable": true,
      "bolted": false
    },
    {
      "idx": 2,
      "role": "self_carry",
      "strikeable": true,
      "bolted": false
    },
    {
      "idx": 3,
      "role": "care_anchor",
      "strikeable": true,
      "bolted": false
    }
  ],
  "evidence_cards": [
    {
      "card_id": "ev_receipt",
      "prop_ref": "prop_thermos_bag",
      "insert_text": "那你把小票发我，我现转你。",
      "route_tag": "D",
      "reconcile_safe": true
    },
    {
      "card_id": "ev_accept",
      "prop_ref": "prop_thermos_bag",
      "insert_text": "行，带一份就行，",
      "route_tag": "D",
      "reconcile_safe": true
    },
    {
      "card_id": "ev_cup",
      "prop_ref": "prop_mug_warm",
      "insert_text": "要不一起吃？我做个菜，",
      "route_tag": "G",
      "reconcile_safe": true
    }
  ],
  "valid_outcomes": [
    {
      "name": "N3_D_pay_now",
      "state_type": "FULL_STRIKE",
      "kept_indices": [],
      "insert_pos": 0,
      "insert_text": "那你把小票发我，我现转你。",
      "expected": "那你把小票发我，我现转你。",
      "delivery": "sent",
      "tag": "D"
    },
    {
      "name": "N3_D_half_accept",
      "state_type": "HALF_STRIKE",
      "kept_indices": [
        3
      ],
      "insert_pos": 0,
      "insert_text": "行，带一份就行，",
      "expected": "行，带一份就行，你别绕了。",
      "delivery": "sent",
      "tag": "D"
    },
    {
      "name": "N3_B_self_carry",
      "state_type": "FULL_KEEP",
      "kept_indices": [
        0,
        1,
        2,
        3
      ],
      "insert_pos": null,
      "insert_text": "",
      "expected": "不用不用，我自己能弄。你别绕了。",
      "delivery": "sent",
      "tag": "B"
    },
    {
      "name": "N3_SILENCE_FOLD",
      "state_type": "SILENCE",
      "kept_indices": [
        0,
        1,
        2,
        3
      ],
      "insert_pos": null,
      "insert_text": "",
      "expected": "",
      "delivery": "withdrawn",
      "tag": "NONE"
    }
  ],
  "corpus_refs": [
    "FR_25",
    "FR_31",
    "FORUM_D1"
  ],
  "reconcile_safe": true,
  "fallback_variant_id": "LVL_04_N3_MEAL_OFFER"
}
```

### 2. 确定性拼接代数与 6 条 Python 硬不变量

设场景基础词块向量为 `T = [t_0, t_1, ..., t_{n-1}]`，玩家操作产生四元组 `(K_idx, p_ins, s_ins, delivery)`，其中 `K_idx` 为保留索引有序列表（`VERB_REORDER` 允许换序），`p_ins` 取 `null` 或 `0..len(K_idx)`，`delivery` 属于 `{sent, withdrawn, heated_only, muted_and_folded, soul_saved}`：

```text
K = [T[i] for i in K_idx]
Build(T, K_idx, p_ins, s_ins, delivery):
  if delivery not in ("sent", "soul_saved"):
      return ""
  if p_ins is None:
      return "".join(K)
  return "".join(K[:p_ins]) + s_ins + "".join(K[p_ins:])
```

扩展版 `validate_v8_token_algebra.py`（继承 `validate_v61_contract.py`）必须对全库执行以下 **6 项自动化校验**：

1. **逐字无漂移（Exact Verbatim Match）**：对每条 `valid_outcomes`，`Build(...) == expected` 必须严格成立（允许 `SILENCE` 态下 `delivery in ("withdrawn", "heated_only", "muted_and_folded")` 时 `expected == ""`）。
2. **索引与边界合法性**：`0 <= i < len(T)`；当 `insert_pos != null` 时，`0 <= p_ins <= len(K_idx)`。
3. **标点与粘连卫生（Zero Dangling Punctuation）**：成句首字符禁止为 `，。、；：！？`；禁止出现连续双标点（`，，`/`。。`/`，。`/`。，`）；非悬停省略号句末须有合法终结标点（`。`/`？`/`！`），`VERB_WEDGE` 楔入 `。` 后必须截断后续从句或使其独立成句。
4. **四态完备性（4-State Completeness）**：18 个主线场景每个必须至少包含 `FULL_STRIKE`、`HALF_STRIKE`、`FULL_KEEP`、`SILENCE` 四类 `state_type` 各 1 条，严禁把任一态标记为失败或扣分。
5. **因果与称谓隔离守卫**：
   - `child_confirmed := (n2_option in ["L5_3", "L4_1"])`，未确认前不得出现“孩子/儿子/女儿/接送娃”；
   - 运行时目标性别未确认时禁止输出排他性“她/他”；
   - `reconcile_safe == false` 的条目禁止在 `do_not_prompt_reconcile == true` 时被检索；
   - 未写入 `n3_meal_received` 前禁止出现“保温袋/上次那份/38.6”。
6. **字形子集覆盖校验**：扫描全部 `data/dialogue/*.json` 中的非 ASCII 字符集 `C_json`，校验 `C_json <= cmap(PaperDesk.ttf)`。

---

## 三、18 个主线场景示范矩阵（词块断点 `|` × 四态真实结果）

> **双轨统一映射（由 `02_CANONICAL_CONTRACTS_v8.json` 唯一生成）**：序幕（`LVL_01` + `INT_01`）→ 幕 1·自爱（`LVL_02`–`LVL_06` + `INT_02`）→ 幕 2·被爱（`LVL_07`–`LVL_11` + `INT_03`）→ 幕 3·去爱（`LVL_12`–`LVL_16` + `INT_04`）→ 终幕（`LVL_17`–`LVL_18`）。全部 18 场景 × 3 文本态共 **54 条用例** 均由 `validate_v8_design.py` Check 3 全量实跑零漂移。

| 节点 ID (`v6.1` 锚点) | 幕次 / 日历 / 象限 / 动词 | 示范原句与词块断点（`\|`） | ① 全删（`FULL_STRIKE`） | ② 半删/重组（`HALF_STRIKE`） | ③ 保留原文（`FULL_KEEP` 逐字不变） | ④ 静音 / 反扣 / 物理行动（`SILENCE`） |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`LVL_01`** (`N0`) | 序幕 · Day 1 23:47 · `QUAD_DESK` · `VERB_STRIKE` | `先\|改完第七版，再\|吃饭。` | 划 `[1]`：`先吃饭。` | 划 `[1]` + 位置 `1` 拼 `热好面再`：`先热好面再吃饭。` | 保留原句：`先改完第七版，再吃饭。` | 不碰纸面直接热面拆筷（heated_only）或反扣熄屏（withdrawn），平和推进不罚 |
| **`LVL_02`** (`ACT1`) | 幕 1 · Day 2 22:15 · `QUAD_DESK` · `VERB_STRIKE` | `总觉得\|今天\|什么都没做好。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `今天至少把那页改完了。`：`今天至少把那页改完了。` | 划 `[0]`：`今天什么都没做好。` | 保留原句：`总觉得今天什么都没做好。` | 长按温水杯 3 秒退暗红点，便签折进桌角（Route_Keep 平和留白） |
| **`LVL_03`** (`ACT1`) | 幕 1 · Day 3 21:30 · `QUAD_DESK` · `VERB_REORDER, VERB_STRIKE` | `我\|不\|值得\|被好好对待。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `先把这顿饭吃踏实。`：`先把这顿饭吃踏实。` | 重排 `[1, 0, 2, 3]` + 位置 `1` 拼 `，`：`不，我值得被好好对待。` | 保留原句：`我不值得被好好对待。` | 合上草稿本只留台灯亮着（Route_Keep 坦然停顿，绝不扣分） |
| **`LVL_04`** (`N3`) | 幕 1 · Day 4 20:20 · `QUAD_DESK+QUAD_KITCHEN_CORNER` · `VERB_STRIKE, VERB_REORDER` | `不用不用，\|我自己\|能弄。\|你别绕了。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `那你把小票发我，我现转你。`：`那你把小票发我，我现转你。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `行，带一份就行，`：`行，带一份就行，你别绕了。` | 保留原句：`不用不用，我自己能弄。你别绕了。` | 反扣手机只记备忘，不写入 n3_meal_received（Route_Keep 无惩罚） |
| **`LVL_05`** (`ACT1`) | 幕 1 · Day 5 21:30 · `QUAD_DESK` · `VERB_STRIKE, VERB_WEDGE` | `但是，\|我今晚\|好像\|没资格\|先休息。` | 划 `[0, 2, 3]`：`我今晚先休息。` | 划 `[0, 2, 3]` + 位置 `1` 拼 `只是今天想`：`我今晚只是今天想先休息。` | 保留原句：`但是，我今晚好像没资格先休息。` | 保留原句静音确认，合上电脑先吃晚饭（Tier A 平和留白） |
| **`LVL_06`** (`ACT1`) | 幕 1 · Day 6 23:47 · `QUAD_DESK+QUAD_KITCHEN_CORNER` · `VERB_REORDER, VERB_IMPRINT, VERB_STRIKE` | `算了不累，\|我太懒了，\|有空再帮我看就行。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `七点到七点半交给你，我先吃饭。`：`七点到七点半交给你，我先吃饭。` | 划 `[0, 1]` + 位置 `0` 拼 `我需要省电休息，`：`我需要省电休息，有空再帮我看就行。` | 保留原句：`算了不累，我太懒了，有空再帮我看就行。` | F 线显式点击 [免打扰并折叠]，或冰箱冷冻室自留十二只馄饨便签 |
| **`LVL_07`** (`ACT2`) | 幕 2 · Day 10 20:15 · `QUAD_DESK` · `VERB_WEDGE` | `没\|事\|，\|反正\|也没什么要紧的。` | 划 `[0, 1, 2, 3, 4]` + 位置 `0` 拼 `其实，我在等你。`：`其实，我在等你。` | 划 `[2, 3, 4]` + 位置 `2` 拼 `。那张猫图糊得挺可爱。`：`没事。那张猫图糊得挺可爱。` | 保留原句：`没事，反正也没什么要紧的。` | 保留原句克制体面，轻点窗边糊猫照收进手账（Route_Keep，绝不触发惩罚或防备句） |
| **`LVL_08`** (`N4_PRE`) | 幕 2 · Day 11 20:15 · `QUAD_DESK` · `VERB_MARQUEE, VERB_STRIKE` | `不用麻烦了，\|行，\|早点睡。\|咱们改天再约。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `要不要下楼站会儿？`：`要不要下楼站会儿？` | 划 `[0, 3]` + 位置 `2` 拼 `上次那份我转你。`：`行，早点睡。上次那份我转你。` | 保留原句：`不用麻烦了，行，早点睡。咱们改天再约。` | 框走客套后收下「早点睡」，手机扣回桌面（按 n3_meal_received 锁定 64 格路由） |
| **`LVL_09`** (`ACT2`) | 幕 2 · Day 12 19:50 · `QUAD_DESK+QUAD_SHELF` · `VERB_MARQUEE, VERB_WEDGE` | `麻烦你跑一趟，\|顺手买的\|多转点凑个整，\|算请喝水。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `转你了，按小票。`：`转你了，按小票。` | 划 `[1, 2, 3]` + 位置 `1` 拼 `按小票转你了。`：`麻烦你跑一趟，按小票转你了。` | 保留原句：`麻烦你跑一趟，顺手买的多转点凑个整，算请喝水。` | 把小票压在杯垫下收好，或标注「这对我还不算爱」（do_not_prompt_reconcile 全切同辈） |
| **`LVL_10`** (`ACT2_ALT`) | 幕 2 · Day 14 15:20 · `QUAD_WINDOW+QUAD_DESK` · `VERB_REORDER, VERB_STRIKE` | `不用\|刻意\|照顾我，\|我自己看着办就行。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `这光线下挺舒服的，这盆根怎么发紧？`：`这光线下挺舒服的，这盆根怎么发紧？` | 划 `[1, 3]` + 位置 `2` 拼 `水位线你看这样行吗？`：`不用照顾我，水位线你看这样行吗？` | 保留原句：`不用刻意照顾我，我自己看着办就行。` | 把遮光帘拉半格安静看绿植新芽，或走 Tier C 东亚嘴笨递梯 |
| **`LVL_11`** (`ACT2`) | 幕 2 · Day 15 20:40 · `QUAD_KITCHEN_CORNER+QUAD_DESK` · `VERB_MARQUEE, VERB_STRIKE` | `随便，\|你们先吃，\|我马上到。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `土豆丝吧，我十分钟到。`：`土豆丝吧，我十分钟到。` | 划 `[0, 2]` + 位置 `1` 拼 `我想吃土豆丝。`：`你们先吃，我想吃土豆丝。` | 保留原句：`随便，你们先吃，我马上到。` | 桌上汤碗轻点两下收下心意，暂不打字（写入手账第二栏） |
| **`LVL_12`** (`ACT3`) | 幕 3 · Day 18 21:10 · `QUAD_KITCHEN_CORNER+QUAD_DESK` · `VERB_CORRAL, VERB_REORDER` | `没啥事，\|就是\|随口\|问一句。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `多包了一盒馄饨，下楼拿点？`：`多包了一盒馄饨，下楼拿点？` | 划 `[0, 2]` + 位置 `1` 拼 `想你，`：`就是想你，问一句。` | 保留原句：`没啥事，就是随口问一句。` | 把第二只空碗安静摆在桌角，含蓄与赤诚 100% 平权 |
| **`LVL_13`** (`ACT3`) | 幕 3 · Day 19 20:30 · `QUAD_DESK` · `VERB_CORRAL, VERB_STRIKE` | `算了，\|好肉麻，\|我很\|【　】\|你，\|今天忙着不用回。` | 划 `[0, 1, 2, 3, 4]`：`今天忙着不用回。` | 划 `[0, 1, 3]` + 位置 `1` 拼 `爱`：`我很爱你，今天忙着不用回。` | 保留原句：`算了，好肉麻，我很【　】你，今天忙着不用回。` | 只折好便签放进手账夹层，不强行发送（withdrawn_drafts status=folded） |
| **`LVL_14`** (`ACT3`) | 幕 3 · Day 21 21:15 · `QUAD_DESK` · `VERB_MARQUEE, VERB_WEDGE, VERB_CORRAL` | `我马上过去，\|你从头跟我说一遍，\|我帮你解决。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `我八点下楼散步，一起吗？不想说话就走两圈。`：`我八点下楼散步，一起吗？不想说话就走两圈。` | 划 `[1, 2]` + 位置 `1` 拼 `坐十分钟就走，不用招呼。`：`我马上过去，坐十分钟就走，不用招呼。` | 保留原句：`我马上过去，你从头跟我说一遍，我帮你解决。` | 留灯不催促或折入草稿；仅明确伤害输入才触发 RAM-only Tier D 1cm 台阶 |
| **`LVL_15`** (`ACT3`) | 幕 3 · Day 23 19:00 · `QUAD_DESK` · `VERB_REORDER, VERB_IMPRINT` | `上回你收拾到挺晚，\|这次我来吧，\|账也一块儿算了。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `饭热上了。二四六七点换我，你先吃。`：`饭热上了。二四六七点换我，你先吃。` | 划 `[1, 2]` + 位置 `1` 拼 `明早换我来，你多睡半小时。`：`上回你收拾到挺晚，明早换我来，你多睡半小时。` | 保留原句：`上回你收拾到挺晚，这次我来吧，账也一块儿算了。` | 把洗净汤碗倒扣晾干，留无字便签贴门上（绝不记撤回次数） |
| **`LVL_16`** (`ACT3`) | 幕 3 · Day 24 22:00 · `QUAD_DESK` · `VERB_STRIKE, VERB_IMPRINT` | `我上次也是这么熬的，\|要不先来我这住两天，\|周末我陪你搬。` | 划 `[0, 1, 2]` + 位置 `0` 拼 `决定搬家那天喊我，我帮你扛箱子，不急。`：`决定搬家那天喊我，我帮你扛箱子，不急。` | 划 `[1, 2]` + 位置 `1` 拼 `水位线标图里了，你先试试。`：`我上次也是这么熬的，水位线标图里了，你先试试。` | 保留原句：`我上次也是这么熬的，要不先来我这住两天，周末我陪你搬。` | 盖好记号笔放回架上，留白不越界干预，完成终幕蓄能 |
| **`LVL_17`** (`ACT3_CLIMAX`) | 终幕 · Day 25 07:20 · `QUAD_DESK` · `VERB_IMPRINT` | `以后\|改天\|大家\|【　】\|爱你。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `我`：`我爱你。` | 划 `[0, 1, 2, 3, 4]` + 位置 `0` 拼 `我在。`：`我在。` | 保留原句：`以后改天大家【　】爱你。` | 诱饵词遇空格轻柔滑回不惩罚；亦允反扣或直接合上手账（全部平权入终幕） |
| **`LVL_18`** (`N5_FINALE,N5_LINGER`) | 终幕 · Day 25 07:35 · `QUAD_DESK+QUAD_WINDOW+QUAD_KITCHEN_CORNER+QUAD_SHELF` · `VERB_IMPRINT` | `这几周的字，\|我\|留在\|这里。` | 划 `[0, 1, 2, 3]` + 位置 `0` 拼 `明天也记得先吃饭。`：`明天也记得先吃饭。` | 划 `[0]`：`我留在这里。` | 保留原句：`这几周的字，我留在这里。` | 22s 匹配剪辑后自由驻足四象限，支持无水印双轨外带、单条硬删或「合上手账」硬退出 |

> 注：4 个空间幕间（`INT_01`–`INT_04`）以空间探索与实物互动为主，详见 M03、M07 与 `02_CANONICAL_CONTRACTS_v8.json`。

---

## 四、「反咨询室腔、反塑料鸡汤、反答案纸」写作圣经与 2026 口语规范

### 1. 三类绝对禁区黑名单（编译期 Lint 扫描）

| 禁区类别 | 禁用黑名单词表（例词） | 为什么让真实玩家出戏（实证来源） | 2026 真实中文口语替换口径 |
| :--- | :--- | :--- | :--- |
| **1. 心理咨询室腔** | `内在小孩`、`课题分离`、`安全依恋`、`允许自己脆弱`、`不被打断的自我时间`、`情感边界感建立`、`情绪价值`、`能量场` | Steam `Wanderstop` / `Solo` 差评实证：玩家反感被设计师“按头做心理治疗” | 用物理动作代替概念：`七点到七点半交给你，我先把这碗吃了` / `不想说也行` |
| **2. 塑料鸡汤与网络空话** | `你已经很棒了`、`一切都会好起来的`、`宇宙会偏爱你`、`加油你最棒`、`爱自己是终身浪漫`、`宝贝辛苦了` | 飞书 Row 44 / 48：AI 味模板奉承与无锚点夸奖直接摧毁信任感 | 用带毛边实景事实代替：`先把面热了，没跟谁解释` / `这盆根细，先少浇点水` |
| **3. 答案纸 / 反派降智** | 原句写成 `你肯定弄不好`、`我什么都不配`、`别念叨了`、`听我的准没错`、`就当可怜我` | 让玩家一眼看出“设计者要我删这句”，丧失斟酌与反向拖回的张力 | **原句必须自带让人舍不得删的善意、体谅或自我保护壳**（例：`上回你收拾到挺晚，这次我来吧，账也一块儿算了`） |

### 2. 2026 真实中文口语 5 条句法铁律

1. **短句碎行、主语自然省略**：单句气泡原则 ≤ 18 汉字，允许“行，回头说。”“嗯，我看着呢。”收口，禁止书面长定语从句。
2. **用具体生活名词替代抽象情绪词**：不说“感到深深的孤立与无助”，写“医院单子要填紧急联系人，翻了两百个微信”。
3. **保留东亚日常毛边与克制**：允许对方晚回、笨拙、没接到梗（Row 45），严禁安排情景剧式热心邻居（Toutiao 500 社区调研实证）。
4. **称谓与性别零越权**：未通过 `N2` 显式确认前，一律使用中性称呼（`家里人` / `家里那边` / `小林`）；禁止在 `L2` 独居线出现室友，禁止在 `L5` 默认有子女。
5. **四档本地防误伤护栏文案口径（零 LLM 确定性词表）**：
   - **Tier A（静音/在场）**：零打字或 `嗯/哦/好` → 安静接住，不追问（`行，放着吧。`）。
   - **Tier B（具象轻推）**：提及桌面实景 → 轻承接并入账（`面热好了，先吃口热的。`）。
   - **Tier C（东亚嘴笨套话）**：命中 `加油/会好的/别想太多/坚强/向前看` → 先接善意+诚实体感+物件递梯（`知道你想让我好受点。这会儿脑子停不下来，先换杯温水？`），绝不批斗说教。
   - **Tier D（明确伤害/煤气灯）**：仅命中 `别矫情/太脆弱/为你好/你就忍忍` → 局部退半步并给 1cm 零羞耻修复台阶（`我先缓口气，把水杯放旁边。`），绝不扣分锁幕。

---

## 五、70 条飞书调研 + 40 篇论坛语料结构化绑定管线

通过 `corpus_refs` 字段实现“一手田野证据 → 三层游戏文本资产”的可审计映射，并严格执行 `v61_70rows_binding_matrix.md` 的视角纠偏：

1. **台词池（`dialogue_pool`）**：按 8 大主题簇映射至 `(L1–L6, A–G, Act)` 槽位。
   - **视角纠偏硬规则**：`Row 59–62`（原为子女观察/哄老人视角）进 `L5/G` 必须改写为长辈第一人称主体感（拒绝“坐等子女问吃了吗就泪崩”，改为周三花市/换盆实打实请教）；`Row 68`（嫌花不实在退货后反思）直接保留为真实长辈第一人称锚点；`Row 69` 剥离旁观腔；`Row 70`（回应真空）**禁止进入任何台词**，仅作为餐桌冷蓝屏光视觉基调。
   - **四大硬铁律**：`Row 28` 医疗安全前置完成才碰受助羞耻；`Row 12–14 / 40–50` 绝不踩 AI 树洞；`Row 64 / 66 / 67` 离开消耗关系明确归入 Act 1 爱自己且绝不强行和解；`Row 34` 独居不凭空生热心邻居。
2. **桌边便签池（`sticky_note_pool`）**：挂载于 `QUAD_KITCHEN_CORNER` 冰箱门与 `QUAD_DESK` 边缘，每张限 10–24 汉字，携带 `reconcile_safe: bool`、`life_pack`、`act_min` 三个索引键，支撑 N1/N2 无感分流与幕间探索。
3. **手账回响（`soul_entries`）**：写入 `user://soul_state.json` 后单向编译为 `user://soul.md`。**每条限 8–15 汉字中性客观事实**（如 `先把面热了，没跟谁解释。`、`按小票转了 38.6。`），严禁写入 `你真棒`、`克服了内耗` 等迎合/侧写话术。

---

## 六、长辈大字口吻与多语言本地化字长预算

### 1. 长辈大字与口吻规范（`elder_large_type: true`）

- **排印规格**：全局 UI 与 2D 便签字号缩放 **`1.35×`**（`1280×720` 横屏基准下正文最小 `24px → 32px`（移动端横屏安全区等比适配），行高 `1.45×`）；`1280×720` 3D 词块 `font_px` 按字数动态降阶但下限锁死等价可读像素（单块最多 4–5 字，超长短句自动拆为相邻双块）。
- **去黑话口吻词典**：长辈皮肤（纸质挂历/大字记事本）自动替换现代网络黑话：`内耗 → 心里堵/犯琢磨`、`社恐 → 不爱凑热闹`、`搭子 → 一块儿搭伴的`、`KPI/返工 → 瞎折腾/重来一遍`；语气保留务实干脆、不装可怜。

### 2. 多语言本地化字长与热区预算（`zh-CN` / `zh-TW` / `en-US（Post-V1.0）` / `ja-JP（Post-V1.0）`）

| 文本容器 | 绑定物理动词 / UI | `zh-CN` / `zh-TW` 上限 | `en-US（Post-V1.0）` 预算（1.7× 膨胀） | `ja-JP（Post-V1.0）` 预算（1.15×） | 布局防溢出硬约束 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **单个可划/可拖词块** | `VERB_STRIKE` / `REORDER` | **2–8 汉字**（建议 ≤ 6） | **1–3 词（≤ 18 chars）** | **2–9 文字** | 热区四周外扩 `+16px`（最小 `48×48dp`），超宽自动折 2 行 |
| **字缝楔入位** | `VERB_WEDGE` | **1 标点**（`。` / `，`） | **1 token**（`.` / `,` / `—`） | **1 句読点** | 撑开动画固定提供 `>= 5s` 缓合安全窗 |
| **实景拼入短词卡** | `evidence_cards` | **6–18 汉字** | **≤ 42 chars** | **8–22 文字** | 卡片高度自适应 2 行，禁硬截断省略号 |
| **手账回响单条** | `soul_entries.line` | **8–15 汉字** | **≤ 36 chars** | **10–18 文字** | 单行显示不换行；超长禁止写入校验器 |
| **Tier C/D 护栏气泡** | 顶部轻提示框 | **≤ 28 汉字** | **≤ 68 chars** | **≤ 34 文字** | 固定最多 2 行，居中防遮挡 3D 书桌核心操作区 |

---

## 七、模块上下游接口契约（Interfaces）

### 上游输入（Inputs Consumed by M05）
- **`M01/M02` 叙事路由与因果账本**：接收 `user://soul_state.json`（`schema_version: 3`）中的 `current_node`、`life_pack`（`L1–L6`）、`n2_option`（推导 `child_confirmed`）、`route_resolution`（`SINGLE(A..G)` 或 `MIXED(tag1, tag2)`）、`actions_done`（如 `n3_meal_received`）、`closed_boundaries` 与 `safety_boundaries`（`do_not_prompt_reconcile`）。
- **`M04` 空间四象限与实景物件状态**：接收 `QUAD_DESK / QUAD_WINDOW / QUAD_KITCHEN_CORNER / QUAD_SHELF` 交互事件及 `prop_id` 证据激活态（决定哪些 `evidence_cards` 可从桌面析出）。
- **`M06/M07` 物理文字引擎交互状态**：接收 `VERB_STRIKE`（划删与反向拖回预览态）、`VERB_REORDER`、`VERB_WEDGE`、`VERB_MARQUEE`、`VERB_CORRAL`、`VERB_IMPRINT` 的实时结果索引。

### 下游输出（Outputs Produced by M05）
- **向 `M06/M07` 物理文字编辑器输出**：标准化 `TokenScene` JSON（含 `tokens[]`、`token_flags[]`、`evidence_cards[]`、`valid_outcomes[]`、`max_display_width`），支持 3D 词块与 2D 横屏短笺纸面双模式渲染。
- **向 `M02/M12` `soul.md` 与手账模块输出**：提交玩家真实完成的 `{line_id, kept_segments, struck_segments, evidence_refs, delivery, soul_line}`，并绑定 `bound_entry_id` 以支持 5 步物理零残留硬删回滚。
- **向 `M10/M11` 终幕与双轨外带输出**：输出第 25 天无水印平权便签文本（`to_someone` / `to_tomorrow_self`），以及基于 `n0_snapshot` 真实状态选择的终幕文字残痕。
- **向 `M21/M24` 字体与本地化管线输出**：提供 `tools/subset_wordshop_font.py` 全量 JSON 扫描输入清单与 `validate_v8_token_algebra.py` CI 校验门禁。

---

## 八、P0 赛前路演版 vs V1.0 完整正式版范围切分

| 切分项 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（Full Indie Release） |
| :--- | :--- | :--- |
| **场景与句库覆盖** | **6 关高光切片**（`LVL_02, LVL_03, LVL_07, LVL_08, LVL_13, LVL_17`）+ 4 张无标签便签切换 `L1/L2 × A/D`、`L3/L4 × B/C`、`L2/L6 × E/F`、`L5 × G` | **全部 22 节点（`LVL_01`–`LVL_18` + `INT_01`–`INT_04`）** + `L1–L6 × A–G/M` 64 格全量分支包 |
| **核心代数与手账** | 废除 `JOURNAL_DEFAULTS` 写死文本；接入 `TokenScene` JSON 与实时可逆 `VERB_STRIKE`；支持 `do_not_prompt_reconcile` 硬锁 | 完整 `user://soul_state.json` (`schema_version: 3`) + 5 步物理硬删 + 跨周物件因果双向校验 |
| **适老化与本地化** | `zh-CN` 单语完整跑通；`subset_wordshop_font.py` 扩展扫描 JSON 保证零缺字 | 开启长辈 `1.35×` 大字去黑话版 + `zh-CN` / `zh-TW` 中文双体全覆盖（`en-US` / `ja-JP` 明确延期至 Post-V1.0） 本地化字长压测通关 |
| **自动化验证** | 扩展 `validate_v61_contract.py` 验证 6 关 × 4 语境包四态零漂移 | 全 18 场景 × 64 路由矩阵 CI 全绿 + 16 名跨年龄受试者两轮分层真机盲测（与 M24/M25 统一） |

---

## 九、可验证验收标准（实测现状 vs 待实现目标）

1. **代数校验零漂移**：
   - *实测现状*：`python3 docs/research/scripts/validate_v61_contract.py` 已实跑通过 `31/31` 短语代数、单调日历、`64` 格路由与 `70/70` 访谈覆盖（退出码 `0`）。
   - *待实现目标*：扩展 `validate_v8_token_algebra.py` 覆盖 `LVL_01`–`LVL_18` 全部 `>= 72` 条四态用例（18 × 4），实现 **0 语法漂移、0 标点粘连、0 因果越权**。
2. **反说教与安全开关自动化审计**：
   - *待实现目标*：静态扫描全部 JSON 句库，黑名单禁用词命中数为 `0`；当 `do_not_prompt_reconcile == true` 时，幕 2 与幕 3 检索出的原生家庭和解词条数为 `0`。
3. **手账真值与字体零缺字验证**：
   - *实测现状*：`unruly_words/scripts/main.gd:824-828, 854` 仍硬编码 `LevelData.JOURNAL_DEFAULTS`，`tools/subset_wordshop_font.py:8` 仅扫描 `*.gd`。
   - *待实现目标*：修改台词并重建 `PaperDesk.ttf` 后，Godot 跑通 `LVL_01`–`LVL_18` 实机回放（`rehearse.gd`），`user://soul.md` 100% 反映玩家真实保留/划删结果，中文缺失字形（tofu）数为 `0`。
---

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **三例短语代数可达性实测修正（关闭 Codex MAJOR-01）**：以下 3 个核心场景全部由 [validate_v8_design.py](../validate_v8_design.py) 实测 100% 逐字可达：
   - **`LVL_04`（`N3` · 小林问带饭）**：词块 `["不用不用，", "我自己", "能弄。", "你别绕了。"]`
     - 半删接受：删 `[0, 1, 2]` + 于位置 `0` 插入 `"行，带一份就行，"` → **`"行，带一份就行，你别绕了。"`**
     - 全保留（`FULL_KEEP`）：删 `[]` → **`"不用不用，我自己能弄。你别绕了。"`**（逐字不变）
   - **`LVL_08`（`N4_PRE` · 小林改天邀约）**：词块 `["行，", "早点睡。", "咱们改天再约。"]`
     - 全保留（`FULL_KEEP`）：删 `[]` → **`"行，早点睡。咱们改天再约。"`**（绝不改写原句）
     - 半删回暖（仅当 `n3_meal_received` 事实存活）：删 `[2]` + 于位置 `2` 插入 `"上次那份我转你。"` → **`"行，早点睡。上次那份我转你。"`**
   - **`LVL_11`（`ACT2` · 晚饭回应）**：词块 `["随便，", "你们先吃，", "我马上到。"]`
     - 半删选菜：删 `[0, 2]` + 于位置 `1` 插入 `"我想吃土豆丝。"` → **`"你们先吃，我想吃土豆丝。"`**
     - 全保留（`FULL_KEEP`）：删 `[]` → **`"随便，你们先吃，我马上到。"`**
2. **开场首景与多语言范围锁定（关闭 Gemini B-06 / N-04）**：全版本 `LVL_01` 统一锁定为 Day 1 23:47「第六版，又退回来了。先｜改完第七版，再｜吃饭。」；V1.0 专注 `zh-CN`（兼容 `zh-TW`），`en-US`/`ja-JP` 明确划归 Post-V1.0（需按外语语序重做物理文字机关）；全部敏感句统一使用 `reconcile_safe: bool` + `fallback_variant_id: String` 过滤字段。
