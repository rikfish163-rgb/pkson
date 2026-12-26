#!/usr/bin/env bash
# build_all_v8.sh - Unruly Words (《字不听话》) v8.0 one-click validation & multi-platform release export pipeline.
#
# Usage:
#   ./tools/build_all_v8.sh [--check-only] [--targets linux,windows,android] [--out-dir <path>]
#
# Stages:
#   1. L1 static data & schema gate (tools/validate_v8_data.py)
#   2. Font zero-missing-glyph & budget gate (tools/subset_wordshop_font.py --check)
#   3. L2 headless GDScript unit/integration/e2e/compat suites + --smoke-test
#   4. Multi-platform release export (Linux / Windows Desktop / Android)
#   5. Artifact size statistics, budget threshold checks, and SHA256SUMS.txt generation

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${PROJECT_DIR}/.." && pwd)"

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
TARGETS_RAW="linux,windows,android"
OUT_DIR="${REPO_ROOT}/build/wordshop_v8"

# Size warning thresholds (MiB) aligned with M22 v8.0 distribution budgets
MAX_LINUX_MB="${WORDSHOP_MAX_LINUX_MB:-95}"
MAX_WINDOWS_MB="${WORDSHOP_MAX_WINDOWS_MB:-120}"
MAX_ANDROID_MB="${WORDSHOP_MAX_ANDROID_MB:-65}"
MAX_FONT_BYTES="${WORDSHOP_MAX_FONT_BYTES:-3145728}" # 3 MiB
STRICT_SIZE="${WORDSHOP_STRICT_SIZE:-0}"

usage() {
	cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --check-only                 Run L1 data, font coverage, and L2 headless tests only (skip export)
  --targets <list>             Comma-separated export targets: linux,windows,android (or 'all')
                               Default: ${TARGETS_RAW}
  --out-dir <path>             Output directory for exported artifacts and SHA256SUMS.txt
                               Default: ${OUT_DIR}
  -h, --help                   Show this help message and exit
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--check-only)
			CHECK_ONLY=1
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

# Normalize and validate targets list
declare -a TARGETS=()
if [[ "${TARGETS_RAW,,}" == "all" ]]; then
	TARGETS=("linux" "windows" "android")
else
	IFS=',' read -r -a _raw_parts <<< "${TARGETS_RAW}"
	for _part in ${_raw_parts[@]+"${_raw_parts[@]}"}; do
		_t="$(printf '%s' "${_part}" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
		[[ -z "${_t}" ]] && continue
		case "${_t}" in
			linux)
				_norm="linux"
				;;
			windows|win|win64)
				_norm="windows"
				;;
			android|apk)
				_norm="android"
				;;
			*)
				echo "[ERROR] Unsupported target '${_part}'. Valid targets: linux, windows, android" >&2
				exit 2
				;;
		esac
		_seen=0
		for _existing in ${TARGETS[@]+"${TARGETS[@]}"}; do
			if [[ "${_existing}" == "${_norm}" ]]; then
				_seen=1
				break
			fi
		done
		if [[ "${_seen}" -eq 0 ]]; then
			TARGETS+=("${_norm}")
		fi
	done
fi

if [[ "${CHECK_ONLY}" -eq 0 && "${#TARGETS[@]}" -eq 0 ]]; then
	echo "[ERROR] No export targets specified." >&2
	exit 2
fi

if ! command -v "${PYTHON_BIN}" >/dev/null 2>&1; then
	echo "[ERROR] Python 3 executable not found: ${PYTHON_BIN}" >&2
	exit 127
fi
if ! command -v "${GODOT_BIN}" >/dev/null 2>&1; then
	echo "[ERROR] Godot executable not found: ${GODOT_BIN} (set GODOT_BIN or add to PATH)" >&2
	exit 127
fi

GODOT_VERSION_FULL="$("${GODOT_BIN}" --version 2>/dev/null | head -n 1 | tr -d '\r')"
GODOT_TEMPLATE_VER="$(printf '%s' "${GODOT_VERSION_FULL}" | sed -E 's/\.(official|custom_build)(\..*)?$//')"

