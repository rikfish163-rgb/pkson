<!-- module_id: M10 | pillar: 玩法与系统 | priority: P0 核心骨架 | status: ISSUES | tags: 多结局重玩, 终幕出口, 现实迁移, 平权矩阵, 物理零残留 -->

# M10｜多周目重玩驱动力、平权多结局矩阵与现实情感迁移闭环设计规格书

> **模块定位**：`M10 Branching & Endgame Designer` · 支柱：`玩法与系统` · 优先级：`P0 核心骨架`  
> **对齐基准**：总宪章 `00_CHARTER_AND_CONTEXT.md` · 统一剧本 `06_out_of_drafts_v61_unified_script.md` · 合流底板 `05_ultimate_merged_blueprint.md` · 既有底座 `unruly_words/`

---

## 一、模块目标与相对旧版（v7.4）的核心跃升对比

`M10` 负责把玩家在 25 天（或 P0 精剪线）中所做的每一次真实编辑、静音陪伴、反扣暂停与边界设立，收束为一个**尊重现实生活复杂性、不打分、不催促、能自然带回现实并激发多周目探索**的终幕与重玩闭环。

| 维度 | 既有原型（v7.4 `unruly_words/` 实测基线） | v8.0 商业独立游戏完整规格（`M10`） |
| :--- | :--- | :--- |
| **终幕出口** | `main.gd:837-860` 砸回车后直接弹出静态 3D《爱意回执单》，无剧情回放与自由驻足空间 | 直入 22.0s 五拍《同一张桌子，三个晚上》真实匹配剪辑（零二次表态），衔接 `N5_LINGER` 四象限温暖房间自由驻足回望三重爱意 |
| **结局结构** | 单一写死文案 `LevelData.JOURNAL_DEFAULTS`（`level_data.gd:59-66`） | **6 种平权终幕变体**（含蓄/赤诚/自我照料/安全边界/暂存抽屉/静音在场），同享 22.0s 镜头规格与全部出口权限，**0 好坏/真假结局标签** |
| **现实外带** | `main.gd:380` 硬编码复制 `「我爱你」`；`main.gd:1424,1459` 导出 PNG 含 `"爱意回执单"` 与 `"字 不 听 话 · 私 人 手 账"` 水印 | **双轨平权无水印外带**（发给现实某人 / 留给明早自己），支持纯文本复制与 1024×1360 实体明信片 PNG，绝不夹带游戏名/广告/代发 |
| **账本与删改** | `soul_journal.gd:1-43` 仅直接写 `user://soul.md`，缺 JSON 单一真相源、多周目隔离与 `.bak` 清理 | `user://soul_state.json`（`schema_version: 3`）单向编译 `user://soul.md`，支持 `active_slot_id + slots{}` 多槽位（`slot_1..3` + `p0_showcase`） + 5 步物理零残留硬删（含 3D 物件回滚） |
| **退场与重玩** | `_leave_here()`（`main.gd:383-391`）仅隐藏按钮；无多周目保存、无跨周纪念物陈列 | 体面**「合上手账」硬退出**（零续聊、零留存挽留）+ **零羞辱多周目重玩体系**（探索 `L1–L6 × A–G/M` 因果余波与 `QUAD_SHELF` 纪念物手账） |

---

## 二、多周目重玩驱动力架构（零羞辱 · 因果好奇驱动）

商业独立叙事游戏（对标 *Unpacking* × *Florence*）的二周目/三周目动力，绝不来源于“收集率 3/18”或“解锁真结局”，而来源于**生活切片的可验证差异**与**桌上物件的无声陪伴**。

### 1. 三大核心重玩驱动力
1. **换一种生活处境（`L1–L6` 生活切片重体验）**：玩家首周目可能通过桌边便签无感进入 `L2 工作与独居`，二周目从同一碗凉面 `N0` 起步，翻看另一张桌边便签即可进入 `L4 育儿与持续照护` 或 `L5 退休与关系变化`，体验截然不同的日常压力源与台词槽位。
2. **验证动作与留白的跨周真实因果（反事实探索）**：
   - 验证 `N0`「先热面不解释」vs「划删坦白」vs「直接反扣熄屏」在终幕 `Beat 1-2` 带来的不同镜头切入边（筷套纸边 / 手机屏笔迹 / 手机背边）；
   - 验证 `N3`「接受带饭（写入 `n3_meal_received`）」vs「选 `F` 写入 `temporary_spaces`」vs「`Day 12` 显式 `[免打扰并折叠]` 写入 `closed_boundaries`」如何改变 `N4_PRE` 桌上的洗净保温袋、转账金额或永久锁死关系通道；
   - 验证 **“全部保留不删 / 划到一半反向拖回 / 静音 3 秒长按”** 是否真的零惩罚且能走出完全不同的终幕变体。
