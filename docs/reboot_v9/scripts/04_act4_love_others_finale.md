# Act IV 《给明天留一份》 — 爱别人与温暖终幕

**作品**：《给明天留一份》（Save Some for Tomorrow）v9.0  
**阶段**：周日 22:14 → 周一清晨  
**空间**：老小区出租屋门内、书桌雨窗、楼道、阳台、楼下阿珍热粥铺雨棚、电梯口（全程无独立客厅）  
**上位依据**：`00_MASTER_REBOOT_CHARTER.md`、`01_CANONICAL_RECONCILIATION_LOCK.md`、`audio/04_full_voice_production_sheet.md`、`scripts/00_prologue_huidao_dengxia.md`–`03_act3_being_loved.md`  
**形式**：电影级互动脚本 / Sunday late night → Monday clear morning  
**边界**：全部动作由玩家完成；拒绝与沉默为真实完整分支，绝不强行执行被拒绝的动作；界面不解释动机、不评分、不宣布成长。  
**状态**：v9.0 Continuity-Locked Production Script

---

## 全局条件、跨幕输入与安全边界

```text
route ∈ {chen, zhen, zhou, qiao, gu, self}
family_boundary_locked ∈ {true, false}
voice_locale ∈ {zh-CN, yue}
# 继承 Act III 全部 6 项输出：
door_item ∈ {taken_in, left_at_door, locker_untaken}
voice_listen ∈ {unopened, partial, finished, replayed}
still_object ∈ {note_cup, tangerine_peel, photo, none}
still_place ∈ {visible, aside, untouched}
reply_mode ∈ {mic, tap_en, tap_seen, silence}
phone_face ∈ {up, down, muted}
# 统一手账物证集合（0..N 长度安全，永不越界）：
keepsake_items = [本局前三幕实际留下的 0..N 件生活物]
gesture_mode ∈ {active, quiet}
gesture_done ∈ {true, false}
voice_mode ∈ {mic, click, fold, silence}
keepsake_exit ∈ {stay, take}
player_selected_short_phrase = route 默认实话短句或玩家本幕点选短句
```

### 声音锚点与 AUD-4 总线绑定（对齐 `game/data/audio/voice_manifest.json`）

- 仅使用 AUD-4 合法语音总线：`Voice_Close`（近场人物对白/语音条）、`Voice_Diegetic`（远景/楼道/环境声）；禁止旧别名与跨角色复用 `yue_female_003`。
- 锁定角色锚点：陈阿婆 → `chen_apo`（`elderly_female_002`）、阿珍 → `azhen`（`middle_female_020`）、周叔 → `zhoushu`（`middle_male_038`）、乔乔 → `qiaoqiao`（`adult_female_008`）、小顾 → `xiaogu`（`adult_male_027`）、彭哥 → `pengge`（`adult_male_011`）。
- 粤语设置说明：`voice_locale = yue` 在本幕保持锁定人物原声线并仅切换自然字幕显示，严禁将街坊远声 `yue_female_003` 复用作阿珍声线。
- 说话者类型严格区分：`角色（Voice_Close）`、`玩家（开口）`、`玩家（麦克风）`、`玩家（内心）`、`纸面（PROP_NOTE）`，绝不混标。

### 强制不变量

1. `keepsake_items` 只能来自前三幕实际互动后留下的物件；允许 `len(keepsake_items) == 0`（如 Act III `still_object = none` 且前幕未留物）。当 `len(keepsake_items) == 0` 时，自动走 **晨光空杯与窗边干水痕 (`morning_cup_fallback`)**，绝不卡死入口、绝不凭空伪造物件、绝不硬编码 `[0..2]` 索引越界。
2. 若 `family_boundary_locked=true`：
   - 可选目标完全排除伤害性父母与家庭线；`home_voice_f`/`home_voice_m` 硬禁用。
   - 玩家可见文本（含手账与外带短句）严禁出现“父母、回家、和解、原谅、家里、打电话、他们其实”。
   - 手账绝不提及玩家未处理的家庭语音。
