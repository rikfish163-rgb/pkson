# 《字不听话》素材与许可

## 路演版本使用的素材

- [Godot Engine](https://godotengine.org/license/)，4.8 stable，MIT。引擎及第三方组件声明见包内 `GODOT.txt`，由本次构建引擎的许可信息导出。
- [霞鹜文楷 LXGW WenKai Regular](https://github.com/lxgw/LxgwWenKai)，LXGW 及 Klee 项目作者，SIL Open Font License 1.1。以原版 Regular 为源，用仓库中的 `tools/subset_wordshop_font.py` 生成游戏字符子集并改名 Paper Desk。字体文件为 `assets/fonts/PaperDesk.ttf`，完整声明见 `OFL.txt`。
- [Poly Haven · Dark Wood](https://polyhaven.com/a/dark_wood)，CC0 1.0。[1K 漫反射贴图](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dark_wood/dark_wood_diff_1k.jpg)用于桌垫木边。
- [Mozilla Common Voice 25.0 zh-TW](https://huggingface.co/datasets/OpenFormosa/common_voice_25_zh-TW)，CC0 1.0。选用本地素材清单编号 `teen_female_014` 中的「更晚可能會有更大的雨勢」，转为 `assets/audio/curated_voices/rain_forecast.ogg`。用作窗边的天气播报，没有克隆人声或合成角色对白。
- 雨夜、暖屋、晨风、陶瓷、台灯与纸声复用项目自制环境音，源素材清单记为 CC0，经 SciPy 和 FFmpeg 制作。另沿用六关工程已有的 11 条 WAV 交互音效。没有引入商业配乐。
- 书桌静物、窗外楼灯、雨滴、纸纹、笔迹回放、馄饨插画、邮戳、界面及图标由本项目以代码和矢量图形制作。

## 旧工程保留的参考文件

- Kenney 的 [UI Pack](https://kenney.nl/assets/ui-pack)，CC0 1.0，[原下载镜像](https://github.com/bill2432/kenney-2d-mirror)。`assets/external/ui_selected/` 保留原有按钮、面板和许可文件。路演版用 Godot 控件绘制界面。
- Kenney 的 [Lamp Round Floor](https://poly.pizza/m/8LiDIfXVLi)，CC0 1.0，[原文件](https://static.poly.pizza/98dd45a1-0682-4d44-83d1-32fa2a4fca5b.glb)。旧模型仍置于 `assets/models/lamp.glb`。路演版台灯由 `scripts/still_life.gd` 建模。

## v8.0.6 补充披露

- **Poly Haven（CC0 1.0）**，仓库根 `assets/` 中的文件：HDRI `dikhololo_night`、`cayley_interior`、`belfast_sunset_puresky`、`kloofendal_misty_morning_puresky`（1k）；贴图 `wood_table_001`、`beige_wall_001`、`rough_linen`、`brown_leather`（1k，已复制到 `unruly_words/assets/textures/pbr/`）；模型 `wooden_table_02`、`desk_lamp_arm_01`、`tea_set_01`、`potted_plant_02`、`decorative_book_set_01`、`alarm_clock_01`、`ornate_mirror_01`、`cardboard_box_01`（1k glTF）。逐项来源见 `assets/LICENSES.md`（仓库根）。
- **字体**：`assets/fonts/PaperDesk.ttf` 为霞鹜文楷（LXGW WenKai Regular，源自 Klee）子集改名（经 `tools/subset_wordshop_font.py` 覆盖全仓全部非 ASCII 字符与 `U+3000`，0 缺字），SIL OFL 1.1，声明见 `assets/fonts/OFL.txt`。
- **Godot**：许可文本见 `assets/external/GODOT.txt`。
- **音频**：全正式包 OGG-Only：`tools/generate_v8_audio_pack.py`（44 条 `assets/audio/sfx_ogg/*.ogg`）、`tools/generate_v8_ambience.py`（`overcast_loop.ogg`、`dusk_loop.ogg`）、`tools/generate_v8_music_stems.py`（4 轨 `32.000s` 自适应配乐 `assets/audio/music/L0..L3_*.ogg`）均为 Python DSP + FFmpeg 离线合成；`curated_voices/rain_forecast.ogg` 为 Common Voice CC0 真人片段。
- **Blender 脚本 `.glb`**：`tools/blender/build_*.py` 生成全部 24 个 `.glb` 槽位（含原创建模与上述 Poly Haven CC0 资产归一化）。
- **2D 纸面插画**（`assets/textures/editorial_2d/`，15 张基础图 + 11 张派生图，经 `tools/harmony_pass_2d.py` 调和，清单见 `manifest_2d.json`）：5 张核心画作（`title_hero_art.png` 与 `polaroid_01..04.png`）由 Gemini Nano Banana 3 生成；其余 10 张纸纹/涂鸦/印章原稿以 Python Pillow + NumPy 2x 超采样程序化绘制（无第三方版权图）。
- **AI 辅助代码与设计**：见 `AI_DISCLOSURE.md`。
- 项目原创代码采用仓库根 `LICENSE`（MIT）。
