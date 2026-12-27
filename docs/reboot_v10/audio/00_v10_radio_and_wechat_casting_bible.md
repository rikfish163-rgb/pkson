# 00 · v10 深夜电台与微信语音选角圣经（Radio & WeChat Casting Bible）

> **文档归属**：Voice & Audio Lead · 《给明天留一份》（*Save Some for Tomorrow*）v10 Living-World Expansion  
> **源库真相源**：`assets/audio/voices/manifest.json`（532 条真人中文/粤语实录，39 地区、7 个年龄/方言分组，0 断链、0 静音、0 削波）  
> **v9 基线清单**：`game/data/audio/{voice_manifest.json,hero_lines_manifest.json,foley_bgm_manifest.json,story_voice_bindings.json}`（110 条实装 OGG，4.757 MiB）  
> **总线与合成合规**：严格遵循 AUD-4 9 总线架构（`Voice_Close` / `Voice_Diegetic` / `Ambience` / `SFX` / `MusicDuck` / `MicCapture(mute=true)`）及全量 `CC0 1.0` / `Apache-2.0` 开源许可与离线 F5-TTS 透明披露。

---

## 1. 全库 532 条真声扩容总账（128+ 实录池 × 39 条 F5-TTS 定制台词）

v10 在完整保留 v9 全部 **110 条实装 OGG**（66 条实录 + 26 条 v9 F5-TTS + 18 条环境/配乐/拟音）的基础上，将真人语音覆盖面扩展至 **128+ 条实录电台/环境碎片** 与 **39 条（36+）离线 F5-TTS 定制角色语音**，实现 5 套 FM 深夜电台与 4 套微信真实对话线程的全龄/粤语沉浸体验：

| 资产层级 | v9 基线数量 | v10 扩容目标 / 实装 | 7 个年龄/方言分组覆盖 | 路由总线与响度标准 |
| :--- | :---: | :---: | :--- | :--- |
| **1. 核心实录（锚点+环境床+直出）** | 66 OGG (`63` 源 WAV) | **66 OGG**（继承零改动） | `01_child(6)`, `02_teen(9)`, `03_young_adult(9)`, `04_adult(9)`, `05_middle_aged(12)`, `06_elderly(8)`, `07_cantonese(13)` | `Voice_Close` (`-18 LUFS`) / `Voice_Diegetic` (`-24 LUFS`) |
| **2. v10 5 频道 FM 电台实录池** | 0 | **80 片段**（`ch1–ch4` 64 条已落盘 + `ch5` 16 条） | `01_child(4)`, `02_teen(12)`, `03_young_adult(17)`, `04_adult(15)`, `05_middle_aged(10)`, `06_elderly(6)`, `07_cantonese(16)` | `Voice_Diegetic` (`-24 LUFS`，电台带通 `320–2800 Hz`) |
| **实录 OGG 合计（去重+扩容）** | **66** | **128+ 条实录 OGG**（v9 66 + ch1–5 电台 80，含 49+ 新增不重复源 WAV，总实装 ≥ 146 实录入口） | **7 / 7 全覆盖** | `24 kHz / mono / Vorbis 80k`、`TP <= -1.0 dBTP` |
| **3. 离线 F5-TTS 定制台词** | 26 OGG | **39 OGG**（v9 26 条 + v10 微信新增 13 条） | **7 / 7 全覆盖**（每条均绑定 14 个唯一开源参考声之一） | `Voice_Close` (`-18 LUFS`) / `Voice_Diegetic` (`-24 LUFS`) |

### 532 源库按年龄分组剩余可用容量（供 Ch5 及后续扩展零撞音抽取）

| 年龄分组 (`assets/audio/voices/`) | 源库总量 | v9 已用唯一 WAV | Ch1–Ch4 已引用 WAV | 未被任何系统占用纯余量 | v10 扩音策略 |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `01_child` | 7 | 6 | 4 *(含 v9 重叠)* | **1** | 严格保护：仅用于 Ch3 童声与 `child_corridor`，严禁跨频道重复 |
| `02_teen` | 96 | 9 | 12 | **75+** | 主力供给 Ch3 青春/放学段与微信同辈群聊 |
| `03_young_adult` | 226 | 9 | 9 | **208+** | 主力供给 Ch1 深夜故事、Ch5 雨夜归途点歌台与打工人自言自语 |
| `04_adult` | 90 | 9 | 7 | **74+** | 主力供给 Ch1/Ch5、陪诊彭哥、新手妈妈乔乔、同学小顾 |
| `05_middle_aged` | 79 | 11 | 10 | **58+** | 主力供给 Ch4 晨光菜场、阿珍、周叔、家里克制语音（受边界锁管制） |
| `06_elderly` | 9 | 8 | 6 *(含 v9 重叠)* | **1** | 严格保护：仅用于 Ch4 长辈电台、陈阿婆、街坊老伯 |
| `07_cantonese` | 25 | 11 | 16 *(含 v9 重叠)* | **5+** | 主力供给 Ch2 粤语旧街夜话（16 条）与老楼邻里群粤语语音 |

