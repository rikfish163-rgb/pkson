<!-- module_id: M01 | pillar: 核心与叙事 | priority: P0 核心骨架 | status: ISSUES | tags: 核心主题, 竞品对标, 产品定位, 边界声明, 双轨同源 -->

# M01 Creative Director：核心高概念、四大支柱与双轨同源总设计

> **模块编号**：`M01`｜**所属支柱**：核心与叙事｜**优先级**：`P0 核心骨架`  
> **状态判定**：`ISSUES`（发现 5 项仓库与宪章间的真实工程/口径缺口，详见第 9 节与风险表）

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升

当前 `unruly_words/`（v7.4 原型）虽然验证了 3D 书桌触感与无名红光标物理交互，但仍停留在「约 70 秒 3 笔动画短笺（`letter.gd`）+ 6 道单一标准答案静态字块（`level_data.gd` / `main.gd`）」的极简演示品阶段。**M01 的核心目标**是将《字不听话》定义并约束为一部**具备商业独立游戏完整体量与情感穿透力的 3D 物理文字叙事解谜作品**，同时通过同源切片无损输出 3 分钟微派 π 客松路演版本。

| 对比维度 | 旧版原型（`unruly_words` v7.4 基线） | v8.0 商业独立游戏完整规格 |
| :--- | :--- | :--- |
| **体量与结构** | 1 个 3 笔短笺 + 6 道孤立字块题（单线约 5 分钟） | 5 幕（序幕 + 自爱 + 被爱 + 去爱 + 终幕后日谈）、**18 主线章节 + 4 空间探索幕间**，一周目 45–75 分钟，多周目 3+ 小时 |
| **解题自由度** | `main.gd` 校验唯一过关状态（如 `l2_iron_blocks`、`l4_box_slash`），逼迫玩家按提示凑出唯一正解 | **删除与保留同等合法**：支持全删、半删、不删、沉默（反扣熄屏/先热面），**松手前反向拖回实时消退删除线**，不打好坏分 |
| **人物与人群覆盖** | 写死单身都市青年台词（煮面加蛋、反方向坐三站地铁） | **共同起点 + 6×(7+1) 无感分流**：全人群同一桌起步，中途经 `L1–L6`（生活境遇）× `A–G/M`（心理冲突）自然分化，覆盖 18–70 岁 |
| **空间与镜头交互** | 静态固定机位俯瞰书桌，仅 6 个纪念物摆件槽位（`desk_world.gd:16-23`） | **四象限可探索桌面空间**（`QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`），6 大物理动词与桌面实物取证咬合 |
| **记忆与伦理护栏** | `soul_journal.gd` 仅写 `user://soul.md` 且回执引用 `JOURNAL_DEFAULTS` 静态文案 | `user://soul_state.json`（`schema_version: 3`）三域物理隔离 → 单向编译 `user://soul.md`，含 `do_not_prompt_reconcile` 硬锁与 5 步零残留硬删 |

---

## 2. 高概念定位、主题递进与情绪红线

### 2.1 一句话高概念（High Concept）
> **《字不听话》是一款在 3D 微缩书桌上用手写红光标物理修改「不敢说出口的话」的叙事解谜游戏——你先划掉苛责自己的词，再撬开接住善意的缝，最后亲手落笔，决定敢让在乎的人看见多少真心。**

### 2.2 围绕「我爱你」的三层认知递进
1. **Act I · 自己爱自己（Self-Love）**：核心判断是「这句话真的成立吗？」。把「没有资格休息」「总觉得什么都没做好」等自我苛责从客观事实上剥离，允许划掉后即完整。
2. **Act II · 有人爱自己（Being Loved）**：核心判断是「这句话里藏着怎样的善意？」。结合桌面冷饭、水痕汤碗、小票等实物证据，识别对方笨拙的体谅，在保留自我分寸的同时接住善意。
3. **Act III · 自己爱别人（Loving Others）**：核心判断是「我敢让对方知道我在乎多少？」。彻底废除「必须先自我修复达标才配去爱」的资格考核；玩家亲手拼出笨拙而具体的在乎，在**含蓄得体**与**赤诚坦白**之间自主决定删留比例，并由无名红光标自己落笔成「我」。

### 2.3 情绪基调与叙事视角红线
- **情绪基调**：清醒克制的轻微刺痛 + 温柔真实的回甘。使用 2026 年日常口语（取自 70 条核验访谈与 40 份论坛一手语料），严禁塑料鸡汤、严禁心理咨询室说教腔、严禁强行原生家庭和解、严禁赛博恋人代餐。
- **叙事视角**：隔一层、不点破是玩家自己。主角是**无名红光标**（禁止起任何肉麻拟人昵称），从最初的「旁观代改者」，伴随 6 关物理动词能力成长，最终在终幕按住空白格落笔变成「我」。

