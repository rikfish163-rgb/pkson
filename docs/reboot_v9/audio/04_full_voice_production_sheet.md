# 04 · 全量真人配音与声景生产单（532-Voice Production & Soundscape Sheet）

> **状态**：Stage 1B 生产合同，可直接移交 Stage 2 实现  
> **数据真相源**：`docs/reboot_v9/audio/voice_cast_index.json`（532 条全量核验）与 `assets/audio/voices/manifest.json`  
> **适用引擎**：Godot 4.8.stable  
> **所有 WAV 路径均与 `voice_cast_index.json` 的 `rel_path` 逐字一致；路径相对仓库根目录 `/home/dianrobot/pkson/`。**

## 0. 生产硬约束与定量摘要

1. **全库事实**：532 / 532 个 WAV 已验证存在、24 kHz / 16-bit PCM / mono、0 断链、0 静音、0 削波；其中 `S_hero=306`、`A_clean=133`、`B_ambient=93`。
2. **前景角色锁定**：本表列出 11 个指定角色，拆成 **14 个具体声线分支**（粤语长辈、楼道回声、家里克制语音各拆为两个不可混用的分支），每个分支绑定 **1 条唯一主用参考 WAV**，共 **14 条**。同一具体人物只用一个参考音色；绝不在一条人物线上混用两个不同口音或性别的参考。
3. **零跨角色复用**：14 条前景参考 WAV 全部互不相同，且与下方 35 条环境人声床 **0 重叠**。
4. **环境人声床**：精选 **35 条**已验证真人 WAV，`01_child` 至 `07_cantonese` **每个文件夹恰好 5 条**；它们只作不可依赖字幕的画外生活底噪，不作为剧情关键信息载体。
5. **运行时资产**：`game/assets/audio/voices/` 只放 OGG Vorbis 与 JSON 清单，不把 24 kHz 原始 WAV 放进 `res://`。原始 WAV 留在仓库根目录 `assets/audio/voices/`。
6. **家庭边界锁**：`family_boundary_locked == true` 时，`家里克制语音`（女声/男声）从 Act III/IV 的暖源与劝和候选集中排除；不得生成替父母解释、催打电话或原生家庭和解的台词。该规则由结构化 manifest 字段和运行时路由执行，不做脆弱的中文关键词过滤。
7. **真实多龄声学**：零样本 TTS 只负责生成新台词；禁止把 532 条音频压成单一“旁白音”，禁止用大幅变调伪造年龄或性别。年龄与口音来自已核验的不同说话人。

## 1. Character Voice Cast Table

### 1.1 角色到具体声线分支的映射

| 指定角色 | 具体声线分支数 | 本表分支 ID |
| :--- | ---: | :--- |
| 陈阿婆（72 岁） | 1 | `chen_apo` |
| 热粥铺阿珍（45 岁） | 1 | `azhen` |
| 隔壁周叔（58 岁） | 1 | `zhoushu` |
| 同学小顾（26 岁） | 1 | `xiaogu` |
| 新手妈妈乔乔（31 岁） | 1 | `qiaoqiao` |
| 陪诊彭哥（36 岁） | 1 | `pengge` |
| 便利店员（22 岁） | 1 | `convenience_clerk` |
| 深夜电台主持 | 1 | `night_radio_host` |
| 粤语街坊长辈 | 2（阿婆 / 阿叔） | `cantonese_auntie` / `cantonese_uncle` |
| 儿童/少年楼道回声 | 2（儿童 / 少年） | `child_corridor` / `teen_corridor` |
| 家里克制语音 | 2（女声 / 男声） | `home_voice_f` / `home_voice_m` |

### 1.2 唯一锁定参考 WAV 表（14 条，0 跨角色重叠）

> 表中的 `参考文本` 必须逐字作为零样本参考的 prompt；不得改写、翻译或换成自写台词。`声学身份` 来自 `voice_cast_index.json`，包含 manifest 的年龄标签、性别、地区、F0、SNR、时长和语速。

