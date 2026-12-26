#!/usr/bin/env bash
# build_release.sh — 《给明天留一份》 (SaveSomeForTomorrow) one-command QA gate & multi-platform release pipeline.
#
# Stages:
#   1. Export preset hygiene audit (G5.2: zero legacy contamination, strict excludes, INTERNET=false, arm64-v8a)
#   2. Full automated QA gates (tools/reboot_v9/qa/run_all_gates.sh)
#   3. Clean isolated headless Godot import check (G5.1)
#   4. Multi-platform release export: Linux x86-64, Windows x64, Android ARM64 (and optional Android Emulator x86-64)
#   5. Exported artifact verification (G5.4: Linux standalone headless boot, PE check, APK apksigner/aapt2/zip audit)
#   6. Compliance bundle copy (AI_DISCLOSURE.md, ASSETS_LICENSES.md, LICENSE), size budgets & SHA256SUMS.txt (G5.5)
#
# Usage:
#   ./tools/reboot_v9/build_release.sh [OPTIONS]
#
# Options:
#   --check-only             Run preset hygiene, QA gates, and clean import only (skip exports)
#   --skip-gates             Skip tools/reboot_v9/qa/run_all_gates.sh (still enforces hygiene, import & artifact gates)
#   --targets <list>         Comma-separated targets: linux,windows,android[,android_emu] or 'all'
#                            Default: linux,windows,android
#   --out-dir <path>         Release artifact directory (default: /home/dianrobot/pkson/build/save_some_for_tomorrow)
#   --strict                 Pass --strict to QA gates and fail on size budget warnings
#   --require-captures       Pass --require-captures to QA gates (block if RTX 3070 captures are absent)
#   -h, --help               Show this help message and exit

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
GAME_DIR="${REPO_ROOT}/game"
PRESETS_CFG="${GAME_DIR}/export_presets.cfg"
QA_RUNNER="${REPO_ROOT}/tools/reboot_v9/qa/run_all_gates.sh"

export PATH="${HOME}/.local/bin:${PATH:-}"
if [[ -z "${JAVA_HOME:-}" && -d "${HOME}/.local/share/jdk-17" ]]; then
	export JAVA_HOME="${HOME}/.local/share/jdk-17"
fi
if [[ -n "${JAVA_HOME:-}" && -d "${JAVA_HOME}/bin" ]]; then
	export PATH="${JAVA_HOME}/bin:${PATH}"
fi
if [[ -z "${ANDROID_HOME:-}" && -d "${HOME}/Android/Sdk" ]]; then
	export ANDROID_HOME="${HOME}/Android/Sdk"
fi
if [[ -n "${ANDROID_HOME:-}" ]]; then
	export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME}}"
	if [[ -d "${ANDROID_HOME}/platform-tools" ]]; then
		export PATH="${ANDROID_HOME}/platform-tools:${PATH}"
	fi
fi

GODOT_BIN="${GODOT_BIN:-godot}"
PYTHON_BIN="${PYTHON_BIN:-python3}"

CHECK_ONLY=0
SKIP_GATES=0
STRICT_MODE=0
REQUIRE_CAPTURES=0
TARGETS_RAW="linux,windows,android"
OUT_DIR="${REPO_ROOT}/build/save_some_for_tomorrow"

# Size budgets (MiB) aligned with docs/reboot_v9/qa/00_AUTOMATED_QA_HARNESS_SPEC.md G5.5
MAX_LINUX_MB="${SFT_MAX_LINUX_MB:-160}"
MAX_WINDOWS_MB="${SFT_MAX_WINDOWS_MB:-180}"
MAX_ANDROID_MB="${SFT_MAX_ANDROID_MB:-120}"

GODOT_ERROR_REGEX='SCRIPT ERROR:|Parse Error:|Compile Error:|ObjectDB instances were leaked at exit|ObjectDB instances leaked at exit|resources still in use at exit|RID allocations of type .* were leaked'

usage() {
	sed -n '2,23p' "$0"
}

