#!/usr/bin/env bash
# Reboot v9 Stage 4 Master Automated QA Gate Orchestrator
#
# Executes all deployed 3-repo Godot skill checks + Reboot v9 QA gates (Gates A–E):
#   Gate A (Story, Subtitles, 6-Route Simulation & Localization/Props):
#     - A1: tools/reboot_v9/qa/check_subtitles_and_scripts.py (game/data/story + optional docs/reboot_v9/scripts)
#     - A2: tools/reboot_v9/qa/simulate_all_6_routes.py (14 runs, 15 pairs >= 0.35, 0 dead ends, 0 lock violations)
#     - A3: check_localization_and_props.py (auto-discovered in tools/reboot_v9/{qa/,}, when present)
#   Gate B (Godot Project & 3-Repo Skill Integrity):
#     - B0: Nested project.godot guard inside game/ (SUP-7 R11)
#     - B1: .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py
#     - B2: godot --headless --import (isolated XDG_DATA_HOME + strict error/leak log grep)
#     - B3: .agents/skills/godot-gdscript/assets/check_scripts_compile.gd
#     - B4: .agents/skills/godot-audio/assets/check_audio_buses.gd
#   Gate C (100% OGG Audio Coverage & Multi-Age Integrity):
#     - C1: tools/reboot_v9/qa/check_audio_assets.py (voice_manifest + hero_lines_manifest + foley_bgm_manifest + 0 unaudited OGGs)
#   Gate D (Headless Godot 4.8 Automated Test Suites + Strict SCRIPT ERROR / ObjectDB Leak Guard):
#     - D1: res://tests/test_domain_and_routing.gd
#     - D2: res://tests/test_audio_and_zero_mic.gd
#     - D3: res://tests/test_full_playthrough_e2e.gd
#     - D4: res://tests/unit/scene_transition_bridge_test.gd
#     - D5+: Optional res://tests/unit/domain_smoke_test.gd & res://tests/unit/test_ui_accessibility_matrix.gd (when present)
#   Gate E (RTX 3070 Visual Captures, <=16% HUD Pure-Picture & Contact Sheet):
#     - E1: tools/reboot_v9/qa/check_visual_captures.py (+ .agents/skills/create-game-assets/scripts/build_preview_sheet.py)
#
# Usage:
#   ./tools/reboot_v9/qa/run_all_gates.sh [OPTIONS]
#   Options:
#     --game-dir <path>         Godot project root (default: /home/dianrobot/pkson/game)
#     --captures-dir <path>     RTX 3070 PNG capture dir (default: build/reboot_v9/qa/gallery)
#     --out-dir <path>          Report output dir (default: build/reboot_v9/qa)
#     --include-draft-scripts   Also audit docs/reboot_v9/scripts/*.md in Gate A1
#     --scripts-only            Run only Gate A1/A2 static story gates
#     --self-test               Run red-before-green self-tests on all 4 QA Python verifiers
#     --strict                  Treat warnings / PASS_WITH_FIXES as REJECT
#     --require-captures        Fail if captures-dir is missing instead of marking NOT_ASSESSED
#     --require-gpu-manifest    Require NVIDIA RTX gpu_capture_manifest.json in Gate E
#     -h, --help                Show usage

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
export PATH="${HOME}/.local/bin:${PATH:-}"

GODOT_BIN="${GODOT_BIN:-godot}"
PYTHON_BIN="${PYTHON_BIN:-python3}"

GAME_DIR="${REPO_ROOT}/game"
CAPTURES_DIR="${REPO_ROOT}/build/reboot_v9/qa/gallery"
OUT_DIR="${REPO_ROOT}/build/reboot_v9/qa"
REPORT_PATH=""
INCLUDE_DRAFT_SCRIPTS=0
SCRIPTS_ONLY=0
SELF_TEST=0
STRICT_MODE=0
REQUIRE_CAPTURES=0
REQUIRE_GPU_MANIFEST=0

# Deployed 3-repo skill scripts
SKILL_CHECK_PROJECT="${REPO_ROOT}/.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py"
SKILL_CHECK_COMPILE="${REPO_ROOT}/.agents/skills/godot-gdscript/assets/check_scripts_compile.gd"
SKILL_CHECK_BUSES="${REPO_ROOT}/.agents/skills/godot-audio/assets/check_audio_buses.gd"

