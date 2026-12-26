# 03 · 零样本真人语音合成与 Godot 4.8 声学技术管线（Voice Tech Pipeline）

> **状态**：Stage 2 实测落地文档（全部本地离线实跑通过，零推测项）  
> **硬件与引擎**：NVIDIA GeForce RTX 3070 (8192 MiB, Driver `580.196.07`) · Godot `4.8.stable.official.6b1d9928d` · FFmpeg `4.4.2`  
> **上游契约**：`docs/reboot_v9/audio/04_full_voice_production_sheet.md` · `docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md` (§5)  
> **生产脚本**：`tools/reboot_v9/synthesize_hero_voices.py`  
> **产物清单**：`game/data/audio/hero_lines_manifest.json` · `game/assets/audio/voices/lines/*.ogg`（26 条实产 OGG，不修改 `game/data/audio/voice_manifest.json` 与 `game/scripts/`）

---

## 1. 已验证的本地 F5-TTS 隔离环境与缓存权重

本机已缓存完整 F5-TTS v1 Base + Vocos 24 kHz 权重及 Python 3.12 `uv` 隔离运行环境，**可 100% 离线复现**，无需任何云端 API 或再次下载大模型：

| 组件 | 本机实测路径 / 标识符 | 版本 / 体积 | 实测结论 |
| :--- | :--- | :--- | :--- |
| GPU | `NVIDIA GeForce RTX 3070` | 8192 MiB VRAM（空闲 ~6629 MiB） | CUDA 可用，峰值显存 **1990.2 MiB**（占显存 24.3%） |
| 隔离调用器 | `/snap/bin/uv` + `/home/dianrobot/anaconda3/bin/python3.12` | Python `3.12.7` | `uv run --offline --python 3.12 --with f5-tts` 469 ms 装配完成 |
| F5-TTS 包缓存 | `/home/dianrobot/.cache/uv/archive-v0/D9p7okP9oZVOPQVd/f5_tts` | `f5_tts 1.2.1` + `torch 2.16.0+cu132` | `from f5_tts.api import F5TTS` 正常加载 `F5TTS_v1_Base` |
| 主模型权重 | `/home/dianrobot/.cache/huggingface/hub/models--SWivid--F5-TTS/snapshots/84e5a410d9cead4de2f847e7c9369a6440bdfaca/F5TTS_v1_Base/model_1250000.safetensors` | **1.3 GiB** | 离线加载成功（`HF_HUB_OFFLINE=1`） |
| 声码器权重 | `/home/dianrobot/.cache/huggingface/hub/models--charactr--vocos-mel-24khz/snapshots/0feb3fdd929bcd6649e0e7c5a688cf7dd012ef21/pytorch_model.bin` | **52 MiB** | 24 kHz mel-to-wave 声码器离线加载成功 |
| 离线 ASR 质检 | `/home/dianrobot/anaconda3/bin/python` + `models--Systran--faster-whisper-small` | `faster-whisper` (`small`, CPU `int8`) | 用 `ffmpeg` 解码 16 kHz numpy 数组直喂，规避 `av.open(metadata_errors=...)` 兼容问题 |
| 音频编解码 | `/home/dianrobot/.local/bin/ffmpeg` · `/usr/bin/ffprobe` | FFmpeg `4.4.2` | 支持双遍 `loudnorm`、`ebur128=peak=true`、`libvorbis` 80 kbps |
| Godot 引擎 | `/home/dianrobot/.local/bin/godot` | `4.8.stable.official.6b1d9928d` | 支持 headless 总线审计、`AudioStreamOggVorbis` 与 `AudioEffectCapture` 实测 |

### 标准复现命令

```bash
# 1) 全量 26 条角色语音离线合成（RTX 3070 CUDA）
HF_HUB_OFFLINE=1 uv run --offline --python 3.12 --with f5-tts \
  python tools/reboot_v9/synthesize_hero_voices.py

# 2) 局部重生成单条或多条（用于微调语速或种子）
HF_HUB_OFFLINE=1 uv run --offline --python 3.12 --with f5-tts \
  python tools/reboot_v9/synthesize_hero_voices.py --only a3_vo_chen a3_vo_zhen

# 3) 仅验证落盘 OGG 哈希、真峰值、格式与 0 跨角色复用（无需 PyTorch）
python3 tools/reboot_v9/synthesize_hero_voices.py --verify-only

# 4) Gate G2 严格声学门禁验收
python3 tools/reboot_v9/qa/check_audio_assets.py \
  --manifest game/data/audio/hero_lines_manifest.json \
  --json /tmp/g2_hero_lines.json --strict
```