---

## 3. 四大设计支柱（Design Pillars）

| 支柱编号 | 支柱名称 | 核心设计法则 | 落地到引擎与系统的硬约束 |
| :--- | :--- | :--- | :--- |
| **Pillar I** | **字有物理，笔有反悔（Tactile & Reversible Typography）** | 每个汉字、标点与语义短语都是拥有质量、阻力、逃逸倾向或磁力的 3D 物理实体；划删是「手写斟酌」而非不可逆破坏。 | 统合 `VERB_STRIKE`、`VERB_REORDER`、`VERB_WEDGE`、`VERB_MARQUEE`、`VERB_CORRAL`、`VERB_IMPRINT` 六大物理动词；`VERB_STRIKE` 必须支持**松手前反向拖回实时消退删除线**。 |
| **Pillar II** | **沉默合法，留白同价（Equal-Value Agency）** | 删除、保留、部分保留、反扣熄屏、先热饭不回复，均为同等尊严的表达，绝不通过隐形分数把「全坦白」设为真结局。 | 废除唯一标准解校验与好坏结局标签；退缩只导致时间真实推进与衍生下一道真实局面（非惩罚扣分），并接入本地 Tier A–D 四档防误伤护栏。 |
| **Pillar III** | **桌面取证，物件接力（Diegetic Evidence & Prop Relay）** | 线索不靠弹窗阅读理解，而藏在 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 的生活静物中，且同一物件跨周演化。 | 一只碗从 Day 1 冷油花汤面 → Day 11 洗净带水痕 → Day 25 旁多出一只空碗；所有台词前置事实必须能回溯至 `confirmed_facts` 与 `room_props`。 |
| **Pillar IV** | **白盒灵魂，现实平权（White-Box Soul & Dignified Exit）** | 记忆完全透明且可物理彻底清除，不偷窥犹豫时长；终幕把情感留给现实生活，体面落幕不把人锁进屏幕。 | `user://soul_state.json` 三域物理隔离，零 `model_inference` 持久化；支持 5 步零残留硬删；终幕提供「发给某个人 / 留给明早自己」双轨无水印输出与「合上手账」硬退出。 |

---

## 4. 竞品对标矩阵与不可替代的差异化壁垒

| 作品 | 核心长板 | 本作借鉴并超越之处 | 《字不听话》的不可替代壁垒 |
| :--- | :--- | :--- | :--- |
| **Unpacking** | 物品摆放承载跨年人物成长，零文字高叙事密度 | 吸收「桌面/房间静物跨周接力」与环境叙事克制度 | **从「静物收纳」推进到「语言物理化」**：物品只是证据，玩家真正亲手改造的是「人与人之间不敢说出口的句子」。 |
| **Florence** | 短小精悍的手势交互隐喻亲密关系起落 | 吸收手势速度/阻力传递心理犹豫感的微操直觉 | **从「线性交互小品」升级为「多解语义编辑」**：同一句台词删多删少、先热面还是先回消息，会真实改写 `StateLedger` 与后续物件因果。 |
| **Baba Is You** | 把文字变成规则本身，推块改写世界逻辑 | 吸收「汉字语义结构 = 物理机制」的元解谜惊喜感 | **规则服务情绪而非纯逻辑脑洞**：机关（钉住的「不」、逃跑的「爱」、句号门楔）永远精准对应心理防备，60 岁长辈与非硬核玩家也能靠直觉操作。 |
| **VA-11 Hall-A** | 调酒动作替代对话选项，深夜空间陪伴感 | 吸收「空间氛围 + 无感动作分流叙事」的松弛感 | **零文字选项表，直接改写台词本体**：不选 A/B/C 对话分支，而是在原话里做减法与楔入，同时守住「不代餐、不锁在夜店/酒吧」的现实出口。 |

---

## 5. 双重价值闭环：赛场评委 × 商业独立游戏

1. **微派 π 客松评委高分锚点（创新性 > 可玩性）**：
   - **创新性**：将 Markdown-as-Soul（`soul.md` 白盒记忆）从 AI 概念落地为可玩的 3D 物理文字机关与可物理硬删的实体回执单，辨识度在 3 分钟内拉满。
   - **可玩性**：`unruly_words/` 的纯鼠标/单指物理操作（快划斩源、铁钉翻转、句号门楔、红框抓捕、落笔成「我」、砸实体回车）在 90 秒内可完整展示 6 种触感迥异的爽感峰值，且 `L1–L6` 无感便签切换让评委现场看见「同一引擎映射不同人生」的技术复用力。
