#!/usr/bin/env bash
# capture_v10_demo_video.sh — Deterministic RTX 3070 Vulkan Director's Cut showcase video pipeline
# for 《给明天留一份》 v10.0 (Save Some for Tomorrow — v10.0 Director's Cut).
#
# Drives REAL res://scenes/main.tscn via game/tools/record_v10_demo.gd under hardware
# NVIDIA Vulkan (RTX 3070 ICD + Xvfb 1280x720x24) with Godot 4.8 Movie Maker
# (--fixed-fps 30 --disable-vsync --write-movie), then encodes 1280x720 30fps H.264 + 48kHz AAC
# stereo into:
#   /home/dianrobot/pkson/build/save_some_for_tomorrow/SaveSomeForTomorrow_v10_Demo.mp4
#
# Usage:
#   ./tools/v10/capture_v10_demo_video.sh [OPTIONS]
#
# Options:
#   --out <path>       Output MP4 path (default: /home/dianrobot/pkson/build/save_some_for_tomorrow/SaveSomeForTomorrow_v10_Demo.mp4)
#   --work-dir <path>  Intermediate capture & log directory (default: /home/dianrobot/pkson/build/v10/showcase_capture)
#   --format <avi|png> Godot movie-writer format (default: avi)
#   --fps <int>        Fixed capture frame rate (default: 30)
#   --crf <int>        ffmpeg x264 CRF quality (default: 18)
#   --timeout <sec>    Max seconds for Godot movie capture (default: 600)
#   --skip-import      Skip pre-capture headless asset import check
#   --keep-raw         Preserve raw AVI or PNG/WAV frames after encoding
#   --skip-verify      Skip post-encode ffprobe/volumedetect sanity checks
#   -h, --help         Show this help message and exit

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
GAME_DIR="${REPO_ROOT}/game"

export PATH="${HOME}/.local/bin:${PATH:-}"

GODOT_BIN="${GODOT_BIN:-godot}"
FFMPEG_BIN="${FFMPEG_BIN:-ffmpeg}"
FFPROBE_BIN="${FFPROBE_BIN:-ffprobe}"
XVFB_RUN_BIN="${XVFB_RUN_BIN:-xvfb-run}"
VK_ICD_DEFAULT="/usr/share/vulkan/icd.d/nvidia_icd.json"

OUT_MP4="${REPO_ROOT}/build/save_some_for_tomorrow/SaveSomeForTomorrow_v10_Demo.mp4"
WORK_DIR="${REPO_ROOT}/build/v10/showcase_capture"
CAPTURE_FORMAT="avi"
FPS="30"
CRF="18"
GODOT_TIMEOUT_SEC="600"
SKIP_IMPORT=0
KEEP_RAW=0
SKIP_VERIFY=0

usage() {
	sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--out)
			OUT_MP4="$2"
			shift 2
			;;
		--work-dir)
			WORK_DIR="$2"
			shift 2
			;;
		--format)
			CAPTURE_FORMAT="$2"
			shift 2
			;;
		--fps)
			FPS="$2"
			shift 2
			;;
		--crf)
			CRF="$2"
			shift 2
			;;
		--timeout)
			GODOT_TIMEOUT_SEC="$2"
			shift 2
			;;
		--skip-import)
			SKIP_IMPORT=1
			shift
			;;
		--keep-raw)
			KEEP_RAW=1
			shift
			;;
		--skip-verify)
			SKIP_VERIFY=1
			shift
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			echo "ERROR: Unknown argument: $1" >&2
			usage >&2
			exit 2
			;;
	esac
done

if [[ "${CAPTURE_FORMAT}" != "avi" && "${CAPTURE_FORMAT}" != "png" ]]; then
	echo "ERROR: --format must be 'avi' or 'png' (got: ${CAPTURE_FORMAT})" >&2
	exit 2
fi

for required_cmd in "${GODOT_BIN}" "${FFMPEG_BIN}" "${FFPROBE_BIN}" "${XVFB_RUN_BIN}"; do
	if ! command -v "${required_cmd}" >/dev/null 2>&1; then
		echo "ERROR: Required executable not found on PATH: ${required_cmd}" >&2
		exit 1
	fi
done

VK_ICD_PATH="${VK_ICD_FILENAMES:-${VK_ICD_DEFAULT}}"
if [[ ! -f "${VK_ICD_PATH}" ]]; then
	echo "ERROR: NVIDIA Vulkan ICD manifest not found: ${VK_ICD_PATH}" >&2
	exit 1
fi

mkdir -p "$(dirname "${OUT_MP4}")" "${WORK_DIR}"

