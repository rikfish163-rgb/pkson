<!-- module_id: M19 | pillar: 技术与架构 | priority: P0 核心骨架 | status: ISSUES | tags: Godot架构, 模块化重构, 零内存泄漏, 信号总线, 双轨同源 -->

# M19 · Godot 4.8 模块化客户端总架构、信号总线与零泄漏生命周期规格书

> **模块编号**：`M19` | **所属支柱**：技术与架构 | **引擎基准**：Godot `4.8.stable`（`GL Compatibility` 最大公约数渲染底座 + 桌面增强档）  
> **对标基线**：`582e3ed`（`unruly_words/scripts/main.gd` 1625 行单体原型）→ 演进为支撑 **5 幕 18 章 + 4 空间幕间 + `6×(7+1)` 语境包 + 3 分钟 P0 路演同源切片** 的商业级独立游戏客户端架构。

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升对比

当前 `unruly_words/` 原型已验证 3D 纯鼠标物理字块与三笔短笺的核心手感，但在架构层存在四类阻断商业化扩展的瓶颈（已于源码实测核验）：
1. **1625 行巨石 `main.gd`**：将流程状态机（`Phase`）、3D 光标与射线输入、Programmatic HUD/手账弹窗、6 关硬编码关卡与动词分支（`level_idx == 0..5`）、粒子 VFX、`SubViewport` 回执导出及冒烟测试全部耦合在单文件内。
2. **资源与对象生命周期隐患**：`docs/research/blueprints/07_grand_unified_master_synthesis.md:21` 记录了早期 `17 ObjectDB / 6 Resource` 退出泄漏；虽在 `HEAD(582e3ed)` 实测 `godot --headless --path unruly_words -- --smoke-test` 与 `rehearse.tscn -- --rehearse --six` 返回 `EXIT:0`，但源码中仍残留 4 个高危泄漏载体：`model_slots.gd:4` 无清理钩子的 `static var _tex_cache`、`main.gd:447` 挂在 `act_root` 下而不随词块销毁的 `SubViewport`、`main.gd:574/592/617` 与 `desk_world.gd:288` 及 `letter.gd:137` 的分散创建的节点绑定 `Tween`（退出前须统一 `kill()` 避免回调触达已释放节点），以及 `main.gd:1568` 在 `queue_free()` 未冲刷帧时直接 `get_tree().quit()`。
3. **非数据驱动与硬编码文案**：`level_data.gd:59-66` 与 `main.gd:824-855` 写死 `JOURNAL_DEFAULTS`，`soul_journal.gd` 无 `user://soul_state.json`（`schema_version: 3`）与 5 步硬删事务。
4. **全局时间缩放顿帧**：`main.gd:623` 使用 `Engine.time_scale = 0.0` 会冻结 `_physics_process` 物理步进与依赖场景时间的 `Tween` 淡变（注：Godot `AudioStreamPlayer` 本身不受 `time_scale` 影响，仍需改为 35ms 局域词块顿帧以保流畅）（违反 M14 规范）。

| 架构维度 | v7.4 原型现状（实测基线） | v8.0 商业级客户端架构（M19 目标） |
| :--- | :--- | :--- |
| **代码组织** | `main.gd` 1625 行 + 8 个平铺脚本 | **7 层清晰目录**：`core/`、`domain/`、`world/`、`mechanics/`、`ui/`、`audio/`、`data/`，单文件 `<= 350` 行 |
| **Autoload 数量与职责** | `Sfx`、`SoulJournal`（2 个，缺统一事件总线与账本状态机） | **严格最小化 3 个 Autoload**：`EventBus`（三桥信号路由）、`SoulLedger`（唯一真相源）、`AudioDirector`（混音池） |
| **关卡与动词耦合度** | `main.gd:706-713` 与 `1235-1360` 硬编码 `match idx` 与 `level_idx ==` | `WordBoard` + **6 个独立 `VerbController` 插件** + 数据驱动 `SceneSpec`（`0` 处 `level_idx` 判断） |
| **核心领域可测性** | 词块拼接、结局判断与 Node3D 渲染强耦合，无法脱离场景树单测 | `domain/` 全部为纯 `RefCounted`（零 `Node` 依赖），可在 headless 毫秒级跑完 Token 代数与 64 格路由校验 |
| **内存与句柄释放** | `SubViewport` 孤儿、`static _tex_cache` 永驻、分散创建的节点绑定 `Tween`（退出前须统一 `kill()` 避免回调触达已释放节点）、急停退出 | `LifecycleGuard` + `TileTextureBaker`（烘焙后即时释放 `SubViewport`）+ `FxObjectPool` + 4 步退出冲刷，确保 **`0 WARNING / 0 ERROR`** |
| **双轨交付形态** | 仅 3 笔短笺 + 6 关固定演示 | **`GameMode.SHOWCASE_P0` 与 `GameMode.FULL_V1` 同源驱动**，共享同一 `AppRoot`、房间与账本内核 |

