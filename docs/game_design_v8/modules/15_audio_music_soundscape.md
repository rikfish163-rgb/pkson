<!-- module_id: M15 | pillar: 音频与交互 | priority: P1 完整体验 | status: ISSUES | tags: 动态音频, Foley拟音, 静音无障碍, Godot总线, 自适应配乐 -->

# 《字不听话》（Unruly Words）v8.0 · M15 动态配乐、材质拟音库与静音等价声景架构规格书

> **模块编号**：`M15`（Audio Director）  
> **所属支柱**：`音频与交互`  
> **适配基线**：Godot `4.8.stable`（`unruly_words/project.godot`）、`unruly_words/scripts/sfx.gd`、`docs/game_design_v8/00_CHARTER_AND_CONTEXT.md`  
> **核心定位**：打造克制、微温、手工胶片质感的自适应声音世界——既保留深夜书桌的呼吸与留白，又能通过 4 层垂直配乐与 48 条分材质 Foley 拟音托起 5 幕 18 场景（45–75 分钟）的情感弧光，并保证 **100% 静音可玩**。

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升

通过核查现有仓库 `unruly_words/scripts/sfx.gd`（60 行）、`main.gd`、`letter.gd`、`level_data.gd` 与 `assets/external/SOURCES.md`，v7.4 原型存在 6 项结构性局限。v8.0 升级对比如下：

| 维度 | v7.4 极简原型现状（已实测代码） | v8.0 商业级完整规范（目标态） |
| :--- | :--- | :--- |
| **配乐系统** | 零配乐文件（`SOURCES.md:9` 明确“没有引入商业配乐”），仅靠 3 条环境音循环硬撑 | **4 层垂直自适应配乐架构（Layer 0–3）**，基于 Godot `AudioStreamSynchronized` 保持拍点锁定，随五幕情绪与玩家真实行动解锁声部 |
| **音频总线** | 无 `default_bus_layout.tres`，全部玩家直连 Bus `0`（Master），仅支持全局静音 | **6 总线工业管线**：`Master / BGM / Ambience / SFX / UI / Voice`，独立分轨音量、侧链闪避（Ducking）与末级防爆音限幅 |
| **Foley 质感** | 仅 11 条 `.wav` + 3 条 `.ogg`；`main.gd:843` 用 `slam_confetti.wav`、`1090` 用 `boing.wav`，带有明显卡通街机感 | **48 条分材质 Foley 拟音库**：复用并精修现有资产，剔除卡通弹簧/彩带音，按「纸/木/铁/瓷/磁/墨/机械/人声环境」8 类材质重构触感 |
| **声景空间** | `sfx.gd:4` 仅定义 4 相（`night`/`lamp`/`dusk`/`morning`，且 `dusk` 与 `lamp` 共用 `room_warm`），无空间位置差异 | **五幕气候相 × 四象限空间滤波**：`QUAD_DESK / WINDOW / KITCHEN_CORNER / SHELF` 随镜头焦点动态切换远近景低通滤波与立体声像 |
| **并发与光标** | `sfx.gd:18` 固定 8 路玩家池，满载直接覆写 `_players[0]`（`sfx.gd:44`）引发爆音；`level_data.gd:7-11` 仅有 4 阶音高 | **16 路智能语音池 + 优先级抢占淡出**；对齐 M04 `Lv.1–Lv.5` 红光标成长弧，扩展 5 阶共鸣音高与触笔阻尼质感 |
| **静音无障碍** | `main.gd:271` 仅提供一个「已静音/声音开」按钮，静音后天气播报、隐喻提示彻底丢失 | **100% 静音等价声画映射表**：全关键声学事件强制映射视觉波纹、纸边微震、极简象限字幕条与 Haptics 触觉曲线 |

---

## 2. Godot AudioBus 总线架构与动态混音规范

需在 `unruly_words/` 新增 `res://default_bus_layout.tres` 并由 `Sfx`（升级为 `AudioDirector`）在 `_ready()` 校验总线索引与默认路由。

### 2.1 六总线拓扑与 DSP 链路

```mermaid
flowchart LR
    BGM["BGM 总线<br/>(-6.0 dB 默认 | 4层自适应配乐)"] --> DUCK_BGM["接收 Voice / SFX_Key 侧链闪避"]
    AMB["Ambience 总线<br/>(-10.0 dB 默认 | L0 房间四象限底噪)"] --> LPF["LowPassFilter<br/>(窗关 1800Hz / 窗开 16000Hz)"]
    SFX["SFX 总线<br/>(-2.0 dB 默认 | 48条材质拟音)"] --> COMP_SFX["Compressor<br/>(轻压缩防叠加突刺)"]
    UI["UI 总线<br/>(-4.0 dB 默认 | 手账翻页/设置点击)"] --> MASTER
    VOICE["Voice 总线<br/>(-5.0 dB 默认 | 播报/环境收音机)"] --> BAND["BandPass 300-3400Hz<br/>(微弱收音机箱体质感)"]

    DUCK_BGM --> MASTER["Master 总线 (0.0 dB)"]
    LPF --> MASTER
    COMP_SFX --> MASTER
    BAND --> MASTER
    MASTER --> LIMIT["AudioEffectLimiter<br/>(Ceiling: -0.3 dB | Soft Clip)"]
```