banner() {
	printf '\n====================================================================\n'
	printf '%s\n' "$1"
	printf '====================================================================\n'
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--check-only)
			CHECK_ONLY=1
			shift
			;;
		--skip-gates)
			SKIP_GATES=1
			shift
			;;
		--strict)
			STRICT_MODE=1
			shift
			;;
		--require-captures)
			REQUIRE_CAPTURES=1
			shift
			;;
		--targets)
			if [[ $# -lt 2 || -z "${2:-}" ]]; then
				echo "[ERROR] --targets requires a comma-separated value (e.g. linux,windows,android)" >&2
				exit 2
			fi
			TARGETS_RAW="$2"
			shift 2
			;;
		--targets=*)
			TARGETS_RAW="${1#*=}"
			shift
			;;
		--out-dir)
			if [[ $# -lt 2 || -z "${2:-}" ]]; then
				echo "[ERROR] --out-dir requires a directory path" >&2
				exit 2
			fi
			OUT_DIR="$2"
			shift 2
			;;
		--out-dir=*)
			OUT_DIR="${1#*=}"
			shift
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			echo "[ERROR] Unknown argument: $1" >&2
			usage >&2
			exit 2
			;;
	esac
done

declare -a TARGETS=()
if [[ "${TARGETS_RAW,,}" == "all" ]]; then
	TARGETS=("linux" "windows" "android")
else
	IFS=',' read -r -a _raw_parts <<< "${TARGETS_RAW}"
	for _part in "${_raw_parts[@]}"; do
		_clean="${_part//[[:space:]]/}"
		_clean="${_clean,,}"
		case "${_clean}" in
			linux|windows|android|android_emu)
				TARGETS+=("${_clean}")
				;;
			"")
				;;
			*)
				echo "[ERROR] Unsupported target: '${_part}'. Allowed: linux, windows, android, android_emu, all" >&2
				exit 2
				;;
		esac
	done
fi
if [[ "${#TARGETS[@]}" -eq 0 ]]; then
	echo "[ERROR] No export targets specified." >&2
	exit 2
fi

if ! command -v "${GODOT_BIN}" >/dev/null 2>&1; then
	echo "[ERROR] Godot binary not found: ${GODOT_BIN}" >&2
	exit 1
fi
if ! command -v "${PYTHON_BIN}" >/dev/null 2>&1; then
	echo "[ERROR] Python binary not found: ${PYTHON_BIN}" >&2
	exit 1
fi
if [[ ! -f "${GAME_DIR}/project.godot" ]]; then
	echo "[ERROR] Missing Godot project at ${GAME_DIR}/project.godot" >&2
	exit 1
fi
if [[ ! -f "${PRESETS_CFG}" ]]; then
	echo "[ERROR] Missing export presets at ${PRESETS_CFG}" >&2
	exit 1
fi

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/pkson_release_build.XXXXXX")"
TMP_XDG="${TMP_ROOT}/xdg"
LOG_DIR="${TMP_ROOT}/logs"
mkdir -p "${TMP_XDG}" "${LOG_DIR}"
trap 'rm -rf "${TMP_ROOT}"' EXIT

GODOT_VERSION_RAW="$("${GODOT_BIN}" --version | head -n 1 | tr -d '\r')"
GODOT_TEMPLATE_VER="$("${PYTHON_BIN}" - "${GODOT_VERSION_RAW}" <<'PY'
import re
import sys
raw = sys.argv[1].strip()
m = re.match(r"^(\d+\.\d+(?:\.\d+)?\.[a-zA-Z0-9_]+)", raw)
print(m.group(1) if m else raw)
PY
)"

echo "===================================================================="
echo "SaveSomeForTomorrow (《给明天留一份》) Release Build Pipeline"
echo "  Repo Root    : ${REPO_ROOT}"
echo "  Game Dir     : ${GAME_DIR}"
echo "  Output Dir   : ${OUT_DIR}"
echo "  Godot        : ${GODOT_VERSION_RAW} (templates: ${GODOT_TEMPLATE_VER})"
echo "  Targets      : ${TARGETS[*]}"
echo "  Skip QA Gates: ${SKIP_GATES}"
echo "===================================================================="

