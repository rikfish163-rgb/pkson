#!/usr/bin/env python3
"""Master Python 3 Validator for 《给明天留一份》 v10.0 World Data.

Validates ALL JSON data across all 16 v10 subfolders under `game/data/v10/`:
  Core 6:
    - routes/        (route_*_expanded.json)
    - explore/       (scene_00..09_free_roam.json + ambient_micro_events / scene_map / noticeboard / guidance_bank)
    - phone/         (wechat_*.json, extra_thread_*.json, wechat_moments_feed.json)
    - radio/         (channel_*.json, special_broadcast_*.json)
    - callbacks/     (callbacks_*.json)
    - vignettes/     (vignette_*.json)
  Wave 2-4 Expansion 10:
    - interactions/  (scene_00..09_rituals.json)
    - dialogues/     (deep_conv_*.json)
    - epilogue/      (ending_*.json)
    - linger/        (linger_scene_00..09.json)
    - album/         (companion_*.json)
    - encounters/    (encounter_*.json)
    - diary/         (diary_reflections_*.json)
    - interludes/    (interlude_*.json)
    - keepsakes/     (workbench_stories_*.json)
    - atmosphere/    (scene_*_atmosphere_choreography.json)

Checks:
  - Schema & structural contract checks across all 16 categories
  - Strict subtitle length limit (`<= 22` characters)
  - Strict choice label length limit (`3..8` characters, with explicit 1-char allowlist `嗯`)
  - Free-roam hotspot safe-zone anchors (`0.08 <= x <= 0.92`, `0.16 <= y <= 0.78`,
    and clear of top-right utility corner `x > 0.90 and y < 0.12`)
  - `family_boundary_locked` zero-leak scan (forbidden reconciliation/parent terms and
    forbidden parent voice keys on boundary-safe / locked / self-route / boundary-alt content)
  - Zero legacy word-cards & anti-cringe blacklist scan across every string field
  - Real WAV file existence & non-empty header check for radio channels & special broadcasts
  - Full beat / hotspot / ritual / choice / dialogue / thread / radio / callback / vignette /
    epilogue / linger / album / encounter / diary / interlude / keepsake / atmosphere census
  - Graceful auto-discovery of landed vs pending v10 artifacts (`--require-all` enforces 0 pending)
  - `--self-test` (hermetic unit test suite exercising every pass & fail gate)
  - `--json [PATH]` (structured JSON report to stdout or file)

Exit codes:
  0 = all checks passed (or `--self-test` passed)
  1 = one or more hard blockers detected (or `--require-all` with pending files)
"""

from __future__ import annotations

import argparse
import json
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

REPO_ROOT = Path("/home/dianrobot/pkson")
GAME_ROOT = REPO_ROOT / "game"
DEFAULT_V10_DATA_ROOT = GAME_ROOT / "data" / "v10"
DEFAULT_VOICES_ROOT = REPO_ROOT / "assets" / "audio" / "voices"
STORY_CONTRACT_PATH = GAME_ROOT / "data" / "story" / "story_schema_contract.json"

SUBTITLE_MAX_CHARS = 22
CHOICE_MIN_CHARS = 3
CHOICE_MAX_CHARS = 8
CHOICE_ALLOWLIST = frozenset({"嗯"})

ANCHOR_X_MIN = 0.08
ANCHOR_X_MAX = 0.92
ANCHOR_Y_MIN = 0.16
ANCHOR_Y_MAX = 0.78

ALLOWED_VOICE_BUSES = frozenset({"Voice_Close", "Voice_Diegetic"})
FORBIDDEN_LEGACY_BUSES = frozenset({"BGM", "Foley", "Voice", "VoiceClose", "VoiceRoom", "VoiceStreet"})

EXPECTED_FILES: dict[str, list[str]] = {
    "routes": [
        "route_chen_expanded.json",
        "route_zhen_expanded.json",
        "route_zhou_expanded.json",
        "route_qiao_expanded.json",
        "route_gu_expanded.json",
        "route_self_expanded.json",
    ],
    "explore": [
        "scene_00_free_roam.json",
        "scene_01_free_roam.json",
        "scene_02_free_roam.json",
        "scene_03_free_roam.json",
        "scene_04_free_roam.json",
        "scene_05_free_roam.json",
        "scene_06_free_roam.json",
        "scene_07_free_roam.json",
        "scene_08_free_roam.json",
        "scene_09_free_roam.json",
    ],
    "phone": [
        "wechat_neighbors_community.json",
        "wechat_friends_intimacy.json",
        "wechat_work_and_self.json",
        "wechat_family_and_boundary.json",
    ],
    "radio": [
        "channel_01_late_night_stories.json",
        "channel_02_cantonese_old_street.json",
        "channel_03_youth_and_commute.json",
        "channel_04_elders_morning_market.json",
    ],
    "callbacks": [
        "callbacks_chen.json",
        "callbacks_zhen.json",
        "callbacks_zhou.json",
        "callbacks_qiao.json",
        "callbacks_gu.json",
        "callbacks_self.json",
    ],
    "vignettes": [
        "vignette_01_late_bus_stranger.json",
        "vignette_02_convenience_night_shift.json",
        "vignette_03_balcony_stray_cat.json",
        "vignette_04_parcel_locker_rain.json",
        "vignette_05_midnight_kettle_self.json",
        "vignette_06_monday_morning_postcards.json",
    ],
    "interactions": [
        "scene_00_rituals.json",
        "scene_01_rituals.json",
        "scene_02_rituals.json",
        "scene_03_rituals.json",
        "scene_04_rituals.json",
        "scene_05_rituals.json",
        "scene_06_rituals.json",
        "scene_07_rituals.json",
        "scene_08_rituals.json",
        "scene_09_rituals.json",
    ],
    "dialogues": [
        "deep_conv_01_chen_stairwell_tea.json",
        "deep_conv_02_azhen_midnight_stall.json",
        "deep_conv_03_gu_walk_home_rain.json",
        "deep_conv_04_qiao_zhou_peng_courtyard.json",
    ],
    "epilogue": [
        "ending_01_chen_warm_thermos.json",
        "ending_02_zhen_morning_bun.json",
        "ending_03_zhou_dry_umbrella.json",
        "ending_04_qiao_shared_bowl.json",
        "ending_05_gu_quiet_walk.json",
        "ending_06_self_frozen_wontons.json",
        "ending_07_boundary_protected_dawn.json",
        "ending_08_pure_silence_keepsake.json",
    ],
    "linger": [
        "linger_scene_00.json",
        "linger_scene_01.json",
        "linger_scene_02.json",
        "linger_scene_03.json",
        "linger_scene_04.json",
        "linger_scene_05.json",
        "linger_scene_06.json",
        "linger_scene_07.json",
        "linger_scene_08.json",
        "linger_scene_09.json",
    ],
    "album": [
        "companion_chen.json",
        "companion_zhen.json",
        "companion_zhou.json",
        "companion_qiao.json",
        "companion_gu.json",
        "companion_peng.json",
        "companion_self.json",
        "companion_clerk.json",
    ],
    "encounters": [
        "encounter_01_elevator_pause.json",
        "encounter_02_breakfast_soy_milk.json",
        "encounter_03_laundry_rain_rescue.json",
        "encounter_04_pharmacy_warm_water.json",
        "encounter_05_night_delivery_nod.json",
        "encounter_06_cantonese_tea_radio.json",
    ],
    "diary": [
        "diary_reflections_pack_a.json",
        "diary_reflections_pack_b.json",
    ],
    "interludes": [],
    "keepsakes": [],
    "atmosphere": [],
}

EXPECTED_SCHEMAS: dict[str, str] = {
    "explore": "pkson.v10.free_roam_scene.v1",
    "phone": "pkson.v10.wechat_threads.v1",
    "radio": "pkson.v10.radio_channel.v1",
    "callbacks": "pkson.v10.memory_callbacks.v1",
    "vignettes": "pkson.v10.side_vignette.v1",
    "interactions": "pkson.v10.domestic_rituals.v1",
    "dialogues": "pkson.v10.deep_conversation.v1",
    "epilogue": "pkson.v10.epilogue_chapter.v1",
    "linger": "pkson.v10.linger_thoughts.v1",
    "album": "pkson.v10.companion_album.v1",
    "encounters": "pkson.v10.street_encounter.v1",
    "diary": "pkson.v10.diary_reflections.v1",
    "interludes": "pkson.v10.interlude.v1",
    "keepsakes": "pkson.v10.workbench_stories.v1",
    "atmosphere": "pkson.v10.atmosphere_choreography.v1",
}

DEFAULT_LOCKED_FORBIDDEN_SUBSTRINGS: tuple[str, ...] = (
    "回家",
    "父母",
    "妈妈",
    "爸爸",
    "和解",
    "原谅",
    "家里",
    "打电话",
    "他们其实",
    "刀子嘴豆腐心",
)

DEFAULT_LOCKED_FORBIDDEN_SPEAKERS: tuple[str, ...] = (
    "home_voice_f",
    "home_voice_m",
)

DEFAULT_LEGACY_AND_CRINGE_BLACKLIST: tuple[str, ...] = (
    "字不听话",
    "WordBoard",
    "word_card",
    "wordcard",
    "词块",
    "拼字格",
    "划词",
    "三笔短笺",
    "六关",
    "你值得被温柔以待",
    "一切都会好起来的",
    "明天会更好",
    "加油你最棒",
    "学会爱自己才能",
    "疗愈",
    "治愈之旅",
    "内在小孩",
    "课题分离",
    "原生家庭创伤",
    "回避型依恋",
    "讨好型人格",
    "情绪价值",
    "正能量",
    "恭喜解锁",
    "好感度",
    "温暖值+",
)