### 2.2 动态闪避（Ducking）与防爆音规则

| 触发源（Source） | 受控目标总线（Target） | 衰减幅度 | Attack / Release | 业务触发场景 |
| :--- | :--- | :--- | :--- | :--- |
| `Voice`（天气播报 / 环境电视残响） | `BGM`, `Ambience` | `-5.5 dB` / `-4.0 dB` | `120 ms` / `650 ms` | Day 1 雨夜播报 `rain_forecast.ogg`、Act II 客厅旧收音机背景残响 |
| `SFX_CRITICAL`（`VERB_IMPRINT` 落章 / `VERB_MARQUEE` 剪断 / 回车机械轴） | `BGM`, `Ambience` | `-6.0 dB` / `-8.0 dB` | `25 ms` / `480 ms` | M14 35ms 局域顿帧瞬间抽出环境底噪形成“空气凝滞”，释放后呼吸回涌 |
| 空间仪式聚焦（`QUAD_WINDOW` 擦雾 / `QUAD_SHELF` 蜡印） | `BGM` | `-3.0 dB` | `200 ms` / `500 ms` | 放大玻璃雨滴摩擦声、热蜡压入折纸的微弱“滋啦”贴耳听感 |
| 全局防爆音保护（`Master`） | 全部输出 | 硬限幅 `-0.3 dB` | `Limiter Threshold -1.5 dB` | 防止多字块连续碰撞（`OBS_BOLT` / `VERB_CORRAL` 围捕）瞬态峰值过载 |

> **Headless 与录制兼容不变量**：延续并强化 `sfx.gd:9` 逻辑——当 `AudioServer.get_driver_name() == "Dummy"` 且非 `--write-movie` 录制模式时，`AudioDirector` 跳过实际解码发声，但**仍完整执行信号派发、计时器回调与视觉/字幕等价事件**，确保 `tests/rehearse.gd` 与 CI 零阻塞。

---

## 3. 四层垂直自适应配乐架构（Layer 0 – Layer 3）

配乐全长以 **72 BPM（4/4 拍，D 大调 / B 小调关系大小调游走）** 为母版，P0 与 V1.0 均采用 **Stem 同步混音**（Godot 4 `AudioStreamSynchronized` 或多 `AudioStreamPlayer` 同帧 `play(0.0)` 锁相）。禁止使用会破坏情绪呼吸的急促交叉淡切（Hard Cut）。

### 3.1 四层声部结构定义

| 层级 | 名称 | 乐器编制与音色特征 | 挂载总线 | 典型电平范围 | 情感隐喻 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Layer 0** | 环境底噪层 | 雨滴打窗、冰箱压缩机 60Hz 低鸣、深夜远车胎噪、微风与晨鸟 | `Ambience` | `-16 dB` ~ `-9 dB` | 真实独居物理空间（时间与天气流逝，**不绑定好坏评分**） |
| **Layer 1** | 孤单主干层 | 弱制音器立式毡锤钢琴（Felt Piano）或 Rhodes 电钢单音/五度分解 | `BGM` | `-14 dB` ~ `-7 dB` | “隔一层不点破”的克制自白与未说完的句子 |
| **Layer 2** | 温暖和声层 | 贴耳近场大提琴长音（Cello Sustain）+ 尼龙弦木吉他指弹琶音 | `BGM` | `-60 dB`（静音）~ `-8 dB` | 随 Act I–III 玩家真实行动与接住被爱逐渐显影的温度 |
| **Layer 3** | 终幕共鸣层 | 弦乐四重奏柔奏泛音 + 极简钢琴八度留白共鸣（仅第 18 关与终幕激活） | `BGM` | `-60 dB` ~ `-5 dB` | 从代改他人的字，终于落笔成「我」的释然与回甘 |

### 3.2 跨五幕与四象限动态演变矩阵

严禁将天气或音乐直接等同于“表现好坏”（遵守 M02 三线因果解耦铁律）：**Layer 0 仅响应房间象限与自然日历气候相；Layer 1–3 响应叙事幕次与 `user://soul_state.json` 已提交的真实行动节点**。

