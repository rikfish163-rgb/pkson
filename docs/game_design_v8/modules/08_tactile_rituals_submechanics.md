<!-- module_id: M08 | pillar: 玩法与系统 | priority: P0 核心骨架 | status: ISSUES | tags: 触感仪式, 微交互, 物件接力, 空间叙事, 零惩罚交互 -->

# M08 空间触感仪式与象征性微交互系统设计规格书（v8.0）

> **模块编号**：`M08` · Tactile Interaction & Ritual Designer  
> **所属支柱**：`玩法与系统` ｜ **优先级**：`P0 核心骨架` ｜ **适用轨道**：`P0 赛前路演版` / `V1.0 完整正式版` / `全平台通用`  
> **上游对齐基准**：`00_CHARTER_AND_CONTEXT.md`（总宪章）、`04_feishu_aligned_master_blueprint.md`（飞书 70 条实证终审蓝图）

---

## 一、模块目标与 v7.4 → v8.0 核心跃升

当前 `unruly_words/` 原型中，触感交互仅表现为 `letter.gd` 内 70 秒固定 3 步线性手势（划断、下拉折条、0.8s 圆圈长按）与 `main.gd` 第 6 关末尾一次性砸下红回车键（`_slam_enter_finale`），桌面静物（`still_life.gd` 中的茶杯、台灯、窗户、植物）与 `printer_root` 均不可交互，且 `letter.gd` 存在「移出圆圈清零」「未划满打回重做」的硬性考核逻辑。

M08 的核心使命是将飞书终审共识与桌面生活仪式**编织进 3D 房间四象限的物理时空流**，与 `VERB_*` 文字动词及三态轻推台形成咬合闭环——**让“停下来照顾自己、接住他人或放下一件事”先于语言通过手指物理阻力与光声温差成立**，彻底拒绝割裂的独立小游戏拼盘。

| 对比维度 | v7.4 现状原型（实测基准） | v8.0 商业级完整规格（M08 目标） |
| :--- | :--- | :--- |
| **空间分布** | 仅限桌心单一平面（`letter.gd` 平面纸张 + `main.gd` 右侧固定回车键） | 横跨房间四象限：`QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF`，随镜头与日程自然聚焦 |
| **考核哲学** | `letter.gd:L94,L118-131` 存在移出圆圈 `cancel()` 清零、长度/折叠不足报错重来；`desk_world.gd:L195` 保留 `love_bar_fill` 进度条 | **彻底废除考核与失败惩罚**：无节奏环、无收集率进度条、提前松手按当前程度温柔接住、静置 6 秒或纯静音（Tier A）均等效推进 |
| **跨周因果** | `main.gd:L359` 仅在切灯时硬生成 `noodle_bowl`；`soul_journal.gd` 仅写死三行文本，无双向外键 | 每个仪式直连 `user://soul_state.json` 的 `entries` 与 `room_props`，决定下周桌面残留物态，支持 5 步物理零残留硬删回滚 |
| **视听触协同** | 依赖 `Sfx.play()` 单发音效；无音频时反馈明显失血 | **全仪式双通道冗余**：物理位移/Shader/粒子/屏幕微震与空间音效逐帧咬合，关闭音频或 `Dummy` 驱动下 100% 等效传达 |
| **情感主权** | 第 6 关强制印出「我爱你」回执 | 仪式⑥明确支持「收下」或「对我还不算爱」；仪式④反扣手机永不判负；仪式⑧允许「复制外带」或「暂存抽屉不发送」 |

---

## 二、房间四象限空间锚点与 8 大仪式总览

M08 的 8 个空间触感仪式不作为全屏弹窗打断主叙事，而是依托 `DeskWorld` 镜头预设与局部焦距偏移（`CAMERA_PRESETS` 扩展），在「序幕 → 幕 1 自爱 → 幕 2 被爱 → 幕 3 去爱 → 终幕」中以**物理物件接力**的形式触发。

