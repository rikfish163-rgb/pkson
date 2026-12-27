#!/usr/bin/env python3
"""
v10.0 Local F5-TTS Dialogue Expansion Pipeline (RTX 3070, Offline) for 《给明天留一份》.

Synthesizes 36 new bespoke Chinese & Cantonese character voice lines cloned strictly from
unique locked CC0 / Apache-2.0 real-human reference WAVs:
  - 16 dedicated secondary-beat replacements eliminating voice reuse flagged in
    docs/reboot_v9/supervision/audit_s4_story_json.md (including A1_1_03_T3, A2_1_05b,
    A2_1_05c, A2_3_06, A2_7_02, a4_2_chen_01, a4_2_chen_07, a4_2_zhen_02, a4_2_qiao_03,
    and the Cantonese A3_VO_ZHEN_YUE voice note).
  - 20 brand-new warm multi-turn WeChat voice notes & free-roam companion lines across all
    6 routes (chen, zhen, zhou, qiao, gu, self) and regional Cantonese neighbors cloned from
    verified 07_cantonese real-human references (yue_female_001.wav, yue_male_007.wav,
    yue_female_005.wav, yue_male_004.wav).

Acoustic & provenance invariants:
  - Output: 24 kHz mono Vorbis OGG @ 80 kbps in game/assets/audio/voices/v10_lines/*.ogg
  - Loudness: -18.5 LUFS target, true peak <= -1.5 dBTP, 0 silent, 0 clipped, 0 raw WAVs in game/
  - Manifest: atomic write to game/data/audio/v10_hero_lines_manifest.json with full SHA-256,
    source_type="f5_tts_zero_shot_clone", dataset, license, region, and source_url provenance.

Usage:
  HF_HUB_OFFLINE=1 uv run --offline --python 3.12 --with f5-tts \
      python tools/v10/synthesize_v10_lines.py

  python3 tools/v10/synthesize_v10_lines.py --verify-only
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
CORPUS_MANIFEST_PATH = REPO_ROOT / "assets" / "audio" / "voices" / "manifest.json"
GAME_ROOT = REPO_ROOT / "game"
OUT_LINES_DIR = GAME_ROOT / "assets" / "audio" / "voices" / "v10_lines"
OUT_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "v10_hero_lines_manifest.json"

TARGET_SR = 24000
TARGET_LUFS = -18.5
LOUDNORM_TP_DBTP = -2.0
MAX_TRUE_PEAK_DBTP = -1.5
MIN_DURATION_SEC = 0.50
MIN_ACTIVE_RATIO = 0.50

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
    "cantonese_neighbor_f": {
        "character_name": "粤语街坊阿珍—熟客女声",
        "voice_id": "yue_female_001",
        "age_group": "07_cantonese",
        "source_wav": "assets/audio/voices/07_cantonese/yue_female_001.wav",
        "ref_text": "佢打嗰下，大家一齊放工走，跟住就會塞晒所有交通幹道。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
    "cantonese_neighbor_m": {
        "character_name": "粤语楼道邻里—男声",
        "voice_id": "yue_male_007",
        "age_group": "07_cantonese",
        "source_wav": "assets/audio/voices/07_cantonese/yue_male_007.wav",
        "ref_text": "我之前係遇過噉嘅例子不過而家醒唔起。",
        "prompt_trim_window_sec": None,
        "warmth_eligible": True,
        "family_boundary_excluded": False,
    },
}

V10_LINES: list[dict[str, Any]] = [
    # =========================================================================
    # PART 1 (16 lines): Secondary-beat voice reuse replacements from S4 audit
    # =========================================================================
    {
        "cue_id": "v10_a1_zhou_window",
        "script_cue_id": "VO_A1_T3_ZHOU_WIN",
        "target_beat_id": "A1_1_03_T3",
        "act_id": "act1_love_self",
        "scene_id": "scene_02_apt_night_desk",
        "route": "zhou",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["窗关严实点。"],
        "pause_sec": 0.0,
        "subtitles": ["窗关严实点。"],
        "speed": 0.94,
        "seed": 10101,
    },
    {
        "cue_id": "v10_a1_radio_sat",
        "script_cue_id": "VO_A1_T5_RADIO_SAT",
        "target_beat_id": "A1_1_03_T5",
        "act_id": "act1_love_self",
        "scene_id": "scene_02_apt_night_desk",
        "route": "self",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "night_radio_host",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["周六有风，出门多穿点。"],
        "pause_sec": 0.0,
        "subtitles": ["周六有风，出门多穿点。"],
        "speed": 0.95,
        "seed": 10102,
    },
    {
        "cue_id": "v10_a1_gu_sat",
        "script_cue_id": "VO_A1_T5_XIAOGU_SAT",
        "target_beat_id": "A1_3_02_T5_GU",
        "act_id": "act1_love_self",
        "scene_id": "scene_02_apt_night_desk",
        "route": "gu",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["周六空着也行。"],
        "pause_sec": 0.0,
        "subtitles": ["周六空着也行。"],
        "speed": 0.95,
        "seed": 10103,
    },
    {
        "cue_id": "v10_a2_hall_candle",
        "script_cue_id": "VO_HALL_MID",
        "target_beat_id": "A2_1_05b",
        "act_id": "act2_understand_love",
        "scene_id": "scene_02_apt_night_desk",
        "route": "zhou",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["谁家还有蜡烛？"],
        "pause_sec": 0.0,
        "subtitles": ["谁家还有蜡烛？"],
        "speed": 0.95,
        "seed": 10104,
    },
    {
        "cue_id": "v10_a2_hall_wall",
        "script_cue_id": "VO_HALL_ELDER",
        "target_beat_id": "A2_1_05c",
        "act_id": "act2_understand_love",
        "scene_id": "scene_02_apt_night_desk",
        "route": "chen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["慢点，扶着墙。"],
        "pause_sec": 0.0,
        "subtitles": ["慢点，扶着墙。"],
        "speed": 0.92,
        "seed": 10105,
    },
    {
        "cue_id": "v10_a2_hall_torch_yue",
        "script_cue_id": "VO_HALL_YUE",
        "target_beat_id": "A2_1_05d",
        "act_id": "act2_understand_love",
        "scene_id": "scene_02_apt_night_desk",
        "route": "zhou",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "cantonese_neighbor_m",
        "intended_bus": "Voice_Diegetic",
        "locale": "yue",
        "segments": ["電筒借我一下。"],
        "pause_sec": 0.0,
        "subtitles": ["電筒借我一下。"],
        "mandarin_gloss_subtitles": ["电筒借我一下。"],
        "speed": 0.95,
        "seed": 10106,
    },
    {
        "cue_id": "v10_a2_radio_notice",
        "script_cue_id": "VO_RADIO_NOTICE",
        "target_beat_id": "A2_2_03_NOTICE",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "self",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "night_radio_host",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["今晚小区检修。"],
        "pause_sec": 0.0,
        "subtitles": ["今晚小区检修。"],
        "speed": 0.95,
        "seed": 10107,
    },
    {
        "cue_id": "v10_a2_chen_parcel",
        "script_cue_id": "VO_CHEN_PARCEL",
        "target_beat_id": "A2_3_06",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "chen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["他们寄的，先不拆。"],
        "pause_sec": 0.0,
        "subtitles": ["他们寄的，先不拆。"],
        "speed": 0.92,
        "seed": 10108,
    },
    {
        "cue_id": "v10_a2_zhen_rest",
        "script_cue_id": "VO_ZHEN_REST",
        "target_beat_id": "A2_6_04b",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "zhen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["剩下的我来。"],
        "pause_sec": 0.0,
        "subtitles": ["剩下的我来。"],
        "speed": 0.94,
        "seed": 10109,
    },
    {
        "cue_id": "v10_a2_chen_greens",
        "script_cue_id": "VO_CHEN_GREENS",
        "target_beat_id": "A2_7_02",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "chen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["青菜半价，买了两把。"],
        "pause_sec": 0.0,
        "subtitles": ["青菜半价，买了两把。"],
        "speed": 0.92,
        "seed": 10110,
    },
    {
        "cue_id": "v10_a2_gu_extra",
        "script_cue_id": "VO_GU_EXTRA",
        "target_beat_id": "A2_8_04b",
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "gu",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["我这份多了。"],
        "pause_sec": 0.0,
        "subtitles": ["我这份多了。"],
        "speed": 0.95,
        "seed": 10111,
    },
    {
        "cue_id": "v10_a3_vo_zhen_yue",
        "script_cue_id": "A3_VO_ZHEN_YUE",
        "target_beat_id": "a3_2_04_zhen_yue_a",
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "zhen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "cantonese_neighbor_f",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "segments": ["門口嗰個饅頭係甜嘅。", "今日唔使覆我。聽朝想食，我再留。"],
        "pause_sec": 0.95,
        "subtitles": ["门口嗰个馒头系甜嘅。", "今日唔使回我。", "听朝想食，我再留。"],
        "mandarin_gloss_subtitles": ["门口那个馒头是甜的。", "今天不用回我。", "明早想吃，我再留。"],
        "speed": 0.92,
        "seed": 10112,
    },
    {
        "cue_id": "v10_a4_chen_who",
        "script_cue_id": "A4_VO_CHEN_01A",
        "target_beat_id": "a4_2_chen_01",
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "chen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["谁啊？"],
        "pause_sec": 0.0,
        "subtitles": ["谁啊？"],
        "speed": 0.90,
        "seed": 10113,
    },
    {
        "cue_id": "v10_a4_chen_clove",
        "script_cue_id": "A4_VO_CHEN_02D",
        "target_beat_id": "a4_2_chen_07",
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "chen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["多放一瓣。"],
        "pause_sec": 0.0,
        "subtitles": ["多放一瓣。"],
        "speed": 0.90,
        "seed": 10114,
    },
    {
        "cue_id": "v10_a4_zhen_stool",
        "script_cue_id": "A4_VO_ZHEN_01A",
        "target_beat_id": "a4_2_zhen_02",
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "zhen",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["凳子别坐湿的。"],
        "pause_sec": 0.0,
        "subtitles": ["凳子别坐湿的。"],
        "speed": 0.94,
        "seed": 10115,
    },
    {
        "cue_id": "v10_a4_qiao_door",
        "script_cue_id": "A4_VO_QIAO_01A",
        "target_beat_id": "a4_2_qiao_03",
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "qiao",
        "category": "secondary_beat_replacement",
        "speaker_branch_id": "qiaoqiao",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["明早我放你门口。"],
        "pause_sec": 0.0,
        "subtitles": ["明早我放你门口。"],
        "speed": 0.95,
        "seed": 10116,
    },
    # =========================================================================
    # PART 2 (20 lines): Brand-new warm multi-turn WeChat voice notes &
    # free-roam companion lines across all 6 routes + regional Cantonese notes
    # =========================================================================
    {
        "cue_id": "v10_vn_chen_tangerine",
        "script_cue_id": "V10_VN_CHEN_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "chen",
        "category": "wechat_voice_note",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["窗台那几片陈皮晒干了。", "明天煮水放两片，闻着舒服。"],
        "pause_sec": 0.85,
        "subtitles": ["窗台那几片陈皮晒干了。", "明天煮水放两片，闻着舒服。"],
        "speed": 0.92,
        "seed": 10201,
    },
    {
        "cue_id": "v10_fr_chen_corridor",
        "script_cue_id": "V10_FR_CHEN_01",
        "target_beat_id": None,
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "chen",
        "category": "free_roam_companion",
        "speaker_branch_id": "chen_apo",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["楼道灯刚换了新的，下楼不用急。"],
        "pause_sec": 0.0,
        "subtitles": ["楼道灯刚换了新的，下楼不用急。"],
        "speed": 0.92,
        "seed": 10202,
    },
    {
        "cue_id": "v10_vn_cantonese_auntie_soup",
        "script_cue_id": "V10_VN_YUE_AUNTIE_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "chen",
        "category": "wechat_voice_note",
        "speaker_branch_id": "cantonese_auntie",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "segments": ["今日煲咗少少湯，留咗一碗喺門口。", "得閒先飲，唔使特登落嚟。"],
        "pause_sec": 0.90,
        "subtitles": ["今日煲咗少少湯，留咗一碗喺門口。", "得閒先飲，唔使特登落嚟。"],
        "mandarin_gloss_subtitles": ["今天煲了点汤，留了一碗在门口。", "有空再喝，不用专门下来。"],
        "speed": 0.92,
        "seed": 10203,
    },
    {
        "cue_id": "v10_vn_azhen_porridge",
        "script_cue_id": "V10_VN_AZHEN_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "zhen",
        "category": "wechat_voice_note",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["今晚皮蛋粥熬得软，给你留了一小盒。", "路过顺手拿，凉了也能热。"],
        "pause_sec": 0.85,
        "subtitles": ["今晚皮蛋粥熬得软，给你留了一小盒。", "路过顺手拿，凉了也能热。"],
        "speed": 0.94,
        "seed": 10204,
    },
    {
        "cue_id": "v10_fr_azhen_awning",
        "script_cue_id": "V10_FR_AZHEN_01",
        "target_beat_id": None,
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "zhen",
        "category": "free_roam_companion",
        "speaker_branch_id": "azhen",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["雨棚下面不湿，进来歇两分钟再走。"],
        "pause_sec": 0.0,
        "subtitles": ["雨棚下面不湿，进来歇两分钟再走。"],
        "speed": 0.95,
        "seed": 10205,
    },
    {
        "cue_id": "v10_vn_yue_neighbor_f_rain",
        "script_cue_id": "V10_VN_YUE_NEIGHBOR_F_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "zhen",
        "category": "wechat_voice_note",
        "speaker_branch_id": "cantonese_neighbor_f",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "segments": ["落雨天路滑，行慢啲唔好急。", "鋪頭盞燈我開到十一點。"],
        "pause_sec": 0.85,
        "subtitles": ["落雨天路滑，行慢啲唔好急。", "鋪頭盞燈我開到十一點。"],
        "mandarin_gloss_subtitles": ["下雨天路滑，走慢点别急。", "店里的灯我开到十一点。"],
        "speed": 0.94,
        "seed": 10206,
    },
    {
        "cue_id": "v10_vn_zhoushu_rain",
        "script_cue_id": "V10_VN_ZHOU_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "zhou",
        "category": "wechat_voice_note",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["阳台防雨布我拉好了。", "你那边的花盆我也顺手挪进来了。"],
        "pause_sec": 0.85,
        "subtitles": ["阳台防雨布我拉好了。", "你那边的花盆我也顺手挪进来了。"],
        "speed": 0.94,
        "seed": 10207,
    },
    {
        "cue_id": "v10_fr_zhoushu_kettle",
        "script_cue_id": "V10_FR_ZHOU_01",
        "target_beat_id": None,
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "zhou",
        "category": "free_roam_companion",
        "speaker_branch_id": "zhoushu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["水壶刚烧开，杯子就放桌边。"],
        "pause_sec": 0.0,
        "subtitles": ["水壶刚烧开，杯子就放桌边。"],
        "speed": 0.95,
        "seed": 10208,
    },
    {
        "cue_id": "v10_vn_yue_uncle_umbrella",
        "script_cue_id": "V10_VN_YUE_UNCLE_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "zhou",
        "category": "wechat_voice_note",
        "speaker_branch_id": "cantonese_uncle",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "segments": ["樓下風大，出門記得攞件薄衫。", "把遮放喺樓梯口，隨便用。"],
        "pause_sec": 0.85,
        "subtitles": ["樓下風大，出門記得攞件薄衫。", "把遮放喺樓梯口，隨便用。"],
        "mandarin_gloss_subtitles": ["楼下风大，出门记得拿件薄外套。", "伞放在楼梯口，随便用。"],
        "speed": 0.94,
        "seed": 10209,
    },
    {
        "cue_id": "v10_fr_yue_neighbor_m_tea",
        "script_cue_id": "V10_FR_YUE_NEIGHBOR_M_01",
        "target_beat_id": None,
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "zhou",
        "category": "free_roam_companion",
        "speaker_branch_id": "cantonese_neighbor_m",
        "intended_bus": "Voice_Close",
        "locale": "yue",
        "segments": ["啱啱沖好壺熱茶，坐低飲杯先。"],
        "pause_sec": 0.0,
        "subtitles": ["啱啱沖好壺熱茶，坐低飲杯先。"],
        "mandarin_gloss_subtitles": ["刚泡好一壶热茶，坐下喝杯再走。"],
        "speed": 0.94,
        "seed": 10210,
    },
    {
        "cue_id": "v10_vn_qiao_sleep",
        "script_cue_id": "V10_VN_QIAO_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "qiao",
        "category": "wechat_voice_note",
        "speaker_branch_id": "qiaoqiao",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["娃刚才总算睡着了，屋里安静下来。", "谢谢你刚才帮我按着电梯。"],
        "pause_sec": 0.85,
        "subtitles": ["娃刚才总算睡着了，屋里安静下来。", "谢谢你刚才帮我按着电梯。"],
        "speed": 0.95,
        "seed": 10211,
    },
    {
        "cue_id": "v10_fr_qiao_thermos",
        "script_cue_id": "V10_FR_QIAO_01",
        "target_beat_id": None,
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "qiao",
        "category": "free_roam_companion",
        "speaker_branch_id": "qiaoqiao",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["这罐姜茶不甜，夜里喝着暖胃。"],
        "pause_sec": 0.0,
        "subtitles": ["这罐姜茶不甜，夜里喝着暖胃。"],
        "speed": 0.95,
        "seed": 10212,
    },
    {
        "cue_id": "v10_vn_pengge_clinic",
        "script_cue_id": "V10_VN_PENGGE_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "qiao",
        "category": "wechat_voice_note",
        "speaker_branch_id": "pengge",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["医院那头挂上号了，下午不用折腾。", "你要是顺路，帮我带把小葱就行。"],
        "pause_sec": 0.85,
        "subtitles": ["医院那头挂上号了，下午不用折腾。", "你要是顺路，帮我带把小葱就行。"],
        "speed": 0.95,
        "seed": 10213,
    },
    {
        "cue_id": "v10_fr_pengge_greens",
        "script_cue_id": "V10_FR_PENGGE_01",
        "target_beat_id": None,
        "act_id": "act2_understand_love",
        "scene_id": "scene_03_hallway_outage_awning",
        "route": "qiao",
        "category": "free_roam_companion",
        "speaker_branch_id": "pengge",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["青菜洗干净甩干水，下锅才脆。"],
        "pause_sec": 0.0,
        "subtitles": ["青菜洗干净甩干水，下锅才脆。"],
        "speed": 0.95,
        "seed": 10214,
    },
    {
        "cue_id": "v10_vn_xiaogu_weekend",
        "script_cue_id": "V10_VN_XIAOGU_01",
        "target_beat_id": None,
        "act_id": "act3_being_loved",
        "scene_id": "scene_04_dusk_doorway_kitchen",
        "route": "gu",
        "category": "wechat_voice_note",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["周六我也在家收拾书架。", "你要是不想出门，发个句号就行。"],
        "pause_sec": 0.90,
        "subtitles": ["周六我也在家收拾书架。", "你要是不想出门，发个句号就行。"],
        "speed": 0.94,
        "seed": 10215,
    },
    {
        "cue_id": "v10_fr_xiaogu_coffee",
        "script_cue_id": "V10_FR_XIAOGU_01",
        "target_beat_id": None,
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "gu",
        "category": "free_roam_companion",
        "speaker_branch_id": "xiaogu",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["楼下那家豆浆今天没排队，给你带了杯无糖的。"],
        "pause_sec": 0.0,
        "subtitles": ["楼下那家豆浆今天没排队，给你带了杯无糖的。"],
        "speed": 0.95,
        "seed": 10216,
    },
    {
        "cue_id": "v10_fr_clerk_warm_milk",
        "script_cue_id": "V10_FR_CLERK_01",
        "target_beat_id": None,
        "act_id": "prologue",
        "scene_id": "scene_01_rain_commute_store",
        "route": "self",
        "category": "free_roam_companion",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["热牛奶刚补了一排，拿里面那瓶更暖。"],
        "pause_sec": 0.0,
        "subtitles": ["热牛奶刚补了一排，拿里面那瓶更暖。"],
        "speed": 0.96,
        "seed": 10217,
    },
    {
        "cue_id": "v10_fr_clerk_umbrella",
        "script_cue_id": "V10_FR_CLERK_02",
        "target_beat_id": None,
        "act_id": "prologue",
        "scene_id": "scene_01_rain_commute_store",
        "route": "self",
        "category": "free_roam_companion",
        "speaker_branch_id": "convenience_clerk",
        "intended_bus": "Voice_Close",
        "locale": "zh-CN",
        "segments": ["门口有免费的塑料伞套，别淋湿袖口。"],
        "pause_sec": 0.0,
        "subtitles": ["门口有免费的塑料伞套，别淋湿袖口。"],
        "speed": 0.96,
        "seed": 10218,
    },
    {
        "cue_id": "v10_vn_radio_midnight",
        "script_cue_id": "V10_VN_RADIO_01",
        "target_beat_id": None,
        "act_id": "act1_love_self",
        "scene_id": "scene_02_apt_night_desk",
        "route": "self",
        "category": "wechat_voice_note",
        "speaker_branch_id": "night_radio_host",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["零点过十分，雨声小了一些。", "如果还没睡，先倒杯温水放手边。"],
        "pause_sec": 0.90,
        "subtitles": ["零点过十分，雨声小了一些。", "如果还没睡，先倒杯温水放手边。"],
        "speed": 0.94,
        "seed": 10219,
    },
    {
        "cue_id": "v10_fr_radio_dawn",
        "script_cue_id": "V10_FR_RADIO_01",
        "target_beat_id": None,
        "act_id": "act4_love_others",
        "scene_id": "scene_05_morning_open_window",
        "route": "self",
        "category": "free_roam_companion",
        "speaker_branch_id": "night_radio_host",
        "intended_bus": "Voice_Diegetic",
        "locale": "zh-CN",
        "segments": ["天快亮了，早班车已经在巷口亮灯。"],
        "pause_sec": 0.0,
        "subtitles": ["天快亮了，早班车已经在巷口亮灯。"],
        "speed": 0.95,
        "seed": 10220,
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


def find_ffprobe() -> str:
    local = Path.home() / ".local" / "bin" / "ffprobe"
    if local.is_file():
        return str(local)
    found = shutil.which("ffprobe")
    if found:
        return found
    raise RuntimeError("ffprobe binary not found in ~/.local/bin/ffprobe or PATH")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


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


def load_corpus_provenance() -> dict[str, dict[str, Any]]:
    if not CORPUS_MANIFEST_PATH.is_file():
        raise FileNotFoundError(f"Corpus manifest missing: {CORPUS_MANIFEST_PATH}")
    raw = json.loads(CORPUS_MANIFEST_PATH.read_text(encoding="utf-8"))
    by_id: dict[str, dict[str, Any]] = {}
    for item in raw.get("voices", []):
        by_id[item["id"]] = item
    return by_id


def validate_anchor_contract(corpus_by_id: dict[str, dict[str, Any]]) -> dict[str, str]:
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
        vid = cfg["voice_id"]
        if vid not in corpus_by_id:
            raise KeyError(f"voice_id {vid} for branch {branch_id} missing from {CORPUS_MANIFEST_PATH}")
        src_sha_map[branch_id] = sha256_file(wav_abs)
    return src_sha_map


def trim_dead_edges(samples: np.ndarray, sr: int, threshold_db: float = -46.0, pad_ms: float = 45.0) -> np.ndarray:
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


def _run_ogg_encode(ffmpeg_bin: str, src_wav: Path, out_ogg: Path, filter_chain: str) -> None:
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
                filter_chain,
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


def measure_decoded_ogg(ffmpeg_bin: str, ffprobe_bin: str, ogg_path: Path) -> dict[str, Any]:
    if not ogg_path.is_file():
        return {"exists": False, "error": "missing_file"}
    size_bytes = ogg_path.stat().st_size
    probe = subprocess.run(
        [
            ffprobe_bin,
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
    is_clipped = bool((peak_linear >= 0.999) or (peak_dbfs > -1.0) or (measured_tp > MAX_TRUE_PEAK_DBTP))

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


def encode_normalized_ogg(
    ffmpeg_bin: str,
    ffprobe_bin: str,
    src_wav: Path,
    out_ogg: Path,
    target_lufs: float = TARGET_LUFS,
    lpf_hz: int | None = None,
) -> dict[str, Any]:
    """2-pass EBU R128 loudnorm (-18.5 LUFS, TP <= -1.5 dBTP) with closed-loop trim if needed."""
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
            f"{pre_chain},loudnorm=I={target_lufs}:TP={LOUDNORM_TP_DBTP}:LRA=7:print_format=json",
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
    use_short_clip_gain = (in_lra <= 0.1) or (abs(target_off) > 6.0) or (not math.isfinite(in_i)) or (in_i < -60.0)

    if use_short_clip_gain:
        gain_db = float(np.clip(target_lufs - in_i, -12.0, 12.0)) if (math.isfinite(in_i) and in_i > -60.0) else 0.0
        norm_filter = f"volume={gain_db:.2f}dB,alimiter=limit=0.79:attack=3:release=50:level=disabled"
    else:
        norm_filter = (
            f"loudnorm=I={target_lufs}:TP={LOUDNORM_TP_DBTP}:LRA=7:"
            f"measured_I={st['input_i']}:measured_TP={st['input_tp']}:"
            f"measured_LRA={st['input_lra']}:measured_thresh={st['input_thresh']}:"
            f"offset={st['target_offset']}:linear=true"
        )

    fade_tail = "afade=t=in:st=0:d=0.01,areverse,afade=t=in:st=0:d=0.02,areverse"
    _run_ogg_encode(ffmpeg_bin, src_wav, out_ogg, f"{pre_chain},{norm_filter},{fade_tail}")
    metrics = measure_decoded_ogg(ffmpeg_bin, ffprobe_bin, out_ogg)

    cur_lufs = metrics.get("measured_lufs")
    cur_tp = float(metrics.get("measured_true_peak_dbtp", 0.0))
    needs_trim = (
        (cur_tp > MAX_TRUE_PEAK_DBTP)
        or (cur_lufs is not None and cur_lufs > -60.0 and abs(cur_lufs - target_lufs) > 0.65)
    )
    if needs_trim:
        delta_db = (target_lufs - cur_lufs) if (cur_lufs is not None and cur_lufs > -60.0) else 0.0
        if cur_tp + delta_db > -2.0:
            delta_db = min(delta_db, -2.0 - cur_tp)
        delta_db = float(np.clip(delta_db, -12.0, 12.0))
        trim_filter = (
            f"{pre_chain},{norm_filter},"
            f"volume={delta_db:.2f}dB,alimiter=limit=0.79:attack=3:release=50:level=disabled,{fade_tail}"
        )
        _run_ogg_encode(ffmpeg_bin, src_wav, out_ogg, trim_filter)
        metrics = measure_decoded_ogg(ffmpeg_bin, ffprobe_bin, out_ogg)

    return metrics


def build_manifest(
    entries: list[dict[str, Any]],
    *,
    device: str,
    gpu_name: str,
    model_load_sec: float,
    peak_vram_mb: float,
) -> dict[str, Any]:
    durations = [float(e["duration_sec"]) for e in entries]
    lufs_vals = [float(e["measured_lufs"]) for e in entries if e.get("measured_lufs") is not None]
    peaks = [float(e["measured_true_peak_dbtp"]) for e in entries]
    latencies = [float(e["infer_latency_sec"]) for e in entries if e.get("infer_latency_sec") is not None]
    steady_latencies = latencies[1:] if len(latencies) > 1 else latencies
    total_bytes = sum(int(e["size_bytes"]) for e in entries)
    branches = sorted({e["speaker_branch_id"] for e in entries})
    age_groups = sorted({e["age_group"] for e in entries})
    routes = sorted({e["route"] for e in entries if e.get("route")})
    categories: dict[str, int] = {}
    for e in entries:
        cat = e["category"]
        categories[cat] = categories.get(cat, 0) + 1

    return {
        "schema_version": "v10.0.0",
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "pipeline": "tools/v10/synthesize_v10_lines.py",
        "source_audit_ref": "docs/reboot_v9/supervision/audit_s4_story_json.md",
        "target_audio_spec": {
            "codec": "vorbis",
            "sample_rate_hz": TARGET_SR,
            "channels": 1,
            "bitrate_kbps": 80,
            "target_lufs": TARGET_LUFS,
            "max_true_peak_dbtp": MAX_TRUE_PEAK_DBTP,
        },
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
            "counts_by_category": categories,
            "unique_speaker_branches": len(branches),
            "speaker_branches": branches,
            "unique_age_groups": len(age_groups),
            "age_groups": age_groups,
            "routes_covered": routes,
            "cantonese_line_count": sum(1 for e in entries if e.get("locale") == "yue"),
            "total_duration_sec": round(sum(durations), 3),
            "min_duration_sec": round(min(durations), 3) if durations else 0.0,
            "max_duration_sec": round(max(durations), 3) if durations else 0.0,
            "mean_duration_sec": round(sum(durations) / len(durations), 3) if durations else 0.0,
            "total_size_mb": round(total_bytes / (1024.0 * 1024.0), 3),
            "lufs_range": [round(min(lufs_vals), 2), round(max(lufs_vals), 2)] if lufs_vals else None,
            "mean_lufs": round(float(np.mean(lufs_vals)), 2) if lufs_vals else None,
            "max_true_peak_dbtp": round(max(peaks), 2) if peaks else None,
            "silent_count": sum(1 for e in entries if e.get("is_silent")),
            "clipped_count": sum(1 for e in entries if e.get("is_clipped")),
        },
        "voices": entries,
    }


def synthesize_all(args: argparse.Namespace) -> int:
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    ffmpeg_bin = find_ffmpeg()
    ffprobe_bin = find_ffprobe()
    corpus_by_id = load_corpus_provenance()
    src_sha_map = validate_anchor_contract(corpus_by_id)

    selected = V10_LINES
    if args.only:
        only_set = set(args.only)
        selected = [item for item in V10_LINES if item["cue_id"] in only_set]
        if not selected:
            raise ValueError(f"No V10_LINES matched --only={args.only}")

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

    with tempfile.TemporaryDirectory(prefix="pkson_v10_f5tts_") as tmp_dir_str:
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
            corpus_meta = corpus_by_id[anchor["voice_id"]]
            ref_wav_for_infer = staged_refs[branch_id]
            ref_text = anchor["ref_text"]
            segments: list[str] = spec["segments"]
            pause_sec: float = float(spec.get("pause_sec", 0.0))
            speed: float = float(spec.get("speed", 0.95))
            base_seed: int = int(spec["seed"])
            intended_bus: str = spec["intended_bus"]
            lpf_hz = 5200 if intended_bus == "Voice_Diegetic" else None
            out_ogg = OUT_LINES_DIR / f"{cue_id}.ogg"

            metrics: dict[str, Any] | None = None
            infer_sec = 0.0
            mid_pause_at_sec: float | None = None
            used_seed = base_seed

            for attempt in range(3):
                used_seed = base_seed + attempt * 101
                t0 = time.perf_counter()
                seg_waves: list[np.ndarray] = []
                for seg_idx, seg_text in enumerate(segments):
                    seg_wav_path = stage_dir / f"{cue_id}_a{attempt}_seg{seg_idx}.wav"
                    wav_arr, sr, _ = f5_model.infer(
                        ref_file=str(ref_wav_for_infer),
                        ref_text=ref_text,
                        gen_text=seg_text,
                        file_wave=str(seg_wav_path),
                        speed=speed,
                        seed=used_seed + seg_idx * 17,
                        nfe_step=32,
                        cfg_strength=2.0,
                        remove_silence=False,
                    )
                    if sr != TARGET_SR:
                        raise RuntimeError(f"Unexpected F5-TTS sample rate {sr} != {TARGET_SR}")
                    arr = np.asarray(wav_arr, dtype=np.float32).reshape(-1)
                    arr = trim_dead_edges(arr, sr, threshold_db=-46.0, pad_ms=45.0)
                    arr = apply_edge_fade(arr, sr, fade_in_ms=10.0, fade_out_ms=15.0)
                    seg_waves.append(arr)
                infer_sec = time.perf_counter() - t0

                mid_pause_at_sec = None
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

                raw_wav_path = stage_dir / f"{cue_id}_a{attempt}_raw.wav"
                write_wav_pcm16(raw_wav_path, full_wave, TARGET_SR)
                metrics = encode_normalized_ogg(
                    ffmpeg_bin,
                    ffprobe_bin,
                    raw_wav_path,
                    out_ogg,
                    target_lufs=TARGET_LUFS,
                    lpf_hz=lpf_hz,
                )
                if not metrics["is_silent"] and not metrics["is_clipped"]:
                    break
                print(f"[RETRY {attempt + 1}/3] {cue_id} failed QC: {metrics}", flush=True)

            if metrics is None or metrics["is_silent"] or metrics["is_clipped"]:
                raise RuntimeError(f"Post-encode acoustic QC failed for {cue_id}: {metrics}")

            ogg_sha = sha256_file(out_ogg)
            dur = float(metrics["duration_sec"])
            rtf = infer_sec / max(dur, 1e-6)
            spoken_text = "……".join(segments) if len(segments) > 1 else segments[0]

            entry: dict[str, Any] = {
                "id": cue_id,
                "cue_id": cue_id,
                "script_cue_id": spec["script_cue_id"],
                "target_beat_id": spec.get("target_beat_id"),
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
                "res_path": f"res://assets/audio/voices/v10_lines/{cue_id}.ogg",
                "rel_path": f"game/assets/audio/voices/v10_lines/{cue_id}.ogg",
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
                "family_boundary_locked_only": False,
                "source_type": "f5_tts_zero_shot_clone",
                "dataset": corpus_meta["dataset"],
                "license": corpus_meta["license"],
                "source_dataset": corpus_meta["dataset"],
                "source_license": corpus_meta["license"],
                "region": corpus_meta.get("region"),
                "source_url": corpus_meta.get("source_url"),
                "tts_engine": "f5-tts",
                "tts_model": "SWivid/F5-TTS/F5TTS_v1_Base/model_1250000.safetensors",
                "vocoder": "charactr/vocos-mel-24khz",
                "speed": speed,
                "seed": used_seed,
                "micro_pitch_variance_semitones": 0.0,
                "target_lufs": TARGET_LUFS,
                "infer_latency_sec": round(infer_sec, 3),
                "rtf": round(rtf, 3),
                **metrics,
            }
            existing_by_cue[cue_id] = entry
            print(
                f"[{idx:02d}/{len(selected):02d}] {cue_id:30s} branch={branch_id:20s} "
                f"dur={dur:5.2f}s lufs={str(metrics['measured_lufs']):>6s} tp={metrics['measured_true_peak_dbtp']:5.2f} "
                f"act={metrics['active_signal_ratio']:.2f} infer={infer_sec:4.2f}s",
                flush=True,
            )

    peak_vram_mb = (
        round(torch.cuda.max_memory_allocated() / (1024.0 * 1024.0), 1)
        if device == "cuda"
        else 0.0
    )

    ordered_entries = [existing_by_cue[item["cue_id"]] for item in V10_LINES if item["cue_id"] in existing_by_cue]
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
        f"lufs={manifest['summary']['lufs_range']}, "
        f"max_tp={manifest['summary']['max_true_peak_dbtp']} dBTP, "
        f"peak_vram={peak_vram_mb} MiB, manifest={OUT_MANIFEST_PATH})",
        flush=True,
    )
    return 0


def verify_only() -> int:
    ffmpeg_bin = find_ffmpeg()
    ffprobe_bin = find_ffprobe()
    if not OUT_MANIFEST_PATH.is_file():
        print(f"ERROR: manifest missing: {OUT_MANIFEST_PATH}", file=sys.stderr)
        return 1
    data = json.loads(OUT_MANIFEST_PATH.read_text(encoding="utf-8"))
    entries = data.get("voices", [])
    if len(entries) != len(V10_LINES):
        print(f"ERROR: expected {len(V10_LINES)} voices, found {len(entries)}", file=sys.stderr)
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
        if entry.get("source_type") != "f5_tts_zero_shot_clone":
            errors.append(f"{cid}: bad source_type {entry.get('source_type')}")
        if not entry.get("dataset") or not entry.get("license"):
            errors.append(f"{cid}: missing dataset/license provenance")
        b_id = entry["speaker_branch_id"]
        s_wav = entry["source_wav"]
        if b_id in seen_src_by_branch and seen_src_by_branch[b_id] != s_wav:
            errors.append(f"{cid}: branch {b_id} mixed source_wav")
        seen_src_by_branch[b_id] = s_wav
        if s_wav in branch_by_src and branch_by_src[s_wav] != b_id:
            errors.append(f"{cid}: cross-character reuse of {s_wav} ({branch_by_src[s_wav]} vs {b_id})")
        branch_by_src[s_wav] = b_id

        m = measure_decoded_ogg(ffmpeg_bin, ffprobe_bin, ogg_path)
        if m["is_silent"]:
            errors.append(f"{cid}: silent ({m})")
        if m["is_clipped"]:
            errors.append(f"{cid}: clipped/peak > {MAX_TRUE_PEAK_DBTP} dBTP ({m})")
        if m["sample_rate"] != TARGET_SR or m["channels"] != 1 or m["codec"] != "vorbis":
            errors.append(f"{cid}: format mismatch ({m['sample_rate']}Hz ch={m['channels']} codec={m['codec']})")

    for stray in OUT_LINES_DIR.glob("*"):
        if stray.suffix.lower() not in (".ogg", ".import"):
            errors.append(f"Stray non-OGG file in {OUT_LINES_DIR}: {stray.name}")

    raw_wavs = list(GAME_ROOT.rglob("*.wav"))
    if raw_wavs:
        errors.append(f"Found {len(raw_wavs)} raw WAV files under game/: {raw_wavs[:5]}")

    if errors:
        for err in errors:
            print(f"FAIL: {err}", file=sys.stderr)
        return 1

    summary = data["summary"]
    print(
        f"VERIFY_OK lines={len(entries)} branches={len(seen_src_by_branch)} "
        f"cantonese={summary['cantonese_line_count']} "
        f"total_dur={summary['total_duration_sec']}s "
        f"lufs={summary['lufs_range']} mean_lufs={summary['mean_lufs']} "
        f"max_tp={summary['max_true_peak_dbtp']} dBTP "
        f"silent={summary['silent_count']} clipped={summary['clipped_count']} "
        f"game_wavs=0"
    )
    return 0


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Synthesize v10.0 bespoke voice lines via local F5-TTS.")
    parser.add_argument("--verify-only", action="store_true", help="Verify existing OGGs and manifest without TTS.")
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
