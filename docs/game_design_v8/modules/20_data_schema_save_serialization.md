<!-- module_id: M20 | pillar: 技术与架构 | priority: P0 核心骨架 | status: ISSUES | tags: 数据与存档, 配置驱动, Schema契约, 零残留删除, CI校验 -->


# M20 · 配置驱动管线、权威存档 Schema v3 与 5 步物理零残留序列化引擎规格书

> **模块编号**：`M20`（技术与架构支柱 · `P0 核心骨架`）  
> **对齐基线**：`00_CHARTER_AND_CONTEXT.md`（Git `582e3ed` · Godot **4.8.stable** · `GL Compatibility` · `1280×720` 横屏）  
> **核心职责**：将当前原型中分散硬编码的关卡、台词、音效、槽位与纯文本手账，重构为 **8 张全静态配置 JSON 表（100% 数据驱动新增关卡与语境包） + 三文件物理隔离持久化体系（`soul_state.json` v3 / `meta_codex.json` / `settings.json`） + 原子写盘与 5 步物理零残留删除引擎 + CI 静态校验门禁**，并统一裁决 Wave 1 各模块间的外键与命名漂移。

---

## 1. 模块目标与相对旧版（v7.4）核心跃升

| 维度 | v7.4 仓库实测现状（含文件行号） | v8.0 M20 商业级架构标准 |
| :--- | :--- | :--- |
| **关卡与内容配置** | `level_data.gd:7-66` 硬编码 4 级光标、6 关静态元数据与写死 `JOURNAL_DEFAULTS`；`sfx.gd:3-16` 硬编码 11 条历史 `.wav` 与 3 条 `.ogg` 路径（正式发行包按 R-07 统一为 OGG-Only，历史 `.wav` 须在 P0 核验溯源或替换为 CC0 `.ogg`）。 | **8 张 `res://data/*.json` 静态配置表**全量驱动（`chapters` / `levels` / `phrases_algebra` / `life_packs_L1_L6` / `conflict_arcs_A_G_M` / `props_catalog` / `audio_cues` / `localization_zh`），新增关卡/语境包 **零改 `.gd` 代码**。 |
| **存档真相源** | `soul_journal.gd:3-43` 仅在内存存 `entries: Array[Dictionary]`，直接格式化写入 `user://soul.md`，无 JSON 状态机、无版本号、无多存档槽。 | **`user://soul_state.json`（`schema_version: 3`）为唯一真相源**，支持 3 个正式槽 + 1 个 P0 路演隔离槽，**单向编译** `user://soul.md` 与回执视图；`meta_codex.json` 与 `settings.json` 物理独立存储。 |
| **隐私与域隔离** | `main.gd:824-828, 854-855` 写入写死文案；无隐私边界检查，无异步回包版本校验。 | **严格三域隔离**（`story_fact` / `player_action` / 零 `model_inference` 持久化）；任何黑名单推断字段在序列化写盘前强制断言拦截。 |
| **原子写盘与恢复** | `soul_journal.gd:34-42` 仅对 `soul.md` 做 `.tmp` + `rename_absolute`，缺 JSON 合法性复核、断电启动恢复与 `.bak` 清理。 | **双段校验原子写盘 + 启动自愈恢复**：写入 `.tmp` → `flush()` → `get_error()` → 反序列化自检 → `rename_absolute` → 清零所有 `*.tmp`/`*.bak`。 |
| **删除与防残留** | `main.gd:429-437` 仅移除数组与 `get_meta("act")` 节点，未回滚持久物件、未清 `.bak/.tmp`、未处理已导出 PNG 与在途请求。 | **单事务 5 步物理零残留硬删**：硬删原文 + `state_epoch` 熔断在途包 + `room_props` 双向外键回滚 + 内存缓冲清零 + 原子覆写/清理 `*.bak/*.tmp` 与关联旧 PNG 回执 + 重编译 `soul.md`。 |
| **数据校验门禁** | `validate_v61_contract.py` 仅校验 `script_v61_verified_core.json`（11 景，720×1280 竖屏契约）。 | **CI 自动化脚本 `tools/validate_v8_data.py`**：8 项全表强校验（Schema、跨表外键、Day 1–25 单调性、64 格路由、Token 代数、反说教/安全轨词表、字体 `cmap` 覆盖）。 |

---

## 2. 跨模块命名统一裁决（解决 Wave 1 漂移）

经核查 Wave 1 已产出规格书，M03/M05/M07/M09/M10/M12 在主键和存档结构上存在局部命名差异，M20 确立以下**全仓唯一主键与映射契约**：

1. **唯一 22 节点主键映射（遵循 R-03 与 `02_CANONICAL_CONTRACTS_v8.json`）**：
   - 全仓唯一节点主键为 `node_id`：`LVL_01`..`LVL_18`（18 主线关）+ `INT_01`..`INT_04`（4 空间幕间），正式废除首轮旧草案的 `Cxx` 与冲突的 `Sxx` 编号。
   - `chapters.json` 与 `levels.json` 共享同一 `node_id` 主键，零错位绑定。
   - 兼容索引 `v61_node`（`N0`, `N1`, `N2`, `N3`, `N4_PRE`, `ACT1`, `ACT2`, `ACT2_ALT`, `ACT3`, `N5_FINALE`, `N5_LINGER`）作为可选映射字段保留在 `chapters.json` 中，确保 `validate_v61_contract.py` 语料溯源不断链。
2. **道具与模型槽位解耦**：
   - 逻辑状态主键统一为 `prop_id`（采用 `prop_*` 前缀，如 `prop_noodle_bowl`、`prop_soup_bowl`、`prop_sticky_note`、`prop_thermos_bag`），在 `props_catalog.json` 中显式映射到 `glb_slot`（对应 `res://assets/models/<glb_slot>.glb`，如 `noodle_bowl`、`paper_note`、`takeout_bag`，完全兼容 `MODEL_SLOTS.md` 与 `model_slots.gd`）。
3. **多存档与图鉴分离**：
   - `user://soul_state.json`（`schema_version: 3`）采用 M10 的多周目槽位容器（`active_slot_id` + `slots: {}`）包裹 M03/M09 的三域隔离结构（`story_fact` / `player_action` / `room_props` / `safety_boundaries` / `receipt_artifacts`）。
   - 跨周目收藏图鉴（M10 `shelf_archive` / M09 `meta_codex`）物理抽离至 `user://meta_codex.json`，确保新开周目或硬删单局数据时图鉴不泄露单局玩家原话（`raw_text`）。