---

## 2. 目录分层、场景树拓扑与 Autoload 最小化原则

### 2.1 目录架构规划（`unruly_words/`）

```text
unruly_words/
├── project.godot                 # 1280x720 横屏基准, GL Compatibility 最大公约数, 3 个 Autoload
├── scenes/
│   ├── main.tscn                 # AppRoot 唯一主入口 (兼容现有 run/main_scene)
│   ├── world/
│   │   ├── room_world.tscn       # 四象限 3D 房间 (QUAD_DESK/WINDOW/KITCHEN_CORNER/SHELF)
│   │   └── letter_stage.tscn     # 序幕/三笔短笺实体纸面子场景
│   └── ui/
│       ├── hud_root.tscn         # HUD + 无障碍面板 + 手账抽屉 + 终幕双轨导出面板
│       └── title_overlay.tscn    # 封面入口 (P0 路演直达 / V1.0 5 幕续玩与新开周目)
├── scripts/
│   ├── core/
│   │   ├── app_root.gd           # <=180 行：挂载子系统、解析 CLI (--smoke-test/--rehearse/--p0)、驱动退出冲刷
│   │   ├── event_bus.gd          # [Autoload] 持有 RoomBridge / LedgerBridge / AudioBridge
│   │   ├── game_flow_fsm.gd      # 5 幕 18 章 + 4 幕间 + 终幕匹配剪辑 + 后日谈 + P0 切片状态机
│   │   ├── input_router.gd       # 统一鼠标/单指触控/键盘无障碍 -> VerbIntent (零 WASD!)
│   │   └── lifecycle_guard.gd    # Tween/Timer/SubViewport/静态缓存统一注册与确定性销毁
│   ├── domain/                   # 纯 GDScript (extends RefCounted)，零 Node/RenderingServer 依赖
│   │   ├── token_algebra.gd      # Build(T, kept_indices, insert_pos, insert_text) 确定性词块构造
│   │   ├── route_resolver.gd     # L1-L6 x A-G/M 64 格路由 + 安全护栏 Tier A-D + resolve_finale_variant
│   │   ├── state_ledger.gd       # [纯 RefCounted 领域内核，由 `core/soul_ledger_autoload.gd` (`extends Node`) 唯一持有] schema_version=3 账本、三域隔离、5步硬删、单向 soul.md
│   │   └── calendar_clock.gd     # Day 1-25 单调绝对日历与三线解耦 (自然时间 x 因果事件 x 关系余波)
│   ├── world/
│   │   ├── room_world.gd         # 升级自 desk_world.gd：四象限坐标锚点、4+1 光照相、移除 love_bar_fill
│   │   ├── camera_rig.gd         # M13：8 机位状态机、指数阻尼、拖拽期 raycast 锁、Trauma² 震屏、16:9/21:9/窄窗横屏 FOV 补偿
│   │   ├── prop_registry.gd      # 22 件跨周纪念物外键管理 (prop_id <-> bound_entry_id) 与中性态回滚
│   │   ├── model_slots.gd        # 24 个 .glb 热替换槽位 + 显式 clear_cache() 释放钩子
│   │   ├── ritual_controller.gd  # M08：四象限 8 大触感仪式状态机 (含 6s/8s 静置等价推进)
│   │   └── vfx_coordinator.gd    # M14：35ms 局域顿帧 (冻结词块物理而不停 Engine.time_scale)、FxObjectPool
│   ├── mechanics/
│   │   ├── word_board.gd         # 词块节点池、OBS_* 8 类障碍、TileTextureBaker、桌面射线投影
│   │   ├── verb_controller.gd    # 动词插件基类 (on_intent / tick / cancel / commit)
│   │   ├── verb_strike.gd        # VERB_STRIKE：按住预览墨迹、反向拖回 >=45% 消退、松手结算
│   │   ├── verb_reorder.gd       # VERB_REORDER：越过 OBS_BOLT 铁钉重新排序
│   │   ├── verb_wedge.gd         # VERB_WEDGE：撑开字缝 + 标点楔入锁止
│   │   ├── verb_marquee.gd       # VERB_MARQUEE：框选剥离/磁力线剪断 + 移动端/无障碍一键框选
│   │   ├── verb_corral.gd        # VERB_CORRAL：害羞逃逸词 + 1.2s 静置安抚锚定
│   │   └── verb_imprint.gd       # VERB_IMPRINT：Lv.5 光标塌缩落笔成「我」+ 物理回车砸下 + 0.8s 蜡封
│   ├── ui/
│   │   ├── hud_controller.gd     # 顶部工作台、非剧透 3 阶提示胶囊、无障碍字体/减动效响应
│   │   ├── journal_drawer.gd     # 活页手账 Stage 1-5、#ID 溯源聚焦跳转、5 步删除二次确认
│   │   └── receipt_exporter.gd   # 1024x1360 池化导出 SubViewport、双轨无水印 PNG、stale PNG 清理
│   ├── audio/
│   │   └── audio_director.gd     # [Autoload] 升级自 sfx.gd：6 总线混音（Master/BGM/Ambience/SFX/UI/Voice）、16 声道池（对齐 R-07 与 M15）、Lv.1-5 音高曲线、确定性 shutdown
│   └── data/
│       └── content_catalog.gd    # SceneSpec / InterludeSpec / L1-L6 语境包 JSON/Resource 加载与校验
└── tests/
    ├── smoke_suite.gd            # 替代原 main.gd 内嵌测试：纯逻辑单测 + 物理动词回归 + 0 泄漏断言
    └── rehearse.gd               # 真实视口输入回放测试 (保持向后兼容)
```