| 幕次 / 日历 | M11 气候相 | Layer 0（四象限权重） | Layer 1（主干形态） | Layer 2（解锁条件与门控） | Layer 3（终幕状态） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **序幕**（Day 1） | `night`（冷灰雨夜蓝） | `rain_night_loop` + 远处 `rain_forecast.ogg` | 孤单毡锤钢琴（稀疏单音，留白占 60%） | 锁定（`-60 dB`） | 锁定 |
| **Act I 自爱**（Day 2–6） | `lamp`（深夜台灯琥珀） | 关窗雨声（LPF 1800Hz）+ 冰箱低鸣 | Rhodes 电钢加入低音根音 | 每完成 1 次真实提交（含全删/保留/反扣）解锁 `+25%` 大提琴微弱长音（最高 `-15 dB`） | 锁定 |
| **Act II 被爱**（Day 10–15） | `overcast`（阴晴过渡米灰，对齐 M11 第 3 相） | `room_warm_loop` + 窗台微风/瓷碗水汽 | 钢琴转为温暖大调七和弦 | 触发 `QUAD_KITCHEN_CORNER` 拆筷/温杯或 `VERB_WEDGE` 接住后，木吉他指弹渐入（`-11 dB`） | 锁定 |
| **Act III 去爱**（Day 18–24） | `dusk`（黄昏蜜橘余晖） | 傍晚远车微噪 + 纸张风声 | 钢琴与木吉他交替呼应，BPM 呼吸感微增 | 完整展开大提琴 + 尼龙吉他双声部（`-8 dB`） | **预备态**：第 18 关落笔前触发 **300ms 呼吸抽空留白** |
| **终幕 & 后日谈**（Day 25） | `morning`（晴朗晨光） | `morning_breeze_loop` + 远景雀鸣 | 钢琴仅留高音区晶莹尾音 | 保持温暖托底（`-12 dB`） | **22.0s 五拍匹配剪辑**：按节拍 1–5 渐强至弦乐齐鸣；进入 `N5_LINGER` 漫游后退为纯钢琴与晨风 |

**特殊分支静音策略（Tier A / 退缩余波）**：当玩家在特定高压关卡选择 **反扣手机熄屏（Ritual #4）** 或 **6s/8s 静音等价停顿** 时，Layer 1/2 在 600ms 内下潜至 `-24 dB` 仅留心跳般极弱底噪，不给任何失落不和谐音（禁止惩罚式降调），用尊重的沉默陪伴玩家。

---

## 4. 48 条分材质 Foley 拟音库与既有资产整合清单

### 4.1 现有资产审计与去卡通化处置

现有 `unruly_words/assets/` 的 11 条 `.wav` + 6 条 `.ogg` + 1 条人声处置如下：
- **直接保留复用（7 条）**：`rain_night_loop.ogg`、`room_warm_loop.ogg`、`morning_breeze_loop.ogg`、`sfx_ceramic_tap.ogg`、`sfx_lamp_click.ogg`、`sfx_paper_rustle.ogg`、`rain_forecast.ogg`。
- **重映射与变体精修（9 条 `.wav`）**：`click.wav`、`crack.wav`、`scratch.wav`、`screech.wav`、`page_flip.wav`、`unlock.wav`、`thud.wav`、`key_slam.wav`、`printer.wav`（统一降采样/重命名为逻辑 Foley ID，并配对 `AudioStreamRandomizer` 防止连击机械感）。
- **明确淘汰停用（2 条 `.wav`）**：
  - `boing.wav`（`main.gd:1090, 1099, 1306`）——卡通弹簧音严重破坏木桌写实感，替换为 `FOLEY_WOOD_SPRING_BACK`（低沉软木回弹）与 `FOLEY_TILE_FLEE_SCUTTLE`（纸片轻擦桌面逃逸声）。
  - `slam_confetti.wav`（`main.gd:843`）——派对彩带礼炮声违背 M01 反鸡汤克制基调，替换为 `FOLEY_IMPRINT_STAMP_RESONANCE`（重钢印/木章落纸余震 + 轻纸屑散落）。

### 4.2 完整 48 条材质 Foley 清单