---

## 3. 静态配置数据管线（`res://data/*.json`）

全部 8 张静态配置表存放于 `unruly_words/data/`（由启动期只读单例 `ConfigRegistry` 加载并冻结为只读字典/Typed Resource 缓存）。

### 3.1 配置表全景依赖图

```mermaid
flowchart TD
    CH["chapters.json<br/>(5幕 / LVL_01-18 / INT_01-04 / Day 1-25)"] --> LV["levels.json<br/>(LVL_01-18 / VERB_* / OBS_* / Camera)"]
    LV --> PA["phrases_algebra.json<br/>(TokenScene / 4-State / Evidence Cards)"]
    CH --> LP["life_packs_L1_L6.json<br/>(L1-L6 静物切片 / N2 选项 / Prop 覆写)"]
    CH --> CA["conflict_arcs_A_G_M.json<br/>(A-G & M 64格路由 / Tier A-D / 安全轨)"]
    LV --> PR["props_catalog.json<br/>(24 GLB 槽位 / QUAD_* / 跨周多态)"]
    LV --> AU["audio_cues.json<br/>(SFX / Ambient / Stem / Pitch曲线)"]
    PA --> LOC["localization_zh.json<br/>(UI / 3层非剧透提示 / 回执模板 / 字长预算)"]
    LP --> LOC
    CA --> LOC
```

### 3.2 八张静态配置表精确 Schema

#### ① `chapters.json`（主线节拍、绝对日历与双轨切片入口）
```json
{
  "schema_version": 1,
  "chapters": [
    {
      "node_id": "LVL_01",
      "v61_node": "N0",
      "act_index": 0,
      "act_id": "ACT0_PROLOGUE",
      "day": 1,
      "weekday": "周日",
      "time_of_day": "23:47",
      "light_phase": "night",
      "primary_quadrant": "QUAD_DESK",
      "cursor_stage": 1,
      "journal_binding_stage": 1,
      "journal_column": "self_care",
      "showcase_slices": {
        "p0_short_letter": {
          "enabled": true,
          "order": 1,
          "display_day": 1
        },
        "p0_six_levels": {
          "enabled": false,
          "order": null
        }
      },
      "prerequisites": {
        "requires_facts": [],
        "requires_props": []
      },
      "next_default": "INT_01"
    }
  ]
}
```
- **约束**：`day` 严格单调非递减覆盖 `1..25`（22 节点 `LVL_01..18` + `INT_01..04` 单调序列 `[1,2,2,3,4,5,6,8,10,11,12,14,15,17,18,19,21,23,24,24,25,25]`）；`light_phase` 枚举为 `night | lamp | overcast | dusk | morning`（兼容 M11 5 相并向 `sfx.gd` 映射基础环境音）。

#### ② `levels.json`（关卡物理机构、动词、障碍与镜头绑定）
```json
{
  "schema_version": 1,
  "levels": [
    {
      "node_id": "LVL_03",
      "node_type": "MAIN_PUZZLE",
      "quadrant": "QUAD_DESK",
      "camera_preset": "CAM_DESK_EDITOR",
      "allowed_verbs": [
        "VERB_REORDER",
        "VERB_STRIKE"
      ],
      "primary_verb": "VERB_REORDER",
      "cursor_stage_granted": 2,
      "phrase_scene_id": "LVL_03_ACT1_BOLT_INVERT",
      "obstacles": [
        {
          "obs_id": "OBS_BOLT",
          "target_token_idx": 1,
          "locked": true,
          "spring_k": 280.0
        }
      ],
      "tiles_layout": {
        "max_display_width_px": 920,
        "tile_hitbox_pad_px": 16,
        "reversible_drag_back": true
      },
      "hints_l1_l2_l3": [
        "hint_lvl03_l1",
        "hint_lvl03_l2",
        "hint_lvl03_l3"
      ],
      "completion_prop_events": [
        {
          "prop_id": "prop_cat_figurine",
          "target_state": "facing_desk_with_water",
          "condition": "always"
        }
      ],
      "audio_ambience_cue": "amb_rain_night",
      "p0_six_level_order": 2
    }
  ]
}
```
- **约束**：`node_type` 枚举 `MAIN_PUZZLE | INTERLUDE`（与 `02_CANONICAL_CONTRACTS_v8.json` 100% 一致）；`allowed_verbs` 仅允许 `VERB_STRIKE | VERB_REORDER | VERB_WEDGE | VERB_MARQUEE | VERB_CORRAL | VERB_IMPRINT`；`obstacles[].obs_id` 严格匹配 M07 的 8 种障碍（`OBS_REGEN`, `OBS_BOLT`, `OBS_ELASTIC_SEAM`, `OBS_MAGNET_CLING`, `OBS_SHY_FLEE`, `OBS_OVERWRITE`, `OBS_PARTICLE_BARRIER`, `OBS_ORIGAMI_FLIP`），且核心结构块强制 `strikeable: false` 保证零死锁。

#### ③ `phrases_algebra.json`（短语词块代数引擎数据）
完全向后兼容 `script_v61_verified_core.json`，并引入上下文插值与安全轨过滤字段：
```json
{
  "schema_version": 1,
  "scenes": [
    {
      "phrase_scene_id": "LVL_04_N3_MEAL_OFFER",
      "node_id": "LVL_04",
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
          "bolted": false,
          "flee": false
        },
        {
          "idx": 1,
          "role": "self_carry",
          "strikeable": true,
          "bolted": false,
          "flee": false
        },
        {
          "idx": 2,
          "role": "self_carry",
          "strikeable": true,
          "bolted": false,
          "flee": false
        },
        {
          "idx": 3,
          "role": "care_anchor",
          "strikeable": true,
          "bolted": false,
          "flee": false
        }
      ],
      "evidence_cards": [
        {
          "card_id": "ev_receipt",
          "prop_ref": "prop_thermos_bag",
          "insert_text": "那你把小票发我，我现转你。",
          "route_tag": "D",
          "reconcile_safe": true,
          "requires_facts": [],
          "forbidden_facts": []
        }
      ],
      "valid_outcomes": [
        {
          "outcome_id": "N3_D_pay_now",
          "state_type": "FULL_STRIKE",
          "kept_indices": [],
          "insert_pos": 0,
          "insert_text": "那你把小票发我，我现转你。",
          "expected": "那你把小票发我，我现转你。",
          "delivery": "sent",
          "tag": "D",
          "writes_facts": [
            "n3_meal_received"
          ],
          "reconcile_safe": true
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
  ]
}
```
- **约束**：`state_type` 必须包含 `FULL_STRIKE | HALF_STRIKE | FULL_KEEP | SILENCE`；`delivery` 枚举 `sent | withdrawn | heated_only | muted_and_folded | soul_saved`；`reconcile_safe: false` 的任意卡片/结局在 `do_not_prompt_reconcile == true` 时由查询层硬过滤。

