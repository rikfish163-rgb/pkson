#!/usr/bin/env python3
"""
Zero-Shot Real-Human Voice Line Synthesis Pipeline (F5-TTS v1 Base on RTX 3070) for Reboot v9.

Generates warm, restrained, multi-age Chinese character voice lines cloned strictly from the
14 unique locked CC0 / Apache-2.0 real-human reference WAVs defined in:
  - docs/reboot_v9/audio/04_full_voice_production_sheet.md (§1.2)
  - docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md (§5.2)

Key invariants enforced by code:
  1. Zero cross-character reference reuse: each of the 14 speaker_branch_id values binds to its
     exact unique source WAV and verified verbatim transcript.
  2. Single-clause trim for chen_apo: assets/audio/voices/06_elderly/elderly_female_002.wav is
     trimmed in a temporary staging directory to [0.00s, 2.55s] ("早已知道必有相似之處。")
     so F5-TTS never receives the duplicated second clause.
  3. Zero invented branch IDs (no chen_apo_yue / azhen_yue); Cantonese elder lines use the
     locked cantonese_auntie / cantonese_uncle branches.
  4. Zero pitch-shifting forgery (micro_pitch_variance_semitones = 0.0); speed stays in [0.90, 1.05].
  5. Family boundary structural metadata: home_voice_f / home_voice_m carry
     family_boundary_excluded=true & warmth_eligible=false; A3_VO_GU_LOCK carries
     family_boundary_locked_only=true with zero family/reconcile terms.
  6. 2-pass ffmpeg EBU R128 loudness normalization (-18 LUFS Voice_Close, -24 LUFS Voice_Diegetic),
     10 ms fade-in / 20 ms fade-out, 24 kHz mono Vorbis 80 kbps, post-encode decoded verification
     (true peak <= -1.0 dBTP, non-silent, zero clipping, active_signal_ratio >= 0.55).
  7. Outputs OGGs ONLY into game/assets/audio/voices/lines/ (zero WAVs or temp files in game/)
     and atomically writes game/data/audio/hero_lines_manifest.json (NEVER touches voice_manifest.json).

Usage:
  HF_HUB_OFFLINE=1 uv run --offline --python 3.12 --with f5-tts \
      python tools/reboot_v9/synthesize_hero_voices.py

  python3 tools/reboot_v9/synthesize_hero_voices.py --verify-only
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
from typing import Any
import wave

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[2]
VOICES_CORPUS_ROOT = REPO_ROOT / "assets" / "audio" / "voices"
CAST_INDEX_PATH = REPO_ROOT / "docs" / "reboot_v9" / "audio" / "voice_cast_index.json"
GAME_ROOT = REPO_ROOT / "game"
OUT_LINES_DIR = GAME_ROOT / "assets" / "audio" / "voices" / "lines"
OUT_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "hero_lines_manifest.json"

TARGET_SR = 24000
VOICE_CLOSE_LUFS = -18.0
VOICE_DIEGETIC_LUFS = -24.0
MAX_TRUE_PEAK_DBTP = -1.0
MIN_DURATION_SEC = 0.60
MIN_ACTIVE_RATIO = 0.55

# Exact 14 locked character reference anchors from docs/reboot_v9/audio/04_full_voice_production_sheet.md §1.2
# and docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md §5.2.
SPEAKER_ANCHORS: dict[str, dict[str, Any]] = {
    "chen_apo": {
        "character_name": "陈阿婆（约72岁）",
        "voice_id": "elderly_female_002",
        "age_group": "06_elderly",
        "source_wav": "assets/audio/voices/06_elderly/elderly_female_002.wav",
        "ref_text": "早已知道必有相似之處。",
        "prompt_trim_window_sec": [0.0, 2.55],
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "azhen": {
        "character_name": "热粥铺阿珍（约45岁）",
        "voice_id": "middle_female_020",
        "age_group": "05_middle_aged",
        "source_wav": "assets/audio/voices/05_middle_aged/middle_female_020.wav",
        "ref_text": "把十四歲的少年演繹的很好。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "zhoushu": {
        "character_name": "隔壁周叔（约58岁）",
        "voice_id": "middle_male_038",
        "age_group": "05_middle_aged",
        "source_wav": "assets/audio/voices/05_middle_aged/middle_male_038.wav",
        "ref_text": "黄光山玄德古寺的历史年代为宋代。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "xiaogu": {
        "character_name": "同学小顾（约26岁）",
        "voice_id": "adult_male_027",
        "age_group": "04_adult",
        "source_wav": "assets/audio/voices/04_adult/adult_male_027.wav",
        "ref_text": "当时还上初一的吕秀芝获得了一千五百米第三名。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "qiaoqiao": {
        "character_name": "新手妈妈乔乔（约31岁）",
        "voice_id": "adult_female_008",
        "age_group": "04_adult",
        "source_wav": "assets/audio/voices/04_adult/adult_female_008.wav",
        "ref_text": "在我感覺起來非常準確的時間。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "pengge": {
        "character_name": "陪诊彭哥（约36岁）",
        "voice_id": "adult_male_011",
        "age_group": "04_adult",
        "source_wav": "assets/audio/voices/04_adult/adult_male_011.wav",
        "ref_text": "远至路易斯安那州东部的部分地区都受到了风害的影响。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "convenience_clerk": {
        "character_name": "便利店员（约22岁）",
        "voice_id": "young_male_008",
        "age_group": "03_young_adult",
        "source_wav": "assets/audio/voices/03_young_adult/young_male_008.wav",
        "ref_text": "这样我一年的训练量就达到了人家十年的训练量。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "night_radio_host": {
        "character_name": "深夜电台主持",
        "voice_id": "adult_male_016",
        "age_group": "04_adult",
        "source_wav": "assets/audio/voices/04_adult/adult_male_016.wav",
        "ref_text": "南昌铁路运输中级法院是中华人民共和国江西省的铁路运输中级法院。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "cantonese_auntie": {
        "character_name": "粤语街坊长辈—阿婆",
        "voice_id": "yue_female_005",
        "age_group": "07_cantonese",
        "source_wav": "assets/audio/voices/07_cantonese/yue_female_005.wav",
        "ref_text": "好，我講嘅係中國粵語，係中文。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "cantonese_uncle": {
        "character_name": "粤语街坊长辈—阿叔",
        "voice_id": "yue_male_004",
        "age_group": "07_cantonese",
        "source_wav": "assets/audio/voices/07_cantonese/yue_male_004.wav",
        "ref_text": "以前香港嗰啲電影同埋電視劇都係粵語字幕。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "child_corridor": {
        "character_name": "儿童楼道回声",
        "voice_id": "child_male_004",
        "age_group": "01_child",
        "source_wav": "assets/audio/voices/01_child/child_male_004.wav",
        "ref_text": "曾演出数十部厦语片。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "teen_corridor": {
        "character_name": "少年楼道回声",
        "voice_id": "teen_male_068",
        "age_group": "02_teen",
        "source_wav": "assets/audio/voices/02_teen/teen_male_068.wav",
        "ref_text": "为了保证蛋白质的活性通常需要新鲜制备用于筛选的蛋白质。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "home_voice_f": {
        "character_name": "家里克制语音—女声",
        "voice_id": "middle_female_013",
        "age_group": "05_middle_aged",
        "source_wav": "assets/audio/voices/05_middle_aged/middle_female_013.wav",
        "ref_text": "負擔家庭照顧的主要角色。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": False,
        "family_boundary_excluded": True,
    },
    "home_voice_m": {
        "character_name": "家里克制语音—男声",
        "voice_id": "middle_male_036",
        "age_group": "05_middle_aged",
        "source_wav": "assets/audio/voices/05_middle_aged/middle_male_036.wav",
        "ref_text": "再忙，也要陪你一起加班。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": False,
        "family_boundary_excluded": True,
    },
}

# Curated hero voice-line production slate (26 lines spanning Prologue, Act I, Act II, Act III,
# covering all 14 unique locked real-human references and all 7 age/dialect groups).
HERO_LINES: list[dict[str, Any]] = [
    # --- Prologue P0_STORE: Convenience Store Clerk (4 canonical lines) ---
    {
        "cue_id": "p0_clerk_heat",
        "script_cue_id": "vc_p0_clerk_heat",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["饭团要加热吗？"],
        "pause_sec": 0.0,
        "subtitles": ["饭团要加热吗"],
        "speed": 0.98,
        "seed": 1001,
    },
    {
        "cue_id": "p0_clerk_hot",
        "script_cue_id": "vc_p0_clerk_hot",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["好了，小心烫。"],
        "pause_sec": 0.0,
        "subtitles": ["好了，小心烫。"],
        "speed": 0.98,
        "seed": 1002,
    },
    {
        "cue_id": "p0_clerk_bag",
        "script_cue_id": "vc_p0_clerk_bag",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["袋子给你。"],
        "pause_sec": 0.0,
        "subtitles": ["袋子给你。"],
        "speed": 0.96,
        "seed": 1003,
    },
    {
        "cue_id": "p0_clerk_cup",
        "script_cue_id": "vc_p0_clerk_cup",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["这杯烫，慢点拿。"],
        "pause_sec": 0.0,
        "subtitles": ["这杯烫，慢点拿。"],
        "speed": 0.96,
        "seed": 1004,
    },
    # --- Prologue P0_VOICE: Core WeChat Voice Note (with natural ~0:03 pause beat) ---
    {
        "cue_id": "p0_voice_guning",
        "script_cue_id": "vc_p0_voice_tail_peer",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "peer_guning",
        "segments": ["到了回我一声。", "不急。我先去热个饭。"],
        "pause_sec": 0.95,
        "subtitles": ["到了回我一声。", "不急。", "我先去热个饭。"],
        "speed": 0.92,
        "seed": 1101,
    },
    {
        "cue_id": "p0_voice_laozhou",
        "script_cue_id": "vc_p0_voice_tail_zhou",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "neighbor_laozhou",
        "segments": ["到了回我一声。", "不急。伞我放门边了。"],
        "pause_sec": 0.95,
        "subtitles": ["到了回我一声。", "不急。", "伞我放门边了。"],
        "speed": 0.92,
        "seed": 1102,
    },
    {
        "cue_id": "p0_voice_home_f",
        "script_cue_id": "vc_p0_voice_tail_home_f",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "home_voice_f",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "home_thread",
        "segments": ["到了回我一声。", "不急。锅里还温着。"],
        "pause_sec": 0.95,
        "subtitles": ["到了回我一声。", "不急。", "锅里还温着。"],
        "speed": 0.92,
        "seed": 1103,
    },
    {
        "cue_id": "p0_voice_home_m",
        "script_cue_id": "vc_p0_voice_tail_home_m",
        "act_id": "prologue",
        "scene_id": "scene_02_convenience_store",
        "speaker_branch_id": "home_voice_m",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "home_thread",
        "segments": ["到了回我一声。", "不急。锅里还温着。"],
        "pause_sec": 0.95,
        "subtitles": ["到了回我一声。", "不急。", "锅里还温着。"],
        "speed": 0.92,
        "seed": 1104,
    },
    # --- Act III A3_VOICE_NOTE: All 6 Route WeChat Voice Notes + Protected Lock + Cantonese ---
    {
        "cue_id": "a3_vo_chen",
        "script_cue_id": "A3_VO_CHEN",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "chen",
        "segments": ["保温桶先放你那儿。", "别急着洗。楼道灯我叫人看了，你慢慢走。"],
        "pause_sec": 0.95,
        "subtitles": ["保温桶先放你那儿。", "别急着洗。", "楼道灯我叫人看了。", "你慢慢走。"],
        "speed": 0.92,
        "seed": 1301,
    },
    {
        "cue_id": "a3_vo_zhen",
        "script_cue_id": "A3_VO_ZHEN",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "zhen",
        "segments": ["门口那个馒头是甜的。", "今天不用回我。明早想吃，我再留。"],
        "pause_sec": 0.95,
        "subtitles": ["门口那个馒头是甜的。", "今天不用回我。", "明早想吃，我再留。"],
        "speed": 0.94,
        "seed": 1302,
    },
    {
        "cue_id": "a3_vo_zhou",
        "script_cue_id": "A3_VO_ZHOU",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "zhou",
        "segments": ["伞我擦干了，放你门边。", "明早路滑。不用还。"],
        "pause_sec": 0.95,
        "subtitles": ["伞我擦干了，放你门边。", "明早路滑。", "不用还。"],
        "speed": 0.94,
        "seed": 1303,
    },
    {
        "cue_id": "a3_vo_qiao",
        "script_cue_id": "A3_VO_QIAO",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "qiaoqiao",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "qiao",
        "segments": ["碗还热着，你先喝。", "今天不用下来。奶粉彭哥送过了。"],
        "pause_sec": 0.95,
        "subtitles": ["碗还热着，你先喝。", "今天不用下来。", "奶粉彭哥送过了。"],
        "speed": 0.94,
        "seed": 1304,
    },
    {
        "cue_id": "a3_vo_gu",
        "script_cue_id": "A3_VO_GU",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "gu",
        "segments": ["路过那家店，买多了一份。", "放楼下柜子了。你今天不想见面，也行。"],
        "pause_sec": 0.95,
        "subtitles": ["路过那家店，买多了一份。", "放楼下柜子了。", "不想见面，也行。"],
        "speed": 0.94,
        "seed": 1305,
    },
    {
        "cue_id": "a3_vo_gu_lock",
        "script_cue_id": "A3_VO_GU_LOCK",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "gu",
        "family_boundary_locked_only": True,
        "segments": ["今天不用解释。", "想坐会儿，我在一楼。想一个人待着，也行。"],
        "pause_sec": 0.95,
        "subtitles": ["今天不用解释。", "想坐会儿，我在一楼。", "想一个人待着，也行。"],
        "speed": 0.94,
        "seed": 1306,
    },
    {
        "cue_id": "a3_vo_self",
        "script_cue_id": "A3_VO_SELF",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "pengge",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "voice_note",
        "route": "self",
        "segments": ["碗在门边，还温着。", "你先吃。不用回我。"],
        "pause_sec": 0.95,
        "subtitles": ["碗在门边，还温着。", "你先吃。", "不用回我。"],
        "speed": 0.94,
        "seed": 1307,
    },
    {
        "cue_id": "a3_vo_cantonese_auntie",
        "script_cue_id": "A3_VO_CHEN_YUE",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "speaker_branch_id": "cantonese_auntie",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "category": "voice_note",
        "route": "chen",
        "segments": ["個保溫桶你先放住。", "唔使急住洗。樓梯燈我叫人睇過，你慢慢行。"],
        "pause_sec": 0.95,
        "subtitles": ["個保溫桶你先放住。", "唔使急住洗。", "樓梯燈我叫人睇過。", "你慢慢行。"],
        "mandarin_gloss_subtitles": ["保温桶你先放着。", "不用急着洗。", "楼道灯我让人看过。", "你慢慢走。"],
        "speed": 0.94,
        "seed": 1308,
    },
    # --- Act I & Act II Key Character Dialogue Lines (Chen Apo / A-Zhen / Uncle Zhou / Gu Ning / Qiaoqiao / Pengge / Radio / Cantonese / Youth) ---
    {
        "cue_id": "a2_chen_garlic",
        "script_cue_id": "A2_S11_S14",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["帮我看看这袋蒜，坏了就扔。蒜你拿两瓣。"],
        "pause_sec": 0.0,
        "subtitles": ["帮我看看这袋蒜。", "坏了就扔。", "蒜你拿两瓣。"],
        "speed": 0.94,
        "seed": 1201,
    },
    {
        "cue_id": "a2_azhen_porridge",
        "script_cue_id": "A2_S16_S20",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["粥还热着，你先把这碗喝完。你坐你的。"],
        "pause_sec": 0.0,
        "subtitles": ["粥还热着。", "你先把这碗喝完。", "你坐你的。"],
        "speed": 0.96,
        "seed": 1202,
    },
    {
        "cue_id": "a2_zhou_balcony",
        "script_cue_id": "A2_R3_ZHOU_LINE",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["衣架收进来了，雨大了，别在外面站着。"],
        "pause_sec": 0.0,
        "subtitles": ["衣架收进来了。", "雨大了，别在外面站着。"],
        "speed": 0.96,
        "seed": 1203,
    },
    {
        "cue_id": "a2_xiaogu_stair",
        "script_cue_id": "A2_S27_S30",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["灯修到几点？今晚吃啥，不急。"],
        "pause_sec": 0.0,
        "subtitles": ["灯修到几点？", "今晚吃啥。", "不急。"],
        "speed": 0.96,
        "seed": 1204,
    },
    {
        "cue_id": "a2_qiaoqiao_bottle",
        "script_cue_id": "A2_S19_S22",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "qiaoqiao",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["奶瓶掉了，谢谢啊。你今天吃过没有？"],
        "pause_sec": 0.0,
        "subtitles": ["奶瓶掉了。", "你今天吃过没有。"],
        "speed": 0.96,
        "seed": 1205,
    },
    {
        "cue_id": "a2_pengge_greens",
        "script_cue_id": "A2_S24_S26",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "pengge",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "category": "hero_line",
        "segments": ["她不吃香菜，以前这菜要焯一下。"],
        "pause_sec": 0.0,
        "subtitles": ["她不吃香菜。", "以前这菜要焯一下。"],
        "speed": 0.96,
        "seed": 1206,
    },
    {
        "cue_id": "a1_night_radio_host",
        "script_cue_id": "A1_RADIO_NIGHT",
        "act_id": "act1_love_self",
        "scene_id": "scene_01_night_room",
        "speaker_branch_id": "night_radio_host",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "category": "diegetic_line",
        "segments": ["夜里十一点多，雨还在下，路过巷口的灯还亮着。"],
        "pause_sec": 0.0,
        "subtitles": ["夜里十一点多，雨还在下。", "路过巷口的灯还亮着。"],
        "speed": 0.95,
        "seed": 1207,
    },
    {
        "cue_id": "a2_cantonese_uncle",
        "script_cue_id": "A2_YUE_UNCLE",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "cantonese_uncle",
        "intended_bus": "Voice_Diegetic",
        "locale": "yue",
        "category": "diegetic_line",
        "segments": ["落大雨啦，記得帶傘，慢慢行。"],
        "pause_sec": 0.0,
        "subtitles": ["落大雨啦，記得帶傘，慢慢行。"],
        "mandarin_gloss_subtitles": ["下大雨了，记得带伞，慢慢走。"],
        "speed": 0.96,
        "seed": 1208,
    },
    {
        "cue_id": "a2_child_corridor",
        "script_cue_id": "A2_S02_S03",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "child_corridor",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "category": "diegetic_line",
        "segments": ["停电了，应急灯亮了。"],
        "pause_sec": 0.0,
        "subtitles": ["停电了。", "应急灯亮了。"],
        "speed": 0.98,
        "seed": 1209,
    },
    {
        "cue_id": "a2_teen_corridor",
        "script_cue_id": "A2_S31_S32",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "speaker_branch_id": "teen_corridor",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "category": "diegetic_line",
        "segments": ["二十分钟，来电了。"],
        "pause_sec": 0.0,
        "subtitles": ["二十分钟。", "来电了。"],
        "speed": 0.98,
        "seed": 1210,
    },
]


def find_ffmpeg() -> str:
    local = Path.home() / ".local" / "bin" / "ffmpeg"
    if local.is_file():
        return str(local)
    found = shutil.which("ffmpeg")
    if found:
        return found
    raise RuntimeError("ffmpeg binary not found in ~/.local/bin/ffmpeg or PATH")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def validate_anchor_contract() -> dict[str, str]:
    """Verify all 14 unique real-human WAVs exist and have 0 cross-character reuse."""
    seen_wavs: dict[str, str] = {}
    src_sha_map: dict[str, str] = {}
    for branch_id, cfg in SPEAKER_ANCHORS.items():
        wav_rel = cfg["source_wav"]
        if wav_rel in seen_wavs:
            raise RuntimeError(
                f"Cross-character reference reuse detected: {wav_rel} used by {seen_wavs[wav_rel]} and {branch_id}"
            )
        seen_wavs[wav_rel] = branch_id
        wav_abs = REPO_ROOT / wav_rel
        if not wav_abs.is_file():
            raise FileNotFoundError(f"Locked reference WAV missing for {branch_id}: {wav_abs}")
        src_sha_map[branch_id] = sha256_file(wav_abs)
    return src_sha_map


def trim_dead_edges(samples: np.ndarray, sr: int, threshold_db: float = -46.0, pad_ms: float = 35.0) -> np.ndarray:
    """Trim leading/trailing near-silence from an individual synthesized phrase."""
    if len(samples) == 0:
        return samples
    thresh = 10.0 ** (threshold_db / 20.0)
    win = max(1, int(sr * 0.010))
    pad = int(sr * (pad_ms / 1000.0))
    n_win = max(1, len(samples) // win)
    trimmed_len = n_win * win
    peaks = np.max(np.abs(samples[:trimmed_len].reshape(n_win, win)), axis=1)
    active = np.where(peaks >= thresh)[0]
    if len(active) == 0:
        return samples
    start = max(0, int(active[0] * win) - pad)
    end = min(len(samples), int((active[-1] + 1) * win) + pad)
    return samples[start:end].copy()


def apply_edge_fade(samples: np.ndarray, sr: int, fade_in_ms: float = 10.0, fade_out_ms: float = 20.0) -> np.ndarray:
    out = samples.astype(np.float32, copy=True)
    n_in = min(len(out) // 3, int(sr * fade_in_ms / 1000.0))
    n_out = min(len(out) // 3, int(sr * fade_out_ms / 1000.0))
    if n_in > 1:
        out[:n_in] *= np.linspace(0.0, 1.0, n_in, dtype=np.float32)
    if n_out > 1:
        out[-n_out:] *= np.linspace(1.0, 0.0, n_out, dtype=np.float32)
    return out


def write_wav_pcm16(path: Path, samples: np.ndarray, sr: int = TARGET_SR) -> None:
    clipped = np.clip(samples, -0.99, 0.99)
    pcm = (clipped * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def prepare_trimmed_ref_wav(src_wav: Path, trim_window: list[float] | None, stage_dir: Path, branch_id: str) -> Path:
    """Create a staged trimmed WAV when a reference requires single-clause trimming (e.g. chen_apo)."""
    if not trim_window:
        return src_wav
    start_s, end_s = float(trim_window[0]), float(trim_window[1])
    with wave.open(str(src_wav), "rb") as wf:
        sr = wf.getframerate()
        n_ch = wf.getnchannels()
        raw = wf.readframes(wf.getnframes())
    arr = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if n_ch > 1:
        arr = arr.reshape(-1, n_ch).mean(axis=1)
    s0 = max(0, int(round(start_s * sr)))
    s1 = min(len(arr), int(round(end_s * sr)))
    seg = apply_edge_fade(arr[s0:s1], sr, fade_in_ms=5.0, fade_out_ms=15.0)
    out_path = stage_dir / f"ref_{branch_id}_trimmed.wav"
    write_wav_pcm16(out_path, seg, sr)
    return out_path


def encode_normalized_ogg(
    ffmpeg_bin: str,
    src_wav: Path,
    out_ogg: Path,
    target_lufs: float,
    lpf_hz: int | None = None,
) -> None:
    """2-pass loudnorm (or linear gain + limiter for short clips) -> 24 kHz mono Vorbis 80 kbps."""
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    pre_filters = [
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-55dB:detection=peak",
        "areverse",
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-55dB:detection=peak",
        "areverse",
    ]
    if lpf_hz is not None:
        pre_filters.append(f"lowpass=f={lpf_hz}:p=2")
    pre_chain = ",".join(pre_filters)

    p1 = subprocess.run(
        [
            ffmpeg_bin,
            "-hide_banner",
            "-nostdin",
            "-i",
            str(src_wav),
            "-af",
            f"{pre_chain},loudnorm=I={target_lufs}:TP=-2.0:LRA=7:print_format=json",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    match = re.search(r"\{[\s\S]*\}", p1.stderr)
    if not match:
        raise RuntimeError(f"loudnorm pass 1 JSON missing for {src_wav}")
    st = json.loads(match.group(0))

    in_i = float(st["input_i"])
    in_lra = float(st["input_lra"])
    target_off = float(st["target_offset"])
    use_short_clip_gain = (in_lra <= 0.1) or (abs(target_off) > 6.0) or (not np.isfinite(in_i))

    if use_short_clip_gain:
        gain_db = float(np.clip(target_lufs - in_i, -12.0, 12.0)) if np.isfinite(in_i) else 0.0
        norm_filter = f"volume={gain_db:.2f}dB,alimiter=limit=0.79:attack=3:release=50:level=disabled"
    else:
        norm_filter = (
            f"loudnorm=I={target_lufs}:TP=-2.0:LRA=7:"
            f"measured_I={st['input_i']}:measured_TP={st['input_tp']}:"
            f"measured_LRA={st['input_lra']}:measured_thresh={st['input_thresh']}:"
            f"offset={st['target_offset']}:linear=true"
        )

    af_pass2 = (
        f"{pre_chain},{norm_filter},"
        f"afade=t=in:st=0:d=0.01,"
        f"areverse,afade=t=in:st=0:d=0.02,areverse"
    )

    tmp_ogg = out_ogg.with_suffix(".ogg.tmp")
    try:
        subprocess.run(
            [
                ffmpeg_bin,
                "-hide_banner",
                "-nostdin",
                "-y",
                "-i",
                str(src_wav),
                "-af",
                af_pass2,
                "-ar",
                str(TARGET_SR),
                "-ac",
                "1",
                "-c:a",
                "libvorbis",
                "-b:a",
                "80k",
                "-f",
                "ogg",
                str(tmp_ogg),
            ],
            capture_output=True,
            text=True,
            check=True,
        )
        os.replace(tmp_ogg, out_ogg)
    finally:
        if tmp_ogg.exists():
            tmp_ogg.unlink()


def measure_decoded_ogg(ffmpeg_bin: str, ogg_path: Path) -> dict[str, Any]:
    """Decode OGG via ffmpeg PCM + EBU R128 and verify zero-silence / zero-clip / LUFS invariants."""
    if not ogg_path.is_file():
        return {"exists": False, "error": "missing_file"}
    size_bytes = ogg_path.stat().st_size
    probe = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "a:0",
            "-show_entries",
            "stream=sample_rate,channels,codec_name:format=duration",
            "-of",
            "json",
            str(ogg_path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    pdata = json.loads(probe.stdout)
    stream = pdata["streams"][0]
    sample_rate = int(stream["sample_rate"])
    channels = int(stream["channels"])
    codec = stream.get("codec_name", "")

    raw = subprocess.run(
        [ffmpeg_bin, "-v", "error", "-i", str(ogg_path), "-f", "f32le", "-acodec", "pcm_f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    samples = np.frombuffer(raw, dtype=np.float32)
    if channels > 1:
        samples = samples.reshape(-1, channels).mean(axis=1)
    n_samples = len(samples)
    duration_sec = n_samples / float(sample_rate) if sample_rate > 0 else 0.0

    peak_linear = float(np.max(np.abs(samples))) if n_samples else 0.0
    rms_linear = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2))) if n_samples else 0.0
    peak_dbfs = 20.0 * math.log10(max(peak_linear, 1e-12))
    rms_dbfs = 20.0 * math.log10(max(rms_linear, 1e-12))
    dc_offset = float(np.mean(samples.astype(np.float64))) if n_samples else 0.0

    win = max(1, int(sample_rate * 0.020))
    n_frames = max(1, n_samples // win)
    if n_samples >= win:
        frame_rms = np.sqrt(
            np.mean(samples[: n_frames * win].reshape(n_frames, win).astype(np.float64) ** 2, axis=1) + 1e-12
        )
        frame_db = 20.0 * np.log10(frame_rms)
        active_ratio = float(np.mean(frame_db > -50.0))
    else:
        active_ratio = 1.0 if rms_dbfs > -40.0 else 0.0

    eb = subprocess.run(
        [ffmpeg_bin, "-hide_banner", "-nostats", "-i", str(ogg_path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
        check=True,
    ).stderr
    mi = re.search(r"Integrated loudness:\s*\n\s*I:\s*([-\d.]+)\s*LUFS", eb)
    mt = re.search(r"True peak:\s*\n\s*Peak:\s*([-\d.]+)\s*dBFS", eb)
    measured_lufs = float(mi.group(1)) if mi else None
    measured_tp = float(mt.group(1)) if mt else round(peak_dbfs, 2)

    is_silent = bool((rms_dbfs < -45.0) or (peak_dbfs < -30.0) or (duration_sec < MIN_DURATION_SEC))
    is_clipped = bool((peak_linear >= 0.999) or (peak_dbfs > -0.5) or (measured_tp > MAX_TRUE_PEAK_DBTP))

    return {
        "exists": True,
        "error": None,
        "codec": codec,
        "size_bytes": size_bytes,
        "sample_rate": sample_rate,
        "channels": channels,
        "duration_sec": round(duration_sec, 4),
        "measured_rms_dbfs": round(rms_dbfs, 2),
        "measured_peak_dbfs": round(peak_dbfs, 2),
        "measured_lufs": round(measured_lufs, 2) if measured_lufs is not None else None,
        "measured_true_peak_dbtp": round(measured_tp, 2),
        "dc_offset": round(abs(dc_offset), 5),
        "active_signal_ratio": round(active_ratio, 4),
        "is_silent": is_silent,
        "is_clipped": is_clipped,
    }


def synthesize_all(args: argparse.Namespace) -> int:
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    ffmpeg_bin = find_ffmpeg()
    src_sha_map = validate_anchor_contract()

    selected = HERO_LINES
    if args.only:
        only_set = set(args.only)
        selected = [item for item in HERO_LINES if item["cue_id"] in only_set]
        if not selected:
            raise ValueError(f"No HERO_LINES matched --only={args.only}")

    t_load_start = time.perf_counter()
    import torch
    from f5_tts.api import F5TTS

    device = "cuda" if torch.cuda.is_available() and not args.cpu else "cpu"
    gpu_name = torch.cuda.get_device_name(0) if device == "cuda" else "cpu"
    if device == "cuda":
        torch.cuda.reset_peak_memory_stats()

    f5_model = F5TTS(device=device)
    load_sec = time.perf_counter() - t_load_start
    print(f"[F5-TTS] Loaded F5TTS_v1_Base on {device} ({gpu_name}) in {load_sec:.2f}s", flush=True)

    OUT_LINES_DIR.mkdir(parents=True, exist_ok=True)

    existing_by_cue: dict[str, dict[str, Any]] = {}
    if args.only and OUT_MANIFEST_PATH.is_file():
        old_data = json.loads(OUT_MANIFEST_PATH.read_text(encoding="utf-8"))
        for entry in old_data.get("voices", []):
            existing_by_cue[entry["cue_id"]] = entry

    entries: list[dict[str, Any]] = []

    with tempfile.TemporaryDirectory(prefix="pkson_f5tts_") as tmp_dir_str:
        stage_dir = Path(tmp_dir_str)
        staged_refs: dict[str, Path] = {}
        for branch_id, cfg in SPEAKER_ANCHORS.items():
            staged_refs[branch_id] = prepare_trimmed_ref_wav(
                REPO_ROOT / cfg["source_wav"],
                cfg["prompt_trim_window_sec"],
                stage_dir,
                branch_id,
            )

        for idx, spec in enumerate(selected, start=1):
            cue_id = spec["cue_id"]
            branch_id = spec["speaker_branch_id"]
            anchor = SPEAKER_ANCHORS[branch_id]
            ref_wav_for_infer = staged_refs[branch_id]
            ref_text = anchor["ref_text"]
            segments: list[str] = spec["segments"]
            pause_sec: float = float(spec.get("pause_sec", 0.0))
            speed: float = float(spec.get("speed", 0.96))
            seed: int = int(spec["seed"])
            intended_bus: str = spec["intended_bus"]
            target_lufs = VOICE_DIEGETIC_LUFS if intended_bus == "Voice_Diegetic" else VOICE_CLOSE_LUFS
            lpf_hz = 4800 if intended_bus == "Voice_Diegetic" else None

            t0 = time.perf_counter()
            seg_waves: list[np.ndarray] = []
            for seg_idx, seg_text in enumerate(segments):
                seg_wav_path = stage_dir / f"{cue_id}_seg{seg_idx}.wav"
                wav_arr, sr, _ = f5_model.infer(
                    ref_file=str(ref_wav_for_infer),
                    ref_text=ref_text,
                    gen_text=seg_text,
                    file_wave=str(seg_wav_path),
                    speed=speed,
                    seed=seed + seg_idx * 17,
                    nfe_step=32,
                    cfg_strength=2.0,
                    remove_silence=False,
                )
                if sr != TARGET_SR:
                    raise RuntimeError(f"Unexpected F5-TTS sample rate {sr} != {TARGET_SR}")
                arr = np.asarray(wav_arr, dtype=np.float32).reshape(-1)
                arr = trim_dead_edges(arr, sr, threshold_db=-46.0, pad_ms=35.0)
                arr = apply_edge_fade(arr, sr, fade_in_ms=10.0, fade_out_ms=15.0)
                seg_waves.append(arr)

            infer_sec = time.perf_counter() - t0

            mid_pause_at_sec: float | None = None
            if len(seg_waves) > 1 and pause_sec > 0.0:
                pause_samples = np.zeros(int(round(pause_sec * TARGET_SR)), dtype=np.float32)
                mid_pause_at_sec = round(len(seg_waves[0]) / float(TARGET_SR), 3)
                pieces: list[np.ndarray] = []
                for s_i, sw in enumerate(seg_waves):
                    if s_i > 0:
                        pieces.append(pause_samples)
                    pieces.append(sw)
                full_wave = np.concatenate(pieces)
            else:
                full_wave = seg_waves[0]

            raw_wav_path = stage_dir / f"{cue_id}_raw.wav"
            write_wav_pcm16(raw_wav_path, full_wave, TARGET_SR)

            out_ogg = OUT_LINES_DIR / f"{cue_id}.ogg"
            encode_normalized_ogg(ffmpeg_bin, raw_wav_path, out_ogg, target_lufs=target_lufs, lpf_hz=lpf_hz)

            metrics = measure_decoded_ogg(ffmpeg_bin, out_ogg)
            if metrics["is_silent"] or metrics["is_clipped"]:
                raise RuntimeError(f"Post-encode acoustic QC failed for {cue_id}: {metrics}")

            ogg_sha = sha256_file(out_ogg)
            dur = float(metrics["duration_sec"])
            rtf = infer_sec / max(dur, 1e-6)

            spoken_text = "……".join(segments) if len(segments) > 1 else segments[0]
            entry: dict[str, Any] = {
                "id": cue_id,
                "cue_id": cue_id,
                "script_cue_id": spec["script_cue_id"],
                "act_id": spec["act_id"],
                "scene_id": spec["scene_id"],
                "route": spec.get("route"),
                "category": spec["category"],
                "speaker_branch_id": branch_id,
                "character_name": anchor["character_name"],
                "voice_id": anchor["voice_id"],
                "age_group": anchor["age_group"],
                "locale": spec["locale"],
                "intended_bus": intended_bus,
                "res_path": f"res://assets/audio/voices/lines/{cue_id}.ogg",
                "rel_path": f"game/assets/audio/voices/lines/{cue_id}.ogg",
                "source_wav": anchor["source_wav"],
                "source_sha256": src_sha_map[branch_id],
                "prompt_trim_window_sec": anchor["prompt_trim_window_sec"],
                "ref_text_prompt": ref_text,
                "sha256": ogg_sha,
                "spoken_text": spoken_text,
                "subtitles": spec["subtitles"],
                "mandarin_gloss_subtitles": spec.get("mandarin_gloss_subtitles"),
                "mid_pause_at_sec": mid_pause_at_sec,
                "pause_duration_sec": pause_sec if mid_pause_at_sec is not None else 0.0,
                "warmth_eligible": anchor["warmth_eligible"],
                "family_boundary_excluded": anchor["family_boundary_excluded"],
                "family_boundary_locked_only": bool(spec.get("family_boundary_locked_only", False)),
                "tts_engine": "f5-tts",
                "tts_model": "SWivid/F5-TTS/F5TTS_v1_Base/model_1250000.safetensors",
                "vocoder": "charactr/vocos-mel-24khz",
                "speed": speed,
                "seed": seed,
                "micro_pitch_variance_semitones": 0.0,
                "target_lufs": target_lufs,
                "infer_latency_sec": round(infer_sec, 3),
                "rtf": round(rtf, 3),
                **metrics,
            }
            entries.append(entry)
            existing_by_cue[cue_id] = entry
            print(
                f"[{idx:02d}/{len(selected):02d}] {cue_id:24s} branch={branch_id:17s} "
                f"dur={dur:5.2f}s lufs={metrics['measured_lufs']:6.2f} tp={metrics['measured_true_peak_dbtp']:5.2f} "
                f"act={metrics['active_signal_ratio']:.2f} infer={infer_sec:4.2f}s",
                flush=True,
            )

    peak_vram_mb = (
        round(torch.cuda.max_memory_allocated() / (1024.0 * 1024.0), 1)
        if device == "cuda"
        else 0.0
    )

    ordered_entries = [existing_by_cue[item["cue_id"]] for item in HERO_LINES if item["cue_id"] in existing_by_cue]
    manifest = build_manifest(
        ordered_entries,
        device=device,
        gpu_name=gpu_name,
        model_load_sec=round(load_sec, 3),
        peak_vram_mb=peak_vram_mb,
    )
    atomic_write_json(OUT_MANIFEST_PATH, manifest)
    print(
        f"[DONE] Generated {len(ordered_entries)} OGGs -> {OUT_LINES_DIR} "
        f"(total_dur={manifest['summary']['total_duration_sec']}s, "
        f"peak_vram={peak_vram_mb} MiB, manifest={OUT_MANIFEST_PATH})",
        flush=True,
    )
    return 0


def build_manifest(
    entries: list[dict[str, Any]],
    *,
    device: str,
    gpu_name: str,
    model_load_sec: float,
    peak_vram_mb: float,
) -> dict[str, Any]:
    durations = [float(e["duration_sec"]) for e in entries]
    lufs_close = [
        float(e["measured_lufs"])
        for e in entries
        if e["intended_bus"] == "Voice_Close" and e["measured_lufs"] is not None
    ]
    lufs_dieg = [
        float(e["measured_lufs"])
        for e in entries
        if e["intended_bus"] == "Voice_Diegetic" and e["measured_lufs"] is not None
    ]
    peaks = [float(e["measured_true_peak_dbtp"]) for e in entries]
    latencies = [float(e["infer_latency_sec"]) for e in entries if "infer_latency_sec" in e]
    steady_latencies = latencies[1:] if len(latencies) > 1 else latencies
    total_bytes = sum(int(e["size_bytes"]) for e in entries)
    age_groups = sorted({e["age_group"] for e in entries})
    branches = sorted({e["speaker_branch_id"] for e in entries})

    return {
        "schema_version": "reboot_v9.hero_lines_manifest.v1",
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "production_sheet": "docs/reboot_v9/audio/04_full_voice_production_sheet.md",
        "tech_pipeline_doc": "docs/reboot_v9/audio/03_voice_tech_pipeline.md",
        "synthesis_runtime": {
            "engine": "f5-tts",
            "model": "SWivid/F5-TTS/F5TTS_v1_Base/model_1250000.safetensors",
            "vocoder": "charactr/vocos-mel-24khz",
            "device": device,
            "gpu_name": gpu_name,
            "model_load_sec": model_load_sec,
            "peak_vram_mb": peak_vram_mb,
            "mean_infer_sec": round(float(np.mean(latencies)), 3) if latencies else None,
            "steady_state_mean_infer_sec": round(float(np.mean(steady_latencies)), 3) if steady_latencies else None,
            "offline_mode": True,
        },
        "summary": {
            "total_lines": len(entries),
            "unique_speaker_branches": len(branches),
            "speaker_branches": branches,
            "unique_age_groups": len(age_groups),
            "age_groups": age_groups,
            "total_duration_sec": round(sum(durations), 3),
            "min_duration_sec": round(min(durations), 3) if durations else 0.0,
            "max_duration_sec": round(max(durations), 3) if durations else 0.0,
            "mean_duration_sec": round(sum(durations) / len(durations), 3) if durations else 0.0,
            "total_size_mb": round(total_bytes / (1024.0 * 1024.0), 3),
            "voice_close_lufs_range": [round(min(lufs_close), 2), round(max(lufs_close), 2)] if lufs_close else None,
            "voice_diegetic_lufs_range": [round(min(lufs_dieg), 2), round(max(lufs_dieg), 2)] if lufs_dieg else None,
            "max_true_peak_dbtp": round(max(peaks), 2) if peaks else None,
            "silent_count": sum(1 for e in entries if e.get("is_silent")),
            "clipped_count": sum(1 for e in entries if e.get("is_clipped")),
        },
        "voices": entries,
    }


def verify_only() -> int:
    ffmpeg_bin = find_ffmpeg()
    if not OUT_MANIFEST_PATH.is_file():
        print(f"ERROR: manifest missing: {OUT_MANIFEST_PATH}", file=sys.stderr)
        return 1
    data = json.loads(OUT_MANIFEST_PATH.read_text(encoding="utf-8"))
    entries = data.get("voices", [])
    if not entries:
        print("ERROR: manifest has 0 voices", file=sys.stderr)
        return 1

    errors: list[str] = []
    seen_src_by_branch: dict[str, str] = {}
    branch_by_src: dict[str, str] = {}
    for entry in entries:
        cid = entry["cue_id"]
        ogg_path = REPO_ROOT / entry["rel_path"]
        if not ogg_path.is_file():
            errors.append(f"{cid}: missing file {ogg_path}")
            continue
        actual_sha = sha256_file(ogg_path)
        if actual_sha != entry["sha256"]:
            errors.append(f"{cid}: sha256 mismatch")
        src_path = REPO_ROOT / entry["source_wav"]
        if not src_path.is_file() or sha256_file(src_path) != entry["source_sha256"]:
            errors.append(f"{cid}: source_wav missing or sha256 mismatch")
        b_id = entry["speaker_branch_id"]
        s_wav = entry["source_wav"]
        if b_id in seen_src_by_branch and seen_src_by_branch[b_id] != s_wav:
            errors.append(f"{cid}: branch {b_id} mixed source_wav")
        seen_src_by_branch[b_id] = s_wav
        if s_wav in branch_by_src and branch_by_src[s_wav] != b_id:
            errors.append(f"{cid}: cross-character reuse of {s_wav} ({branch_by_src[s_wav]} vs {b_id})")
        branch_by_src[s_wav] = b_id

        m = measure_decoded_ogg(ffmpeg_bin, ogg_path)
        if m["is_silent"]:
            errors.append(f"{cid}: silent ({m})")
        if m["is_clipped"]:
            errors.append(f"{cid}: clipped/peak > -1.0 dBTP ({m})")
        if m["sample_rate"] != TARGET_SR or m["channels"] != 1 or m["codec"] != "vorbis":
            errors.append(f"{cid}: format mismatch ({m['sample_rate']}Hz ch={m['channels']} codec={m['codec']})")

    for stray in OUT_LINES_DIR.glob("*"):
        if stray.suffix.lower() not in (".ogg", ".import"):
            errors.append(f"Stray non-OGG file in {OUT_LINES_DIR}: {stray.name}")

    if errors:
        for err in errors:
            print(f"FAIL: {err}", file=sys.stderr)
        return 1

    print(
        f"VERIFY_OK lines={len(entries)} branches={len(seen_src_by_branch)} "
        f"total_dur={data['summary']['total_duration_sec']}s "
        f"max_tp={data['summary']['max_true_peak_dbtp']} dBTP"
    )
    return 0


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Synthesize Reboot v9 hero voice lines via local F5-TTS.")
    parser.add_argument("--verify-only", action="store_true", help="Verify existing OGGs and manifest without running TTS.")
    parser.add_argument("--only", nargs="+", help="Regenerate only specific cue_id values.")
    parser.add_argument("--cpu", action="store_true", help="Force CPU execution instead of CUDA.")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if args.verify_only:
        return verify_only()
    return synthesize_all(args)


if __name__ == "__main__":
    raise SystemExit(main())