| 分支 ID | 角色 / 具体分支 | 唯一锁定参考 WAV | 声学身份（index 实测） | 参考文本（逐字 prompt） | 演绎锁定 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `chen_apo` | 陈阿婆（约 72 岁） | `assets/audio/voices/06_elderly/elderly_female_002.wav` | 70–79 岁 / female / 台湾国语；F0 196.7 Hz；SNR 106.0 dB；5.45 s；4.30 cps | `早已知道必有相似之處。早已知道必有相似之處。` | 慢半拍、句尾留人等接话；不把关心说成道理；不卖苍老。 |
| `azhen` | 热粥铺阿珍（约 45 岁） | `assets/audio/voices/05_middle_aged/middle_female_020.wav` | 40–49 岁 / female / 台湾国语；F0 216.2 Hz；SNR 104.4 dB；3.28 s；3.94 cps | `把十四歲的少年演繹的很好` | 灶台边的利落和熟客感；先给热饭，再给一句短话；不端庄朗读。 |
| `zhoushu` | 隔壁周叔（约 58 岁） | `assets/audio/voices/05_middle_aged/middle_male_038.wav` | 50–59 岁 / male / 普通话（山西省）；F0 147.2 Hz；SNR 111.2 dB；3.72 s；4.14 cps | `黄光山玄德古寺的历史年代为宋代。` | 清朗、简短、就事论事；不用“父辈权威”压人，不絮叨。 |
| `xiaogu` | 同学小顾（约 26 岁） | `assets/audio/voices/04_adult/adult_male_027.wav` | 26–40 岁 / male / 北方普通话；F0 149.1 Hz；SNR 68.2 dB；4.85 s；4.53 cps | `当时还上初一的吕秀芝获得了一千五百米第三名。` | 同龄朋友的试探和停顿；不扮演导师，不说“我懂你”。 |
| `qiaoqiao` | 新手妈妈乔乔（约 31 岁） | `assets/audio/voices/04_adult/adult_female_008.wav` | 29–39 岁 / female / 台湾国语；F0 181.8 Hz；SNR 68.9 dB；3.81 s；3.81 cps | `在我感覺起來非常準確的時間` | 疲惫但把事情说清楚；不苦情、不“伟大母亲”腔；允许轻微喘息。 |
| `pengge` | 陪诊彭哥（约 36 岁） | `assets/audio/voices/04_adult/adult_male_011.wav` | 29–39 岁 / male / 普通话（辽宁省）；F0 112.7 Hz；SNR 77.6 dB；6.41 s；4.46 cps | `远至路易斯安那州东部的部分地区都受到了风害的影响。` | 低声、事务感、可靠；不把自己说成救人英雄，不用命令句。 |
| `convenience_clerk` | 便利店员（约 22 岁） | `assets/audio/voices/03_young_adult/young_male_008.wav` | 18–25 岁 / male / 北方普通话；F0 119.7 Hz；SNR 102.1 dB；5.39 s；4.44 cps | `这样我一年的训练量就达到了人家十年的训练量。` | 收银台后的快速低声，利落但不机械；不假热情、不播报。 |
| `night_radio_host` | 深夜电台主持 | `assets/audio/voices/04_adult/adult_male_016.wav` | 29–39 岁 / male / 普通话（重庆市）；F0 121.2 Hz；SNR 60.6 dB；7.24 s；4.73 cps | `南昌铁路运输中级法院是中华人民共和国江西省的铁路运输中级法院。` | 有播音节奏但像导播间随口说；不字正腔圆，不压成“深夜鸡汤”。 |
| `cantonese_auntie` | 粤语街坊长辈—阿婆 | `assets/audio/voices/07_cantonese/yue_female_005.wav` | 60–69 岁 / female / 粤语（香港/广东）；F0 203.4 Hz；SNR 107.3 dB；3.43 s；4.16 cps | `好，我講嘅係中國粵語，係中文` | 自然粤语句法；慢而不拖；不把粤语做成“异域音效”。 |
| `cantonese_uncle` | 粤语街坊长辈—阿叔 | `assets/audio/voices/07_cantonese/yue_male_004.wav` | 50–59 岁 / male / 粤语（香港/广东）；F0 110.6 Hz；SNR 57.4 dB；4.18 s；5.19 cps | `以前香港嗰啲電影同埋電視劇都係粵語字幕` | 低沉、街坊、短句；句尾收得住；不抢玩家台词。 |
| `child_corridor` | 儿童楼道回声 | `assets/audio/voices/01_child/child_male_004.wav` | 7–12 岁 / male / 普通话（江苏省）；F0 255.3 Hz；SNR 72.1 dB；3.70 s；3.38 cps | `曾演出数十部厦语片。` | 远处楼道短句、不卖萌、不尖叫；不承担关键信息。 |
| `teen_corridor` | 少年楼道回声 | `assets/audio/voices/02_teen/teen_male_068.wav` | 13–18 岁 / male / 普通话（内蒙古自治区）；F0 177.1 Hz；SNR 108.4 dB；5.47 s；6.32 cps | `为了保证蛋白质的活性通常需要新鲜制备用于筛选的蛋白质。` | 轻快但压低音量；像隔门或隔层说话，不念作文。 |
| `home_voice_f` | 家里克制语音—女声 | `assets/audio/voices/05_middle_aged/middle_female_013.wav` | 40–49 岁 / female / 台湾国语；F0 205.1 Hz；SNR 78.9 dB；2.92 s；4.03 cps | `負擔家庭照顧的主要角色` | 只传达事实和边界；不劝和、不追问；不替父母解释。 |
| `home_voice_m` | 家里克制语音—男声 | `assets/audio/voices/05_middle_aged/middle_male_036.wav` | 50–59 岁 / male / 台湾国语；F0 145.5 Hz；SNR 63.1 dB；2.59 s；4.57 cps | `再忙，也要陪你一起加班！` | 一句话交代完；不训诫，不把“关心”说成压力。 |

### 1.3 选角锁与禁止项

- **唯一性校验**：以上 14 个 `分支 ID` 各对应 1 个 WAV、1 组声学身份；14 个 WAV 路径全部互异，且没有一条出现在第 2 节的 35 条环境人声床中。
- **禁止混搭**：同一 `分支 ID` 的每条生成台词都必须固定同一参考 WAV、同一口音、同一语速带；不能为了“更温柔”临时换成另一条同年龄音频，否则会变成两个陌生人。
- **禁止大范围变调**：`micro_pitch_variance_semitones = 0.0`；不得用整体加速/变调把少年装成老人或把女声装成男声。生成候选只允许在参考语速的 ±10% 内做整句节奏修正。
- **禁止把原始新闻式 transcript 当剧情台词**：参考文本只用于零样本声纹与韵律锚定；真正可播放台词必须走第 4 节的 Stage 2 剧本、字幕和 QC 流程。
- **家庭边界锁**：`home_voice_f` / `home_voice_m` 在 `family_boundary_locked` 分支中不是 Act III/IV 的暖源；即使声音来自“家里”，也不得输出“给父母打电话”“他们其实也很爱你”或“回去和解”之类的话。