# ------------------------------------------------------------------------------
# Stage 1: Export Preset Hygiene & Compliance File Gate (G5.2)
# ------------------------------------------------------------------------------
banner "[1/6] Export Preset Hygiene Audit (G5.2)"

"${PYTHON_BIN}" - "${PRESETS_CFG}" "${GAME_DIR}" <<'PY'
import re
import sys
from pathlib import Path

cfg_path = Path(sys.argv[1])
game_dir = Path(sys.argv[2])
text = cfg_path.read_text(encoding="utf-8")

errors: list[str] = []

forbidden_tokens = [
    "unruly_words",
    "unrulywords",
    "wordshop",
    "字不听话",
    "运行字不听话",
    "HANDOFF_FOR_CODEX",
]
lower_text = text.lower()
for token in forbidden_tokens:
    if token.lower() in lower_text:
        errors.append(f"Legacy contamination token found in export_presets.cfg: '{token}'")

sections: dict[str, dict[str, str]] = {}
current: str | None = None
for raw_line in text.splitlines():
    line = raw_line.strip()
    if not line or line.startswith(";"):
        continue
    sec_match = re.match(r"^\[(.+)\]$", line)
    if sec_match:
        current = sec_match.group(1)
        sections.setdefault(current, {})
        continue
    if current is not None and "=" in line:
        key, val = line.split("=", 1)
        sections[current][key.strip()] = val.strip()

presets_by_name: dict[str, tuple[str, dict[str, str], dict[str, str]]] = {}
for sec_name, kv in sections.items():
    if re.match(r"^preset\.\d+$", sec_name):
        pname = kv.get("name", "").strip('"')
        opts = sections.get(f"{sec_name}.options", {})
        presets_by_name[pname] = (sec_name, kv, opts)

required_presets = ["Linux", "Windows Desktop", "Android"]
for req in required_presets:
    if req not in presets_by_name:
        errors.append(f"Missing required preset: '{req}'")

required_excludes = ["tests/*", "tools/*", "docs/*", "*.blend", ".skills_ref/*"]
required_includes = ["AI_DISCLOSURE.md", "ASSETS_LICENSES.md"]

for pname, (sec_name, kv, opts) in presets_by_name.items():
    excludes = {item.strip() for item in kv.get("exclude_filter", "").strip('"').split(",") if item.strip()}
    includes = {item.strip() for item in kv.get("include_filter", "").strip('"').split(",") if item.strip()}
    exp_path = kv.get("export_path", "").strip('"')

    for pat in required_excludes:
        if pat not in excludes:
            errors.append(f"[{pname}] exclude_filter missing required pattern '{pat}'")
    for pat in required_includes:
        if pat not in includes:
            errors.append(f"[{pname}] include_filter missing required disclosure '{pat}'")
    if not exp_path.startswith("../build/save_some_for_tomorrow/SaveSomeForTomorrow"):
        errors.append(f"[{pname}] export_path must target ../build/save_some_for_tomorrow/SaveSomeForTomorrow*, got '{exp_path}'")

    platform = kv.get("platform", "").strip('"')
    if platform in ("Linux", "Windows Desktop"):
        if opts.get("binary_format/embed_pck") != "true":
            errors.append(f"[{pname}] binary_format/embed_pck must be true")
        if opts.get("binary_format/architecture") != '"x86_64"':
            errors.append(f"[{pname}] binary_format/architecture must be \"x86_64\"")
    elif platform == "Android":
        if opts.get("package/unique_name") != '"com.pkson.savesomefortomorrow"':
            errors.append(f"[{pname}] package/unique_name must be \"com.pkson.savesomefortomorrow\"")
        if opts.get("package/name") != '"给明天留一份"':
            errors.append(f"[{pname}] package/name must be \"给明天留一份\"")
        if opts.get("permissions/internet") != "false":
            errors.append(f"[{pname}] permissions/internet must be false")
        for net_perm in (
            "permissions/access_network_state",
            "permissions/access_wifi_state",
            "permissions/change_network_state",
            "permissions/change_wifi_multicast_state",
            "permissions/change_wifi_state",
        ):
            if opts.get(net_perm) != "false":
                errors.append(f"[{pname}] {net_perm} must be false")
        if opts.get("permissions/record_audio") != "true":
            errors.append(f"[{pname}] permissions/record_audio must be true (opt-in whisper mic)")
        if pname == "Android":
            if opts.get("architectures/arm64-v8a") != "true":
                errors.append(f"[{pname}] architectures/arm64-v8a must be true")
            for other_abi in ("architectures/armeabi-v7a", "architectures/x86", "architectures/x86_64"):
                if opts.get(other_abi) != "false":
                    errors.append(f"[{pname}] {other_abi} must be false for arm64-only release APK")

