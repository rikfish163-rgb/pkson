<!-- module_id: M06 | pillar: 玩法与系统 | priority: P0 核心骨架 | status: ISSUES | tags: 核心循环, 物理动词, 操作手感, 组合解谜, 可逆交互 -->

# M06 · 核心循环与六大可组合物理文字动词系统规格书

> **模块归属**：M06 Lead Gameplay Systems Designer（支柱：`玩法与系统`｜优先级：`P0 核心骨架`）  
> **基准基线**：`00_CHARTER_AND_CONTEXT.md`（Git `582e3ed`）、`unruly_words/scripts/main.gd`（1625 行）、`letter.gd`、`level_data.gd`、`soul_journal.gd`

---

## 1. 模块定位与相对旧版（v7.4）的核心跃升

当前 v7.4 原型将输入、物理循环、6 关硬编码谜题（`_build_l1_regen` 至 `_build_l6_cursor_wo`）全部耦合在 `main.gd` 单文件中。玩法停留在“每关对应单一机关、唯一标准答案、手账写入静态默认文本 `JOURNAL_DEFAULTS`”的阶段，无法支撑商业级独立游戏的叙事厚度与重复可玩性。

M06 在保持「纯鼠标 / 单指触控、物理桌面触感」零门槛的前提下，将玩法系统重构为**四层嵌套循环 + 六大可组合数据驱动动词内核**：

| 维度 | 旧版原型（v7.4 现状实测） | v8.0 商业级完整规格（M06 目标） |
| :--- | :--- | :--- |
| **代码组织** | `main.gd`（1625 行）按 `level_idx == 0..5` 硬编码分支判定 | 解耦为 `GameplayLoopController` + `VerbSystem`（6 动词独立状态机）+ `DeskEvidenceRouter` |
| **划线可逆性** | `_sweep` 经过即调 `_split_and_remove_tile` 立即销毁词块（`main.gd:1085-1105`），无法松手前反悔 | `VERB_STRIKE` 按住只画预览墨迹；松手前反向拖回实时消退删除线，松手达阈值才结算 |
| **解谜自由度** | 每关唯一合法解（如 L6 拖诱饵直接碎裂 `main.gd:1163-1168`），`love_level` 门禁限制右键框选 | 删除、半删、保留原句、沉默、行动补入皆为合法解；取消“资格考核”式门禁，改由剧情允许度解锁工具形态 |
| **桌面空间关系** | 仅中央写字垫单视角，桌面纪念物为通关后被动摆件 | 联动 `QUAD_DESK / QUAD_WINDOW / QUAD_KITCHEN_CORNER / QUAD_SHELF` 四象限取证与跨周物件接力 |
| **情绪词与磁力线** | `l4_magnet_active` 只能靠框选扔出桌边；`l5_ai` 只能靠远距离框选 | 新增**磁力连线中段剪断**与**1.2s 静置低速安抚**双解法，让玩法本身承载“不逼迫、温柔靠近”的情感隐喻 |
| **手账真实性** | 写入 `LevelData.JOURNAL_DEFAULTS` 静态写死文案（`main.gd:824-828`） | 写入玩家真实保留/划删文本与笔画轨迹至 `user://soul_state.json`（零心理侧写） |

---

## 2. 四层嵌套完整游戏循环（4-Tier Nested Loop）

### 2.1 四层循环全景结构

```mermaid
flowchart TD
    subgraph L1["L1 微循环 (15-45s · 单句斟酌)"]
        A1["悬停感知词块物理属性"] --> A2["动词预演 (Preview)"]
        A2 -->|反向拖回/撤回| A1
        A2 -->|松手或蓄力达标| A3["局部分裂/重排/楔入 + 角色微反应"]
    end

    subgraph L2["L2 场景循环 (2-4min · 单章桌景)"]
        B1["PHASE_OBSERVE: 四象限桌面取证 (2-3条线索)"] --> B2["PHASE_EDIT: 组合运用 6 大动词编辑句意"]
        B2 --> B3["VERB_IMPRINT(SEAL): 主动压印/回车确认"]
        B3 --> B4["PHASE_AFTERMATH: 行为余波 / 退缩余波分支"]
        B4 --> B5["PHASE_COMMIT: 写入 soul_state.json + 房间物件更新"]
    end

    subgraph L3["L3 跨周大循环 (45-75min · 25天单调日历)"]
        C1["Day 1 序幕"] --> C2["Day 2-6 幕一: 自爱"]
        C2 --> C3["Day 10-15 幕二: 被爱 (跨周物件接力)"]
        C3 --> C4["Day 18-24 幕三: 去爱 (退缩积累/修复)"]
        C4 --> C5["Day 25 终幕: 无名落笔与现实外带"]
    end

    subgraph L4["L4 多周目元循环 (3+小时 · 6x8 切片)"]
        D1["无标签生活静物无感路由 (L1-L6 x A-G/M)"] --> L3
        L3 --> D2["后日谈自由漫游 / 合上手账硬退出 / 新周目重访"]
    end

    L1 --> B2
    L2 --> C2
```