> **环境隔离备注**：使用 `/home/dianrobot/anaconda3/bin/python3.12` 作为 `uv` 基础解释器时，若 `pandas` 尝试可选导入 base 环境的 NumPy 1.x 版 `numexpr`/`bottleneck`，stderr 会打印非致命导入提示，但不影响 `F5TTS` 推理与输出精度。

---

## 2. RTX 3070 实测合成延迟与吞吐基准

以下均为本机 `NVIDIA GeForce RTX 3070` 实测数据（`nfe_step=32`、`cfg_strength=2.0`、`24 kHz` mono）：

| 指标 | 实测数值 | 说明 |
| :--- | ---: | :--- |
| 模型冷加载时间（`F5TTS_v1_Base` + `Vocos`） | **8.95 – 9.38 s** | 单进程常驻，26 条批量复用 1 次加载 |
| 首条推理（含 CUDA kernel 预热，`p0_clerk_heat` 1.27 s） | **4.58 s** | `1 batch` 预热 |
| 单句短台词稳态推理（1–4 s 输出） | **2.82 – 4.50 s** | 如 `p0_clerk_bag` 2.82 s、`a2_chen_garlic` 2.89 s |
| 双段微信语音条稳态推理（含自然停顿拼接，3.3–6.7 s 输出） | **3.03 – 8.71 s** | 两段独立生成 + 平滑 0.95 s 停顿拼接 |
| 全 26 条均值推理耗时 | **5.224 s / 条** | 稳态均值 **5.250 s / 条**（含双段语音条） |
| 全 26 条总有效音频时长 | **99.467 s** | 最短 `0.795 s`，最长 `6.683 s`，均值 `3.826 s` |
| 峰值显存占用（`torch.cuda.max_memory_allocated`） | **1990.2 MiB** | 远低于 RTX 3070 8 GiB 上限，可与 Godot 并行运行 |
| 打包后 26 条 OGG 总磁盘体积 | **0.932 MiB** | 24 kHz mono Vorbis 80 kbps，移动端友好 |

---

## 3. 零样本克隆硬约束与实测排坑记录

1. **14 条唯一真人参考锚点（0 跨角色复用）**：`tools/reboot_v9/synthesize_hero_voices.py` 内置 `validate_anchor_contract()`，强制校对 `SPEAKER_ANCHORS` 的 14 个 `speaker_branch_id` 与 14 个 CC0 / Apache-2.0 真人 WAV 一一映射，并在 `hero_lines_manifest.json` 写入原始 `source_wav` 与 `source_sha256`。
2. **`chen_apo` 单句裁剪（落实 `01_CANONICAL_RECONCILIATION_LOCK.md` §5.2）**：
   - 实测 `assets/audio/voices/06_elderly/elderly_female_002.wav`（5.45 s）在 `2.40 s – 2.90 s` 为 `-120.0 dBFS` 纯数字静音谷，第一遍 `早已知道必有相似之處。` 结束于 `2.38 s`，第二遍起始于 `3.00 s`。
   - 合成管线在临时目录中将其裁剪为 `[0.00 s, 2.55 s]`（配 5 ms 淡入 / 15 ms 淡出）作为 `chen_apo` 唯一 prompt WAV，彻底消除重复句干扰，同时不在 `game/` 内残留任何 WAV 文件。
3. **中文参考文本尾标点坑（实测根因修复）**：
   - 首轮 Whisper 全量质检发现：凡是 `ref_text` 末尾**不带中文句号 `。`** 的 6 个锚点（`azhen`、`qiaoqiao`、`home_voice_f`、`home_voice_m`、`cantonese_auntie`、`cantonese_uncle`），F5-TTS 内部 `utils_infer.py` 会自动追加英文 `". "`，导致生成句首出现 1 音节幻音（如 `感到了`、`红碗还热着`、`零粥还热着`）。
   - 为这 6 条 `ref_text` 补齐中文句号 `。` 并局部重跑后，Whisper 复测全部恢复 100% 干净起音（如 `碗还热着,你先喝`、`门口那个馒头是甜的`、`粥还热着`）。