2. **商业独立游戏口碑与长尾价值（Steam / TapTap / 移动端）**：
   - **零说教跨年龄共鸣**：不靠年轻人苦情戏讨好单一群体，用「一碗凉面」的共同起点配合正交 `L1–L6 × A–G/M` 语境包，让职场新人、家庭照护者、边界重建者与退休长辈都能认出自己的句子。
   - **健康传播飞轮**：终幕不强加游戏 Logo 水印，双轨平权导出「给某人 / 给明早自己」短笺，将玩家自发分享转化为真实社交破圈口碑。

---

## 6. 游戏边界声明（坚决不做什么清单 / Anti-Goals）

| 禁区编号 | 坚决不做什么（Anti-Goal） | 替代的正确方案 |
| :--- | :--- | :--- |
| **NG-01** | **不做开局问卷、MBTI 弹窗或职业/年龄选择器** | 全部玩家从同一碗凉面（Day 1）起步，通过桌边 2–4 张无标签日常便签与自然动作在 10 秒内无感分流。 |
| **NG-02** | **不做隐形人格侧写、停留计时或撤回次数惩罚** | 严禁写入 `hesitation_score`、`drag_back_count`、`exposure_level`；反向拖回浅痕仅驻当幕内存，切幕销毁。 |
| **NG-03** | **不做赛博恋人代餐与无限 AI 陪聊续写** | 无名红光标不是恋爱对象；游戏离线 100% 确定性可通；终幕必须提供「合上手账」体面硬退出。 |
| **NG-04** | **不做强行原生家庭和解与情感道德绑架** | 序幕内置 `do_not_prompt_reconcile` 硬锁；开启后渲染前硬过滤一切父母和解词条，自动切换同辈/自我边界路线；离开伤害明确归入「自爱」。 |
| **NG-05** | **不做限时倒计时、涂抹擦除体力测试或标准答案打分** | 禁用 pixel eraser 与反应速度考核；采用外扩热区语义词块，删除、保留、沉默均零惩罚推进因果。 |
| **NG-06** | **不做两套割裂的代码库（路演一套、正式版一套）** | P0 路演模式与 V1.0 正式版共用 100% 同一套 3D 桌面、物理动词内核与 `soul_state.json` 账本，仅通过章节/语境包开关裁剪。 |

---

## 7. 核心系统数据结构与状态机契约

### 7.1 宏观主流程与日历状态机（兼容 P0 切片与 V1.0 完整版）

```mermaid
stateDiagram-v2
    [*] --> TITLE: 启动（支持 --letter 路演直达）
    TITLE --> PROLOGUE_DAY1: 正常开局 / 共同起点（序幕开关 do_not_prompt_reconcile）
    TITLE --> SHOWCASE_LETTER: P0 精剪入口（升级版三笔短笺）
    PROLOGUE_DAY1 --> INVISIBLE_ROUTER: Day 2 桌边无标签便签（L1-L6）+ 行为观察（A-G/M）
    INVISIBLE_ROUTER --> ACT1_SELF_LOVE: V1.0 Day 2-6（6 关/多章）| P0 压缩至 Day 1-2
    ACT1_SELF_LOVE --> INTERLUDE_1: 空间探索幕间（QUAD_WINDOW / QUAD_KITCHEN_CORNER）
    INTERLUDE_1 --> ACT2_BEING_LOVED: V1.0 Day 10-15 | P0 压缩至 Day 8
    ACT2_BEING_LOVED --> INTERLUDE_2: 跨周物件接力校验（room_props）
    INTERLUDE_2 --> ACT3_LOVING_OTHERS: V1.0 Day 18-24 | P0 压缩至 Day 9 早晨
    ACT3_LOVING_OTHERS --> FINALE_IMPRINT: Day 25 落笔成「我」+ 砸实体回车
    FINALE_IMPRINT --> EPILOGUE_LINGER: 自由漫游后日谈（QUAD_SHELF 三重回望 + 双轨无水印带走）
    EPILOGUE_LINGER --> [*]: 合上手账（体面硬退出）
    SHOWCASE_LETTER --> [*]: 现场投屏结束/转入六关试玩
```

### 7.2 统一命名词典与模块接口契约表