### 2.2 各层级关键机制定义

1. **L1 微循环（单句斟酌，15–45 秒）**
   - **犹豫缓冲期**：玩家鼠标或手指停留在词块上但未按下，系统绝不催促、不计时、不扣分；严禁在后台记录“犹豫毫秒数”或“撤回次数”用于人格画像。
   - **预演与反悔（Pre-Commit Preview）**：所有破坏性操作（划删、扔出桌边）在松手前均处于可逆预览态（幽灵删除线、虚线落点提示）；仅当松手且满足提交阈值时才触发物理反馈（`hitstop` 35ms（统一对齐 R-07 局域物理顿帧）、微震、拟音）。
2. **L2 场景循环（单场景，2–4 分钟）**
   - **`PHASE_OBSERVE`（桌面取证）**：场景开场先见人、先见话。玩家可在 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 间平移视角或点击物件（如温热的保温盒、未拆封糖蒜、贴满标签的药盒），翻找 2–3 条具象线索 Token（可拖回主句参与编辑，对应 M03「照见事实 / 轻推行动 / 守住真心」三种回应姿态）。
   - **`PHASE_EDIT`（物理编辑）**：无“标准答案锁”。无论全删、保留前半句体谅、嵌入证据词或干脆留白，均允许玩家通过 `VERB_IMPRINT` 主动提交。
   - **`PHASE_AFTERMATH`（真实退缩余波）**：若玩家保留了过度退缩/硬扛的表达（如“算了我自己弄”），系统不弹“任务失败”，而是让角色顺着惯性退缩并留下物理余波（扣下的手机、揉皱便签），**真实推进日历并在下一天生成一道不同的后续场景题**（如次日仍可补发一条更低压力的修复台阶）。
   - **`PHASE_COMMIT`（账本落位）**：仅记录事实与玩家显式操作结果，并放置本幕对应的 3D 物件至桌面/架上槽位。
3. **L3 跨周大循环（45–75 分钟，Day 1 → Day 25）**
   - **跨周物件接力（Cross-Week Prop Relay）**：同一物理物件随单调日历跨周接力演化。例：Day 1 划掉「先改完第七版，再」煮出的混沌/面碗 → Day 10 在 `QUAD_KITCHEN_CORNER` 冰箱门化为贴着旧划线印记的「冷冻室第二层」便签 → Day 18 在 `QUAD_DESK` 成为「留了半碗汤」的可拾取词源线索。
   - **光标能力与房间演进（非资格考核）**：沿用并改造 `main.gd` 的 4 阶红光标体型与光环成长（`Lv.1 → Lv.5`），**彻底剥离“达标才配被爱”的数值门槛**：能力解锁随幕间剧情自然展开（幕一习得划删/越障重排与反向留情，幕二解锁插缝撑开与框选剪线，幕三解锁静置安抚与蓄意落笔），房间灯光从 `night` 逐步过渡到 `lamp / overcast / dusk / morning`，体现自我接纳的空间呼吸。
4. **L4 多周目元循环（3+ 小时）**
   - 借助开局及幕间对桌面无标签日常静物的自然关注偏好，无感分流至 `L1–L6`（6 组生活境遇）× `A–G/M`（7 组心理冲突 + 混合态）。
   - 终幕落笔后进入自由漫游房间，可翻阅完整白盒手账、执行 5 步零残留硬删、导出无水印现实载体（「发给某人」剪贴板/回执卡 或「留给明早自己」），或以新生活切片开启二周目。

---

## 3. 六大可组合物理文字动词系统（完整规则与物理参数）

### 3.1 通用词块与动词状态机