---

## 2. 五大 FM 深夜电台频道选角与声学规范（`game/data/v10/radio/`）

所有电台片段统一路由至 **`Voice_Diegetic`**（`-24 LUFS`，带通 `320–2800 Hz` 轻微模拟收音机调频质感，`Host` 导语与听众来电/生活切片分离），且**不触发** `Voice_Close` 侧链，保证与桌面/自由探索环境声柔和共存。

| 频道文件 | 频段与台名 | 主持人 / 音色锚点 | 片段数 | 实测年龄/方言构成 | 声学与氛围定位 |
| :--- | :--- | :--- | :---: | :--- | :--- |
| `channel_01_late_night_stories.json` | **FM 93.4 深夜暖光台** | 林昼（`night_radio_host` / `adult_male_016` 重庆） | **16** | `03_young_adult(9)` + `04_adult(7)` | 23:00–02:00 雨夜加班归途、不讲鸡汤的半句生活切片 |
| `channel_02_cantonese_old_street.json` | **FM 98.2 粤语旧街夜话** | 阿叔/阿婆粤语锚点（`yue_male_004` / `yue_female_005`） | **16** | `07_cantonese(16)` | 骑楼雨棚滴水 + 远景茶室瓷杯轻碰，慢节奏广府人间烟火 |
| `channel_03_youth_and_commute.json` | **FM 88.6 末班车与青春频道** | 少年/青年清亮声线（`02_teen` + `01_child`） | **16** | `02_teen(12)` + `01_child(4)` | 末班地铁耳机余温、放学路与早高峰前的干净轻快声音 |
| `channel_04_elders_morning_market.json` | **FM 103.8 晨光与长辈慢电台** | 温厚长辈声线（`05_middle_aged` + `06_elderly`） | **16** | `05_middle_aged(10)` + `06_elderly(6)` | 清晨菜场、热粥铺与厨房烟火，长辈不催人、不训话的慢声细语 |
| `channel_05_rainy_highway_dispatch.json` | **FM 106.5 雨夜归途与点歌台** *(Seat 029)* | 夜班调度/行车陪伴声线（全新未占用池） | **16** | `03_young_adult(8)` + `04_adult(8)` | 100% 抽取 Ch1–Ch4 未使用的新鲜 `03_young_adult`/`04_adult` 实录，雨夜高架与外环车流陪伴 |

---

## 3. 四大微信（WeChat）对话线程语音包与零撞音绑定（`game/data/v10/phone/`）

全部微信语音条均由 `WeChatVoiceBar` 在 **`Voice_Close`** 总线播放（`-18 LUFS`，支持按住听/松开停/0:03 犹豫停顿标/重播，不叠冗余字幕，自动压低 `Music`/`Ambience`/`Voice_Diegetic`）：

### 3.1 四套线程包语音明细（共 23 条语音条：10 条复用 v9 已核验 OGG + 13 条 v10 新增 F5-TTS）