| 材质类别 | Foley ID | 声音描述与来源/制作方式 | 触发动词 / 场景 / 仪式 | 音高微扰（Jitter） | 总线 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1. 笔墨与纸张（9 条）** | `FOLEY_PEN_STRIKE_HOLD` | 钢笔/中性笔尖在粗糙道林纸上匀速划过的连续沙沙声（基于 `scratch.wav` 延展循环） | `VERB_STRIKE` 按住划删预览阶段 | `±0.03` | `SFX` |
| | `FOLEY_PEN_STRIKE_RETREAT` | **音色倒放/轻量回擦**：橡胶轻擦/反向收笔声，随拖回进度 `>=45%` 音高微升消散 | `VERB_STRIKE` 反向拖回实时消退 | 实时映射 `0.95→1.15` | `SFX` |
| | `FOLEY_PEN_STRIKE_COMMIT` | 干脆的收笔顿点（基于 `crack.wav` 叠加纸纤维轻撕） | `VERB_STRIKE` 松手达标提交 + M14 `fx_strike_committed` | `±0.05` | `SFX` |
| | `FOLEY_PAPER_FOLD_CREASE` | 厚便签纸对折并用手背压平折痕（精修 `sfx_paper_rustle.ogg`） | `VERB_IMPRINT` 翻折 / 冰箱折纸仪式 #5 | `±0.04` | `SFX` |
| | `FOLEY_PAPER_UNFOLD` | 纸角缓慢展开的清脆回弹声 | `QUAD_KITCHEN_CORNER` 展开旧便签 / 幕间读信 | `±0.04` | `SFX` |
| | `FOLEY_PAGE_TURN_JOURNAL` | 手账厚棉纸翻页的沉稳空气摩擦（精修 `page_flip.wav`） | `SoulJournal` 手账翻页 / 仪式 #7 | `±0.03` | `UI` |
| | `FOLEY_POLAROID_SLIDE` | 光面相纸从相册夹层抽出的细微丝滑摩擦 | `QUAD_SHELF` 拍立得微光拾取 / 仪式 #6 | `±0.02` | `SFX` |
| | `FOLEY_PRINTER_RECEIPT` | 热敏小票/打字机逐行吐纸（精修 `printer.wav` 截短） | 跨周时间卡点 / 票据道具显影 | `±0.02` | `SFX` |
| | `FOLEY_TILE_FLEE_SCUTTLE` | 逃逸词牌在桌垫亚麻布上急促轻滑的摩挲声（替代 `boing.wav`） | `VERB_CORRAL` 中「爱」等字块逃逸 | `±0.08` | `SFX` |
| **2. 实木与桌面（8 条）** | `FOLEY_WOOD_TILE_PICK` | 红松木字块离开桌垫的轻促摘取声（基于 `click.wav` 滤波） | 任意词块拿起（`VERB_REORDER` / `MARQUEE`） | `±0.06` | `SFX` |
| | `FOLEY_WOOD_TILE_DROP` | 实木字块平稳放回桌面的钝实轻响（精修 `thud.wav` 降低频） | 字块归位落地 | `±0.05` | `SFX` |
| | `FOLEY_WOOD_COLLIDE_SOFT` | 两块木字贴合轻碰的温润咔哒声 | `VERB_REORDER` 挤压邻近字块 | `±0.07` | `SFX` |
| | `FOLEY_WOOD_SPRING_BACK` | 软木块被障碍弹回的沉稳木质回弹（替代 `main.gd:1090` `boing.wav`） | 拖拽撞上不可越过边界 | `±0.05` | `SFX` |
| | `FOLEY_WEDGE_CREAK_STRETCH` | 字缝木纹随按住力度逐渐撑开的微弱紧绷吱呀声 | `VERB_WEDGE` 插缝按住撑开过程（随张力升调） | `0.88→1.12` | `SFX` |
| | `FOLEY_WEDGE_PERIOD_LOCK` | 圆润句号「。」卡入字缝咬合的清脆榫卯声（配合 `fx_wedge_locked`） | `VERB_WEDGE` 句号门楔稳态卡位 | `±0.03` | `SFX` |
| | `FOLEY_DESK_DRAWER_OPEN` | 实木抽屉滑轨拉出的低频木摩擦声 | `QUAD_SHELF` 打开手账/记忆抽屉 | `0.0` | `SFX` |
| | `FOLEY_DESK_DRAWER_CLOSE` | 抽屉合上时缓冲垫吸收的轻闷响 | 合上手账抽屉 / 体面退出仪式 | `0.0` | `SFX` |
| **3. 金属与铁钉（6 条）** | `FOLEY_BOLT_CLANK_HIT` | 生锈小铁钉被词块撞击时的金属短促“叮当”（精修 `unlock.wav` 金属泛音 + `fx_bolt_clanked`） | `OBS_BOLT` 碰撞阻挡反馈 | `±0.06` | `SFX` |
| | `FOLEY_BOLT_PRY_LOOSE` | 铁钉拔除/松动的金属拔丝摩擦音 | `OBS_BOLT` 被跨过或解开钉固 | `±0.04` | `SFX` |
| | `FOLEY_LAMP_PULL_SWITCH` | 黄铜台灯机械拉链/旋钮咔哒声（复用 `sfx_lamp_click.ogg`） | `QUAD_DESK` 台灯呼吸仪式 #1 开关 | `±0.02` | `SFX` |
| | `FOLEY_FRIDGE_MAGNET_SNAP` | 冰箱贴磁铁吸附到烤漆钢板的“嗒”声 | `QUAD_KITCHEN_CORNER` 挂回折纸便签 | `±0.05` | `SFX` |
| | `FOLEY_CORRAL_NET_LATCH` | 细金属丝圈收紧锁住逃逸词的轻脆扣合 | `VERB_CORRAL` 围捕稳态锚定成功 | `±0.03` | `SFX` |
| | `FOLEY_KEY_RING_JINGLE` | 玄关钥匙轻微碰撞（极弱远景提示生活切片 `L2/L4`） | 跨周物件 `key_tag` 出现或轻触 | `±0.04` | `SFX` |
| **4. 磁力与线缆（4 条）** | `FOLEY_MARQUEE_HUM` | 框选红框张开时极低电平的类电磁纸面静电嗡鸣 | `VERB_MARQUEE` 拖拽框选持续态 | `0.98→1.05` | `SFX` |
| | `FOLEY_THREAD_TENSION` | 客套话磁力连线绷紧的细弦微颤（基于 `screech.wav` 降尖锐度至丝弦质感） | `VERB_MARQUEE` 拖离主句拉扯阶段 | `±0.04` | `SFX` |
| | `FOLEY_THREAD_SNAP` | 客套话与句群分离瞬间的干脆剪断声（配合 `fx_thread_snapped`） | `VERB_MARQUEE` 剥离达标提交 | `±0.03` | `SFX` |
| | `FOLEY_PHONE_VIBRATE_MUTED` | 手机在木桌上未接通的半声极短低频震动 | Act II 来电/信息隐喻进入（非强迫） | `0.0` | `SFX` |
| **5. 瓷器与餐食（6 条）** | `FOLEY_CERAMIC_BOWL_TAP` | 瓷碗/马克杯轻碰木桌杯垫的清脆叮响（复用 `sfx_ceramic_tap.ogg`） | `QUAD_KITCHEN_CORNER` / 煮面碗 `noodle_bowl` 落桌 | `±0.04` | `SFX` |
| | `FOLEY_CHOPSTICKS_SPLIT` | 一次性竹筷掰开瞬间的清脆纤维断裂声 | 拆筷温杯仪式 #3（Act II 核心微交互） | `±0.04` | `SFX` |
| | `FOLEY_SOUP_STEAM_SIMMER` | 刚盛出的热馄饨汤微弱热气升腾与勺碰碗沿 | `QUAD_KITCHEN_CORNER` 跨周热食接力 | `±0.02` | `Ambience` |
| | `FOLEY_MICROWAVE_HUM` | 微波炉低沉 100Hz 嗡鸣（短效淡入淡出） | 深夜热饭事件节点（`L1/L3` 独居深夜） | `0.0` | `SFX` |
| | `FOLEY_MICROWAVE_DING` | 老式机械旋钮微波炉结束的一声清脆单音“叮” | 热饭完成节点 / 触发食物便签显影 | `±0.01` | `SFX` |
| | `FOLEY_TEA_POUR_WARM` | 热水倒入陶杯的短促水流声（随着水位声调微升） | 温杯仪式 / `mug_warm` 道具切换 | `±0.03` | `SFX` |
| **6. 玻璃与水汽（4 条）** | `FOLEY_WINDOW_FOG_WIPE` | 手指/袖口擦去雨窗雾气的湿润橡胶摩擦声 | `QUAD_WINDOW` 雨窗擦雾仪式 #2 | `±0.05` | `SFX` |
| | `FOLEY_RAIN_DROP_TINKLE` | 窗框外偶发大颗雨滴敲打铝窗台的清亮声 | `QUAD_WINDOW` 凝视停顿彩蛋触发 | `±0.08` | `Ambience` |
| | `FOLEY_MIRROR_CONDENSE` | 哈气凝雾缓慢敷上镜面的轻柔气音（配合 M12 `mirror_fog`） | `ornate_mirror_01` 雾面变化 | `0.0` | `SFX` |
| | `FOLEY_PLANT_MIST_RUSTLE` | 细喷雾或微风轻拂绿植叶片的沙沙声 | `potted_plant_02` 跨周发芽生长瞬间 | `±0.05` | `SFX` |
| **7. 机械、落笔与蜡印（6 条）** | `FOLEY_CURSOR_PULSE_LV` | 红光标按压共鸣，音高与厚度随 `Lv.1–Lv.5` 下沉饱满（见 §5.1） | 蓄意按压 / 光标能力成长反馈 | 无随机 | `SFX` |
| | `FOLEY_ENTER_KEY_SLAM` | 机械键盘红轴/茶轴实体回车砸下的段落重击（精修 `key_slam.wav`） | `VERB_IMPRINT` 实体回车确认 / 仪式 #7 | `±0.02` | `SFX` |
| | `FOLEY_IMPRINT_STAMP_RESONANCE` | 黄铜印章重压纸面的沉稳木桌闷响 + 暖风轻拂（替代 `slam_confetti.wav`） | 第 18 关落笔成「我」/ M14 `fx_seal_stamped` | `0.0` | `SFX` |
| | `FOLEY_WAX_MELT_SIZZLE` | 琥珀蜡粒微热压下封缄折笺的细微贴耳黏滞声 | 折笺琥珀蜡印仪式 #8 | `±0.03` | `SFX` |
| | `FOLEY_PHONE_FACE_DOWN_THUD` | 手机屏幕朝下反扣在亚麻桌垫上的“笃”声（微沉闷） | 反扣手机熄屏仪式 #4 | `±0.03` | `SFX` |
| | `FOLEY_ROOM_BREATH_SOFT` | 极柔室内空气与台灯灯丝底噪（原 `>4s` 闹钟滴答催促音已按无催促原则彻底移除） | `QUAD_DESK` 静谧环境层 | `±0.01` | `Ambience` |
| **8. UI 与环境人声（5 条）** | `UI_BUTTON_WOOD_CLICK` | 轻柔设置开关/选项卡切换（基于 `click.wav` 高切柔和化） | 所有 UI 按钮、设置面板、外带导出确认 | `±0.04` | `UI` |
| | `UI_JOURNAL_OPEN` | 硬壳布面手账掀开封面的温和摩擦 | 打开白盒手账 `SoulJournal` | `0.0` | `UI` |
| | `UI_ERASE_HARD_SWEEP` | 5 步物理硬删执行时纸面灰烬吹散的干净风声（无恐怖感） | `SoulJournal` 物理零残留硬删确认 | `0.0` | `UI` |
| | `VOICE_RADIO_FORECAST` | 窗边收音机播报（复用 `curated_voices/rain_forecast.ogg`，走 BandPass） | 序幕 / `QUAD_WINDOW` 气象氛围 | `0.0` | `Voice` |
| | `VOICE_NEIGHBOR_MURMUR` | 隔墙极模糊暖意厨房声/楼下远人声片段（从 Common Voice CC0 筛选截短并重度 LPF 450Hz，无具体语义词） | `QUAD_KITCHEN_CORNER` / `L5/L6` 烟火气背景 | `±0.03` | `Voice` |

