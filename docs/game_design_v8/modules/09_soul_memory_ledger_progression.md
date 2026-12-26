<!-- module_id: M09 | pillar: 玩法与系统 | priority: P0 核心骨架 | status: ISSUES | tags: 灵魂手账, 因果账本, 零残留删除, 非数值成长, 多周目图鉴 -->

# M09 模块规格书：白盒灵魂手账 `soul.md`、权威状态账本 `StateLedger v8.0` 与非数值化元成长系统

> **模块编号**：`M09`（玩法与系统支柱）  
> **对齐基线**：`00_CHARTER_AND_CONTEXT.md`（Git `582e3ed` · Godot 4.8.stable）  
> **升级目标**：将当前极简原型 `soul_journal.gd`（43 行内存列表直写 Markdown）升级为具备商业独立游戏水准的「JSON 单一真相源 + 三域物理隔离 + 5 步零残留硬删 + 红光标 Lv.1→Lv.5 与 22 件跨周纪念物非数值成长」完整元系统，并支持 P0 赛前路演与 V1.0 正式版双轨同源运行。

---

## 1. 模块目标与 v7.4 → v8.0 核心跃升对比

| 维度 | v7.4 现状（仓库实测） | v8.0 商业级规格（本模块目标） |
| :--- | :--- | :--- |
| **存储真相源** | `soul_journal.gd:3-42` 仅内存 `entries` 直写 `user://soul.md`，无结构化状态机与版本号。 | 确立 `user://soul_state.json`（`schema_version: 3`）为唯一真相源，单向编译 `user://soul.md` 与 `SubViewport` 高清视觉手账页，支持 3 个独立存档槽与跨周目图鉴。 |
| **记录真实性** | `main.gd:824-827, 1606` 写死 `LevelData.JOURNAL_DEFAULTS`，无视玩家前两幕真实操作。 | 全量记录 `VERB_STRIKE`..`VERB_IMPRINT` 的真实 `kept_segments` / `struck_segments` / `evidence_refs` 与静默/拒认选择，废除写死默认文案。 |
| **隐私与三域隔离** | 无域边界，无在途请求版本校验。 | 物理隔离 `story_fact`（虚构剧情）/ `player_action`（玩家行为原话）/ `model_inference`（**零持久化红线**），严禁存储犹豫时长、拖回次数或心理标签。 |
| **删除与防残留** | `main.gd:429-436` 仅过滤数组并 `queue_free()` 带 `act` 元数据的节点，无 `.bak/.tmp` 清理、无持久化物件状态回滚、无已生成回执更新。 | 执行 **5 步物理零残留硬删事务**：级联清原文、`state_epoch` 防竞态、3D 物件双向外键 `bound_entry_id` 回滚、内存缓冲清零、清除 `.bak/.tmp` 并刷新/作废本地回执 PNG。 |
| **元成长表现** | `level_data.gd:7-12` 仅 Lv.1–4，含桌面数值条 `love_bar_fill`（`desk_world.gd:195`）与仅 6 个 `SOUVENIR_SLOTS`（`desk_world.gd:16-23`）。 | 废除数值进度条；实现**无名红光标 Lv.1→Lv.5** 实体形态与声景蜕变、**手账活页 5 阶装帧演化**、**22 件 `QUAD_DESK`+`QUAD_SHELF` 纪念物图鉴**、跨周物件接力与可点击 `#ID` 溯源索引。 |

---

## 2. 权威账本 `StateLedger v8.0`（`user://soul_state.json`）