| 编号 | 仪式名称 | 空间象限 | 主要承载日程（v8.0 日历） | 关联核心动词 / 叙事职能 | P0 / V1.0 归属 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **①** | 台灯开关与呼吸调光（陪灯亮一会儿） | `QUAD_DESK` | 序幕 Day 1（可选幕间常驻） | 取代旧节奏环；接住行动瘫痪者（Tier A 静音在场） | **P0 必做 + V1.0** |
| **②** | 雨窗擦雾显影与水滴互动 | `QUAD_WINDOW` | 幕 1 Day 4（及幕间雨夜探索） | 擦开 35% 即显影自留便签（对应蓝图全票入选「擦散镜面雾气」） | **P0 必做 + V1.0** |
| **③** | 热面/热汤拆筷与温杯 3 秒长按静音喘息 | `QUAD_KITCHEN_CORNER` / `QUAD_DESK` | 幕 1 Day 2–6（`L1–L6` 痛感锚点响应） | 把「先吃饭」从字面划删变成物理动作；零打字喘息轻推 | V1.0（P0 仅保留静态碗+温杯轻触预览） |
| **④** | 手机反扣熄屏（笃一声）与草稿折痕 | `QUAD_DESK` | 序幕 Day 1 / 幕 1 Day 5 / 幕 2 Day 12 | **绝对安全暂停阀**：反扣仅熄屏静音、不判退缩或扣分；草稿折痕记录未发出的话 | V1.0（P0 序幕保留开场反扣动作演出） |
| **⑤** | 冰箱折纸便签展开与笔迹重现回声 | `QUAD_KITCHEN_CORNER` | 幕 2 Day 10–11 | 跨周物件接力核心：展开上周自留字条，实时重播幕 1 玩家的真实笔迹坐标与色温 | **P0 必做 + V1.0** |
| **⑥** | 拍立得打印/显影与桌面微光拾取 | `QUAD_DESK` / `QUAD_WINDOW` | 幕 2 Day 11–15 | 激活现有 `printer_root`；显影具体微善意，双按钮平权「收下」/「对我还不算爱」 | **P0 必做 + V1.0** |
| **⑦** | 实体机械回车键砸下与手账翻页 | `QUAD_DESK` / `QUAD_SHELF` | 幕 1–3 关末提交 + 终幕 Day 25 | 升级现有 `enter_key_root` 为蓄力/落槌两段机械行程；实体 3D 手账翻页替代纯 2D 浮层 | **P0 必做 + V1.0** |
| **⑧** | 折笺与琥珀蜡印封缄 | `QUAD_DESK` / `QUAD_SHELF` | 终幕 Day 18 / Day 25 | 升级现有木柄红印章 `stamp_root` 为折叠+琥珀蜡液压印；对接「外带 / 存抽屉」双轨 | **P0（简版）+ V1.0（完整）** |

---

## 三、八大空间触感仪式子系统详细规格

### ① 台灯开关与呼吸调光（陪灯亮一会儿）

- **空间节点与资产**：复用 `still_life.gd:_lamp()` 实体节点（含拉绳/黄铜底座开关 `Area3D`）与 `desk_world.gd:lamp_spot`、`CPUParticles3D` 浮尘。
- **精确触发条件**：
  - **常规触发**：序幕 Day 1 角色将手机反扣后，镜头微推向 `QUAD_DESK` 左侧台灯；任何支持「灯下喘息」的幕间自由探索态亦可随时点击台灯切换暖/暗两档或长按调光。
  - **零惩罚兜底**：玩家可单点开关直接点亮，也可长按灯罩/底座；**提前松手（哪怕仅 0.2s）不回退清零**，而是将当前色温稳态保持；若玩家连续 **6.0s** 未做任何操作，灯丝自发微亮 25%，角色低声说「……你还在啊」，自然推进至下一节拍。
- **交互力学与物理反馈时长**：
  - **单点开关（0.22s）**：开关钮下沉 `4mm` → 触底瞬间播放 `sfx_lamp_click.ogg` → `lamp_spot.light_energy` 在 `0.18s` 内由 `0.0` 爬升至 `1.12`（`TRANS_SINE`）。
  - **呼吸长按（0.0s–3.2s 无考核区间）**：按住期间 `rain_night_loop.ogg` 音量平滑衰减 `-6dB`（低通滤波 cutoff 降至 `900Hz` 模拟屋内专注感），灯丝 `emission_energy` 随 `0.35Hz` 缓慢呼吸起伏；松手时在 `0.45s` 内锁定最终亮度，并触发 `light_changed("lamp")`。
- **静音等价表现**：
  - 开关触底同步触发 `desk_world.shake(0.004)` 的 1 帧桌沿微震；灯罩下缘浮尘粒子亮度与上升速度随按住进度线性提升 `1.8x`，窗户雨滴背景对比度压暗 `15%`，以视觉聚焦完全替代雨声压低。