4. **无变调伪造年龄 & 语速锁**：`micro_pitch_variance_semitones = 0.0`；全部语速锁在 `0.92 – 0.98`（严格在 `±10%` 内），7 个年龄/方言组（`01_child`..`07_cantonese`）全由对应真实说话人参考提供声学年龄感。
5. **家庭边界锁结构化字段**：
   - `home_voice_f` / `home_voice_m`（`p0_voice_home_f`、`p0_voice_home_m`）标记 `warmth_eligible: false`、`family_boundary_excluded: true`。
   - `a3_vo_gu_lock`（`A3_VO_GU_LOCK`）标记 `family_boundary_locked_only: true`，文本零“回家/家里/父母/和解/原谅”字样。
   - 粤语长辈严格绑定 `cantonese_auntie` / `cantonese_uncle`，不发明 `chen_apo_yue` / `azhen_yue`，不跨角色复用 `yue_female_003`。
6. **粤语合成边界说明**：F5-TTS v1 Base 主训练语料为普通话/英语，对粤语专用词（如 `唔使急住洗`）存在轻微普粤混口音迁移；因此高纯度原生粤语情感句仍建议优先搭配 `voice_manifest.json` 中已打包的 CC0 原声实录（`yue_female_003`、`yue_female_005`、`yue_female_008`、`yue_male_004`、`yue_male_010`），或后续接入粤语微调 checkpoint。

---

## 4. FFmpeg 响度标准化与后验解码门禁

- **分流目标**：
  - `Voice_Close`（微信语音条与近场角色台词）：目标 **`-18.0 LUFS`**，不加低通，保留近场呼吸与温度。
  - `Voice_Diegetic`（深夜电台、雨棚远声、楼道回声）：目标 **`-24.0 LUFS`** + 2 阶 `lowpass=f=4800` 模拟空间距离衰减。
- **双遍处理链**：
  1. 首尾仅切 `-55 dB` 死静（保留句中 0.95 s 微信停顿拍）；
  2. Pass 1 测 `loudnorm=I={target}:TP=-2.0:LRA=7:print_format=json`；
  3. Pass 2 对长句执行 `linear=true` 线性响度匹配；对短句（`<3 s` 且 FFmpeg 4.4 `input_lra <= 0.1`）切换精确线性增益 + `alimiter=limit=0.79` 软峰值保护，确保 Vorbis 编码后真峰值严格 `<= -1.0 dBTP`；
  4. 施加 `10 ms` 淡入与 `20 ms` 淡出，输出 `24000 Hz / mono / libvorbis 80 kbps` OGG（原子替换 `.ogg.tmp -> .ogg`）。
- **实测全量验收结果**：
  - `Voice_Close`（22 条）：`-18.7` 至 `-17.3 LUFS`
  - `Voice_Diegetic`（4 条）：`-24.1` 至 `-24.0 LUFS`
  - 全 26 条最大真峰值：**`-1.8 dBTP`**（严格 `<= -1.0 dBTP`）
  - 有效语音占比 `active_signal_ratio`：**`0.68 – 1.00`**（全部远超 `>= 0.55` 门槛）
  - `silent_count = 0`、`clipped_count = 0`、Gate G2 `check_audio_assets.py --strict`：**`PASS (entries=26, decoded=26, age_groups=7, blockers=0, warnings=0)`**。

---

## 5. Godot 4.8 `AudioStreamMicrophone` + `AudioEffectCapture` 实测验证

### 5.1 `tools/voice_probe/voice_probe.gd` 双驱动实测

在本机 `Godot Engine v4.8.stable.official.6b1d9928d` 上分别以默认 `Dummy` 与实时 `PulseAudio` 音频驱动执行 `voice_probe.gd`：

```text
# Dummy 驱动实测
PROBE godot=4.8-stable (official)
PROBE audio_driver=Dummy
PROBE mix_rate=44100.0
PROBE input_devices=["Default"]
PROBE isolated_bus_send=''
PROBE ogg_class=AudioStreamOggVorbis length=5.04
PROBE concurrent_playing=16
PROBE real_mic peak_db=-200.0 frames=86016 drops=0 spectrum_max=(0.0, 0.0)
PROBE fixture peak_db=-24.08 frames=69632 drops=0 rms=0.0351 spectrum_max=(0.027643, 0.027643)
PROBE verdict waveform_nonzero=true

# PulseAudio 驱动实测
PROBE audio_driver=PulseAudio
PROBE mix_rate=44100.0
PROBE input_devices=["Default"]
PROBE concurrent_playing=16
PROBE real_mic peak_db=-200.0 frames=81408 drops=0 spectrum_max=(0.0, 0.0)
PROBE fixture peak_db=-24.08 frames=66560 drops=0 rms=0.0359 spectrum_max=(0.027643, 0.027643)
PROBE verdict waveform_nonzero=true
```