3. 拒绝与沉默为真实分支：在 `A4_REMEMBER_SOMEONE` 选择任意静默/不出门选项（`gesture_mode = quiet`），`A4_SMALL_GESTURE` 必须进入对应的**留屋安静分支**，绝不可强行执行敲门、下楼、发照片或挪花盆。
4. 每条可选字幕单行且 ≤ 22 个汉字（大字模式目标 ≤ 16 字）；每个可点选按钮 3–8 个汉字；关键动作后强制留白 2.5–5.0 s。
5. 终幕不显示成绩、性格标签、完成率或“最佳选择”。

---

## 视觉基调

周日深夜，雨只剩很轻的尾音。桌面的暖黄范围扩大，窗玻璃上的水珠开始变细。周一清晨雨停，空气中有一层薄薄的亮。玩家推窗时，晨光沿窗框流入桌面，和昨晚的小红光汇在茶杯边。

终幕固定回到同一张桌子和同一扇窗。物件保留前一节点的位置，不做自动清场。

---

# A4_REMEMBER_SOMEONE

## 场景

周日 22:14。老小区出租屋桌面上按实际存档呈现 `keepsake_items`（0..N 件真实留下的生活物）；若为 0 件，桌面仅保留已有的空瓷杯与窗边干水痕（`morning_cup_fallback`）。手机继承 `phone_face`（`up / down / muted`）。

## 入口条件

```text
FROM Act III end
ALLOW len(keepsake_items) >= 0
IF len(keepsake_items) == 0:
    fallback_prop = "morning_cup_fallback"  # 空瓷杯与窗边干水痕，完全合法
SET focus_object = null
SET gesture_mode = "quiet"
```

## 交互

玩家轻触桌上真实存在的任意一件物（`FOR idx, item IN enumerate(keepsake_items)`，或 0 件时轻触 `morning_cup_fallback` 空杯）。手指停留时，物件光边轻微变亮，浮出 2–3 秒来自对应已发生场景的环境余声（蒜皮、海绵风铃、塑料凳、干伞、旧挂历纸、瓷杯壁或雨后夜风），绝不越界读取不存在的索引，不出现解释性旁白。

### 玩家选择

触物后，桌上出现极简动作胶囊，最多三项。选项按路线动态生成，不使用心理标签。

#### Chen route / 陈阿婆

```text
ROUTE = chen
TARGET = 陈阿婆
```

画面：门缝里的楼道灯光先变淡，再稳住。  
声音：门内隐约传来蒜袋塑料摩擦声。

选项：

- 去敲门
- 先不敲
- 只听一会儿

#### Zhen route / 阿珍

```text
ROUTE = zhen
TARGET = 阿珍
```

画面：楼下雨棚的灯还亮着，塑料凳从视线边缘露出半边。  
声音：海绵包住的风铃与夜风轻轻相触。

选项：

- 下楼去
- 明早再说
- 看看就好

#### Zhou route / 周叔

```text
ROUTE = zhou
TARGET = 周叔
```

画面：阳台分界处，花盆的影子停得很稳。  
声音：风把纸条一角吹起，没有话语。

选项：

- 去阳台
- 先不动
- 收纸条

#### Qiao route / 乔乔

```text
ROUTE = qiao
TARGET = 乔乔
```

画面：楼下电梯口的光缓缓亮起。  
声音：婴儿车轮停了一下，又继续前进。

选项：

- 陪到楼下
- 留份热饭
- 今天不出门

#### Gu route / 小顾

```text
ROUTE = gu
TARGET = 小顾
```

画面：晚霞照片的边缘从手机屏幕上反光。  
声音：远处有很轻的街道声，无催促提示音。

选项：

- 拍晚霞
- 先不上楼
- 关手机

#### Self route / 明早的自己

```text
ROUTE = self
TARGET = 明早的自己
```

画面：热水壶旁有一只空杯，桌面一侧空出一块干净位置。  
声音：水底剩下最后一点细响。

选项：

- 给自己留
- 先睡觉
- 留一盏灯

### 家庭安全边界

```text
IF family_boundary_locked == true:
    HIDE all parent-contact targets
    HIDE all home-return targets
    HIDE all reconciliation targets
```

若玩家继续停留，画面只保留灯、桌、物件与可承受关系。系统不解释原因。