- **跨周因果绑定**：
  - 写入 `soul_state.json.entries`（`scope: "player_action"`, `source: "ritual_lamp_breathe"`, `raw_text: ""``）；`room_props.desk_lamp` 标记 `"state": "warm_lit_echo"`。
  - 若执行 `delete_memory(entry_id)`，台灯恢复冷暗基线态（`lamp_spot` 回归初始冷调 `night`），取消该条在场记录。

---

### ② 雨窗擦雾显影与水滴互动

- **空间节点与资产**：扩展 `still_life.gd:_window()` 与 `unruly_words/shaders/rain_window.gdshader`。在窗玻璃平面挂载 `StaticBody3D` + UV 映射渲染目标（`SubViewport` 动态写入擦拭笔刷 `fog_mask: sampler2D`），窗角内侧预置半透明便签贴片。
- **精确触发条件**：
  - **幕 1 Day 4（核心）**：角色卡在「事情没达标，我不配休息」自我讨伐时，镜头平滑侧移至 `QUAD_WINDOW` 与窗边书角交界，窗玻璃起雾（`fog_amount = 0.72`）。
  - **幕间探索**：雨夜场景下可随时轻点窗面水滴使其合流滑落，作为纯环境舒缓交互（不计入任何任务指标）。
  - **零惩罚兜底**：累计擦拭面积达到窗口显影区的 **`35%`（非全屏）** 即自动激活显影完成；若玩家反复擦拭不足或静置 **8.0s**，窗边暖气流自发吹散一角雾气露出便签边缘，点击即可继续。
- **交互力学与物理反馈时长**：
  - **擦雾笔刷（连续拖拽）**：指针命中窗面 UV 后，每移动 `> 4px` 向 `fog_mask` 绘制直径 `110px` 软边圆形橡皮擦；擦拭速度 `v` 驱动 `Sfx.play("scratch", -11.0, 0.06, 0.78)` 配合低频摩擦颗粒感。擦除率达 `35%` 时，在 `0.85s` 内平滑显现背后手写便签（「明天再改」/ 对应 `L1–L6` 定制短句），不展示任何“完美镜像”或 3D 人脸。
  - **水滴轻弹（单点/轻拨）**：点击窗面大水滴粒子触发 `0.35s` 重力滑落轨迹与融合变大效果，播放高频清脆水滴音（基于 `click.wav` 升调 `+0.35`）。
- **静音等价表现**：
  - 擦除轨迹边缘在 Shader 中叠加 `1.5px` 冷白水汽反光边（凝水高光）与指尖下方水珠下坠拖尾；显影阈值达成瞬间，窗外路灯微光通过擦净区投射出一块清晰暖斑落到 `QUAD_DESK` 边缘。
- **跨周因果绑定**：
  - 擦出的便签原文记为 `story_fact` 条目，同时在 `room_props.window_fog_note` 绑定 `bound_entry_id`。
  - **下周余波**：幕 2 Day 11 时，该便签从窗角移至书桌台灯座旁，边缘带着被湿气浸微卷的折痕（`state: "curled_corner"`）；若被硬删，便签与窗面水汽残痕同步消隐。

---

### ③ 热面/热汤拆筷与温杯 3 秒长按静音喘息

- **空间节点与资产**：复用 `model_slots.gd` 的 `noodle_bowl`（拓展两根可分离竹筷子节点 `ChopstickL`/`ChopstickR`）与 `mug_warm`（增加热气 `CPUParticles3D` 与杯身微热自发光边）。安置于 `QUAD_KITCHEN_CORNER` 延伸餐盘托架或幕 1/2 切换时的桌左暖食区。
- **精确触发条件**：
  - **拆筷**：幕 1 玩家划删「先改完工作再吃饭」类自我苛责句后，或幕间进入 `QUAD_KITCHEN_CORNER` 热食节拍时触发。
  - **温杯喘息**：在三态轻推台弹出期间（任意 `L1–L6` 语境），玩家不打开输入框，直接长按桌左 `mug_warm` 持续暖杯（**`3.0s` 满程，但 `0.6s` 起即随时有效**）。
- **交互力学与物理反馈时长**：
  - **拆筷（两段阻力手势，总时长 ~0.65s）**：按住一次性竹筷向左右拉开（水平拖拽距离 `>= 42px`）或顺着木纹竖滑；前 `60%` 位移施加 `0.45` 阻尼弹力回扯，突破临界点后瞬间分离（`0.12s` 弹开 + 触发 `Sfx.play("crack", -4.0)` 木纤维清脆断裂声 + `desk_world.shake(0.008)`），随后面碗热气粒子生成速率提升 `2.0x`。
  - **温杯 3 秒静音喘息（0.6s–3.0s）**：按住杯壁后，茶面产生一圈柔和同心涟漪，`mug_warm` 微暖光晕半径在 `3.0s` 内平滑扩大至覆盖手账边角；若玩家在 `0.6s–2.9s` 松手，**立即按「轻触陪伴（Tier A）」提交，绝不重置要求重按 3 秒**；按满 `3.0s` 则触发一次深呼气节奏（灯光微暖 `0.3s` 呼吸 + 角色松肩呼气提示）。
- **静音等价表现**：
  - 拆筷断裂瞬间产生 3 粒微小木屑/水汽飞溅，屏幕边缘出现 `0.15s` 极浅暖黄微晕；温杯长按时用**杯口卷曲上升的蒸汽曲线密度**与**桌面茶杯倒影光圈扩散环**直观反馈进度，零文字倒计时条，不引发时间焦虑。
- **跨周因果绑定**：
  - 拆筷并吃完后，下周（幕 2）桌角不再是冷掉的外卖盒，而变为 `room_props.desk_mug` 的「洗净带水痕的空杯/空碗」（`state: "warm_rinsed"`），并在 `soul_state.json` 生成 `story_fact`（「那天夜里，面还是热来吃了」）。
  - 温杯长按生成 `player_action`（`, `raw_text: "[静音暖杯陪伴]"`），供幕 2 角色自然回指「那天你没说什么，只是陪我把凉掉的水换热了」。硬删后杯具恢复未拆封/冷置初始态。

---

### ④ 手机反扣熄屏（笃一声，仅暂停不判负）与草稿折痕

