<!-- module_id: M02 | pillar: 核心与叙事 | priority: P0 核心骨架 | status: ISSUES | tags: 世界观, 空间叙事, 房间氛围, 四象限空间, 物理符号学 -->

# M02 世界观与四象限空间叙事规格书（Worldbuilding & Space Architect）

> **模块归属**：`M02` · 核心与叙事 ｜ **优先级**：`P0 核心骨架` ｜ **适用轨道**：`P0 赛前路演版` & `V1.0 完整正式版`  
> **基线依据**：`docs/game_design_v8/00_CHARTER_AND_CONTEXT.md`、`docs/research/blueprints/04_feishu_aligned_master_blueprint.md`、`docs/research/blueprints/06_out_of_drafts_v61_unified_script.md` 及 `unruly_words/scripts/{desk_world.gd, still_life.gd, model_slots.gd, soul_journal.gd}`。

---

## 一、模块目标与相对 v7.4 的核心跃升

`M02` 负责将《字不听话》从「单一夜间木桌 + 平面背景窗」的 6 关解谜容器，升级为具备商业独立游戏空间叙事深度的**可切视角、可随时间与因果演变的完整生活居室**。空间本身就是无旁白的叙事文本：玩家不需要听主角自我剖析，通过窗外四时、冰箱上的便签、凉透又热起的面碗、抽屉里折起的信纸，即可直观读懂一个普通人如何在 25 天乃至跨月的日常里，从麻木扛压走向自我接纳、认出微善意并稳稳递出照料。

| 评估维度 | v7.4 现状（实测基线） | v8.0 M02 目标规格 | 核心叙事与工程价值 |
| :--- | :--- | :--- | :--- |
| **空间拓扑** | `desk_world.gd` 仅建单张书桌与后墙，4 个机位全锁死在书桌上方俯视。 | 扩展为 **4 个有机连通功能象限**（`QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF`）与自由回望概览位。 | 支撑《Unpacking》级空间探索与跨周物理取证，不再把所有情绪硬塞进桌面 6 个点位。 |
| **时间与因果机制** | `still_life.gd:145` 将 `sprout.scale` 直接绑定 `daylight` 浮点值；`desk_world.gd:195-202` 存在 `love_bar_fill` 进度条。 | **三线物理彻底解耦**：自然时间流（天气/日照）× 因果事件账本（`user://soul_state.json`）× 关系余波（边界与折痕）。废除天气/进度条对善意打分。 | 严守飞书红线：阴雨天也能好好吃顿热饭，晴天也不会自动抹平未解决的尴尬。 |
| **静物演变精度** | `SOUVENIR_SLOTS` 仅 6 个固定坐标单向 `spawn_souvenir`，无法退回、替换或跨周演化。 | 建立 **16 类房间物理符号辞典**，每个道具绑定 `bound_entry_id` 与多态状态机，支持 5 步硬删即刻回滚至基线态。 | 让 `soul.md` 白盒记忆拥有 3D 物理实体回响，“删掉即真的忘掉并撤回桌面痕迹”。 |
| **人群与处境适配** | 仅单一都市青年桌面（面碗/猫/草莓盒/马克杯/便签）。 | 完整适配 **`L1–L6` 生活境遇微差异布局** × `A–G/M` 冲突修辞 × `do_not_prompt_reconcile` 伦理硬锁，零问卷无感切换。 | 覆盖 18–70 岁真实生活切片，杜绝凭空捏造室友、子女、伴侣或强迫和解物品。 |
| **资产复用路径** | 仅有 `lamp.glb` 实装，根目录 `assets/models`（8 套 CC0）与 `assets/hdris`（4 套 1K HDRI）尚未接入 `unruly_words/`。 | 统一纳入 `ModelSlots` 热替换与 HDRI 环境映射管线，桌面编辑区保持原物理边界 `1.06m × 0.62m` 零破坏。 | 保证 P0 封版零风险，V1.0 资产平滑升级。 |

---

## 二、房间四象限空间拓扑与镜头导轨体系（`QUAD_*`）

为确保上游物理文字玩法（`VERB_*`）既有手感坐标零破坏，空间坐标以现有 `desk_world.gd` 为绝对原点：**书桌中心为 `(0, 0, 0)`，桌面顶面严格为 `Y = 0.0`，玩家正向朝 `-Z`，右侧为 `+X`**。桌面物理编辑垫保留 `ARENA_HALF_X = 1.06`、`ARENA_HALF_Z = 0.62`。

