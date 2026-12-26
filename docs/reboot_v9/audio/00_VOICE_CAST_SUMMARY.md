# 00 · 真实人声资产核验与温暖叙事选角总览（Voice Cast & Audio Architecture Summary）

> **文档归属**：Voice & Audio Lead · Reboot v9.0 Clean-Slate  
> **数据真相源**：[`voice_cast_index.json`](voice_cast_index.json)（由 [`tools/reboot_v9/catalog_voices.py`](../../../tools/reboot_v9/catalog_voices.py) 实测生成）  
> **人声源库**：`assets/audio/voices/`（`manifest.json` 共 532 条真人实录，商用合规 `CC0 1.0` / `Apache-2.0`）  
> **对齐契约**：[`00_EMOTIONAL_ARCHITECTURE.md`](../narrative/00_EMOTIONAL_ARCHITECTURE.md)（Narrative Lead）、[`00_INSTALLED_SKILLS_INDEX.md`](../skills/00_INSTALLED_SKILLS_INDEX.md)（Godot 4.8 Audio Bus 规范）、`sound-designer.md`

---

## 1. 核心转变：告别单条播报，迈向当代中国多龄真人声景

旧版 `unruly_words` 仅内置了 **1 条** 语音素材（`curated_voices/rain_forecast.ogg`）和 1 条邻里模糊拟音，导致角色毫无活人温度。Reboot v9.0 彻底激活本地 **532 条全年龄段（7–79 岁）、多地域（39 种口音标签：北方/南方/25+ 省市普通话、台湾国语、港粤粤语）** 真实人声，采用**三轨融合发声策略**：

1. **零样本真声克隆锚点（Zero-Shot TTS Anchor）**：全部 532 条均带精确文本 `transcript` 与 24 kHz 棚录/极净波形（其中 `S_hero` 级 **306 条**），用于 CosyVoice / F5-TTS / IndexTTS / Fish-Speech 稳定生成各分支定制台词。
2. **开箱即用零合成暖心实录（Direct-Play Warm Moments）**：精选 **17 条** 原话本身即具中国当代生活烟火气的普通话/粤语实录，无需等待 TTS 即可在 Godot 4.8 首日直出活人声景。
3. **空间滤波环境人声床（Spatialized Diegetic Bed）**：以多省市 `日常自然感` 与粤语街巷人声搭配电台带通（`320–2800 Hz`）或窗外/楼道低通（`< 1100–1450 Hz`）滤波 + 轮询防复读，让雨夜便利店、老小区阳台与清晨街道自然呼吸。

---

## 2. 全库 532 条真声实测核验结论（Empirical WAV Verification）

运行 `python3 tools/reboot_v9/catalog_voices.py` 对全部 532 个物理 WAV 文件逐帧解码实测，结果全部通过（退出码 `0`）：

| 核验维度 | 实测结果 | 说明 |
| :--- | :--- | :--- |
| **路径与文件完整性** | **532 / 532 全部存在** | `broken_paths = 0`，`orphan_wavs = 0`，`pool_broken_paths = 0` |
| **音频格式一致性** | **532 / 532 完全一致** | `WAV PCM 16-bit, 24000 Hz, mono`；总大小 **123.57 MB**，总时长 **44.98 分钟** |
| **静音与削波检测** | **0 条静音 / 0 条削波** | 全部峰值 `<= -1.5 dBFS`，响度统一约 `-18.5 dBFS RMS` |
| **波形复测偏差** | 时长最大差 `0.005s`；RMS/Peak 最大差 `0.05 dB` | 自相关基频 F0 复测中位误差仅 **`0.41%`**（最大 `14.97%`），532/532 有效 |
| **信噪比实测范围** | Manifest SNR `21.8 – 111.2 dB`（中位 `55.0 dB`） | 非零帧动态 SNR 复测 `>= 13.4 dB`（中位 `30.6 dB`） |
| **声学分级分布** | `S_hero`: **306** / `A_clean`: **133** / `B_ambient`: **93** | `S_hero` 要求 `SNR >= 50 dB` 且时长 `2.5–7.8s` |
| **跨角色零撞音校验** | **64 名核心角色首推锚点 0 重叠** | 8 大前景角色 `top_picks` 完全互斥，满足 QA G2 零跨角色复用门禁 |
| **既有环境底噪复核** | **6 个 `.ogg` 全部存在** | `assets/audio/ambient/`（雨夜、暖室、晨风循环及纸/灯/瓷 3 条拟音），未改动 |