# Isolated temporary XDG_DATA_HOME for headless tests so user save files remain untouched
TMP_WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/wordshop_v8_build.XXXXXX")"
TEST_XDG_DATA_HOME="${TMP_WORK_DIR}/xdg_data"
LOG_DIR="${TMP_WORK_DIR}/logs"
mkdir -p "${TEST_XDG_DATA_HOME}" "${LOG_DIR}"

cleanup() {
	rm -rf "${TMP_WORK_DIR}"
}
trap cleanup EXIT

banner() {
	printf '\n====================================================================\n'
	printf '%s\n' "$1"
	printf '====================================================================\n'
}

file_size_bytes() {
	local path="$1"
	if stat --version >/dev/null 2>&1; then
		stat -c '%s' "${path}"
	else
		stat -f '%z' "${path}"
	fi
}

format_mib() {
	local bytes="$1"
	"${PYTHON_BIN}" -c "import sys; print(f'{int(sys.argv[1]) / (1024 * 1024):.2f} MiB')" "${bytes}"
}

printf 'Unruly Words v8.0 Build Pipeline\n'
printf '  Project Dir : %s\n' "${PROJECT_DIR}"
printf '  Godot       : %s (%s)\n' "$(command -v "${GODOT_BIN}")" "${GODOT_VERSION_FULL}"
printf '  Mode        : %s\n' "$([[ "${CHECK_ONLY}" -eq 1 ]] && echo "check-only (L1 + Font + L2)" || echo "full (check + export: ${TARGETS[*]})")"
if [[ "${CHECK_ONLY}" -eq 0 ]]; then
	printf '  Output Dir  : %s\n' "${OUT_DIR}"
fi

# ------------------------------------------------------------------------------
# Stage 1: L1 Static Data & Contract Validation
# ------------------------------------------------------------------------------
banner "[1/5] L1 Static Data Validation (tools/validate_v8_data.py)"
(
	cd "${PROJECT_DIR}"
	"${PYTHON_BIN}" tools/validate_v8_data.py
)

# ------------------------------------------------------------------------------
# Stage 2: Font Zero-Missing-Glyph & Size Check
# ------------------------------------------------------------------------------
banner "[2/5] Font Zero-Missing-Glyph Check (tools/subset_wordshop_font.py --check)"
FONT_PATH="${WORDSHOP_FONT_PATH:-${PROJECT_DIR}/assets/fonts/PaperDesk.ttf}"
set +e
(
	cd "${PROJECT_DIR}"
	if [[ -n "${WORDSHOP_FONT_PATH:-}" ]]; then
		"${PYTHON_BIN}" tools/subset_wordshop_font.py --font "${WORDSHOP_FONT_PATH}" --check
	else
		"${PYTHON_BIN}" tools/subset_wordshop_font.py --check
	fi
)
FONT_CHECK_RC=$?
set -e
if [[ "${FONT_CHECK_RC}" -ne 0 ]]; then
	printf '[FAIL] Font coverage gate failed (exit=%d). Re-subset PaperDesk.ttf with:\n' "${FONT_CHECK_RC}" >&2
	printf '       python3 tools/subset_wordshop_font.py --font <LXGWWenKai-Regular.ttf> --subset assets/fonts/PaperDesk.ttf --in-place\n' >&2
	exit "${FONT_CHECK_RC}"
fi

if [[ -f "${FONT_PATH}" ]]; then
	FONT_BYTES="$(file_size_bytes "${FONT_PATH}")"
	FONT_MIB="$(format_mib "${FONT_BYTES}")"
	if [[ "${FONT_BYTES}" -gt "${MAX_FONT_BYTES}" ]]; then
		printf '[WARN] PaperDesk.ttf size %s (%s bytes) exceeds 3.00 MiB threshold (%s bytes)\n' \
			"${FONT_MIB}" "${FONT_BYTES}" "${MAX_FONT_BYTES}"
		if [[ "${STRICT_SIZE}" -eq 1 ]]; then
			exit 1
		fi
	else
		printf '[OK] PaperDesk.ttf size: %s (%s bytes <= %s bytes)\n' \
			"${FONT_MIB}" "${FONT_BYTES}" "${MAX_FONT_BYTES}"
	fi