| 线程包文件 | 包含线程 (`thread_id`) | 语音条数 | 绑定语音 ID (`v10_voice_line_id`) 与来源 | `family_boundary_locked` 策略 |
| :--- | :--- | :---: | :--- | :--- |
| **`wechat_neighbors_community.json`** | `thread_chen_apo`（陈阿婆）<br>`thread_azhen_porridge`（热粥铺·阿珍）<br>`thread_zhoushu_upstairs`（楼上周叔）<br>`thread_old_building_group`（老楼物业/邻里群） | **9** | **100% 复用 v9 已验证 OGG**：`a2_chen_garlic`, `a3_vo_chen`, `a2_azhen_porridge`, `a3_vo_zhen`, `a2_zhou_balcony`, `p0_voice_laozhou`, `a3_vo_zhou`, `a2_cantonese_uncle`, `a3_vo_cantonese_auntie` | `family_boundary_safe: true`（即使边界锁开启也始终可达，提供安全人间暖源） |
| **`wechat_friends_intimacy.json`** | `wc_guning_low_pressure`（顾宁）<br>`wc_qiaoqiao_caregiver`（乔乔）<br>`wc_pengge_dependable`（彭哥）<br>`wc_college_dazi_group`（大学搭子群） | **6** | **6 条 v10 新增 F5-TTS**：`v10_wc_guning_01` (`xiaogu`), `v10_wc_qiaoqiao_01/02` (`qiaoqiao`), `v10_wc_pengge_01` (`pengge`), `v10_wc_dazi_01` (`convenience_clerk` 或 `teen_corridor`), `v10_wc_dazi_02` (`young_female_048` 新同辈锚点) | `family_boundary_safe: true`（纯同辈低压力互助，0 劝和、0 催婚/回家） |
| **`wechat_work_and_self.json`** | `thread_project_late_revision`（方案二组）<br>`thread_file_helper_self`（文件传输助手）<br>`thread_delivery_and_locker`（李师傅外卖）<br>`thread_convenience_store_receipt`（7-11 备忘） | **4** | **4 条 v10 新增 F5-TTS**：`v10_wc_work_zhou_01` (`azhen`/`04_adult` 职场女声锚点), `v10_wc_self_wonton_01` (`qiaoqiao`/自言自语女声), `v10_wc_rider_li_01` (`pengge` 或 `zhoushu`), `v10_wc_store_memo_01` (`young_female_001` 自录备忘) | `family_boundary_safe: true`（工作、自言自语与外卖日常，0 家庭施压） |
| **`wechat_family_and_boundary.json`** | `wechat_mom_clumsy_care`（妈妈 `safe=false`）<br>`wechat_family_group_care`（家里 `safe=false`）<br>`wechat_soy_milk_regulars`（豆浆店常客群 `safe=true`）<br>`wechat_voice_memo_self`（明早语音备忘 `safe=true`） | **4** | **1 条 v9 + 3 条 v10 新增**：`a2_azhen_porridge`（豆浆店常客群）；`v10_wechat_mom_umbrella`（`middle_female_003` 原声/克隆，**`family_boundary_excluded=true`**）；`v10_wechat_dad_enough`（`middle_male_002` 原声/克隆，**`family_boundary_excluded=true`**）；`v10_wechat_self_memo_1`（`young_female_001`） | **硬隔离**：当 `family_boundary_locked == true` 时，`wechat_mom_clumsy_care` 与 `wechat_family_group_care` 及其语音条被 `V10AudioBridge` 与手机 UI **完全隐藏并静默拦截** |

---

## 4. 39 条（36+）离线 F5-TTS 定制台词全量映射表（v9 26 条 + v10 13 条）

- **v9 已落盘并核验（26 条，`game/data/audio/hero_lines_manifest.json`）**：覆盖全部 **14 个角色分支**与 **7 个年龄/方言分组**（`p0_clerk_*` 4 条、`p0_voice_*` 4 条、`a1_night_radio_host` 1 条、`a2_*` 9 条、`a3_vo_*` 8 条；其中 `18` 条引用 `CC0 1.0` 参考声，`8` 条引用 `AISHELL-3 Apache-2.0` 参考声）。
- **v10 微信新增待烘焙清单（13 条，`game/data/audio/v10_hero_lines_manifest.json`）**：全部采用与 v9 相同的离线 `SWivid/F5-TTS` + `Vocos` 管线生成，严禁任何运行时 AI 推理：