### 2.2 运行时场景树（SceneTree）层级图

```mermaid
flowchart TD
    Root["SceneTree Root"] --> AL1["EventBus (Autoload · 纯信号三桥)"]
    Root --> AL2["SoulLedger (Autoload · schema_version=3 真相源)"]
    Root --> AL3["AudioDirector (Autoload · 6 总线音频池（16 声道）)"]
    Root --> AppRoot["AppRoot (main.tscn · Core 协调壳)"]

    AppRoot --> Flow["GameFlowFSM (流程与双轨路由)"]
    AppRoot --> Input["InputRouter (输入归一 -> VerbIntent)"]
    AppRoot --> Guard["LifecycleGuard (资源/Tween/VP 看门狗)"]
    AppRoot --> Catalog["ContentCatalog (静态剧本数据缓存)"]

    AppRoot --> RoomWorld["RoomWorld (3D 四象限主世界)"]
    RoomWorld --> CamRig["CameraRig (8 机位 + 自适应 FOV)"]
    RoomWorld --> Quads["QUAD_DESK / WINDOW / KITCHEN_CORNER / SHELF"]
    RoomWorld --> Props["PropRegistry (22 跨周纪念物 + 24 .glb 槽位)"]
    RoomWorld --> Rituals["RitualController (8 大触感仪式)"]
    RoomWorld --> Board["WordBoard (词块池 + 6 VerbController + 光标实体)"]
    RoomWorld --> Vfx["VfxCoordinator + FxObjectPool"]

    AppRoot --> UiLayer["CanvasLayer (UiRoot)"]
    UiLayer --> Title["TitleOverlay"]
    UiLayer --> Hud["HudController (提示/框选辅助/暂停)"]
    UiLayer --> Journal["JournalDrawer (活页手账 + #ID 跳转)"]
    UiLayer --> Exporter["ReceiptExporter (独立 SubViewport 导出器)"]
```

### 2.3 Autoload 职责最小化原则（3 条铁律）

1. **禁止业务节点进 Autoload**：除 `EventBus`、`SoulLedger`、`AudioDirector` 外，严禁把 `CameraRig`、`WordBoard`、`HudController` 设为 Autoload；一切视觉与玩法状态挂在 `AppRoot` 场景树内，支持零污染重新开局或返回封面。
2. **Autoload 禁止持有场景树节点强引用**：`SoulLedger` 与 `EventBus` 绝不缓存任何 `Node3D`、`Control` 或 `MeshInstance3D` 引用；跨层交互只传 `String` ID（`prop_id`、`entry_id`、`quad_id`）与不可变值字典（`Dictionary`）。
3. **显式 `shutdown()` 契约**：3 个 Autoload 均实现 `prepare_shutdown() -> void`，在游戏退出或测试收尾时由 `AppRoot` 按逆依赖顺序主动清空引用与音频流，不依赖进程强杀。

---

## 3. 严格信号总线契约（`RoomBridge` / `LedgerBridge` / `AudioBridge`）

`EventBus`（Autoload）内部拆分为三个强命名内部信号桥对象（`EventBus.room`、`EventBus.ledger`、`EventBus.audio`），彻底消除跨脚本 `get_node()` 与 `main.gd` 直接调用私有方法的网状耦合。

### 3.1 三桥信号与契约全表