```mermaid
flowchart LR
    OVERVIEW["VIEW_OVERVIEW 房间斜俯瞰"] <--> DESK["QUAD_DESK 书桌主编辑区"]
    DESK <-->|向上/窗台锚点| WINDOW["QUAD_WINDOW 雨窗与窗台气象区"]
    DESK <-->|向左摇移/热食锚点| KITCHEN["QUAD_KITCHEN_CORNER 冰箱与热食角"]
    DESK <-->|向右摇移/抽屉锚点| SHELF["QUAD_SHELF 陈列架与手账抽屉"]
    WINDOW -.->|微风/天光投影| DESK
    KITCHEN -.->|热汽声景/便签回指| DESK
    SHELF -.->|soul.md 实物对照/暂存笺| DESK
```

### 1. 四象限空间边界与核心功能契约

| 象限 ID | 空间包围盒（米，相对书桌原点） | 承接资产与核心静物 | 玩法交互与叙事职责 |
| :--- | :--- | :--- | :--- |
| **`QUAD_DESK`** | `X ∈ [-1.50, 1.50]`<br>`Z ∈ [-0.80, 0.80]`<br>`Y ∈ [-0.75, 0.90]` | 现有书桌、皮质垫、信纸、红光标、活字轨、实体大回车、邮戳、迷你小票机、`tea_set_01`、临时碗筷与 3 个即时纪念位。 | 主编辑舞台，承载 6 大物理动词 `VERB_*` 与“三态轻推台”；桌面不堆积过多长期陈列品，只留“当下正发生的事”。 |
| **`QUAD_WINDOW`** | `X ∈ [-2.10, 2.10]`<br>`Z ∈ [-1.55, -0.82]`<br>`Y ∈ [0.05, 1.65]` | 双层窗框（`courtyard.gdshader` 都市天际线 + `rain_window.gdshader` 玻璃雨雾）、窗台木板、盆栽（迁移 `potted_plant_02` 替换程序球叶）、纸质挂历/晾衣夹、窗外电线与远邻灯光。 | 表达自然时间流逝与外界存在感（不代表好坏分数）；支撑“陪灯亮一会儿”呼吸注视与跨月季节感知。 |
| **`QUAD_KITCHEN_CORNER`** | `X ∈ [-3.25, -1.55]`<br>`Z ∈ [-1.35, 0.65]`<br>`Y ∈ [-0.75, 1.75]` | 单门复古小冰箱（门体磁贴面板、冷藏微光缝）、台面电磁炉/微波炉、晾碗架（单/双碗与奶瓶槽位）、保温袋挂钩、暖色马克杯与热食区。 | 承载“吃没吃饭、热没热面、谁带过饭”的硬因果证据。冰箱贴与晾碗架直接反映独居/照护/带饭事实。 |
| **`QUAD_SHELF`** | `X ∈ [1.55, 3.15]`<br>`Z ∈ [-1.25, 0.75]`<br>`Y ∈ [-0.75, 1.80]` | 胡桃木三层陈列架（扩展收纳原 `SOUVENIR_SLOTS` 的长期纪念物）、木框圆镜/拍立得相框（接入 `ornate_mirror_01` 与手绘拍立得）、旧纸箱（`cardboard_box_01`）、右侧拉出式**手账与信笺抽屉**。 | 承载 `soul.md` 实体手账本、幕 1 擦雾镜面、终幕暂存折痕信笺与“静音折叠”后的物理抽屉收容。 |

### 2. 镜头预设矩阵（扩展 `desk_world.gd::CAMERA_PRESETS`）

保留现有 `TITLE`、`LETTER`、`EDITOR`、`END` 键名向后兼容，新增四象限焦点与总览机位；切镜统一使用 `CubicEaseOut`（0.55s–0.65s），并依据目标象限自动触发非目标象限的高遮挡体（如侧墙、灯罩边缘）平滑淡出或位移避让，保证视口 720×1280 竖屏与 16:9 横屏双端构图不被遮挡。

| 预设名 | 相机位置 `pos` (`Vector3`) | 注视点 `target` (`Vector3`) | `fov` | 适用节点与触发方式 |
| :--- | :--- | :--- | :--- | :--- |
| `TITLE` / `EDITOR` / `LETTER` / `END` | 保持 `desk_world.gd:9-14` 既有定义不变 | 同左 | 40.0 / 38.0 | `QUAD_DESK` 主流程与 P0 向后兼容 |
| `QUAD_DESK` | `(0.0, 1.78, 1.48)` | `(0.0, 0.02, 0.04)` | 40.0 | 默认编辑与短笺工作视角（等效 `EDITOR`） |
| `QUAD_WINDOW` | `(0.05, 0.62, 0.48)` | `(0.0, 0.56, -0.95)` | 42.0 | 点击窗沿/长按呼吸/幕间看雨与观察盆栽 |
| `QUAD_KITCHEN_CORNER` | `(-0.95, 0.88, 1.15)` | `(-2.25, 0.55, -0.35)` | 42.0 | 左侧锚点切换：查看冰箱贴、热食、保温袋与晾碗架 |
| `QUAD_SHELF` | `(0.95, 0.82, 1.15)` | `(2.22, 0.48, -0.25)` | 42.0 | 右侧锚点切换：查看陈列纪念物、擦镜面、打开手账抽屉 |
| `VIEW_OVERVIEW` | `(0.18, 1.38, 2.75)` | `(0.0, 0.38, -0.35)` | 46.0 | 幕间转场 & 终幕第 5 拍“唯一拉远回望整个房间” |