#### ④ `life_packs_L1_L6.json`（六大生活境遇无感路由包）
```json
{
  "schema_version": 1,
  "life_packs": [
    {
      "life_pack_id": "L2",
      "internal_label": "独居打拼/职场加班与异地报喜不报忧",
      "n1_desk_note": {
        "prop_id": "prop_folded_draft",
        "text_key": "l2_n1_note",
        "visual_variant": "takeout_slip"
      },
      "n2_options": [
        {
          "option_id": "L2_1",
          "label_key": "l2_opt_report",
          "confirmed_facts": [
            "fact_l2_overtime_parcel"
          ],
          "unlocks_child": false
        },
        {
          "option_id": "L2_NEUTRAL",
          "label_key": "l_opt_neutral",
          "confirmed_facts": [],
          "unlocks_child": false
        }
      ],
      "quad_prop_overrides": {
        "QUAD_SHELF": [
          {
            "prop_id": "prop_watch_band",
            "default_state": "alert_red"
          }
        ],
        "QUAD_WINDOW": [
          {
            "prop_id": "prop_alarm_clock",
            "default_state": "ticking_late"
          }
        ]
      },
      "scene_variants": {
        "LVL_04": "LVL_04_L2_MEAL_OFFER",
        "LVL_09": "LVL_09_L2_SUBWAY_THREE_STOPS"
      }
    }
  ]
}
```
- **铁律**：子女事实只能由 `n2_option.unlocks_child == true`（仅 `L4_1` / `L5_3`）派生；严禁出现性别、年龄、婚育问卷文案。

#### ⑤ `conflict_arcs_A_G_M.json`（七大心理冲突 + 混合态与四档防误伤护栏）
```json
{
  "schema_version": 1,
  "single_arcs": [
    "A",
    "B",
    "C",
    "D",
    "E",
    "F",
    "G"
  ],
  "routing_rules": {
    "same_non_none": "SINGLE(t1)",
    "one_none": "SINGLE(non_none)",
    "both_none": "MIXED(B, E)",
    "distinct_non_none": "MIXED(t1, t2)"
  },
  "arcs": {
    "D": {
      "core_tension": "怕欠人情/立即算清边界",
      "act1_scene_override": "LVL_06_ARC_D",
      "act2_scene_override": "LVL_10_ARC_D",
      "reconcile_safe_replacement": {
        "counterpart_id": "xiaolin",
        "prop_id": "prop_thermos_bag"
      }
    }
  },
  "ram_only_nudge_guardrails": {
    "persisted_to_disk": false,
    "tier_a_silence_tokens": [
      "嗯",
      "哦",
      "好",
      ""
    ],
    "tier_c_cliche_tokens": [
      "加油",
      "会好的",
      "别想太多",
      "坚强",
      "向前看"
    ],
    "tier_d_harm_tokens": [
      "别矫情",
      "太脆弱",
      "为你好",
      "你就忍忍"
    ],
    "tier_responses": {
      "tier_a": {
        "loc_key": "guard_tier_a_quiet",
        "step_back": false
      },
      "tier_b": {
        "loc_key": "guard_tier_b_concrete",
        "step_back": false
      },
      "tier_c": {
        "loc_key": "guard_tier_c_ladder",
        "step_back": false,
        "offer_prop": "prop_mug_warm"
      },
      "tier_d": {
        "loc_key": "guard_tier_d_repair_1cm",
        "step_back": true,
        "repair_prop": "prop_mug_warm"
      }
    }
  }
}
```

#### ⑥ `props_catalog.json`（24 标准化 `.glb` 槽位与 22+ 叙事物件状态字典）
对齐 M12 的 24 个 `.glb` 物理槽位与 M09 的 22 件图鉴注册表，解决此前 `prop_*` 与 `glb_slot` 混淆问题：
```json
{
  "schema_version": 1,
  "props": [
    {
      "prop_id": "prop_soup_bowl",
      "glb_slot": "noodle_bowl",
      "quadrant": "QUAD_KITCHEN_CORNER",
      "desk_fallback_slot_idx": 0,
      "target_size_m": [
        0.18,
        0.18,
        0.1
      ],
      "baseline_state": "neutral_idle",
      "variants": [
        "neutral_idle",
        "cold_oily",
        "warm_double_egg",
        "rinsed_warm",
        "half_soup_warm",
        "paired_empty_bowl"
      ],
      "relay_chain_id": "chain_soup_bowl",
      "requires_active_cause": true,
      "reconcile_safe": true,
      "codex_collectible": true,
      "name_loc_key": "prop_name_soup_bowl"
    },
    {
      "prop_id": "prop_garlic_jar",
      "glb_slot": "mug_warm",
      "quadrant": "QUAD_KITCHEN_CORNER",
      "target_size_m": [
        0.11,
        0.11,
        0.14
      ],
      "baseline_state": "hidden",
      "variants": [
        "hidden",
        "jar_closed",
        "jar_opened_warm"
      ],
      "relay_chain_id": "chain_family_safe",
      "requires_active_cause": true,
      "reconcile_safe": false,
      "fallback_variant_id": "prop_thermos_bag",
      "codex_collectible": true,
      "name_loc_key": "prop_name_garlic_jar"
    }
  ]
}
```

