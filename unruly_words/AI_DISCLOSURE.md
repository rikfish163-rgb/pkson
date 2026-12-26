# AI 使用披露 / AI Disclosure — 《字不听话》v8.0.6

本文只记录已在磁盘上核实的事实；尚未落盘的项目标为「待定 / pending」。

## AI 辅助的部分
- **代码与设计文档**：GDScript、着色器、工具脚本与 `docs/` 设计文档由人类与 AI 编码代理（Antigravity / Gemini 等）协作完成，经人工指定目标并以 `--smoke-test` 等脚本验证。
- **Blender 脚本建模**：`tools/blender/build_*.py` 以 Python + Blender 4.5.18 LTS 生成并规范化全部 24 个 `.glb` 槽位（`assets/models/*.glb`，含原创建模与 Poly Haven CC0 资产归一化，并经 `optimize_large_glbs.py` + `gltfpack` 瘦身）。
- **程序化合成音频**：`tools/generate_v8_audio_pack.py`（44 条 Foley/UI/Voice `.ogg`）、`tools/generate_v8_ambience.py`（`overcast_loop.ogg`、`dusk_loop.ogg`）与 `tools/generate_v8_music_stems.py`（4 轨等长 `32.000s` 自适应配乐 `L0..L3_*.ogg`）全部使用 Python DSP + FFmpeg Vorbis 离线合成，无生成式 AI 音乐，无商业配乐。
- **2D 纸面插画**：5 张核心水彩/胶片画作（`title_hero_art.png` 及 4 张拍立得 `polaroid_01..04.png`）由 Gemini Nano Banana 3 图像模型生成；其余 10 张纸面底纹、便签手绘、邮戳与火漆原稿（因本机 `gflow-cli 0.118.0` 触发上游 `UiSelectorDriftError (exit 23)`）采用 Python Pillow + NumPy 2x 超采样程序化绘制。全部 15 张基础图 + 11 张派生图（含拍立得相框 `*_framed.png`、透明底 `*_alpha.png`、火漆高度图 `wax_seal_emblem_height.png`）均经 `tools/harmony_pass_2d.py` 统一饱和度钳制（`S <= 0.55`）与暖棉纸融合，清单见 `assets/textures/editorial_2d/manifest_2d.json`（`count: 15`）。

## 非 AI 的第三方素材（均为真实文件）
- 见 `assets/external/SOURCES.md`：Poly Haven CC0 模型 / HDRI / 贴图、LXGW WenKai（OFL 1.1）字体子集、Godot（MIT）、Kenney CC0、Mozilla Common Voice CC0 真人语音片段（非克隆、非合成）。

## 说明
AI 生成内容的版权与许可状态因司法辖区而异；本项目不声称对纯 AI 生成内容拥有额外权利。