## 2. Ambient Real-Human Multi-Age Voice Bed

### 2.1 选择原则

- **总量**：35 条已验证 WAV；7 个文件夹各 5 条；0 条与前景 14 条参考重复；0 条与 `direct_playable_warm_moments` 的 17 条保留原话重复。
- **用途**：只作 `Voice_Diegetic` 下的远处活人呼吸：邻居、乘客、店里客人、楼道放学声、阳台私语、雨棚下熟客、早餐街和清晨窗外的日常人声。
- **不要伪造对话**：这 35 条的 archive transcript 不是为本游戏写的剧情台词；运行时只作低可懂度、非关键信息的人声层。若一句话必须被听见或被字幕解释，必须使用第 4 节的定制台词，不得用这些 WAV 对口型。
- **反重复**：用 35 条池做“8 条历史不重复同一 ID”的轮询；进入一个场景时从该场景的 5 条中选开头，不连续播放同一说话人；不启用随机大幅变调。

### 2.2 精确选片表（35 条）

#### `01_child`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `child_female_001` | `assets/audio/voices/01_child/child_female_001.wav` | 儿童（约 8–12 岁）/ female / 北方普通话 | 6.19 s / 62.4 dB | `convenience_store` |
| `child_female_002` | `assets/audio/voices/01_child/child_female_002.wav` | 儿童（约 7–12 岁）/ female / 普通话（山东省） | 6.85 s / 63.5 dB | `hallway` |
| `child_male_001` | `assets/audio/voices/01_child/child_male_001.wav` | 儿童（约 7–12 岁）/ male / 台湾国语 | 3.47 s / 46.9 dB | `balcony` |
| `child_male_002` | `assets/audio/voices/01_child/child_male_002.wav` | 儿童（约 7–12 岁）/ male / 普通话（辽宁省） | 7.09 s / 31.4 dB | `awning` |
| `child_male_003` | `assets/audio/voices/01_child/child_male_003.wav` | 儿童（约 7–12 岁）/ male / 普通话（吉林省） | 8.08 s / 51.1 dB | `breakfast_street` |

#### `02_teen`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `teen_female_015` | `assets/audio/voices/02_teen/teen_female_015.wav` | 少年（约 13–18 岁）/ female / 台湾国语 | 2.43 s / 106.0 dB | `hallway` |
| `teen_female_022` | `assets/audio/voices/02_teen/teen_female_022.wav` | 少年（约 13–18 岁）/ female / 台湾国语 | 4.27 s / 87.1 dB | `balcony` |
| `teen_female_024` | `assets/audio/voices/02_teen/teen_female_024.wav` | 少年（约 13–18 岁）/ female / 台湾国语 | 4.54 s / 104.3 dB | `awning` |
| `teen_male_054` | `assets/audio/voices/02_teen/teen_male_054.wav` | 少年（约 13–18 岁）/ male / 普通话（湖南省） | 6.75 s / 70.6 dB | `breakfast_street` |
| `teen_male_058` | `assets/audio/voices/02_teen/teen_male_058.wav` | 少年（约 13–18 岁）/ male / 普通话（河北省） | 5.84 s / 74.5 dB | `morning` |

#### `03_young_adult`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `young_female_025` | `assets/audio/voices/03_young_adult/young_female_025.wav` | 青年（约 18–25 岁）/ female / 北方普通话 | 3.98 s / 93.8 dB | `prologue_bus` |
| `young_female_140` | `assets/audio/voices/03_young_adult/young_female_140.wav` | 青年（约 19–28 岁）/ female / 台湾国语 | 3.91 s / 42.4 dB | `balcony` |
| `young_male_037` | `assets/audio/voices/03_young_adult/young_male_037.wav` | 青年（约 19–28 岁）/ male / 台湾国语 | 2.88 s / 62.7 dB | `awning` |
| `young_male_047` | `assets/audio/voices/03_young_adult/young_male_047.wav` | 青年（约 19–28 岁）/ male / 普通话（福建省） | 2.96 s / 43.5 dB | `breakfast_street` |
| `young_male_056` | `assets/audio/voices/03_young_adult/young_male_056.wav` | 青年（约 18–25 岁）/ male / 北方普通话 | 4.67 s / 76.5 dB | `morning` |

#### `04_adult`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `adult_female_009` | `assets/audio/voices/04_adult/adult_female_009.wav` | 青壮年（约 29–39 岁）/ female / 台湾国语 | 6.17 s / 45.3 dB | `prologue_bus` |
| `adult_female_033` | `assets/audio/voices/04_adult/adult_female_033.wav` | 青壮年（约 29–39 岁）/ female / 台湾国语 | 3.03 s / 35.4 dB | `convenience_store` |
| `adult_male_002` | `assets/audio/voices/04_adult/adult_male_002.wav` | 青壮年（约 29–39 岁）/ male / 台湾国语 | 4.40 s / 68.2 dB | `awning` |
| `adult_male_009` | `assets/audio/voices/04_adult/adult_male_009.wav` | 青壮年（约 29–39 岁）/ male / 台湾国语 | 3.01 s / 52.0 dB | `breakfast_street` |
| `adult_male_028` | `assets/audio/voices/04_adult/adult_male_028.wav` | 青壮年（约 29–39 岁）/ male / 普通话（河北省） | 5.07 s / 69.8 dB | `morning` |