### 字幕（仅报钟点，不复述画面）

```text
A4_S01：22:14。
```

### 离开条件（明确区分主动路径与静默留屋路径）

```text
ACTIVE_CHOICES = {"去敲门", "下楼去", "去阳台", "陪到楼下", "留份热饭", "拍晚霞", "给自己留"}
QUIET_CHOICES  = {"先不敲", "只听一会儿", "明早再说", "看看就好", "先不动", "收纸条", "今天不出门", "先不上楼", "关手机", "先睡觉", "留一盏灯"}

IF choice IN ACTIVE_CHOICES:
    gesture_mode = "active"
    GOTO A4_SMALL_GESTURE[route].active
ELSE:
    gesture_mode = "quiet"
    GOTO A4_SMALL_GESTURE[route].quiet
```

---

# A4_SMALL_GESTURE

## 场景

老小区出租屋门内与楼宇之间形成连续空间：书桌 → 门边 → 楼道 / 阳台 / 雨棚 / 电梯口（无独立客厅）。

- **静默分支规则（`gesture_mode == "quiet"`）**：玩家在 `A4_REMEMBER_SOMEONE` 选择拒绝/不出门/先歇着时，**绝不执行敲门、下楼、挪花盆、送电梯、发照片或倒水动作**。场景留在屋里/窗边，给 3.0 s 安静夜风或门外远声，写入 `gesture_done = false`、`gesture_kind = "quiet_rest"`，随后自然进入 `A4_VOICE_OR_FOLD`。
- **主动分支规则（`gesture_mode == "active"`）**：下述各路线**先给选项再执行对应物理后果**，每项选项都有真实不同的物证与手账写入。

---

## Chen route — 借两瓣蒜（`chen_apo` · `Voice_Close`）

### 静默分支（若上场选 `先不敲` / `只听一会儿`）

玩家停在出租屋门内，没有敲门。门缝里楼道灯灭了又静下来。留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_listen_door"`，不新增借蒜物证，直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `去敲门`）

### 0

**玩家轻叩门三下。** 手指停在木门边，门内有一阵很轻的塑料袋声。  
时间：0.8 秒。镜头：门外手部特写。

### 1

陈阿婆开门，门缝留一掌宽。手里提着那袋蒜，蒜皮已经拨开一点。

**陈阿婆（`chen_apo` · `Voice_Close`）**  
- `A4_S02`：“谁啊？”  
- `A4_S03`：“蒜还没坏。”

### 2

玩家端起空小碗，先开口说清来意：

**玩家（开口）**  
- `A4_S04`：“我来借两瓣蒜。”

### 3

陈阿婆把两瓣蒜放进碗里，动作慢而稳。

**陈阿婆（`chen_apo` · `Voice_Close`）**  
- `A4_S05`：“就两瓣？够不够？”

### 4 · 界面（先选再收尾）

选项：

- 谢谢阿婆
- 再多一瓣
- 先回去了

### 5 · 分支后果

- 选 `谢谢阿婆` / `再多一瓣`：陈阿婆再添一瓣，说 `A4_S06`：“明早烧面，多放一瓣。” 写入 `gesture_done = true`、`gesture_kind = "borrow_garlic"`，`keepsake_items.append("小碗与两瓣蒜")`。
- 选 `先回去了`：陈阿婆轻轻合上门，只留门缝一条光。写入 `gesture_done = true`、`gesture_kind = "borrow_garlic_brief"`，`keepsake_items.append("小碗与两瓣蒜")`。
- 动作后强制留白 2.5 s。

---

## Zhen route — 扶凳与海绵风铃（`azhen` · `Voice_Close`）

### 静默分支（若上场选 `明早再说` / `看看就好`）

玩家隔着窗看了眼楼下雨棚的暖灯，没下楼。雨声轻下来，留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_watch_awning"`，直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `下楼去`）

### 0–3

雨棚下塑料凳滑到灯柱边，风铃上**裹着的洗碗海绵**松了一角（严格衔接 Act II `chime_sponge`）。玩家扶正红塑料凳，把松开的**海绵边**重新勒紧掖好。

### 4