# Reboot v9 QA scripts
QA_SUBTITLES="${SCRIPT_DIR}/check_subtitles_and_scripts.py"
QA_ROUTES="${SCRIPT_DIR}/simulate_all_6_routes.py"
QA_AUDIO="${SCRIPT_DIR}/check_audio_assets.py"
QA_VISUAL="${SCRIPT_DIR}/check_visual_captures.py"

# Strict Godot error, leak, and assertion-failure regexes (Anti-Slacking Law L2)
GODOT_ERROR_REGEX='SCRIPT ERROR:|Parse Error:|Compile Error:|^[[:space:]]*ERROR:|ObjectDB instances were leaked at exit|ObjectDB instances leaked at exit|resources still in use at exit|RID allocations of type .* were leaked'
GODOT_TEST_FAIL_REGEX='failed=[1-9][0-9]*|^[[:space:]]*FAIL[[:space:]:]|ASSERT_FAIL'

usage() {
	sed -n '2,39p' "$0"
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--game-dir) GAME_DIR="$2"; shift 2 ;;
		--game-dir=*) GAME_DIR="${1#*=}"; shift ;;
		--captures-dir|--captures) CAPTURES_DIR="$2"; shift 2 ;;
		--captures-dir=*|--captures=*) CAPTURES_DIR="${1#*=}"; shift ;;
		--out-dir) OUT_DIR="$2"; shift 2 ;;
		--out-dir=*) OUT_DIR="${1#*=}"; shift ;;
		--report) REPORT_PATH="$2"; shift 2 ;;
		--report=*) REPORT_PATH="${1#*=}"; shift ;;
		--include-draft-scripts) INCLUDE_DRAFT_SCRIPTS=1; shift ;;
		--scripts-only) SCRIPTS_ONLY=1; shift ;;
		--self-test) SELF_TEST=1; shift ;;
		--strict) STRICT_MODE=1; shift ;;
		--require-captures) REQUIRE_CAPTURES=1; shift ;;
		--require-gpu-manifest) REQUIRE_GPU_MANIFEST=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "[ERROR] Unknown option: $1" >&2; usage >&2; exit 2 ;;
	esac
done

if [[ "${SELF_TEST}" -eq 1 ]]; then
	echo "===================================================================="
	echo "Reboot v9 QA Harness — Red-Before-Green Self-Test Suite"
	echo "===================================================================="
	"${PYTHON_BIN}" "${QA_SUBTITLES}" --self-test
	"${PYTHON_BIN}" "${QA_ROUTES}" --self-test
	"${PYTHON_BIN}" "${QA_AUDIO}" --self-test
	"${PYTHON_BIN}" "${QA_VISUAL}" --self-test
	echo "[DONE] All 4 QA verifiers passed red-before-green self-tests."
	exit 0
fi

mkdir -p "${OUT_DIR}/logs"
TMP_XDG="$(mktemp -d "${TMPDIR:-/tmp}/pkson_qa_xdg.XXXXXX")"
trap 'rm -rf "${TMP_XDG}"' EXIT

RESULTS_TSV="${OUT_DIR}/logs/gate_results.tsv"
: > "${RESULTS_TSV}"
FAILURES=0

record_gate() {
	local id="$1"
	local status="$2"
	local detail="$3"
	printf '%s\t%s\t%s\n' "${id}" "${status}" "${detail}" >> "${RESULTS_TSV}"
	printf '[%-15s] %-32s %s\n' "${status}" "${id}" "${detail}"
	if [[ "${status}" == "REJECT" ]]; then
		FAILURES=$((FAILURES + 1))
	fi
}

run_godot_headless_suite() {
	local gate_id="$1"
	local rel_script="$2"
	local required="$3" # 1=required, 0=optional
	local full_path="${GAME_DIR}/${rel_script}"
	local safe_name="${rel_script//\//_}"
	local log_file="${OUT_DIR}/logs/suite_${safe_name}.log"

	if [[ ! -f "${full_path}" ]]; then
		if [[ "${required}" -eq 1 ]]; then
			record_gate "${gate_id}" "REJECT" "Missing required Godot suite: ${full_path}"
		else
			record_gate "${gate_id}" "NOT_ASSESSED" "Optional suite absent: res://${rel_script}"
		fi
		return
	fi

	set +e
	XDG_DATA_HOME="${TMP_XDG}" timeout 120s \
		"${GODOT_BIN}" --headless --audio-driver Dummy --path "${GAME_DIR}" --script "res://${rel_script}" \
		>"${log_file}" 2>&1
	local rc=$?
	set -e

	cat "${log_file}"
	if [[ "${rc}" -ne 0 ]]; then
		record_gate "${gate_id}" "REJECT" "rc=${rc} log=${log_file}"
		return
	fi
	if grep -E -q "${GODOT_ERROR_REGEX}" "${log_file}"; then
		record_gate "${gate_id}" "REJECT" "Godot SCRIPT ERROR / ERROR / ObjectDB or RID leak detected (log=${log_file})"
		return
	fi
	if grep -E -q "${GODOT_TEST_FAIL_REGEX}" "${log_file}"; then
		record_gate "${gate_id}" "REJECT" "Test assertion failure detected in output (log=${log_file})"
		return
	fi
	local summary_line
	summary_line="$(grep -E 'passed=[0-9]+|PASS|Results:' "${log_file}" | tail -n 1 | tr '\r\n' ' ' || true)"
	record_gate "${gate_id}" "PASS" "${summary_line:-rc=0, 0 errors/leaks}"
}