#### `05_middle_aged`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `middle_female_004` | `assets/audio/voices/05_middle_aged/middle_female_004.wav` | 中年（约 40–49 岁）/ female / 台湾国语 | 4.18 s / 55.1 dB | `prologue_bus` |
| `middle_female_022` | `assets/audio/voices/05_middle_aged/middle_female_022.wav` | 中年（约 45–59 岁）/ female / 北方普通话 | 8.29 s / 51.4 dB | `convenience_store` |
| `middle_male_004` | `assets/audio/voices/05_middle_aged/middle_male_004.wav` | 中年（约 40–49 岁）/ male / 台湾国语 | 4.18 s / 45.5 dB | `hallway` |
| `middle_male_009` | `assets/audio/voices/05_middle_aged/middle_male_009.wav` | 中年（约 40–49 岁）/ male / 台湾国语 | 3.52 s / 57.1 dB | `breakfast_street` |
| `middle_male_037` | `assets/audio/voices/05_middle_aged/middle_male_037.wav` | 中年（约 50–59 岁）/ male / 台湾国语 | 2.32 s / 51.1 dB | `morning` |

#### `06_elderly`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `elderly_female_001` | `assets/audio/voices/06_elderly/elderly_female_001.wav` | 老年（约 60–70 岁）/ female / 台湾国语 | 3.25 s / 53.1 dB | `prologue_bus` |
| `elderly_female_005` | `assets/audio/voices/06_elderly/elderly_female_005.wav` | 老年（约 60–75 岁）/ female / 北方普通话 | 6.14 s / 94.2 dB | `convenience_store` |
| `elderly_female_006` | `assets/audio/voices/06_elderly/elderly_female_006.wav` | 老年（约 60–75 岁）/ female / 北方普通话 | 7.28 s / 48.6 dB | `hallway` |
| `elderly_male_001` | `assets/audio/voices/06_elderly/elderly_male_001.wav` | 老年（约 60–69 岁）/ male / 台湾国语 | 2.59 s / 38.4 dB | `balcony` |
| `elderly_male_003` | `assets/audio/voices/06_elderly/elderly_male_003.wav` | 老年（约 60–70 岁）/ male / 中国大陆普通话 | 6.08 s / 46.4 dB | `morning` |

#### `07_cantonese`（5 条）

| ID | 已验证 WAV | 年龄 / 性别 / 地区 | 时长 / SNR | 主要场景 |
| :--- | :--- | :--- | :---: | :--- |
| `yue_female_004` | `assets/audio/voices/07_cantonese/yue_female_004.wav` | 粤语·青年（约 20–29 岁）/ female / 粤语（香港/广东） | 3.65 s / 51.4 dB | `prologue_bus` |
| `yue_female_007` | `assets/audio/voices/07_cantonese/yue_female_007.wav` | 粤语·青年（约 20–29 岁）/ female / 粤语（香港/广东） | 4.94 s / 76.4 dB | `convenience_store` |
| `yue_male_005` | `assets/audio/voices/07_cantonese/yue_male_005.wav` | 粤语·青年（约 20–29 岁）/ male / 粤语（香港/广东） | 5.04 s / 108.8 dB | `hallway` |
| `yue_male_013` | `assets/audio/voices/07_cantonese/yue_male_013.wav` | 粤语·青年（约 20–29 岁）/ male / 粤语（香港/广东） | 3.32 s / 67.5 dB | `balcony` |
| `yue_male_015` | `assets/audio/voices/07_cantonese/yue_male_015.wav` | 粤语·青壮年（约 30–39 岁）/ male / 粤语（香港/广东） | 7.68 s / 47.8 dB | `awning` |

### 2.3 七场声景的精确放置与处理

35 条 WAV 每条只分配一个主场景，七个场景各 5 条；每条在运行时的 OGG 输出路径统一为 `game/assets/audio/voices/diegetic_bed/<age_group>/<voice_id>.ogg`。

| 场景 ID | 5 条床声 | OGG 内烘焙的空间特征 | Godot 3D 放置 | 调度 |
| :--- | :--- | :--- | :--- | :--- |
| `prologue_bus` | `young_female_025`, `adult_female_009`, `middle_female_004`, `elderly_female_001`, `yue_female_004` | LPF 1400 Hz；early-reflection wet 0.18；保持在耳语可懂的边缘 | `Voice_Diegetic`；`unit_size=3.0`，`max_distance=18`，`attenuation_filter_db=-16`，`panning_strength=0.85`；座位/车窗方向不同 | 每次只响 1 条；前一条结束后至少留 8 s；不连续两条同年龄 |
| `convenience_store` | `child_female_001`, `adult_female_033`, `middle_female_022`, `elderly_female_005`, `yue_female_007` | LPF 3200 Hz；early-reflection wet 0.12 | `Voice_Diegetic`；距镜头 5–8 m；`max_distance=16`；收银台/货架声源不同 | 和有底噪、冰柜、热柜门声错开；不字幕 |
| `hallway` | `child_female_002`, `teen_female_015`, `middle_male_004`, `elderly_female_006`, `yue_male_005` | LPF 1450 Hz；early-reflection wet 0.28 | `Voice_Diegetic`；4–6 m 隔门/隔层；若启用 Area3D 混响，`area_mask` 必须显式包含对应 layer（4.8 默认是 0） | 楼梯上/下方向交替；每 12–20 s 最多一条 |
| `balcony` | `child_male_001`, `teen_female_022`, `young_female_140`, `elderly_male_001`, `yue_male_013` | LPF 1100 Hz；early-reflection wet 0.22；像隔窗/隔壁阳台 | `Voice_Diegetic`；8–12 m；`attenuation_filter_db=-20`；侧向 panning | 只在窗边/阳台停留时听见；离开焦点自动降权 |
| `awning` | `child_male_002`, `teen_female_024`, `young_male_037`, `adult_male_002`, `yue_male_015` | LPF 2400 Hz；early-reflection wet 0.16；雨棚下短反射 | `Voice_Diegetic`；6–9 m；锅盖/塑料凳声之后才可插入 | 和阿珍的热粥铺环境音共享 2.5–4.0 s 安静窗时不播放 |
| `breakfast_street` | `child_male_003`, `teen_male_054`, `young_male_047`, `adult_male_009`, `middle_male_009` | LPF 4800 Hz；early-reflection wet 0.10 | `Voice_Diegetic`；10–15 m；街道左右 panning；`attenuation_filter_db=-12` | 先锅盖/勺子，后人声；每 18–30 s 一条；可被路口声打断 |
| `morning` | `teen_male_058`, `young_male_056`, `adult_male_028`, `middle_male_037`, `elderly_male_003` | LPF 2800 Hz；early-reflection wet 0.08；留空气感 | `Voice_Diegetic`；12–18 m；窗内外有明确方向；低位播放 | 保持清晨稀疏；每 20–35 s 一条；不要盖过鸟鸣和远处车流 |