fi

# ------------------------------------------------------------------------------
# Stage 3: L2 Headless Test Suites & Smoke Test
# ------------------------------------------------------------------------------
banner "[3/5] L2 Headless Tests & Smoke Gate"

run_headless_check_output() {
	local label="$1"
	local log_file="$2"
	local rc="$3"

	if [[ "${rc}" -ne 0 ]]; then
		printf '[FAIL] %s exited with non-zero code %d\n' "${label}" "${rc}" >&2
		exit 1
	fi
	if grep -E -q 'SCRIPT ERROR:|Parse Error:|Compile Error:|ObjectDB instances leaked at exit|resources still in use at exit|RID allocations of type .* were leaked' "${log_file}"; then
		printf '[FAIL] %s reported Godot script error or ObjectDB/Resource/RID leak\n' "${label}" >&2
		exit 1
	fi
}

run_gd_test_script() {
	local rel_script="$1"
	local safe_name="${rel_script//\//_}"
	local log_file="${LOG_DIR}/${safe_name}.log"

	printf -- '--> Running %s ...\n' "${rel_script}"
	set +e
	if command -v timeout >/dev/null 2>&1; then
		XDG_DATA_HOME="${TEST_XDG_DATA_HOME}" timeout 120s \
			"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --script "res://${rel_script}" \
			>"${log_file}" 2>&1
	else
		XDG_DATA_HOME="${TEST_XDG_DATA_HOME}" \
			"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --script "res://${rel_script}" \
			>"${log_file}" 2>&1
	fi
	local rc=$?
	set -e

	cat "${log_file}"
	run_headless_check_output "${rel_script}" "${log_file}" "${rc}"
	printf '[PASS] %s\n' "${rel_script}"
}

REQUIRED_L2_TESTS=(
	"tests/test_state_ledger_domain.gd"
	"tests/test_meta_settings_domain.gd"
	"tests/test_soul_ledger.gd"
	"tests/test_lifecycle_core.gd"
)

OPTIONAL_L2_TESTS=(
	"tests/test_v8_e2e_suite.gd"
	"tests/test_rehearse_compat.gd"
)

L2_EXECUTED=0
for test_rel in "${REQUIRED_L2_TESTS[@]}"; do
	if [[ ! -f "${PROJECT_DIR}/${test_rel}" ]]; then
		printf '[ERROR] Required L2 test missing: %s/%s\n' "${PROJECT_DIR}" "${test_rel}" >&2
		exit 1
	fi
	run_gd_test_script "${test_rel}"
	L2_EXECUTED=$((L2_EXECUTED + 1))
done

for test_rel in "${OPTIONAL_L2_TESTS[@]}"; do
	if [[ -f "${PROJECT_DIR}/${test_rel}" ]]; then
		run_gd_test_script "${test_rel}"
		L2_EXECUTED=$((L2_EXECUTED + 1))
	else
		printf '[SKIP] Optional L2 suite not yet present: %s\n' "${test_rel}"
	fi
done

SMOKE_LOG="${LOG_DIR}/smoke_test.log"
printf -- '--> Running headless --smoke-test ...\n'
set +e
if command -v timeout >/dev/null 2>&1; then
	XDG_DATA_HOME="${TEST_XDG_DATA_HOME}" timeout 60s \
		"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --quit-after 20 -- --smoke-test \
		>"${SMOKE_LOG}" 2>&1
else
	XDG_DATA_HOME="${TEST_XDG_DATA_HOME}" \
		"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --quit-after 20 -- --smoke-test \
		>"${SMOKE_LOG}" 2>&1
fi
SMOKE_RC=$?
set -e

cat "${SMOKE_LOG}"
run_headless_check_output "--smoke-test" "${SMOKE_LOG}" "${SMOKE_RC}"
if ! grep -E -q '"ok"[[:space:]]*:[[:space:]]*true' "${SMOKE_LOG}"; then
	printf '[FAIL] --smoke-test output did not report "ok": true\n' >&2
	exit 1