| `v10_voice_line_id` | 所属线程 | 绑定角色分支 / 参考源 WAV | 年龄分组 / 许可 | 台词文本（`<= 22` 字） | 边界锁标记 |
| :--- | :--- | :--- | :---: | :--- | :---: |
| `v10_wc_guning_01` | `wc_guning_low_pressure` | `xiaogu` (`adult_male_027.wav`) | `04_adult` / `Apache-2.0` | 路过面包店刚好打折，多拿了两个碱水结 | `safe` |
| `v10_wc_qiaoqiao_01` | `wc_qiaoqiao_caregiver` | `qiaoqiao` (`adult_female_008.wav`) | `04_adult` / `CC0 1.0` | 药盒分装完了，手腕酸得抬不起来 | `safe` |
| `v10_wc_qiaoqiao_02` | `wc_qiaoqiao_caregiver` | `qiaoqiao` (`adult_female_008.wav`) | `04_adult` / `CC0 1.0` | 明天记得带伞，天气预报说降温 | `safe` |
| `v10_wc_pengge_01` | `wc_pengge_dependable` | `pengge` (`adult_male_011.wav`) | `04_adult` / `CC0 1.0` | 我包里刚好有个备用灯泡，顺路带给你 | `safe` |
| `v10_wc_dazi_01` | `wc_college_dazi_group` | `teen_corridor` (`teen_male_068.wav`) | `02_teen` / `CC0 1.0` | 我刚上二号线，先去占个靠窗的桌 | `safe` |
| `v10_wc_dazi_02` | `wc_college_dazi_group` | `dazi_f` (`young_female_048.wav`) | `03_young_adult` / `Apache-2.0` | 走了走了，门口排大队呢 | `safe` |
| `v10_wc_work_zhou_01` | `thread_project_late_revision` | `work_zhou_f` (`adult_female_014.wav`) | `04_adult` / `Apache-2.0` | 大家辛苦，明早九点前给一版 | `safe` |
| `v10_wc_self_wonton_01` | `thread_file_helper_self` | `self_memo_f` (`young_female_001.wav`) | `03_young_adult` / `CC0 1.0` | 明晚别点外卖了，煮馄饨 | `safe` |
| `v10_wc_rider_li_01` | `thread_delivery_and_locker` | `rider_li` (`middle_male_011.wav`) | `05_middle_aged` / `CC0 1.0` | 放二号格了，取件码发你 | `safe` |
| `v10_wc_store_memo_01` | `thread_convenience_store_receipt` | `self_memo_f` (`young_female_001.wav`) | `03_young_adult` / `CC0 1.0` | 豆浆还烫手，正好暖暖手 | `safe` |
| `v10_wechat_self_memo_1` | `wechat_voice_memo_self` | `self_memo_f` (`young_female_001.wav`) | `03_young_adult` / `CC0 1.0` | 明天不用定七点闹钟，八点起就行。 | `safe` |
| `v10_wechat_mom_umbrella` | `wechat_mom_clumsy_care` | `home_mom_v10` (`middle_female_003.wav`) | `05_middle_aged` / `CC0 1.0` | 鞋湿了记得换，别光脚踩地。 | **`family_boundary_excluded`** |
| `v10_wechat_dad_enough` | `wechat_family_group_care` | `home_dad_v10` (`middle_male_002.wav`) | `05_middle_aged` / `CC0 1.0` | 钱够用吗？不够就说一声。 | **`family_boundary_excluded`** |

---

## 5. 五大零撞音与声学红线规则（Zero-Overlap & QA Gate Rules）

1. **同人物唯一声线锁（No Cross-Character Voice Reuse）**：同一个 `speaker_branch_id` 永远只绑定 1 条参考 WAV；绝不把同一条源 WAV 分配给两个不同的有名有姓角色（例如 `elderly_female_002.wav` 专属 `chen_apo`，`yue_female_005.wav` 专属 `cantonese_auntie`）。
2. **电台频道间零重复（Zero Cross-Channel Radio Overlap）**：FM 5 个频道共 80 条片段原则上采用互不重叠的 `voice_id`（尤其 `channel_05_rainy_highway_dispatch.json` 必须从 Ch1–Ch4 未使用的 `03_young_adult` / `04_adult` 余量池抽取 16 条全新 WAV）；`01_child`(7 条) 与 `06_elderly`(9 条) 因源库稀缺，允许在“前景锚点 vs 远场电台背景（带通滤波 `-24 LUFS`）”之间分层使用，但严禁同一频道内重复。
3. **微信与电台空间声学隔离**：微信语音条统一走 dry 近场 `Voice_Close`（`-18 LUFS`）并触发 `Music`/`Ambience` 侧链；电台节目与环境人声床统一走滤波远场 `Voice_Diegetic`（`-24 LUFS`），永不抢夺前景对白清晰度。
4. **不可逆家庭边界锁硬拦截（Irreversible `family_boundary_locked`）**：一旦 `family_boundary_locked == true`，`V10AudioBridge` 与 `VoiceLineCatalog` 必须在底层的 `resolve_voice_ogg` 与播放入口处直接拒绝播放 `home_voice_f`、`home_voice_m`、`v10_wechat_mom_umbrella`、`v10_wechat_dad_enough`，并同步屏蔽 `wechat_mom_clumsy_care` 与 `wechat_family_group_care` 线程。
5. **绝对不人工变调（`micro_pitch_variance_semitones = 0.0`）与全量 SHA-256 门禁**：所有年龄/地域差异必须来自 532 条真人多龄源库；所有新增 OGG 均须经 `ffmpeg ebur128` 实测（`silent=0`、`clipped=0`、`TP <= -1.0 dBTP`）并写入 SHA-256 校验清单。