**实测结论**：
- `AudioStreamMicrophone` + `AudioEffectCapture` 在 Godot 4.8 `Dummy` 与 `PulseAudio` 两种驱动下均 **0 丢帧（`drops=0`）**，捕获缓冲稳定送出 `66k–86k` 帧 PCM，`fixture` 信号 RMS 与频谱响应正常，且 16 路并发 `AudioStreamOggVorbis` 播放无异常。
- 无物理麦克风或 headless 环境下 `AudioStreamMicrophone` 静默返回 `-200 dB` 且不报错、不阻塞主线程，天然契合**零麦克风 100% 等价通关契约**。

### 5.2 `game/` 工程 9 总线与 26 条新 OGG 实测

1. **总线审计**（`godot --headless --path game --script .agents/skills/godot-audio/assets/check_audio_buses.gd`）：
   - `buses in layout: Master, Music, MusicDuck, Ambience, SFX, Voice_Close, Voice_Diegetic, UI, MicCapture; unknown bus references: 0`
2. **工程内 OGG 解码 + `MicCapture` 不变量实测**（`AudioStreamOggVorbis.load_from_file` 遍历 `res://assets/audio/voices/lines/*.ogg`）：
   - `GODOT_VERIFY_OK ogg_count=26 total_len=99.24 min_len=0.8 max_len=6.68 bus_count=9 mic_bus_idx=8 mic_muted=true mic_buf_sec=0.25`
3. **隐私与零落盘不变量**：
   - `bus/8` (`MicCapture`) 永久 `mute = true`，挂载 `AudioEffectCapture(buffer_length = 0.25)`；仅在内存中读取短窗能量并立即丢弃，不录盘、不上传、不做 ASR 或口音评判。
   - 零麦克风 / 静音模式下，所有吹气/轻哼/轻唤交互均由触感长按或短胶囊（`3–8` 字）等价触发，剧情与留暖结果 100% 相同。

---

## 6. 本批实产 26 条角色语音台词清册（`game/data/audio/hero_lines_manifest.json`）

