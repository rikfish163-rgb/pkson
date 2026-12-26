# 05 · Stage 4 全量音频终检与合规放行报告（Stage 4 Audio Final Audit Report）

> **文档归属**：Voice & Audio Lead · 《给明天留一份》（*Save Some for Tomorrow*）  
> **审计范围**：`/home/dianrobot/pkson/game/assets/audio/` 全部 **110 个实装 OGG**、3 份音频清单、5 幕剧情语音绑定表及 532 条真人源库  
> **实测结论**：**`PASS`**（`110/110` 解码通过、`110/110` SHA-256 一致、`0` 静音、`0` 削波、`0` 断链、`0` 孤儿、`0` `game/` 内残留 WAV、`64/64` 剧情台词全绑定、`7/7` 全龄与粤语覆盖）

---

## 1. 全量 110 条实装 OGG 声学实测总表（FFmpeg `ebur128` + `ffprobe` + PCM）

所有指标均由独立 `ffprobe` 流头检测、`ffmpeg` 32-bit 浮点 PCM 全波形解码与 ITU-R BS.1770 `ebur128=peak=true` 逐条实测得出：

- **实装总文件数**：**110 个 `.ogg`**（`game/assets/audio/` 内原始 `.wav` 数 = **`0`**，未入清单孤儿文件 = **`0`**）
- **实装总体积与总时长**：**`4,987,768 B`（`4.757 MiB`）** ｜ **`468.81 s`（`7.81 分钟`）**
- **全局响度与峰值安全线**：全局 RMS **`[-28.82, -17.08] dBFS`** ｜ 全局样本峰值上限 **`-1.64 dBFS`**（严格 `<= -0.5 dBFS`） ｜ 全局真峰值上限 **`-1.60 dBTP`**（严格 `<= -1.0 dBTP`）
- **零故障门禁**：`SHA-256 匹配 = 110/110` ｜ `静音（RMS < -44 dBFS）= 0` ｜ `削波（Peak > -0.5 dBFS 或 TP > -1.0 dBTP）= 0`

| 资产类别 | 来源清单 | OGG 数量 | 字节数 / MiB | 总时长与单条区间 | 实测 RMS (dBFS) | 实测峰值 / 真峰值 | 实测积分响度 (LUFS) | 格式（采样率/声道） | 路由总线 (AUD-4) |
| :--- | :--- | :---: | ---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **角色参考锚点 (`anchors/`)** | `voice_manifest.json` | **14** | 658,297 B (`0.628`) | `58.95 s` (`2.34–6.99 s`) | `-20.77 ~ -17.14` | `-1.79 dBFS` / `-1.80 dBTP` | **`-18.2 ~ -17.7`** | `24 kHz / mono` Vorbis | `Voice_Close`, `Voice_Diegetic` |
| **多龄环境人声床 (`beds/`)** | `voice_manifest.json` | **35** | 1,404,088 B (`1.339`) | `159.32 s` (`2.07–8.04 s`) | `-24.78 ~ -22.38` | `-3.37 dBFS` / `-3.30 dBTP` | **`-24.1 ~ -23.3`** | `24 kHz / mono` Vorbis | `Voice_Diegetic` |
| **暖心直出实录 (`direct/`)** | `voice_manifest.json` | **17** | 629,692 B (`0.601`) | `55.53 s` (`2.13–5.38 s`) | `-19.59 ~ -17.08` | `-1.80 dBFS` / `-1.60 dBTP` | **`-18.3 ~ -17.6`** | `24 kHz / mono` Vorbis | `Voice_Close`, `Voice_Diegetic` |
| **离线 F5-TTS 剧情台词 (`lines/`)** | `hero_lines_manifest.json` | **26** | 977,508 B (`0.932`) | `99.47 s` (`0.79–6.68 s`) | `-26.43 ~ -17.40` | `-1.84 dBFS` / `-1.80 dBTP` | **`-24.1 ~ -17.3`** *(近场 `-18.7~-17.3` / 远场 `-24.1~-24.0`)* | `24 kHz / mono` Vorbis | `Voice_Close`, `Voice_Diegetic` |
| **暖调原声配乐 (`music/`)** | `foley_bgm_manifest.json` | **4** | 1,054,271 B (`1.005`) | `64.04 s` (`16.00–16.01 s`) | `-28.82 ~ -26.72` | `-12.51 dBFS` / `-8.40 dBTP` | **`-24.5 ~ -23.6`** | `48 kHz / stereo` Vorbis | `MusicDuck` |
| **无缝环境循环 (`ambient/`)** | `voice_manifest.json` | **3** | 124,354 B (`0.119`) | `21.62 s` (`7.20–7.22 s`) | `-25.70 ~ -19.82` | `-6.53 dBFS` / `-6.50 dBTP` | **`-26.8 ~ -19.2`** | `24 kHz / mono` Vorbis | `Ambience` |
| **基础触感拟音 (`sfx/` 3 条)** | `voice_manifest.json` | **3** | 14,222 B (`0.014`) | `0.83 s` (`0.14–0.37 s`) | `-26.11 ~ -18.55` | `-2.30 dBFS` / `-2.30 dBTP` | *短于 400ms 瞬态窗* *(见注)* | `24 kHz / mono` Vorbis | `SFX` |
| **日常物理拟音 (`sfx/` 8 条)** | `foley_bgm_manifest.json` | **8** | 125,336 B (`0.120`) | `9.05 s` (`0.45–1.65 s`) | `-21.73 ~ -18.20` | `-1.64 dBFS` / `-1.60 dBTP` | **`-18.6 ~ -18.2`** | `48 kHz / mono` Vorbis | `SFX` |
| **合计（全量盘面覆盖）** | **3 份清单** | **110** | **4,987,768 B (`4.757 MiB`)** | **`468.81 s` (`7.81 min`)** | **`-28.82 ~ -17.08`** | **`-1.64 dBFS` / `-1.60 dBTP`** | **全部达标** | **100% OGG Vorbis** | **0 播放器直连 `Master`** |