- **空间节点与资产**：新建程序化/GLB 手机节点 `phone_prop`（置于 `QUAD_DESK` 右前侧，含屏幕 `SubViewport` 与背部哑光保护壳）及未发送草稿纸角。
- **精确触发条件**：
  - **开场自动/引导触发**：序幕 Day 1 玩家观察到亮屏消息通知后，可点击或向下轻拨手机完成反扣；
  - **随时暂停阀（全流程可用）**：当幕 1/2 面对高压消息弹窗（如工作群 `@所有人`、`L1–L6` 催促信息）或玩家处于三态轻推台不想立刻作答时，**随时点击手机上沿向下翻转反扣**。
  - **核心伦理承诺**：**反扣手机永远仅代表「今晚先暂停回复 / 我需要喘口气」，绝不判定为逃避、冷漠或扣分，也绝不锁死后续剧情**。
- **交互力学与物理反馈时长**：
  - **反扣动作（0.38s）**：前 `0.14s` 绕底边轴抬起 `28°` → 后 `0.24s` `TRANS_CUBIC` 加速扣落桌面 `y=0`；触桌瞬间播放低沉木桌闷响（`Sfx.play("thud", -6.0, 0.03, 0.82)` 即「笃」一声），屏幕光源熄灭（`emission = 0`），手机震动提示灯彻底停熄。
  - **草稿折痕（0.45s）**：若玩家此前已编辑但不想发出的草稿句，支持在草稿角向内对折压出一条永久物理折痕（`paper_rustle`），表示「这句话先替我自己留着」。
- **静音等价表现**：
  - 手机扣落触桌瞬间触发 `desk_world.shake(0.011)`，原本投射在红光标与纸面边缘的刺眼冷蓝屏幕反光（`SpotLight`/高光贴片）在 `0.20s` 内彻底熄灭，桌面重回温润暖黄台灯主调——用光影卸压直接传达「世界安静下来了」。