| `cue_id` | 分支 ID | 参考 WAV ID | 总线 | 时长(s) | 停顿点 | LUFS | TP(dBTP) | 语音占比 | 推理(s) | 台词全文 |
| :--- | :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `p0_clerk_heat` | `convenience_clerk` | `young_male_008` | `Voice_Close` | 1.27 | — | -18.0 | -2.0 | 0.98 | 4.58 | 饭团要加热吗？ |
| `p0_clerk_hot` | `convenience_clerk` | `young_male_008` | `Voice_Close` | 1.05 | — | -18.5 | -1.9 | 1.00 | 3.07 | 好了，小心烫。 |
| `p0_clerk_bag` | `convenience_clerk` | `young_male_008` | `Voice_Close` | 0.79 | — | -18.7 | -1.8 | 1.00 | 2.82 | 袋子给你。 |
| `p0_clerk_cup` | `convenience_clerk` | `young_male_008` | `Voice_Close` | 1.53 | — | -18.2 | -1.9 | 1.00 | 2.94 | 这杯烫，慢点拿。 |
| `p0_voice_guning` | `xiaogu` | `adult_male_027` | `Voice_Close` | 3.97 | 1.20s | -18.0 | -1.9 | 0.75 | 5.97 | 到了回我一声。……不急。我先去热个饭。 |
| `p0_voice_laozhou` | `zhoushu` | `middle_male_038` | `Voice_Close` | 3.74 | 1.07s | -17.5 | -3.1 | 0.74 | 4.84 | 到了回我一声。……不急。伞我放门边了。 |
| `p0_voice_home_f` | `home_voice_f` | `middle_female_013` | `Voice_Close` | 3.65 | 1.23s | -18.1 | -2.0 | 0.73 | 7.12 | 到了回我一声。……不急。锅里还温着。 |
| `p0_voice_home_m` | `home_voice_m` | `middle_male_036` | `Voice_Close` | 3.34 | 1.11s | -18.0 | -2.2 | 0.68 | 4.71 | 到了回我一声。……不急。锅里还温着。 |
| `a3_vo_chen` | `chen_apo` | `elderly_female_002` | `Voice_Close` | 6.18 | 1.55s | -17.9 | -1.9 | 0.74 | 4.87 | 保温桶先放你那儿。……别急着洗。楼道灯我叫人看了，你慢慢走。 |
| `a3_vo_zhen` | `azhen` | `middle_female_020` | `Voice_Close` | 6.68 | 2.20s | -17.9 | -1.8 | 0.78 | 7.48 | 门口那个馒头是甜的。……今天不用回我。明早想吃，我再留。 |
| `a3_vo_zhou` | `zhoushu` | `middle_male_038` | `Voice_Close` | 4.70 | 2.02s | -18.0 | -3.3 | 0.73 | 5.13 | 伞我擦干了，放你门边。……明早路滑。不用还。 |
| `a3_vo_qiao` | `qiaoqiao` | `adult_female_008` | `Voice_Close` | 6.63 | 2.17s | -18.0 | -4.0 | 0.73 | 8.71 | 碗还热着，你先喝。……今天不用下来。奶粉彭哥送过了。 |
| `a3_vo_gu` | `xiaogu` | `adult_male_027` | `Voice_Close` | 6.63 | 2.07s | -17.9 | -1.9 | 0.80 | 6.56 | 路过那家店，买多了一份。……放楼下柜子了。你今天不想见面，也行。 |
| `a3_vo_gu_lock` | `xiaogu` | `adult_male_027` | `Voice_Close` | 6.23 | 1.32s | -17.7 | -1.9 | 0.76 | 7.92 | 今天不用解释。……想坐会儿，我在一楼。想一个人待着，也行。 |
| `a3_vo_self` | `pengge` | `adult_male_011` | `Voice_Close` | 4.61 | 1.79s | -17.3 | -1.9 | 0.69 | 7.05 | 碗在门边，还温着。……你先吃。不用回我。 |
| `a3_vo_cantonese_auntie` | `cantonese_auntie` | `yue_female_005` | `Voice_Close` | 6.64 | 1.49s | -17.8 | -1.8 | 0.83 | 8.25 | 個保溫桶你先放住。……唔使急住洗。樓梯燈我叫人睇過，你慢慢行。 |
| `a2_chen_garlic` | `chen_apo` | `elderly_female_002` | `Voice_Close` | 3.66 | — | -18.1 | -2.1 | 0.84 | 2.89 | 帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。 |
| `a2_azhen_porridge` | `azhen` | `middle_female_020` | `Voice_Close` | 3.63 | — | -17.8 | -2.7 | 0.91 | 4.32 | 粥还热着，你先把这碗喝完。你坐你的。 |
| `a2_zhou_balcony` | `zhoushu` | `middle_male_038` | `Voice_Close` | 3.38 | — | -18.0 | -2.0 | 0.86 | 3.56 | 衣架收进来了，雨大了，别在外面站着。 |
| `a2_xiaogu_stair` | `xiaogu` | `adult_male_027` | `Voice_Close` | 2.71 | — | -17.9 | -2.0 | 0.87 | 4.30 | 灯修到几点？今晚吃啥，不急。 |
| `a2_qiaoqiao_bottle` | `qiaoqiao` | `adult_female_008` | `Voice_Close` | 4.03 | — | -18.0 | -2.9 | 0.83 | 4.50 | 奶瓶掉了，谢谢啊。你今天吃过没有？ |
| `a2_pengge_greens` | `pengge` | `adult_male_011` | `Voice_Close` | 3.39 | — | -18.0 | -1.9 | 0.90 | 5.68 | 她不吃香菜，以前这菜要焯一下。 |
| `a1_night_radio_host` | `night_radio_host` | `adult_male_016` | `Voice_Diegetic` | 4.83 | — | -24.1 | -5.2 | 0.88 | 6.85 | 夜里十一点多，雨还在下，路过巷口的灯还亮着。 |
| `a2_cantonese_uncle` | `cantonese_uncle` | `yue_male_004` | `Voice_Diegetic` | 2.42 | — | -24.0 | -7.7 | 0.96 | 4.35 | 落大雨啦，記得帶傘，慢慢行。 |
| `a2_child_corridor` | `child_corridor` | `child_male_004` | `Voice_Diegetic` | 2.41 | — | -24.0 | -7.6 | 0.86 | 3.97 | 停电了，应急灯亮了。 |
| `a2_teen_corridor` | `teen_corridor` | `teen_male_068` | `Voice_Diegetic` | 1.35 | — | -24.0 | -9.2 | 0.93 | 3.38 | 二十分钟，来电了。 |