阿珍从摊位后抬头，又继续理纸箱。

**阿珍（`azhen` · `Voice_Close`）**  
- `A4_S07`：“凳子别坐湿的。”  
- `A4_S08`：“明早甜的？”

### 5 · 界面（3 字自然口语，先选再定明早）

选项：

- 要甜的
- 要咸的
- 都行吧

### 6 · 结果

按所选记录 `morning_taste ∈ {sweet, savory, either}`，`gesture_done = true`，`gesture_kind = "stool_windchime"`，`keepsake_items.append("包好海绵的风铃")`。动作后留白 2.5 s。

---

## Zhou route — 垫稳花盆（`zhoushu` · 无对白物件戏）

### 静默分支（若上场选 `先不动` / `收纸条`）

玩家留在屋里，把旧纸条平放桌角或不动阳台门。夜风留在窗外，留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_balcony_keep"`，直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `去阳台`）

### 0–2

阳台分界处陶盆偏了两指。玩家把花盆往里挪稳，把折好的旧挂历纸垫进盆底一角。

### 3 · 界面（先决定纸条去向，再执行安放）

选项：

- 不署名
- 写名字
- 带回去

### 4 · 分支后果

- 选 `不署名` / `写名字`：玩家在纸条写下 `A4_S09`（纸面 `PROP_NOTE`）：“风小了，谢谢。”压在花盆边，`gesture_done = true`，`gesture_kind = "flowerpot_note"`，`keepsake_items.append("阳台纸条")`。
- 选 `带回去`：花盆已垫稳，纸条收回屋里桌角，`gesture_done = true`，`gesture_kind = "flowerpot_no_note"`，`keepsake_items.append("垫稳的花盆")`。
- 动作后留白 2.5 s。

---

## Qiao route — 陪到电梯口与门边热饭（`qiaoqiao` · `Voice_Close`）

### 静默分支（若上场选 `今天不出门`）

玩家留在出租屋里，听见楼下电梯轻轻上行又归静。留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_rest_room"`，直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `陪到楼下` / `留份热饭`）

### 0–3

电梯口，乔乔一手抱孩子，一手折婴儿车。玩家扶住婴儿车推进电梯。门快合上时，玩家**开口**（非内心）：

**玩家（开口）**  
- `A4_S10`：“我今天只能陪到这里。”

### 4

电梯上行前，乔乔轻点头：

**乔乔（`qiaoqiao` · `Voice_Close`）**  
- `A4_S11`：“好，明早碗我放你门口。”（衔接 Act III 的粗瓷碗）

### 5 · 界面（回屋装好热饭送到乔乔家门口前，先选便签）

选项：

- 明天下午
- 先这样
- 不留字

### 6 · 分支后果

玩家回屋把热饭装进保温饭盒，送到**乔乔家门边**放下：
- 选 `明天下午` / `先这样`：盒上贴纸面便签 `A4_S12`（`PROP_NOTE`）：“热饭放你门口了。”
- 选 `不留字`：只放保温饭盒，不贴纸条。
写入 `gesture_done = true`，`gesture_kind = "walk_boundary_meal"`，`keepsake_items.append("留给乔乔的饭盒")`。动作后留白 2.5 s。

---

## Gu route — 晚霞照（`xiaogu` · 零催促消息）

### 静默分支（若上场选 `先不上楼` / `关手机`）

玩家把手机屏幕按灭扣回桌边，只看了一会儿窗外渐暗的楼灯，不拍照、不发消息。留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_phone_off"`，直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `拍晚霞`）

### 0–2

手机镜头对准窗外未散尽的橙云，快门轻响一声。照片停在预览页，**尚未发送**。

### 3 · 界面（先选发不发、配不配字，再执行）

选项：

- 配一句话
- 只发照片
- 先不发

### 4 · 分支后果

- 选 `配一句话`：发出晚霞照并附 `A4_S13`（`PROP_NOTE`）：“刚拍的，不用急着回。” 写入 `gesture_done = true`，`gesture_kind = "sunset_photo_text"`，`keepsake_items.append("晚霞照片")`。
- 选 `只发照片`：只发无字照片，`gesture_done = true`，`gesture_kind = "sunset_photo_only"`，`keepsake_items.append("晚霞照片")`。
- 选 `先不发`：把照片留在本地相册，收起手机，`gesture_done = false`，`gesture_kind = "sunset_kept_local"`，`keepsake_items.append("晚霞照片")`。
- 动作后留白 2.5 s。