3. **点亮全套桌面纪念物与手账页（`QUAD_SHELF` 陈列架）**：
   - 依托 `desk_world.gd` 现有 `SOUVENIR_SLOTS` 与 `model_slots.gd` 24 个 `.glb` 槽位（映射 22 件叙事纪念物），建立跨周目公共陈列架 `shelf_archive`（物理对应 `QUAD_SHELF`）。
   - **零羞辱硬规则**：陈列架只静静摆放已经见证过的物件（如：温热汤碗、小猫摆件、洗净保温袋、折叠便签、绿植新芽、纸质挂历页、蜡封信笺），点击可回看当时那句话；**严禁出现 `3/13`、百分比进度条、灰色剪影锁孔、成就弹窗或“未解锁提示”**。

### 2. 多周目隔离与单局主权规则
- **新建周目入口**：终幕合上手账后，封面提供柔和按钮「再翻开新的一页」（在 `slots{}` 中开启独立新槽位 `slot_2/slot_3`，跨周目纪念物陈列独立存于 `user://meta_codex.json`）；玩家亦可随时在桌面菜单浏览「旧手账」回看或对任意单局条目执行 **5 步物理零残留硬删**。
- **跨周不串戏**：新周目 `N0` 永远回到完全一致的起点（`Day 1 · 23:47` 同一碗凉面与第六版草稿），绝不把上一周目的 `do_not_prompt_reconcile` 以外的剧情记忆偷带进下一周目对话。

---

## 三、6 种平权终幕变体矩阵（0 好坏/真假标签）

### 1. 确定性纯函数解析器（零心理侧写）
严禁使用停留时长、划动速度、撤回次数（`drag_back_count`）或字号推断人格。终幕变体仅在 `ACT3` 完成提交或反扣进入 `N5_FINALE` 时，由纯函数 `resolve_finale_variant(run)` 读取当前 `RunLedger` 的**已提交客观事实**按优先级确定性裁决：

```text
resolve_finale_variant(run):
  1. 若 run.closed_boundaries 非空，或 (do_not_prompt_reconcile 生效且 ACT3 对象避开伤害亲属指向安全第三人/自己)
     -> END_FIRM_BOUNDARY
  2. 否则若 ACT3 末次草稿写入 run.withdrawn_drafts 且 status == "folded"（反扣/暂存抽屉未发送）
     -> END_FOLDED_DRAWER
  3. 否则若 N0~ACT3 中玩家触发 Tier A 静音在场 / 3秒长按温热物件 / 原句零删除保留占主导
     -> END_QUIET_PRESENCE
  4. 否则若 run.n0_snapshot.heated_noodle == true 且 ACT3 外带/落点指向 self（自我照料锚点占主导）
     -> END_SELF_CARE_ANCHOR
  5. 否则若 ACT3 已发送文本保留 >= 50% 核心用词片段（含松手前反向拖回后最终留下的完整真心）
     -> END_CANDID_GIFT
  6. 否则（ACT3 已发送文本划除了显性压力词，保留克制体谅短句）
     -> END_UNSPOKEN_WARMTH
```

### 2. 六大平权变体全景对照表