**声景调度硬规则**

- 同一时刻最多 1 条床声；前一条结束后留 `max(8 s, 1.5 × clip_duration)` 的随机间隔（±3 s 抖动）；每 3 分钟有 30%–40% 概率进入 10–20 s 完全无人声的静窗。
- 进入 Act II/III 的 2.5–4.0 s 情绪转折静窗时，`Voice_Diegetic` 的床声整体停 1 拍，只留雨/室温/远处电流；不得用床声填满。
- 35 条床声的“湿声/低通”属于 OGG 资产烘焙；`Voice_Diegetic` 总线不再叠加大混响，避免走廊与窗外声变成大厅。
- 任何床声不得触发 `Voice_Close` 的侧链；只有前景近场语音才会压音乐与环境。

## 3. Godot 4.8 Audio Bus Layout

### 3.1 精确总线树

```text
Master (bus 0)
├─ Music (bus 1)
│  └─ MusicDuck (bus 2)
├─ Ambience (bus 3)
├─ SFX (bus 4)
├─ Voice_Close (bus 5)
├─ Voice_Diegetic (bus 6)
├─ UI (bus 7)
└─ MicCapture (bus 8, mute=true)
```

> `MusicDuck` 是 `Music` 的子发送总线；其余列出的声音总线直接发送到 `Master`。不要恢复旧版的 `BGM`、`Foley`、`VoiceRoom`、`VoiceStreet` 或一个额外 `Voice` 父总线。所有播放器必须明确路由，严禁直连 `Master`。

### 3.2 每条总线的精确配置

| Bus | Send | 基础 dB | Effects | 用途与硬规则 |
| :--- | :--- | ---: | :--- | :--- |
| `Master` | — | `0.0` | `AudioEffectHardLimiter`：ceiling `-1.0 dB`，pre-gain `0.0 dB`，release `100 ms` | 唯一最终输出；真峰值目标 `≤ -1 dBTP`。不要使用已废弃的 `AudioEffectLimiter`。 |
| `Music` | `Master` | `-8.0` | `AudioEffectCompressor`：sidechain=`Voice_Close`，见 3.3 | 承载音乐播放器的父总线；被近场语音侧链压低；不承载音乐渲染本身时保持静音。 |
| `MusicDuck` | `Music` | `0.0` | 无 | 所有音乐播放器都路由到 `MusicDuck`；只用于明确的 2.5–4.0 s 静窗脚本 tween，不承接用户音量滑块。 |
| `Ambience` | `Master` | `-10.0` | `AudioEffectCompressor`：sidechain=`Voice_Close`，见 3.3 | 雨、超市冷柜、室温、锅沸、晨风；不是人声床，不承载 `Voice_Diegetic`。 |
| `SFX` | `Master` | `-2.0` | 无 | 陶瓷、纸、门把、塑料凳、雨棚滴水等触感拟音；高频触发使用 `max_polyphony`。 |
| `Voice_Close` | `Master` | `-1.5` | `AudioEffectHighPassFilter`：cutoff `75 Hz` | 手机语音条、重要近场人物声、玩家可停可重播台词；保留完整暖频谱，不加默认电话带通。它是侧链触发源。 |
| `Voice_Diegetic` | `Master` | `-3.0` | `AudioEffectHighPassFilter`：cutoff `140 Hz`；`AudioEffectCompressor`：sidechain=`Voice_Close`，见 3.3 | 电台、窗外、楼道、雨棚、早餐街、晨窗的远处人声；所有 35 条床声与电台正式声都走这条。 |
| `UI` | `Master` | `-6.0` | 无 | 极轻的按钮、纸页、选择提示；不承载剧情信息。 |
| `MicCapture` | `Master` | `0.0` | `AudioEffectCapture`：`buffer_length=0.25 s`；`mute=true` | 仅接受 `AudioStreamMicrophone`；永久静音防止回授/循环。无用户滑块、永不取消静音、永不把捕获帧写盘或上传。 |

### 3.3 侧链与静窗参数