STRICT_FLAG=()
if [[ "${STRICT_MODE}" -eq 1 ]]; then
	STRICT_FLAG=(--strict)
fi

echo "===================================================================="
echo "Reboot v9 Stage 4 Master QA Gate Runner"
echo "  Repo Root    : ${REPO_ROOT}"
echo "  Game Dir     : ${GAME_DIR}"
echo "  Captures Dir : ${CAPTURES_DIR}"
echo "  Output Dir   : ${OUT_DIR}"
echo "===================================================================="

# ------------------------------------------------------------------------------
# Gate A1: Subtitles, Story Data & Optional Production Scripts
# ------------------------------------------------------------------------------
SUB_INPUTS=()
if [[ -d "${GAME_DIR}/data/story" ]]; then
	SUB_INPUTS+=("${GAME_DIR}/data/story")
fi
if [[ "${INCLUDE_DRAFT_SCRIPTS}" -eq 1 || "${#SUB_INPUTS[@]}" -eq 0 ]]; then
	SUB_INPUTS+=("${REPO_ROOT}/docs/reboot_v9/scripts")
fi
SUB_LOG="${OUT_DIR}/logs/g1_subtitles.log"
set +e
"${PYTHON_BIN}" "${QA_SUBTITLES}" "${SUB_INPUTS[@]}" \
	--json "${OUT_DIR}/g1_subtitles.json" \
	${STRICT_FLAG[@]+"${STRICT_FLAG[@]}"} \
	>"${SUB_LOG}" 2>&1
SUB_RC=$?
set -e
cat "${SUB_LOG}"
if [[ "${SUB_RC}" -eq 0 ]]; then
	SUB_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${OUT_DIR}/g1_subtitles.json'))['verdict'])")"
	record_gate "G1_SUBTITLES_AND_SCRIPTS" "${SUB_VERDICT}" "report=${OUT_DIR}/g1_subtitles.json"
else
	record_gate "G1_SUBTITLES_AND_SCRIPTS" "REJECT" "rc=${SUB_RC} log=${SUB_LOG}"
fi

# ------------------------------------------------------------------------------
# Gate A2: Combinatorial 6-Route Simulator & Distinctness Gate
# ------------------------------------------------------------------------------
if [[ -d "${GAME_DIR}/data/story" && -f "${GAME_DIR}/data/story/beats_prologue.json" ]]; then
	SIM_LOG="${OUT_DIR}/logs/g3_6route_sim.log"
	set +e
	"${PYTHON_BIN}" "${QA_ROUTES}" --story-dir "${GAME_DIR}/data/story" \
		--json "${OUT_DIR}/g3_6route_sim.json" \
		${STRICT_FLAG[@]+"${STRICT_FLAG[@]}"} \
		>"${SIM_LOG}" 2>&1
	SIM_RC=$?
	set -e
	cat "${SIM_LOG}"
	if [[ "${SIM_RC}" -eq 0 ]]; then
		SIM_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${OUT_DIR}/g3_6route_sim.json'))['verdict'])")"
		record_gate "G3_6ROUTE_SIMULATOR" "${SIM_VERDICT}" "report=${OUT_DIR}/g3_6route_sim.json"
	else
		record_gate "G3_6ROUTE_SIMULATOR" "REJECT" "rc=${SIM_RC} log=${SIM_LOG}"
	fi
else
	record_gate "G3_6ROUTE_SIMULATOR" "REJECT" "Missing ${GAME_DIR}/data/story/beats_prologue.json"
fi