---

## 三、跨 25 天 / 跨月的时间流逝空间表征

### 1. 日历统一映射与三线隔离原则

为桥接总宪章的 **25 天/跨月完整结构** 与 `v6.1` 剧本验证过的 **Day 1–18 核心节点**，系统引入单一单调的 `calendar_day`（整数 `1..25` 及 `30+` 跨月自由漫游态）和 `stage_id`：
- **P0 路演精剪**：映射 `Day 1 (Prologue)` → `Day 8 (Act II)` → `Day 9 早晨 (Act III/End)` 或 6 关压缩光相（`night -> lamp -> dusk -> morning`）。
- **V1.0 完整正式版**：严格覆盖 `Prologue (Day 1)` → `Act I (Day 2–6)` → `Act II (Day 10–15)` → `Act III (Day 18–24)` → `Finale & Cross-Month Epilogue (Day 25 / M+1)`。

> **三线因果防污染铁律**：
> 1. **自然时间流（`calendar_day` 独占）**：只驱动窗外昼夜气象、远景楼宇作息灯火、挂历页码与风声，**绝不允许因玩家操作结果而“惩罚性下雨”或“奖励性放晴”**。
> 2. **因果事件账本层（`entries` + `actions_done` 独占）**：决定碗里是凉面还是热汤、洗净的保温袋是否挂上挂钩、盆栽是否被修剪或浇过水、冰箱是否贴上新便签。
> 3. **关系余波与边界层（`temporary_spaces` + `closed_boundaries` + `withdrawn_drafts` 独占）**：决定折叠信纸躺在抽屉还是被寄出、特定联系人便签是否被折起封存。

### 2. 跨 25 天 / 跨月五维空间演变矩阵