| 信号桥 | 信号 / 方法签名 | 发射方 | 消费方 | 刚性不变量与防漂移约束 |
| :--- | :--- | :--- | :--- | :--- |
| **`RoomBridge`** | `signal camera_focus_requested(cam_id: String, quad_id: String, instant: bool)` | `GameFlowFSM` / `JournalDrawer`（`#ID` 溯源） | `CameraRig` | `quad_id` 必属 `QUAD_DESK \| QUAD_WINDOW \| QUAD_KITCHEN_CORNER \| QUAD_SHELF`；拖拽期间 `CameraRig` 自动锁死射线基准矩阵 |
| **`RoomBridge`** | `signal light_phase_changed(light_phase: String, duration: float, act_idx: int)` | `GameFlowFSM` / `RitualController` | `RoomWorld` / `VfxCoordinator` | 遵循 M11 五幕 `4+1` 光照相；废除原 `love_bar_fill` 进度条更新 |
| **`RoomBridge`** | `signal verb_intent_dispatched(intent: Dictionary)` | `InputRouter` | `WordBoard` / 激活的 `VerbController` | 统一 `{verb_hint, pointer_phase, screen_pos, desk_pos, is_secondary, input_source}`，触控/鼠标/键盘无障碍同源注入 |
| **`RoomBridge`** | `signal verb_feedback_emitted(evt: Dictionary)` | `VerbController` | `VfxCoordinator` / `AudioBridge` | 含 `VERB_STRIKE` 实时进度 `strike_coverage`（反向拖回实时衰减）与 `calm_progress` |
| **`RoomBridge`** | `signal scene_completed(commit_payload: Dictionary)` | `WordBoard` / `RitualController` | `GameFlowFSM` / `SoulLedger` | 遵循 M06 `SceneCommitPayload`，允许多解及 `RETREAT_AFTERMATH` 平权推进 |
| **`LedgerBridge`** | `signal entry_committed(entry_id: String, state_epoch: int, payload: Dictionary)` | `SoulLedger` | `PropRegistry` / `JournalDrawer` / `HudController` | 仅持久化 `story_fact` 与 `player_action`；**严禁**出现 `model_inference`、`hesitation_ms` 或 `drag_back_count` |
| **`LedgerBridge`** | `signal entry_hard_deleted(entry_id: String, state_epoch: int, affected_props: Array[String])` | `SoulLedger` | `PropRegistry` / `JournalDrawer` / `ReceiptExporter` | 原子 5 步硬删完成后触发：`state_epoch` 严格 `+1`，受影响 3D 物件瞬间回滚 `neutral_idle`，清理 stale PNG |
| **`LedgerBridge`** | `signal prop_state_changed(prop_id: String, quadrant: String, new_state: String, bound_entry_id: String)` | `SoulLedger` / `PropRegistry` | `RoomWorld` / `ModelSlots` | 下一幕渲染前必过 `StateLedger.has_active_cause(prop_id)` 校验，杜绝“未收饭却还旧账”穿帮 |
| **`LedgerBridge`** | `signal cursor_stage_changed(new_stage: int, unlocked_verb: String)` | `SoulLedger` / `GameFlowFSM` | `WordBoard`（实体光标）/ `AudioDirector` | `new_stage` 为 `1..5`（M04 弧光），驱动光标几何尺寸、`Halo1/2/3` 及 Lv.5 压印「我」蜕变 |
| **`LedgerBridge`** | `signal safety_boundary_changed(rule_id: String, enabled: bool)` | `SettingsAccessibility` | `SoulLedger` / `ContentCatalog` | 同步 `do_not_prompt_reconcile` 硬锁并清洗未入账候选池 |
| **`AudioBridge`** | `signal ambience_cue_requested(phase_id: String, weather_id: String, fade_sec: float)` | `GameFlowFSM` / `RoomWorld` | `AudioDirector` | 天气/时段仅随日历与窗外状态联动，绝不与玩家删除比例挂钩 |
| **`AudioBridge`** | `signal foley_triggered(sfx_id: String, params: Dictionary)` | `VfxCoordinator` / `VerbController` | `AudioDirector` | 携带 `pitch_scale`、`vol_db`、`scrub_dir`（支持 `VERB_STRIKE` 反向拖回音频倒放衰减）与 1 帧对齐标识 |
| **`AudioBridge`** | `signal bus_config_changed(bus_name: String, db: float, muted: bool)` | `SettingsAccessibility` / `HudController` | `AudioDirector` | 写入用户本地配置，与 `user://soul_state.json` 叙事账本物理隔离 |

### 3.2 核心跨层数据形状（`SceneSpec` × `WordTileState` × `SoulStateV3`）

```json
{
  "SceneSpec": {
    "node_id": "LVL_04",
    "act": 1,
    "calendar_day": 4,
    "quadrant": "QUAD_DESK",
    "light_phase": "night",
    "verbs_enabled": [
      "VERB_STRIKE",
      "VERB_REORDER"
    ],
    "obstacles": [
      "OBS_OVERWRITE"
    ],
    "tokens": [
      "不用不用，",
      "我自己",
      "能弄。",
      "你别绕了。"
    ],
    "reconcile_safe": true,
    "fallback_variant_id": "LVL_04_N3_MEAL_OFFER"
  },
  "SoulStateV3": {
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
}
```