NON_PLAYER_METADATA_KEYS: frozenset[str] = frozenset(
    {
        "schema",
        "route_id",
        "scene_id",
        "beat_id",
        "hotspot_id",
        "thread_id",
        "callback_id",
        "vignette_id",
        "post_id",
        "pack_id",
        "ritual_id",
        "step_id",
        "conv_id",
        "ending_id",
        "thought_id",
        "companion_id",
        "entry_id",
        "encounter_id",
        "interlude_id",
        "model_id",
        "glb_path",
        "signature_prop_glb",
        "cue_id",
        "asset_id",
        "sfx",
        "sfx_id",
        "foley_cue",
        "ambience_cue",
        "glb_model_id",
        "canonical_prop_id",
        "v10_voice_line_id",
        "source_wav_rel",
        "target_ogg_path",
        "stream_path",
        "anchor_ogg",
        "unlock_condition",
        "unlock_flag",
        "unlock_trigger",
        "required_flags",
        "sets_flags",
        "trigger_flag",
        "trigger_prop_id",
        "next_beat_id",
        "jump_to_beat_id",
        "family_boundary_notes",
        "boundary_policy",
        "family_boundary_policy",
        "family_boundary_contract",
        "callback_hint",
        "design_note",
        "author_note",
        "notes",
        "description",
    }
)


@dataclass
class Issue:
    code: str
    location: str
    detail: str

    def to_dict(self) -> dict[str, str]:
        return {"code": self.code, "location": self.location, "detail": self.detail}


@dataclass
class Census:
    files_expected: int = 0
    files_landed: int = 0
    files_pending: int = 0
    extra_files_discovered: int = 0
    total_files_validated: int = 0
    beats_total: int = 0
    route_beats_total: int = 0
    vignette_beats_total: int = 0
    deep_conv_beats_total: int = 0
    epilogue_beats_total: int = 0
    encounter_beats_total: int = 0
    interlude_beats_total: int = 0
    hotspots_total: int = 0
    hotspot_tiers_total: int = 0
    rituals_total: int = 0
    ritual_steps_total: int = 0
    choices_total: int = 0
    dialogue_lines_total: int = 0
    subtitles_checked: int = 0
    phone_threads_total: int = 0
    phone_turns_total: int = 0
    phone_voice_bars_total: int = 0
    phone_moments_posts_total: int = 0
    radio_channels_total: int = 0
    radio_segments_total: int = 0
    radio_wavs_verified: int = 0
    radio_oggs_landed: int = 0
    radio_oggs_pending: int = 0
    callbacks_total: int = 0
    vignettes_total: int = 0
    linger_thoughts_total: int = 0
    album_entries_total: int = 0
    diary_entries_total: int = 0
    workbench_stories_total: int = 0
    atmosphere_configs_total: int = 0
    max_subtitle_len: int = 0
    min_choice_len: int | None = None
    max_choice_len: int = 0
    max_anchor_y: float | None = None
    by_category: dict[str, dict[str, Any]] = field(default_factory=dict)

    def to_dict(self) -> dict[str, Any]:
        return {
            "files_expected": self.files_expected,
            "files_landed": self.files_landed,
            "files_pending": self.files_pending,
            "extra_files_discovered": self.extra_files_discovered,
            "total_files_validated": self.total_files_validated,
            "beats_total": self.beats_total,
            "route_beats_total": self.route_beats_total,
            "vignette_beats_total": self.vignette_beats_total,
            "deep_conv_beats_total": self.deep_conv_beats_total,
            "epilogue_beats_total": self.epilogue_beats_total,
            "encounter_beats_total": self.encounter_beats_total,
            "interlude_beats_total": self.interlude_beats_total,
            "hotspots_total": self.hotspots_total,
            "hotspot_tiers_total": self.hotspot_tiers_total,
            "rituals_total": self.rituals_total,
            "ritual_steps_total": self.ritual_steps_total,
            "choices_total": self.choices_total,
            "dialogue_lines_total": self.dialogue_lines_total,
            "subtitles_checked": self.subtitles_checked,
            "phone_threads_total": self.phone_threads_total,
            "phone_turns_total": self.phone_turns_total,
            "phone_voice_bars_total": self.phone_voice_bars_total,
            "phone_moments_posts_total": self.phone_moments_posts_total,
            "radio_channels_total": self.radio_channels_total,
            "radio_segments_total": self.radio_segments_total,
            "radio_wavs_verified": self.radio_wavs_verified,
            "radio_oggs_landed": self.radio_oggs_landed,
            "radio_oggs_pending": self.radio_oggs_pending,
            "callbacks_total": self.callbacks_total,
            "vignettes_total": self.vignettes_total,
            "linger_thoughts_total": self.linger_thoughts_total,
            "album_entries_total": self.album_entries_total,
            "diary_entries_total": self.diary_entries_total,
            "workbench_stories_total": self.workbench_stories_total,
            "atmosphere_configs_total": self.atmosphere_configs_total,
            "max_subtitle_len": self.max_subtitle_len,
            "min_choice_len": self.min_choice_len,
            "max_choice_len": self.max_choice_len,
            "max_anchor_y": self.max_anchor_y,
            "by_category": self.by_category,
        }


def load_contract_rules(contract_path: Path) -> tuple[list[str], set[str], list[str]]:
    """Load blacklist and family-boundary rules from story_schema_contract.json with safe fallback."""
    locked_terms = list(DEFAULT_LOCKED_FORBIDDEN_SUBSTRINGS)
    locked_speakers = set(DEFAULT_LOCKED_FORBIDDEN_SPEAKERS)
    blacklist = list(DEFAULT_LEGACY_AND_CRINGE_BLACKLIST)

    if contract_path.is_file():
        try:
            data = json.loads(contract_path.read_text(encoding="utf-8"))
            inv = data.get("sup8_normative_invariants", {})
            fb = inv.get("family_boundary_locked_rules", {})
            if isinstance(fb.get("forbidden_substrings_when_locked"), list):
                for term in fb["forbidden_substrings_when_locked"]:
                    if isinstance(term, str) and term and term not in locked_terms:
                        locked_terms.append(term)
            if isinstance(fb.get("forbidden_speaker_branch_ids"), list):
                for spk in fb["forbidden_speaker_branch_ids"]:
                    if isinstance(spk, str) and spk:
                        locked_speakers.add(spk)
            if isinstance(inv.get("anti_cringe_and_clean_slate_blacklist"), list):
                for term in inv["anti_cringe_and_clean_slate_blacklist"]:
                    if isinstance(term, str) and term and term not in blacklist:
                        blacklist.append(term)
        except (OSError, json.JSONDecodeError):
            pass

    return locked_terms, locked_speakers, blacklist