for required_doc in ("AI_DISCLOSURE.md", "ASSETS_LICENSES.md", "LICENSE", "assets/fonts/OFL.txt"):
    doc_path = game_dir / required_doc
    if not doc_path.is_file():
        errors.append(f"Missing required compliance file: {doc_path}")
    elif required_doc in ("AI_DISCLOSURE.md", "ASSETS_LICENSES.md", "LICENSE"):
        doc_text = doc_path.read_text(encoding="utf-8").lower()
        for token in (*forbidden_tokens, "unruly words"):
            if token.lower() in doc_text:
                errors.append(f"Legacy contamination token '{token}' found in {doc_path}")

if errors:
    for err in errors:
        print(f"[FAIL] {err}", file=sys.stderr)
    sys.exit(1)

print(f"[PASS] export_presets.cfg hygiene verified ({len(presets_by_name)} presets: {', '.join(presets_by_name.keys())}; zero legacy tokens; INTERNET=false; arm64-v8a=true)")
PY

# ------------------------------------------------------------------------------
# Stage 2: Full Automated QA Gates
# ------------------------------------------------------------------------------
if [[ "${SKIP_GATES}" -eq 0 ]]; then
	banner "[2/6] Full Automated QA Gates (run_all_gates.sh)"
	if [[ ! -f "${QA_RUNNER}" ]]; then
		echo "[ERROR] Missing QA runner: ${QA_RUNNER}" >&2
		exit 1
	fi
	QA_ARGS=(--game-dir "${GAME_DIR}")
	if [[ "${STRICT_MODE}" -eq 1 ]]; then
		QA_ARGS+=(--strict)
	fi
	if [[ "${REQUIRE_CAPTURES}" -eq 1 ]]; then
		QA_ARGS+=(--require-captures)
	fi
	bash "${QA_RUNNER}" "${QA_ARGS[@]}"
else
	banner "[2/6] Full Automated QA Gates (SKIPPED via --skip-gates)"
fi

# ------------------------------------------------------------------------------
# Stage 3: Clean Isolated Headless Godot Import (G5.1)
# ------------------------------------------------------------------------------
banner "[3/6] Clean Headless Godot Import (G5.1)"

IMPORT_LOG="${LOG_DIR}/godot_import.log"
set +e
XDG_DATA_HOME="${TMP_XDG}" timeout 120s "${GODOT_BIN}" --headless --path "${GAME_DIR}" --import >"${IMPORT_LOG}" 2>&1
IMPORT_RC=$?
set -e
if [[ "${IMPORT_RC}" -ne 0 ]] || grep -E -q "${GODOT_ERROR_REGEX}" "${IMPORT_LOG}"; then
	echo "[FAIL] Clean Godot headless import failed (rc=${IMPORT_RC}). Log tail:" >&2
	tail -n 40 "${IMPORT_LOG}" >&2 || true
	exit 1
fi
echo "[PASS] Clean headless import succeeded with 0 script/parse/leak errors."

if [[ "${CHECK_ONLY}" -eq 1 ]]; then
	banner "[DONE] --check-only completed (hygiene + QA gates + clean import passed)"
	exit 0
fi

# ------------------------------------------------------------------------------
# Stage 4: Multi-Platform Release Export (--export-release)
# ------------------------------------------------------------------------------
banner "[4/6] Multi-Platform Release Export (--export-release)"