### 全库年龄、性别、方言与来源分布

- **年龄段（7 组）**：`01_child` **7** ｜ `02_teen` **96** ｜ `03_young_adult` **226** ｜ `04_adult` **90** ｜ `05_middle_aged` **79** ｜ `06_elderly` **9** ｜ `07_cantonese` **25**
- **性别**：女声 **294**（55.3%）｜ 男声 **238**（44.7%）
- **方言/口音大类**：中国大陆普通话 **394** ｜ 台湾国语 **109** ｜ 粤语（香港/广东） **25** ｜ 海外华裔普通话 **4**（共 **39** 种细分地区标签）
- **开源数据集**：`AISHELL-3` **215**（`Apache-2.0`）｜ `Common Voice 21.0 zh-CN` **184**（`CC0 1.0`）｜ `Common Voice 25.0 zh-TW` **108**（`CC0 1.0`）｜ `Common Voice 22.0 yue` **25**（`CC0 1.0`）

---

## 3. 九大温暖叙事选角池与首推锚点（Curated Casting Pools）

全部 9 个规范角色池共覆盖 **263 条** 去重优质真声（`mother_father` 别名同时映射 `mother` 与 `father`），所有路径均经物理存在性核验：

| 角色 ID（`voice_cast_index.json`） | 中文定位 | 池容量（男/女） | S 级 / 地区数 | F0 范围 (Hz) | SNR 范围 (dB) | 精选首推锚点（互斥无重叠，含核验相对路径） |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **`child`** | 儿童（7–12 岁童年回忆/楼下放学声） | **7** (4M / 3F) | 3 / 6 | 199.2–258.1 | 31.4–72.1 | `child_female_001`（北方棚录 62.4dB, `01_child/child_female_001.wav`）；`child_male_004`（江苏舒缓 72.1dB, `01_child/child_male_004.wav`）；`child_female_002`（山东 63.5dB）；`child_male_001`（台湾清脆 46.9dB） |
| **`student`** | 少年与大学生（13–25 岁校园/自习） | **44** (22M / 22F) | 41 / 21 | 96.2–248.7 | 48.0–108.4 | `teen_female_013`（四川柔和 101.5dB, `02_teen/teen_female_013.wav`）；`teen_male_068`（内蒙清亮少年感 108.4dB, `02_teen/teen_male_068.wav`）；`teen_female_022`（台湾柔和 87.1dB）；`teen_male_050`（广东清朗 77.1dB）；`young_male_057`（北方棚录 80.6dB） |
| **`tired_young_worker`** | 疲惫年轻打工人（19–39 岁克制低缓） | **40** (20M / 20F) | 35 / 12 | 87.0–233.0 | 41.2–104.3 | `adult_female_014`（北方温厚棚录 3.81cps 95.2dB, `04_adult/adult_female_014.wav`）；`adult_male_023`（广东稳重 134.8Hz 72.0dB, `04_adult/adult_male_023.wav`）；`adult_female_010`（新疆温厚 68.6dB）；`young_male_008`（北方低沉棚录 119.7Hz 102.1dB） |
| **`gentle_peer`** | 温柔同龄伙伴（19–39 岁深夜托底） | **40** (20M / 20F) | 35 / 13 | 112.7–233.0 | 46.0–104.3 | `adult_female_042`（北方柔和棚录 93.7dB, `04_adult/adult_female_042.wav`）；`young_male_042`（北方清朗棚录 73.5dB, `03_young_adult/young_male_042.wav`）；`young_female_048`（南方柔和棚录 72.5dB）；`adult_male_027`（北方清朗棚录 68.2dB） |
| **`mother`** | 母亲（40–59 岁核心 31 + 29–39 扩展 13） | **44** (0M / 44F) | 36 / 12 | 161.1–269.7 | 39.0–104.4 | `middle_female_020`（40-49 柔和 104.4dB, `05_middle_aged/middle_female_020.wav`）；`middle_female_016`（50-59 舒缓 3.36cps 71.8dB, `05_middle_aged/middle_female_016.wav`）；`middle_female_024`（50-59 舒缓 71.0dB）；`middle_female_005`（北方棚录温厚 59.7dB） |
| **`father`** | 父亲（40–59 岁核心 44 + 29–39 扩展 4） | **48** (48M / 0F) | 29 / 17 | 90.9–179.1 | 39.1–111.2 | `middle_male_024`（福建舒缓醇厚 3.23cps 98.3dB, `05_middle_aged/middle_male_024.wav`）；`middle_male_017`（台湾稳重 80.8dB）；`middle_male_011`（北京稳重 119.1Hz 69.6dB, `05_middle_aged/middle_male_011.wav`）；`middle_male_029`（江苏醇厚 69.0dB） |
| **`warm_neighborhood_elder`** | 温暖街坊长辈（60–79 岁全 9 条 + 50–59 扩展 8） | **17** (5M / 12F) | 11 / 4 | 111.1–260.9 | 38.4–106.0 | `elderly_female_002`（70-79 高龄温和 106.0dB, `06_elderly/elderly_female_002.wav`）；`elderly_male_002`（60-69 沧桑厚重 65.8dB, `06_elderly/elderly_male_002.wav`）；`elderly_female_003`（70-79 舒缓 101.3dB）；`elderly_male_003`（大陆普通话沧桑 46.4dB）；`elderly_female_005`（北方棚录 94.2dB） |
| **`cantonese_elder`** | 粤语长辈与老广街坊（严格年龄分层） | **10** (6M / 4F) | 6 / 1 | 105.3–233.0 | 42.1–107.3 | **核心高龄/中老年**：`yue_female_005`（60-69 岁 107.3dB, `07_cantonese/yue_female_005.wav`）、`yue_male_004`（50-59 岁低沉 57.4dB, `07_cantonese/yue_male_004.wav`）；**中年街坊(40-49)**：`yue_male_014`、`yue_male_011`；**扩展老街坊(30-39)**：`yue_female_001`、`yue_female_003`、`yue_male_010` |
| **`radio_street_ambient`** | 收音机广播 / 便利店 / 街巷环境人声 | **72** (38M / 34F) | 25 / 25 | 87.9–285.7 | 30.9–108.8 | **气象播报(16)**：`teen_female_014`、`middle_female_012`；**粤语茶餐厅烟火(20)**：`yue_female_008`、`yue_male_010`、`yue_female_003`；**多省市日常自然感街巷(36)**：覆盖 25 省市口音（含 `elderly_female_004` 等） |