所有场景中的文字统一抽象为 `WordTile` 实体（替代 `main.gd:524` 零散字典），由 `VerbSystem` 统一调度：

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> HOVER: 光标进入包络 (pad=1.25x)
    HOVER --> IDLE: 离开包络
    HOVER --> PREVIEW_ACTIVE: 按下匹配动词触发区
    PREVIEW_ACTIVE --> REVERTING: 反向拖回 / 移出有效区 / 取消
    REVERTING --> IDLE: 渐隐归零 (无破坏)
    PREVIEW_ACTIVE --> COMMITTED: 松手达提交阈值 或 长按蓄力满
    COMMITTED --> IDLE: 语义更新 / 触发物理余波
    COMMITTED --> DISCARDED: 被划删/扔至暂存托盘(可本幕捡回)
```

### 3.2 六大动词详细规则与物理参数表

| 动词 ID | 触发手势（鼠键 / 单指触控） | 核心规则与物理参数 | 情感隐喻与反套路机制 |
| :--- | :--- | :--- | :--- |
| **`VERB_STRIKE`**<br>划删与实时反向拖回 | 左键/单指按住横向或斜向划过词块（按 R-07 废除划动速度下限 `speed_min = 0.0`，改为词块水平覆盖跨度 `>= 38%` 距离判定） | • **预览期**：按住不立即销毁词块！沿局部 X 轴绘制动态墨迹删除线，计算 `coverage ∈ [0, 1]`。<br>• **实时反向拖回**：同一次按住中，若光标反向折返使 `coverage` 回退 `>= 0.45`（或回退长度 `>= 55%`），删除线与摩擦音效实时倒退消退。<br>• **松手结算**：`coverage >= 0.65` 才触发裂解或半删拆分；`RegenSource` 词（如「总觉得」）未被划除前，后置自我苛责词会在 `0.95s` 后弹性再生。 | **反套路**：松手前随时反悔；支持「长句拆半删」（例如只划掉后半句硬扛，保留前半句体谅）。 |
| **`VERB_REORDER`**<br>拖拽越铁钉与语序重构 | 左键/单指点击拾起 `draggable=true` 词块拖动 | • **物理抬升**：`lift_y = 0.065m`，水平随动 `lerp_rate = 18.0`，倾斜角随速度微倾。<br>• **越钉避让**：遇到 `bolted=true`（铁钉铆死、不可划删）词块时，触发金属碰撞提示与垂直跃过弧线，挤开邻近词生成动态 `InsertSlot` 并弹性吸附（`snap_radius = 0.22m`）。 | **语义翻转**：不消灭客观否定词「不」「还没」，而是通过改变主语与标点位置重写归属权（如「我不值得」→「不，我值得」）。 |
| **`VERB_WEDGE`**<br>插缝撑开与标点楔入 | 左键/单指点按两词间 `SeamZone`（宽 `0.16m`）按住外推或微晃 | • **张力窗口**：撑开速度 `1.45/s`（`seam_gap ∈ [0, 1]`）；松手后 `seam_close_duration = 5.0s` 缓慢闭合。<br>• **零手速挫败保护**：当玩家拖着可楔入词（`wedgeable=true`，如 `。` `、` `？` 或时间词「先」）靠近字缝 `< 0.55m` 时，自动暂停闭合。<br>• **门楔锁定**：`seam_gap >= 0.55` 放入楔入物即触发重响落锁，露出底层夹层真话。 | **撬开客套**：客套句（如「没事，你忙吧」）的缝隙本会惯性合拢，需要具体标点或真实细节卡住才能露出真实需求。 |
| **`VERB_MARQUEE`**<br>框选剥离与磁力剪断 | 右键拖拽 / 点击「框选」切换左键 / 触控原地按住 `0.28s` 拖框 | • **多词与带场捕获**：实时渲染 3D 半透明红框，松手锁定框内所有 `boxable=true` 词块整组悬浮移动。<br>• **磁力连线剪断（新增）**：带防备磁场的词团（如「不用麻烦了」拉住「顺路」）提供**双解法**——① 整组框住拖向边缘（超过 `tether_max_len = 0.95m` 挣断连线）放入桌面**暂存托盘**（本幕可捡回）；② 直接用 `VERB_STRIKE` 沿红色脉冲连线中段斩断弱连线。 | **剥离防备**：不被无底洞黑盒强删，扔进托盘只是“先搁置一边”，尊重玩家随时改变主意。 |
| **`VERB_CORRAL`**<br>围捕逃逸情绪词与静置安抚 | 针对 `shy=true` 词块（如「爱」「抱一下」「对不起」） | • **受惊逃逸**：光标距离 `< 0.34m` 且 `speed >= 0.08 m/s` 时，按排斥向量逃逸（速度 `0.85 m/s`，严格钳制在桌面 `[-0.86, 0.86] × [-0.42, 0.44]` 内，绝不卡死出界）。<br>• **双解法收敛**：① **远距围捕**：在安全距离外用 `VERB_MARQUEE` 拉大框稳稳兜住；② **静置安抚（新增）**：光标停在逃逸词旁 `0.28m–0.42m` 处保持低速静止 `1.20s`（`speed < 0.08 m/s`），逃逸词微颤平复并转为温顺可拖拽态（`calm_progress = 1.0`）。 | **温柔靠近**：越急着抓越逃，唯有退后半步拉框或安静等在旁边，真心词才会停下来。 |
| **`VERB_IMPRINT`**<br>蓄意落笔 / 折叠翻面 / 实体压印 | 左键/单指在空位长按 `0.80s`；沿折痕拖拉纸条；点击实体回车/蜡印 | • **`IMPRINT_HOLD`**：空位蓄力环 `0.80s` 填满（参考 `main.gd:1344-1359`），无中生有落笔成「我」或玩家亲手拼出的关键词。<br>• **`IMPRINT_FOLD`**：泛化 `letter.gd:158-178` 铰链折叠，物理掀开便利贴/杯垫/账单背面隐藏线索。<br>• **`IMPRINT_SEAL`**：点击桌角发光实体回车键或火漆印章，作为**场景唯一不可反悔提交点**，激发落章物理震动与纸屑/灯光转场。 | **仪式感与主权**：所有编辑在按下回车/蜡印前都只是草稿；只有玩家亲手落章，这句话才算数。 |

---

## 4. 动词组合进阶机制与桌面联动（打破一次性机关）

V1.0 禁止“一关只教一个按钮然后丢弃”。核心谜题围绕**四类跨动词组合链**设计，并强制与四象限桌面实体物件联动：

| 组合链编号 | 组合序列 | 典型场景示例（对接 70 访谈 / `script_v61`） | 桌面四象限实体联动 |
| :--- | :--- | :--- | :--- |
| **COMBO-01**<br>先剪后撑再楔 | `VERB_MARQUEE / STRIKE(剪线)` → `VERB_WEDGE` → `VERB_REORDER(楔入)` | 幕二「送饭与顺路」：先剪断「不用麻烦了」的红色防备连线，再撑开「我自己能弄」的缝隙，把从厨房角拖来的「带盒热汤」或「。」楔入缝中。 | `QUAD_KITCHEN_CORNER` 保温盒与 `QUAD_DESK` 字缝实时联动。 |
| **COMBO-02**<br>试划伪装再拖回留体谅 | `VERB_STRIKE(预览)` → `反向拖回` → `VERB_STRIKE(半删)` | 幕二「加班夜归」：玩家本能想整句划掉「你别等我，我吃过了」，看到窗台冷掉的餐盒线索后，反向拖回保留「你别等我」的体谅，仅划掉「我吃过了」并补入事实。 | `QUAD_WINDOW` 冷雨夜灯与 `QUAD_DESK` 餐盒余温线索联动。 |
| **COMBO-03**<br>翻折取证再静置安抚 | `VERB_IMPRINT(FOLD)` → `VERB_CORRAL(静置)` → `VERB_REORDER` | 幕三「不敢说出口的在乎」：先翻开 `QUAD_SHELF` 相框背面的旧票根找到真实记忆 Token，再在桌边静止 1.2s 安抚逃跑的「其实很想你」，拼入终句。 | `QUAD_SHELF` 纪念票根实体翻转触发微光高亮。 |
| **COMBO-04**<br>框选打包再越钉重构 | `VERB_MARQUEE` → `VERB_REORDER(越钉)` → `VERB_IMPRINT(SEAL)` | 幕一「被退回的方案」：先框选收集多个零碎自爱证据（散步、加蛋面），整体搬移并跨过铁钉钉死的「不够好」，重构为「就算还没改完，我也先吃口热饭」。 | `QUAD_DESK` 实体草稿纸与桌面茶杯同步改变摆位。 |

---

## 5. 核心数据结构与模块间接口契约

### 5.1 核心数据结构（GDScript / JSON 规范）

```json
{
  "WordTileState": {
    "tile_id": "string",
    "text": "string",
    "token_group": "string",
    "quadrant_origin": "QUAD_DESK | QUAD_WINDOW | QUAD_KITCHEN_CORNER | QUAD_SHELF",
    "pos": "[x, z]",
    "home_pos": "[x, z]",
    "flags": {
      "slashable": "bool",
      "splittable_tokens": ["string"],
      "draggable": "bool",
      "bolted": "bool",
      "wedgeable": "bool",
      "boxable": "bool",
      "shy": "bool",
      "regen_source_id": "string | null",
      "magnetic_tether_ids": ["string"]
    },
    "runtime": {
      "state": "IDLE | HOVER | PREVIEW | COMMITTED | TRAY_PARKED | STRUCK",
      "strike_coverage": "float (0.0..1.0)",
      "calm_progress": "float (0.0..1.0)",
      "stroke_points": "[[x, z]]"
    }
  },
  "SceneCommitPayload": {
    "scene_id": "string",
    "calendar_day": "int (1..25)",
    "context_pack": "L1..L6",
    "conflict_tag": "A..G | M",
    "outcome_type": "FULL_STRIKE | PARTIAL_KEEP | FULL_KEEP | EVIDENCE_INSERT | RETREAT_AFTERMATH",
    "kept_tokens": ["string"],
    "struck_tokens": ["string"],
    "cited_prop_ids": ["string"],
    "physical_strokes": "[[[x, z]]]",
    "retreat_flag": "bool"
  }
}
```

### 5.2 上下游接口契约（严格对齐全仓统一命名）

| 方向 | 对接模块 | 传递数据 / 信号契约 | 刚性约束 |
| :--- | :--- | :--- | :--- |
| **上游输入** | **M03 / M05**（叙事与 18 关词块剧本） | `SceneSpec`（`scene_id`, `calendar_day`, `initial_tokens[]`, `valid_outcomes[]`, `retreat_aftermath_next_id`） | 不得在脚本里写死单句答案；所有场景必须声明多解分支 |
| **上游输入** | **M04 / M18**（分流与伦理安全护栏） | `ActiveProfile`（`life_pack: L1..L6`, `conflict: A..G|M`, `do_not_prompt_reconcile: bool`, `guardrail_tier: A..D`） | 命中 `do_not_prompt_reconcile=true` 时动态屏蔽/替换家庭和解相关词块 |
| **上游输入** | **M02 / M12**（四象限 3D 空间与模型槽位） | `QuadrantHitResult`（`quad_id: QUAD_*`, `world_pos`, `evidence_token_id`） | 桌面射线平面与词块吸附高度统一由 `DeskWorld` 提供 |
| **下游输出** | **M07 / M17 / M18**（关卡驱动与跨端/无障碍输入） | `VerbConfig` 与信号 `verb_preview_changed(verb_id, progress)` / `verb_committed(verb_id, tile_id)` | 触控、鼠标、键盘无障碍映射均通过 `VerbIntent` 注入，不直改物理坐标 |
| **下游输出** | **M14 / M15**（视效着色器与 6 总线动态音景） | `FeedbackEvent`（`seam_tension`, `calm_ratio`, `tether_snap`, `seal_impact`） | `VERB_STRIKE` 反向拖回时音高与摩擦声同步倒放衰减 |
| **下游输出** | **M09 / M20**（白盒灵魂账本与持久化引擎） | `SceneCommitPayload` → 写入 `user://soul_state.json`（`schema_version: 3` 的 `story_fact` 与 `player_action` 域） | **绝对禁止**写入 `model_inference`、犹豫时长或撤回次数；支持 5 步硬删回滚 |