#### ⑦ `audio_cues.json`（全量音频事件映射与真实资产锚定）
严格引用 `unruly_words/assets/` 中真实存在的音频资源，并为 V1.0 预留可选扩展轨：
```json
{
  "schema_version": 1,
  "ambience_tracks": {
    "night": {
      "path": "res://assets/audio/ambient/rain_night_loop.ogg",
      "target_db": -11.0,
      "fade_s": 0.74
    },
    "lamp": {
      "path": "res://assets/audio/ambient/room_warm_loop.ogg",
      "target_db": -11.0,
      "fade_s": 0.74
    },
    "overcast": {
      "path": "res://assets/audio/ambient/room_warm_loop.ogg",
      "target_db": -14.0,
      "fade_s": 0.9
    },
    "dusk": {
      "path": "res://assets/audio/ambient/room_warm_loop.ogg",
      "target_db": -11.0,
      "fade_s": 0.74
    },
    "morning": {
      "path": "res://assets/audio/ambient/morning_breeze_loop.ogg",
      "target_db": -11.0,
      "fade_s": 0.74
    }
  },
  "sfx_cues": {
    "verb_strike_commit": {
      "paths": [
        "res://assets/sfx/scratch.ogg"
      ],
      "vol_db": -4.0,
      "pitch_jitter": 0.08,
      "cooldown_ms": 60
    },
    "verb_strike_dragback": {
      "paths": [
        "res://assets/audio/ambient/sfx_paper_rustle.ogg"
      ],
      "vol_db": -8.0,
      "pitch_jitter": 0.04,
      "cooldown_ms": 120
    },
    "verb_bolt_clank": {
      "paths": [
        "res://assets/sfx/crack.ogg"
      ],
      "vol_db": -3.0,
      "pitch_jitter": 0.06,
      "cooldown_ms": 80
    },
    "verb_wedge_lock": {
      "paths": [
        "res://assets/audio/ambient/sfx_ceramic_tap.ogg"
      ],
      "vol_db": -2.0,
      "pitch_jitter": 0.03,
      "cooldown_ms": 80
    },
    "verb_imprint_slam": {
      "paths": [
        "res://assets/sfx/key_slam.ogg",
        "res://assets/sfx/foley_wax_seal_press.ogg"
      ],
      "vol_db": 0.0,
      "pitch_jitter": 0.02,
      "cooldown_ms": 200
    },
    "ritual_lamp_click": {
      "paths": [
        "res://assets/audio/ambient/sfx_lamp_click.ogg"
      ],
      "vol_db": -3.0,
      "pitch_jitter": 0.0,
      "cooldown_ms": 100
    },
    "ritual_page_flip": {
      "paths": [
        "res://assets/sfx/page_flip.ogg"
      ],
      "vol_db": -4.0,
      "pitch_jitter": 0.05,
      "cooldown_ms": 100
    },
    "voice_rain_forecast": {
      "paths": [
        "res://assets/audio/curated_voices/rain_forecast.ogg"
      ],
      "vol_db": -5.0,
      "pitch_jitter": 0.0,
      "cooldown_ms": 5000
    }
  }
}
```

#### ⑧ `localization_zh.json`（文案、提示、模板与大字预算）
- 键空间分层：`ui.*`（标题/按钮/设置/合上手账硬退出）、`hints.<level_id>.l1|l2|l3`（3 层非剧透物理引导）、`guards.*`（Tier A–D 回应）、`receipt.*`（双轨无水印导出：`to_someone` / `to_self_morning`）、`props.*`、`soul_md.*`（5 分区模板标题）。
- 每条 UI/词块文案附带 `"max_chars"` 预算及适老模式（`1.35×` 字号）折行校验标记，确保 `1280×720` 及超宽/移动端横屏安全区均零截断。

---

## 4. 权威存档 Schema 与三文件物理隔离架构

系统在 `user://` 下严格拆分为三个职责正交的持久化文件，禁止单文件混写设备设置、跨周目图鉴与单局原话。

### 4.1 三文件隔离总览

| 文件路径 | Schema 版本 | 归属 Autoload | 内容边界与禁止项 |
| :--- | :---: | :--- | :--- |
| **`user://soul_state.json`** | `3` | `SoulLedger` | 单一真相源；含多存档槽（`slot_1..3` + `p0_showcase`），每槽物理隔离 `story_fact` / `player_action` / `room_props` / `safety_boundaries` / `receipt_artifacts`。**严禁存 `model_inference`、犹豫时长、撤回次数或心理标签**。 |
| **`user://soul.md`** | 单向编译产物 | `SoulLedger` | 仅由 `soul_state.json` 活动槽位单向模板编译生成（5 分区白盒可读文件）。禁止从 `soul.md` 反向覆写结构化字段（纯单向只读编译产物，一切删除操作通过游戏内 5 步硬删接口修改 `soul_state.json`）。 |
| **`user://meta_codex.json`** | `1` | `SoulLedger`（持有 `MetaCodexDomain`） | 跨周目图鉴：仅存客观已见证的 `witnessed_life_packs[]`、`witnessed_variants[]`、`unlocked_props{}`、`journal_stages_seen[]`。**零 `raw_text`、零收集百分比、零成就分**。 |
| **`user://settings.json`** | `1` | `SoulLedger`（持有 `SettingsDomain`） | 独立硬件与无障碍设置：`master_vol_db`、`sfx_vol_db`、`ambience_vol_db`、`muted`、`font_scale`（`1.0`–`1.35`）、`high_contrast_ink`、`reduced_motion`、`haptics_enabled`、`language`、`offline_only`、`last_active_slot_id`。 |