| 演进维度 | 序幕 · Day 1（冷雨入夜） | 幕 1 · Day 2–6（灯下自顾） | 幕 2 · Day 10–15（微光来访） | 幕 3 · Day 18–24（留出余地） | 终幕与跨月 · Day 25 / M+1 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. 窗外天气与都市生态 (`QUAD_WINDOW`)** | 暴雨贴窗（`rain_amount=0.88`），`courtyard` 对楼仅零星冷光窗口，玻璃边缘凝雾（`fog_amount=0.35`）。 | 小雨转阴或深夜静雨（`lamp` 光相），偶有外卖车灯流光掠过窗面，雾气退至边角。 | 雨停后潮湿黄昏（`dusk`），天边现暖橙云隙，对楼亮起几户做晚饭的暖黄窗口，雨滴仅留残痕。 | 晴朗微风晨光与午后清透天色（`morning`），玻璃微尘可见阳光斜束（`light_shaft`），窗外行道树冠泛新绿。 | 跨月晴云轮转（随真实时钟/周目自由切换昼夜而不锁定结局），玻璃透亮，窗外偶见鸟影掠过。 |
| **2. 盆栽生长 (`QUAD_WINDOW` 右侧)** | 陶盆干土略裂，仅见 1 枚蜷缩灰绿嫩芽（解除与 `daylight` 的强绑定，基线 `growth_stage=0`）。 | 若有过热食/浇水停顿，土壤微湿，嫩芽舒展至 2 片真叶（`growth_stage=1`）；未照料则保持微卷但仍存活。 | 抽出 2 根新枝与细小侧叶（`growth_stage=2`），若有 `G` 线修枝事件，剪口处涂有干爽草木灰痕。 | 新叶完全展开并向窗光侧微微倾斜（`growth_stage=3`），花盆边沿贴着一张水位线小贴士（`G3` 触发时）。 | 抽出一朵小小白花或稳健新梢（`growth_stage=4`），作为时间确实流逝而非原地打转的静默见证。 |
| **3. 冰箱门与冰箱贴 (`QUAD_KITCHEN_CORNER`)** | 冰箱门光秃素净，仅压着一张旧水电缴费单与一枚磨损蓝磁扣。 | 根据 `N1/N2` 选择吸附第 1 张生活磁贴（如超市小票或社区电话贴）；门缝在夜晚开关时漏出 0.4s 冷白光。 | 若 `N3` 真实收过带饭（`n3_meal_received`），挂钩出现洗净折好的保温袋；若发生 `B3/C3` 交接，贴上轮值/作息便签。 | 冰箱贴逐渐形成松散有序的“生活时间轴”，磁贴间留有空白喘息区，绝不堆满。 | 跨月后保留本局最终真实磁贴组合，玩家点击任意一枚即可静默浮现 1 行对应的 `soul.md` 来源时间与原文。 |
| **4. 食物与餐具 (`QUAD_DESK` & `KITCHEN`)** | 桌正中一碗泛冷油花的汤面、未拆封竹筷、半杯凉水；厨房晾碗架空置。 | 若热过面，碗中冒微弱热气（或换为洗净倒扣在晾碗架的空碗）；凉水换为带茶渍的温热马克杯（`mug_warm`）。 | 外界微善意到来时（按轨分流）：带来一盒敞口草莓或热豆浆杯；晾碗架多出第二只借用后洗净的杯子或倒扣奶瓶。 | 餐具各归其位，桌面不再被外卖盒占据，只留一杯现泡茶与干净杯垫供写作承托。 | 跨月后日用品呈“安稳在用”状态（热气微袅的茶杯、干净抹布），无狼藉也无刻意一尘不染的样板间感。 |
| **5. 书堆、日历与旧物 (`QUAD_DESK` & `SHELF`)** | 桌后三本堆叠凌乱的厚书（夹着皱折红书签）、未拆快递纸箱（`cardboard_box_01`）堆在架下，挂历停在 `Day 1`。 | 挂历撕至本周；书堆整理成一摞平放、一本摊开压着铅笔；若触发 `D1`，多出病历袋；若触发 `F1` 静音，对应通道卡折叠进抽屉。 | 陈列架摆上 1–2 件已沉淀的 `Act I/II` 纪念物（如拍立得、票据夹）；纸箱拆平收至架侧，空间感随之略微敞开。 | `soul.md` 实体手账本由薄变厚，书脊贴着 3 枚颜色各异的素色标签；红光标解锁全部 2 道黄铜光环。 | 抽屉微启，并列安放“留给自己 / 别人留下 / 折好未发或已寄出”的信笺与蜡封邮戳。 |

---

## 四、房间物理符号学辞典（无旁白空间叙事）

每件物体承担“双态表达”——不靠弹窗解释主角多累或多孤独，仅通过材质粗糙度、倾斜角、热气、水渍与收纳位置传递心理压力与真实回暖：