> **粤语长辈诚实分层说明**：`07_cantonese` 全库 25 条中，标注 60–69 岁为 1 条（`yue_female_005`）、50–59 岁为 1 条（`yue_male_004`）、40–49 岁为 2 条（`yue_male_011`/`014`）、30–39 岁为 6 条。索引 JSON 通过 `sub_role` 严格区分 `core_cantonese_elder_60_69` / `core_cantonese_senior_50_59` / `cantonese_midlife_40_49` / `cantonese_neighborhood_adult_30_39`，确保调用方绝不误将 30 岁街坊混作高龄老人。

---

## 4. 开箱即用零合成暖心实录精选（17 条 Direct-Play Cues）

以下验证通过的真实 WAV 原话即可直接用于首日原型、雨夜电台、老街楼道与厨房烟火场景（完整 17 条见 `voice_cast_index.json` 的 `direct_playable_warm_moments`）：

- **雨夜气象与开场广播**：`teen_female_014`（「更晚可能會有更大的雨勢」，58.3 dB）、`middle_female_012`（「今天台北天氣如何? 會下雨嗎? 下雨機率多少?」，39.0 dB）
- **老广街坊与热饭烟火**：`yue_female_003`（「到時需要幫手就出聲」，56.1 dB）、`yue_female_008`（「但係得你一個未試過我手勢，你今晚一定要試啊」，50.7 dB）、`yue_male_010`（「夜晚嗰餐要等到夜晚黑先至有得食喎！咁早阿媽唔畀食」，67.7 dB）、`yue_female_006`（「噉佢就唔使等我放學返屋企」，42.8 dB）
- **温暖长辈与居家松弛**：`elderly_female_004`（「每個人家裡都有一個負責堆衣服的椅子」，45.5 dB）、`elderly_male_002`（「每天二十分鐘克服拖延症」，65.8 dB）、`yue_male_004`（「以前香港嗰啲電影同埋電視劇都係粵語字幕」，57.4 dB）
- **深夜职场与家人/同辈微光**：`middle_male_036`（「再忙，也要陪你一起加班！」，63.1 dB）、`middle_female_016`（「不要讓任何人阻止你追逐夢想」，71.8 dB）、`young_male_002`（「樓上可以給你們住」，52.1 dB）、`young_male_001`（「每天帶小女兒走路上學」，54.9 dB）、`teen_male_057`（「工作再多也能從容做完」，39.4 dB）