---

## 6. 双轨范围切分（P0 赛前路演版 vs V1.0 完整正式版）

| 能力项 | P0 赛前路演版（Showcase 同源切片） | V1.0 完整正式版（Full Indie Release） |
| :--- | :--- | :--- |
| **流程体量** | 升级版三笔短笺 + 6 关代表关卡精剪直达（Day 1 → Day 8 → Day 9） | 5 幕共 18 主线章节 + 4 个空间探索幕间 + `6×(7+1)` 无感语境包（Day 1 → Day 25+） |
| **核心动词覆盖** | 6 大动词在代表关卡全部跑通，**重点补齐**：`VERB_STRIKE` 松手前反向拖回取消、`VERB_CORRAL` 静置 1.2s 安抚、L4/L5 全向框选触控无障碍 | 全动词全关卡自由组合复用；解锁“磁力连线中段剪断”、“长句半删词素拆分”、“多线索跨四象限拖拽” |
| **多解与余波** | 6 关代表关卡均允许「保留原句/部分保留」合法推进，并在 1–2 个关键节点演示退缩余波文案差异 | 全 18 场景支持完整合法多解矩阵与真实跨天退缩分支生成（`retreat_aftermath`） |
| **跨周物件与账本** | 真实写入玩家保留/划删文本至 `user://soul_state.json`（`schema_version: 3`）并单向编译 `user://soul.md`，不再硬编码 `JOURNAL_DEFAULTS` | 完整跨周物件接力状态机、多周目存档槽、5 步物理零残留硬删（含 3D 物件与 `.bak/.tmp` 清理） |