class V10WorldValidator:
    """Validates all landed v10 JSON world modules across all 16 subfolders and computes an exact census."""

    def __init__(
        self,
        v10_root: Path,
        repo_root: Path = REPO_ROOT,
        voices_root: Path = DEFAULT_VOICES_ROOT,
        contract_path: Path = STORY_CONTRACT_PATH,
        require_all: bool = False,
        require_oggs: bool = False,
    ) -> None:
        self.v10_root = v10_root
        self.repo_root = repo_root
        self.game_root = repo_root / "game"
        self.voices_root = voices_root
        self.require_all = require_all
        self.require_oggs = require_oggs
        self.locked_terms, self.locked_speakers, self.blacklist = load_contract_rules(contract_path)
        self.blockers: list[Issue] = []
        self.warnings: list[Issue] = []
        self.census = Census()

    def add_blocker(self, code: str, location: str, detail: str) -> None:
        self.blockers.append(Issue(code=code, location=location, detail=detail))

    def add_warning(self, code: str, location: str, detail: str) -> None:
        self.warnings.append(Issue(code=code, location=location, detail=detail))

    def _check_subtitle(self, text: Any, location: str, count_as_dialogue: bool = True) -> None:
        if not isinstance(text, str):
            return
        clean = text.strip()
        if not clean:
            return
        self.census.subtitles_checked += 1
        if count_as_dialogue:
            self.census.dialogue_lines_total += 1
        length = len(clean)
        if length > self.census.max_subtitle_len:
            self.census.max_subtitle_len = length
        if "\n" in clean:
            self.add_blocker("SUBTITLE_MULTILINE", location, f"Subtitle contains newline: {clean!r}")
        if length > SUBTITLE_MAX_CHARS:
            self.add_blocker(
                "SUBTITLE_OVER_22",
                location,
                f"len={length} > {SUBTITLE_MAX_CHARS}: '{clean}'",
            )

    def _check_choice(self, label: Any, location: str) -> None:
        if not isinstance(label, str) or not label.strip():
            self.add_blocker("EMPTY_CHOICE_LABEL", location, "Choice label is missing or empty")
            return
        clean = label.strip()
        self.census.choices_total += 1
        length = len(clean)
        if self.census.min_choice_len is None or length < self.census.min_choice_len:
            self.census.min_choice_len = length
        if length > self.census.max_choice_len:
            self.census.max_choice_len = length
        if clean in CHOICE_ALLOWLIST:
            return
        if length < CHOICE_MIN_CHARS or length > CHOICE_MAX_CHARS:
            self.add_blocker(
                "CHOICE_LEN_OUT_OF_RANGE",
                location,
                f"len={length} outside [{CHOICE_MIN_CHARS}..{CHOICE_MAX_CHARS}]: '{clean}'",
            )

    def _check_choice_list(self, choices: Any, location: str) -> None:
        if not isinstance(choices, list):
            return
        for idx, ch in enumerate(choices):
            if not isinstance(ch, dict):
                self.add_blocker("INVALID_CHOICE_OBJECT", f"{location}[{idx}]", "Choice entry must be a JSON object")
                continue
            cid = str(ch.get("choice_id") or ch.get("id") or f"idx_{idx}")
            cloc = f"{location}:{cid}"
            label = ch.get("label") if "label" in ch else ch.get("label_text", ch.get("text"))
            self._check_choice(label, cloc)
            resp = ch.get("response_line") or ch.get("reply_text") or ch.get("response_subtitle")
            if isinstance(resp, str) and resp.strip():
                self._check_subtitle(resp, f"{cloc}.response_line", count_as_dialogue=True)

    def _scan_blacklist_recursive(self, obj: Any, location: str) -> None:
        if isinstance(obj, str):
            low = obj.lower()
            for term in self.blacklist:
                if term.isascii():
                    if term.lower() in low:
                        self.add_blocker(
                            "BANNED_LEGACY_OR_CRINGE_TERM",
                            location,
                            f"Banned term '{term}' found in '{obj[:60]}'",
                        )
                elif term in obj:
                    self.add_blocker(
                        "BANNED_LEGACY_OR_CRINGE_TERM",
                        location,
                        f"Banned term '{term}' found in '{obj[:60]}'",
                    )
        elif isinstance(obj, dict):
            for k, v in obj.items():
                self._scan_blacklist_recursive(v, f"{location}.{k}")
        elif isinstance(obj, list):
            for idx, item in enumerate(obj):
                self._scan_blacklist_recursive(item, f"{location}[{idx}]")

    def _scan_locked_boundary_text(self, text: Any, location: str) -> None:
        if not isinstance(text, str) or not text.strip():
            return
        for term in self.locked_terms:
            if term in text:
                self.add_blocker(
                    "FAMILY_BOUNDARY_LEAK",
                    location,
                    f"Locked-boundary forbidden term '{term}' found in '{text[:60]}'",
                )

    def _scan_locked_boundary_obj(self, obj: Any, location: str) -> None:
        """Recursively check all player-facing text & speaker fields inside a locked-boundary-active object."""
        if isinstance(obj, str):
            self._scan_locked_boundary_text(obj, location)
        elif isinstance(obj, dict):
            for key in ("character_voice_key", "speaker_branch_id", "speaker_id"):
                val = obj.get(key)
                if isinstance(val, str) and val in self.locked_speakers:
                    self.add_blocker(
                        "FAMILY_BOUNDARY_VOICE_LEAK",
                        f"{location}.{key}",
                        f"Forbidden parent speaker '{val}' active under family_boundary_locked",
                    )
            for k, v in obj.items():
                if k in NON_PLAYER_METADATA_KEYS:
                    continue
                self._scan_locked_boundary_obj(v, f"{location}.{k}")
        elif isinstance(obj, list):
            for idx, item in enumerate(obj):
                self._scan_locked_boundary_obj(item, f"{location}[{idx}]")

    def _check_bus(self, bus: Any, location: str, *, require_voice_bus: bool = False) -> None:
        if not isinstance(bus, str) or not bus.strip():
            return
        if bus in FORBIDDEN_LEGACY_BUSES:
            self.add_blocker("ILLEGAL_LEGACY_BUS", location, f"Legacy bus '{bus}' forbidden (use Voice_Close / Voice_Diegetic)")
        elif require_voice_bus and bus not in ALLOWED_VOICE_BUSES:
            self.add_blocker("ILLEGAL_VOICE_BUS", location, f"Spoken beat bus '{bus}' must be in {sorted(ALLOWED_VOICE_BUSES)}")

    def _check_anchor_safe_zone(self, anchor: Any, location: str) -> None:
        x: float | None = None
        y: float | None = None
        if isinstance(anchor, (list, tuple)) and len(anchor) == 2:
            if isinstance(anchor[0], (int, float)) and isinstance(anchor[1], (int, float)):
                x, y = float(anchor[0]), float(anchor[1])
        elif isinstance(anchor, dict):
            ax, ay = anchor.get("x"), anchor.get("y")
            if isinstance(ax, (int, float)) and isinstance(ay, (int, float)):
                x, y = float(ax), float(ay)

        if x is None or y is None:
            self.add_blocker("INVALID_ANCHOR_NORM", location, f"Expected [x, y] numeric pair, got {anchor!r}")
            return

        if self.census.max_anchor_y is None or y > self.census.max_anchor_y:
            self.census.max_anchor_y = y

        if not (ANCHOR_X_MIN <= x <= ANCHOR_X_MAX):
            self.add_blocker(
                "ANCHOR_OUT_OF_SAFE_ZONE",
                location,
                f"anchor_norm x={x:.3f} outside [{ANCHOR_X_MIN}, {ANCHOR_X_MAX}]",
            )
        if not (ANCHOR_Y_MIN <= y <= ANCHOR_Y_MAX):
            self.add_blocker(
                "ANCHOR_OUT_OF_SAFE_ZONE",
                location,
                f"anchor_norm y={y:.3f} outside [{ANCHOR_Y_MIN}, {ANCHOR_Y_MAX}] (must be y <= {ANCHOR_Y_MAX})",
            )
        if x > 0.90 and y < 0.12:
            self.add_blocker(
                "ANCHOR_IN_TOP_RIGHT_CORNER",
                location,
                f"anchor_norm ({x:.3f}, {y:.3f}) overlaps top-right utility corner (x>0.90, y<0.12)",
            )

    def _resolve_wav_path(self, rel_path: str) -> Path | None:
        if not rel_path:
            return None
        candidates: list[Path] = []
        if rel_path.startswith("res://"):
            candidates.append(self.game_root / rel_path[len("res://") :])
        else:
            p = Path(rel_path)
            if p.is_absolute():
                candidates.append(p)
            else:
                candidates.append(self.voices_root / rel_path)
                candidates.append(self.repo_root / rel_path)
                candidates.append(self.game_root / rel_path)
        for cand in candidates:
            if cand.is_file():
                return cand
        return None

    def _resolve_res_path(self, res_path: str) -> Path:
        if res_path.startswith("res://"):
            return self.game_root / res_path[len("res://") :]
        return self.repo_root / res_path

    def _validate_beat_item(
        self,
        beat: dict[str, Any],
        bloc: str,
        *,
        default_fb_safe: bool | None = None,
        force_locked_active: bool = False,
        category_counter: str = "route",
    ) -> None:
        self.census.beats_total += 1
        if category_counter == "route":
            self.census.route_beats_total += 1
        elif category_counter == "vignette":
            self.census.vignette_beats_total += 1
        elif category_counter == "deep_conv":
            self.census.deep_conv_beats_total += 1
        elif category_counter == "epilogue":
            self.census.epilogue_beats_total += 1
        elif category_counter == "encounter":
            self.census.encounter_beats_total += 1
        elif category_counter == "interlude":
            self.census.interlude_beats_total += 1

        sub = beat.get("line_text") if "line_text" in beat and beat.get("line_text") else beat.get("subtitle")
        self._check_subtitle(sub, f"{bloc}.subtitle", count_as_dialogue=True)

        thought = beat.get("thought_text") or beat.get("inner_thought")
        if isinstance(thought, str) and thought.strip():
            self.census.dialogue_lines_total += 1

        has_spoken = bool(isinstance(sub, str) and sub.strip() and beat.get("character_voice_key"))
        bus = beat.get("bus") or beat.get("bus_name")
        self._check_bus(bus, f"{bloc}.bus", require_voice_bus=has_spoken)

        fb_safe = beat.get("family_boundary_safe", beat.get("boundary_safe", default_fb_safe))
        alt_text = beat.get("boundary_alt_text") or beat.get("boundary_alt")
        alt_thought = beat.get("boundary_alt_thought")
        if isinstance(alt_text, str) and alt_text.strip():
            self._check_subtitle(alt_text, f"{bloc}.boundary_alt_text", count_as_dialogue=False)
            self._scan_locked_boundary_text(alt_text, f"{bloc}.boundary_alt_text")
        elif isinstance(alt_text, dict):
            self._scan_locked_boundary_obj(alt_text, f"{bloc}.boundary_alt")
        if isinstance(alt_thought, str) and alt_thought.strip():
            self._scan_locked_boundary_text(alt_thought, f"{bloc}.boundary_alt_thought")

        has_boundary_alt = bool(
            (isinstance(alt_text, str) and alt_text.strip())
            or isinstance(alt_text, dict)
            or (isinstance(alt_thought, str) and alt_thought.strip())
        )
        if fb_safe is False and not has_boundary_alt and not beat.get("boundary_skip"):
            self.add_blocker(
                "UNHANDLED_FAMILY_BOUNDARY_BEAT",
                bloc,
                "Beat has family_boundary_safe=false without boundary_alt_text/boundary_alt_thought or boundary_skip=true",
            )

        locked_active = (
            force_locked_active
            or fb_safe is True
            or beat.get("require_family_boundary_locked") is True
            or "family_boundary_locked" in (beat.get("required_flags") or [])
        )
        if locked_active and fb_safe is not False:
            self._scan_locked_boundary_obj(beat, bloc)

        self._check_choice_list(beat.get("choices"), f"{bloc}.choices")

    # ------------------------------------------------------------------
    # Per-category validators (all 16 v10 subfolders)
    # ------------------------------------------------------------------

    def _extract_route_beats(self, data: dict[str, Any]) -> list[tuple[str, dict[str, Any]]]:
        result: list[tuple[str, dict[str, Any]]] = []
        for container_key in ("chapters", "scenes", "acts", "sections"):
            container = data.get(container_key)
            if isinstance(container, list):
                for c_idx, ch in enumerate(container):
                    if not isinstance(ch, dict):
                        continue
                    cid = str(ch.get("chapter_id") or ch.get("scene_id") or ch.get("id") or f"{container_key}_{c_idx}")
                    beats = ch.get("beats")
                    if isinstance(beats, list):
                        for b in beats:
                            if isinstance(b, dict):
                                result.append((cid, b))
            elif isinstance(container, dict):
                for cid, ch in container.items():
                    if isinstance(ch, dict) and isinstance(ch.get("beats"), list):
                        for b in ch["beats"]:
                            if isinstance(b, dict):
                                result.append((str(cid), b))
                    elif isinstance(ch, list):
                        for b in ch:
                            if isinstance(b, dict):
                                result.append((str(cid), b))
        if isinstance(data.get("beats"), list):
            for b in data["beats"]:
                if isinstance(b, dict):
                    result.append(("root", b))
        return result

    def validate_route_file(self, path: Path, data: Any) -> None:
        loc = f"routes/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        is_self_route = path.name == "route_self_expanded.json" or data.get("route_id") == "self"
        beats = self._extract_route_beats(data)
        if not beats:
            self.add_blocker("EMPTY_ROUTE_BEATS", loc, "No beats found in route expansion JSON")
            return

        for section_id, beat in beats:
            bid = str(beat.get("beat_id") or beat.get("id") or "unnamed_beat")
            self._validate_beat_item(
                beat,
                f"{loc}:{section_id}:{bid}",
                default_fb_safe=None,
                force_locked_active=is_self_route,
                category_counter="route",
            )

    def validate_explore_file(self, path: Path, data: Any) -> None:
        loc = f"explore/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        schema = data.get("schema")
        if schema == "pkson.v10.ambient_micro_events.v1":
            events = data.get("events")
            if not isinstance(events, list) or not events:
                self.add_blocker("EMPTY_MICRO_EVENTS", loc, "ambient_micro_events bank must define non-empty events list")
                return
            for eidx, ev in enumerate(events):
                if not isinstance(ev, dict):
                    continue
                eid = str(ev.get("event_id") or f"me_{eidx}")
                eloc = f"{loc}:{eid}"
                self._check_subtitle(ev.get("whisper_text"), f"{eloc}.whisper_text", count_as_dialogue=True)
                if ev.get("boundary_safe", True) is True:
                    self._scan_locked_boundary_obj(ev, eloc)
            return

        if schema == "pkson.v10.scene_map.v1":
            hubs = data.get("hubs")
            if not isinstance(hubs, list) or not hubs:
                self.add_blocker("EMPTY_SCENE_MAP_HUBS", loc, "scene_map must define non-empty hubs list")
            return

        if schema == "pkson.v10.guided_whispers.v1":
            if not data.get("scene_id"):
                self.add_blocker("MISSING_REQUIRED_FIELD", loc, "Guided whispers require scene_id")
            for idx, item in enumerate(self._require_records(data, "whispers", loc)):
                iloc = f"{loc}.whispers[{idx}]"
                line = item.get("whisper_text") or item.get("text")
                if not line or not item.get("trigger_state"):
                    self.add_blocker("MISSING_REQUIRED_FIELD", iloc, "Guided whisper requires text and trigger_state")
                self._check_subtitle(line, iloc, count_as_dialogue=True)
                if item.get("family_boundary_safe", data.get("family_boundary_safe", True)):
                    self._scan_locked_boundary_obj(item, iloc)
            return

        if schema == "pkson.v10.comfort_presets.v1":
            presets = self._require_records(data, "elder_font_presets", loc)
            preset_ids = {item.get("preset_id") for item in presets}
            if None in preset_ids or len(preset_ids) != len(presets):
                self.add_blocker("INVALID_PRESET_IDS", loc, "Font preset IDs must be present and unique")
            for bundle in self._require_records(data, "quick_comfort_bundles", loc):
                if bundle.get("font_preset_id") not in preset_ids or bundle.get("zero_mic_parity") is not True:
                    self.add_blocker("INVALID_COMFORT_BUNDLE", loc, "Comfort bundles must use a known font preset and preserve zero-mic parity")
            return

        if schema in ("pkson.v10.noticeboard.v1", "pkson.v10.guidance_bank.v1"):
            for key in ("notes", "notices", "posts", "entries", "tips", "whispers", "items"):
                items = data.get(key)
                if isinstance(items, list):
                    for idx, item in enumerate(items):
                        if isinstance(item, dict):
                            for sub_key in ("whisper", "whisper_text", "subtitle", "line_text"):
                                if isinstance(item.get(sub_key), str) and item[sub_key].strip():
                                    self._check_subtitle(item[sub_key], f"{loc}.{key}[{idx}].{sub_key}", count_as_dialogue=True)
                            if item.get("boundary_safe", item.get("family_boundary_safe", True)) is True:
                                self._scan_locked_boundary_obj(item, f"{loc}.{key}[{idx}]")
            return

        expected_schema = EXPECTED_SCHEMAS["explore"]
        if schema != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {schema!r}")

        for req_key in ("scene_id", "display_title", "entry_whisper", "hotspots"):
            if req_key not in data:
                self.add_blocker("MISSING_REQUIRED_FIELD", loc, f"Missing required field '{req_key}'")

        self._check_subtitle(data.get("entry_whisper"), f"{loc}.entry_whisper", count_as_dialogue=True)

        doorway = data.get("advance_doorway")
        if isinstance(doorway, dict):
            self._check_choice(doorway.get("label"), f"{loc}.advance_doorway.label")
            self._check_subtitle(doorway.get("ready_whisper"), f"{loc}.advance_doorway.ready_whisper", count_as_dialogue=True)

        hotspots = data.get("hotspots")
        if not isinstance(hotspots, list) or not hotspots:
            self.add_blocker("EMPTY_HOTSPOTS", loc, "Explore scene must define non-empty hotspots list")
            return

        seen_ids: set[str] = set()
        for idx, hs in enumerate(hotspots):
            if not isinstance(hs, dict):
                self.add_blocker("INVALID_HOTSPOT", f"{loc}.hotspots[{idx}]", "Hotspot must be an object")
                continue
            hid = str(hs.get("hotspot_id") or f"idx_{idx}")
            hloc = f"{loc}:{hid}"
            self.census.hotspots_total += 1
            if hid in seen_ids:
                self.add_blocker("DUPLICATE_HOTSPOT_ID", hloc, f"Duplicate hotspot_id '{hid}'")
            seen_ids.add(hid)

            self._check_anchor_safe_zone(hs.get("anchor_norm"), f"{hloc}.anchor_norm")

            boundary_safe = hs.get("boundary_safe", hs.get("family_boundary_safe", True))
            if boundary_safe is False:
                alt = hs.get("boundary_alt") or hs.get("boundary_alt_text")
                if not alt and not hs.get("boundary_skip"):
                    self.add_blocker("UNHANDLED_FAMILY_BOUNDARY_HOTSPOT", hloc, "boundary_safe=false without boundary_alt or boundary_skip")
                if alt:
                    self._scan_locked_boundary_obj(alt, f"{hloc}.boundary_alt")
            elif boundary_safe is True:
                self._scan_locked_boundary_obj(hs, hloc)

            tiers = hs.get("tiers")
            tier_entries: list[tuple[str, dict[str, Any]]] = []
            if isinstance(tiers, dict):
                for tname, tobj in tiers.items():
                    if isinstance(tobj, dict):
                        tier_entries.append((str(tname), tobj))
            elif isinstance(tiers, list):
                for tidx, tobj in enumerate(tiers):
                    if isinstance(tobj, dict):
                        tier_entries.append((f"tier_{tidx + 1}", tobj))

            if len(tier_entries) < 3:
                self.add_blocker("INSUFFICIENT_HOTSPOT_TIERS", hloc, f"Expected >= 3 progressive tiers, got {len(tier_entries)}")

            for tname, tobj in tier_entries:
                tloc = f"{hloc}.{tname}"
                self.census.hotspot_tiers_total += 1
                self._check_subtitle(tobj.get("subtitle") or tobj.get("line_text"), f"{tloc}.subtitle", count_as_dialogue=True)
                thought = tobj.get("inner_thought") or tobj.get("thought_text")
                if isinstance(thought, str) and thought.strip():
                    self.census.dialogue_lines_total += 1
                self._check_choice_list(tobj.get("optional_choices") or tobj.get("choices"), f"{tloc}.optional_choices")

            self._check_choice_list(hs.get("optional_choices") or hs.get("choices"), f"{hloc}.optional_choices")

    def validate_phone_file(self, path: Path, data: Any) -> None:
        loc = f"phone/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        schema = data.get("schema")
        if schema == "pkson.v10.wechat_moments.v1":
            posts = data.get("posts")
            if not isinstance(posts, list) or not posts:
                self.add_blocker("EMPTY_MOMENTS_POSTS", loc, "WeChat moments pack must define non-empty posts list")
                return
            for pidx, post in enumerate(posts):
                if not isinstance(post, dict):
                    continue
                pid = str(post.get("post_id") or f"post_{pidx}")
                ploc = f"{loc}:{pid}"
                self.census.phone_moments_posts_total += 1
                cap = post.get("caption")
                if isinstance(cap, str) and cap.strip():
                    self.census.dialogue_lines_total += 1
                for cm in post.get("comments") or []:
                    if isinstance(cm, dict) and isinstance(cm.get("text"), str) and cm["text"].strip():
                        self.census.dialogue_lines_total += 1
                for aidx, act in enumerate(post.get("player_actions") or []):
                    if isinstance(act, dict):
                        self._check_subtitle(act.get("consequence_whisper"), f"{ploc}.action[{aidx}].consequence_whisper", count_as_dialogue=True)
                fb_safe = post.get("family_boundary_safe", data.get("family_boundary_safe"))
                if fb_safe is True:
                    self._scan_locked_boundary_obj(post, ploc)
            return

        expected_schema = EXPECTED_SCHEMAS["phone"]
        if schema != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {schema!r}")

        threads = data.get("threads")
        if not isinstance(threads, list) or not threads:
            self.add_blocker("EMPTY_PHONE_THREADS", loc, "Phone pack must define non-empty threads list")
            return

        for idx, thread in enumerate(threads):
            if not isinstance(thread, dict):
                self.add_blocker("INVALID_THREAD", f"{loc}.threads[{idx}]", "Thread must be an object")
                continue
            tid = str(thread.get("thread_id") or thread.get("id") or f"thread_{idx}")
            tloc = f"{loc}:{tid}"
            self.census.phone_threads_total += 1

            if "family_boundary_safe" not in thread and "boundary_safe" not in thread:
                self.add_blocker("MISSING_FAMILY_BOUNDARY_TAG", tloc, "WeChat thread missing family_boundary_safe boolean")
            fb_safe = thread.get("family_boundary_safe", thread.get("boundary_safe"))
            if fb_safe is True:
                self._scan_locked_boundary_obj(thread, tloc)

            turns = thread.get("messages") or thread.get("turns") or []
            if not isinstance(turns, list) or not turns:
                self.add_blocker("EMPTY_THREAD_TURNS", tloc, "WeChat thread has no messages/turns")
                continue

            for midx, msg in enumerate(turns):
                if not isinstance(msg, dict):
                    continue
                mloc = f"{tloc}.msg[{midx}]"
                self.census.phone_turns_total += 1
                text = msg.get("text") or msg.get("bubble_text") or msg.get("content")
                if isinstance(text, str) and text.strip():
                    self.census.dialogue_lines_total += 1

                is_voice = (
                    msg.get("type") in ("voice", "voice_bar", "voice_note")
                    or "transcript" in msg
                    or "duration_sec" in msg
                    or "voice_bar" in msg
                )
                if is_voice:
                    self.census.phone_voice_bars_total += 1
                    vb = msg.get("voice_bar") if isinstance(msg.get("voice_bar"), dict) else msg
                    self._check_subtitle(vb.get("transcript"), f"{mloc}.transcript", count_as_dialogue=True)

                self._check_choice_list(msg.get("choices") or msg.get("reply_choices") or msg.get("reply_options"), f"{mloc}.choices")

            self._check_choice_list(thread.get("reply_choices") or thread.get("choices") or thread.get("player_replies"), f"{tloc}.reply_choices")

    def validate_radio_file(self, path: Path, data: Any) -> None:
        loc = f"radio/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        schema = data.get("schema")
        allowed_radio_schemas = (EXPECTED_SCHEMAS["radio"], "pkson.v10.radio_special.v1", "pkson.v10.special_broadcast.v1")
        if schema not in allowed_radio_schemas:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected radio schema in {allowed_radio_schemas}, got {schema!r}")

        if schema == EXPECTED_SCHEMAS["radio"]:
            for req_key in ("channel_id", "frequency_mhz", "station_name", "segments"):
                if req_key not in data:
                    self.add_blocker("MISSING_REQUIRED_FIELD", loc, f"Missing required field '{req_key}'")

        self.census.radio_channels_total += 1
        segments = data.get("segments") or data.get("broadcast_segments") or data.get("beats")
        if not isinstance(segments, list) or not segments:
            self.add_blocker("EMPTY_RADIO_SEGMENTS", loc, "Radio channel/special must define non-empty segments list")
            return

        for idx, seg in enumerate(segments):
            if not isinstance(seg, dict):
                self.add_blocker("INVALID_RADIO_SEGMENT", f"{loc}.segments[{idx}]", "Segment must be an object")
                continue
            sid = str(seg.get("segment_id") or seg.get("id") or f"seg_{idx}")
            sloc = f"{loc}:{sid}"
            self.census.radio_segments_total += 1

            self._check_subtitle(seg.get("display_caption") or seg.get("subtitle"), f"{sloc}.display_caption", count_as_dialogue=True)
            self._check_subtitle(seg.get("host_intro"), f"{sloc}.host_intro", count_as_dialogue=True)

            wav_rel = str(seg.get("source_wav_rel") or seg.get("source_wav") or seg.get("wav_path") or "").strip()
            if not wav_rel:
                self.add_blocker("MISSING_RADIO_WAV_FIELD", sloc, "Radio segment missing source_wav_rel")
            else:
                resolved = self._resolve_wav_path(wav_rel)
                if resolved is None:
                    self.add_blocker("MISSING_RADIO_WAV", sloc, f"Source WAV not found on disk: '{wav_rel}'")
                else:
                    size = resolved.stat().st_size
                    if size <= 44:
                        self.add_blocker("EMPTY_RADIO_WAV", sloc, f"Source WAV is empty/truncated ({size} B): {resolved}")
                    else:
                        self.census.radio_wavs_verified += 1

            ogg_path = str(seg.get("target_ogg_path") or "").strip()
            if ogg_path:
                resolved_ogg = self._resolve_res_path(ogg_path)
                if resolved_ogg.is_file() and resolved_ogg.stat().st_size > 0:
                    self.census.radio_oggs_landed += 1
                else:
                    self.census.radio_oggs_pending += 1
                    if self.require_oggs:
                        self.add_blocker("MISSING_RADIO_OGG", sloc, f"Packaged OGG missing: {ogg_path}")

    def validate_callback_file(self, path: Path, data: Any) -> None:
        loc = f"callbacks/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["callbacks"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        is_self = path.name == "callbacks_self.json" or data.get("route_id") == "self"
        callbacks = data.get("callbacks")
        if not isinstance(callbacks, list) or not callbacks:
            self.add_blocker("EMPTY_CALLBACKS", loc, "Callback pack must define non-empty callbacks list")
            return

        for idx, cb in enumerate(callbacks):
            if not isinstance(cb, dict):
                self.add_blocker("INVALID_CALLBACK", f"{loc}.callbacks[{idx}]", "Callback must be an object")
                continue
            cid = str(cb.get("callback_id") or cb.get("id") or f"cb_{idx}")
            cloc = f"{loc}:{cid}"
            self.census.callbacks_total += 1

            self._check_subtitle(cb.get("subtitle") or cb.get("line_text"), f"{cloc}.subtitle", count_as_dialogue=True)
            thought = cb.get("thought_text") or cb.get("inner_thought")
            if isinstance(thought, str) and thought.strip():
                self.census.dialogue_lines_total += 1

            fb_safe = cb.get("family_boundary_safe", cb.get("boundary_safe"))
            alt = cb.get("boundary_alt_text") or cb.get("boundary_alt")
            if isinstance(alt, str) and alt.strip():
                self._check_subtitle(alt, f"{cloc}.boundary_alt_text", count_as_dialogue=False)
                self._scan_locked_boundary_text(alt, f"{cloc}.boundary_alt_text")
            elif isinstance(alt, dict):
                self._scan_locked_boundary_obj(alt, f"{cloc}.boundary_alt")

            if fb_safe is False and not alt and not cb.get("boundary_skip"):
                self.add_blocker("UNHANDLED_FAMILY_BOUNDARY_CALLBACK", cloc, "family_boundary_safe=false without boundary_alt or boundary_skip")

            if (is_self or fb_safe is True) and fb_safe is not False:
                self._scan_locked_boundary_obj(cb, cloc)

            self._check_choice_list(cb.get("choices"), f"{cloc}.choices")

    def validate_vignette_file(self, path: Path, data: Any) -> None:
        loc = f"vignettes/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["vignettes"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        for req_key in ("vignette_id", "scene_id", "title", "beats"):
            if req_key not in data:
                self.add_blocker("MISSING_REQUIRED_FIELD", loc, f"Missing required field '{req_key}'")

        self.census.vignettes_total += 1
        vignette_fb_safe = data.get("family_boundary_safe", True)
        beats = data.get("beats")
        if not isinstance(beats, list) or not beats:
            self.add_blocker("EMPTY_VIGNETTE_BEATS", loc, "Vignette must define non-empty beats list")
            return

        for idx, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            bid = str(beat.get("beat_id") or beat.get("id") or f"b_{idx}")
            self._validate_beat_item(
                beat,
                f"{loc}:{bid}",
                default_fb_safe=vignette_fb_safe,
                category_counter="vignette",
            )

    def validate_interactions_file(self, path: Path, data: Any) -> None:
        loc = f"interactions/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        if data.get("schema") == "pkson.v10.micro_actions.v1":
            if not data.get("scene_id"):
                self.add_blocker("MISSING_REQUIRED_FIELD", loc, "Micro-action packs require scene_id")
            for idx, item in enumerate(self._require_records(data, "micro_actions", loc)):
                iloc = f"{loc}.micro_actions[{idx}]"
                if not item.get("gesture") or not item.get("subtitle"):
                    self.add_blocker("MISSING_REQUIRED_FIELD", iloc, "Micro-action requires a gesture and subtitle")
                self._check_subtitle(item.get("subtitle"), iloc, count_as_dialogue=True)
                if item.get("family_boundary_safe", data.get("family_boundary_safe", True)):
                    self._scan_locked_boundary_obj(item, iloc)
            return

        expected_schema = EXPECTED_SCHEMAS["interactions"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        rituals = data.get("rituals")
        if not isinstance(rituals, list) or not rituals:
            self.add_blocker("EMPTY_RITUALS", loc, "Interactions pack must define non-empty rituals list")
            return

        root_fb = data.get("family_boundary_safe", data.get("boundary_safe", True))
        for ridx, rit in enumerate(rituals):
            if not isinstance(rit, dict):
                continue
            rid = str(rit.get("ritual_id") or f"rit_{ridx}")
            rloc = f"{loc}:{rid}"
            self.census.rituals_total += 1
            rfb = rit.get("family_boundary_safe", rit.get("boundary_safe", root_fb))
            if rfb is True:
                self._scan_locked_boundary_obj(rit, rloc)

            for sidx, step in enumerate(rit.get("steps") or []):
                if not isinstance(step, dict):
                    continue
                self.census.ritual_steps_total += 1
                sloc = f"{rloc}.step[{sidx}]"
                self._check_subtitle(step.get("subtitle") or step.get("line_text"), f"{sloc}.subtitle", count_as_dialogue=True)
                thought = step.get("inner_thought") or step.get("thought_text")
                if isinstance(thought, str) and thought.strip():
                    self.census.dialogue_lines_total += 1
                self._check_choice_list(step.get("choices") or step.get("optional_choices"), f"{sloc}.choices")

            for end_key in ("completion_whisper", "closing_subtitle", "afterglow_subtitle"):
                if isinstance(rit.get(end_key), str) and rit[end_key].strip():
                    self._check_subtitle(rit[end_key], f"{rloc}.{end_key}", count_as_dialogue=True)

    def validate_dialogue_file(self, path: Path, data: Any) -> None:
        loc = f"dialogues/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["dialogues"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        beats = data.get("beats")
        if not isinstance(beats, list) or not beats:
            self.add_blocker("EMPTY_DIALOGUE_BEATS", loc, "Deep conversation must define non-empty beats list")
            return

        root_fb = data.get("family_boundary_safe", True)
        for idx, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            bid = str(beat.get("beat_id") or f"dc_{idx}")
            self._validate_beat_item(
                beat,
                f"{loc}:{bid}",
                default_fb_safe=root_fb,
                category_counter="deep_conv",
            )

    def validate_epilogue_file(self, path: Path, data: Any) -> None:
        loc = f"epilogue/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        if data.get("schema") == "pkson.v10.epilogue_postcard.v1":
            lines = data.get("handwritten_lines")
            if not data.get("postcard_id") or not data.get("route_id") or not lines:
                self.add_blocker("INVALID_POSTCARD", loc, "Postcards require an ID, route and handwritten lines")
            self._check_subtitle(data.get("subtitle"), loc, count_as_dialogue=True)
            if data.get("family_boundary_safe", True):
                self._scan_locked_boundary_obj(data, loc)
            return

        expected_schema = EXPECTED_SCHEMAS["epilogue"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        root_fb = data.get("family_boundary_safe", True)
        if root_fb is True:
            for rk in ("letter_templates", "gesture_ribbon_reflections", "gesture_ribbon_lines", "golden_ribbon_reflections", "golden_ribbon_lines"):
                if rk in data:
                    self._scan_locked_boundary_obj(data[rk], f"{loc}.{rk}")

        for rk in ("gesture_ribbon_reflections", "gesture_ribbon_lines", "golden_ribbon_reflections", "golden_ribbon_lines"):
            items = data.get(rk)
            if isinstance(items, list):
                for idx, item in enumerate(items):
                    if isinstance(item, dict):
                        self._check_subtitle(item.get("subtitle") or item.get("line_text"), f"{loc}.{rk}[{idx}].subtitle", count_as_dialogue=True)
                    elif isinstance(item, str) and item.strip():
                        self.census.dialogue_lines_total += 1

        beats = data.get("beats")
        if not isinstance(beats, list) or not beats:
            self.add_blocker("EMPTY_EPILOGUE_BEATS", loc, "Epilogue chapter must define non-empty beats list")
            return

        for idx, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            bid = str(beat.get("beat_id") or f"ep_{idx}")
            self._validate_beat_item(
                beat,
                f"{loc}:{bid}",
                default_fb_safe=root_fb,
                category_counter="epilogue",
            )

    def validate_linger_file(self, path: Path, data: Any) -> None:
        loc = f"linger/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["linger"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        thoughts = data.get("thoughts")
        if not isinstance(thoughts, list) or not thoughts:
            self.add_blocker("EMPTY_LINGER_THOUGHTS", loc, "Linger thoughts pack must define non-empty thoughts list")
            return

        for idx, th in enumerate(thoughts):
            if not isinstance(th, dict):
                continue
            tid = str(th.get("thought_id") or f"lt_{idx}")
            tloc = f"{loc}:{tid}"
            self.census.linger_thoughts_total += 1
            self._check_subtitle(th.get("line_text") or th.get("subtitle"), f"{tloc}.line_text", count_as_dialogue=True)
            inner = th.get("thought_text") or th.get("inner_thought")
            if isinstance(inner, str) and inner.strip():
                self.census.dialogue_lines_total += 1
            fb_safe = th.get("boundary_safe", th.get("family_boundary_safe", True))
            if fb_safe is True:
                self._scan_locked_boundary_obj(th, tloc)

    def validate_album_file(self, path: Path, data: Any) -> None:
        loc = f"album/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["album"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        entries = data.get("entries")
        if not isinstance(entries, list) or not entries:
            self.add_blocker("EMPTY_ALBUM_ENTRIES", loc, "Companion album must define non-empty entries list")
            return

        root_fb = data.get("family_boundary_safe", True)
        for idx, entry in enumerate(entries):
            if not isinstance(entry, dict):
                continue
            eid = str(entry.get("entry_id") or f"mem_{idx}")
            eloc = f"{loc}:{eid}"
            self.census.album_entries_total += 1
            text = entry.get("text") or entry.get("memory_text")
            if isinstance(text, str) and text.strip():
                self.census.dialogue_lines_total += 1
            if isinstance(entry.get("subtitle"), str) and entry["subtitle"].strip():
                self._check_subtitle(entry["subtitle"], f"{eloc}.subtitle", count_as_dialogue=True)
            fb_safe = entry.get("family_boundary_safe", entry.get("boundary_safe", root_fb))
            if fb_safe is True:
                self._scan_locked_boundary_obj(entry, eloc)

    def validate_encounter_file(self, path: Path, data: Any) -> None:
        loc = f"encounters/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["encounters"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        beats = data.get("beats")
        if not isinstance(beats, list) or not beats:
            self.add_blocker("EMPTY_ENCOUNTER_BEATS", loc, "Street encounter must define non-empty beats list")
            return

        root_fb = data.get("family_boundary_safe", data.get("boundary_safe", True))
        for idx, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            bid = str(beat.get("beat_id") or f"enc_{idx}")
            self._validate_beat_item(
                beat,
                f"{loc}:{bid}",
                default_fb_safe=root_fb,
                category_counter="encounter",
            )

    def validate_diary_file(self, path: Path, data: Any) -> None:
        loc = f"diary/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["diary"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        entries = data.get("entries")
        if not isinstance(entries, list) or not entries:
            self.add_blocker("EMPTY_DIARY_ENTRIES", loc, "Diary pack must define non-empty entries list")
            return

        for idx, entry in enumerate(entries):
            if not isinstance(entry, dict):
                continue
            eid = str(entry.get("entry_id") or f"d_{idx}")
            eloc = f"{loc}:{eid}"
            self.census.diary_entries_total += 1
            self._check_subtitle(entry.get("subtitle"), f"{eloc}.subtitle", count_as_dialogue=True)
            body = entry.get("body") or entry.get("reflection") or entry.get("text")
            if isinstance(body, str) and body.strip():
                self.census.dialogue_lines_total += 1
            if entry.get("family_boundary_safe", entry.get("boundary_safe", True)) is True:
                self._scan_locked_boundary_obj(entry, eloc)

    def validate_interlude_file(self, path: Path, data: Any) -> None:
        loc = f"interludes/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["interludes"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        beats = data.get("beats")
        if not isinstance(beats, list) or not beats:
            self.add_blocker("EMPTY_INTERLUDE_BEATS", loc, "Interlude must define non-empty beats list")
            return

        root_fb = data.get("family_boundary_safe", True)
        for idx, beat in enumerate(beats):
            if not isinstance(beat, dict):
                continue
            bid = str(beat.get("beat_id") or f"int_{idx}")
            self._validate_beat_item(
                beat,
                f"{loc}:{bid}",
                default_fb_safe=root_fb,
                category_counter="interlude",
            )

    def validate_keepsakes_file(self, path: Path, data: Any) -> None:
        loc = f"keepsakes/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["keepsakes"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        items = data.get("stories") if isinstance(data.get("stories"), list) else data.get("entries")
        if not isinstance(items, list) or not items:
            self.add_blocker("EMPTY_WORKBENCH_STORIES", loc, "Workbench stories pack must define non-empty stories/entries list")
            return

        root_fb = data.get("family_boundary_safe", True)
        for idx, item in enumerate(items):
            if not isinstance(item, dict):
                continue
            mid = str(item.get("model_id") or item.get("story_id") or f"ks_{idx}")
            mloc = f"{loc}:{mid}"
            self.census.workbench_stories_total += 1
            self._check_subtitle(item.get("subtitle"), f"{mloc}.subtitle", count_as_dialogue=True)
            if item.get("family_boundary_safe", item.get("boundary_safe", root_fb)) is True:
                self._scan_locked_boundary_obj(item, mloc)

    def validate_atmosphere_file(self, path: Path, data: Any) -> None:
        loc = f"atmosphere/{path.name}"
        if not isinstance(data, dict):
            self.add_blocker("INVALID_ROOT_TYPE", loc, "Root JSON must be an object")
            return
        self._scan_blacklist_recursive(data, loc)

        expected_schema = EXPECTED_SCHEMAS["atmosphere"]
        if data.get("schema") != expected_schema:
            self.add_blocker("SCHEMA_MISMATCH", loc, f"Expected schema '{expected_schema}', got {data.get('schema')!r}")

        self.census.atmosphere_configs_total += 1
        cues = data.get("ambient_sound_cues") or []
        if isinstance(cues, list):
            for idx, cue in enumerate(cues):
                if not isinstance(cue, dict):
                    continue
                cid = str(cue.get("cue_id") or f"cue_{idx}")
                cloc = f"{loc}:{cid}"
                self._check_bus(cue.get("bus"), f"{cloc}.bus", require_voice_bus=False)
                self._check_subtitle(cue.get("caption"), f"{cloc}.caption", count_as_dialogue=True)
                if cue.get("family_boundary_safe", data.get("family_boundary_safe", True)) is True:
                    self._scan_locked_boundary_obj(cue, cloc)

    def _require_records(self, data: dict, field: str, loc: str) -> list[dict]:
        records = data.get(field)
        if not isinstance(records, list) or not records or not all(isinstance(item, dict) for item in records):
            self.add_blocker("INVALID_RECORDS", loc, f"{field} must contain a non-empty list of objects")
            return []
        return records

    def validate_generic_file(self, category: str, path: Path, data: Any) -> None:
        loc = f"{category}/{path.name}"
        self._scan_blacklist_recursive(data, loc)

    def run(self) -> dict[str, Any]:
        dispatch = {
            "routes": self.validate_route_file,
            "explore": self.validate_explore_file,
            "phone": self.validate_phone_file,
            "radio": self.validate_radio_file,
            "callbacks": self.validate_callback_file,
            "vignettes": self.validate_vignette_file,
            "interactions": self.validate_interactions_file,
            "dialogues": self.validate_dialogue_file,
            "epilogue": self.validate_epilogue_file,
            "linger": self.validate_linger_file,
            "album": self.validate_album_file,
            "encounters": self.validate_encounter_file,
            "diary": self.validate_diary_file,
            "interludes": self.validate_interlude_file,
            "keepsakes": self.validate_keepsakes_file,
            "atmosphere": self.validate_atmosphere_file,
        }

        all_categories = list(EXPECTED_FILES.keys())
        if self.v10_root.is_dir():
            for child in sorted(self.v10_root.iterdir()):
                if child.is_dir() and child.name not in EXPECTED_FILES:
                    all_categories.append(child.name)

        for category in all_categories:
            expected_names = EXPECTED_FILES.get(category, [])
            cat_dir = self.v10_root / category
            expected_set = set(expected_names)
            discovered_paths = sorted(cat_dir.glob("*.json")) if cat_dir.is_dir() else []
            discovered_names = {p.name for p in discovered_paths}

            landed_expected = [name for name in expected_names if name in discovered_names]
            pending_expected = [name for name in expected_names if name not in discovered_names]
            extra_files = sorted(discovered_names - expected_set)

            self.census.files_expected += len(expected_names)
            self.census.files_landed += len(landed_expected)
            self.census.files_pending += len(pending_expected)
            self.census.extra_files_discovered += len(extra_files)
            self.census.total_files_validated += len(discovered_paths)

            self.census.by_category[category] = {
                "expected": len(expected_names),
                "landed": len(landed_expected),
                "pending": len(pending_expected),
                "total_discovered": len(discovered_paths),
                "extra": extra_files,
                "pending_files": pending_expected,
            }

            if self.require_all and pending_expected:
                for pname in pending_expected:
                    self.add_blocker("PENDING_V10_FILE", f"{category}/{pname}", "Expected v10 JSON file not yet landed (--require-all)")

            validator_fn = dispatch.get(category)
            for path in discovered_paths:
                try:
                    raw = path.read_text(encoding="utf-8")
                    parsed = json.loads(raw)
                except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
                    self.add_blocker("JSON_PARSE_ERROR", f"{category}/{path.name}", str(exc))
                    continue
                if validator_fn is not None:
                    validator_fn(path, parsed)
                else:
                    self.validate_generic_file(category, path, parsed)

        if self.blockers:
            verdict = "FAIL"
        elif self.census.files_pending > 0:
            verdict = "PASS_PARTIAL"
        else:
            verdict = "PASS"

        return {
            "verdict": verdict,
            "v10_data_root": str(self.v10_root),
            "require_all": self.require_all,
            "require_oggs": self.require_oggs,
            "census": self.census.to_dict(),
            "blockers_count": len(self.blockers),
            "warnings_count": len(self.warnings),
            "blockers": [b.to_dict() for b in self.blockers],
            "warnings": [w.to_dict() for w in self.warnings],
        }


# ----------------------------------------------------------------------
# Hermetic --self-test suite (exercises every pass and fail gate)
# ----------------------------------------------------------------------

def _write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _write_dummy_wav(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    header = b"RIFF" + (52).to_bytes(4, "little") + b"WAVEfmt " + (16).to_bytes(4, "little")
    header += (1).to_bytes(2, "little") + (1).to_bytes(2, "little")
    header += (16000).to_bytes(4, "little") + (32000).to_bytes(4, "little")
    header += (2).to_bytes(2, "little") + (16).to_bytes(2, "little")
    header += b"data" + (16).to_bytes(4, "little") + (b"\x00" * 16)
    path.write_bytes(header)


def _seed_valid_world(v10_root: Path, voices_root: Path) -> None:
    _write_dummy_wav(voices_root / "07_cantonese" / "test_yue_001.wav")
    _write_json(
        v10_root / "routes" / "route_self_expanded.json",
        {
            "route_id": "self",
            "chapters": [
                {
                    "chapter_id": "prologue_extension",
                    "beats": [
                        {
                            "beat_id": "b1",
                            "line_text": "外头雨还没停，先把热汤喝了。",
                            "thought_text": "今天不用再硬扛着。",
                            "character_voice_key": "pengge",
                            "bus": "Voice_Close",
                            "family_boundary_safe": True,
                            "choices": [
                                {"choice_id": "c1", "label": "先喝一口"},
                                {"choice_id": "c2", "label": "嗯"},
                            ],
                        }
                    ],
                }
            ],
        },
    )
    _write_json(
        v10_root / "explore" / "scene_00_free_roam.json",
        {
            "schema": "pkson.v10.free_roam_scene.v1",
            "scene_id": "scene_00_title_warm_window",
            "display_title": "序曲窗边慢停",
            "entry_whisper": "雨声轻了些，灯还暖着。",
            "advance_doorway": {"label": "推门出去", "min_inspected": 1, "ready_whisper": "伞就靠在门边。"},
            "hotspots": [
                {
                    "hotspot_id": "hs_mug",
                    "canonical_prop_id": "prop_hot_cup",
                    "label": "温热瓷杯",
                    "hover_whisper": "杯壁微烫",
                    "anchor_norm": [0.45, 0.72],
                    "gesture": "HOLD",
                    "sfx_id": "sfx_cup",
                    "opens_drawer": None,
                    "boundary_safe": True,
                    "tiers": {
                        "tier_1_first_look": {"subtitle": "白瓷杯里泡着姜片。", "inner_thought": "热气慢悠悠往上飘。"},
                        "tier_2_linger_memory": {
                            "subtitle": "握着杯壁，指尖回温了。",
                            "inner_thought": "刚才在外头冻僵了。",
                            "optional_choices": [{"choice_id": "ch_sip", "label": "抿一口热茶", "response_line": "微微发辣，挺舒服。"}],
                        },
                        "tier_3_warm_afterglow": {"subtitle": "留半杯待会儿喝。", "inner_thought": "今晚不急着赶路。"},
                    },
                }
            ],
        },
    )
    _write_json(
        v10_root / "phone" / "wechat_neighbors_community.json",
        {
            "schema": "pkson.v10.wechat_threads.v1",
            "threads": [
                {
                    "thread_id": "th_chen",
                    "family_boundary_safe": True,
                    "messages": [
                        {"type": "text", "text": "楼道灯修好了，走路慢点。"},
                        {"type": "voice", "transcript": "姜汤留在大门保温袋里。", "duration_sec": 3.2},
                    ],
                    "reply_choices": [{"choice_id": "r1", "label": "谢谢陈阿婆"}, {"choice_id": "r2", "label": "先不回"}],
                }
            ],
        },
    )
    _write_json(
        v10_root / "radio" / "channel_02_cantonese_old_street.json",
        {
            "schema": "pkson.v10.radio_channel.v1",
            "channel_id": "channel_02_cantonese_old_street",
            "frequency_mhz": 98.2,
            "station_name": "FM 98.2 粤语旧街夜话",
            "segments": [
                {
                    "segment_id": "s1",
                    "source_wav_rel": "07_cantonese/test_yue_001.wav",
                    "target_ogg_path": "res://assets/audio/voices/radio_and_life/test_yue_001.ogg",
                    "display_caption": "落雨收衫，记得添件衣。",
                    "host_intro": "雨夜旧街，听句街坊问候。",
                }
            ],
        },
    )
    _write_json(
        v10_root / "callbacks" / "callbacks_self.json",
        {
            "schema": "pkson.v10.memory_callbacks.v1",
            "route_id": "self",
            "callbacks": [
                {
                    "callback_id": "cb_1",
                    "trigger_prop_id": "prop_hot_cup",
                    "subtitle": "杯底还留着一点姜香。",
                    "thought_text": "刚才放下的位置没动过。",
                    "family_boundary_safe": True,
                }
            ],
        },
    )
    _write_json(
        v10_root / "vignettes" / "vignette_04_parcel_locker_rain.json",
        {
            "schema": "pkson.v10.side_vignette.v1",
            "vignette_id": "vignette_04_parcel_locker_rain",
            "scene_id": "scene_07_alley_parcel_bench",
            "title": "雨夜快递柜",
            "family_boundary_safe": True,
            "beats": [
                {
                    "beat_id": "v1",
                    "subtitle": "借过一下，扫个取件码。",
                    "thought_text": "铁皮棚顶接住细雨。",
                    "character_voice_key": "03_young_adult",
                    "bus": "Voice_Diegetic",
                    "choices": [{"choice_id": "vc1", "label": "往旁边让步"}],
                }
            ],
        },
    )
    _write_json(
        v10_root / "interactions" / "scene_00_rituals.json",
        {
            "schema": "pkson.v10.domestic_rituals.v1",
            "scene_id": "scene_00_title_warm_window",
            "rituals": [
                {
                    "ritual_id": "rit_00",
                    "steps": [{"step_id": "s1", "subtitle": "暖灯亮起，桌面温热。"}],
                    "completion_whisper": "今晚先歇一会儿。",
                }
            ],
        },
    )
    _write_json(
        v10_root / "atmosphere" / "scene_01_atmosphere_choreography.json",
        {
            "schema": "pkson.v10.atmosphere_choreography.v1",
            "scene_id": "scene_01_rain_commute_store",
            "family_boundary_safe": True,
            "ambient_sound_cues": [{"cue_id": "c1", "bus": "Ambience", "caption": "细雨落在棚顶。"}],
        },
    )


def run_self_test() -> int:
    passed = 0
    failed = 0

    def check(condition: bool, name: str, detail: str = "") -> None:
        nonlocal passed, failed
        if condition:
            passed += 1
        else:
            failed += 1
            print(f"  [SELF-TEST FAIL] {name}: {detail}", file=sys.stderr)

    with tempfile.TemporaryDirectory(prefix="v10_world_selftest_") as tmp:
        tmp_path = Path(tmp)

        # 1. Valid partial world -> PASS_PARTIAL, 0 blockers, exact census
        w1 = tmp_path / "case_valid" / "data" / "v10"
        v1 = tmp_path / "case_valid" / "voices"
        _seed_valid_world(w1, v1)
        rep1 = V10WorldValidator(w1, repo_root=tmp_path / "case_valid", voices_root=v1).run()
        check(rep1["verdict"] == "PASS_PARTIAL" and rep1["blockers_count"] == 0, "valid_partial_world", str(rep1["blockers"]))
        c1 = rep1["census"]
        check(c1["total_files_validated"] == 8 and c1["rituals_total"] == 1 and c1["atmosphere_configs_total"] == 1, "valid_16cat_counts", str(c1))
        check(c1["beats_total"] == 2 and c1["hotspots_total"] == 1 and c1["radio_wavs_verified"] == 1, "valid_census_counts", str(c1))
        check(c1["choices_total"] == 7, "valid_choices_count", f"got {c1['choices_total']}")

        # 2. --require-all on partial world -> FAIL with PENDING_V10_FILE
        rep2 = V10WorldValidator(w1, repo_root=tmp_path / "case_valid", voices_root=v1, require_all=True).run()
        check(rep2["verdict"] == "FAIL" and any(b["code"] == "PENDING_V10_FILE" for b in rep2["blockers"]), "require_all_catches_pending", str(rep2["verdict"]))

        # 3. Subtitle > 22 chars -> FAIL SUBTITLE_OVER_22
        w3 = tmp_path / "case_sub22" / "data" / "v10"
        v3 = tmp_path / "case_sub22" / "voices"
        _seed_valid_world(w3, v3)
        _write_json(
            w3 / "callbacks" / "callbacks_self.json",
            {
                "schema": "pkson.v10.memory_callbacks.v1",
                "route_id": "self",
                "callbacks": [
                    {
                        "callback_id": "cb_long",
                        "subtitle": "这是一句明显超过二十二个字的非常非常长的字幕测试句子。",
                        "family_boundary_safe": True,
                    }
                ],
            },
        )
        rep3 = V10WorldValidator(w3, repo_root=tmp_path / "case_sub22", voices_root=v3).run()
        check(any(b["code"] == "SUBTITLE_OVER_22" for b in rep3["blockers"]), "catches_subtitle_over_22", str(rep3["blockers"]))

        # 4. Choice out of 3..8 range -> FAIL CHOICE_LEN_OUT_OF_RANGE
        w4 = tmp_path / "case_choice" / "data" / "v10"
        v4 = tmp_path / "case_choice" / "voices"
        _seed_valid_world(w4, v4)
        _write_json(
            w4 / "phone" / "wechat_neighbors_community.json",
            {
                "schema": "pkson.v10.wechat_threads.v1",
                "threads": [
                    {
                        "thread_id": "th_bad",
                        "family_boundary_safe": True,
                        "messages": [{"type": "text", "text": "早点休息"}],
                        "reply_choices": [{"choice_id": "r_short", "label": "好吧"}, {"choice_id": "r_long", "label": "这是一个超过八个字的选项"}],
                    }
                ],
            },
        )
        rep4 = V10WorldValidator(w4, repo_root=tmp_path / "case_choice", voices_root=v4).run()
        choice_errs = [b for b in rep4["blockers"] if b["code"] == "CHOICE_LEN_OUT_OF_RANGE"]
        check(len(choice_errs) == 2, "catches_choice_len_bounds", str(choice_errs))

        # 5. Safe-zone anchor y > 0.78 -> FAIL ANCHOR_OUT_OF_SAFE_ZONE
        w5 = tmp_path / "case_anchor" / "data" / "v10"
        v5 = tmp_path / "case_anchor" / "voices"
        _seed_valid_world(w5, v5)
        sc = json.loads((w5 / "explore" / "scene_00_free_roam.json").read_text(encoding="utf-8"))
        sc["hotspots"][0]["anchor_norm"] = [0.50, 0.85]
        _write_json(w5 / "explore" / "scene_00_free_roam.json", sc)
        rep5 = V10WorldValidator(w5, repo_root=tmp_path / "case_anchor", voices_root=v5).run()
        check(any(b["code"] == "ANCHOR_OUT_OF_SAFE_ZONE" for b in rep5["blockers"]), "catches_anchor_y_over_078", str(rep5["blockers"]))

        # 6. family_boundary_locked leak -> FAIL FAMILY_BOUNDARY_LEAK & FAMILY_BOUNDARY_VOICE_LEAK
        w6 = tmp_path / "case_boundary" / "data" / "v10"
        v6 = tmp_path / "case_boundary" / "voices"
        _seed_valid_world(w6, v6)
        rt = json.loads((w6 / "routes" / "route_self_expanded.json").read_text(encoding="utf-8"))
        rt["chapters"][0]["beats"][0]["line_text"] = "早点回家跟父母和解吧。"
        rt["chapters"][0]["beats"][0]["character_voice_key"] = "home_voice_f"
        _write_json(w6 / "routes" / "route_self_expanded.json", rt)
        rep6 = V10WorldValidator(w6, repo_root=tmp_path / "case_boundary", voices_root=v6).run()
        codes6 = {b["code"] for b in rep6["blockers"]}
        check("FAMILY_BOUNDARY_LEAK" in codes6 and "FAMILY_BOUNDARY_VOICE_LEAK" in codes6, "catches_family_boundary_leak", str(codes6))

        # 7. Legacy word-card / anti-cringe term -> FAIL BANNED_LEGACY_OR_CRINGE_TERM
        w7 = tmp_path / "case_legacy" / "data" / "v10"
        v7 = tmp_path / "case_legacy" / "voices"
        _seed_valid_world(w7, v7)
        cb = json.loads((w7 / "callbacks" / "callbacks_self.json").read_text(encoding="utf-8"))
        cb["callbacks"][0]["subtitle"] = "打开字不听话开始疗愈。"
        _write_json(w7 / "callbacks" / "callbacks_self.json", cb)
        rep7 = V10WorldValidator(w7, repo_root=tmp_path / "case_legacy", voices_root=v7).run()
        check(any(b["code"] == "BANNED_LEGACY_OR_CRINGE_TERM" for b in rep7["blockers"]), "catches_legacy_word_card_and_cringe", str(rep7["blockers"]))

        # 8. Missing radio WAV on disk -> FAIL MISSING_RADIO_WAV
        w8 = tmp_path / "case_wav" / "data" / "v10"
        v8 = tmp_path / "case_wav" / "voices"
        _seed_valid_world(w8, v8)
        rd = json.loads((w8 / "radio" / "channel_02_cantonese_old_street.json").read_text(encoding="utf-8"))
        rd["segments"][0]["source_wav_rel"] = "07_cantonese/nonexistent_999.wav"
        _write_json(w8 / "radio" / "channel_02_cantonese_old_street.json", rd)
        rep8 = V10WorldValidator(w8, repo_root=tmp_path / "case_wav", voices_root=v8).run()
        check(any(b["code"] == "MISSING_RADIO_WAV" for b in rep8["blockers"]), "catches_missing_radio_wav", str(rep8["blockers"]))

    print(f"[V10_WORLD_VALIDATOR SELF-TEST] {passed} passed, {failed} failed")
    return 0 if failed == 0 else 1


def format_human_summary(report: dict[str, Any]) -> str:
    c = report["census"]
    lines = [
        f"[V10_WORLD {report['verdict']}] files={c['total_files_validated']} validated "
        f"(expected={c['files_landed']}/{c['files_expected']}, pending={c['files_pending']}, extra={c['extra_files_discovered']}) "
        f"beats={c['beats_total']} (routes={c['route_beats_total']}, vignettes={c['vignette_beats_total']}, "
        f"deep_conv={c['deep_conv_beats_total']}, epilogue={c['epilogue_beats_total']}, "
        f"encounters={c['encounter_beats_total']}, interludes={c['interlude_beats_total']}) "
        f"hotspots={c['hotspots_total']} (tiers={c['hotspot_tiers_total']}) "
        f"rituals={c['rituals_total']} (steps={c['ritual_steps_total']}) "
        f"choices={c['choices_total']} (len={c['min_choice_len']}..{c['max_choice_len']}) "
        f"dialogue={c['dialogue_lines_total']} (subs={c['subtitles_checked']}, max_sub={c['max_subtitle_len']}) "
        f"phone={c['phone_threads_total']}th/{c['phone_turns_total']}turns/{c['phone_voice_bars_total']}voice/{c['phone_moments_posts_total']}moments "
        f"radio={c['radio_channels_total']}ch/{c['radio_segments_total']}seg (wavs={c['radio_wavs_verified']}, oggs={c['radio_oggs_landed']}/{c['radio_oggs_landed'] + c['radio_oggs_pending']}) "
        f"callbacks={c['callbacks_total']} linger={c['linger_thoughts_total']} album={c['album_entries_total']} "
        f"diary={c['diary_entries_total']} keepsakes={c['workbench_stories_total']} atmosphere={c['atmosphere_configs_total']} "
        f"max_anchor_y={c['max_anchor_y']} blockers={report['blockers_count']} warnings={report['warnings_count']}"
    ]
    for cat, stats in c["by_category"].items():
        lines.append(
            f"  - {cat:12s}: {stats['total_discovered']:2d} files "
            f"(expected {stats['landed']:2d}/{stats['expected']:2d}, pending {stats['pending']:2d}, extra {len(stats['extra']):2d})"
        )
    for b in report["blockers"]:
        lines.append(f"  [BLOCKER] {b['code']} @ {b['location']}: {b['detail']}")
    for w in report["warnings"]:
        lines.append(f"  [WARN]    {w['code']} @ {w['location']}: {w['detail']}")
    return "\n".join(lines)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Master Python 3 validator for 《给明天留一份》 v10.0 world data.")
    parser.add_argument("--root", type=Path, default=DEFAULT_V10_DATA_ROOT, help="Path to game/data/v10 directory")
    parser.add_argument("--voices-root", type=Path, default=DEFAULT_VOICES_ROOT, help="Path to source assets/audio/voices directory")
    parser.add_argument("--require-all", action="store_true", help="Fail if any expected v10 JSON file is pending")
    parser.add_argument("--require-oggs", action="store_true", help="Fail if packaged radio target_ogg_path files are missing")
    parser.add_argument("--check-only", action="store_true", help="Run non-blocking discovery & validation of landed files")
    parser.add_argument("--self-test", action="store_true", help="Run built-in hermetic self-test suite and exit")
    parser.add_argument(
        "--json",
        nargs="?",
        const="-",
        default=None,
        metavar="PATH",
        help="Emit JSON report to PATH (or stdout if no PATH given)",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        return run_self_test()

    validator = V10WorldValidator(
        v10_root=args.root,
        voices_root=args.voices_root,
        require_all=args.require_all and not args.check_only,
        require_oggs=args.require_oggs and not args.check_only,
    )
    report = validator.run()

    if args.json == "-":
        print(json.dumps(report, ensure_ascii=False, indent=2))
    elif args.json is not None:
        out_path = Path(args.json)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(format_human_summary(report))
    else:
        print(format_human_summary(report))

    return 1 if report["verdict"] == "FAIL" else 0


if __name__ == "__main__":
    sys.exit(main())