fi
printf '[PASS] --smoke-test (%d L2 test scripts + main smoke gate passed)\n' "${L2_EXECUTED}"

if [[ "${CHECK_ONLY}" -eq 1 ]]; then
	banner "[DONE] --check-only completed: L1 + Font + L2 all passed (export skipped)"
	exit 0
fi

# ------------------------------------------------------------------------------
# Stage 4: Multi-Platform Release Export
# ------------------------------------------------------------------------------
banner "[4/5] Multi-Platform Release Export (--export-release)"

PRESETS_CFG="${PROJECT_DIR}/export_presets.cfg"
if [[ ! -f "${PRESETS_CFG}" ]]; then
	printf '[ERROR] export_presets.cfg not found at %s\n' "${PRESETS_CFG}" >&2
	exit 1
fi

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

preset_exists_in_cfg() {
	local preset_name="$1"
	grep -F -q "name=\"${preset_name}\"" "${PRESETS_CFG}"
}

preset_custom_release_template() {
	local preset_name="$1"
	"${PYTHON_BIN}" - "${PRESETS_CFG}" "${preset_name}" <<'PY'
import re
import sys
from pathlib import Path

cfg_text = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
target_name = sys.argv[2]

preset_idx = None
current_section = None
sections = {}
for line in cfg_text.splitlines():
    m = re.match(r"^\[(.+)\]\s*$", line)
    if m:
        current_section = m.group(1)
        sections.setdefault(current_section, {})
        continue
    if current_section and "=" in line:
        k, v = line.split("=", 1)
        sections[current_section][k.strip()] = v.strip()

for sec, kv in sections.items():
    if re.match(r"^preset\.\d+$", sec) and kv.get("name") == f'"{target_name}"':
        preset_idx = sec
        break

if preset_idx:
    opt = sections.get(f"{preset_idx}.options", {})
    val = opt.get("custom_template/release", '""').strip('"')
    print(val)
PY
}

has_configured_android_release_keystore() {
	if [[ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]]; then
		return 0
	fi
	local cred_file="${PROJECT_DIR}/.godot/export_credentials.cfg"
	for f in "${cred_file}" "${PRESETS_CFG}"; do
		if [[ -f "${f}" ]] && grep -E -q '^keystore/release="[^"]+"' "${f}"; then
			return 0
		fi
	done
	return 1
}

printf -- '--> Ensuring Godot project resources are imported before packaging...\n'
IMPORT_LOG="${LOG_DIR}/godot_import.log"
set +e
"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --import >"${IMPORT_LOG}" 2>&1
IMPORT_RC=$?
set -e
if [[ "${IMPORT_RC}" -ne 0 ]]; then
	printf '[WARN] godot --import returned code %d (continuing to export; see log tail):\n' "${IMPORT_RC}"
	tail -n 20 "${IMPORT_LOG}" || true
fi

declare -A TARGET_PRESET=(
	["linux"]="Linux"
	["windows"]="Windows Desktop"
	["android"]="Android"
)
declare -A TARGET_FILENAME=(
	["linux"]="Wordshop.x86_64"
	["windows"]="Wordshop.exe"
	["android"]="Wordshop.apk"
)
declare -A TARGET_TEMPLATE_FILE=(
	["linux"]="linux_release.x86_64"
	["windows"]="windows_release_x86_64.exe"
	["android"]="android_release.apk"
)
declare -A TARGET_MAX_MB=(
	["linux"]="${MAX_LINUX_MB}"
	["windows"]="${MAX_WINDOWS_MB}"
	["android"]="${MAX_ANDROID_MB}"
)

declare -A EXPORT_STATUS=()
declare -A EXPORT_NOTE=()
declare -a EXPORTED_FILES=()
EXPORT_FAILURES=0