---

## 7. 实测基线缺口与工程验收标准

### 7.1 当前仓库代码实测矛盾点（已在源码核实）
1. **`VERB_STRIKE` 不可逆破坏**（`unruly_words/scripts/main.gd:1079-1105, 1254-1268`）：`_sweep` 会在按住滑动途中直接调用 `_try_slash_at` → `_split_and_remove_tile`（`L556-561` 立即 `queue_free()`），违背总宪章“松手前反向拖回消退删除线”。
2. **唯一标准答案与资格门禁**（`main.gd:706-835, 1048, 1107-1193`）：6 关均为单一通过路径，且 `L6` 拖入「以后/改天/大家」直接碎裂（`L1163-1168`）；`love_level < 3` 强制禁用 `VERB_MARQUEE`（`L1048`），易误读为“资格考核”。
3. **手账硬编码覆盖玩家真实选择**（`main.gd:824-828, 851-855` & `level_data.gd:59-66` & `soul_journal.gd:3-43`）：`SoulJournal.record_act` 直接写入 `JOURNAL_DEFAULTS`，未持久化 `user://soul_state.json`（`schema_version: 3`），`remove_act` 也未完整执行 5 步硬删。
4. **屏幕朝向基线冲突**：`unruly_words/project.godot:26-30` 为横屏 `1280x720`（`handheld/orientation=0`），而 `docs/research/scripts/script_v61_verified_core.json:18-23` 定义竖屏 `720x1280`（`handheld_orientation=1`），需由 M08/M14 明确自适应桌面边界夹取。