| 契约域 | 权威枚举 / Schema 键名 | 设计语义与约束 | 消费方模块（下游） |
| :--- | :--- | :--- | :--- |
| **四象限空间 ID** | `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` | 分别对应书桌主编辑区、雨窗气象区、冰箱便签与热食角、纪念物陈列与手账抽屉；每个象限绑定独立摄像机预设与可交互静物 | 场景美术、镜头调度、叙事线索投放、3D 资产槽位 |
| **六大物理文字动词** | `VERB_STRIKE`、`VERB_REORDER`、`VERB_WEDGE`、`VERB_MARQUEE`、`VERB_CORRAL`、`VERB_IMPRINT` | `VERB_STRIKE`（划删+实时反向拖回）、`VERB_REORDER`（越障调序）、`VERB_WEDGE`（撑缝楔标点）、`VERB_MARQUEE`（框选剥离）、`VERB_CORRAL`（围捕逃逸词）、`VERB_IMPRINT`（蓄意落笔/折纸压印） | 玩法物理引擎、关卡脚本、新手引导、触控适配 |
| **无感路由维度** | `life_pack`: `L1..L6`<br>`conflict_pack`: `A..G \| M` | `L1`学业同伴 / `L2`工作独居 / `L3`多重家庭 / `L4`育儿照护 / `L5`退休再连接 / `L6`普通日常；`A–G`+`M` 仅内部路由使用，UI 严禁透出诊断名词 | 剧本分线、题库数据表、桌面便签 UI、纪念物槽位映射 |
| **权威账本 (`user://soul_state.json`)** | `schema_version: 3` 三域隔离：`story_fact`、`player_action`、`safety_boundaries`（零 `model_inference`） | 单向编译生成 `user://soul.md`；支持 `state_epoch` 防并发脏写、`bound_entry_id` 驱动 3D 物件回滚、5 步物理硬删清理 `.bak/.tmp` | 存档系统、`soul_journal`、回执单导出、多周目插槽 |