- **跨周因果绑定**：
  - 记录 `player_action`（`source: "ritual_phone_facedown"``）与 `room_props.desk_phone.state = "facedown_resting"`。
  - **下周延续**：只要玩家未主动翻回，幕 2 期间该手机在大多数时间保持安静反扣态，且后续剧本自动跳过催回复压迫台词（若为 `L5/L6` 高压群消息痛感槽，会切换至低压力独处反思切片）。硬删该条后，手机重置为待机微亮基线态。

---

### ⑤ 冰箱折纸便签展开与笔迹重现回声

- **空间节点与资产**：将 `letter.gd` 中硬编码的 `Side.NOTE` + `hinge` 铰链折纸抽离为通用 3D 组件 `FoldedNoteProp`，安置于 `QUAD_KITCHEN_CORNER` 的冰箱门立面（带磁性贴片）与幕 2 书桌回望位。
- **精确触发条件**：
  - **幕 2 Day 10–11（核心）**：玩家完成幕 1 后跨周进入幕 2，镜头切过 `QUAD_KITCHEN_CORNER` 冰箱门贴着的对折牛皮便签（封面写「给又忘了吃饭的你」或对应 `L1–L6` 痛感语境贴士）。
  - **零惩罚兜底**：按住折页向下/向外拉动，当折叠展开角进度 `fold >= 0.29` 松手，自动弹开至 `1.0`；若拉动幅度 `< 0.29` 即松手，不报错打回，而是弹出温柔轻推提示「再往下拉一点点」；静置 6s 后亦可单击角标直接展开。
- **交互力学与物理反馈时长**：
  - **铰链展开（实时跟手 + 0.48s 弹平）**：拖拽驱动 `hinge.rotation.x` 随指针在 `0..PI*0.94` 间平滑翻折，松手超阈值后 `0.48s` `TRANS_SINE` 展开并撕/取下移至阅读焦点（`paper_rustle` -4dB）。
  - **笔迹重现回声（1.06s–1.40s）**：展开后停顿 `0.6s`，红光标无声落回纸面，按 `soul_state.json` 中记录的幕 1 `stroke_norm`（归一化二维笔迹点序列，若幕 1 仅点击未手绘则生成柔和底线笔触）以真实速度比例逐点重绘红色划痕（`Sfx.play("scratch", -4.0, 0.0, 0.93)`），随后显影落款「—— 上周的自己 / 上周留下的字」。
- **静音等价表现**：
  - 笔迹重绘时红光标本体 `cursor_red` 同步悬浮于纸面上方 `3mm` 实时跟随描线（复用 `letter.gd:_echo` 机制并解耦坐标），光标点光源 `cursor_light` 随笔锋移动在牛皮纸纹理上投下温暖红晕。
- **跨周因果绑定**：
  - 严格读取 `soul_state.json` 中幕 1 存活 `entries` 的 `stroke_norm` 与 `raw_text`；**若玩家已在手账中执行 `delete_memory` 物理硬删了幕 1 对应条目，则幕 2 冰箱门仅保留空白原味便签或切换为不带回指的纯环境贴士，绝不出现幽灵笔迹回声**。

---

### ⑥ 拍立得打印/显影与桌面微光拾取

- **空间节点与资产**：激活 `desk_world.gd:L247` 现已预埋但隐藏的 `printer_root`（热敏/拍立得相纸打印机构），配合从出纸口滑出的拍立得白边相片实体 `PolaroidCard3D`，以及桌面上散发微弱暖光的 2–3 枚可核对事实微光粒子节点（`GlimmerToken`）。
- **精确触发条件**：
  - **幕 2 Day 11–15（核心）**：当外部具体微善意抵达（常规轨：朋友顺路带饭不催回 / 楼梯口静坐；高创伤或孤立轨：有边界的陌生人微照料或自身被记住的事实），`printer_root` 状态灯由暗转翠绿，`Sfx.play("printer", -5.0)` 吐出尚在显影的空白相纸，同时书桌/窗台浮现对应微光。
  - **拒绝“调频解码”红线**：每枚微光与相片**硬绑定一条可核对事实与上次原话（`evidence_ref`）**，绝不允许替伤害性言行强行解码洗白。
- **交互力学与物理反馈时长**：
  - **打印吐纸（1.45s）**：机身轻微震动 + 纸张分 3 段步进滑出出纸口，落在 `QUAD_DESK` 右上角。
  - **吹风/轻摩挲显影（0.8s–1.8s，不强制）**：玩家轻摇/划过未显影相片，或直接静候 `2.2s` 自然显影，相片显像度 `develop` 从 `0.0 → 1.0`（黑白轮廓 → 暖色水粉定格剪影 + 一句真实原话引文）。
  - **微光拾取双轨裁决（无收集率进度条）**：点击/拖起微光或相片后，浮现平权双选项：
    1. **「收进手账」**（`attitude: "accepted"`）：微光汇入手账边缘，纸角轻震并记入栏②。
    2. **「先放着 / 这对我还不算爱」**（`attitude: "not_love_to_me"` 或 `"unsure"`）：微光不强行点亮，安安静静退回相纸背面或桌沿阴影处，手账忠实记下「我听见了，但我还不能把它算作爱」，剧情零惩罚平滑向下推进。
- **静音等价表现**：
  - 打印机吐纸期间绿色状态 LED 以 `4Hz` 脉冲闪烁并伴随机身微幅俯仰抖动；显影阶段相纸表面覆盖一层逐渐褪去的淡青定影雾膜 Shader；选择「对我还不算爱」时无负向红叉或碎裂特效，仅以微光柔和熄灭成普通铅笔素描线收束。
- **跨周因果绑定**：
  - 写入 `soul_state.json.entries`（`column: "being_loved"`, `attitude: "accepted" | "unsure" | "not_love_to_me"`, `evidence_ref`）；相片实体落入 `QUAD_SHELF` 或 `SOUVENIR_SLOTS` 展示。
  - 硬删后 `printer_root` 对应缓存相纸从桌面物理移除，且 `suppressed_beats` 记录节拍 ID 防止二次弹出。

---

### ⑦ 实体机械回车键砸下与手账翻页

- **空间节点与资产**：升级 `desk_world.gd:L240` `enter_key_root`（Red Mechanical Keycap）与 `QUAD_SHELF` 抽屉取出的 3D 实体线装手账本 `JournalBook3D`（替换当前 `main.gd:L397` 纯 2D `Panel` 遮罩作为正式版主阅读器）。
- **精确触发条件**：
  - **实体回车键**：每关/每幕文字重构或轻推就绪（进入 `ENTER_READY` 态），回车键帽开始轻微呼吸浮起提示；也可由实体键盘 `Enter`/`Space` 触发等价砸键。
  - **手账翻页**：任何安全节点点击 `QUAD_SHELF` 手账本或右上角书签图标展开；终幕 Day 25 自动翻开至三并列总览页《二十五天，留下来的三样东西》。
- **交互力学与物理反馈时长**：
  - **机械回车键砸下（0.30s，分级反馈，告别全屏廉价彩带泛滥）**：
    - 指针悬停或按住键帽：键帽预压下沉 `6mm` 蓄力（`click.wav` 轻微机械轴预触发）。
    - 松手/砸下：`0.06s` 快速触底（行程 `28mm`）→ 触发 `key_slam.wav` + `desk_world.shake(0.018)` → `0.24s` `TRANS_ELASTIC` 物理回弹。**V1.0 中仅在终幕核心落笔或重大突破时触发克制纸屑/光尘（替代当前每大关满屏 `140` 枚彩带 `slam_confetti` 造成的廉价综艺感）**；常规幕间提交采用「稳重沉底 + 纸面压印微光」。
  - **手账翻页（0.42s）**：按住书页右下角向左掀动或单击页边，纸张 Mesh 沿书脊做弯曲插值翻折（`page_flip.wav`），翻到位瞬间书脊阴影微移。
- **静音等价表现**：
  - 回车键触底瞬间，键帽底座嵌合缝隙向外迸发一圈 `0.18s` 暖珊瑚光环并伴随整个桌面的弹性微震；手账翻页时页脚折角阴影实时动态偏移，确保无声音环境下依然具有强烈的“机械段落感”与“纸张厚度感”。
- **跨周因果绑定**：
  - 回车砸下是**将当前内存草稿写入 `user://soul_state.json` 并递增 `state_epoch` 的唯一事务提交点**；手账翻页直接渲染 `soul_state.json` 编译后的实时三栏内容，且支持在手账内直接触发 5 步物理硬删。