IMPORT_LOG="${WORK_DIR}/godot_import.log"
GODOT_LOG="${WORK_DIR}/godot_v10_capture.log"
MANIFEST_JSON="${WORK_DIR}/v10_showcase_manifest.json"
RAW_DIR="${WORK_DIR}/raw"
rm -rf "${RAW_DIR}"
mkdir -p "${RAW_DIR}"

if [[ "${SKIP_IMPORT}" -eq 0 ]]; then
	NEEDS_IMPORT=0
	shopt -s nullglob
	for asset_file in \
		"${GAME_DIR}"/assets/models/v10/*.glb \
		"${GAME_DIR}"/assets/scenes/scene_0[6-9]_*.png \
		"${GAME_DIR}"/assets/audio/voices/radio_and_life/*.ogg \
		"${GAME_DIR}"/assets/audio/voices/v10_lines/*.ogg; do
		if [[ ! -f "${asset_file}.import" ]]; then
			NEEDS_IMPORT=1
			break
		fi
	done
	shopt -u nullglob

	if [[ "${NEEDS_IMPORT}" -eq 1 ]]; then
		echo "[0/3] Importing new v10 GLB/PNG/OGG assets into Godot cache..."
		timeout 240 "${GODOT_BIN}" --headless --path "${GAME_DIR}" --import >"${IMPORT_LOG}" 2>&1 || true
	fi
fi

if [[ "${CAPTURE_FORMAT}" == "avi" ]]; then
	RAW_MOVIE_PATH="${RAW_DIR}/v10_showcase_raw.avi"
else
	RAW_MOVIE_PATH="${RAW_DIR}/frame.png"
fi

echo "[1/3] Capturing deterministic ${FPS}fps RTX 3070 Vulkan v10 Director's Cut via Godot Movie Maker..."
echo "      ICD:    ${VK_ICD_PATH}"
echo "      Script: res://tools/record_v10_demo.gd"
echo "      Raw:    ${RAW_MOVIE_PATH}"

set +e
VK_ICD_FILENAMES="${VK_ICD_PATH}" \
	"${XVFB_RUN_BIN}" -a -s "-screen 0 1280x720x24" \
	timeout "${GODOT_TIMEOUT_SEC}" \
	"${GODOT_BIN}" \
	--rendering-driver vulkan \
	--fixed-fps "${FPS}" \
	--disable-vsync \
	--path "${GAME_DIR}" \
	--write-movie "${RAW_MOVIE_PATH}" \
	--script res://tools/record_v10_demo.gd \
	-- --memory-only --fps "${FPS}" --manifest "${MANIFEST_JSON}" \
	>"${GODOT_LOG}" 2>&1
GODOT_RC=$?
set -e

if [[ "${GODOT_RC}" -ne 0 ]]; then
	echo "ERROR: Godot v10 showcase capture exited with code ${GODOT_RC}. Tail of ${GODOT_LOG}:" >&2
	tail -n 60 "${GODOT_LOG}" >&2
	exit "${GODOT_RC}"
fi

if grep -q "SCRIPT ERROR" "${GODOT_LOG}"; then
	echo "ERROR: SCRIPT ERROR detected during v10 showcase capture (${GODOT_LOG}):" >&2
	grep -n -C 2 "SCRIPT ERROR" "${GODOT_LOG}" >&2
	exit 1
fi

echo "[2/3] Encoding 1280x720 ${FPS}fps H.264 + 48kHz AAC stereo MP4 to ${OUT_MP4}..."
TMP_MP4="${WORK_DIR}/SaveSomeForTomorrow_v10_Demo.tmp.mp4"
rm -f "${TMP_MP4}"

if [[ "${CAPTURE_FORMAT}" == "avi" ]]; then
	if [[ ! -s "${RAW_MOVIE_PATH}" ]]; then
		echo "ERROR: Expected raw AVI not found or empty: ${RAW_MOVIE_PATH}" >&2
		exit 1
	fi
	"${FFMPEG_BIN}" -y -hide_banner -loglevel warning \
		-i "${RAW_MOVIE_PATH}" \
		-map 0:v:0 -map 0:a:0 \
		-vf "scale=1280:720:flags=lanczos" \
		-r "${FPS}" \
		-c:v libx264 -preset medium -crf "${CRF}" -pix_fmt yuv420p \
		-c:a aac -b:a 192k -ar 48000 -ac 2 \
		-movflags +faststart \
		"${TMP_MP4}"
else
	RAW_WAV_PATH="${RAW_DIR}/frame.wav"
	if ! compgen -G "${RAW_DIR}/frame*.png" >/dev/null; then
		echo "ERROR: No PNG frames produced in ${RAW_DIR}" >&2
		exit 1
	fi
	if [[ ! -s "${RAW_WAV_PATH}" ]]; then
		echo "ERROR: Expected companion movie WAV not found or empty: ${RAW_WAV_PATH}" >&2
		exit 1
	fi
	"${FFMPEG_BIN}" -y -hide_banner -loglevel warning \
		-framerate "${FPS}" -pattern_type glob -i "${RAW_DIR}/frame*.png" \
		-i "${RAW_WAV_PATH}" \
		-map 0:v:0 -map 1:a:0 \
		-vf "scale=1280:720:flags=lanczos" \
		-r "${FPS}" \
		-c:v libx264 -preset medium -crf "${CRF}" -pix_fmt yuv420p \
		-c:a aac -b:a 192k -ar 48000 -ac 2 \
		-shortest \
		-movflags +faststart \
		"${TMP_MP4}"
fi

mv -f "${TMP_MP4}" "${OUT_MP4}"

if [[ "${KEEP_RAW}" -eq 0 ]]; then
	rm -rf "${RAW_DIR}"
fi

if [[ "${SKIP_VERIFY}" -eq 0 ]]; then
	echo "[3/3] Auditing encoded v10 MP4 stream, duration [90, 140]s, audio & manifest integrity..."
	VIDEO_INFO="$("${FFPROBE_BIN}" -v error -select_streams v:0 \
		-show_entries stream=codec_name,width,height,pix_fmt,r_frame_rate \
		-of csv=p=0 "${OUT_MP4}")"
	AUDIO_INFO="$("${FFPROBE_BIN}" -v error -select_streams a:0 \
		-show_entries stream=codec_name,sample_rate,channels \
		-of csv=p=0 "${OUT_MP4}")"
	DURATION_SEC="$("${FFPROBE_BIN}" -v error \
		-show_entries format=duration \
		-of default=noprint_wrappers=1:nokey=1 "${OUT_MP4}")"
	VOL_STATS="$("${FFMPEG_BIN}" -hide_banner -i "${OUT_MP4}" -af volumedetect -f null - 2>&1 \
		| grep -E "mean_volume|max_volume" || true)"

	echo "      Video:    ${VIDEO_INFO}"
	echo "      Audio:    ${AUDIO_INFO}"
	echo "      Duration: ${DURATION_SEC}s"
	echo "      Size:     $(du -h "${OUT_MP4}" | awk '{print $1}')"
	if [[ -n "${VOL_STATS}" ]]; then
		while IFS= read -r line; do
			echo "      ${line}"
		done <<< "${VOL_STATS}"
	fi

	python3 - "${VIDEO_INFO}" "${AUDIO_INFO}" "${DURATION_SEC}" "${VOL_STATS}" "${MANIFEST_JSON}" << 'PYEOF'
import json
import os
import re
import sys

video_info, audio_info, dur_raw, vol_stats, manifest_path = sys.argv[1:6]
if not video_info or "h264" not in video_info or "1280,720" not in video_info or "yuv420p" not in video_info:
    raise SystemExit(f"FAIL: unexpected video stream: {video_info}")
if not audio_info or "aac" not in audio_info or "48000" not in audio_info or ",2" not in audio_info:
    raise SystemExit(f"FAIL: unexpected audio stream (expected 48kHz stereo AAC): {audio_info}")
dur = float(dur_raw)
if dur < 90.0 or dur > 140.0:
    raise SystemExit(f"FAIL: duration {dur:.2f}s outside expected v10 Director's Cut envelope [90, 140]")
mean_match = re.search(r"mean_volume:\s*([-\d.]+)\s*dB", vol_stats)
max_match = re.search(r"max_volume:\s*([-\d.]+)\s*dB", vol_stats)
if not mean_match or not max_match:
    raise SystemExit(f"FAIL: could not parse volumedetect output: {vol_stats}")
mean_db = float(mean_match.group(1))
max_db = float(max_match.group(1))
if mean_db < -60.0 or max_db < -35.0:
    raise SystemExit(f"FAIL: audio appears silent (mean={mean_db} dB, max={max_db} dB)")
if os.path.isfile(manifest_path):
    with open(manifest_path, "r", encoding="utf-8") as fh:
        manifest = json.load(fh)
    if manifest.get("verdict") != "PASS" or manifest.get("errors"):
        raise SystemExit(f"FAIL: showcase manifest reported errors: {manifest.get('errors')}")
print(f"PASS: v10 showcase MP4 verified ({dur:.2f}s, mean={mean_db:.1f} dB, max={max_db:.1f} dB)")
PYEOF
fi

echo "DONE: ${OUT_MP4}"
