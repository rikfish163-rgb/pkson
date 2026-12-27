# 资产来源与开源许可清单（Assets & Third-Party Licenses）

- **作品名称**：《给明天留一份》（*Save Some for Tomorrow*）
- **包名标识**：`com.pkson.savesomefortomorrow`
- **工程目录**：`game/`（Godot 4.8.stable）
- **关联披露**：AI 辅助创作、离线 F5-TTS 合成与隐私边界详见同目录 [`AI_DISCLOSURE.md`](AI_DISCLOSURE.md)

---

## 1. 项目代码与游戏引擎

| 组件 | 版本 / 范围 | 版权声明 | 开源协议 | 上游来源 / 随包许可 |
| :--- | :--- | :--- | :---: | :--- |
| **本项目原创脚本、着色器与构建工具** | `game/scripts/**`、`game/shaders/**`、`tools/reboot_v9/**` | Copyright (c) 2026 《给明天留一份》 (*Save Some for Tomorrow*) contributors | **MIT License** | 同目录 [`LICENSE`](LICENSE) |
| **Godot Engine** | `4.8.stable`（含 Linux / Windows / Android 导出模板运行时） | Copyright (c) 2014-present Godot Engine contributors; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur | **MIT License** | https://godotengine.org/license/ |

---

## 2. 字体资产（Font Software）