---

### ⑧ 折笺与琥珀蜡印封缄

- **空间节点与资产**：将 `desk_world.gd:L256` 现有木柄红橡皮印章 `stamp_root` 升级/扩展为**黄铜火漆印头 + 琥珀蜡池底座 + 可折叠信笺 `SealLetter3D`**（保留老版印章模型作为 `stamp` 兜底或切换态）。
- **精确触发条件**：
  - **终幕 Day 18 / Day 25（核心）**：玩家在幕 3 完成低羞耻短句（写给某位安全亲友、现实里惦记的人、或明天的自己，绝对跳过已被 `do_not_prompt_reconcile` 屏蔽的伤害性对象）并进入最终封缄节拍。
  - **双轨平等输出**：封缄完成后平权提供「微调复制带回现实（附退路后缀“不用急着回”）」与「暂存抽屉不发送」。
- **交互力学与物理反馈时长**：
  - **单步折笺（0.55s）**：按住信笺下缘向上推至中线对折，折痕自动压实（`paper_rustle`）。
  - **琥珀蜡印压印（0.80s 按住 → 0.50s 抬起固化）**：点击或按住 `stamp_root` 移动至信封交叠处；落下瞬间融化半透明琥珀蜡粒向四周摊开成不规则圆形蜡封（半径 `2.2cm`，`0.35s` 流体扩形 + `0.45s` 哑光冷却）；松手抬印（`0.28s`）后，蜡封表面显现一枚极简无字凹陷叶脉/水波纹印痕（`thud.wav` 柔化低频 + `unlock.wav` 极轻余韵）。
  - **零惩罚兜底**：若玩家压印不足 `0.8s` 提前松手，印章仅轻落留下一枚浅暖蜡印并温柔完成封缄，绝不要求重盖。
- **静音等价表现**：
  - 压印期间琥珀蜡液边缘随按压时长由亮橙半透渐变为温润磨砂琥珀色，抬起印章瞬间信封四周向内收紧 `2mm` 产生“已封好、安稳”的物理形变；若选择「暂存抽屉」，镜头跟随信笺滑入 `QUAD_SHELF` 下方木抽屉并合上（`0.6s`）。
- **跨周因果绑定**：
  - 写入 `soul_state.json.entries`（`column: "to_love"`, `scope: "player_action"`, `opt_in_reality` 默认 `false`，仅在玩家主动点击「改成一句适合自己生活的话」或复制外带后按选择更新）。
  - 若玩家选择「暂存抽屉不发送」，`room_props.drawer_sealed_letter` 状态为 `"stored_quietly"`，在后日谈自由漫游（Epilogue）中可随时拉开抽屉再次重读或取出复制。

---

## 四、统一数据形状与状态机契约

### 1. 仪式配置与运行时状态表

所有 8 个仪式通过统一的数据驱动结构注册到 `RitualDirector`，禁止在 `main.gd` 中继续堆叠 `if level_idx == ...` 硬编码分支。

```json
{
  "ritual_id": "R02_WINDOW_DEFOG",
  "quadrant": "QUAD_WINDOW",
  "act_binding": ["act1_day4", "epilogue_free"],
  "input_gesture": "DRAG_SCRATCH_MASK",
  "grace_timeout_sec": 8.0,
  "min_commit_threshold": 0.35,
  "allow_early_release_commit": true,
  "silence_tier_a_equivalent": true,
  "haptic_shake_power": 0.006,
  "sfx_cue": "scratch",
  "mute_visual_cue": "warm_light_shaft_leak",
  "bound_prop_id": "window_fog_note",
  "journal_column": "self_care",
  "default_scope": "story_fact"
}
```

### 2. `user://soul_state.json` 仪式扩展契约（严格遵守三域物理隔离）

> [!IMPORTANT]
> 校准说明：总宪章规定 `schema_version: 3`，而蓝图 `04` 草案示例曾误写为 `1`。M08 统一以总宪章 **`schema_version: 3`** 为权威基准，确保多周目槽位与仪式绑定字段兼容。

> 权威 Schema 统一遵循 [02_CANONICAL_CONTRACTS_v8.json](../02_CANONICAL_CONTRACTS_v8.json)（顶层 `active_slot_id` + `slots{}`；严禁持久化 `nudge_tier`、犹豫时长或坐标）。以下仅作单槽内 `room_props` 映射示意：