---

## Self route — 温水与微灯（明早的自己）

### 静默分支（若上场选 `先睡觉` / `留一盏灯`）

玩家不再烧水，只把桌角小灯留亮或关灯歇下。房间安静，留白 3.0 s。  
结果：`gesture_done = false`，`gesture_kind = "quiet_lamp_sleep"`，写入 `keepsake_items.append("桌角微灯")`（仅选留灯时），直接进 `A4_VOICE_OR_FOLD`。

### 主动分支（仅上场选 `给自己留`）

### 0–1

桌上空杯旁是还温着的水壶。先选今晚怎么安放这杯水与微灯：

### 2 · 界面（3 字自然口语，先选再动作）

选项：

- 先留着
- 先喝掉
- 关灯吧

### 3 · 分支后果

- 选 `先留着`：倒一杯温水放在晨光将落下的桌边，点亮低光圈微灯，留白 2.5 s，`gesture_done = true`，`gesture_kind = "water_lamp"`，`keepsake_items.append("温水与微灯")`。
- 选 `先喝掉`：捧杯喝完温水再把杯子放正，`gesture_done = true`，`gesture_kind = "drink_warm_water"`，`keepsake_items.append("温热的空杯")`。
- 选 `关灯吧`：倒好温水后按灭小灯留给明早，`gesture_done = true`，`gesture_kind = "water_dark_rest"`，`keepsake_items.append("桌边温水")`。

---

# A4_VOICE_OR_FOLD

## 场景

周日 22:31。桌上有一张可折叠的纸、手机与一枚生活印章。台灯偏暖。

## 入口条件

```text
FROM A4_SMALL_GESTURE
SET voice_mode = "silence"  # 合法默认枚举，绝不置 null
```

## 界面（先选模式，四种模式严格对应枚举 `{mic, click, fold, silence}`）

选项（最多 3 枚胶囊；无麦设备自动将“轻说一句”替换为长按 1.2s 等效）：

- 轻说一句（`voice_mode = "mic"`，需 `microphone_enabled == true` 且非静音，或长按等效）
- 点一句（`voice_mode = "click"`）
- 不说话（展开两种静默：折纸盖印 `voice_mode = "fold"` / 直接合眼留白 `voice_mode = "silence"`）

### 玩家可选实话短句（按路线锚定真实关系，零无依据泛化告白）

| `route` | 玩家（麦克风 / 点击）默认落地短句 | 字幕 ID |
|---|---|---|
| `chen` | 蒜我收下了，明早烧面。 | `A4_S14` |
| `zhen` | 凳子摆好了，明早见。 | `A4_S15` |
| `zhou` | 风小了，谢谢你。 | `A4_S16` |
| `qiao` | 热饭在门口，先趁热吃。 | `A4_S17` |
| `gu` | 刚拍到晚霞，不用急着回。 | `A4_S18` |
| `self` | 今晚先睡，给明早留杯温水。 | `A4_S19` |

通用极短句候选（全部 ≤ 5 字）：`我收到了。`（`A4_S20`）、`谢谢你。`（`A4_S21`）、`明天见。`（`A4_S22`）、`先睡。`（`A4_S23`）。

### 结果

```text
IF voice_mode == "mic":
    player_selected_short_phrase = chosen_phrase
    keepsake_items.append("很短的语音")
ELIF voice_mode == "click":
    player_selected_short_phrase = chosen_phrase
    keepsake_items.append("短句便签")
ELIF voice_mode == "fold":
    player_selected_short_phrase = route_default_carryout[route]
    keepsake_items.append("折纸印章")
ELSE:  # voice_mode == "silence"
    player_selected_short_phrase = route_default_carryout[route]
    # 纯沉默不强行添加折纸印章，保持桌面原样
```

---

# A4_FINALE_KEEPSAKE

## 入口条件

```text
FROM A4_VOICE_OR_FOLD
```