---

## 4. 对象池与 Tween / SubViewport / Resource 确定性释放生命周期

彻底终结 `17 ObjectDB / 6 Resource` 历史泄漏及高负荷 18 场景运行时的显存/对象膨胀，核心策略如下：

### 4.1 按资源类型的刚性生命周期表

| 对象 / 资源类型 | v7.4 泄漏或隐患根因（源码证据） | v8.0 确定性管理策略 |
| :--- | :--- | :--- |
| **词块 `SubViewport` 与 `ViewportTexture`** | `main.gd:447` 将 `vp` 挂在 `act_root` 而非 `WordTile`；`_split_and_remove_tile`（`L561`）仅销毁 `t["node"]`，遗留孤儿 `SubViewport` 与纹理引用直到切幕 | **引入 `TileTextureBaker`**：池化最多 **2 个**复用 `SubViewport`（`UPDATE_ONCE`）；词块生成时异步等待 `RenderingServer.frame_post_draw` 后调用 `vp.get_texture().get_image()` 拷贝为轻量 `ImageTexture` 并断开 `ViewportTexture` 绑定，池化 `SubViewport` 在 `LifecycleGuard._exit_tree()` 中同步 `free()`。主玩法常驻 `SubViewport` 降至 `<= 2` 个（导出用 `receipt_vp` + 烘焙池）。 |
| **动态 `Tween` 与 `SceneTreeTimer`** | `main.gd:574/592/617`、`desk_world.gd:288`、`still_life.gd:139`、`letter.gd:137` 创建未绑定节点或未追踪的 `Tween`，退出或切幕时仍挂载于树或持有 Lambda 闭包引用 | **严禁裸调 `create_tween()`**：统一通过 `LifecycleGuard.track_tween(owner_node, tw)` 创建并强制调用 `tw.bind_node(owner_node)`；禁止在 `Tween` 回调闭包中捕获短生命周期字典/节点，改为传 `instance_id` 或由 `FxObjectPool` 回收回调；切幕及退出时 `LifecycleGuard.kill_all_tweens()` 同步 `kill()` 并清空。 |
| **3D VFX 粒子与碎裂半块** | `_split_and_remove_tile`（`L566`）、`_spawn_shockwave`（`L580`）、`_spawn_confetti_3d`（`L597`）每次动态 `new()` `BoxMesh`/`TorusMesh`/`CPUParticles3D`/`StandardMaterial3D` | **建立 `FxObjectPool`**：预分配 `SplitHalf`（12 对）、`ShockwaveRing`（6 个）、`ConfettiEmitter`（5 色复用 `CPUParticles3D`）及共享只读 `Mesh`/`Material` 资源模板；触发时仅重置 `transform` 与 `visible=true`，回收时归位池中；`FxObjectPool._exit_tree()` 统一遍历清理并置空材质引用。 |
| **`ModelSlots` 静态纹理缓存与 `.glb` 资源** | `model_slots.gd:4` `static var _tex_cache: Dictionary = {}` 跨游戏全生命周期强引用 `ImageTexture`，进程退出前不会主动释放 | 增加 `ModelSlots.clear_cache() -> void` 并在 `LifecycleGuard` 注册 `shutdown_hook`；所有程序化生成的木纹/纸纹/皮革/阴影贴图在退出前调用 `_tex_cache.clear()`；24 个 `.glb` 场景实例统一挂在 `PropRegistry` 下管理。 |
| **`AudioStream` 预加载与混音线程** | `sfx.gd:5` `_streams` 字典持有 15 条音频资源直至 Autoload 销毁；`sfx.gd:60` 仅等 `0.12s` | `AudioDirector.prepare_shutdown()` 停止全部 16 路 SFX 声道池与环境音播放器 + 环境音淡出、清空 `_players` 的 `.stream = null` 与 `_streams.clear()`、等待 1 帧混音缓冲释放。 |
| **局域 35ms 顿帧机制** | `main.gd:623` 修改 `Engine.time_scale = 0.0` 冻结 `_physics_process` 与场景 `Tween`（`AudioStreamPlayer` 不受 `time_scale` 影响） | 废除 `Engine.time_scale = 0.0`；由 `VfxCoordinator` 维护 `board_freeze_timer: float`，仅暂停 `WordBoard` 内词块物理步进 `35ms`，保持 `AudioDirector`、`CameraRig` 与 `InputRouter` 全程不断流。 |

### 4.2 确定性 4 步退出冲刷流程（确保 `0 WARNING / 0 ERROR`）

无论通过窗口右上角 `WM_CLOSE_REQUEST`、移动端返回键 `WM_GO_BACK_REQUEST`、终幕「合上手账」，还是 `--smoke-test` / `--rehearse` 自动退出，**严禁直接调用 `get_tree().quit()`**，必须统一走 `AppRoot.request_quit(exit_code: int = 0)`：