mkdir -p "${OUT_DIR}"
OUT_DIR="$(cd "${OUT_DIR}" && pwd)"

resolve_templates_dir() {
	local xdg_base="${XDG_DATA_HOME:-${HOME}/.local/share}"
	local linux_dir="${xdg_base}/godot/export_templates/${GODOT_TEMPLATE_VER}"
	local mac_dir="${HOME}/Library/Application Support/Godot/export_templates/${GODOT_TEMPLATE_VER}"
	if [[ -d "${linux_dir}" ]]; then
		printf '%s' "${linux_dir}"
	elif [[ -d "${mac_dir}" ]]; then
		printf '%s' "${mac_dir}"
	else
		printf '%s' "${linux_dir}"
	fi
}

TEMPLATES_DIR="$(resolve_templates_dir)"

has_configured_android_release_keystore() {
	if [[ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]]; then
		return 0
	fi
	local cred_file="${GAME_DIR}/.godot/export_credentials.cfg"
	for f in "${cred_file}" "${PRESETS_CFG}"; do
		if [[ -f "${f}" ]] && grep -E -q '^keystore/release="[^"]+"' "${f}"; then
			return 0
		fi
	done
	return 1
}

declare -A TARGET_PRESET=(
	["linux"]="Linux"
	["windows"]="Windows Desktop"
	["android"]="Android"
	["android_emu"]="Android Emulator"
)
declare -A TARGET_FILENAME=(
	["linux"]="SaveSomeForTomorrow.x86_64"
	["windows"]="SaveSomeForTomorrow.exe"
	["android"]="SaveSomeForTomorrow.apk"
	["android_emu"]="SaveSomeForTomorrow-emu.apk"
)
declare -A TARGET_TEMPLATE_FILE=(
	["linux"]="linux_release.x86_64"
	["windows"]="windows_release_x86_64.exe"
	["android"]="android_release.apk"
	["android_emu"]="android_release.apk"
)
declare -A TARGET_MAX_MB=(
	["linux"]="${MAX_LINUX_MB}"
	["windows"]="${MAX_WINDOWS_MB}"
	["android"]="${MAX_ANDROID_MB}"
	["android_emu"]="${MAX_ANDROID_MB}"
)

declare -a EXPORTED_TARGETS=()
declare -a EXPORTED_FILES=()