### 2.1 三域物理隔离与隐私铁律
1. **`story_fact`（虚构角色与房间事件域）**：仅记录故事内发生的客观事件（如“第 4 天把凉面热来吃了”“第 11 天朋友留了半碗汤”），严禁混入玩家现实身份推断。
2. **`player_action`（玩家本局交互与显式原话域）**：原样记录真实划留词块、桌面实物操作、`Tier A–D` 轻推原话及玩家手动锁定的 `[user-locked]` 标记；仅当终幕玩家主动触发“改成适合自己生活的话”时，对应条目才置 `opt_in_reality: true`。
3. **`model_inference`（零持久化红线）**：磁盘绝对禁止出现 `exposure_level`、`hesitation_ms`、`drag_back_count`、`attachment_style`、`healing_score` 或滚动黑盒摘要 `rolling_summary`。反向拖回产生的浅旧划痕仅驻留当前关卡内存，切幕即销毁。

### 2.2 派生人体工学态（纯函数视图，不落盘）
每次状态变化后由当前存活 `entries` 实时计算两个无标签交互旋钮：
- `interaction_load_mode`（`minimal` | `standard`）：若当前幕未展开自由输入框或连续触发 `Tier A` 静音动作，自动将角色回应压缩至 ≤2 句并优先高亮零打字实物交互；展开输入框立即复归 `standard`。
- `tone_restraint`（`quiet_concrete` | `warm_conversational`）：默认克制具象短句，禁用感叹号鸡汤与无锚点安慰词。