| 文件路径 | 字体名称 | 版权声明与保留名称 | 开源协议 | 随包许可文件 |
| :--- | :--- | :--- | :---: | :--- |
| `game/assets/fonts/lxgw_wenkai.ttf` | **霞鹜文楷（LXGW WenKai）** | Copyright 2021-2026 LXGW (https://github.com/lxgw/LxgwWenKai), with Reserved Font Names `'霞鹜'`, `'霞鶩'`, `'落霞孤鹜'`, `'落霞孤鶩'`, `'LXGW'`; Copyright 2020 The Klee Project Authors (https://github.com/fontworks-fonts/Klee) | **SIL Open Font License 1.1** | `game/assets/fonts/OFL.txt` |

- 本字体仅作为游戏内嵌渲染资源分发，未作为独立可安装桌面字体转售，完整随包附带 `game/assets/fonts/OFL.txt` 原文。

---

## 3. 中文与粤语语音资产（532 条真人源库 → 66 条实录 OGG + 26 条离线 F5-TTS 台词）

本项目语音资产建立在仓库根目录 `assets/audio/voices/` 经过全量声学与合规核验的 **532 条真人实录中文/粤语人声源库**（`24 kHz / 16-bit / mono PCM WAV`，覆盖 7 个年龄/方言分组：儿童 `7`、少年 `96`、青年 `226`、青壮年 `90`、中年父母辈 `79`、老年长辈 `9`、粤语全年龄段 `25`；女声 `294` / 男声 `238`）。打包进入 `game/assets/audio/voices/` 的全部 **92 条语音 OGG** 分为两大清晰可溯源清单，并经 `game/data/audio/story_voice_bindings.json` 统一绑定与校验：

### 3.1 真人实录 OGG（66 条，`source_type: "direct_verified"`）

由 `tools/reboot_v9/package_stage2_audio.py` 打包写入 `game/assets/audio/voices/{anchors,beds,direct}/`（**14 条**角色锚点 + **35 条**七组多龄环境人声床 + **17 条**暖心直出实录；共 **63 条**去重源 WAV），登记于 `game/data/audio/voice_manifest.json`：

| 数据集来源 | 532 源库条数 | 66 条实录 OGG 数量 | 覆盖特征 | 开源协议 | 上游来源 URL |
| :--- | :---: | :---: | :--- | :---: | :--- |
| **AISHELL-3** | 215 | 8 | 北方普通话棚录，含儿童/青年/中年多龄说话人 | **Apache-2.0** | https://huggingface.co/datasets/shenyunhang/AISHELL-3 |
| **Mozilla Common Voice 21.0 (zh-CN)** | 184 | 13 | 中国大陆 25+ 省市普通话自然口音 | **CC0 1.0** | https://huggingface.co/datasets/keeve101/common-voice-21.0-2025-03-14-zh-CN-split |
| **Mozilla Common Voice 25.0 (zh-TW)** | 108 | 32 | 台湾国语，涵盖少年至七旬长辈 | **CC0 1.0** | https://huggingface.co/datasets/OpenFormosa/common_voice_25_zh-TW |
| **Mozilla Common Voice 22.0 (yue Cantonese)** | 25 | 13 | 粤语（香港/广东）少年至六十岁以上说话人 | **CC0 1.0** | https://huggingface.co/datasets/JackyHoCL/common_voice_22_yue |
| **实录小计** | **532** | **66** | 317 条 CC0 + 215 条 Apache-2.0（实录 58 条 CC0 + 8 条 Apache-2.0） | **CC0 1.0 / Apache-2.0** | 完整索引：`game/data/audio/voice_manifest.json` |

### 3.2 离线 F5-TTS 零样本克隆剧情台词（26 条，`source_type: "f5_tts_zero_shot_clone"`）

存放于 `game/assets/audio/voices/lines/*.ogg`（总时长 `99.467 s`，`0.932 MiB`，覆盖 14 个角色分支与全 7 个年龄/粤语分组），逐条登记于 `game/data/audio/hero_lines_manifest.json`（含 `source_type`、`source_dataset`、`source_license`、`source_wav`、`source_sha256`、`sha256`）。所有 26 条均在开发期离线生成（**零运行时 AI 推理，客户端不含模型权重**）：

- **离线生成工具与协议**：
  - `SWivid/F5-TTS`（权重 `F5TTS_v1_Base/model_1250000.safetensors`，MIT License / 上游开源模型，https://github.com/SWivid/F5-TTS）
  - `charactr/vocos-mel-24khz`（Vocos 神经声码器，MIT License，https://github.com/gemelo-ai/vocos）
- **26 条台词所引用的 14 条参考真人源声分布**：

| 参考源声数据集 | 引用唯一参考 WAV 数 | 生成剧情台词 OGG 数 | 涉及角色分支示例 | 源语料许可协议 |
| :--- | :---: | :---: | :--- | :---: |
| **AISHELL-3** | 2 | **8** | `convenience_clerk`（`young_male_008`）、`xiaogu`（`adult_male_027`） | **Apache-2.0** |
| **Mozilla Common Voice 21.0 (zh-CN)** | 5 | **8** | `zhoushu`、`pengge`、`night_radio_host`、`child_corridor`、`teen_corridor` | **CC0 1.0** |
| **Mozilla Common Voice 25.0 (zh-TW)** | 5 | **8** | `chen_apo`、`azhen`、`qiaoqiao`、`home_voice_f`、`home_voice_m` | **CC0 1.0** |
| **Mozilla Common Voice 22.0 (yue Cantonese)** | 2 | **2** | `cantonese_auntie`（`yue_female_005`）、`cantonese_uncle`（`yue_male_004`） | **CC0 1.0** |
| **离线合成小计** | **14** | **26** | **18 条 CC0 1.0 源声 + 8 条 Apache-2.0 源声**（零运行时 AI） | **CC0 1.0 / Apache-2.0** |

### 3.3 Apache-2.0 修改声明（AISHELL-3）

依据 Apache License, Version 2.0 第 4 条要求，特此说明本项目对 AISHELL-3 子集（仓库源库 215 条；实录转码 8 条；另选 2 条参考声 `young_male_008` 与 `adult_male_027` 用于离线 F5-TTS 合成 8 条剧情台词）所作的显著变更：
1. 从原始多说话人语料中按年龄、性别、信噪比与自然度筛选子集；
2. 对 8 条实录 OGG 统一重采样、响度归一化至 `-18 LUFS`（近景锚点/直出）或 `-24 LUFS`（环境人声床，施加场景低通空间滤波）并离线转码为 OGG Vorbis；
3. 对 `young_male_008` 与 `adult_male_027` 两条参考声，在离线环境通过 F5-TTS 生成 8 条本作虚构角色剧情台词（`convenience_clerk` 4 条、`xiaogu` 4 条），并归一化至 `-18 LUFS`、真峰值 `<= -1.8 dBTP`、明确标注 `source_type: "f5_tts_zero_shot_clone"`；
4. 所有源文件与目标文件双 SHA-256 哈希分别登记于 `game/data/audio/voice_manifest.json`、`game/data/audio/hero_lines_manifest.json` 与 `game/data/audio/story_voice_bindings.json`；
5. 上述使用不代表 AISHELL-3 原作者或机构对本项目提供背书；原语料按 `"AS IS"` 提供，不附带任何明示或默示担保。

---

## 4. 环境声、原声配乐与触感拟音（18 条程序化 OGG）

以下全部 18 条音频均为本项目离线程序化 DSP / 物理建模原创合成（无生成式 AI 音乐，零第三方采样版权风险），登记于 `game/data/audio/voice_manifest.json`（6 条基础环境/拟音）与 `game/data/audio/foley_bgm_manifest.json`（4 条配乐 + 8 条日常触感拟音）：

| 类别与路径 | 数量 | 具体文件 | 生成方式 | 许可协议 |
| :--- | :---: | :--- | :--- | :---: |
| **环境循环** `game/assets/audio/ambient/` | 3 | `rain_night_loop.ogg`、`room_warm_loop.ogg`、`morning_breeze_loop.ogg` | Python SciPy/NumPy + FFmpeg / `loop_audio.py` 无缝循环 | **CC0 1.0（项目原创）** |
| **暖调原声配乐** `game/assets/audio/music/` | 4 | `bgm_rain_night_felt.ogg`、`bgm_outage_warm_hum.ogg`、`bgm_dusk_honey_chord.ogg`、`bgm_morning_sunlight_piano.ogg` | `tools/reboot_v9/generate_warm_bgm_and_foley.py` 确定性物理建模 + `-24 LUFS` 校准与无缝循环 | **CC0 1.0（项目原创）** |
| **触感生活拟音** `game/assets/audio/sfx/` | 11 | `sfx_ceramic_tap.ogg`、`sfx_lamp_click.ogg`、`sfx_paper_rustle.ogg`、`sfx_water_pour.ogg`、`sfx_glass_wipe.ogg`、`sfx_tangerine_peel.ogg`、`sfx_phone_flip_wood.ogg`、`sfx_bag_crinkle.ogg`、`sfx_switch_click.ogg`、`sfx_radio_tune.ogg`、`sfx_paper_fold_stamp.ogg` | Python SciPy/NumPy 离线程序化合成与 `-18 LUFS` 校准 | **CC0 1.0（项目原创）** |

---

## 5. 视觉美术与着色器资产

| 路径 / 类别 | 说明 | 制作方式与许可 |
| :--- | :--- | :--- |
| `game/shaders/*.gdshader`（6 支着色器） | `cinema_warm_grade`、`condensation_wipe`、`diegetic_warm_rim`、`rain_window_25d`、`sunbeam_dust_25d`、`warm_steam_rise` | 本项目原创代码（MIT License） |
| `game/assets/scenes/`、`game/assets/props/` | 2.5D 当代中国写实暖调分层底板与交互物件 | AI 辅助生成（Gemini / Nano Banana）+ 人工构图/分层/色彩精修，详见 [`AI_DISCLOSURE.md`](AI_DISCLOSURE.md) |
| `game/icon.svg` | 应用矢量图标 | 本项目原创（MIT License） |
| 仓库级 Poly Haven 参考库（根目录 `assets/`） | HDRI / 贴图 / 3D 参考模型（未自动打入 `game/`，若后续引用均遵循 `CC0 1.0`，清单见仓库 `assets/LICENSES.md`） | CC0 1.0（https://polyhaven.com/） |

---

## 6. 48 小时赛前合规自检表

| 合规项 | 状态 | 验证证据 / 机制 |
| :--- | :---: | :--- |
| **纯离线无联网（Android `INTERNET=false`）** | PASS | `game/export_presets.cfg` 显式关闭全部网络权限，`tools/reboot_v9/build_release.sh` 通过 `aapt2 dump badging` 强制阻断校验 |
| **麦克风最小权限与零麦平权** | PASS | `permissions/record_audio=true` 仅用于用户显式开启后的本地音量包络；默认关闭且支持 100% 无麦通关 |
| **全量 92 条语音 CC0 / Apache-2.0 溯源** | PASS | `voice_manifest.json`（66 条实录）+ `hero_lines_manifest.json`（26 条离线 F5-TTS）+ `story_voice_bindings.json` 逐条记录 `source_type`、`source_dataset`、`source_license` 与 SHA-256 |
| **离线 F5-TTS 与 AI 辅助透明披露** | PASS | `game/AI_DISCLOSURE.md` 完整披露模型、版本、离线生成、0 运行时 AI 及 AISHELL-3 Apache-2.0 修改声明 |
| **独立纯净 MIT 许可证** | PASS | `game/LICENSE` 仅署名《给明天留一份》（Save Some for Tomorrow），0 遗留字符串，由 `build_release.sh` 复制进发布目录并纳入校验 |
| **开源字体 SIL OFL 1.1 随包附带** | PASS | `game/assets/fonts/OFL.txt` 与 `lxgw_wenkai.ttf` 同目录随包导出 |
| **开发测试文件零泄露打包** | PASS | `export_presets.cfg` 排除 `tests/*,tools/*,docs/*,*.blend,.skills_ref/*,*.bak,*.tmp`，APK 解包清单自动校验 |
| **发布物完整性校验和** | PASS | `build/save_some_for_tomorrow/SHA256SUMS.txt` 由 `tools/reboot_v9/build_release.sh` 自动生成（含 `.apk.idsig` 如有）并执行 `sha256sum -c` |

<!-- V10_PROVENANCE_START -->

---

## 7. v10 活态世界扩展资产与开源许可溯源（自动同步）

### 7.1 v10 深夜电台与扩展多龄真人实录（`v10_radio_voice_manifest.json`）

- **实装规模**：共 **167 条** OGG（其中新增独立源声 **128 条**，总计 `7.67 MiB`），覆盖全部 **7 / 7** 个年龄/粤语分组。
- **开源许可分布**：`Apache-2.0` 22 条、`CC0 1.0` 145 条。
- **上游数据集分布**：AISHELL-3 (22)、Mozilla Common Voice 21.0 (zh-CN) (67)、Mozilla Common Voice 22.0 (yue Cantonese) (25)、Mozilla Common Voice 25.0 (zh-TW) (53)（AISHELL-3 遵循同文档 §3.3 Apache-2.0 修改声明）。

### 7.2 v10 离线 F5-TTS 定制剧情台词（`v10_hero_lines_manifest.json`）

- **实装规模**：共 **36 条** 离线预烘焙 OGG（`1.189 MiB`），零运行时推理；参考源许可分布：`Apache-2.0` 6 条、`CC0 1.0` 30 条。

### 7.3 v10 程序化环境声与微交互拟音（`v10_foley_manifest.json`）

- **实装规模**：共 **12 条** 原创 DSP OGG（`0.574 MiB`），许可协议 **`CC0 1.0`（项目原创）**。

### 7.4 v10 手工 Blender 4.5.18 3D 纪念物模型（53 件 `.glb`，合计 `17.48 MiB`）

- 全部 3D 模型均由本项目 `tools/v10/blender/build_*.py` 在 Blender 4.5.18 LTS 原创程序化建模生成，遵循本项目 **MIT License**（零第三方未授权模型）：

| 模型 ID | 仓库路径 | 字节数 | SHA-256 (前12位) |
| :--- | :--- | ---: | :--- |
| `balcony_window_frame_3d` | `game/assets/models/v10/balcony_window_frame_3d.glb` | 451,728 | `39db9082ee55` |
| `bamboo_clothes_pole_3d` | `game/assets/models/v10/bamboo_clothes_pole_3d.glb` | 144,964 | `fc68d4c5df10` |
| `bamboo_steamer_3d` | `game/assets/models/v10/bamboo_steamer_3d.glb` | 272,052 | `e2f0ade7af33` |
| `bicycle_bell_3d` | `game/assets/models/v10/bicycle_bell_3d.glb` | 138,688 | `f142bcc79aee` |
| `bus_transit_card_3d` | `game/assets/models/v10/bus_transit_card_3d.glb` | 2,082,156 | `f8de2911f76c` |
| `calendar_notebook_3d` | `game/assets/models/v10/calendar_notebook_3d.glb` | 136,732 | `d38ffa4121d6` |
| `canvas_coin_pouch_3d` | `game/assets/models/v10/canvas_coin_pouch_3d.glb` | 87,596 | `b9a6afc3c3a9` |
| `cassette_tape_3d` | `game/assets/models/v10/cassette_tape_3d.glb` | 121,804 | `c9a35350a30f` |
| `ceramic_mug_3d` | `game/assets/models/v10/ceramic_mug_3d.glb` | 237,432 | `487b33bfc66f` |
| `clay_pot_soup_3d` | `game/assets/models/v10/clay_pot_soup_3d.glb` | 77,880 | `9574c820d441` |
| `cotton_cloth_shoes_3d` | `game/assets/models/v10/cotton_cloth_shoes_3d.glb` | 97,728 | `f77d2ef01a98` |
| `desk_lamp_3d` | `game/assets/models/v10/desk_lamp_3d.glb` | 255,460 | `1b8a9b76cf5b` |
| `dried_orange_peel_tin_3d` | `game/assets/models/v10/dried_orange_peel_tin_3d.glb` | 96,300 | `88b178426a6a` |
| `electric_kettle_3d` | `game/assets/models/v10/electric_kettle_3d.glb` | 143,532 | `fd6a60fb28fc` |
| `enamel_teacup_set_3d` | `game/assets/models/v10/enamel_teacup_set_3d.glb` | 82,904 | `d46d88afcac8` |
| `floral_thermos_3d` | `game/assets/models/v10/floral_thermos_3d.glb` | 108,004 | `ffb7426584ed` |
| `folded_raincoat_3d` | `game/assets/models/v10/folded_raincoat_3d.glb` | 719,432 | `b5c2395fffe3` |
| `folded_towels_3d` | `game/assets/models/v10/folded_towels_3d.glb` | 125,276 | `9fe8599d1359` |
| `folded_umbrella_3d` | `game/assets/models/v10/folded_umbrella_3d.glb` | 257,960 | `2d851c8dadb7` |
| `garlic_mesh_bag_3d` | `game/assets/models/v10/garlic_mesh_bag_3d.glb` | 144,712 | `6b8b8d32d37e` |
| `ginger_tea_cup_3d` | `game/assets/models/v10/ginger_tea_cup_3d.glb` | 70,676 | `b7f9d6fd397f` |
| `green_soda_bottle_3d` | `game/assets/models/v10/green_soda_bottle_3d.glb` | 142,812 | `00be5890d96f` |
| `heart_wax_seal_3d` | `game/assets/models/v10/heart_wax_seal_3d.glb` | 69,708 | `748b5abadddf` |
| `home_slippers_3d` | `game/assets/models/v10/home_slippers_3d.glb` | 61,360 | `3bbaf38d209d` |
| `house_keys_tag_3d` | `game/assets/models/v10/house_keys_tag_3d.glb` | 746,264 | `2a5e66c5346c` |
| `keepsake_wooden_tray_3d` | `game/assets/models/v10/keepsake_wooden_tray_3d.glb` | 2,837,848 | `a79988988815` |
| `knitted_wool_scarf_3d` | `game/assets/models/v10/knitted_wool_scarf_3d.glb` | 173,356 | `0dd9dfd5bbf0` |
| `mosquito_coil_tin_3d` | `game/assets/models/v10/mosquito_coil_tin_3d.glb` | 151,128 | `59160b42c61d` |
| `nightlight_plug_3d` | `game/assets/models/v10/nightlight_plug_3d.glb` | 59,200 | `b532c57661b3` |
| `noodle_bowl_3d` | `game/assets/models/v10/noodle_bowl_3d.glb` | 361,648 | `353e84cbcf99` |
| `onigiri_pack_3d` | `game/assets/models/v10/onigiri_pack_3d.glb` | 141,088 | `ba5dcc33e15a` |
| `osmanthus_jar_3d` | `game/assets/models/v10/osmanthus_jar_3d.glb` | 78,856 | `55c31a6dc80c` |
| `outage_lantern_3d` | `game/assets/models/v10/outage_lantern_3d.glb` | 131,340 | `5908616e823f` |
| `parcel_box_twine_3d` | `game/assets/models/v10/parcel_box_twine_3d.glb` | 789,532 | `478bcc137a89` |
| `peachwood_comb_3d` | `game/assets/models/v10/peachwood_comb_3d.glb` | 81,748 | `d9beb8b35134` |
| `porcelain_soup_spoon_3d` | `game/assets/models/v10/porcelain_soup_spoon_3d.glb` | 59,036 | `1ae2172b70bf` |
| `porcelain_windchime_3d` | `game/assets/models/v10/porcelain_windchime_3d.glb` | 1,166,928 | `d088bc0a0759` |
| `porridge_bag_3d` | `game/assets/models/v10/porridge_bag_3d.glb` | 182,784 | `1959b31b5176` |
| `pothos_plant_3d` | `game/assets/models/v10/pothos_plant_3d.glb` | 1,864,724 | `c79d9a529741` |
| `reading_glasses_3d` | `game/assets/models/v10/reading_glasses_3d.glb` | 646,644 | `a64537fb453b` |
| `red_plastic_stool_3d` | `game/assets/models/v10/red_plastic_stool_3d.glb` | 70,356 | `6f29ec7f75ff` |
| `retro_table_fan_3d` | `game/assets/models/v10/retro_table_fan_3d.glb` | 131,636 | `00651d3a86b6` |
| `smartphone_3d` | `game/assets/models/v10/smartphone_3d.glb` | 86,924 | `ca013997ef5c` |
| `soy_milk_cup_3d` | `game/assets/models/v10/soy_milk_cup_3d.glb` | 226,872 | `e756c3ad35c1` |
| `steamed_bun_plate_3d` | `game/assets/models/v10/steamed_bun_plate_3d.glb` | 141,440 | `fcd4143aa306` |
| `tangerine_peeled_3d` | `game/assets/models/v10/tangerine_peeled_3d.glb` | 109,124 | `803f6423c526` |
| `thermos_lunchbox_3d` | `game/assets/models/v10/thermos_lunchbox_3d.glb` | 104,012 | `8909848d765c` |
| `veggie_tote_3d` | `game/assets/models/v10/veggie_tote_3d.glb` | 216,884 | `2dbd3045ea4d` |
| `vintage_radio_3d` | `game/assets/models/v10/vintage_radio_3d.glb` | 169,300 | `2311ef7b156b` |
| `warm_paper_lantern_3d` | `game/assets/models/v10/warm_paper_lantern_3d.glb` | 965,044 | `b66b6eb765b8` |
| `watering_can_3d` | `game/assets/models/v10/watering_can_3d.glb` | 82,876 | `6aa9f18a6221` |
| `wonton_box_3d` | `game/assets/models/v10/wonton_box_3d.glb` | 46,244 | `3e816fac6afb` |
| `wooden_photo_frame_3d` | `game/assets/models/v10/wooden_photo_frame_3d.glb` | 377,908 | `553f3766039c` |

<!-- V10_PROVENANCE_END -->