| 变体 ID（仅内部使用，绝不向玩家展示） | 真实触发事实条件 | `Beat 4`（13.5–18.0s）匹配画面槽位 | `N5_LINGER` 房间余波与桌面焦点物件 | 默认双轨外带预填倾向（玩家可任意切换） | 镜头时长与平权等级 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`END_UNSPOKEN_WARMTH`**<br>（含蓄留白） | ACT 3 划去露骨重词、发送克制体谅句（如「不用招呼」「先吃饭」） | 特写对方回信震动后轻放桌角的温水杯与半折短笺 | 桌上留有回执便签与轻微折痕，氛围清朗不压人 | 优先预亮「发给现实某人」（低羞耻轻句） | **22.0s · 100% 平权** |
| **`END_CANDID_GIFT`**<br>（赤诚落笔） | ACT 3 保留完整心意或反向拖回后发出「我爱你/特意试了三次」 | 红光标/实体落笔定格 -> 晨光打在完整展开的纸面与双碗旁 | 纸面文字舒展无划痕，双份餐具/绿植静立晨光中 | 优先预亮「发给现实某人」（完整心意句） | **22.0s · 100% 平权** |
| **`END_SELF_CARE_ANCHOR`**<br>（自我照料优先） | N0 先热面且 ACT 1–3 核心落点均先照顾自己作息/热食 | 镜头沿筷套折痕切入热气未散的汤碗与整洁工位/日程本 | `QUAD_KITCHEN_CORNER` 留有明早食材/温水，节奏松弛 | 优先预亮「留给明早的自己」 | **22.0s · 100% 平权** |
| **`END_FIRM_BOUNDARY`**<br>（安全边界锁死） | 存在永久 `closed_boundaries` 或开启 `do_not_prompt_reconcile` 转向安全对象 | 熄灭的旧聊天窗折叠退场 -> 硬切安全好友消息或安静绿植窗台 | 干扰通道保持安静锁闭，`QUAD_DESK` 无多余未读红点 | 安全轨转向安全亲友或「留给明早自己」 | **22.0s · 100% 平权** |
| **`END_FOLDED_DRAWER`**<br>（暂存抽屉） | ACT 3 完成编辑后选择反扣手机或放入手账抽屉（`folded`） | 纸面/手机轻轻合拢滑入 `QUAD_SHELF` 木抽屉，蜡印微暖 | 抽屉角露出一截温柔纸边，点开可见“未发但已写完”草稿 | 默认高亮「留给明早的自己」或二次微调复制 | **22.0s · 100% 平权** |
| **`END_QUIET_PRESENCE`**<br>（静音在场） | 全程偏好 Tier A 静音、3 秒长按温热物件与不删原句陪伴 | 3 秒温热光晕推进 -> 两只微暖茶杯无言并排在晨光木桌上 | 全屋维持极低文本噪点，仅靠光影与声景回应轻触 | 提供极简短句或无字留白明信片 | **22.0s · 100% 平权** |

---

## 四、终幕闭环状态机与交互流程

### 1. 状态机流转（Mermaid）

```mermaid
stateDiagram-v2
    [*] --> ACT3_COMMIT : "Day 25 完成最后一次划删/保留/反扣"
    ACT3_COMMIT --> N5_FINALE : "零二次表态直接触发 resolve_finale_variant"
    
    state N5_FINALE {
        [*] --> Beat1_2_N0 : "0.0-7.5s 只读 n0_snapshot"
        Beat1_2_N0 --> Beat3_Act1_2 : "7.5-13.5s 运动峰值1帧硬切 (life_pack+actions_done)"
        Beat3_Act1_2 --> Beat4_Act3 : "13.5-18.0s 匹配6种变体真实结果"
        Beat4_Act3 --> Beat5_Pullback : "18.0-22.0s 唯一镜头拉远·背影呼吸落定"
    }
    
    N5_FINALE --> N5_LINGER : "22.0s 平滑落入 Day 25 晨光房间"
    
    state N5_LINGER {
        [*] --> ExploreRoom : "自由点击 QUAD_DESK / WINDOW / KITCHEN / SHELF"
        ExploreRoom --> TrioJournal : "翻阅《二十五天，留下来的三样东西》"
        TrioJournal --> ZeroResidueDelete : "可选: 5步物理零残留删除单条"
        ZeroResidueDelete --> TrioJournal : "级联回滚3D物件+重算soul.md"
        ExploreRoom --> RealityExport : "打开双轨无水印外带"
        RealityExport --> ExportText : "轨道1/2: 纯文本复制(0水印)"
        RealityExport --> ExportPNG : "轨道1/2: 1024x1360 明信片PNG(0水印)"
    }
    
    N5_LINGER --> CLOSE_JOURNAL : "点击主按钮「合上手账」"
    CLOSE_JOURNAL --> TITLE_STATIC : "0.8s 合本动效 -> 归位静止封面(无续聊/无挽留)"
```