*(总计：9 + 8 + 6 + 4 + 6 + 4 + 6 + 5 = **48 条**，完整覆盖 P0 与 V1.0 全场景。)*

---

## 5. 上下游模块精确接口契约

### 5.1 对齐 M04 `Lv.1 → Lv.5` 无名红光标声学曲线

修复当前 `level_data.gd:7-11` 只有 4 阶的缺口，扩展为 5 阶声学配置并由 `AudioDirector` 消费（`main.gd` 不再硬编码 `cur_sound_pitch/vol`）：

| 光标等级 | 对应解锁动词（M04/M06） | 基础音高 `base_pitch` | 基础音量 `base_vol_db` | 滤波截止 `lpf_hz` | 听觉气质演进 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Lv.1** | `VERB_STRIKE`（代改划删） | `1.18` | `-7.0 dB` | `4200 Hz` | 轻飘、疏离、未落地的旁观铅笔尖 |
| **Lv.2** | `VERB_REORDER`（拖拽越障） | `1.06` | `-5.2 dB` | `6500 Hz` | 开始触碰字块木质实体，出现稳定中频 |
| **Lv.3** | `VERB_WEDGE`（插缝门楔） | `0.94` | `-3.5 dB` | `9500 Hz` | 具备支撑字缝的沉稳手腕力量 |
| **Lv.4** | `VERB_MARQUEE + VERB_CORRAL` | `0.84` | `-1.8 dB` | `14000 Hz` | 清晰利落的边界感与抓捕笃定感 |
| **Lv.5** | `VERB_IMPRINT`（落笔成「我」） | `0.76` | `0.0 dB` | `20000 Hz`（全频段） | 极度温厚沉实的钢印低频共鸣，零高频毛刺 |