# ------------------------------------------------------------------------------
# Gate A3: Localization & Props Consistency Gate (when check_localization_and_props.py is present)
# ------------------------------------------------------------------------------
LOC_PROPS_SCRIPT=""
for cand in \
	"${SCRIPT_DIR}/check_localization_and_props.py" \
	"${REPO_ROOT}/tools/reboot_v9/check_localization_and_props.py"; do
	if [[ -f "${cand}" ]]; then
		LOC_PROPS_SCRIPT="${cand}"
		break
	fi
done
if [[ -n "${LOC_PROPS_SCRIPT}" ]]; then
	LOC_LOG="${OUT_DIR}/logs/g1_localization_and_props.log"
	set +e
	"${PYTHON_BIN}" "${LOC_PROPS_SCRIPT}" >"${LOC_LOG}" 2>&1
	LOC_RC=$?
	set -e
	cat "${LOC_LOG}"
	if [[ "${LOC_RC}" -eq 0 ]]; then
		record_gate "G1_LOCALIZATION_AND_PROPS" "PASS" "script=${LOC_PROPS_SCRIPT}"
	else
		record_gate "G1_LOCALIZATION_AND_PROPS" "REJECT" "rc=${LOC_RC} log=${LOC_LOG}"
	fi
else
	record_gate "G1_LOCALIZATION_AND_PROPS" "NOT_ASSESSED" "check_localization_and_props.py not present yet"
fi

if [[ "${SCRIPTS_ONLY}" -eq 1 ]]; then
	echo "Skipping Godot project / audio / test-suite / visual gates (--scripts-only)."
	exit "$([[ "${FAILURES}" -eq 0 ]] && echo 0 || echo 1)"
fi

# ------------------------------------------------------------------------------
# Gate B: Godot Project Integrity (3-repo installed skill gates)
# ------------------------------------------------------------------------------
if [[ ! -f "${GAME_DIR}/project.godot" ]]; then
	record_gate "G0_GAME_PROJECT_EXISTS" "REJECT" "Missing ${GAME_DIR}/project.godot"
else
	# SUP-7 R11 guard: forbid nested project.godot inside game/
	NESTED_PROJ="$(find "${GAME_DIR}" -mindepth 2 -name 'project.godot' 2>/dev/null || true)"
	if [[ -n "${NESTED_PROJ}" ]]; then
		record_gate "G0_NO_NESTED_PROJECT" "REJECT" "Nested project.godot found: ${NESTED_PROJ}"
	else
		record_gate "G0_NO_NESTED_PROJECT" "PASS" "Clean single project.godot under game/"
	fi

	# B1: check_godot_project.py
	PROJ_LOG="${OUT_DIR}/logs/skill_check_godot_project.log"
	set +e
	"${PYTHON_BIN}" "${SKILL_CHECK_PROJECT}" "${GAME_DIR}" --json >"${OUT_DIR}/skill_check_godot_project.json" 2>"${PROJ_LOG}"
	PROJ_RC=$?
	set -e
	if [[ "${PROJ_RC}" -eq 0 ]]; then
		record_gate "SKILL_CHECK_GODOT_PROJECT" "PASS" "json=${OUT_DIR}/skill_check_godot_project.json"
	else
		cat "${OUT_DIR}/skill_check_godot_project.json" "${PROJ_LOG}" || true
		record_gate "SKILL_CHECK_GODOT_PROJECT" "REJECT" "rc=${PROJ_RC}"
	fi

	# B2: godot --headless --import
	IMP_LOG="${OUT_DIR}/logs/godot_import.log"
	set +e
	XDG_DATA_HOME="${TMP_XDG}" timeout 120s "${GODOT_BIN}" --headless --path "${GAME_DIR}" --import >"${IMP_LOG}" 2>&1
	IMP_RC=$?
	set -e
	if [[ "${IMP_RC}" -ne 0 ]] || grep -E -q "${GODOT_ERROR_REGEX}" "${IMP_LOG}"; then
		cat "${IMP_LOG}"
		record_gate "G5_GODOT_HEADLESS_IMPORT" "REJECT" "rc=${IMP_RC} log=${IMP_LOG}"
	else
		record_gate "G5_GODOT_HEADLESS_IMPORT" "PASS" "0 import/script/leak errors"
	fi

	# B3: check_scripts_compile.gd
	CMP_LOG="${OUT_DIR}/logs/skill_check_scripts_compile.log"
	set +e
	XDG_DATA_HOME="${TMP_XDG}" timeout 120s "${GODOT_BIN}" --headless --path "${GAME_DIR}" --script "${SKILL_CHECK_COMPILE}" >"${CMP_LOG}" 2>&1
	CMP_RC=$?
	set -e
	cat "${CMP_LOG}"
	if [[ "${CMP_RC}" -ne 0 ]] || grep -E -q "${GODOT_ERROR_REGEX}" "${CMP_LOG}" || ! grep -E -q 'scripts checked: [0-9]+, broken: 0' "${CMP_LOG}"; then
		record_gate "SKILL_SCRIPTS_COMPILE" "REJECT" "rc=${CMP_RC} log=${CMP_LOG}"
	else
		record_gate "SKILL_SCRIPTS_COMPILE" "PASS" "broken=0, 0 script/leak errors"
	fi

	# B4: check_audio_buses.gd
	BUS_LOG="${OUT_DIR}/logs/skill_check_audio_buses.log"
	set +e
	XDG_DATA_HOME="${TMP_XDG}" timeout 120s "${GODOT_BIN}" --headless --path "${GAME_DIR}" --script "${SKILL_CHECK_BUSES}" >"${BUS_LOG}" 2>&1
	BUS_RC=$?
	set -e
	cat "${BUS_LOG}"
	if [[ "${BUS_RC}" -ne 0 ]] || grep -E -q "${GODOT_ERROR_REGEX}" "${BUS_LOG}" || ! grep -E -q 'unknown bus references: 0' "${BUS_LOG}"; then
		record_gate "SKILL_AUDIO_BUSES" "REJECT" "rc=${BUS_RC} log=${BUS_LOG}"
	else
		record_gate "SKILL_AUDIO_BUSES" "PASS" "unknown_bus_refs=0"
	fi