> **声学注记**：3 条基础短促触感拟音（`sfx_ceramic_tap.ogg` `0.35s`、`sfx_lamp_click.ogg` `0.14s`、`sfx_paper_rustle.ogg` `0.32s`）时长短于 ITU-R BS.1770 400 ms 门控窗口，故 `ebur128` 积分输出 `-70.0 LUFS` 属标准预期行为；其实际解码浮点 PCM RMS 为 **`-26.11 ~ -18.55 dBFS`**、真峰值 **`<= -2.30 dBTP`**，饱满清晰无静音。

---

## 2. 全龄段（7/7）与粤语多地域覆盖核验

### 2.1 92 条实装语音 OGG × 64 条剧情绑定台词的年龄段分布

全部 **7 / 7** 个年龄与粤语分组在源库（532 条）、实装语音包（92 条）及 5 幕实机剧情绑定（64 条）中均为 **100% 全覆盖**：

| 年龄 / 方言分组 | 532 源库 WAV | 实装真人实录 (`voice_manifest`) | 实装 F5-TTS (`hero_lines`) | 实装语音合计 | 5 幕剧情绑定拍数 (`story_voice_bindings`) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `01_child`（儿童 7–12 岁） | 7 | 6 | 1 | **7** | **1** |
| `02_teen`（少年 13–18 岁） | 96 | 9 | 1 | **10** | **2** |
| `03_young_adult`（青年 18–28 岁） | 226 | 9 | 4 | **13** | **4** |
| `04_adult`（青壮年 26–40 岁） | 90 | 9 | 9 | **18** | **19** |
| `05_middle_aged`（中年 40–59 岁） | 79 | 12 | 7 | **19** | **13** |
| `06_elderly`（老年 60–79 岁） | 9 | 8 | 2 | **10** | **16** |
| `07_cantonese`（粤语全龄） | 25 | 13 | 2 | **15** | **9** |
| **合计** | **532** | **66** | **26** | **92** | **64** |

### 2.2 64/64 剧情语音绑定与伦理安全阀审计（`game/data/audio/story_voice_bindings.json`）

- **全 5 幕 100% 绑定**：**`64 / 64`** 条有声剧情拍全部解析至盘面实存、非静音、未削波 OGG（`61` 个唯一 `cue_id`，`31` 个唯一 OGG；另单独登记 `2` 条可选低语/长按平权槽位 `a3_3_05`、`a4_3_01`）。
- **分幕计数**：`beats_prologue.json` **10** ｜ `beats_act1.json` **7**（含 4 条 `zhou/gu` 分流补强拍） ｜ `beats_act2.json` **26** ｜ `beats_act3.json` **12**（12/12 `voice_cue+voice_note`） ｜ `beats_act4.json` **9**。
- **分层解析分布**：`hero_line` **51** ｜ `direct_verified` **9** ｜ `anchor` **4**（另校验 2 条备用 hero line `p0_voice_home_m`、`a2_teen_corridor`，26/26 全核验）。
- **路径洁净度**：`unresolved = 0`、`broken = 0`、`raw_wav_refs = 0`、`empty_stream_paths = 0`、`sha256_mismatch = 0`。
- **总线与地域分布**：`Voice_Close = 47`、`Voice_Diegetic = 17`（`invalid_bus = 0`）；覆盖 **7 种地区/方言口音**（台湾国语 `29`、北方普通话 `14`、粤语 `9`、山西 `6`、重庆 `3`、辽宁 `2`、江苏 `1`）。
- **不可逆家庭边界锁（`family_boundary_locked`）**：`VO_P0_VOICE_HOME`（`home_voice_f`）与备用 `p0_voice_home_m`（`home_voice_m`）均硬标 `family_boundary_excluded = true` 与 `warmth_eligible = false`，Act III/IV 暖源路由零泄漏。

---

## 3. 全量 110 条音频开源协议与合规溯源总表（Apache-2.0 / CC0 1.0）

