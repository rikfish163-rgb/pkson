# 音频部门内部接口冻结（audio-dir 拥有，audio-1..5 只读）

## 1. 路径与命名
- 全部正式包音频 **OGG Vorbis only**（`ffmpeg -c:a libvorbis -q:a 4~5`），禁止 `.wav`，禁止出现 `boing` / `slam_confetti`。
- Foley：`res://assets/audio/sfx_ogg/<cue_id 小写>.ogg`，例 `FOLEY_WOOD_TILE_PICK` → `foley_wood_tile_pick.ogg`；`UI_BUTTON_WOOD_CLICK` → `ui_button_wood_click.ogg`；`VOICE_NEIGHBOR_MURMUR` → `voice_neighbor_murmur.ogg`。
- **48 个 cue_id 以 `docs/game_design_v8/modules/15_audio_music_soundscape.md` §4.2 为准**。其中 4 条复用现有文件（audio-2 不生成）：
  - `FOLEY_CERAMIC_BOWL_TAP` → `res://assets/audio/ambient/sfx_ceramic_tap.ogg`
  - `FOLEY_LAMP_PULL_SWITCH` → `res://assets/audio/ambient/sfx_lamp_click.ogg`
  - `FOLEY_PAPER_FOLD_CREASE` → `res://assets/audio/ambient/sfx_paper_rustle.ogg`
  - `VOICE_RADIO_FORECAST` → `res://assets/audio/curated_voices/rain_forecast.ogg`
  其余 **44 条由 audio-2 手工合成**到 `sfx_ogg/`（`FOLEY_ROOM_BREATH_SOFT` 为 <=3.5s 的柔和空气，无滴答；`VOICE_NEIGHBOR_MURMUR` 为合成滤波噪声咕哝，无语义词）。所有单发 Foley 时长 <= 4.0s，电平峰值 <= -1.0 dBFS，24000~44100 Hz 单声道。
- 环境音 5 相：`res://assets/audio/ambient/{rain_night,room_warm,overcast,dusk,morning_breeze}_loop.ogg`（night/lamp/morning 已存在；overcast、dusk 由 audio-3 生成；lamp→room_warm，night→rain_night，morning→morning_breeze）。
- 配乐 4 轨（audio-4）：`res://assets/audio/music/{L0_breath,L1_felt_piano,L2_warm_cello,L3_morning_strings}.ogg`，严格等长 **32.000s**，D 大调五声，**75 BPM / 4/4 / 10 小节 = 32.000s**（72 BPM 无法整拍闭环，故定 75）。立体声 44100Hz。
- 层挂载总线：L0→`Ambience`，L1/L2/L3→`BGM`。

## 2. 总线（audio-1 的 default_bus_layout.tres）
索引顺序固定：0 Master, 1 BGM, 2 Ambience, 3 SFX, 4 UI, 5 Voice，其余 send 均为 Master。
Master：Limiter(ceiling -0.3dB)。Ambience：LowPassFilter。SFX：Compressor。Voice：BandPass 近似(HighPass 300 + LowPass 3400)。Ambience/Reverb 轻混响可放 SFX（极小 wet）。默认音量 BGM -6, Ambience -10, SFX -2, UI -4, Voice -5。

## 3. audio_cues.json 模式（audio-1 产出，audio-5 消费）
```json
{
  "version": "8.0.6",
  "sfx": {
    "FOLEY_WOOD_TILE_PICK": {
      "file": "res://assets/audio/sfx_ogg/foley_wood_tile_pick.ogg",
      "bus": "SFX", "volume_db": -4.0, "pitch_jitter": 0.06,
      "critical": false, "priority": 1,
      "caption": "木牌被輕輕拿起", "quad": "QUAD_DESK",
      "visual": "paper_edge_tremor", "haptic": {"ms": 15, "amp": 0.2}
    }
  },
  "legacy_aliases": {"click": "UI_BUTTON_WOOD_CLICK", "forecast": "VOICE_RADIO_FORECAST", "...": "..."},
  "ambience": {"night": {"file": "...", "bus": "Ambience", "volume_db": -11.0, "lpf_hz": 1800, "caption": "..."}, "lamp": {}, "overcast": {}, "dusk": {}, "morning": {}},
  "music": {"bpm": 75, "beats_per_bar": 4, "bars": 10, "loop_sec": 32.0,
            "layers": [{"id": "L0", "file": "...", "bus": "Ambience", "base_db": -12.0, "mute_db": -60.0}, "... L1 L2 L3"]},
  "cursor_levels": [{"level": 1, "base_pitch": 1.18, "base_vol_db": -7.0, "lpf_hz": 4200}, "... 5 entries"],
  "ducking": {"voice": {...}, "sfx_critical": {...}}
}
```
- `caption` 必填且非空（静音字幕；`quad` 必填四象限之一；`visual` 取自 `ripple_amber | paper_edge_tremor | red_frame_flash | wedge_lock_glow | spark_nail | thread_recoil | dim_world | seal_wave | radio_caption | none_ambient`；`haptic` 可为 null）。
- `VOICE_RADIO_FORECAST.caption` = `更晚可能會有更大的雨勢`（精確，不加改動），`speaker_label`: `窗外電台`。
- `legacy_aliases` 必须覆盖旧 Sfx 名：click→UI_BUTTON_WOOD_CLICK, crack→FOLEY_PEN_STRIKE_COMMIT, boing→FOLEY_WOOD_SPRING_BACK, scratch→FOLEY_PEN_STRIKE_HOLD, screech→FOLEY_THREAD_TENSION, slam_confetti→FOLEY_IMPRINT_STAMP_RESONANCE, page_flip→FOLEY_PAGE_TURN_JOURNAL, unlock→FOLEY_CURSOR_PULSE_LV, thud→FOLEY_WOOD_TILE_DROP, key_slam→FOLEY_ENTER_KEY_SLAM, printer→FOLEY_PRINTER_RECEIPT, ceramic_tap→FOLEY_CERAMIC_BOWL_TAP, paper_rustle→FOLEY_PAPER_FOLD_CREASE, lamp_click→FOLEY_LAMP_PULL_SWITCH, forecast→VOICE_RADIO_FORECAST。**别名映射目标文件不得是 .wav，不含 boing/slam_confetti 文件名。**
- 注意 `boing`/`slam_confetti` 仅作为**旧调用名**出现在 alias 键里；该两键对应的值是新 cue，文件路径不含这两个词。JSON 中任何 `file` 值不得包含 `.wav`、`boing`、`slam_confetti`。

## 4. AudioDirector 公共 API（audio-5）
`play(sound_name, volume_db=-4.0, pitch_jitter=0.08, base_pitch=1.0)`（sound_name 可为旧名/别名/cue_id）、`play_cue(cue_id, world_pos=Vector3.ZERO, volume_db_offset=0.0)`、`ambience(phase)`、`set_ambience_state(phase, quadrant, weather_intensity)`、`sync_narrative_score(act_index, committed_count, is_retreat_aftermath)`、`play_ritual_cue(ritual_id, stage)`、`play_finale_matchcut_cue(beat_index, time_sec)`、`set_muted/is_muted/finish`、`get_bus_volumes()/set_bus_volume(name, linear)`、`has_output`。信号通过 `get_node_or_null("/root/EventBus")` 发 `visual_audio_cue(cue_id, caption_text, quad_id, world_pos)`（缺 EventBus 时本地同名信号兜底）。Dummy 驱动时仍发 visual_audio_cue。禁止 preload 不存在文件；一律 `ResourceLoader.exists` + `load`；字典 `.get()`。