| 被压低总线 | 侧链源 | `threshold` | `ratio` | `attack_us` | `release_ms` | 预期听感 |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `Music`（其子级 `MusicDuck` 一起被压） | `Voice_Close` | `-28 dB` | `4.0:1` | `800`（0.8 ms） | `420` | 近场语音一开口，音乐在约 6 dB 范围内退半步，句尾自然回升 |
| `Ambience` | `Voice_Close` | `-28 dB` | `2.5:1` | `1200`（1.2 ms） | `650` | 雨/室温退约 4–5 dB，不出现抽吸感 |
| `Voice_Diegetic` | `Voice_Close` | `-30 dB` | `6.0:1` | `1200`（1.2 ms） | `450` | 远处人声让位给近场说话，约让 6–7 dB；电台/床声不会压过语音条 |

- **`MusicDuck` 脚本 duck**：默认 `0 dB`；仅在剧本标记的 `2.5–4.0 s` 情绪静窗中，以 `250 ms` tween 到 `-12 dB`，静窗结束用 `400 ms` 回到 `0 dB`。它不是用户音量，也不替代 `Music` 的侧链压缩。
- **`Voice_Close` 不自我侧链**：只作为 `Music`、`Ambience`、`Voice_Diegetic` 的 key；防止自压与振荡。
- **用户滑块**：0..1 滑块先平方，再用 `AudioServer.set_bus_volume_linear()` 或 `linear_to_db()` 映射；0 时显式 `set_bus_mute(true)`，不要写 `-inf`。Music 滑块只改 `Music` 的基础增益，MusicDuck 保持独立；Voice 滑块同时缩放 `Voice_Close` 与 `Voice_Diegetic` 的基础 dB，但保留两者 1.5 dB 的相对差。
- **4.7+ 空间注意事项**：若 `hallway`/`balcony` 使用 `Area3D` 混响或总线覆盖，`AudioStreamPlayer3D.area_mask` 必须显式设 layer；默认 `0` 时区域效果不会生效。实际场景没有定义 Area 时不要凭猜测硬塞 `area_mask`。
- **Web 注意事项**：Godot Web 默认 Sample 播放会跳过部分总线效果；若 Web 导出要保留压缩/限幅，按 `godot-audio` 的规则把相关播放器设为 Stream 播放类型，或将空间特征烘焙进 OGG；不要假设浏览器会执行总线侧链。

### 3.4 `-24 / -18 LUFS` 精确归一化与验收命令

**分层目标**：

- `Voice_Close` 资产：`-18 LUFS` 积分响度（近距离、优先听清）。
- `Voice_Diegetic` 资产：`-24 LUFS` 积分响度（远场、给前景让位）。
- 最终会话母带：桌面/电视 `-24 LUFS ±2`，移动/掌机 `-18 LUFS ±2`；两者真峰值都须 `≤ -1.0 dBTP`。最终平台目标由代表性 2–5 分钟混音捕获测量和总线增益校准，不靠每条台词各自乱压。

以下命令只删句首/句尾死寂（`start_duration=0`，阈值 `-50 dB`），反转后删句尾；**不会删句内的 0:03 呼吸或自然停顿**。输出为 24 kHz / mono / Vorbis 80 kbps。

**前景近场 `Voice_Close`：`-18 LUFS`**

```bash
ffmpeg -hide_banner -nostdin -y -i "$IN_WAV" \
  -af "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,areverse,silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,areverse,loudnorm=I=-18:TP=-1.5:LRA=7" \
  -ar 24000 -ac 1 -c:a libvorbis -b:a 80k "$OUT_OGG"
```

**远场/人声床 `Voice_Diegetic`：`-24 LUFS`**

```bash
ffmpeg -hide_banner -nostdin -y -i "$IN_WAV" \
  -af "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,areverse,silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,areverse,loudnorm=I=-24:TP=-1.5:LRA=7" \
  -ar 24000 -ac 1 -c:a libvorbis -b:a 80k "$OUT_OGG"
```

**平台混音捕获验收（桌面 `-24`；移动把 `-24` 改为 `-18`）**

```bash
ffmpeg -hide_banner -nostats -i "$CAPTURE_AVI_OR_WAV" \
  -vn -af "ebur128=peak=true:framelog=quiet" -f null -
```

单条 OGG 解码后也要复测：`Integrated loudness` 在目标 ±1.5 LU 内，`True peak` 不高于 `-1.0 dBTP`，0 clipping；不要只相信编码前的 WAV 数字。

## 4. Stage 2 Voice Synthesis & Processing Plan

### 4.1 目录和产品边界

Stage 2 只把运行时需要的 OGG 放进 `game/assets/audio/`：

```text
game/assets/audio/
├─ voices/
│  ├─ foreground/
│  │  ├─ chen_apo/*.ogg
│  │  ├─ azhen/*.ogg
│  │  ├─ zhoushu/*.ogg
│  │  ├─ xiaogu/*.ogg
│  │  ├─ qiaoqiao/*.ogg
│  │  ├─ pengge/*.ogg
│  │  ├─ convenience_clerk/*.ogg
│  │  ├─ night_radio_host/*.ogg
│  │  ├─ cantonese_auntie/*.ogg
│  │  ├─ cantonese_uncle/*.ogg
│  │  ├─ child_corridor/*.ogg
│  │  ├─ teen_corridor/*.ogg
│  │  ├─ home_voice_f/*.ogg
│  │  └─ home_voice_m/*.ogg
│  ├─ diegetic_bed/
│  │  ├─ 01_child/*.ogg
│  │  ├─ 02_teen/*.ogg
│  │  ├─ 03_young_adult/*.ogg
│  │  ├─ 04_adult/*.ogg
│  │  ├─ 05_middle_aged/*.ogg
│  │  ├─ 06_elderly/*.ogg
│  │  └─ 07_cantonese/*.ogg
│  ├─ manifests/
│  │  ├─ voice_cast.json
│  │  ├─ diegetic_bed.json
│  │  └─ foreground_lines.json
│  └─ SOURCES.md
├─ ambience/          # 已有雨/暖室/晨风循环，不在这里重复造人声床
├─ music/
└─ foley/
```