```text
[Step 1] InputRouter.lock_and_cancel() + GameFlowFSM.halt()
    └─ 截断全部指针/触控/异步回调 (state_epoch 锁定不再入账)
[Step 2] LifecycleGuard.teardown_scene_objects()
    └─ 同步 kill() 全部 active_tweens & timers；清空 WordBoard / FxObjectPool / TileTextureBaker；free() 临时 SubViewport
[Step 3] Autoload 逆序清零
    └─ AudioDirector.prepare_shutdown() (置空 stream + 清 _streams) -> SoulLedger.flush_and_clear() -> ModelSlots.clear_cache() -> EventBus.disconnect_all_bridges()
[Step 4] 双帧冲刷后退出
    └─ await get_tree().process_frame -> await get_tree().process_frame (确保所有 queue_free() 节点在 C++ ObjectDB 彻底析构) -> get_tree().quit(exit_code)
```

---

## 5. 六大物理动词插件化架构（`mechanics/`）

彻底废除 `main.gd` 内 `level_idx == 0..5` 的 `if/elif` 分支，将交互拆分为 **`WordBoard`（数据容器 + 物理投影）** 与 **6 个无状态/微状态 `VerbController` 插件**：

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> HOVER: 光标靠近且满足当前障碍可见性
    HOVER --> PREVIEW: 按下拖拽 / 划擦 / 框选 / 长按
    PREVIEW --> IDLE: VERB_STRIKE 反向拖回 >= 45% 或松手未达阈值 (零残留回退)
    PREVIEW --> TRAY_PARKED: VERB_MARQUEE 框选拖离主句轨暂存
    PREVIEW --> COMMITTED: 松手或蓄意落笔达标 -> 触发 SceneCommitPayload
```

| 动词 ID | 插件脚本 | 对应障碍 (`OBS_*`) 与关键行为规则 |
| :--- | :--- | :--- |
| **`VERB_STRIKE`** | `verb_strike.gd` | **真可逆划删**：按下滑动仅更新 `WordTileState.strike_coverage` 与墨迹 Shader 预览（**不再**途中 `queue_free()`）；向反方向拖回覆盖率回落 `>= 45%` 时墨迹与摩擦音效同步消退；仅松手达标时由 `TokenAlgebra` 结算拆分或部分保留。 |
| **`VERB_REORDER`** | `verb_reorder.gd` | 拖拽词块越过 `OBS_BOLT`（铁钉铆死词块）至目标槽位；支持拖拽期间由 `CameraRig` 锁死射线投影基准矩阵。 |
| **`VERB_WEDGE`** | `verb_wedge.gd` | 长按字缝撑开并维持 `5.0s` 缓合窗口（携带「。」靠近 `0.55m` 内暂停闭合），楔入标点后锁定结构并触发 `fx_wedge_locked`。 |
| **`VERB_MARQUEE`** | `verb_marquee.gd` | 桌面端右键/按钮框选，移动端长按 `0.28s` 触发框选；支持在 `OBS_MAGNET_CLING` 磁力线中段划断释放，被框词块持续显示呼吸红框。 |
| **`VERB_CORRAL`** | `verb_corral.gd` | 控制 `OBS_SHY_FLEE` 害羞逃逸词块，除远距离框选外新增 **1.2s 静置安抚光环**（`calm_progress -> 1.0` 后可直接拖拽），零手速门槛。 |
| **`VERB_IMPRINT`** | `verb_imprint.gd` | 终幕 Lv.5 红光标塌缩压印成「我」，接续 `EnterKey` 物理下沉砸下或 0.8s 琥珀蜡封封缄，触发 `VERB_IMPRINT` 结算并生成双轨无水印回执。 |

---

## 6. 从现有 `unruly_words/` 零破坏平滑重构步骤（6 阶段绞杀者迁移）

每一步提交均要求现有 `godot --headless --path unruly_words -- --smoke-test`（`V7_SMOKE_JSON.ok == true`）与 `rehearse.tscn` **全绿通过**，严禁“推倒重来停摆一周”：

| 阶段 | 迁移目标 | 具体动作与兼容垫片 | 阶段验收门禁 |
| :--- | :--- | :--- | :--- |
| **Step 1（V1.0 M1 必做；P0 仅做 `main.gd` 零重写止血补丁，详见 M25 `WBS-P0-01..06`）** | 止血泄漏与生命周期底座 | 新增 `core/lifecycle_guard.gd` 与 `TileTextureBaker`；修复 `main.gd:447` 孤儿 `SubViewport`、`model_slots.gd:4` 缓存清理、分散创建的节点绑定 `Tween`（退出前须统一 `kill()` 避免回调触达已释放节点） 与 `request_quit` 双帧冲刷；移除 `Engine.time_scale = 0.0`。 | `--smoke-test` & `--rehearse` 退出严格 `0 WARNING / 0 ERROR`。 |
| **Step 2（V1.0 M1 必做；P0 在既有 `soul_journal.gd` 原地升级 v3 JSON 与 5 步硬删）** | 最小 Autoload 与真相源升级 | 上线 `EventBus`（`RoomBridge`/`LedgerBridge`/`AudioBridge`）；将 `soul_journal.gd` 升级为 `SoulLedger`（`user://soul_state.json` `schema_version=3`、5 步硬删、单向编译 `user://soul.md`），暂保留 `record_act()` 兼容包装。 | 删单条测试通过，`.tmp/.bak` 残留为 `0`，真实编辑文本入账。 |
| **Step 3（V1.0 M1 必做；P0 保留 `letter.gd` 与 `level_data.gd` 零重写稳定运行）** | `domain/` 纯逻辑与数据驱动 | 抽出 `token_algebra.gd`、`route_resolver.gd`、`calendar_clock.gd`、`content_catalog.gd`；将 `level_data.gd` 6 关改写为 `SceneSpec` 资源加载，清除 `JOURNAL_DEFAULTS` 硬编码覆盖。 | `domain/` 单元测试毫秒级全绿；Token 代数与 `validate_v61_contract.py` 100% 等价。 |
| **Step 4（P0/V1）** | `world/` 空间与镜头拆解 | 将 `desk_world.gd` + `still_life.gd` 拆分为 `RoomWorld`、`CameraRig`、`PropRegistry`、`VfxCoordinator`；移除 `love_bar_fill`；接入根目录 8 模型 / 4 HDRI / 着色器并扩充至 24 槽位。 | 8 机位平滑过渡达标，移动竖屏与桌面横屏均无裁切，内存无新增泄漏。 |
| **Step 5（P0/V1）** | `mechanics/` 与 `ui/` 彻底剥离 | 从 `main.gd` 抽离 `WordBoard` + 6 个 `VerbController`（实现 `VERB_STRIKE` 真可逆拖回）及 `HudController`/`JournalDrawer`/`ReceiptExporter`；`main.gd` 瘦身至 `<=180` 行 `AppRoot`。 | `rg "level_idx ==" scripts/mechanics/` 命中数为 `0`；`rehearse.tscn` 全量通过。 |
| **Step 6（V1.0）** | 全量内容接入与旧垫片退役 | 注入 5 幕 18 主线章节 + 4 幕间 + `6×(7+1)` 语境包 + 8 大空间仪式；激活 `GameMode.SHOWCASE_P0` 与 `FULL_V1` 双轨开关；移除 `record_act()` 等临时适配层。 | 全流程 18 章与多周目槽位冒烟全绿，文档与代码 100% 对齐。 |