## 22 秒安静匹配剪辑

镜头回到同一张书桌。三个画面依序出现，无字幕，只有真实环境音与晨光渐亮：
1. **0–7 秒**：冷杯 → 温水热气。
2. **7–14 秒**：雨窗 → 推开的周一晨光窗。
3. **14–22 秒**：空桌 → 按 `keepsake_items` 实际内容逐一显影（涵盖本局真实获得的任意组合：小碗与两瓣蒜 / 包好海绵的风铃 / 阳台纸条 / 留给乔乔的饭盒 / 晚霞照片 / 温水与微灯 / 很短的语音 / 短句便签 / 折纸印章；若 `len(keepsake_items) == 0`，只留晨光与空瓷杯，完全完整）。

---

## 实事手账《这个周末留下的事》

手账只回放 3–5 件**严格由本局实际 flag 触发的真实动作**，无成绩、无性格标签。`family_boundary_locked == true` 时硬过滤一切家庭语音与家庭词，严禁出现“回家”：

```text
条目（每条绑定唯一真实 flag，按实际触发顺序显示）：
- [flag: voice_preview_only && !is_family_voice] 你把语音留到了现在。
- [flag: voice_listened && !is_family_voice]     你把那条语音听完了。
- [flag: voice_flipped]                          你把手机扣在了桌上。
- [flag: paper_pushed_aside]                     你把没改完的纸推开了。
- [flag: ate_hot_meal]                           今晚先吃了一口热的。
- [flag: saved_for_tomorrow]                     你给明早留了一份。
- [flag: door_item_taken_in]                     门边那份余温拿进屋了。
- [flag: door_item_left]                         你把门边的东西先搁着。
- [flag: gesture_borrow_garlic]                  你端着小碗去借了两瓣蒜。
- [flag: gesture_stool_windchime]                你扶正了凳子，包好了风铃。
- [flag: gesture_flowerpot_note]                 你把阳台花盆垫稳了。
- [flag: gesture_walk_boundary_meal]             你陪到了电梯口，留了热饭。
- [flag: gesture_sunset_photo]                   你拍下了楼边的晚霞。
- [flag: gesture_water_lamp]                     你给明早倒了温水，留了灯。
- [flag: gesture_quiet_rest]                     今晚你把门关好，先歇下了。
- [flag: a4_folded_seal]                         你把那张纸折好，盖了印。
```

手账显示为一张干净的纸面，支持玩家随时原子抹去任意一条并同步回滚对应桌面物件。

## 两个平权出口

终幕提供两个并列、同样完整的出口：

- 留在这里：玩家留在温暖房间自由回望。
- 带走一句：仅复制玩家自选的极短句到剪贴板，零广告、零水印。

### 留在这里

玩家回到桌边，可以继续触碰本局留下的物件，重新听回声。手账可以再次展开，没有倒计时。

### 带走一句

```text
COPY player_selected_short_phrase
```

剪贴板内容只含玩家自选的极短句，无手账、无广告、无水印、无游戏宣传。系统不自动发送。

### 界面

选项：

- 留在这里
- 带走一句

## 结束

清晨的窗开着，晨光沿桌面流动。小红光停在纪念物旁，渐渐变淡，但不清灭。玩家可以自由停留，或选择退出。

**终幕字幕**  
“这个周末留下的事。”

**结束字幕**  
“给明天留一份。”

---

## 附录：全部字幕与胶囊长度核验（均单行且 ≤ 22 字 / 胶囊 3–8 字）