### 5.2 模块间信号与 API 契约

- **上游消费接口（In）**：
  1. `M02 / M11`：`set_ambience_state(phase: String, quadrant: String, weather_intensity: float)`
     - `phase` 枚举对齐 M11 五相：`["night", "lamp", "overcast", "dusk", "morning"]`。
     - `quadrant` 枚举对齐总宪章：`["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"]`。
  2. `M03 / M09`：`sync_narrative_score(act_index: int, committed_count: int, is_retreat_aftermath: bool)`
     - 驱动 Layer 1–3 垂直淡入；严禁接收未提交的草稿/犹豫时长参数。
  3. `M06 / M14`（监听 `VfxCoordinator` 信号）：
     - `fx_strike_committed` → `FOLEY_PEN_STRIKE_COMMIT` + 短瞬 Ducking
     - `fx_bolt_clanked` → `FOLEY_BOLT_CLANK_HIT`
     - `fx_wedge_locked` → `FOLEY_WEDGE_PERIOD_LOCK`
     - `fx_thread_snapped` → `FOLEY_THREAD_SNAP`
     - `fx_seal_stamped` → `FOLEY_IMPRINT_STAMP_RESONANCE`
  4. `M08`（8 大空间仪式）：`play_ritual_cue(ritual_id: String, stage: String)`（如 `ritual_lamp`, `ritual_window_wipe`, `ritual_chopsticks`, `ritual_phone_facedown`, `ritual_fridge_fold`, `ritual_polaroid`, `ritual_journal_enter`, `ritual_wax_seal`）。
  5. `M10`（22.0s 五拍终幕）：`play_finale_matchcut_cue(beat_index: int, time_sec: float)`（精确同步 5 拍剪辑点与 `N5_LINGER` 退潮）。
  6. `M13`（相机转场信号）：监听 `camera_transition_started(from_quad, to_quad, duration)`，在 `duration` 秒内平滑插值 `Ambience` LPF 截止频率与 `QUAD_*` 混音权重。