### 4.2 `user://soul_state.json`（`schema_version: 3`）完整 JSON Schema

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "UnrulyWordsSoulStateV3",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "schema_version",
    "active_slot_id",
    "slots"
  ],
  "properties": {
    "schema_version": {
      "type": "integer",
      "const": 3
    },
    "active_slot_id": {
      "type": "string",
      "enum": [
        "slot_1",
        "slot_2",
        "slot_3",
        "p0_showcase"
      ]
    },
    "slots": {
      "type": "object",
      "additionalProperties": false,
      "properties": {
        "slot_1": {
          "$ref": "#/$defs/SlotState"
        },
        "slot_2": {
          "$ref": "#/$defs/SlotState"
        },
        "slot_3": {
          "$ref": "#/$defs/SlotState"
        },
        "p0_showcase": {
          "$ref": "#/$defs/SlotState"
        }
      }
    }
  },
  "$defs": {
    "SlotState": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "run_mode",
        "state_epoch",
        "calendar_day",
        "current_node_id",
        "safety_boundaries",
        "story_fact",
        "player_action",
        "room_props",
        "receipt_artifacts"
      ],
      "properties": {
        "run_mode": {
          "type": "string",
          "enum": [
            "p0_showcase",
            "v1_full"
          ]
        },
        "state_epoch": {
          "type": "integer",
          "minimum": 1
        },
        "calendar_day": {
          "type": "integer",
          "minimum": 1,
          "maximum": 25
        },
        "current_node_id": {
          "type": "string"
        },
        "safety_boundaries": {
          "type": "array",
          "items": {
            "type": "object",
            "additionalProperties": false,
            "required": [
              "id",
              "topic",
              "rule",
              "enabled"
            ],
            "properties": {
              "id": {
                "type": "string"
              },
              "topic": {
                "type": "string",
                "enum": [
                  "origin_family",
                  "work",
                  "medical",
                  "general"
                ]
              },
              "rule": {
                "type": "string",
                "enum": [
                  "do_not_prompt_reconcile"
                ]
              },
              "enabled": {
                "type": "boolean"
              }
            }
          }
        },
        "story_fact": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "life_pack",
            "n2_option",
            "route_resolution",
            "confirmed_facts",
            "counterpart_knows",
            "temporary_spaces",
            "closed_boundaries"
          ],
          "properties": {
            "life_pack": {
              "type": [
                "string",
                "null"
              ],
              "enum": [
                "L1",
                "L2",
                "L3",
                "L4",
                "L5",
                "L6",
                null
              ]
            },
            "n2_option": {
              "type": [
                "string",
                "null"
              ]
            },
            "route_resolution": {
              "type": "object",
              "additionalProperties": false,
              "required": [
                "mode",
                "primary",
                "secondary"
              ],
              "properties": {
                "mode": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "enum": [
                    "SINGLE",
                    "MIXED",
                    null
                  ]
                },
                "primary": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "enum": [
                    "A",
                    "B",
                    "C",
                    "D",
                    "E",
                    "F",
                    "G",
                    "M",
                    null
                  ]
                },
                "secondary": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "enum": [
                    "A",
                    "B",
                    "C",
                    "D",
                    "E",
                    "F",
                    "G",
                    null
                  ]
                }
              }
            },
            "confirmed_facts": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "fact_id",
                  "source_entry_id",
                  "day"
                ],
                "properties": {
                  "fact_id": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": [
                      "string",
                      "null"
                    ]
                  },
                  "day": {
                    "type": "integer",
                    "minimum": 1,
                    "maximum": 25
                  }
                }
              }
            },
            "counterpart_knows": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "target",
                  "fact_id",
                  "source_entry_id",
                  "day"
                ],
                "properties": {
                  "target": {
                    "type": "string"
                  },
                  "fact_id": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": "string"
                  },
                  "day": {
                    "type": "integer"
                  }
                }
              }
            },
            "temporary_spaces": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "target",
                  "scope",
                  "source_entry_id",
                  "day"
                ],
                "properties": {
                  "target": {
                    "type": "string"
                  },
                  "scope": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": "string"
                  },
                  "day": {
                    "type": "integer"
                  }
                }
              }
            },
            "closed_boundaries": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "target",
                  "source_entry_id",
                  "day",
                  "permanent"
                ],
                "properties": {
                  "target": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": "string"
                  },
                  "day": {
                    "type": "integer"
                  },
                  "permanent": {
                    "type": "boolean"
                  }
                }
              }
            }
          }
        },
        "player_action": {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "n0_snapshot",
            "coping_trace",
            "entries",
            "withdrawn_drafts",
            "observed_kindness"
          ],
          "properties": {
            "n0_snapshot": {
              "type": "object",
              "additionalProperties": false,
              "required": [
                "source_entry_id",
                "heated_noodle",
                "opened_chopsticks",
                "struck_tokens",
                "phone_flipped"
              ],
              "properties": {
                "heated_noodle": {
                  "type": "boolean"
                },
                "opened_chopsticks": {
                  "type": "boolean"
                },
                "struck_tokens": {
                  "type": "array",
                  "items": {
                    "type": "integer"
                  }
                },
                "phone_flipped": {
                  "type": "boolean"
                },
                "source_entry_id": {
                  "type": [
                    "string",
                    "null"
                  ]
                }
              }
            },
            "coping_trace": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "node_id",
                  "tag",
                  "delivery",
                  "source_entry_id"
                ],
                "properties": {
                  "node_id": {
                    "type": "string"
                  },
                  "tag": {
                    "type": "string",
                    "enum": [
                      "A",
                      "B",
                      "C",
                      "D",
                      "E",
                      "F",
                      "G",
                      "NONE"
                    ]
                  },
                  "delivery": {
                    "type": "string",
                    "enum": [
                      "sent",
                      "withdrawn",
                      "kept_silent"
                    ]
                  },
                  "source_entry_id": {
                    "type": "string"
                  }
                }
              }
            },
            "entries": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "entry_id",
                  "node_id",
                  "act",
                  "day",
                  "column",
                  "quadrant",
                  "verb",
                  "kept_segments",
                  "struck_segments",
                  "bound_prop_id",
                  "delivery_state",
                  "opt_in_reality"
                ],
                "properties": {
                  "entry_id": {
                    "type": "string"
                  },
                  "node_id": {
                    "type": "string"
                  },
                  "act": {
                    "type": "integer",
                    "minimum": 0,
                    "maximum": 4
                  },
                  "day": {
                    "type": "integer",
                    "minimum": 1,
                    "maximum": 25
                  },
                  "column": {
                    "type": "string",
                    "enum": [
                      "self_care",
                      "being_loved",
                      "loving_others"
                    ]
                  },
                  "quadrant": {
                    "type": "string",
                    "enum": [
                      "QUAD_DESK",
                      "QUAD_WINDOW",
                      "QUAD_KITCHEN_CORNER",
                      "QUAD_SHELF"
                    ]
                  },
                  "verb": {
                    "type": "string",
                    "enum": [
                      "VERB_STRIKE",
                      "VERB_REORDER",
                      "VERB_WEDGE",
                      "VERB_MARQUEE",
                      "VERB_CORRAL",
                      "VERB_IMPRINT"
                    ]
                  },
                  "kept_segments": {
                    "type": "array",
                    "items": {
                      "type": "string"
                    }
                  },
                  "struck_segments": {
                    "type": "array",
                    "items": {
                      "type": "string"
                    }
                  },
                  "bound_prop_id": {
                    "type": [
                      "string",
                      "null"
                    ]
                  },
                  "delivery_state": {
                    "type": "string",
                    "enum": [
                      "sent",
                      "kept_silent",
                      "folded_draft",
                      "acted"
                    ]
                  },
                  "opt_in_reality": {
                    "type": "boolean"
                  }
                }
              }
            },
            "withdrawn_drafts": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "draft_id",
                  "node_id",
                  "source_entry_id",
                  "text",
                  "day",
                  "status"
                ],
                "properties": {
                  "draft_id": {
                    "type": "string"
                  },
                  "node_id": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": "string"
                  },
                  "text": {
                    "type": "string"
                  },
                  "day": {
                    "type": "integer"
                  },
                  "status": {
                    "type": "string",
                    "enum": [
                      "folded",
                      "kept_silent"
                    ]
                  }
                }
              }
            },
            "observed_kindness": {
              "type": "array",
              "items": {
                "type": "object",
                "additionalProperties": false,
                "required": [
                  "kindness_id",
                  "source",
                  "fact",
                  "source_entry_id",
                  "day",
                  "attitude"
                ],
                "properties": {
                  "kindness_id": {
                    "type": "string"
                  },
                  "source": {
                    "type": "string"
                  },
                  "fact": {
                    "type": "string"
                  },
                  "source_entry_id": {
                    "type": "string"
                  },
                  "day": {
                    "type": "integer"
                  },
                  "attitude": {
                    "type": "string",
                    "enum": [
                      "accepted",
                      "unsure",
                      "not_love_to_me"
                    ]
                  }
                }
              }
            }
          }
        },
        "room_props": {
          "type": "object",
          "additionalProperties": {
            "type": "object",
            "additionalProperties": false,
            "required": [
              "state",
              "bound_entry_id"
            ],
            "properties": {
              "state": {
                "type": "string"
              },
              "bound_entry_id": {
                "type": [
                  "string",
                  "null"
                ]
              }
            }
          }
        },
        "receipt_artifacts": {
          "type": "array",
          "items": {
            "type": "object",
            "additionalProperties": false,
            "required": [
              "artifact_id",
              "file_name",
              "bound_entry_ids",
              "created_epoch"
            ],
            "properties": {
              "artifact_id": {
                "type": "string"
              },
              "file_name": {
                "type": "string"
              },
              "bound_entry_ids": {
                "type": "array",
                "items": {
                  "type": "string"
                }
              },
              "created_epoch": {
                "type": "integer"
              }
            }
          }
        }
      }
    }
  }
}
```
> **序列化黑名单拦截器（Pre-Commit Assert）**：`SoulLedger._assert_privacy_clean(dict)` 在每次写入前递归扫描全部键名，若命中 `model_inference`、`exposure_level`、`hesitation_ms`、`drag_back_count`、`attachment_style`、`healing_score`、`rolling_summary` 立即中止写盘并报 `ERR_INVALID_DATA`。

---

## 5. 向后迁移、原子写盘防断电与 5 步物理零残留删除

### 5.1 向后迁移器（v0 / v1 / v2 → v3）
启动 `SoulLedger` 时按以下确定性路径迁移，**绝不编造未发生过的玩家选项或心理推断**：
1. **v0（仅存在 v7.4 `user://soul.md`，无 `soul_state.json`）**：解析旧版 `## 栏题` 与 `- ~~struck~~` / `- **kept**`，导入为 `slot_1` 内只读历史条目（`scope: "player_action"`, `user_locked: true`, `bound_prop_id: null`），立刻生成 `schema_version: 3` 的 `soul_state.json` 并单向重编译 `soul.md`。
2. **v1 / v2（历史蓝图单槽原型 JSON）**：将扁平字段按字段映射表搬入 `slots.slot_1`，剔除废弃字段（如 `exposure_level`），补齐 `calendar`、`progression` 默认值与 `receipt_artifacts: []`，升级 `schema_version = 3`。
3. **跨版本损坏/降级保护**：若发现 `schema_version > 3`（未来版本降级运行），拒绝覆盖写入并弹出只读提示，保护玩家数据不被旧客户端抹平。