| `prop_id` | 所属象限 | 底层模型/槽位 | 压力/防备基线态（无旁白痛点） | 回暖/照顾生效态（真实事件驱动） | 绑定 `soul_state.json` 键 | 5 步硬删回滚行为 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `noodle_bowl` | `QUAD_DESK` / `KITCHEN` | `noodle_bowl.glb` | 汤面凝固泛冷油膜、无热气、未拆封筷子压在碗边。 | 汤面微颤热气粒子、筷套撕开平放、事后洗净倒扣入晾碗架。 | `n0_snapshot.heated_noodle` / `actions_done` | 若删除对应条目，立即复位为未热/未收碗基线（若尚在幕中）或移除该次餐食痕迹。 |
| `mug_warm` | `QUAD_DESK` | `mug_warm.glb` / `tea_set_01` | 空杯底残存干涸咖啡圈、杯把背向玩家。 | 注入琥珀色热茶、杯壁微潮水痕、杯把转向惯用手侧方便拿起。 | `room_props.mug_warm.bound_entry_id` | 删条后水汽与新茶消失，恢复凉置态。 |
| `phone_slab` | `QUAD_DESK` | 程序建模+纹理屏幕 | 屏幕泛冷蓝消息红点、或猛然“笃”一声反扣熄屏朝下，边角有微磨痕。 | 平放熄屏无红点打扰，或屏幕显示干净简洁的草稿折痕卡片。 | `n0_snapshot.phone_flipped` / `withdrawn_drafts` | 重置对应未发送草稿卡片与角标状态。 |
| `desk_lamp` | `QUAD_DESK` | `desk_lamp_arm_01` / `lamp.glb` | 灯臂低垂压近桌面，形成狭窄高对比局部光斑，周围房间暗沉。 | 灯头略微抬高 8°，暖光角由 38° 扩至 52°，照亮手边茶杯与手账边缘。 | `room_state.lamp_tilt_state` | 恢复初始压低照明角度（不影响 `daylight`）。 |
| `insulated_bag` | `QUAD_KITCHEN_CORNER` | `paper_note` / 新增布艺挂袋 | 不存在（未收饭绝不凭空生成，严防凭空欠债）。 | 洗净折叠整齐挂在厨房角挂钩上，露出半截超市小票边角。 | `actions_done` 含 `n3_meal_received` | 严格同步隐藏并移除挂钩碰撞与交互热区。 |
| `fridge_magnets` | `QUAD_KITCHEN_CORNER` | 平面贴图卡槽（多槽） | 门面空荡仅余催费单与歪斜磁扣。 | 贴上带手写字迹的冰箱贴（如“周二四六七点换班”“土豆丝”）。 | `entries[].bound_prop_id == "fridge_magnets"` | 即刻撕除对应 `bound_entry_id` 磁贴，恢复门面空位。 |
| `dish_rack` | `QUAD_KITCHEN_CORNER` | 晾碗架组合件 | 堆着未洗旧盘子或彻底空置积灰。 | 出现洗净倒扣的碗、或第二只客用杯/婴儿奶瓶（依 `L1–L6` 与事件）。 | `actions_done` / `n2_option` | 回滚为对应基线数量，严禁残留多余餐具。 |
| `potted_plant` | `QUAD_WINDOW` | `potted_plant_02` | 盆土灰白发干，叶梢略微下垂（不枯死）。 | 叶片舒展、土色深润、新梢随 `calendar_day` 逐周长高。 | `room_state.plant_stage` + `actions_done` | 回退关联照料标记（如 `G3` 水位线便签贴），保留自然天数底座。 |
| `wall_calendar` | `QUAD_WINDOW` | 挂历/翻页立牌 | 停留在 `Day 1`（或大字模式展示本周）。 | 翻过的旧页卷起保留在上方夹扣，当天日期用红笔轻轻画圈。 | `calendar_day` | 仅受绝对日历控制，不随删除回退天数。 |
| `vanity_mirror` | `QUAD_SHELF` | `ornate_mirror_01` + `mirror_fog.gdshader` | 镜面覆满 85% 乳白水雾，看不清倒影与贴纸。 | 幕 1 擦开约 35% 即显影角落自留便签与暖黄台灯柔光剪影（避开恐怖谷人脸）。 | `entries` (Act I 擦镜动作) | 若擦除记忆，镜面恢复轻雾待擦状态。 |
| `soul_drawer` | `QUAD_SHELF` | 书桌右侧抽屉 + `paper_note` | 抽屉紧闭，金属拉手无光泽。 | 微拉留缝 4cm，内放手写《soul.md》布面手账本、蜡封邮戳与暂存折痕信笺。 | `withdrawn_drafts` / `soul_entries` | 抽屉内对应信笺模型物理销毁，不留折叠残影。 |
| `polaroid_frame` | `QUAD_SHELF` | 木框相框 + 2D 插画纹理 | 相框倒扣朝下，背面朝外。 | 竖起并嵌入手绘暖调拍立得（按 `L1–L6` 与真实发生事件装配）。 | `life_pack` + `observed_kindness` | 删去对应善意记录时，相框重新平静放平或换回中性卡纸。 |
| `cardboard_box` | `QUAD_SHELF` | `cardboard_box_01` | 未拆封快递/退回礼盒横在架下占道积灰。 | 被拆开压平靠墙立放，或替换成干净的收纳布篮（`F` 线退回礼盒则封箱入深柜）。 | `life_pack` + `closed_boundaries` | 按边界态还原或隐藏。 |
| `desk_blotter_rail` | `QUAD_DESK` | 取代原 `love_bar_fill` | **重要整改**：废弃原 `desk_world.gd:195` 黄色数值进度条，改为纯机械黄铜镶边与微弱红光标呼吸灯槽，仅反映当前交互按压物理张力，绝不映射“爱意分数”。 | 保持沉稳黄铜光泽。 | 无评分键 | 彻底消除隐藏积分视觉暗示。 |

---

## 五、6 组生活境遇包 `L1–L6` 房间微差异布局矩阵

严格遵守 `v6.1` **共同起点 `N0` 铁律**：在 `Day 1 (N0)` 开局阶段，房间保持**完全中性、去身份化**基线（一碗凉面、一双未拆筷、一杯水、一盏台灯、雨窗与三本素皮书），绝不预先摆出工牌、奶瓶、老花镜或婚戒。待玩家通过 `N1–N2` 桌面日常便签自然确认生活处境 `L1–L6` 后，于 `Day 2` 之后无声落位下列微差异布局：