---

## 7. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 架构模块 | P0 赛前路演版（3 分钟同源切片） | V1.0 完整正式版（45–75 分钟完整体验） |
| :--- | :--- | :--- |
| **`AppRoot` 与 `GameFlowFSM`** | 默认启用 `GameMode.SHOWCASE_P0` 快捷切换入口（保留封面两颗主按钮体验：升级版三笔短笺 + 6 关代表切片 Day 1→8→9），底层走同一 `SceneSpec` 管线。 | 激活完整 `5 幕 18 章 + 4 幕间 + 终幕 22s 匹配剪辑 + 后日谈自由漫游`，支持 3 个多周目存档槽位。 |
| **`EventBus` 与 `SoulLedger`** | **100% 完整基座**：三桥信号、`user://soul_state.json`（`schema_version=3`）、5 步硬删、单向 `soul.md`、零 `JOURNAL_DEFAULTS` 写死。 | 同源扩展 `user://meta_codex.json` 跨周目图鉴索引与 `state_epoch` 异步回响防竞态围栏。 |
| **`mechanics/` 动词插件** | 全 6 个 `VerbController` 实体化，重点保真 `VERB_STRIKE` 反向拖回取消与 `VERB_CORRAL` 静置安抚。 | 解锁高阶多解组合（长句词素半删、磁力线中段剪断、跨四象限物件证据拖拽入句）。 |
| **`world/` 与 `ui/`** | `QUAD_DESK` 8 件核心纪念物 + 35ms 局域顿帧 + 双轨无水印 `ReceiptExporter` + 「合上手账」硬退出。 | 四象限 24 `.glb` 槽位 / 22 件跨周纪念物全量实装 + 8 大空间仪式 + 手账 Stage 1–5 装帧演化 + 无障碍全项调节。 |

---

## 8. 仓库基线核查问题（`ISSUES`）与可验证验收标准