for target in "${TARGETS[@]}"; do
	preset="${TARGET_PRESET[${target}]}"
	filename="${TARGET_FILENAME[${target}]}"
	tpl_file="${TARGET_TEMPLATE_FILE[${target}]}"
	out_path="${OUT_DIR}/${filename}"
	export_log="${LOG_DIR}/export_${target}.log"

	printf '\n--- Target: %s | Preset: "%s" | Output: %s ---\n' "${target}" "${preset}" "${out_path}"

	if ! preset_exists_in_cfg "${preset}"; then
		printf '[WARN] [%s] Preset "%s" not found in %s; skipping target.\n' "${target}" "${preset}" "${PRESETS_CFG}"
		EXPORT_STATUS["${target}"]="SKIPPED_MISSING_PRESET"
		EXPORT_NOTE["${target}"]="Preset '${preset}' absent in export_presets.cfg"
		continue
	fi

	custom_tpl="$(preset_custom_release_template "${preset}")"
	if [[ -n "${custom_tpl}" ]]; then
		expected_tpl="${custom_tpl}"
	else
		expected_tpl="${TEMPLATES_DIR}/${tpl_file}"
	fi

	if [[ ! -f "${expected_tpl}" ]]; then
		printf '[WARN] [%s] Missing Godot export template: %s\n' "${target}" "${expected_tpl}"
		printf '       Install Godot %s export templates to enable "%s" packaging.\n' "${GODOT_TEMPLATE_VER}" "${preset}"
		EXPORT_STATUS["${target}"]="SKIPPED_MISSING_TEMPLATE"
		EXPORT_NOTE["${target}"]="Missing template ${expected_tpl}"
		continue
	fi

	declare -a EXTRA_ENV=()
	if [[ "${target}" == "android" ]]; then
		if ! has_configured_android_release_keystore; then
			if [[ -f "${HOME}/.android/debug.keystore" ]]; then
				printf '[WARN] [android] No release keystore configured; falling back to %s/.android/debug.keystore for local --export-release signing.\n' "${HOME}"
				EXTRA_ENV+=(
					"GODOT_ANDROID_KEYSTORE_RELEASE_PATH=${HOME}/.android/debug.keystore"
					"GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey"
					"GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android"
				)
			else
				printf '[WARN] [android] No release keystore (GODOT_ANDROID_KEYSTORE_RELEASE_PATH) and no ~/.android/debug.keystore found; skipping Android export.\n'
				EXPORT_STATUS["${target}"]="SKIPPED_MISSING_KEYSTORE"
				EXPORT_NOTE["${target}"]="Missing Android keystore"
				continue
			fi
		fi
	fi

	rm -f "${out_path}"
	set +e
	env ${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"} \
		"${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "${preset}" "${out_path}" \
		>"${export_log}" 2>&1
	exp_rc=$?
	set -e

	if [[ "${exp_rc}" -ne 0 || ! -s "${out_path}" ]]; then
		printf '[ERROR] [%s] Export failed (exit=%d). Last 30 lines of export log:\n' "${target}" "${exp_rc}" >&2
		tail -n 30 "${export_log}" >&2 || true
		EXPORT_STATUS["${target}"]="EXPORT_FAILED"
		EXPORT_NOTE["${target}"]="godot --export-release exited ${exp_rc}"
		EXPORT_FAILURES=$((EXPORT_FAILURES + 1))
		continue
	fi

	if [[ "${target}" == "linux" ]]; then
		chmod +x "${out_path}"
	fi

	EXPORT_STATUS["${target}"]="EXPORTED"
	EXPORT_NOTE["${target}"]="OK"
	EXPORTED_FILES+=("${filename}")
	printf '[OK] [%s] Exported -> %s\n' "${target}" "${out_path}"
done

# ------------------------------------------------------------------------------
# Stage 5: Size Statistics, Budget Threshold Checks & SHA256SUMS.txt
# ------------------------------------------------------------------------------
banner "[5/5] Artifact Size Statistics, Budget Checks & SHA256SUMS.txt"

SIZE_WARNINGS=0
printf '%-10s | %-16s | %-18s | %-24s | %-12s | %s\n' \
	"TARGET" "PRESET" "ARTIFACT" "STATUS" "SIZE" "BUDGET CHECK"
printf '%s\n' "-----------+------------------+--------------------+--------------------------+--------------+------------------------------"

for target in "${TARGETS[@]}"; do
	preset="${TARGET_PRESET[${target}]}"
	filename="${TARGET_FILENAME[${target}]}"
	max_mb="${TARGET_MAX_MB[${target}]}"
	max_bytes=$((max_mb * 1024 * 1024))
	warn_90_bytes=$((max_bytes * 90 / 100))
	status="${EXPORT_STATUS[${target}]:-UNKNOWN}"
	out_path="${OUT_DIR}/${filename}"

	if [[ "${status}" == "EXPORTED" && -f "${out_path}" ]]; then
		bytes="$(file_size_bytes "${out_path}")"
		mib_str="$(format_mib "${bytes}")"
		if [[ "${bytes}" -gt "${max_bytes}" ]]; then
			budget_msg="WARN: > ${max_mb} MiB limit!"
			SIZE_WARNINGS=$((SIZE_WARNINGS + 1))
		elif [[ "${bytes}" -ge "${warn_90_bytes}" ]]; then
			budget_msg="NEAR LIMIT (<= ${max_mb} MiB)"
		else
			budget_msg="OK (<= ${max_mb} MiB)"
		fi
		printf '%-10s | %-16s | %-18s | %-24s | %-12s | %s\n' \
			"${target}" "${preset}" "${filename}" "${status}" "${mib_str}" "${budget_msg}"
	else
		printf '%-10s | %-16s | %-18s | %-24s | %-12s | %s\n' \
			"${target}" "${preset}" "${filename}" "${status}" "-" "${EXPORT_NOTE[${target}]:--}"
	fi
done

if [[ "${SIZE_WARNINGS}" -gt 0 ]]; then
	printf '\n[WARN] %d artifact(s) exceeded v8.0 package size thresholds.\n' "${SIZE_WARNINGS}"
	if [[ "${STRICT_SIZE}" -eq 1 ]]; then
		EXPORT_FAILURES=$((EXPORT_FAILURES + 1))
	fi
fi

SHA_FILE="${OUT_DIR}/SHA256SUMS.txt"
if [[ "${#EXPORTED_FILES[@]}" -gt 0 ]]; then
	declare -a CHECKSUM_TARGETS=("${EXPORTED_FILES[@]}")
	for doc_src in "${REPO_ROOT}/LICENSE" "${PROJECT_DIR}/AI_DISCLOSURE.md"; do
		if [[ -f "${doc_src}" ]]; then
			doc_base="$(basename "${doc_src}")"
			cp -f "${doc_src}" "${OUT_DIR}/${doc_base}"
			CHECKSUM_TARGETS+=("${doc_base}")
		fi
	done
	(
		cd "${OUT_DIR}"
		if command -v sha256sum >/dev/null 2>&1; then
			sha256sum "${CHECKSUM_TARGETS[@]}" > "SHA256SUMS.txt"
			sha256sum -c "SHA256SUMS.txt" >/dev/null
		elif command -v shasum >/dev/null 2>&1; then
			shasum -a 256 "${CHECKSUM_TARGETS[@]}" > "SHA256SUMS.txt"
			shasum -a 256 -c "SHA256SUMS.txt" >/dev/null
		else
			"${PYTHON_BIN}" - "${CHECKSUM_TARGETS[@]}" > "SHA256SUMS.txt" <<'PY'
import hashlib
import sys
from pathlib import Path

for name in sys.argv[1:]:
    h = hashlib.sha256(Path(name).read_bytes()).hexdigest()
    print(f"{h}  {name}")
PY
		fi
	)
	printf '\nGenerated and verified %s:\n' "${SHA_FILE}"
	cat "${SHA_FILE}"
else
	printf '# No artifacts exported in this run\n' > "${SHA_FILE}"
	printf '\n[WARN] No artifacts were exported; wrote placeholder %s\n' "${SHA_FILE}"
fi

if [[ "${EXPORT_FAILURES}" -gt 0 ]]; then
	printf '\n[FAIL] Build completed with %d export/gate failure(s).\n' "${EXPORT_FAILURES}" >&2
	exit 1
fi

banner "[DONE] Unruly Words v8.0 build pipeline finished (${#EXPORTED_FILES[@]}/${#TARGETS[@]} target(s) exported)"