### 7.2 可验证验收标准（Verification Plan）
1. **自动化回放校验（扩展 `--smoke-test` / `--rehearse`）**：
   - 测试用例 `T_STRIKE_REVERT`：按住滑过词块 `coverage=0.8` 后不松手反向拖回至 `0.2`，松手断言 `tile.alive == true` 且墨迹残留为 `0`。
   - 测试用例 `T_CORRAL_CALM`：光标停留在 `shy=true` 词块旁 `0.32m` 静止 `1.3s`，断言 `calm_progress == 1.0` 且可直接左键拖拽入槽。
   - 测试用例 `T_MULTI_SOLUTION`：在同一场景分别执行“全删”“半删保留”“原句提交”，断言均合法进入 `PHASE_AFTERMATH` 且 `user://soul_state.json` 忠实记录实际 `kept_tokens` 与 `struck_tokens`（与 `JOURNAL_DEFAULTS` 无关）。
2. **代码结构闸门**：`main.gd` 拆解后核心循环与动词逻辑从 `main.gd` 剥离至独立模块，`rg "level_idx ==" unruly_words/scripts/` 在动词底层脚本中命中数为 `0`。
---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **显式两段式提交语法（关闭 Gemini M-04）**：划删、拖拽、撑缝、框选、围捕仅修改桌面实时草稿态（`Previewing` ↔ `DraftModified`），松手绝不自动误结算；节点推进必须由玩家执行**显式提交动作**（`VERB_IMPRINT` 压印/实体回车/确认按钮/手机反扣暂停），既防止刚松手即结束，又确保原句保留（`Route_Keep`）必须经玩家明确确认，不会误跳过核心物理机制。
2. **`letter.gd` 与 `WordBoard` 同源收编路线**：P0 阶段保留已通过 4 轮回放验证的 `letter.gd`（2D `SubViewport` 纸面）作为路演直达模式；V1.0 M1 将其纸面渲染层封装为 `WordBoard::SheetSurfaceAdapter`，统一接入 `InputRouter` 与 `SoulLedger`，消除双引擎分裂。
3. **冻结手感参数（对齐 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json) R-07）**：局域顿帧 `35ms`（禁 `Engine.time_scale=0`）、反向拖回消退阈值 `45%`、废除划删速度下限（改为覆盖跨度 `>=38%` 距离判定）、触控长按框选 `280ms`、光标五阶 `Lv.1→Lv.5`。