### 2. 《同一张桌子，三个晚上》五拍 22.0s 匹配剪辑规格
严格遵守 `06_out_of_drafts_v61_unified_script.md` 去伪造铁律（总长锁定 `22.0s`，禁止空气飘字，禁止把后期物件倒塞回第一晚）：
- **Beat 1–2（0.0–7.5s｜Day 1 起点锚定）**：只读取 `n0_snapshot`。若 `n0_snapshot.struck_tokens` 非空（且未因删页清空），从手机屏/纸面真实删除线切入；若只热面拆筷未碰手机，沿拆开的筷套纸边切入；若直接反扣，沿手机背面磨损边缘切入。
- **Beat 3（7.5–13.5s｜ACT 1–2 真实演变）**：以运动峰值 **1 帧硬切** 切入本局 `life_pack`（`L1–L6`）与 `actions_done` 实际生成物件（例如 `n3_meal_received` 才摆洗净保温袋；`L4_1` 摆晾架奶瓶；未发生绝不补拍）。
- **Beat 4（13.5–18.0s｜ACT 3 变体落点）**：严格按 `finale_resolution.variant_id` 展示发出的短信、折痕进抽屉的草稿、永久静默的旧群组折叠边、或写给明早自己的便签。
- **Beat 5（18.0–22.0s｜全场唯一拉远）**：机位缓慢后退，首次（且唯一一次）看见坐定的主角背影（保持隔一层距离，不露正脸），肩部微幅呼吸与放杯/合本动作落定；窗外或隔壁响起 `0.5s` 真实生活声响（如楼道关门/水壶声），停顿 `0.5s` 后安稳坐在桌边，**零旁白、零总结字幕**。

### 3. `N5_LINGER` 温暖房间自由驻足与三重爱意回望
22 秒剪辑结束后，控制权无缝交还玩家，镜头停在 Day 25 晴朗晨光的温暖房间：
- **四象限漫游交互**（对应 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF`）：玩家可点击本局留存的三件代表物件，每件物件轻声呼应三重爱意之一（① 自爱 / ② 被爱 / ③ 去爱），且全程保持**故事中普通人视角**，绝不强行说教“其实他就是你”。
- **《二十五天，留下来的三样东西》手账页**：三栏并列展示本局真实保留与划删轨迹（`kept_segments` 与 `struck_segments`），页底提供两项完全自愿操作：
  1. **「改成一句适合自己生活的话」**：玩家主动认领并微调后，该条目 `opt_in_reality` 置为 `true`；不认领亦算 100% 完整通关。
  2. **单条移除（5 步物理零残留硬删）**：与游玩期一致，支持在终幕随时抹去不愿留存的一页，触发 `entries` 硬删 + `state_epoch += 1` + 3D 纪念物同步消失 + 清理 `.bak/.tmp` + 重新编译 `user://soul.md`。

### 4. 双轨无水印现实外带 & 体面「合上手账」硬退出
- **双轨 100% 平权外带（从桌角未封口明信片/便签打开）**：
  - **轨道 A｜「发给现实里的某个人」**：默认承载玩家在 `ACT3`（或认领改写后）的真实句子，提供低压力退路后缀可选拼入（如 `“不用急着回”`，默认可一键去掉）；
  - **轨道 B｜「留给明早的自己」**：面向明早打开备忘录或桌面的自己（如 `L1–L6` 对应自我照料句），权限与视觉分量与轨道 A 完全一致；
  - **两种导出形态（绝对无水印、绝不代发）**：
    1. **纯文本复制**：`DisplayServer.clipboard_set(clean_text)` 仅写入句子本身，**严禁夹带游戏标题《字不听话》、手账字样、网址、标签或落款**；
    2. **实体明信片 PNG（`1024×1360`）**：离线渲染高质感暖米纸纹 + 玩家句 + 极淡日期微戳（可选关闭），**严禁出现当前 `main.gd:1459` 中的 `"字 不 听 话    ·    私 人 手 账"` 字样与强制标题 `"爱意回执单"`**。桌面端打开保存目录，移动端明确提示已存入私有目录/支持系统相册保存或截屏，绝不调用社交 SDK 代发。