### 5.2 原子写盘与断电自愈状态机

```mermaid
stateDiagram-v2
    [*] --> ValidateDict: "收到写入请求 (预检黑名单键)"
    ValidateDict --> WriteTmp: "写 user://soul_state.json.tmp"
    WriteTmp --> VerifyTmp: "flush() + close() + 读回 JSON.parse 校验"
    VerifyTmp --> AtomicSwap: "解析通过且 schema_version==3"
    VerifyTmp --> AbortCleanTmp: "解析失败 / 磁盘满 -> 删除 .tmp 保留原文件"
    AtomicSwap --> PurgeResidual: "DirAccess.rename_absolute(.tmp, .json)"
    PurgeResidual --> CompileMD: "仅清理本事务 .tmp/.bak 并发布内存"
    CompileMD --> [*]: "单向编译 user://soul.md"
```

- **启动断电恢复规则**：若启动时 `soul_state.json` 缺失或 `JSON.parse` 损坏，而 `soul_state.json.tmp` 存在且通过 `JSON.parse` + `schema_version` 校验，则自动将 `.tmp` 恢复为主文件并删去残留 `.tmp`；否则将损坏主文件隔离重命名为 `user://soul_state.corrupt.<timestamp>.json` 并向玩家显示非阻塞恢复提示，**绝不静默清空或覆盖旧存档**。
- **测试无头隔离**：保留 `soul_journal.gd:9` 约定，当命令行含 `--smoke-test`、`--capture-shots`、`--rehearse` 且未显式指定 `--allow-disk-save` 时，读写定向至内存或 `user://test_sandbox/`，避免污染真实玩家存档。

### 5.3 Commit-Before-Publish 5 步物理零残留删除事务（`delete_memory(slot_id, entry_id)`）

严格确立 **`DirAccess.rename_absolute(.tmp, user://soul_state.json)` 为唯一原子持久提交点**，根治提交后派生文件 I/O 失败导致的内存/磁盘分裂，并覆盖 `n0_snapshot` 开场动作级联清理（关闭 Codex `F2` / `F3`）：