### 8.1 已实测核查的代码与文档矛盾点
1. **`unruly_words/scripts/main.gd`（全文件 1625 行）**：单文件承担 7 个架构层级职责；`L447` 将 `SubViewport` 挂在 `act_root` 导致词块碎裂销毁后产生孤儿 `SubViewport`；`L574/592/617` 存在未追踪 `Tween`；`L623` 使用 `Engine.time_scale = 0.0`；`L824-855` 硬编码 `JOURNAL_DEFAULTS`；`L435` 直接读取未判空的 `get_meta("act")`（而 `L360` 放置 `noodle_bowl` 未设该元数据）。
2. **`unruly_words/scripts/model_slots.gd:4`、`desk_world.gd:195-202, 288`、`still_life.gd:4-5, 139`、`letter.gd:137, 178`**：存在无析构清理的 `static var _tex_cache`、违反非数值红线的 `love_bar_fill` 进度条，以及多处未绑定/未追踪 `Tween`（缺少 `_exit_tree()` 统一清理）。
3. **`unruly_words/scripts/soul_journal.gd:1-43`**：尚未实现 `user://soul_state.json`（`schema_version: 3`）、5 步零残留硬删及 `state_epoch` 乐观锁。
4. **屏幕基准与泄漏实测口径澄清**：`docs/research/scripts/script_v61_verified_core.json:18-23` 声明竖屏 `720x1280`（`handheld_orientation=1`），与 `unruly_words/project.godot:26-30` 横屏 `1280x720`（`orientation=0`）冲突（已由 M01/M13 裁决以 `1280x720` + 自适应 FOV 兼容双端）；另实测 `HEAD(582e3ed)` 运行 `godot --headless --path unruly_words -- --smoke-test` 与 `rehearse.tscn -- --rehearse --six` 均以 `EXIT:0` 结束且未打印 `ObjectDB` 警告，但上述源码结构性泄漏载体依然存在，必须在 Step 1–5 重构中通过 `LifecycleGuard` 彻底根除。

### 8.2 可验证验收标准（待工程实施后逐条实跑判定）
- [ ] **模块化体量与解耦校验**：重构后 `main.gd` 行数 `<= 180`；`rg "level_idx ==" unruly_words/scripts/mechanics/` 输出为 `0` 行；`project.godot` 中 `[autoload]` 仅包含 `EventBus`、`SoulLedger`、`AudioDirector`。
- [ ] **零泄漏退出门禁**：运行 `godot --headless --path unruly_words -- --smoke-test` 与 `godot --headless --path unruly_words tests/rehearse.tscn -- --rehearse --six`，连续切幕、删词、触发 5 步硬删并退出，标准输出与标准错误满足 **`0 WARNING`（无 ObjectDB 泄漏）且 `0 ERROR`（无 Resource 残留）**。
- [ ] **SubViewport 与池化预算校验**：在关卡游玩态通过 `get_tree().get_nodes_in_group()` 或性能探针统计活跃 `SubViewport` 数量 `<= 3`，连续销毁 20 个词块后活跃节点与显存纹理数零增长。
- [ ] **纯逻辑与契约同源校验**：在 headless 下独立运行 `domain/` 单测套件，验证 18 场景 `TokenAlgebra` 零漂移、64 格 `RouteResolver` 全覆盖、`StateLedger` 5 步硬删清残及 `P0`/`V1.0` 双模式启动同一 `AppRoot` 均通过。
---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **严格 3 个 Node Autoload 与纯领域层边界（关闭 Codex MAJOR-02）**：
   - `EventBus` (`extends Node`)：持有 `room` / `ledger` / `audio` 三信号桥。
   - `SoulLedger` (`extends Node`，`scripts/core/soul_ledger_autoload.gd`)：唯一持久化与配置 Autoload 入口，内部持有 4 个零 Node 依赖的纯 `RefCounted` 领域对象（`StateLedgerDomain`、`MetaCodexDomain`、`SettingsDomain`、`ConfigRegistry`）。
   - `AudioDirector` (`extends Node`)：**6 条 AudioBus**（`Master/BGM/Ambience/SFX/UI/Voice`）+ **16 声道池**。
   - `RenderTierManager`、`CrisisSafetyGate`、`ContentSafetyFilter` 均为 `AppRoot` 子服务节点，**不注册为 Autoload**。
2. **P0 vs V1.0 工程边界（关闭 Codex MAJOR-04）**：P0（14 净工时）严守零重写原则，只在现有 `unruly_words/` 补齐最小 `soul_state.json` v3 与提交后发布 5 步硬删、修复 `main.gd:277` / `main.gd:435` / `still_life.gd:148` / `sfx.gd:31` / `love_bar_fill`；7 层目录拆解、6 动词插件化与 8 表配置管线全部归属 **V1.0 M1（Week 1–2）**。