- **体面「合上手账」硬退出**：
  - 角色轻声告别（`“这几周你留下的话我都放在本子里了。本子在你这儿，我要去过我的日子了。”`）。
  - 唯一收束主按钮为**「合上手账」**：点击播放 `0.8s` 纸页合拢与轻声木桌落定音效，清理当幕内存临时轨迹后归位至静止封面（或退出应用）。**彻底禁止**：无限 AI 续聊输入框、“再生成一句更懂你的话”按钮、重玩好感继承数值、以及“我想你了”离线推送。

---

## 五、核心数据结构与接口契约

### 1. `user://soul_state.json`（`schema_version: 3`）权威契约
由 `SoulJournal`（`unruly_words/scripts/soul_journal.gd`）独占读写，并**单向编译** `user://soul.md`：

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 22,
      "calendar_day": 25,
      "current_node_id": "LVL_18",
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
            "fact_id": "finale_imprint_done",
            "source_entry_id": "e_lvl17",
            "day": 25
          }
        ],
        "counterpart_knows": [
          {
            "target": "xiaolin",
            "fact_id": "finale_imprint_done",
            "source_entry_id": "e_lvl17",
            "day": 25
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
            "node_id": "LVL_18",
            "tag": "D",
            "delivery": "sent",
            "source_entry_id": "e_lvl17"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl17",
            "node_id": "LVL_18",
            "act": 4,
            "day": 25,
            "column": "loving_others",
            "quadrant": "QUAD_DESK",
            "verb": "VERB_IMPRINT",
            "kept_segments": [
              "我爱你。"
            ],
            "struck_segments": [],
            "bound_prop_id": "prop_wax_letter",
            "delivery_state": "sent",
            "opt_in_reality": true
          }
        ],
        "withdrawn_drafts": [
          {
            "draft_id": "wd_act3",
            "node_id": "LVL_16",
            "source_entry_id": "e_lvl17",
            "text": "有空看一眼就行。",
            "day": 24,
            "status": "folded"
          }
        ],
        "observed_kindness": []
      },
      "room_props": {
        "prop_wax_letter": {
          "state": "amber_sealed",
          "bound_entry_id": "e_lvl17"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```
> **三域物理隔离校验**：`model_inference` 严禁持久化落盘；`shelf_archive` 仅记录客观已见证的 `life_pack` / `keepsakes` ID，绝不存收集率、分数或未解锁清单。

### 2. 上下游模块精确接口契约

| 方向 | 对接模块/组件 | 接口 / 信号 / 数据契约 | 关键约束 |
| :--- | :--- | :--- | :--- |
| **上游输入** | 叙事导演与分流（`L1–L6 × A–G/M`） | `RunLedger`（`n0_snapshot`, `life_pack`, `route_resolution`, `actions_done`, `withdrawn_drafts`, `closed_boundaries`, `safety_boundaries`） | `M10` 不得修改前置剧情因果；子女事实只由 `n2_option in ("L5_3", "L4_1")` 实时推导 |
| **上游输入** | 6 大物理文字动词层（`VERB_*`） | 提交结果结构体 `{line_id, kept_segments, struck_segments, delivery: "sent" \| "folded" \| "silent", used_verbs: Array[VERB_*]}` | 反向拖回（`VERB_STRIKE` 实时消退）只在内存渲染浅痕，严禁向 `M10` 上报撤回次数或思考时长 |
| **下游输出** | 3D 房间与镜头演出（`desk_world.gd` / `N5_FINALE`） | `play_matchcut_finale(variant_id: String, replay_beats: Array)`、`set_linger_quadrants(quads: [QUAD_DESK, QUAD_WINDOW, QUAD_KITCHEN_CORNER, QUAD_SHELF])` | `Beat 1-2` 严禁出现 `ACT1-3` 道具；删除记录时通过 `bound_entry_id` 同步清理 `SOUVENIR_SLOTS` |
| **下游输出** | 导出与本地存储（`SoulJournal`） | `export_clean_text(track, text)`、`export_postcard_png(track, text, include_date)`、`delete_memory_5step(run_id, entry_id)`、`close_journal_hard_exit()` | 复制与 PNG 导出严格 0 水印；5 步删除必须递增 `state_epoch` 并清理 `.bak` 与 `.tmp` |

---

## 六、P0 赛前路演版 vs V1.0 完整正式版范围切分

| 功能子项 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（商业完整体） |
| :--- | :--- | :--- |
| **账本与 5 步硬删** | `soul_journal.gd` 升级为 `user://soul_state.json`（含 `slots[active_slot_id]`）单向编译 `user://soul.md`，补全 `.bak/.tmp` 清理与 3D 纪念物级联回滚；废除 `JOURNAL_DEFAULTS` 写死文本 | 完整开放 `slots{}` 多周目归档浏览、旧手账单局重访与跨周目 `shelf_archive` 独立清理 |
| **终幕与多结局** | 保留 `unruly_words/` 实体回车砸下 + 动态读取玩家真实编辑内容；按 `kept/folded/safety` 映射温和结语（不贴好坏标签） | 完整落地 6 种平权变体纯函数解析 + 22.0s 五拍《同一张桌子，三个晚上》匹配剪辑 + `N5_LINGER` 四象限漫游 |
| **双轨现实外带** | 改造 `main.gd` `end_panel` 与 `_render_receipt_content()`：**去掉 PNG 底部游戏名水印**，提供「发给某人 / 留给明早自己」双轨纯文本复制与无水印明信片 PNG | 增加双面明信片翻面预览、多字体纸纹皮肤（含长辈 1.35 倍清晰大字版）与移动端相册保存适配 |
| **硬退出与多周目** | 新增体面**「合上手账」**按钮（归位 `TITLE` / 退出）；三笔短笺与六关故事（含 4 便签切换 + 安全开关）可顺畅重启新一局 | 开放 `QUAD_SHELF` 全套 22 件纪念物（映射至 24 `.glb` 槽位）无羞辱纪念物陈列与 `L1–L6 × A–G/M` 全量多周目重玩回响 |

---

## 七、可验证验收标准（区分实测现状与目标）

1. **当前代码实测现状（基线证据）**：
   - `unruly_words/scripts/soul_journal.gd:1-43` 仅直接维护 `user://soul.md`（无 `soul_state.json`、无多周目结构、`_save_md` 仅清理 `.tmp` 未清理 `.bak`）。
   - `unruly_words/scripts/main.gd:380` 硬编码 `DisplayServer.clipboard_set("我爱你")`，`main.gd:1424,1459` 在回执单 PNG 上绘制 `"爱意回执单"` 与 `"字 不 听 话    ·    私 人 手 账"` 水印。
   - `unruly_words/scripts/main.gd:854-855` 仍读取 `level_data.gd:59-66` 的 `JOURNAL_DEFAULTS`，未接入多结局解析与 22s 匹配剪辑。
2. **P0 交付可验证目标**：
   - 自动化校验：扩展 `tests/rehearse.gd` 断言，验证删除一条手账后 `user://soul_state.json`、`user://soul.md` 同步移除，关联 `souvenirs_root` 子节点销毁，且 `user://` 目录下无遗留 `.bak` / `.tmp` 文件。
   - 剪贴板与 PNG 校验：分别触发「发给现实某人」与「留给明早自己」导出，验证剪贴板文本与 `1024×1360` PNG 图像中均不含 `"字不听话"`、`"手账"` 或广告字样。
   - 退出校验：点击「合上手账」后在 `0.8s` 动画后返回 `Phase.TITLE`（或安全退出），全程不弹出 AI 续聊框或留存提示。
3. **V1.0 交付可验证目标**：
   - 运行 6 组脚本化输入回归测试，确认 6 种 `variant_id` 均可稳定触发对应 `Beat 1-4` 资产清单且总播放时长误差在 `22.0s ± 0.2s`。
   - 盲测验收（建议 16 名（2 轮分层）跨年龄受试者）：二周目切换 `L1–L6` 与不同边界动作时，无一人感知到“成绩评分/收集不足羞辱”，且能自主分辨并带走真实贴合自身处境的一句话。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