```json
{
  "schema_version": 3,
  "active_slot_id": "slot_1",
  "slots": {
    "slot_1": {
      "run_mode": "v1_full",
      "state_epoch": 14,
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
            "source_entry_id": "e_lvl08",
            "day": 4
          }
        ],
        "counterpart_knows": [
          {
            "target": "xiaolin",
            "fact_id": "n3_meal_received",
            "source_entry_id": "e_lvl08",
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
            "source_entry_id": "e_lvl08"
          }
        ],
        "entries": [
          {
            "entry_id": "e_lvl08",
            "node_id": "LVL_08",
            "act": 2,
            "day": 11,
            "column": "being_loved",
            "quadrant": "QUAD_DESK",
            "verb": "VERB_MARQUEE",
            "kept_segments": [
              "行，",
              "早点睡。",
              "上次那份我转你。"
            ],
            "struck_segments": [
              "不用麻烦了，",
              "咱们改天再约。"
            ],
            "bound_prop_id": "prop_sticky_note",
            "delivery_state": "sent",
            "opt_in_reality": false
          }
        ],
        "withdrawn_drafts": [],
        "observed_kindness": []
      },
      "room_props": {
        "prop_sticky_note": {
          "state": "folded_in_coaster",
          "bound_entry_id": "e_lvl08"
        }
      },
      "receipt_artifacts": []
    }
  }
}
```
*硬红线：`entries` 中严禁写入任何情绪分数、犹豫时长、撤回次数或 `model_inference` 心理标签字段。*

### 3. 仪式通用生命周期状态机

```mermaid
stateDiagram-v2
    [*] --> IDLE : 房间待机
    IDLE --> PRIMED : 导演到达目标节拍 / 指针悬停唤醒
    PRIMED --> ENGAGED : 玩家按下或开始拖拽（开启物理阻尼）
    PRIMED --> GRACE_SETTLE : 静置满 grace_timeout_sec（自动温柔推进）
    ENGAGED --> GRACE_SETTLE : 提前松手但允许温柔接住（R01/R03/R08）
    ENGAGED --> PRIMED : 未达最低识别位移且无惩罚提示（R02/R05）
    ENGAGED --> COMMITTED : 达到阈值或完成完整动作
    GRACE_SETTLE --> COMMITTED : 标记 Tier A 在场并固化
    COMMITTED --> ROLLED_BACK : 玩家在手账触发 delete_memory(entry_id)
    ROLLED_BACK --> IDLE : 3D 物件回滚中立基线态 + state_epoch 递增
```

---

## 五、上下游模块精确接口契约

| 对接方向 | 交互模块 / 脚本 | 精确接口信号、方法或数据结构 | 契约约定与红线 |
| :--- | :--- | :--- | :--- |
| **上游（叙事导演）** | 幕次状态机与 `L1–L6 × A–G/M` 路由器 | `prime_ritual(ritual_id: String, ctx: Dictionary)` | `ctx` 仅传当前 `pain_slot`（`L1–L6`）、`conflict_tag`（`A–G/M`）、`safety_boundaries`（含 `do_not_prompt_reconcile`）与存活 `evidence_ref`，禁止传黑盒人格分 |
| **上游（文字动词）** | `VERB_STRIKE` / `VERB_REORDER` / `VERB_WEDGE` / `VERB_MARQUEE` / `VERB_CORRAL` / `VERB_IMPRINT` | `verb_committed(verb_id, payload)` → 触发对应仪式 `PRIMED` | 例如：`VERB_STRIKE` 划完「先改完再吃」自动输出归一化 `stroke_norm` 给仪式⑤；`VERB_IMPRINT` 完成后唤醒仪式⑦实体回车或仪式⑧蜡封 |
| **下游（空间与渲染）** | `DeskWorld` (`desk_world.gd`)、`StillLife` (`still_life.gd`)、`rain_window.gdshader` | `set_quadrant_focus(quad_id)`、`set_prop_state(prop_id, state)`、`pane.set_shader_parameter("fog_mask", tex)` | 仪式只通过 `QuadCamera` 与 `RoomPropController` 驱动空间变焦与 Shader，不直接硬改主循环 `Phase` 枚举 |
| **下游（记忆主权）** | `SoulStateStore`（升级自 `soul_journal.gd`） | `commit_ritual_entry(entry_dict)`、`delete_memory(entry_id)` | 任意仪式落笔必须与 `room_props[prop_id].bound_entry_id` 双向绑定；调用 `delete_memory` 必须 5 步同步回滚 3D 节点 |
| **下游（音频与无障碍）** | `Sfx` (`sfx.gd`) + `Haptics/VisualBus` | `Sfx.play_ritual(cue_id, progress)` + `desk_world.shake()` | 当 `Sfx.has_output == false` 或用户静音时，自动激活强化视觉等价脉冲（灯光呼吸、粒子倍率、镜头微震），确保零信息损失 |

---

## 六、P0 赛前路演版 vs V1.0 完整正式版范围切分

为保障 **2026-12-27 12:00** P0 赛前路演稳定封版、同时保证 V1.0 完整商业级体验不返工，8 个仪式按同一底座平滑演进切分如下：