| ID | 文本 | 字符数（含标点） | 说话者 / 模式 |
|---|---|---:|---|
| `A4_S01` | 22:14。 | 6 | 钟点 |
| `A4_S02` | 谁啊？ | 3 | `chen_apo`（`Voice_Close`） |
| `A4_S03` | 蒜还没坏。 | 5 | `chen_apo`（`Voice_Close`） |
| `A4_S04` | 我来借两瓣蒜。 | 7 | 玩家（开口） |
| `A4_S05` | 就两瓣？够不够？ | 8 | `chen_apo`（`Voice_Close`） |
| `A4_S06` | 明早烧面，多放一瓣。 | 10 | `chen_apo`（`Voice_Close`） |
| `A4_S07` | 凳子别坐湿的。 | 7 | `azhen`（`Voice_Close`） |
| `A4_S08` | 明早甜的？ | 5 | `azhen`（`Voice_Close`） |
| `A4_S09` | 风小了，谢谢。 | 7 | 纸面（`PROP_NOTE`） |
| `A4_S10` | 我今天只能陪到这里。 | 10 | 玩家（开口） |
| `A4_S11` | 好，明早碗我放你门口。 | 11 | `qiaoqiao`（`Voice_Close`） |
| `A4_S12` | 热饭放你门口了。 | 8 | 纸面（`PROP_NOTE`） |
| `A4_S13` | 刚拍的，不用急着回。 | 10 | 纸面（`PROP_NOTE`） |
| `A4_S14` | 蒜我收下了，明早烧面。 | 11 | 玩家（麦克风/点击） |
| `A4_S15` | 凳子摆好了，明早见。 | 10 | 玩家（麦克风/点击） |
| `A4_S16` | 风小了，谢谢你。 | 8 | 玩家（麦克风/点击） |
| `A4_S17` | 热饭在门口，先趁热吃。 | 11 | 玩家（麦克风/点击） |
| `A4_S18` | 刚拍到晚霞，不用急着回。 | 12 | 玩家（麦克风/点击） |
| `A4_S19` | 今晚先睡，给明早留杯温水。 | 13 | 玩家（麦克风/点击） |
| `A4_S20` | 我收到了。 | 5 | 玩家（通用短句） |
| `A4_S21` | 谢谢你。 | 4 | 玩家（通用短句） |
| `A4_S22` | 明天见。 | 4 | 玩家（通用短句） |
| `A4_S23` | 先睡。 | 3 | 玩家（通用短句） |
| `A4_S24` | 这个周末留下的事。 | 9 | 终幕手账 |
| `A4_S25` | 给明天留一份。 | 7 | 终幕收尾 |

### 全部胶囊（全部 3–8 字）

```text
去敲门 / 先不敲 / 只听一会儿    — 3–5
下楼去 / 明早再说 / 看看就好    — 3–5
去阳台 / 先不动 / 收纸条        — 3–4
陪到楼下 / 留份热饭 / 今天不出门 — 4–6
拍晚霞 / 先不上楼 / 关手机      — 3–4
给自己留 / 先睡觉 / 留一盏灯    — 4–5
谢谢阿婆 / 再多一瓣 / 先回去了  — 4
要甜的 / 要咸的 / 都行吧        — 3
不署名 / 写名字 / 带回去        — 3
明天下午 / 先这样 / 不留字      — 3–4
配一句话 / 只发照片 / 先不发    — 3–4
先留着 / 先喝掉 / 关灯吧        — 3
轻说一句 / 点一句 / 不说话      — 3–4
留在这里 / 带走一句             — 4
```

---

## 附录：家庭边界处理与沉默账

- 若 `family_boundary_locked=true`，终幕与手账零命中：`父母、回家、和解、原谅、家里、打电话、他们其实`。
- 关键动作后默认留白 **2.5–4.0 秒**（22s 安静匹配剪辑全程无字），对齐 Act I–III 节奏标准。

### 场次拍数总表

| 场次 | 拍数 | 说明 |
|---|---:|---|
| `A4_REMEMBER_SOMEONE` | 4 | 入镜呼吸 + 0..N 触物/空杯回声 + 主动/静默选择 |
| `A4_SMALL_GESTURE` | 6 | 当前路线主动分支或真实留屋静默分支（互不强行覆盖） |
| `A4_VOICE_OR_FOLD` | 4 | 4 模式（`mic / click / fold / silence`）+ 路线落地短句 |
| `A4_FINALE_KEEPSAKE` | 5 | 22s 匹配剪辑 + 实事手账 + 平权双出口 |
| **单局合计** | **19** | 六条路线与静默变体附着，无死路 |

**文件路径**：`/home/dianrobot/pkson/docs/reboot_v9/scripts/04_act4_love_others_finale.md`  
**单局拍数**：**19**