fi

# ------------------------------------------------------------------------------
# Gate C: Real Decoded Audio Assets (100% OGG Coverage across all 3 manifests)
# ------------------------------------------------------------------------------
AUDIO_MANIFEST="${GAME_DIR}/data/audio/voice_manifest.json"
if [[ -f "${AUDIO_MANIFEST}" ]]; then
	AUD_ARGS=(--game-dir "${GAME_DIR}" --manifest "${AUDIO_MANIFEST}")
	for EXTRA_MF in hero_lines_manifest.json foley_bgm_manifest.json v10_hero_lines_manifest.json v10_radio_voice_manifest.json v10_foley_manifest.json; do
		if [[ -f "${GAME_DIR}/data/audio/${EXTRA_MF}" ]]; then
			AUD_ARGS+=(--manifest "${GAME_DIR}/data/audio/${EXTRA_MF}")
		fi
	done
	AUD_LOG="${OUT_DIR}/logs/g2_audio_assets.log"
	set +e
	"${PYTHON_BIN}" "${QA_AUDIO}" "${AUD_ARGS[@]}" \
		--json "${OUT_DIR}/g2_audio_assets.json" \
		${STRICT_FLAG[@]+"${STRICT_FLAG[@]}"} \
		>"${AUD_LOG}" 2>&1
	AUD_RC=$?
	set -e
	cat "${AUD_LOG}"
	if [[ "${AUD_RC}" -eq 0 ]]; then
		AUD_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${OUT_DIR}/g2_audio_assets.json'))['verdict'])")"
		record_gate "G2_AUDIO_ASSETS" "${AUD_VERDICT}" "report=${OUT_DIR}/g2_audio_assets.json"
	else
		record_gate "G2_AUDIO_ASSETS" "REJECT" "rc=${AUD_RC} log=${AUD_LOG}"
	fi
else
	record_gate "G2_AUDIO_ASSETS" "REJECT" "Missing ${AUDIO_MANIFEST}"
fi

# ------------------------------------------------------------------------------
# Gate D: Headless Godot 4.8 Automated Test Suites (Strict Error + Leak Check)
# ------------------------------------------------------------------------------
if [[ -f "${GAME_DIR}/project.godot" ]]; then
	run_godot_headless_suite "GODOT_TEST_DOMAIN_ROUTING" "tests/test_domain_and_routing.gd" 1
	run_godot_headless_suite "GODOT_TEST_AUDIO_ZERO_MIC" "tests/test_audio_and_zero_mic.gd" 1
	run_godot_headless_suite "GODOT_TEST_FULL_PLAYTHROUGH_E2E" "tests/test_full_playthrough_e2e.gd" 1
	run_godot_headless_suite "GODOT_TEST_SCENE_BRIDGE" "tests/unit/scene_transition_bridge_test.gd" 1
	run_godot_headless_suite "GODOT_TEST_DOMAIN_SMOKE" "tests/unit/domain_smoke_test.gd" 0
	run_godot_headless_suite "GODOT_TEST_UI_ACCESSIBILITY" "tests/unit/test_ui_accessibility_matrix.gd" 0
	run_godot_headless_suite "GODOT_TEST_SAVE_EXPORT" "tests/unit/test_save_and_export_integrity.gd" 0
	run_godot_headless_suite "GODOT_TEST_PROP_RENDERING" "tests/unit/test_prop_stage_rendering.gd" 0