- **下游输出接口（Out）**：
  1. `signal visual_audio_cue(cue_id: String, caption_text: String, quad_id: String, world_pos: Vector3)` → 供 `M16 / HUD` 渲染静音等价视觉反馈（见 §6）。
  2. `func get_bus_volumes() -> Dictionary` / `func set_bus_volume(bus_name: String, linear_0_1: float)` → 供设置界面独立调节 `Master / BGM / Ambience / SFX / Voice` 并持久化至独立音频设置文件（**不污染 `user://soul_state.json`**）。

---

## 6. 100% 静音可玩：视觉等价声画映射表

遵循总宪章无障碍与零歧视原则：**无论玩家开启“静音模式”、关闭音箱还是听障游玩，游戏体验 100% 完整且无任何提示音谜题卡死**。当 `AudioServer.is_bus_mute(0)` 为 `true` 或设置项开启「视觉辅助声景（Mute Visual Equivalence）」时，`visual_audio_cue` 自动接管并触发以下等价表现：

| 声音事件 | 听觉原本传达的信息 | 视觉等价表现（HUD / 3D 桌面 / 字幕层） | Haptics 触觉（移动端/手柄） |
| :--- | :--- | :--- | :--- |
| `VOICE_RADIO_FORECAST`（天气播报） | 窗外即将下更大的雨，建立孤独深夜氛围 | 窗边自动浮现半透明极简老式收音机小字幕条（1.8s 淡出）：`[窗外电台：更晚可能会有更大的雨势]`，配合窗玻璃雨线粒子加密 | 无（保持克制） |
| `FOLEY_MICROWAVE_DING`（微波炉叮） | 饭热好了，提示关注 `QUAD_KITCHEN_CORNER` | 屏幕右上角（冰箱角方向）边缘产生 **2 圈暖琥珀色呼吸光晕波纹** + 微小纸角微颤提示 | 轻脆单次脉冲（`25ms, 0.3`） |
| `FOLEY_PEN_STRIKE_COMMIT` / `RETREAT` | 划删成功或反向擦回消退 | 墨迹划过瞬间红框 1px 微闪 + M14 纸屑粒；拖回 >=45% 时墨迹化作浅灰透明波纹向笔尖收拢 | 细微砂纸磨砂连续震动 |
| `FOLEY_WEDGE_PERIOD_LOCK`（句号门楔） | 字缝被「。」卡稳，可以松手 | 句号周围出现 4px 稳态琥珀卡扣微光（0.25s）+ 字缝两侧木框微震停稳 | 清晰机械咔哒短震（`30ms, 0.5`） |
| `FOLEY_BOLT_CLANK_HIT`（铁钉阻挡） | 词块撞到铁钉无法直接穿过 | 铁钉帽沿产生 1.5° 高频阻尼微颤 + 1 颗极小金属高光火花（复用 M14） | 金属撞击双短脉冲 |
| `FOLEY_THREAD_SNAP`（磁力剪断） | 客套话与主句彻底剥离 | 虚线断开处向两端收缩回弹，屏幕边缘呈现轻微弹性释压呼吸 | 骤紧后瞬时释放短震 |
| `FOLEY_PHONE_FACE_DOWN_THUD`（反扣手机） | 选择沉默离开对话，世界安静下来 | 画面全局对比度微降 4%、暖度微升，边缘浮现极细静谧提示：`[屏幕已朝下]`（1.2s 消隐） | 低沉单次闷震（`45ms, 0.4`） |
| `Layer 3` 终幕 300ms 留白与落章 | 情绪到达顶点，落笔成「我」 | 35ms 局域微顿帧 + 纸面暖色纸纹光波从红光标中心向四周扩散 + 极简无字呼吸节奏光环 | 心脏般双拍温润共鸣震动 |