---

## 5. Godot 4.8 混音总线、叙事分支绑定与伦理声学规范

1. **总线树（对齐 `skills-architect` Godot 4.8 标准）**：
   - `Master`（`-1.0 dBTP` 软限幅，桌面 `-24 LUFS` / 移动 `-18 LUFS`，**严禁任何播放器直连 Master**）
   - `Music` → `MusicDuck`（由 `Voice` 侧链压低：`attack_us=800`, `release_ms=420`, `ratio=3.5`）
   - `Voice` → `Voice_Close`（`-18.5 dBFS RMS` 近场对话/电话，触发时将 `Voice_Diegetic` 压低 `-7.5 dB`、`Ambience` 压低 `-4.0 dB`）与 `Voice_Diegetic`（`-25.0 dBFS RMS` 电台/窗外/楼道滤波人声）
   - `Ambience`（`-28.0 dBFS`）｜ `SFX`（`-22.0 dBFS`）｜ `UI`（`-24.0 dBFS`）
   - Godot 4.7+ 注意事项：`AudioStreamPlayer2D/3D.area_mask` 默认为 `0`，使用混响区时须显式配置。
2. **反重复与真声保真**：严禁对真人录音做大幅变调（`micro_pitch_variance_semitones = 0.0`），直接使用 532 人多龄/多地域轮询池（默认 8 句不重复同说话人）。
3. **叙事分流与伦理安全锁绑定（对齐 `00_EMOTIONAL_ARCHITECTURE.md`）**：
   - 6 条轨道（`U` / `W` / `S` / `F-A` / `F-B` / `F-C`）的推荐角色池已写入 `voice_cast_index.json -> narrative_track_casting_map`。
   - **不可逆家庭边界锁不变量**：当 `family_boundary_locked == true`（Track `F-C`）时，Act III/IV 暖源强制排除 `mother` 与 `father` 劝和人声，仅路由至 `warm_neighborhood_elder`、`cantonese_elder`、`gentle_peer` 与清晨 `child`。
   - **关键留白窗口**：Act II/III 情绪转折保留 **2.5–4.0 秒**近乎静止的环境底噪窗口，不强铺煽情钢琴；全流程 **100% 支持无麦平权与静音可通关**。

---

## 6. 复跑与 QA 门禁校验命令

```bash
# 重新生成索引并执行 532 条 WAV 全量波形与路径核验（任一断链/静音/削波/撞音即返回非零）
python3 tools/reboot_v9/catalog_voices.py

# 仅执行只读 QA 校验（不覆盖 JSON，适合 CI / qa-director G2 门禁调用）
python3 tools/reboot_v9/catalog_voices.py --verify-only
```