- `foreground/` 每条台词对应一个唯一 `line_id`；`<speaker_branch_id>/<line_id>.ogg` 只属于一个分支，不能跨角色复制。
- `diegetic_bed/` 的 35 个 OGG 文件名保持 `<voice_id>.ogg`，按第 2 节的 `<age_group>/` 分目录；不要用场景目录复制多份，场景归属写在 manifest。
- `manifests/voice_cast.json` 写入 14 条前景锚点、35 条床声及 `sha256`；`foreground_lines.json` 是运行时的唯一语音台词真相源。
- `SOURCES.md` 记录原始 WAV 相对路径、数据集/许可、参考 ID、模型名与版本、seed、prompt、生成日期、输出 OGG、是否经 AI 合成、修改说明和哈希。

### 4.2 零样本合成方案

1. **默认渲染器**：普通话分支使用离线零样本 TTS `IndexTTS2`；粤语分支使用明确声明支持粤语的 `CosyVoice 2` 构建。模型文件名、版本和权重 SHA-256 必须写入每条台词 manifest。
2. **不支持的硬停线**：若当前机器缺少能输出粤语的模型，不得用普通话模型“模仿粤语”，也不得靠变调伪造；把粤语定制台词标为 `BLOCKED_CANTONESE_RENDERER`，改用已核验的现成粤语片段或新真人录音。
3. **每次生成绑定**：
   - `speaker_branch_id`
   - `ref_id` 与第 1 节的唯一 `ref_wav`
   - manifest 中的逐字 `ref_transcript`
   - 目标台词 `text`
   - `seed`（同一 `line_id` 的 3 个候选固定为 `sha256(line_id + speaker_branch_id + take)[:8]`）
   - `target_speech_rate_cps`（取参考 cps 的 ±10% 范围）
   - `emotion_tag`（只允许：`restrained`、`practical`、`tired`、`warm_short`、`amused_light`、`distant`）
4. **候选与验收**：每条台词生成 3 个候选；先删掉发音错、截断、吞字、明显电音、音色漂移的候选，再由 2 名听审（粤语台词至少 1 名粤语听审）盲听选择。听审通过才进入处理链；不要用自动 ASR 单方面判粤语和口音。
5. **多龄声学角色**：一条 `foreground_lines.json` 记录只能绑定一个分支；不允许同一段关键语音在不同周目随机换成别的性别或年龄。需要重录时，保留分支 ID 和参考 WAV，只更换候选 seed。
6. **情绪导演**：
   - `restrained`：句尾略收、少上扬，像说一半停住。
   - `practical`：信息先行，少形容词，停顿在动作之后。
   - `tired`：语速比参考低 5–10%，但不拖长每个字。
   - `warm_short`：只暖在语气，不额外加笑声或叹气。
   - `amused_light`：轻微鼻息或半笑，不演成综艺。
   - `distant`：音量与空间交给播放层，合成本身保持自然干声。
7. **0:03 语音条语法**：指定台词在 `mid_pause_at_sec`（2.7–3.3 s）留 `250–550 ms` 的自然找词/吸气/停顿，供玩家在 0:03 松开暂停；句内停顿保留，句首/句尾死寂才裁掉。不得机械地在每句第 3 秒插静音。

### 4.3 台词、字幕与家庭边界 manifest

`foreground_lines.json` 的每条记录至少包含：

```json
{
  "line_id": "act3_chen_apo_01",
  "speaker_branch_id": "chen_apo",
  "text": "保温桶先放你那儿。",
  "locale": "zh-CN",
  "caption": "保温桶先放你那儿。",
  "intended_bus": "Voice_Close",
  "scene_id": "prologue_home",
  "ref_id": "elderly_female_002",
  "ref_wav": "assets/audio/voices/06_elderly/elderly_female_002.wav",
  "source_type": "synthesized",
  "mid_pause_at_sec": 3.0,
  "warmth_eligible": true,
  "family_boundary_locked": false,
  "output_ogg": "game/assets/audio/voices/foreground/chen_apo/act3_chen_apo_01.ogg"
}
```

- `caption` 默认一行、≤22 个汉字（硬上限 28），只在语音播放时出现；不复述画面已表达的内容，不写“她感到被爱”。粤语可保留粤语原句或显示自然单行意译，二选一，不叠两行。
- `home_voice_f` / `home_voice_m` 的 `warmth_eligible` 在 `family_boundary_locked` 分支必须为 `false`；运行时 `VoiceCastResolver` 在 Act III/IV 暖源查询中直接排除这两个分支，并在 `foreground_lines.json` 的 `source_type` 之外再次按结构化 flag 拦截。禁止把“母亲/父亲”角色池偷偷回填进这条线。
- `source_type` 必须是 `synthesized` 或 `direct_verified`，不得写成模糊的 `tts`；公开生成记录与真人原始录音分开列。

### 4.4 声学处理链与零静音门禁

按以下顺序处理每个合成候选：