1. **Step 1 · 纯函数构造 `next_state` 并全量级联清除因果来源（含 `n0_snapshot`）**：深拷贝当前活动槽为 `next_state`；从 `player_action.entries` 硬删 `entry_id`；按 `source_entry_id == entry_id` 级联清除 `confirmed_facts`、`counterpart_knows`、`temporary_spaces`、`closed_boundaries`、`coping_trace`、`withdrawn_drafts`、`observed_kindness`；**若 `player_action.n0_snapshot.source_entry_id == entry_id`，同步将 `n0_snapshot` 复位为中立态 `{source_entry_id: null, heated_noodle: false, opened_chopsticks: false, struck_tokens: [], phone_flipped: false}`**，确保终幕不再回放已删开场动作；复位关联 `room_props` 并从 `receipt_artifacts` 原子剔除含该 `entry_id` 的旧回执元数据；递增 `state_epoch += 1`。
2. **Step 2 · 取消旧纪元在途任务**：取消所有绑定旧 `state_epoch` 的异步导出/渲染任务。
3. **Step 3 · 唯一原子持久提交点（`rename_absolute`）**：执行 `_assert_privacy_clean(next_state)` → 写入 `user://soul_state.json.tmp` → `flush()` + `close()` → 读回 `JSON.parse` 与 `schema_version == 3` 校验 → `DirAccess.rename_absolute(.tmp, user://soul_state.json)`。**若本步任一环节失败（如磁盘满）**：立即删除本事务 `.tmp`，**绝不修改内存态也不发 3D 信号**，弹出非阻塞保存失败提示。
4. **Step 4 · 提交成功后立即发布内存与 3D 回滚**：`rename_absolute` 返回 `OK` 的瞬间，立即用 `next_state` 替换内存态、清空易失草稿缓冲并广播 `EventBus.ledger.entry_hard_deleted(entry_id, new_epoch, affected_props)`，驱动 `DeskWorld` 安全重置 3D 纪念物（含 `has_meta("act")` 防护），确保内存与已持久化的主 JSON 永不分裂。
5. **Step 5 · 幂等派生文件对账与事务级清残**：仅清理本事务生成的 `.tmp`/`.bak` 文件、删除受影响历史本地回执 PNG、单向重编译 `user://soul.md`。若任意派生文件 I/O 失败，记录非阻塞警告并由下次启动自动对账修复，绝不回滚已提交的主 JSON 或造成内存/磁盘不一致。
---

## 6. 上下游模块精确接口契约（严格 3 `Node` Autoload · 遵循 R-06 & M19）

全项目严格限定仅 **3 个 `Node` Autoload**（`EventBus`、`SoulLedger`、`AudioDirector`）。`SoulLedger` 作为薄 `Node` 入口，内部持有 4 个零 `Node` 依赖的纯 `RefCounted` 领域对象（`StateLedgerDomain`、`MetaCodexDomain`、`SettingsDomain`、`ConfigRegistry`），杜绝 Autoload 膨胀与 `RefCounted` 直接挂 Autoload 的非法架构：

| 入口 / 归属领域 | 方向 | 方法 / 信号签名 | 契约说明 |
| :--- | :--- | :--- | :--- |
| **`SoulLedger.config` (`ConfigRegistry`)** | 下游读取 | `get_node_spec(node_id) -> Dictionary`<br>`get_phrase_scene(node_id, life_pack, conflict_id, reconcile_safe_only: bool) -> Dictionary`<br>`get_prop_spec(prop_id) -> Dictionary`<br>`get_audio_cue(cue_id) -> Dictionary` | 启动期一次性解析 `res://data/*.json` 并建只读哈希索引；当 `reconcile_safe_only == true` 时在返回前自动剔除 `reconcile_safe == false` 的条目并切至 `fallback_variant_id`。 |
| **`SoulLedger` (`StateLedgerDomain`)** | 上游写入 | `commit_edit(slot_id: String, payload: Dictionary) -> String`<br>`set_safety_boundary(slot_id: String, topic: String, rule: String, enabled: bool) -> Error` | 校验黑名单键与合法枚举（绝不写入 `nudge_tier`），递增 `state_epoch`，执行 Commit-Before-Publish 原子写盘与单向编译 `user://soul.md`。 |
| **`SoulLedger` (`StateLedgerDomain`)** | 双向操作 | `delete_memory(slot_id: String, entry_id: String) -> Error`<br>`switch_slot(slot_id: String) -> Error`<br>`export_receipt_png(slot_id: String, track: String, vp: SubViewport) -> Dictionary` | `delete_memory` 严格按 §5.3 五步 Commit-Before-Publish 执行；`export_receipt_png` 记录 `receipt_artifacts` 并默认无水印。 |
| **`EventBus.ledger` (`LedgerBridge`)** | 下游通知 | `entry_hard_deleted(entry_id, new_epoch, affected_props)`<br>`ledger_committed(slot_id, state_epoch, entry_id)`<br>`prop_state_changed(prop_id, quadrant, new_state, bound_entry_id)` | 仅在磁盘持久化返回 `OK` 后由 `SoulLedger` 通过 `EventBus.ledger` 广播，通知 `DeskWorld`、`CameraRig` 与手账抽屉同步更新。 |
| **`SoulLedger.codex` & `SoulLedger.settings`** | 读写接口 | `codex.record_witnessed(life_pack, variant_id, prop_ids)`<br>`settings.get_font_scale() -> float` / `set_setting(key, val)` | 与单局 `soul_state.json` 物理文件隔离；切换周目或删除单局记录绝不破坏 `settings.json` 与 `meta_codex.json`。 |

---

## 7. 静态 Schema 校验与 CI 门禁规则（`tools/validate_v8_data.py`）

在保留 `validate_v61_contract.py` 语义基础上，扩展为 CI 必跑脚本 `tools/validate_v8_data.py`，命中任意失败即退出码 `1`：

1. **JSON 结构与类型校验**：校验 8 张 `res://data/*.json` 符合各自必填键、枚举与类型，禁止多余未知字段。
2. **跨表外键完整性（Zero Broken FK）**：`chapters.level_id` ∈ `levels`；`levels.phrase_scene_id` ∈ `phrases_algebra`；`levels.audio_ambience_cue` ∈ `audio_cues`；`props_catalog[].glb_slot` 与 `audio_cues` 中的物理资源路径必须在 `unruly_words/assets/` 中真实存在（或标明 V1.0 待资产合入清单白名单）；`localization_zh.json` 必须覆盖全部引用的 `loc_key`。
3. **日历单调性与四象限覆盖**：`chapters.json` 主线 `LVL_01..LVL_18` 满足 `day[i] <= day[i+1]` 且覆盖 `Day 1..25`；每象限 `QUAD_*` 至少拥有合法可聚焦道具。
4. **TokenScene 逐字代数与四态完备**：对 `phrases_algebra.json` 全部场景执行 `Build(T, kept_indices, insert_pos, insert_text) == expected` 校验；检查零句首标点、零双标点；强制每个主线场景具备 `FULL_STRIKE`、`HALF_STRIKE`、`FULL_KEEP`、`SILENCE` 四类合法结果。
5. **64 格路由纯函数全覆盖**：穷举 `(A..G, NONE) × (A..G, NONE)` 共 64 种组合，校验 `conflict_arcs_A_G_M.json` 路由输出 100% 确定性无空洞。
6. **反说教与安全轨硬扫描**：扫描 `phrases_algebra.json`、`life_packs_L1_L6.json`、`localization_zh.json` 是否误含 M05 黑名单禁用词（咨询室腔/塑料鸡汤）；校验 `reconcile_safe == true` 集合中不含任何原生家庭和解引导词；校验未含 `unlocks_child` 标记的分支不含子女称谓。
7. **字形子集覆盖闭环**：联合扫描全部 8 张 JSON 中所有非 ASCII 字符，验证其 100% 落入 `unruly_words/assets/fonts/PaperDesk.ttf` 的 `cmap` 表（同步升级 `tools/subset_wordshop_font.py` 扫描范围）。
8. **存档黑名单静态红线**：校验示例存档夹具与反序列化测试夹具，确认不存在任何 `model_inference` 类推断字段。