---

## 7. P0 赛前路演版 vs V1.0 完整正式版范围切分

严守双轨同源原则（同一套 `sfx.gd` 重构底座与 `default_bus_layout.tres`）：

| 维度 | P0 赛前路演版（2026-12-27 12:00 封版前） | V1.0 完整正式版（赛后商业化迭代） |
| :--- | :--- | :--- |
| **总线与代码骨架** | **100% 落地**：`default_bus_layout.tres`（6 总线 + Limiter）、16 路非破坏语音池、`5 阶光标音高`、5 相 `AMBIENCE` 字典修复 | 与 P0 共用同一套 `AudioDirector`，零重写 |
| **垂直配乐** | **最小可用 2+1 层**：Layer 0（雨夜/暖屋/晨风 3 环）+ Layer 1（1 首 60s 无缝循环毡锤钢琴）+ 第 6 关简化 Layer 3 结尾和弦 | **完整 4 层同步母带**：覆盖 5 幕情绪演进与 22.0s 终幕 5 拍精准同步弦乐 |
| **Foley 拟音库** | **P0 合规最小集（对齐 M25 `WBS-P0-07`）**：淘汰 `boing.wav` 与 `slam_confetti.wav`，核验或以 CC0 `.ogg` 替换其余 9 条历史 `.wav`，保留 `sfx.gd` 稳定运行；6 总线 48 条全量 Foley 排入 V1.0 M3（`WBS-V1-16`） | **全量 48 条**：补齐全部 8 类材质多变体 `AudioStreamRandomizer`、厨房环境微声与 `L1–L6` 生活细微声效 |
| **静音无障碍** | 天气播报字幕条 + 关键动词视觉波纹等价反馈（保障投屏路演无音箱环境可完整演示） | 全量 48 条关键事件均接入 `visual_audio_cue` + 移动端/手柄 Haptics 完整调校 |

---

## 8. 风险、仓库实测缺口与验证标准

### 8.1 已实测发现的代码/契约缺口
1. **卡通遗留音效污染**：`unruly_words/scripts/main.gd:843` 调用 `slam_confetti.wav`，`main.gd:1090, 1099, 1306` 调用 `boing.wav`，与商业化写实微缩桌面气质冲突，需在 P0 阶段直接替换。
2. **固定池爆音隐患**：`unruly_words/scripts/sfx.gd:44` 当 8 个 `AudioStreamPlayer` 全忙时强制覆盖 `_players[0]`，在 `VERB_CORRAL` 连续碰撞或快速拖字时会出现明显截断爆音（Click/Pop）。
3. **第 3 气候相断档**：`sfx.gd:4` 仅映射了 4 相且 `dusk` 与 `lamp` 共用 `room_warm`，无法对齐 M11 新增的 Act II 阴晴过渡相（`overcast`）。
4. **声音许可证混用风险**：根目录 `assets/audio/voices/` 存在来自 `AISHELL-3`（**Apache-2.0**）与 `Common Voice`（**CC0 1.0**）的大量语音文件（`assets/LICENSES.md:19-22`）。若 V1.0 选用 `VOICE_NEIGHBOR_MURMUR` 远景模糊人声，**必须优先从 CC0 1.0 的 Common Voice 21/25/22 子集挑选，或将 Apache-2.0 声明完整纳入发布版 `SOURCES.md`**。
5. **跨模块编号对齐提示**：Wave 1 摘要中 `M12` 对外接口将 `M15` 误标为「动态汉字贴图模块」，实际总表分片中 `M15` 为 **Audio Director**，对接时需提醒 M12 修正标签以防接口对接错位。

### 8.2 可验证验收标准（DoD）
1. **自动化总线与池测试**：在 `tests/rehearse.gd` 中新增音频压力断言——连续 150ms 触发 20 次木块碰撞，确认总激活声部 `<= 16`、无 `_players[0]` 暴烈抢占、且 `Master` 总线挂载有 `AudioEffectLimiter`。
2. **静音等价完整性测试**：在 `Sfx.set_muted(true)` 状态下完整回放序幕三笔短笺 + 6 关代表关卡，`visual_audio_cue` 信号触发次数与关键交互事件 `1:1` 匹配，且 `user://soul_state.json` 不写入任何音频设置或徘徊时长数据。
3. **真实录屏听感审核**：通过 `--write-movie` 导出 P0 路演切片视频并检查音频轨波形峰值 `<= -0.3 dBFS`，确认转场时 `Ambience` 低通滤波与 `BGM` 闪避曲线顺滑无拉链噪声。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