全部 110 条实装音频均可逐条追溯至商用合规许可，且与 `game/AI_DISCLOSURE.md`、`game/ASSETS_LICENSES.md`、`game/LICENSE` 保持 100% 一致（**零遗留 `unruly_words`/`字不听话` 字符串，零运行时 AI，Android `INTERNET=false`**）：

| `source_type` 分类 | 上游来源数据集 / 管线 | 开源许可协议 | 实装 OGG 条数 | 溯源清单与合规说明 |
| :--- | :--- | :---: | :---: | :--- |
| `direct_verified`（真人实录） | **AISHELL-3** | **`Apache-2.0`** | **8** | `voice_manifest.json`；已于 `ASSETS_LICENSES.md` §3.3 履行 Apache-2.0 §4 显著修改声明 |
| `direct_verified`（真人实录） | **Mozilla Common Voice 21.0 (zh-CN)** | **`CC0 1.0`** | **13** | `voice_manifest.json`（含源 WAV 与目标 OGG 双 SHA-256） |
| `direct_verified`（真人实录） | **Mozilla Common Voice 25.0 (zh-TW)** | **`CC0 1.0`** | **32** | `voice_manifest.json`（含源 WAV 与目标 OGG 双 SHA-256） |
| `direct_verified`（真人实录） | **Mozilla Common Voice 22.0 (yue Cantonese)** | **`CC0 1.0`** | **13** | `voice_manifest.json`（含源 WAV 与目标 OGG 双 SHA-256） |
| `f5_tts_zero_shot_clone`（离线合成） | **AISHELL-3**（2 条参考声：`young_male_008`、`adult_male_027`） + 离线 `SWivid/F5-TTS` (`MIT`) / `Vocos` (`MIT`) | **`Apache-2.0`** | **8** | `hero_lines_manifest.json`；离线 RTX 3070 预烘焙（零运行时推理），已履行 Apache-2.0 §4 修改声明与 AI 透明披露 |
| `f5_tts_zero_shot_clone`（离线合成） | **Mozilla Common Voice 21.0 (zh-CN)**（5 条参考声） + 离线 `F5-TTS` | **`CC0 1.0`** | **8** | `hero_lines_manifest.json`（逐条含 `source_type`、`source_dataset`、`source_license`、`sha256`） |
| `f5_tts_zero_shot_clone`（离线合成） | **Mozilla Common Voice 25.0 (zh-TW)**（5 条参考声） + 离线 `F5-TTS` | **`CC0 1.0`** | **8** | `hero_lines_manifest.json` |
| `f5_tts_zero_shot_clone`（离线合成） | **Mozilla Common Voice 22.0 (yue Cantonese)**（2 条参考声） + 离线 `F5-TTS` | **`CC0 1.0`** | **2** | `hero_lines_manifest.json` |
| `procedural_dsp`（程序化合成） | 本项目原创物理建模与 DSP（`package_stage2_audio.py` 6 条 + `generate_warm_bgm_and_foley.py` 12 条） | **`CC0 1.0`（项目原创）** | **18** | `voice_manifest.json`（3 环境 + 3 基础拟音）+ `foley_bgm_manifest.json`（4 暖调原声配乐 + 8 日常拟音），无生成式 AI 音乐 |
| **总计** | **全量商用合规** | **`CC0 1.0`: 94 ｜ `Apache-2.0`: 16** | **110** | **110/110 双哈希闭环，0 未知来源，0 违规授权** |

---

## 4. 全部自动化门禁实测命令与放行结果

| 校验门禁 | 执行命令 | 实测结果 | 退出码 |
| :--- | :--- | :--- | :---: |
| **532 真人源库复核** | `python3 tools/reboot_v9/catalog_voices.py --verify-only` | `532/532` 有效，`broken=0, orphans=0, silent=0, clipped=0, median_f0_diff=0.41%` | **`0`** |
| **全量 110 OGG 盘面与波形门禁 (G2)** | `python3 tools/reboot_v9/qa/check_audio_assets.py` | `[G2 PASS] manifests=3 entries=110 decoded=110 disk_coverage=110/110 unaudited=0 age_groups=7 blockers=0 warnings=0` | **`0`** |
| **5 幕剧情语音绑定核验** | `python3 tools/reboot_v9/bind_story_voices.py --verify-only` | `[PASS] 64/64 bound (61 unique cue_ids, 31 unique OGGs), unresolved=0, broken=0, silent=0, clipped=0, sha_mismatch=0` | **`0`** |
| **独立全量 FFmpeg `ebur128`/`ffprobe`/SHA-256 扫盘** | 逐条解码 `game/assets/audio/**/*.ogg` | `110/110` 解码通过，`raw_wavs=0, sha_ok=110/110, silent=0, clipped=0, max_TP=-1.60 dBTP, total=4.757 MiB / 468.81 s` | **`0`** |

**Stage 4 音频最终放行结论：`PASS`（可无阻塞进入 Stage 4 跨平台发布打包与最终实机验收）。**