### 2.3 `user://soul_state.json`（`schema_version: 3`）权威结构

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 5,
      "calendar_day": 11,
      "current_node_id": "LVL_08",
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
            "node_id": "LVL_08",
            "tag": "D",
            "delivery": "sent",
            "source_entry_id": "e_lvl04"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl01",
            "node_id": "LVL_01",
            "act": 0,
            "day": 1,
            "column": "self_care",
            "quadrant": "QUAD_DESK",
            "verb": "VERB_STRIKE",
            "kept_segments": [
              "先",
              "吃饭。"
            ],
            "struck_segments": [
              "改完第七版，再"
            ],
            "bound_prop_id": "prop_noodle_bowl",
            "delivery_state": "acted",
            "opt_in_reality": true
          },
          {
            "entry_id": "e_lvl04",
            "node_id": "LVL_08",
            "act": 1,
            "day": 11,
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
            "bound_prop_id": "prop_thermos_bag",
            "delivery_state": "sent",
            "opt_in_reality": false
          }
        ],
        "withdrawn_drafts": [
          {
            "draft_id": "wd_01",
            "node_id": "LVL_08",
            "source_entry_id": "e_lvl04",
            "text": "下回再说吧。",
            "day": 11,
            "status": "folded"
          }
        ],
        "observed_kindness": []
      },
      "room_props": {
        "prop_thermos_bag": {
          "state": "warm_received",
          "bound_entry_id": "e_lvl04"
        },
        "prop_noodle_bowl": {
          "state": "warm_double_egg",
          "bound_entry_id": "e_lvl01"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```

> **多周目图鉴分离契约**：`user://meta_codex.json` 仅存跨周目解锁的纪念物 ID、生活切片完成度（`L1–L6` 无标签图标点亮）与装帧收集，**绝不跨周目复制任何玩家的 `raw_text` 或心理状态**，新周目启动时 `soul_state.json` 保持纯净。

---

## 3. 单向编译：`user://soul.md` 与高清视觉手账页

系统严禁“双向解析用户手写 Markdown 再合并回 JSON”，所有操作遵循单向数据流：

```mermaid
flowchart LR
    A["玩家操作 (VERB_* / 轻推 / 编辑 / 锁定)"] --> B["StateLedger v8.0<br/>user://soul_state.json"]
    C["外部编辑器修改 user://soul.md?<br/>仅读取白盒区块显式 [user-locked] 或删行事件"] -.->|"校验后转译为结构化操作"| B
    B -->|"1. 单向模板编译"| D["user://soul.md<br/>5 分区白盒文件 + #ID 锚点"]
    B -->|"2. 视觉排版渲染"| E["SubViewport 视觉手账 & 回执单<br/>(支持 3D 活页展示与无水印导出)"]
    B -->|"3. 状态驱动"| F["3D 房间四象限物件 + 红光标蜕变"]
```

### 3.1 `user://soul.md` 五分区单向编译规范
1. **`## 1. 镜像定位与安全边界`**：固定写入克制表达边界、反鸡汤原则，以及当前激活的 `#B01 do_not_prompt_reconcile` 声明；自动管线禁止改写本节边界语义。
2. **`## 2. 栏① 没有把自己丢下的时刻`（`column == "self_care"`）**：格式 `- [Day D | #ID | 关联: #PropID] ~~struck~~ -> **kept** [user-locked?]`。
3. **`## 3. 栏② 有人为我留过一点位置`（`column == "being_loved"`）**：忠实记录接住、犹豫或拒认（`retained_state: "not_love_to_me"` 时明确写“我听见了，但我还不能把它算作爱”）。
4. **`## 4. 栏③ 我也想给谁留一点位置`（`column == "loving_others"`）**：记录含蓄或赤诚选择、暂存抽屉或发给安全对象/明早自己的行动。
5. **`## 5. 物件因果与演化索引`**：滚动保留最近 20 条可审计索引（`epoch`、`#ID`、`prop_id`、当前状态），确保白盒可查。

---

## 4. 5 步物理零残留硬删协议（`delete_memory(entry_id)`）

当玩家在手账面板点击单条记录的「移除」或按节拍撤销时，必须以单事务顺序执行以下 5 步，彻底堵死旧版仅 `filter` 数组导致的幽灵残留漏洞：

| 步骤 | 执行动作 | 工程校验与硬不变量 |
| :---: | :--- | :--- |
| **Step 1** | **纯副本级联清理（含 `n0_snapshot`）** | 构造纯副本 `next_state`：彻底剔除 `entry_id`，按 `source_entry_id == entry_id` 级联清除 `confirmed_facts / counterpart_knows / temporary_spaces / closed_boundaries / coping_trace / withdrawn_drafts / observed_kindness`，若 `n0_snapshot.source_entry_id == entry_id` 同步重置 `n0_snapshot`，复位关联 `room_props` 并从 `receipt_artifacts` 原子移除受影响记录，递增 `state_epoch += 1`。 |
| **Step 2** | **旧纪元在途任务熔断** | 取消绑定旧 `state_epoch` 的异步导出/本地渲染任务；所有回调首行校验 `bound_epoch == ledger.state_epoch`。 |
| **Step 3** | **唯一持久提交点（`rename_absolute`）** | 写入 `soul_state.json.tmp` → `flush()` + `close()` → 解析校验 `schema_version == 3` → `DirAccess.rename_absolute(.tmp, soul_state.json)`。**若此前任一步失败，删除本事务 `.tmp`、不改内存不发信号并报错中止**。 |
| **Step 4** | **提交后立即发布内存与 3D 回滚** | `rename_absolute` 返回 `OK` 的瞬间替换内存态、清空易失草稿缓冲并广播 `EventBus.ledger.entry_hard_deleted(entry_id, new_epoch, affected_props)`，驱动 `DeskWorld` 安全重置 3D 纪念物（含 `has_meta("act")` 防护），确保内存与已落盘 JSON 永不分裂。 |
| **Step 5** | **幂等派生文件对账与清残** | 仅清理本事务 `.tmp`/`.bak` 文件、删除受影响历史 PNG 并重编译 `user://soul.md`；若派生文件 I/O 失败则记非阻塞警告并于下次启动自动对账，绝不回滚已提交的 JSON。 |

---

## 5. 非数值化的可见成长系统

彻底废除 `desk_world.gd:195` 中的 `love_bar_fill` 数值化进度条。所有成长均通过**桌面上可看、可摸、可听的物理实体变化**体现，且不触发任何通关门禁惩罚。

### 5.1 无名红光标 Lv.1 → Lv.5 实体蜕变（升级 `level_data.gd` & `model_slots.gd`）

| 等级 | 触发阶段与解锁动词 | 3D 实体形态与材质演化 | 光影与听觉拟音反馈 |
| :---: | :--- | :--- | :--- |
| **Lv.1** | 序幕 · `VERB_STRIKE`（划删与反向拖回） | 纤细朱砂红棱柱（`h=0.145, w=1.00`），`halos=0`（无光环），微弱漫反射。 | 划字轻脆（`pitch=1.18, vol=-7.0 dB, lpf=4200 Hz`），仅局部红光 `OmniLight3D`。 |
| **Lv.2** | 幕 1 · `VERB_REORDER`（越障重构） | 实体微增（`h=0.172, w=1.18`），显现第一道黄铜环 `halos=1`。 | 音高沉稳（`pitch=1.06, vol=-5.2 dB, lpf=6500 Hz`），拖字出现木质纸面摩擦声。 |
| **Lv.3** | 幕 2 · `VERB_WEDGE`（插缝楔入） | 躯干稳定（`h=0.200, w=1.36`），`halos=1` 稳定呼吸微光，边缘倒角发亮。 | 音色浑厚（`pitch=0.94, vol=-3.5 dB, lpf=9500 Hz`），台灯暖光柔和助推。 |
| **Lv.4** | 幕 2 末 / 幕 3 初 · `VERB_MARQUEE + VERB_CORRAL` | 实体饱满（`h=0.228, w=1.54`），激活双环 `halos=2` 与软着陆接触阴影。 | 低频笃定（`pitch=0.84, vol=-1.8 dB, lpf=14000 Hz`），可释放柔和红框磁力场。 |
| **Lv.5** | 终幕 · `VERB_IMPRINT`（无名落笔成「我」） | 实体丰满（`h=0.256, w=1.72, halos=2`），坍缩压印化为汉字「我」实体朱印（`ImprintStamp`）。 | 砸下实体回车键触发 **35ms 局域词块顿帧**（禁 `Engine.time_scale=0`）、`pitch=0.76, vol=0.0 dB, lpf=20000 Hz` 与厚实回弹声。 |

### 5.2 手账活页装帧演化（5 阶可见物理形态）

| 阶段 | 对应幕次 | 3D/2D 活页装帧视觉表现 | 交互能力 |
| :---: | :--- | :--- | :--- |
| **Stage 1** | 序幕 Day 1 | 散落单张米白信笺，仅有左侧珊瑚红竖线（`desk_world.gd:153`），无封面无装订。 | 仅可读当下记录与设置安全开关。 |
| **Stage 2** | 幕 1 Day 2–6 | 亚麻线装内页形成，边缘出现微小翻折书角，第一栏纸张纹理变暖。 | 解锁按幕筛选与单条移除确认弹窗。 |
| **Stage 3** | 幕 2 Day 10–15 | 深胡桃木活页夹合拢，夹入一条珊瑚红丝带书签，支持左右双页并列对照。 | 解锁 `#ID` 溯源高亮跳转与 `[user-locked]` 锁扣图标。 |
| **Stage 4** | 幕 3 Day 18–24 | 四角嵌入黄铜包角，右侧抽屉角出现“暂存待寄袋”物理插槽。 | 支持将终幕词句折好放入暂存袋或准备打印。 |
| **Stage 5** | 终幕 Day 25 / 后日谈 | 暖琥珀蜡封落定为《二十五天，留下来的三样东西》完整精装手工本；支持一键「合上手账」。 | 打开双轨无水印导出（发给某人 / 留给明早自己）与全图鉴回望。 |

### 5.3 22 件桌面与陈列架纪念物图鉴（`QUAD_DESK` + `QUAD_SHELF`）

突破旧版 6 槽限制，建立 22 件纪念物注册表，绑定 `L1–L6` 生活境遇与 `story_fact`/`player_action` 因果：

| 象限 | 编号 | `prop_id` | 物件名称 | 关联 `L1–L6` / 幕次 | 跨周状态变化 / 触发来源 |
| :--- | :---: | :--- | :--- | :--- | :--- |
| `QUAD_DESK` | 01 | `prop_noodle_bowl` | 粗瓷面碗（原 `noodle_bowl`） | 全人群 N0 → 幕 1 | `cold_oily`（凉油花）→ `warm_double_egg`（加两蛋热面）→ `rinsed_clean`（洗净） |
| `QUAD_DESK` | 02 | `prop_soup_bowl` | 留汤青釉碗 | 幕 1 → 幕 2 → 终幕 | `rinsed_water_mark`（带水痕）→ `half_soup_warm`（半碗汤）→ `paired_empty_bowl`（旁多一空碗） |
| `QUAD_DESK` | 03 | `prop_phone` | 翻扣的手机 | 序幕 → 终幕 | `screen_lit_down` → `screen_off_quiet`（反扣熄屏）→ `draft_folded`（暂存草稿） |
| `QUAD_DESK` | 04 | `prop_mug_warm` | 温热陶瓷杯（原 `mug_warm`） | 幕 1–2（全人群） | `cold_water` → `warm_tea` → `rinsed_coaster`（水渍杯垫） |
| `QUAD_DESK` | 05 | `prop_sticky_note` | 卷角便签（原 `paper_note`） | 全幕次 | `unwritten` → `inked_curled`（写字卷角）→ `taped_border`（贴于台灯柱） |
| `QUAD_DESK` | 06 | `prop_lamp_arm` | 摇臂台灯 | 序幕 → 全程 | `filament_dim` → `warm_halo`（陪灯亮起，色温不作好坏评分） |
| `QUAD_DESK` | 07 | `prop_chopsticks` | 原木筷套 | N0 | `sealed_wrapper` → `opened_beside_bowl`（先热面先吃路径专属证物） |
| `QUAD_DESK` | 08 | `prop_wax_letter` | 蜡封折笺 | 终幕 | `unfolded` → `amber_sealed`（0.8s 蜡印）→ `drawer_kept`（暂存抽屉） |
| `QUAD_KITCHEN_CORNER` | 09 | `prop_thermos_bag` | 小林保温袋 | `N3 → N4_PRE` | 仅当 `actions_done` 含真实带饭事件才出现，否则绝不渲染 |
| `QUAD_KITCHEN_CORNER` | 10 | `prop_fridge_magnet` | 冰箱贴与菜谱纸 | `L3 / L4 / L5` | `blank` → `potato_shred_note`（土豆丝与热汤） |
| `QUAD_KITCHEN_CORNER` | 11 | `prop_strawberry_box` | 草莓纸盒（原 `strawberry_box`） | `L1 / L2` 幕 2 | `closed_tape` → `opened_shared`（反方向坐三站地铁带回） |
| `QUAD_KITCHEN_CORNER` | 12 | `prop_garlic_jar` | 糖蒜玻璃罐 | `L2 / L5` 安全轨 | 仅未开启 `do_not_prompt_reconcile` 且安全家庭线触发；伤害轨永不生成 |
| `QUAD_WINDOW` | 13 | `prop_potted_sprout` | 窗台绿植新芽 | 幕 1 → 终幕 | `dormant_soil` → `single_leaf` → `morning_dew_twin_leaf`（随绝对日历推进） |
| `QUAD_WINDOW` | 14 | `prop_rain_glass` | 雨夜窗玻璃痕 | 序幕 → 幕 2 | `heavy_rain` → `fog_corner`（局部雾气显影）→ `clear_morning` |
| `QUAD_WINDOW` | 15 | `prop_alarm_clock` | 静音小闹钟 | `L1 / L2` | `ticking_late` → `morning_soft` |
| `QUAD_SHELF` | 16 | `prop_cat_figurine` | 橘白瓷猫（原 `cat_figurine`） | 幕 1 关 2 | `facing_away` → `facing_desk_with_water` |
| `QUAD_SHELF` | 17 | `prop_polaroid_frame` | 拍立得相框 | 幕 2–3（4 语境贴图） | 依 `life_pack` 挂载对应暖调拍立得（含安全轨中性街景） |
| `QUAD_SHELF` | 18 | `prop_transit_card` | 地铁次卡 / 车钥匙 | `L1 / L2 / L3` | 记录“反方向三站”或“楼下车里多坐十分钟” |
| `QUAD_SHELF` | 19 | `prop_watch_band` | 压力报警手表 | `L2` 职场线 | `alert_red` → `resting_face_down`（摘下放于绒布盘） |
| `QUAD_SHELF` | 20 | `prop_medical_slip` | 空白紧急联系人/复查单 | `L2 独居 / L4 照护` | `blank_corner` → `penciled_friend_name`（仅在玩家显式同意后落笔安全友人） |
| `QUAD_SHELF` | 21 | `prop_draft_box` | 旧草稿纸盒（原 `cardboard_box_01`） | 跨周目 / 拒绝态 | 存放被 `VERB_MARQUEE` 剥离或标注“这还不算爱”的折纸 |
| `QUAD_SHELF` | 22 | `prop_book_stack` | 精装书堆（原 `decorative_book_set_01`） | 多周目图鉴 | 随通关周目数静默叠放，点击可查阅 `meta_codex` 已解锁生活切片 |

### 5.4 跨周物件接力因果链与 `#ID` 可溯源索引
- **接力因果链强制前置检查**：下一幕渲染任何跨周物件状态前，必须执行纯函数校验 `StateLedger.has_active_cause(prop_id)`；若玩家在第 1 幕删除了对应 `#E001` 条目，或当时选择了“先热面不发消息 / 反扣手机”，则第 2 幕的 `prop_thermos_bag` 或 `prop_soup_bowl` 自动退回中立基线，杜绝“未收饭却聊还旧账”的穿帮。
- **可点击 `#ID` 双向聚焦**：玩家在 `soul.md` 手账内页点击任意 `[#E003 | 关联: #P01]` 徽章时，发出信号 `ledger_trace_requested(entry_id, prop_id, quadrant)`，由镜头模块平滑摇镜至对应象限并高亮该 3D 物件 2.5 秒。

---

## 6. 上游 / 下游模块精确接口契约

所有模块通过全局 Autoload `SoulLedger`（取代旧版 `SoulJournal`）交互，禁止直接读写磁盘文件：

| 方向 | 对接模块域 | 信号 / 方法签名 | 数据契约与约束 |
| :--- | :--- | :--- | :--- |
| **上游写入** | 核心玩法编辑器（`VERB_STRIKE`..`VERB_IMPRINT`） | `commit_edit(payload: Dictionary) -> String` | 传入 `{act, day, column, verb, line_id, kept_segments, struck_segments, evidence_refs, bound_prop_id, quadrant}`；返回生成的新 `#E...` ID，同步触发 `state_epoch += 1`。 |
| **上游写入** | 叙事与防误伤导演（`L1–L6 × A–G/M`、`Tier A–D`） | `commit_nudge(tier: String, raw_text: String, beat_id: String, prop_id: String) -> String` | 必须校验 `do_not_prompt_reconcile`；`Tier A` 空输入直接以 `scope="player_action", raw_text=""` 入账且零惩罚。 |
| **上游写入** | 序幕与设置安全轨 | `set_safety_boundary(rule: String, enabled: bool) -> void` | 写入 `safety_boundaries`；开启 `do_not_prompt_reconcile` 时同步清洗当前未入账候选池。 |
| **双向操作** | 手账 UI 与白盒管理 | `delete_memory(entry_id: String) -> Error`<br>`toggle_user_lock(entry_id: String) -> Error`<br>`opt_in_to_reality(entry_id: String, custom_text: String) -> Error` | `delete_memory` 严格按第 4 节 5 步执行；锁定条目在防膨胀裁剪与自动化改写中设为不可变。 |
| **下游消费** | 3D 房间与物件管理器（`QUAD_DESK`..`QUAD_SHELF`） | 信号 `prop_state_changed(prop_id: String, quadrant: String, new_state: String, bound_entry_id: String)`<br>信号 `cursor_stage_changed(new_stage: int, unlocked_verb: String)` | 接到 `new_state == "neutral_idle"` 时立即回滚模型与材质；接到 `cursor_stage_changed` 驱动光标形态、光环与音效档位升级。 |
| **下游消费** | 对话 / 可选 LLM 回响层 | `build_prompt_whitelist(max_tokens: int = 600) -> Dictionary` | 返回 `{bound_epoch, interaction_load_mode, tone_restraint, safe_facts, active_boundaries}`；异步回包必须带回 `bound_epoch`，过期即弃。 |
| **下游消费** | 终幕导出与硬退出模块 | `export_receipt_png(track: String, watermark: bool = false) -> Dictionary`<br>信号 `journal_closed_hard_exit()` | `track` 取值 `"to_someone"` 或 `"to_self_morning"`；默认 `watermark=false`（去除旧版 `main.gd:1459` 硬编码水印）；支持一键「合上手账」直达封面。 |

---

## 7. 双轨范围切分：P0 赛前路演版 vs V1.0 完整正式版

| 特性域 | P0 赛前路演版（3 分钟微派精剪切片） | V1.0 完整正式版（45–75 分钟完整体验） |
| :--- | :--- | :--- |
| **数据与真相源** | 启用完整 `user://soul_state.json`（`schema_version: 3`）、三域物理隔离、单向编译 `user://soul.md` 与 5 步零残留硬删（100% 同源底座）。 | 同源扩展：激活 3 个独立存档槽位、`user://meta_codex.json` 跨周目图鉴与完整 18 章节点快照。 |
| **成长与实体演化** | 红光标支持 Lv.1–Lv.5（兼容现有 6 关压缩弧线：`L1→L4/L5` 落笔成「我」）；手账装帧呈现 Stage 1 / 3 / 5 关键态。 | 红光标 5 阶与手账 5 阶装帧随 18 个主线章节 + 4 个空间探索幕间逐章平滑演化。 |
| **纪念物与图鉴** | 优先实装高频核心 8 件桌面纪念物（`noodle_bowl`, `soup_bowl`, `phone`, `mug_warm`, `sticky_note`, `cat_figurine`, `strawberry_box`, `wax_letter`），`QUAD_DESK` 槽位扩展至 8 个且支持外键回滚。 | 全量实装 22 件纪念物覆盖 `QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`，支持自由漫游后日谈点击图鉴与 `#ID` 镜头聚焦。 |
| **终幕导出** | 双轨平权无水印回执单（发给某人 / 留给明早自己）+「合上手账」硬退出，支持删除单条后即时重绘回执与清理 stale PNG。 | 增补“改成适合自己生活的话”认领编辑页、跨周物件 22 秒回忆索引与多语言字体子集导出。 |

---

## 8. 仓库现状核查问题与可验证验收标准

### 8.1 已实测发现的代码与文档矛盾（`ISSUES` 清单）
1. **`soul_journal.gd:1-43` 与 `main.gd:824-827, 1606`**：当前无 `user://soul_state.json`，且直接写入 `LevelData.JOURNAL_DEFAULTS` 写死文案，未反映玩家实际编辑。
2. **`main.gd:405-437`**：`_open_journal()` 固定 `140px` 行高在 `605px` 面板内超过 3 条即溢出；`_confirm_removal()` 直接调用 `child.get_meta("act")`（未判 `has_meta`，且 `main.gd:360` 放置的 `noodle_bowl` 未设 `act` 元数据），且未回滚持久物件状态或处理历史导出 PNG。
3. **`level_data.gd:7-12` 与 `desk_world.gd:16-23, 195-202`**：光标等级上限为 4 级、纪念物槽位仅 6 个，且存在违反非数值化红线的桌面进度条 `love_bar_fill`。
4. **文档版本号漂移**：`04_feishu_aligned_master_blueprint.md:103, 156` 为 `schema_version: 1` 且保留 `.bak` 文件；`05_ultimate_merged_blueprint.md:76` 为 `schema_version: 2`；`00_CHARTER_AND_CONTEXT.md:66` 为 `schema_version: 3`。本规格统一收敛至 `schema_version: 3` 并强制清理 `.bak/.tmp`。

### 8.2 可验证验收标准（待工程实施后逐条实跑验证）
- [ ] **单一真相源与零侧写测试**：通关 1 局并在反复撤回拖回后检查 `user://soul_state.json`，断言 `schema_version == 3`、不含 `hesitation` / `drag_back_count` / `model_inference` 等黑名单键，且 `user://soul.md` 与 `soul_state.json` 条目数 1:1 匹配。
- [ ] **5 步硬删与竞态熔断测试**：注入 `5s` 模拟网络延迟后立即调用 `delete_memory(entry_id)`，断言：(a) `state_epoch` 严格 `+1` 且迟到回调被首行丢弃；(b) 关联 3D 物件瞬间回滚为 `neutral_idle`；(c) `user://` 目录下 `*.tmp` 与 `*.bak` 文件数为 `0`；(d) 历史回执 PNG 被标记/清理且重绘回执不再包含已删文字。
- [ ] **安全轨与零惩罚测试**：开启 `do_not_prompt_reconcile` 且全程以 `Tier A` 静音或零删除通关，断言零父母和解词条生成、零分数评判、`entries` 正常入账。
- [ ] **非数值成长与无水印导出测试**：验证 `love_bar_fill` 已移除，红光标正常完成 Lv.1→Lv.5 形态切换，双轨导出 PNG 不含硬编码水印且“合上手账”按钮直接退回静止封面。
- [ ] **无内存泄漏冒烟**：在 Godot 4.8 运行 `rehearse.tscn` 覆盖创建/删除/重置全流程，`ObjectDB` 与 `Resource` 退出泄漏为 `0`。
---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **唯一权威 Schema v3（关闭 Codex BLOCKER-02）**：本模块废除上文任何平铺顶层草案，**100% 以 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json) 中的 `soul_state_v3_schema` 为唯一真相源**（顶层仅允许 `schema_version: 3`、`active_slot_id`、`slots{}`，`additionalProperties: false`；跨周目图鉴物理隔离于 `user://meta_codex.json`；配置位于 `user://settings.json`）。
2. **因果事实级联清除与先持久化后发布（关闭 Codex BLOCKER-03 & BLOCKER-04）**：
   - 所有玩家行为产生的 `story_fact.confirmed_facts`、`counterpart_knows`、`temporary_spaces`、`closed_boundaries` 与 `player_action.coping_trace`、`withdrawn_drafts`、`observed_kindness` 均强制携带 `source_entry_id`。
   - 删除 `entry_id` 时在纯副本 `next_state` 中**同步级联删除全部归属该 `source_entry_id` 的因果事实**（如删除 `e_lvl04` 后 `n3_meal_received` 立即消失，后续场景绝不再提“上次那份我转你”），原子剔除 `receipt_artifacts` 中含该 ID 的旧回执元数据并自增 `state_epoch += 1`；**必须等 `.tmp` 写盘 + 解析自检 + `rename_absolute` + 清理本事务 `.tmp/.bak` + 重编译 `soul.md` 全部返回 `OK` 后，才切换内存状态并发射 `LedgerBridge.entry_hard_deleted`**。
   - 写盘失败时原样回滚不动内存与 3D 场景并报错；启动遇损坏文件隔离至 `user://soul_state.corrupt.<timestamp>.json` 提示用户，绝不静默清空。