1. **保留干声**：原始生成 WAV 留在仓库根目录 `production/audio/voice_masters/<speaker_branch_id>/<line_id>_take*.wav`，不进 `res://`。
2. **去死寂但保呼吸**：只裁掉开头/结尾低于 `-50 dB` 且不承载情绪的死寂；保留内部呼吸、改口、停顿。可用第 3.4 节两次反转的 `silenceremove` 链。
3. **细修边界**：10 ms 淡入、20 ms 淡出；不削掉句尾轻收音。不要全局降噪、不要强压缩、不要默认电话带通；只有明确“旧听筒/免提”设定的变体才使用单独的 `Voice_Diegetic` 版本。
4. **自然度检查**：检查齿音、口水声、吞字、重复字、忽大忽小；发现则退回重生成，不靠修音掩盖。
5. **响度与峰值**：按 3.4 节命令分流：`Voice_Close` 为 `-18 LUFS`，`Voice_Diegetic` 为 `-24 LUFS`；编码前 TP `-1.5 dBTP`，编码后解码复测 TP `≤ -1.0 dBTP`。
6. **零静音拒绝条件**：下列任一成立即拒绝，不得进 `game/`：
   - 时长 `< 0.60 s`；
   - 解码后整体 RMS `< -45 dBFS` 或峰值 `< -30 dBFS`；
   - 语音活动比例 `< 55%`（全句只有喘气/底噪）；
   - 削波样本 > 0，或解码后 TP `> -1.0 dBTP`；
   - 与 `text` 有明显漏字/多字，非指定 `mid_pause_at_sec` 出现 > 1.2 s 的死静；
   - 文件只存在于 manifest 而磁盘不存在，或反向孤儿文件。
7. **OGG 包装**：24 kHz / mono / Vorbis 80 kbps，文件名只用 ASCII `snake_case`；mux 后复测响度、真峰值、时长、路径和可解码性。`game/` 内不留 WAV、`.part`、临时渲染文件。

### 4.5 运行时播放与交互

- 语音条：`AudioStreamPlayer` 走 `Voice_Close`；按住播放、松开暂停、`finished` 可重播；同一条语音重播时间码从暂停点继续。第二次听不触发评分或额外反馈。
- 近场语音开始时 `Voice_Close` 自动驱动 Music/Ambience/Voice_Diegetic 的侧链；不覆盖用户的 Music 滑块。
- 深夜电台主持和 radio weather 口播走 `Voice_Diegetic`；外部环境人声床也走 `Voice_Diegetic`，但前者可带字幕/被剧情依赖，后者不可。
- 可选麦克风只走 `MicCapture`（永远 `mute=true`）；`AudioEffectCapture` 的 0.25 s 缓冲仅在内存里算能量并立即丢弃；不录制、不落盘、不联网。零麦克风触感操作与开麦路径在剧情、字幕和回甘上等价。
- 关键语音均有视觉/触感等价路径；关闭声音或字幕时仍能推进剧情；系统不把声纹、口音或说话能力当作通关门槛。

### 4.6 Stage 2 验证命令与门禁

```bash
# 1) 532 条原始人声只读核验
python3 tools/reboot_v9/catalog_voices.py --verify-only

# 2) Stage 2 Godot 工程存在后，检查总线名与场景/代码中的 bus 引用
godot --headless --path game \
  --script /home/dianrobot/pkson/.agents/skills/godot-audio/assets/check_audio_buses.gd

# 3) 检查项目引用的音频文件是否缺失
python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py game

# 4) 解码任一 OGG，复测响度/真峰值（对 49 条核心资产逐条执行）
ffmpeg -hide_banner -nostats -i "$OGG" \
  -af "ebur128=peak=true:framelog=quiet" -f null -
```

**验收门槛**

- 资产清单：14 条前景参考 + 35 条床声 = 49 条唯一 WAV；0 重复；0 交叉；每个文件夹 5 条；每个场景 5 条。
- 总线清单：正好 9 条（包括 `Master`）；`MicCapture.mute == true`；无播放器直连 `Master`；所有 `bus` 名称在 `default_bus_layout.tres` 中存在。
- 混音：桌面/电视目标 `-24 LUFS ±2`，移动目标 `-18 LUFS ±2`，真峰值不超过 `-1.0 dBTP`；最忙的 2–5 分钟段落没有可听抽吸、盖住语音条或明显削波。
- 交互：语音条可按住停、可暂停、可重播；2.5–4.0 s 静窗留白存在；关闭声音、关闭字幕、麦克风不可用三种情况都能完整通关。
- 真实人声：532 条核验脚本退出码为 0；Stage 2 每条合成台词都能追溯到第 1 节的唯一 `ref_wav` 和第 4.1 节的生成记录。

---

**文件路径**：`/home/dianrobot/pkson/docs/reboot_v9/audio/04_full_voice_production_sheet.md`

**精确声音计数**：全量已验证 WAV **532**（`01_child=7`、`02_teen=96`、`03_young_adult=226`、`04_adult=90`、`05_middle_aged=79`、`06_elderly=9`、`07_cantonese=25`）；本单锁定前景参考 **14 条 / 11 个指定角色 / 14 个声线分支**；环境人声床 **35 条 / 7 个场景各 5 条 / 每文件夹 5 条**；核心选片合计 **49 条唯一 WAV，跨角色重叠 0 条**。`direct_playable_warm_moments` 另有 **17 条**保留实录，其中 **3 条**同时充当本单前景参考（`yue_female_005`、`yue_male_004`、`middle_male_036`），与 35 条床声重叠 **0 条**；若把 49 条核心选片与 17 条保留实录取并集，总计 **63 条唯一 WAV**。