| 生活境遇包 | 核心生活语境 | `QUAD_DESK` 微差异道具 | `QUAD_WINDOW` 微差异 | `QUAD_KITCHEN_CORNER` 微差异 | `QUAD_SHELF` 微差异 | 绝对禁区（防越权生成） |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`L1` 学业与同伴** | 宿舍/合租小书桌、小组作业与面试 | 一沓夹着长尾夹的 A4 论文打印稿、荧光笔、校园卡套反面（无姓名）。 | 窗台放着一罐速溶咖啡与折叠小台历。 | **无明火灶台**：电磁炉隐去，换成电热水壶与熟食水果盒；冰箱门贴着合租分区小纸条（“下层牛奶勿拿”）。 | 陈列架缩小为桌面附带铁艺书架，收纳宿舍储物篮。 | 严禁出现个人独立大厨房与育儿/职场工牌。 |
| **`L2` 工作与独居** | 独居出租屋、加班、急诊/体检与边界重建 | 改废的纸质需求单、压力报警运动手表、半张空白“紧急联系人”体检表（Row 28 锚点）。 | 窗台多出一把折叠晴雨伞与独立挂钩。 | 迷你单人电饭煲、单只陶瓷碗与单人外卖塑料袋；冰箱仅 1 人份冷藏物。 | `cardboard_box_01` 半拆开，拍立得相框记录独自夜归路灯。 | **硬锁零室友、零伴侣、零双份餐具**（`n2_option` 确认独居后锁死）。 |
| **`L3` 多重家庭责任** | 夹心层同时承压工作与家庭照护 | 桌面出现“工作待办”与“家庭备忘”双色便签夹，老旧钢笔与药店收据边角。 | 窗外视野略宽，窗台挂着一串带两把不同钥匙的挂钩。 | 冰箱门贴有菜谱与复诊时间表；晾碗架依据 `N2` 确认结果展示 1 只或 2 只以上碗碟。 | 陈列架摆着家庭相框背面（未确认子女称谓前绝不露儿童物品），台面整洁但微拥挤。 | 未经 `N2` 显式选中伴侣或子女前，对白与物件一律保持中性“家里人”。 |
| **`L4` 育儿与持续照护** | 高频打断的托班育儿或老人康复照护 | 桌角摆着手写“夜醒 5 次”便签纸、静音倒计时器、半凉未吃完的面碗。 | 窗帘微拉半掩防吵醒休息者，窗台放着柔光小夜灯。 | **按 `N2` 严格分轨**：`L4_1`（幼儿照护）晾碗架摆倒扣奶瓶与保温壶；`L4_2`（老人照护）换成带刻度的分格药盒与软毛巾；`L4_NEUTRAL` 仅留双只普通保温杯。 | 抽屉边缘夹着托育/社区护理联系卡，旧纸箱换成软布收纳筐。 | 禁止 `L4_1` 混用婴儿与幼儿园矛盾道具（统一托班/夜醒幼童口径）。 |
| **`L5` 退休与关系变化** | 退休长辈或渴望参与的资深者居室 | 桌面字体贴纸放大（适配 1.35 倍大字皮肤）、素雅茶托（`tea_set_01`）、纸质便签本。 | **大字纸质挂历**替换小台历；盆栽旁多出一把园艺小剪刀与喷水壶（呼应 `G` 线换盆）。 | 双耳砂锅、老式搪瓷茶缸、冰箱贴着“花市时间/社区活动室”大字便签。 | 陈列架摆放旧照片册与茶叶罐；仅当 `n2_option == "L5_3"` 时在门厅/架角解锁子女曾来访带回的干货袋，未选绝不生成。 | **严禁默认长辈有子女**；绝不将长辈物件画成破败衰老风。 |
| **`L6` 普通生活** | 零职业、零婚育假设的纯粹日常切片 | 中性亚麻桌垫（`rough_linen`）、一碗热面、素色铅笔与白纸便签。 | 清爽窗框、简单陶土盆栽与素色棉布窗帘。 | 单门小冰箱仅留牛奶、鸡蛋与一枚素磁铁；一只素色马克杯与一只汤碗。 | 原木陈列架仅放素色书堆、拍立得相框与《soul.md》手账本。 | 零职业暗示、零婚育暗示、零强行和解物品。 |

> **叠加修正规则（伦理开关与冲突态）**：当玩家勾选 `do_not_prompt_reconcile` 或在 `F` 线触发 `closed_boundaries` 时，若桌面曾摆有“退回的礼盒/施压方来信”，该物品在场内直接封箱移入 `QUAD_SHELF` 最底层深柜或移除出画面，且 `QUAD_KITCHEN_CORNER` 与 `QUAD_DESK` 绝不生成任何暗示“回家看看/原谅对方”的物件。