fi

# ------------------------------------------------------------------------------
# Gate E: RTX 3070 Visual Captures, <=16% HUD Pure-Picture & Contact Sheet
# ------------------------------------------------------------------------------
if [[ -d "${CAPTURES_DIR}" ]] && find "${CAPTURES_DIR}" -maxdepth 1 -name '*.png' ! -name 'contact_sheet.png' | grep -q .; then
	VIS_ARGS=(--dir "${CAPTURES_DIR}" --out-sheet "${CAPTURES_DIR}/contact_sheet.png" --json "${OUT_DIR}/g4_visual_captures.json")
	if [[ "${REQUIRE_GPU_MANIFEST}" -eq 1 ]]; then
		VIS_ARGS+=(--require-gpu-manifest)
	fi
	VIS_LOG="${OUT_DIR}/logs/g4_visual_captures.log"
	set +e
	"${PYTHON_BIN}" "${QA_VISUAL}" "${VIS_ARGS[@]}" \
		${STRICT_FLAG[@]+"${STRICT_FLAG[@]}"} \
		>"${VIS_LOG}" 2>&1
	VIS_RC=$?
	set -e
	cat "${VIS_LOG}"
	if [[ "${VIS_RC}" -eq 0 ]]; then
		VIS_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${OUT_DIR}/g4_visual_captures.json'))['verdict'])")"
		record_gate "G4_VISUAL_CAPTURES" "${VIS_VERDICT}" "report=${OUT_DIR}/g4_visual_captures.json"
	else
		record_gate "G4_VISUAL_CAPTURES" "REJECT" "rc=${VIS_RC} log=${VIS_LOG}"
	fi
else
	if [[ "${REQUIRE_CAPTURES}" -eq 1 ]]; then
		record_gate "G4_VISUAL_CAPTURES" "REJECT" "Missing PNG captures in ${CAPTURES_DIR}"
	else
		record_gate "G4_VISUAL_CAPTURES" "NOT_ASSESSED" "No PNG captures yet in ${CAPTURES_DIR} (pass --require-captures for blocking)"
	fi
fi

# ------------------------------------------------------------------------------
# Consolidate JSON summary
# ------------------------------------------------------------------------------
FINAL_REPORT_PATH="${REPORT_PATH:-${OUT_DIR}/all_gates_report.json}"
mkdir -p "$(dirname "${FINAL_REPORT_PATH}")"
"${PYTHON_BIN}" - "${REPO_ROOT}" "${RESULTS_TSV}" "${FINAL_REPORT_PATH}" "${FAILURES}" <<'PY'
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

repo_root = Path(sys.argv[1])
tsv_path = Path(sys.argv[2])
out_path = Path(sys.argv[3])
failures = int(sys.argv[4])

gates = []
for line in tsv_path.read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    gid, status, detail = line.split("\t", 2)
    gates.append({"gate_id": gid, "status": status, "detail": detail})

try:
    sha = subprocess.check_output(["git", "-C", str(repo_root), "rev-parse", "HEAD"], text=True).strip()
    dirty = bool(subprocess.check_output(["git", "-C", str(repo_root), "status", "--porcelain"], text=True).strip())
except Exception:
    sha, dirty = "unknown", True

statuses = [g["status"] for g in gates]
if failures > 0 or "REJECT" in statuses:
    overall = "REJECT"
elif "NOT_ASSESSED" in statuses or "PASS_WITH_FIXES" in statuses:
    overall = "PASS_WITH_FIXES"
else:
    overall = "PASS"

report = {
    "schema": "pkson.reboot_v9.all_gates_report.v1",
    "overall_verdict": overall,
    "generated_at_utc": datetime.now(timezone.utc).isoformat(),
    "git_head_sha": sha,
    "git_dirty": dirty,
    "failures": failures,
    "gates": gates,
}
out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"\n=== ALL GATES OVERALL VERDICT: {overall} (report: {out_path}) ===")
PY

exit "$([[ "${FAILURES}" -eq 0 ]] && echo 0 || echo 1)"