### 7.3 `user://soul_state.json`（`schema_version: 3`）权威数据形状示例

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 7,
      "calendar_day": 15,
      "current_node_id": "LVL_11",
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
            "fact_id": "act2_soup_kept",
            "source_entry_id": "e_lvl11",
            "day": 15
          }
        ],
        "counterpart_knows": [
          {
            "target": "xiaolin",
            "fact_id": "act2_soup_kept",
            "source_entry_id": "e_lvl11",
            "day": 15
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
            "node_id": "LVL_11",
            "tag": "D",
            "delivery": "sent",
            "source_entry_id": "e_lvl11"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl11",
            "node_id": "LVL_11",
            "act": 2,
            "day": 15,
            "column": "being_loved",
            "quadrant": "QUAD_KITCHEN_CORNER",
            "verb": "VERB_MARQUEE",
            "kept_segments": [
              "你们先吃，",
              "我想吃土豆丝。"
            ],
            "struck_segments": [
              "随便，",
              "我马上到。"
            ],
            "bound_prop_id": "prop_soup_bowl",
            "delivery_state": "sent",
            "opt_in_reality": false
          }
        ],
        "withdrawn_drafts": [],
        "observed_kindness": []
      },
      "room_props": {
        "prop_soup_bowl": {
          "state": "half_soup_warm",
          "bound_entry_id": "e_lvl11"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```
*注：该结构严禁出现 `hesitation_ms`、`drag_back_count`、`exposure_score` 等 `model_inference` 字段；删除单条 `entry_id` 时同步重置 `bound_prop_id` 对应的 3D 桌面静物并重编译 `user://soul.md`。*

---

## 8. P0 赛前路演版 vs V1.0 完整正式版同源切片策略

原则：**Single Engine, Dual-Track Slicing（100% 同一引擎内核，零分支分叉重写）**。

| 切片维度 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（商业独立游戏发布） |
| :--- | :--- | :--- |
| **入口与时长** | 标题页双入口：3 分钟「升级版三笔短笺」（`--letter` 直达）+「6 关代表剧情」（压缩弧线 Day 1 → Day 8 → Day 9 早晨） | 完整 5 幕连续叙事：18 主线章节 + 4 空间探索幕间（Day 1 → Day 25 绝对日历），45–75 分钟一周目 + 后日谈自由漫游 |
| **空间交互范围** | 主视角锁定 `QUAD_DESK`，纪念物展示于固定陈列槽，轻量切换 4 种光影氛围（night / lamp / dusk / morning） | 全面开放 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 四象限镜位切换与实物交互取证 |
| **无感分流体量** | Level 1 统一冷面起手 → 桌边 4 张无标签日常便签切换 4 套代表性语境包（对应 `L1/L2`、`L3/L4`、`L2/L6+安全轨`、`L5`） | 全量激活 `L1–L6` × `A–G/M`（21 单态 + 43 混合态）数据驱动句库，支持不同生活切片多周目回放 |
| **灵魂账本与回执** | 实现 `soul_state.json` v3 最小可用集，废除 `JOURNAL_DEFAULTS`，打通真实记录写入、5 步单条硬删与双轨无水印复制 | 扩展多存档槽位（3+ 槽位）、跨周目纪念物图鉴、`user://soul.md` 全章节编年导出与完整无障碍设置 |

---

## 9. 仓库基线核验与上游/下游接口总账

### 9.1 实测现状 vs 文档冲突核验（诚实报告 `ISSUES`）
1. **画幅方向硬冲突（真实矛盾）**：`unruly_words/project.godot`（L26-30）当前配置为 **1280×720 横屏（`window/handheld/orientation=0`）**，而 `docs/research/blueprints/06_out_of_drafts_v61_unified_script.md`（L53, L88）按 **720×1280 竖屏（`handheld/orientation=1`）** 编写手势区与分屏布局。**M01 裁决**：以已实测跑通的 `unruly_words` **16:9 横屏 3D 书桌视角（1280×720）作为 v8.0 唯一主基准**，移动端适配横屏单指操作（保留 `pointing/emulate_mouse_from_touch（P0 过渡期保持 `true`，V1.0 落地统一 `InputRouter` 后切为 `false`）`），不再拆回竖屏双Viewport 方案。
2. **合成文档 `07` 的字体告警已过时（工作区状态差异）**：`07_grand_unified_master_synthesis.md`（L20）记录 `unruly_words/` 无提交字体且 `main.gd` 读 `C:/Windows/Fonts/msyh.ttc`；但当前工作区未提交改动中，`unruly_words/assets/fonts/PaperDesk.ttf`（168,468B）已存在且 `unruly_words/scripts/main.gd`（L135-138）已改为 `preload("res://assets/fonts/PaperDesk.ttf")`（与总宪章 L47 一致）。封版前必须将该改动连同子集脚本规范提交并重跑冒烟验证。
3. **单一标准解锁死缺口**：`unruly_words/scripts/level_data.gd`（L14-56）与 `main.gd`（L1540-1565）当前仅支持唯一过关解，未实现 `VERB_STRIKE` 松手前反向拖回消退删除线及「保留/全删/沉默」多解合法推进。
4. **`soul_journal.gd` 真相源与路径写法缺口**：`unruly_words/scripts/soul_journal.gd`（L1-43）尚未建立 `user://soul_state.json`（`schema_version: 3`），`main.gd`（L1606）仍引用写死的 `LevelData.JOURNAL_DEFAULTS`；且 `soul_journal.gd:34` 使用 `ProjectSettings.globalize_path(MD_PATH)`，需改由统一 `user://` 原子读写并补齐 5 步物理硬删。
5. **跨蓝图日历不统一**：`05`（Day 1/4/11/18）、`06`（Day 1/2/4/11/12/15/18）与 `00_CHARTER_AND_CONTEXT.md`（Prologue Day 1 → Act I Day 2-6 → Act II Day 10-15 → Act III Day 18-24 → Day 25）日历跨度不同。**M01 裁决**：以总宪章 **Day 1–25 绝对单调日历**为 V1.0 唯一规范，P0 路演版采用同源压缩弧线（Day 1 → Day 8 → Day 9 早晨 / 6 关）。

### 9.2 上游输入与下游交付契约
- **Interfaces In（上游输入）**：`00_CHARTER_AND_CONTEXT.md`（v8.0 总宪章）、`docs/specs/game_design_draft.md`（共识玩法稿）、`07_grand_unified_master_synthesis.md`（三轨整合底座）、70 行核验数据集与 40 份论坛一手语料、`unruly_words/` v7.4 实机代码基线。
- **Interfaces Out（下游输出）**：向剧本与关卡模块（M02–M08）输出四大支柱、边界禁区表、`L1–L6 × A–G/M` 路由契约与 Day 1–25 日历；向核心玩法与物理模块（M09–M13）输出 `VERB_*` 六大动词语义及「反向拖回 + 多解零惩罚」法则；向空间美术与音频模块（M14–M19）输出 `QUAD_*` 四象限与物件接力锚点；向数据与 QA 模块（M20–M26）输出 `user://soul_state.json` v3 Schema、P0/V1.0 同源切片矩阵及 1280×720 横屏裁决。