---

## 六、数据形状与跨模块接口契约

### 1. `user://soul_state.json` 空间与道具 Schema（对齐 `schema_version: 3`）

为解决总宪章（`v3`）与 `04` 蓝图（`v1`）版本号冲突，统一将 `user://soul_state.json` 锁定为 `schema_version: 3`，统一采用 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json) 权威顶层容器 `active_slot_id + slots{}` 及 `room_props` 双向绑定（瞬时视口与天气光照由 `RoomSpaceController` 运行期按 `calendar_day` 与 `light_phase` 推导，不冗余落盘）：

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 14,
      "calendar_day": 12,
      "current_node_id": "LVL_09",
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
            "source_entry_id": "e_lvl09",
            "day": 4
          }
        ],
        "counterpart_knows": [
          {
            "target": "xiaolin",
            "fact_id": "n3_meal_received",
            "source_entry_id": "e_lvl09",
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
            "node_id": "LVL_09",
            "tag": "D",
            "delivery": "sent",
            "source_entry_id": "e_lvl09"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl09",
            "node_id": "LVL_09",
            "act": 2,
            "day": 12,
            "column": "being_loved",
            "quadrant": "QUAD_SHELF",
            "verb": "VERB_MARQUEE",
            "kept_segments": [
              "麻烦你跑一趟，",
              "按小票转你了。"
            ],
            "struck_segments": [
              "顺手买的",
              "多转点凑个整，",
              "算请喝水。"
            ],
            "bound_prop_id": "prop_thermos_bag",
            "delivery_state": "sent",
            "opt_in_reality": false
          }
        ],
        "withdrawn_drafts": [],
        "observed_kindness": []
      },
      "room_props": {
        "prop_thermos_bag": {
          "state": "washed_returned",
          "bound_entry_id": "e_lvl09"
        },
        "prop_noodle_bowl": {
          "state": "rinsed_warm",
          "bound_entry_id": null
        },
        "prop_sticky_note": {
          "state": "unfolded_echo",
          "bound_entry_id": "e_lvl09"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```

### 2. 上下游跨模块接口契约（GDScript 签名标准）

- **上游输入（来自 `M01/M03` 叙事导演、`M09/M20` 灵魂账本、`M06–M08` 物理玩法与触感仪式）**：
  - `RoomSpaceController.sync_from_ledger(ledger: Dictionary) -> void`：全量幂等同步四象限道具、植物阶段、`L1–L6` 微布局与边界隐蔽态。
  - `RoomSpaceController.focus_quadrant(quad_id: String, instant: bool = false) -> void`：接收 `QUAD_DESK | QUAD_WINDOW | QUAD_KITCHEN_CORNER | QUAD_SHELF | VIEW_OVERVIEW` 切换镜头与遮挡避让。
  - `RoomSpaceController.set_calendar_and_light(calendar_day: int, light_phase: String, duration: float) -> void`：解耦控制自然时间流与室内灯具相位。
  - `RoomSpaceController.rollback_prop_by_entry(entry_id: String) -> void`：被 `SoulJournal.delete_memory(entry_id)` 第 3 步同步调用，瞬间回滚所有 `bound_entry_id == entry_id` 的 3D 物件状态。
- **下游输出（给 `M11–M14` 美术/Shader/镜头、`M15` 音频、`M16–M18` UI/操控/无障碍）**：
  - `signal quadrant_changed(old_quad: String, new_quad: String)`：通知音频系统（`sfx.gd`）切换象限空间混响与环境声比例（如靠近 `QUAD_WINDOW` 增强雨声，靠近 `QUAD_KITCHEN_CORNER` 激活冰箱低频嗡鸣与热汤气泡音）。
  - `signal prop_inspected(prop_id: String, bound_entry_id: String)`：点击陈列架、冰箱贴或抽屉物件时，向 UI 层传递 `entry_id` 以展示“仅客观事实来源”的简短白盒回指卡片（禁AI侧写文字）。
  - `func get_quadrant_anchor_screen_pos(quad_id: String) -> Vector2`：供无障碍大字按钮与触屏象限导览边缘箭头锚定。

---

## 七、P0 赛前路演版 vs V1.0 完整正式版范围切分

遵循“双轨同源、一套引擎底座绝不两套代码打架”原则，明确两阶段工程落地边界：

| 特性域 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（赛后完整商业迭代） |
| :--- | :--- | :--- |
| **空间覆盖** | 以 `QUAD_DESK` 为核心舞台，保留 `QUAD_WINDOW` 背景视差与光相推进；右侧 `SOUVENIR_SLOTS` 保留且不扩建物理墙体。 | 完整搭建 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 四个可切视角房间象限与无缝墙体地板。 |
| **时间演进** | 复用 4 光相（`night -> lamp -> dusk -> morning`）对应 Day 1 / Day 8 / Day 9 压缩弧线；**立即解除 `sprout.scale` 与 `daylight` 绑定**，改由 `level_idx` 驱动。 | 完整运行 Day 1–25 及跨月（`M+1`）五维空间演变（天候、植物 5 态、冰箱贴、餐具、书堆与抽屉）。 |
| **`L1–L6` 微差异** | 接入 **4 张无标签日常便签**（覆盖 `L1/L2`、`L3/L4`、`L2/L6(边界)`、`L5`），动态切换 `level_data` 句库与 5 个既有纪念物槽位（`noodle_bowl`、`cat_figurine`、`strawberry_box`、`mug_warm`、`paper_note`）+ 4 张拍立得贴图。 | 扩展至完整 **`L1–L6` × `A–G/M`** 全量房间微布局、冰箱磁贴系统、`L4_1/L4_2` 奶瓶/药盒分轨与 `L5_3` 子女条件解锁。 |
| **资产迁移** | 优先完成桌面缺失 `.ttf` 字体提交、`lamp.glb` 稳定渲染与 4 张拍立得 2D 贴图进 `paper_note` / 相框槽。 | 全面迁移并 `gltfpack` 优化根目录 `/assets/models/`（8 套 CC0）与 `/assets/hdris/`（4 套 1K HDRI）及 `/assets/textures/`（4 套 PBR）。 |
| **记忆回滚** | `soul_journal.gd` 升级为删除单条记录同步移除 `desk_world.gd` 对应 `Keepsake` 节点并清理 `.tmp/.bak`。 | 完整接入 `user://soul_state.json` (`schema_version: 3`) `room_props` 双向外键回滚与 `QUAD_SHELF` 抽屉信笺销毁。 |

---

## 八、可验证验收标准（严格区分实测现状与待实现目标）

### 1. 已实测仓库现状（2026-12-26 基线核验）
- `unruly_words/scripts/desk_world.gd:9-23` 实测仅含 4 个书桌镜头预设与 6 个静态 `SOUVENIR_SLOTS`；`195-202` 存在 `love_bar_fill` 进度条。
- `unruly_words/scripts/still_life.gd:20-39, 140-145` 实测仅有单面窗框与 5 件程序 props，且第 145 行将 `sprout.scale` 直接耦合于 `daylight`。
- `unruly_words/scripts/model_slots.gd:6-28` 已具备 `.glb` 自动包围盒缩放至 `Y=0` 的热替换机制；根目录 `/home/dianrobot/pkson/assets/models/`（8 套模型）与 `/home/dianrobot/pkson/assets/hdris/`（4 套 HDRI）真实存在但尚未接入 `unruly_words/`。

### 2. 待实现自动化与人工验收标准
1. **红线零违背校验**：`still_life.gd` / `RoomSpaceController` 源码静态检查确认 `sprout.scale` 与 `weather_mode` 不再读取评分或好感变量；`love_bar_fill` 退出积分进度条语义。
2. **四象限镜头与物理区零回归（V1.0）**：在 `tests/rehearse.gd` 中依次触发 `focus_quadrant` 遍历 4 象限与 `VIEW_OVERVIEW`，断言相机过渡无突变、无穿墙遮挡，且切回 `QUAD_DESK` 后 6 关 `VERB_*` 物理投影误差 `< 0.5mm`。
3. **5 步硬删空间回滚测试（P0 + V1.0）**：自动化脚本写入 3 条带 `bound_prop_id` 的测试记忆后执行 `delete_memory(entry_id)`，断言 `room_props` 中对应道具在 1 帧内还原为基线态（如 `insulated_bag` 隐藏、`fridge_magnets` 撤销），且重启场景重新加载 `soul_state.json` 后不会复活（零幽灵物件）。
4. **`L1–L6` 与安全开关不变量断言（V1.0）**：自动化巡检所有 `L2`（独居）与 `L5`（未选 `L5_3`）组合以及开启 `do_not_prompt_reconcile` 的组合，断言场景树中 `double_tableware`（双份餐具）、`child_prop`（儿童物品）、`reconcile_prompt_prop`（和解提示道具）实例化计数严格等于 `0`。
5. **资源泄漏门禁**：运行 `godot --headless --path unruly_words --quit-after 5 -- --smoke-test`，确保加载房间与切换四象限后退出输出 `0 WARNING`（无 ObjectDB 泄漏）与 `0 ERROR`（无资源残余）。