for target in "${TARGETS[@]}"; do
	preset="${TARGET_PRESET[${target}]}"
	filename="${TARGET_FILENAME[${target}]}"
	tpl_file="${TARGET_TEMPLATE_FILE[${target}]}"
	out_path="${OUT_DIR}/${filename}"
	export_log="${LOG_DIR}/export_${target}.log"
	expected_tpl="${TEMPLATES_DIR}/${tpl_file}"

	printf '\n--- Exporting target=%s | preset="%s" -> %s ---\n' "${target}" "${preset}" "${out_path}"

	if [[ ! -f "${expected_tpl}" ]]; then
		echo "[FAIL] [${target}] Missing Godot export template: ${expected_tpl}" >&2
		exit 1
	fi

	declare -a EXTRA_ENV=()
	if [[ "${target}" == "android" || "${target}" == "android_emu" ]]; then
		if ! has_configured_android_release_keystore; then
			if [[ -f "${HOME}/.android/debug.keystore" ]]; then
				printf '[INFO] [%s] No release keystore configured; signing local build with %s/.android/debug.keystore\n' "${target}" "${HOME}"
				EXTRA_ENV+=(
					"GODOT_ANDROID_KEYSTORE_RELEASE_PATH=${HOME}/.android/debug.keystore"
					"GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey"
					"GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android"
				)
			else
				echo "[FAIL] [${target}] No Android keystore found (set GODOT_ANDROID_KEYSTORE_RELEASE_PATH or create ~/.android/debug.keystore)" >&2
				exit 1
			fi
		fi
	fi

	rm -f "${out_path}"
	set +e
	env ${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"} \
		"${GODOT_BIN}" --headless --path "${GAME_DIR}" --export-release "${preset}" "${out_path}" \
		>"${export_log}" 2>&1
	exp_rc=$?
	set -e

	if [[ "${exp_rc}" -ne 0 || ! -s "${out_path}" ]]; then
		echo "[FAIL] [${target}] Export failed (exit=${exp_rc}). Last 40 lines of log:" >&2
		tail -n 40 "${export_log}" >&2 || true
		exit 1
	fi

	if [[ "${target}" == "linux" ]]; then
		chmod +x "${out_path}"
	fi

	size_bytes="$(stat -c%s "${out_path}")"
	size_mib="$("${PYTHON_BIN}" -c "print(f'{int(${size_bytes}) / (1024*1024):.2f}')")"
	printf '[PASS] [%s] Exported %s (%s MiB)\n' "${target}" "${filename}" "${size_mib}"

	EXPORTED_TARGETS+=("${target}")
	EXPORTED_FILES+=("${filename}")
done

# ------------------------------------------------------------------------------
# Stage 5: Exported Artifact Live & Static Verification (G5.4)
# ------------------------------------------------------------------------------
banner "[5/6] Exported Artifact Verification (G5.4)"

resolve_android_build_tool() {
	local tool_name="$1"
	if [[ -n "${ANDROID_HOME:-}" && -d "${ANDROID_HOME}/build-tools" ]]; then
		local latest_ver
		latest_ver="$(ls -1 "${ANDROID_HOME}/build-tools" | sort -V | tail -n 1)"
		if [[ -n "${latest_ver}" && -x "${ANDROID_HOME}/build-tools/${latest_ver}/${tool_name}" ]]; then
			printf '%s' "${ANDROID_HOME}/build-tools/${latest_ver}/${tool_name}"
			return 0
		fi
	fi
	if command -v "${tool_name}" >/dev/null 2>&1; then
		command -v "${tool_name}"
		return 0
	fi
	return 1
}

for target in "${EXPORTED_TARGETS[@]}"; do
	filename="${TARGET_FILENAME[${target}]}"
	out_path="${OUT_DIR}/${filename}"

	if [[ "${target}" == "linux" ]]; then
		"${PYTHON_BIN}" - "${out_path}" <<'PY'
import sys
from pathlib import Path
header = Path(sys.argv[1]).read_bytes()[:4]
if header != b"\x7fELF":
    print(f"[FAIL] Linux artifact is not a valid ELF binary (magic={header!r})", file=sys.stderr)
    sys.exit(1)
PY
		LINUX_BOOT_LOG="${LOG_DIR}/linux_standalone_boot.log"
		set +e
		XDG_DATA_HOME="${TMP_XDG}" timeout 45s "${out_path}" --headless --audio-driver Dummy --quit-after 30 >"${LINUX_BOOT_LOG}" 2>&1
		BOOT_RC=$?
		set -e
		if [[ "${BOOT_RC}" -ne 0 ]] || grep -E -q "${GODOT_ERROR_REGEX}" "${LINUX_BOOT_LOG}"; then
			echo "[FAIL] [linux] Standalone binary headless boot failed (rc=${BOOT_RC}). Log:" >&2
			cat "${LINUX_BOOT_LOG}" >&2 || true
			exit 1
		fi
		echo "[PASS] [linux] ELF header & standalone headless boot verified (0 script/leak errors)"

	elif [[ "${target}" == "windows" ]]; then
		"${PYTHON_BIN}" - "${out_path}" <<'PY'
import sys
from pathlib import Path
header = Path(sys.argv[1]).read_bytes()[:2]
if header != b"MZ":
    print(f"[FAIL] Windows artifact is not a valid PE executable (magic={header!r})", file=sys.stderr)
    sys.exit(1)
PY
		echo "[PASS] [windows] PE header (MZ) verified"

	elif [[ "${target}" == "android" || "${target}" == "android_emu" ]]; then
		APKSIGNER_BIN="$(resolve_android_build_tool apksigner || true)"
		AAPT2_BIN="$(resolve_android_build_tool aapt2 || true)"
		if [[ -z "${APKSIGNER_BIN}" || -z "${AAPT2_BIN}" ]]; then
			echo "[FAIL] [${target}] Missing Android build-tools (apksigner/aapt2) under ANDROID_HOME=${ANDROID_HOME:-unset}" >&2
			exit 1
		fi

		SIGN_LOG="${LOG_DIR}/apksigner_${target}.log"
		if ! "${APKSIGNER_BIN}" verify --verbose "${out_path}" >"${SIGN_LOG}" 2>&1; then
			echo "[FAIL] [${target}] apksigner verify failed:" >&2
			cat "${SIGN_LOG}" >&2 || true
			exit 1
		fi

		BADGING_LOG="${LOG_DIR}/aapt2_${target}.log"
		"${AAPT2_BIN}" dump badging "${out_path}" >"${BADGING_LOG}" 2>&1

		if grep -F -q "uses-permission: name='android.permission.INTERNET'" "${BADGING_LOG}"; then
			echo "[FAIL] [${target}] Forbidden android.permission.INTERNET detected in APK manifest!" >&2
			exit 1
		fi
		if ! grep -F -q "package: name='com.pkson.savesomefortomorrow'" "${BADGING_LOG}"; then
			echo "[FAIL] [${target}] Expected package com.pkson.savesomefortomorrow missing in aapt2 badging!" >&2
			exit 1
		fi
		if ! grep -F -q "application-label:'给明天留一份'" "${BADGING_LOG}"; then
			echo "[FAIL] [${target}] Expected application-label '给明天留一份' missing in aapt2 badging!" >&2
			exit 1
		fi

		REC_STATUS="absent"
		if grep -F -q "uses-permission: name='android.permission.RECORD_AUDIO'" "${BADGING_LOG}"; then
			REC_STATUS="declared (opt-in runtime only)"
		fi

		EXPECTED_ABI="arm64-v8a"
		if [[ "${target}" == "android_emu" ]]; then
			EXPECTED_ABI="x86_64"
		fi

		"${PYTHON_BIN}" - "${out_path}" "${EXPECTED_ABI}" <<'PY'
import sys
import zipfile

apk_path = sys.argv[1]
expected_abi = sys.argv[2]

with zipfile.ZipFile(apk_path, "r") as zf:
    names = set(zf.namelist())

errors: list[str] = []

expected_so = f"lib/{expected_abi}/libgodot_android.so"
if expected_so not in names:
    errors.append(f"Missing native library: {expected_so}")

required_assets = [
    "assets/AI_DISCLOSURE.md",
    "assets/ASSETS_LICENSES.md",
    "assets/assets/fonts/OFL.txt",
    "assets/assets/fonts/lxgw_wenkai.ttf.import",
    "assets/data/audio/voice_manifest.json",
]
for req in required_assets:
    if req not in names:
        errors.append(f"Missing required packaged asset in APK: {req}")

has_fontdata = any(
    entry.startswith("assets/.godot/imported/lxgw_wenkai.ttf-") and entry.endswith(".fontdata")
    for entry in names
) or ("assets/assets/fonts/lxgw_wenkai.ttf" in names)
if not has_fontdata:
    errors.append("Missing imported LXGW WenKai fontdata payload in APK")

has_voices = any(entry.startswith("assets/assets/audio/voices/") for entry in names)
if not has_voices:
    errors.append("Missing packaged voice assets under assets/assets/audio/voices/ in APK")

forbidden_prefixes = ("assets/tests/", "assets/tools/", "assets/docs/", "assets/.skills_ref/")
forbidden_suffixes = (".blend", ".bak", ".tmp")
for entry in sorted(names):
    lower_entry = entry.lower()
    if any(entry.startswith(pref) for pref in forbidden_prefixes):
        errors.append(f"Forbidden dev/test entry leaked into APK: {entry}")
    if any(lower_entry.endswith(suf) for suf in forbidden_suffixes):
        errors.append(f"Forbidden temp/source file leaked into APK: {entry}")
    if "unruly_words" in lower_entry or "wordshop" in lower_entry:
        errors.append(f"Legacy contamination leaked into APK: {entry}")

if errors:
    for err in errors:
        print(f"[FAIL] {err}", file=sys.stderr)
    sys.exit(1)

print(f"[PASS] APK zip audit OK (abi={expected_abi}, {len(names)} entries, 0 leaks, disclosures+font+voice_manifest packed)")
PY
		echo "[PASS] [${target}] apksigner OK | INTERNET=absent | RECORD_AUDIO=${REC_STATUS} | package=com.pkson.savesomefortomorrow"
	fi
done

# ------------------------------------------------------------------------------
# Stage 6: Compliance Bundle, Size Budgets & SHA256SUMS.txt (G5.5)
# ------------------------------------------------------------------------------
banner "[6/6] Compliance Docs, Size Budgets & SHA256SUMS.txt (G5.5)"

declare -a HASH_FILES=("${EXPORTED_FILES[@]}")

for _exp_file in "${EXPORTED_FILES[@]}"; do
	if [[ -f "${OUT_DIR}/${_exp_file}.idsig" ]]; then
		HASH_FILES+=("${_exp_file}.idsig")
	fi
done

cp -f "${GAME_DIR}/AI_DISCLOSURE.md" "${OUT_DIR}/AI_DISCLOSURE.md"
HASH_FILES+=("AI_DISCLOSURE.md")
cp -f "${GAME_DIR}/ASSETS_LICENSES.md" "${OUT_DIR}/ASSETS_LICENSES.md"
HASH_FILES+=("ASSETS_LICENSES.md")
if [[ ! -f "${GAME_DIR}/LICENSE" ]]; then
	echo "[FAIL] Missing clean project license: ${GAME_DIR}/LICENSE" >&2
	exit 1
fi
cp -f "${GAME_DIR}/LICENSE" "${OUT_DIR}/LICENSE"
HASH_FILES+=("LICENSE")

SIZE_WARNINGS=0
for target in "${EXPORTED_TARGETS[@]}"; do
	filename="${TARGET_FILENAME[${target}]}"
	max_mb="${TARGET_MAX_MB[${target}]}"
	out_path="${OUT_DIR}/${filename}"
	size_bytes="$(stat -c%s "${out_path}")"
	over_budget="$("${PYTHON_BIN}" - "${size_bytes}" "${max_mb}" <<'PY'
import sys
size_mb = int(sys.argv[1]) / (1024 * 1024)
max_mb = float(sys.argv[2])
print(f"{size_mb:.2f} {'1' if size_mb > max_mb else '0'}")
PY
)"
	size_mib="${over_budget% *}"
	is_over="${over_budget#* }"
	if [[ "${is_over}" == "1" ]]; then
		printf '[WARN] [%s] %s = %s MiB exceeds budget <= %s MiB\n' "${target}" "${filename}" "${size_mib}" "${max_mb}"
		SIZE_WARNINGS=$((SIZE_WARNINGS + 1))
	else
		printf '[PASS] [%s] %s = %s MiB (budget <= %s MiB)\n' "${target}" "${filename}" "${size_mib}" "${max_mb}"
	fi
done

if [[ "${STRICT_MODE}" -eq 1 && "${SIZE_WARNINGS}" -gt 0 ]]; then
	echo "[FAIL] Size budget warnings treated as errors under --strict (${SIZE_WARNINGS} exceeded)." >&2
	exit 1
fi

mapfile -t SORTED_HASH_FILES < <(printf '%s\n' "${HASH_FILES[@]}" | LC_ALL=C sort -u)
(
	cd "${OUT_DIR}"
	sha256sum "${SORTED_HASH_FILES[@]}" > SHA256SUMS.txt
	sha256sum -c SHA256SUMS.txt
)

banner "[DONE] SaveSomeForTomorrow Release Pipeline Succeeded"
printf 'Artifacts directory : %s\n' "${OUT_DIR}"
printf 'Checksums file      : %s/SHA256SUMS.txt\n' "${OUT_DIR}"