| 仪式子系统 | P0 赛前路演版（3 分钟精剪切片） | V1.0 完整正式版（45–75 分钟 5 幕 + 后日谈） |
| :--- | :--- | :--- |
| **① 台灯调光** | 升级 `letter.gd`：砍掉节奏环与 `cancel()` 考核，实装单指陪灯长按 + 6s 静置推进 | 扩展全游戏昼夜四相可调光开关、幕间自由呼吸陪坐态与静音氛围低通滤波 |
| **② 雨窗擦雾** | 实装简化版窗角/镜面擦拭 35% 显影便签（适配 `rain_window.gdshader` mask） | 增加多水滴合成滑落物理、跨周水汽卷边便签转移与不同天气贴图映射 |
| **③ 拆筷温杯** | 保留 `noodle_bowl` 与 `mug_warm` 跨幕出现与轻触微光反馈（暂不做拆筷拖拽） | 完整实装两段阻力竹筷分离力学 + 3 秒温杯茶面涟漪蒸汽与 Tier A 静音轻推入口 |
| **④ 反扣手机** | 开场动画自动反扣手机入戏（`thud` 笃一声） | 全程任意节点可主动反扣暂停、熄灭屏幕冷光、支持草稿角折叠留痕 |
| **⑤ 冰箱折纸** | 沿用并解耦 `letter.gd` 折纸铰链与真实 `stroke_norm` 笔迹回声展示 | 移至 `QUAD_KITCHEN_CORNER` 冰箱门磁性贴片，支持跨周多张便签与硬删同步抹除 |
| **⑥ 拍立得微光** | 激活 `printer_root` 吐出回执/相纸卡片 + 微光双按钮（「收下」/「对我还不算爱」） | 完整显影摩挲交互、相片动态渲染真实对话原话截影，并上架至 `QUAD_SHELF` |
| **⑦ 回车与手账** | 保留现有 3D 回车砸下（压低日常关卡彩带，仅终幕绽放）+ 升级版手账查看/移除 | 全程可交互蓄力回车键 + 3D 实体线装手账翻页（替代 2D `Panel`）与抽屉收纳 |
| **⑧ 折笺蜡印** | 升级 `stamp_root` 单步折纸 + 0.8s 压印封缄 + 平权双按钮（「带回现实」/「留在这里」） | 完整琥珀流体融蜡扩散 Shader、凹陷叶脉蜡封建模与后日谈抽屉重开取出流程 |

---

## 七、现状缺口审计与可验证验收标准

### A. 实测仓库现状与矛盾审计（基于 Commit `582e3ed`）

1. **考核式逻辑违背零惩罚红线**（`unruly_words/scripts/letter.gd:L94,L118-131`）：当前 `Side.LOVE` 移出半径 `175px` 直接调用 `cancel()` 清零重来，且 `SUPPER`/`NOTE` 均设强制打回提示；`desk_world.gd:L195-202,L284-290` 仍保留了全局 `love_bar_fill` 进度条。需在重构中全部改为无惩罚兜底与移除进度条隐喻。
2. **空间象限与核心节点尚未接入交互**（`desk_world.gd:L247-254`）：`printer_root` 默认隐藏（`visible = false`）且 `main.gd` 全文无激活触发逻辑；`still_life.gd:L20-38` 窗户仅有视觉网格无碰撞体；`rain_window.gdshader:L4-5,L44` 缺少局部擦雾 `fog_mask` uniform；`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 与手机/蜡封节点尚不存在。
3. **跨周因果与硬删机制缺失**（`soul_journal.gd:L3-43`）：仅存储扁平 `user://soul.md`，无 `user://soul_state.json`（另注意 `00_CHARTER_AND_CONTEXT.md:L66` 为 `schema_version: 3`，而 `04_feishu_aligned_master_blueprint.md:L103` 示例误写为 `1`，须统一为 `3`），且缺少 `stroke_norm`、`room_props` 外键及 5 步物理零残留硬删。
4. **拟音与静音等价总线缺口**（`sfx.gd:L3-16`）：现有 14 条音频中缺少专属蜡印冷却声、茶水涟漪声及雨声低通动态滤波，且无音频时缺少统一视觉等价触发总线。

### B. 待实现可验证验收标准（交付门禁）

- [ ] **AC-01（零惩罚与全静音通关）**：在 `tests/rehearse.tscn` 注入自动化脚本，对所有 8 个仪式执行「未满阈值提前松手」及「纯静置 6s/8s」边界输入，关卡与幕次推进成功率 100%，零死锁报错。
- [ ] **AC-02（静音等价可感知性）**：调用 `Sfx.set_muted(true)` 后逐一触发 8 个仪式，截图比对确认每个仪式均出现对应的光影/粒子/材质形变反馈（台灯暖晕、擦雾亮斑、蒸汽加速、蓝光熄灭、光标描线、绿灯脉冲、键帽光环、蜡色渐变）。
- [ ] **AC-03（跨周笔迹与物件接力）**：在幕 1 完成划删与擦雾后，读取 `user://soul_state.json` 验证 `stroke_norm` 非空且 `room_props` 绑定正确；推进至幕 2 验证冰箱便签 100% 复现同一折线轨迹与桌角杯/签状态变化。
- [ ] **AC-04（5 步硬删零残留）**：在幕 2 或终幕调用 `delete_memory(entry_id)` 移除幕 1 条目后，验证 `state_epoch` 严格 `+1`、对应 3D 道具节点回滚至基线态、冰箱便签不再重绘已删笔迹。
- [ ] **AC-05（伦理红线守恒）**：仪式⑥点击「对我还不算爱」与仪式④反扣手机熄屏后，校验 `user://soul_state.json` 不产生负向评分字段，且后续幕次正常解锁无阻断。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