---

## 8. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 域 | P0 赛前路演版（同源精剪切片） | V1.0 完整正式版（45–75 分钟全量） |
| :--- | :--- | :--- |
| **静态配置管线** | 按 M25 零重写策略，P0 保留既有 `level_data.gd` + 4 套便签常量表稳定运行；8 张 `res://data/*.json` 全管线与 `ConfigRegistry` 排入 V1.0 M1（`WBS-V1-02`）。 | 补全 `LVL_01..LVL_18` + `INT_01..04` 全量数据、`L1–L6 × A–G/M` 全矩阵语料及 24 个 `.glb` 全资产注册。 |
| **存档与零残留** | **100% 完整实装** `user://soul_state.json`（v3）、原子写盘、5 步物理零残留硬删（含清理 `*.bak/*.tmp` 与 stale PNG）及单向编译 `user://soul.md`。 | 激活界面层 3 存档槽管理 UI、完整多周目 `user://meta_codex.json` 书架图鉴回望及 v0/v1/v2 在线自动迁移测试集。 |
| **CI 校验脚本** | 跑通 `tools/validate_v8_data.py` 对 P0 切片与核心 Token 代数、`PaperDesk.ttf` 子集覆盖校验。 | 全量 18 场景 × 64 格路由 × 70 条飞书原声映射全覆盖门禁。 |

---

## 9. 实测问题（`ISSUES`）与可验证验收标准

### 9.1 仓库与上游文档实测核查清单（`ISSUES`）
1. **代码持久化缺失（`unruly_words/scripts/soul_journal.gd:1-43`）**：当前无 `user://soul_state.json`、无 `schema_version`、无 `state_epoch`、无 `.bak` 清理、无 3D 物件外键回滚，且 `main.gd:429-437` 删除时直接调用 `child.get_meta("act")`（缺 `has_meta` 防护）且未处理 `main.gd:1477` 导出的历史 PNG。
2. **数据硬编码耦合（`unruly_words/scripts/level_data.gd:7-69` & `main.gd:824-828, 854-855, 1606` & `sfx.gd:3-16`）**：关卡、光标成长、手账默认文案与音频路径全部写死在 `.gd` 常量中，无法零改代码扩展关卡或语境包。
3. **跨模块契约与屏幕方向漂移**：`docs/research/scripts/script_v61_verified_core.json:18-23` 与 `validate_v61_contract.py:21-23` 仍断言 `720×1280` 竖屏（`orientation=1`），与 `unruly_words/project.godot:26-30`（`1280×720` 横屏 `orientation=0`）及 M01 裁决冲突；Wave 1 模块 M03（`LVL_01..LVL_18` / `meal_bowl`）、M07（`LVL_01..18`）、M09（`prop_soup_bowl`）、M12（`noodle_bowl`）存在 ID 前缀不统一，已由本规格 §2 建立显式双键映射表收口。

### 9.2 工程落地验收标准
- [ ] **CI 静态门禁全绿**：`python3 tools/validate_v8_data.py` 对 8 张配置表校验退出码为 `0`（零外键悬空、零词表黑名单命中、零字库缺字）。
- [ ] **Godot 无头端到端回放（`tests/rehearse.gd`）**：跑通 P0 切片与 4 现实对照用例，验证 `soul_state.json` 严格满足 JSON Schema v3 且零黑名单键。
- [ ] **断电/删除对抗测试**：人工制造损坏主文件 + 合法 `.tmp`、遗留 `.bak`、在途模拟异步回包与关联回执 PNG，验证重启自愈与 `delete_memory()` 后 `*.tmp`/`*.bak` 数为 `0`、关联 3D 道具归位 `neutral_idle`、过期回调 `0` 写入。
---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **权威机器校验真相源**：本模块与 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json) 100% 同步，所有 Schema、枚举（22 节点 `LVL_01..18` + `INT_01..04`、6 动词、8 障碍 `OBS_REGEN..OBS_ORIGAMI_FLIP`、5 光相含 `overcast`、22 `prop_*` → 24 `.glb` 槽位外键）与删除事务已由 [validate_v8_design.py](../validate_v8_design.py) 自动化实测通过。
2. **Commit-Before-Publish 删除事务与损坏存档隔离（关闭 Codex BLOCKER-03/04/05）**：
   - 严禁持久化 `nudge_tier`（Tier A–D 仅限内存即时回应）。
   - 删除 `entry_id` 时先构造纯副本 `next_state`：级联清除所有 `source_entry_id == entry_id` 的 `confirmed_facts` / `counterpart_knows` / `temporary_spaces` / `closed_boundaries` / `coping_trace` / `withdrawn_drafts` / `observed_kindness`，回滚 `room_props`，并**在同一事务内从 `receipt_artifacts` 原子剔除含该 ID 的旧回执记录**；先写 `.tmp` → `flush()` → JSON 解析校验 → `rename_absolute` → 仅清理本事务 `.tmp/.bak` → 重编译 `soul.md`；**确认落盘 `OK` 后才更新内存并广播 3D 回滚信号**。
   - 写盘失败时原样中止并提示错误；启动遇损坏主文件且无有效 `.tmp` 时，隔离重命名为 `user://soul_state.corrupt.<timestamp>.json` 并提示玩家，**绝不静默清空覆写**。
   - **章节回看模式（`ChapterReplayMode`）** 仅克隆只读快照在沙箱运行，绝不回写 `slots[active_slot_id]`；**关内中途退回标题** 仅保存 `current_node_id` 检查点并丢弃未提交划痕。
