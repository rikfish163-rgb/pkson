#!/usr/bin/env bash
# Reboot v10 Master Automated QA Gate Orchestrator
#
# Runs ALL 18 Reboot v9 gates (via tools/reboot_v9/qa/run_all_gates.sh) PLUS all v10 gates:
#   1. V9 Master Suite (all 18 gates: G0-G5, 3-repo skills, 8 Godot headless suites, v9 G4 captures)
#   2. V10 World & Data Validation (tools/v10/{qa/,}validate_v10_world.py)
#   3. V10 3D GLB Asset Audit (tools/v10/{qa/,}audit_v10_glbs.py)
#   4. V10 Audio & Radio/WeChat Manifest Audit (tools/v10/{qa/,}audit_v10_audio_all.py)
#   5. V10 Voice Coverage & AUD-4 Bus Audit (tools/v10/{qa/,}verify_v10_voice_coverage.py)
#   6. V10 3-Repo Skills Compliance Audit (tools/v10/{qa/,}audit_3repo_skills_v10.py)
#   7. V10 3D Scene Check (.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd on 3D scenes)
#   8. V10 Godot 4.8 Headless Test Suites (all game/tests/v10/*.gd incl. test_v10_epilogue_and_map.gd,
#      test_v10_audio_and_radio_live.gd, test_v10_all_glbs_and_workbench.gd,
#      test_v10_content_integrity_gd.gd with strict error/leak guard)
#   9. V10 24-Frame RTX 3070 Visual Gallery Gate (tools/reboot_v9/qa/check_visual_captures.py, >=24 PNGs, 0 HUD overlap)
#
# Usage:
#   ./tools/v10/run_v10_master_gates.sh [OPTIONS]
#   Options:
#     --game-dir <path>          Godot project root (default: /home/dianrobot/pkson/game)
#     --v9-captures-dir <path>   v9 RTX 3070 PNG dir (default: build/reboot_v9/gallery)
#     --v10-captures-dir <path>  v10 RTX 3070 24-frame PNG dir (default: build/v10/gallery)
#     --captures-dir <path>      Alias for --v10-captures-dir
#     --out-dir <path>           Report output dir (default: build/v10/qa)
#     --report <path>            Consolidated JSON report path (default: <out-dir>/v10_all_gates_report.json)
#     --strict                   Forward --strict to verifiers (treat warnings as REJECT)
#     --require-captures         Fail if v9 or v10 captures are missing
#     --require-gpu-manifest     Require NVIDIA RTX gpu_capture_manifest.json in visual gates
#     --require-v10              Fail if any v10 script, test suite, or >=24-frame gallery is missing
#     --skip-v9                  Skip the 18 v9 gates (fast v10-only iteration)
#     --self-test                Run syntax check + v9 & v10 self-tests
#     -h, --help                 Show usage

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
export PATH="${HOME}/.local/bin:${PATH:-}"

GODOT_BIN="${GODOT_BIN:-godot}"
PYTHON_BIN="${PYTHON_BIN:-python3}"

GAME_DIR="${REPO_ROOT}/game"
V9_CAPTURES_DIR="${REPO_ROOT}/build/reboot_v9/gallery"
V10_CAPTURES_DIR="${REPO_ROOT}/build/v10/gallery"
OUT_DIR="${REPO_ROOT}/build/v10/qa"
REPORT_PATH=""

STRICT_MODE=0
REQUIRE_CAPTURES=0
REQUIRE_GPU_MANIFEST=0
REQUIRE_V10=0
SKIP_V9=0
SELF_TEST=0

V9_RUNNER="${REPO_ROOT}/tools/reboot_v9/qa/run_all_gates.sh"
QA_VISUAL="${REPO_ROOT}/tools/reboot_v9/qa/check_visual_captures.py"
SKILL_CHECK_3D="${REPO_ROOT}/.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd"

GODOT_ERROR_REGEX='SCRIPT ERROR:|Parse Error:|Compile Error:|^[[:space:]]*ERROR:|ObjectDB instances were leaked at exit|ObjectDB instances leaked at exit|resources still in use at exit|RID allocations of type .* were leaked'
GODOT_TEST_FAIL_REGEX='failed=[1-9][0-9]*|^[[:space:]]*FAIL[[:space:]:]|ASSERT_FAIL'

usage() {
	sed -n '2,32p' "$0"
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--game-dir) GAME_DIR="$2"; shift 2 ;;
		--game-dir=*) GAME_DIR="${1#*=}"; shift ;;
		--v9-captures-dir) V9_CAPTURES_DIR="$2"; shift 2 ;;
		--v9-captures-dir=*) V9_CAPTURES_DIR="${1#*=}"; shift ;;
		--v10-captures-dir|--captures-dir|--captures) V10_CAPTURES_DIR="$2"; shift 2 ;;
		--v10-captures-dir=*|--captures-dir=*|--captures=*) V10_CAPTURES_DIR="${1#*=}"; shift ;;
		--out-dir) OUT_DIR="$2"; shift 2 ;;
		--out-dir=*) OUT_DIR="${1#*=}"; shift ;;
		--report) REPORT_PATH="$2"; shift 2 ;;
		--report=*) REPORT_PATH="${1#*=}"; shift ;;
		--strict) STRICT_MODE=1; shift ;;
		--require-captures) REQUIRE_CAPTURES=1; shift ;;
		--require-gpu-manifest) REQUIRE_GPU_MANIFEST=1; shift ;;
		--require-v10) REQUIRE_V10=1; shift ;;
		--skip-v9) SKIP_V9=1; shift ;;
		--self-test) SELF_TEST=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "[ERROR] Unknown option: $1" >&2; usage >&2; exit 2 ;;
	esac
done

find_v10_script() {
	local name="$1"
	local cand
	for cand in \
		"${SCRIPT_DIR}/${name}" \
		"${SCRIPT_DIR}/qa/${name}" \
		"${REPO_ROOT}/tools/reboot_v9/qa/${name}"; do
		if [[ -f "${cand}" ]]; then
			echo "${cand}"
			return 0
		fi
	done
	return 1
}

if [[ "${SELF_TEST}" -eq 1 ]]; then
	echo "===================================================================="
	echo "Reboot v10 Master QA Harness — Self-Test Suite"
	echo "===================================================================="
	bash -n "$0"
	bash "${V9_RUNNER}" --self-test
	for v10_py in validate_v10_world.py audit_v10_glbs.py audit_v10_audio_all.py verify_v10_voice_coverage.py audit_3repo_skills_v10.py; do
		if found="$(find_v10_script "${v10_py}")"; then
			if grep -q -- '--self-test' "${found}"; then
				"${PYTHON_BIN}" "${found}" --self-test
			else
				"${PYTHON_BIN}" -m py_compile "${found}"
			fi
		fi
	done
	echo "[DONE] v10 master gate syntax + available self-tests passed."
	exit 0
fi

mkdir -p "${OUT_DIR}/logs" "${OUT_DIR}/v9"
TMP_XDG="$(mktemp -d "${TMPDIR:-/tmp}/pkson_v10_qa_xdg.XXXXXX")"
trap 'rm -rf "${TMP_XDG}"' EXIT

RESULTS_TSV="${OUT_DIR}/logs/v10_gate_results.tsv"
: > "${RESULTS_TSV}"
FAILURES=0

record_gate() {
	local id="$1"
	local status="$2"
	local detail="$3"
	printf '%s\t%s\t%s\n' "${id}" "${status}" "${detail}" >> "${RESULTS_TSV}"
	printf '[%-15s] %-36s %s\n' "${status}" "${id}" "${detail}"
	if [[ "${status}" == "REJECT" ]]; then
		FAILURES=$((FAILURES + 1))
	fi
}

run_v10_python_gate() {
	local gate_id="$1"
	local script_name="$2"
	local json_out="$3"
	shift 3
	local script_path=""
	if ! script_path="$(find_v10_script "${script_name}")"; then
		if [[ "${REQUIRE_V10}" -eq 1 ]]; then
			record_gate "${gate_id}" "REJECT" "Missing required v10 verifier: ${script_name}"
		else
			record_gate "${gate_id}" "NOT_ASSESSED" "v10 verifier not present yet: ${script_name}"
		fi
		return
	fi

	local log_file="${OUT_DIR}/logs/${gate_id,,}.log"
	local cmd=("${PYTHON_BIN}" "${script_path}" "$@")
	local json_stdout_only=0
	if grep -qE -- '--json.*store_true|store_true.*--json' "${script_path}"; then
		cmd+=(--json)
		json_stdout_only=1
	elif grep -q -- '--json' "${script_path}"; then
		cmd+=(--json "${json_out}")
	fi
	if [[ "${STRICT_MODE}" -eq 1 ]] && grep -q -- '--strict' "${script_path}"; then
		cmd+=(--strict)
	fi

	set +e
	"${cmd[@]}" >"${log_file}" 2>&1
	local rc=$?
	set -e
	if [[ "${json_stdout_only}" -eq 1 && -s "${log_file}" ]]; then
		cp "${log_file}" "${json_out}"
	fi
	cat "${log_file}"
	if [[ "${rc}" -eq 0 ]]; then
		record_gate "${gate_id}" "PASS" "script=${script_path}"
	else
		record_gate "${gate_id}" "REJECT" "rc=${rc} log=${log_file}"
	fi
}

run_godot_headless_suite() {
	local gate_id="$1"
	local res_script="$2"
	local log_file="$3"
	shift 3

	set +e
	XDG_DATA_HOME="${TMP_XDG}" timeout 120s \
		"${GODOT_BIN}" --headless --audio-driver Dummy --path "${GAME_DIR}" --script "${res_script}" "$@" \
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
	summary_line="$(grep -E 'passed=[0-9]+|PASS|Results:|3D_CHECK' "${log_file}" | tail -n 1 | tr '\r\n' ' ' || true)"
	record_gate "${gate_id}" "PASS" "${summary_line:-rc=0, 0 errors/leaks}"
}

STRICT_FLAG=()
if [[ "${STRICT_MODE}" -eq 1 ]]; then
	STRICT_FLAG=(--strict)
fi

echo "===================================================================="
echo "Reboot v10 Master QA Gate Runner"
echo "  Repo Root        : ${REPO_ROOT}"
echo "  Game Dir         : ${GAME_DIR}"
echo "  v9 Captures Dir  : ${V9_CAPTURES_DIR}"
echo "  v10 Captures Dir : ${V10_CAPTURES_DIR}"
echo "  Output Dir       : ${OUT_DIR}"
echo "===================================================================="

# ------------------------------------------------------------------------------
# Stage 1: Run ALL 18 Reboot v9 Gates
# ------------------------------------------------------------------------------
V9_REPORT="${OUT_DIR}/v9/all_gates_report.json"
if [[ "${SKIP_V9}" -eq 1 ]]; then
	record_gate "V9_MASTER_18_GATES" "NOT_ASSESSED" "Skipped via --skip-v9"
elif [[ ! -f "${V9_RUNNER}" ]]; then
	record_gate "V9_MASTER_18_GATES" "REJECT" "Missing v9 master runner: ${V9_RUNNER}"
else
	V9_ARGS=(
		--game-dir "${GAME_DIR}"
		--captures-dir "${V9_CAPTURES_DIR}"
		--out-dir "${OUT_DIR}/v9"
		--report "${V9_REPORT}"
	)
	[[ "${STRICT_MODE}" -eq 1 ]] && V9_ARGS+=(--strict)
	[[ "${REQUIRE_CAPTURES}" -eq 1 ]] && V9_ARGS+=(--require-captures)
	[[ "${REQUIRE_GPU_MANIFEST}" -eq 1 ]] && V9_ARGS+=(--require-gpu-manifest)

	V9_LOG="${OUT_DIR}/logs/v9_master_gates.log"
	set +e
	bash "${V9_RUNNER}" "${V9_ARGS[@]}" >"${V9_LOG}" 2>&1
	V9_RC=$?
	set -e
	cat "${V9_LOG}"
	if [[ "${V9_RC}" -eq 0 ]]; then
		V9_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${V9_REPORT}'))['overall_verdict'])")"
		record_gate "V9_MASTER_18_GATES" "${V9_VERDICT}" "report=${V9_REPORT}"
	else
		record_gate "V9_MASTER_18_GATES" "REJECT" "rc=${V9_RC} log=${V9_LOG}"
	fi
fi

# ------------------------------------------------------------------------------
# Stage 2: V10 Static World, 3D GLB, Audio, Voice Coverage & 3-Repo Skills Gates
# ------------------------------------------------------------------------------
run_v10_python_gate "V10_WORLD_DATA" "validate_v10_world.py" "${OUT_DIR}/v10_world.json" --require-all --require-oggs
run_v10_python_gate "V10_GLB_ASSETS" "audit_v10_glbs.py" "${OUT_DIR}/v10_glbs.json" --strict-expected --max-triangles 10000
run_v10_python_gate "V10_AUDIO_ALL" "audit_v10_audio_all.py" "${OUT_DIR}/v10_audio.json"
run_v10_python_gate "V10_VOICE_COVERAGE" "verify_v10_voice_coverage.py" "${OUT_DIR}/v10_voice_coverage.json"
run_v10_python_gate "V10_3REPO_SKILLS" "audit_3repo_skills_v10.py" "${OUT_DIR}/v10_3repo_skills.json"

# ------------------------------------------------------------------------------
# Stage 3: V10 3D Scene Check (.agents/skills/godot-3d-essentials)
# ------------------------------------------------------------------------------
WORKBENCH_SUITE_RAN=0
if [[ ! -f "${SKILL_CHECK_3D}" ]]; then
	record_gate "V10_SKILL_CHECK_3D_SCENE" "REJECT" "Missing skill script: ${SKILL_CHECK_3D}"
elif [[ ! -f "${GAME_DIR}/project.godot" ]]; then
	record_gate "V10_SKILL_CHECK_3D_SCENE" "REJECT" "Missing ${GAME_DIR}/project.godot"
else
	# The v10 workbench renders into its own SubViewport, not the root 2D viewport.
	# The workbench suite verifies its live camera, lights and actual packaged models.
	V10_3D_SCENES=()
	if [[ -d "${GAME_DIR}/scenes/v10" ]]; then
		while IFS= read -r tscn; do
			V10_3D_SCENES+=("${tscn}")
		done < <(find "${GAME_DIR}/scenes/v10" -maxdepth 3 -name '*.tscn' | sort)
	fi

	if [[ "${#V10_3D_SCENES[@]}" -eq 0 ]]; then
		run_godot_headless_suite "V10_WORKBENCH_3D_VIEWPORT" "res://tests/v10/test_v10_all_glbs_and_workbench.gd" "${OUT_DIR}/logs/v10_workbench_3d_viewport.log"
		WORKBENCH_SUITE_RAN=1
	else
		for sc_abs in "${V10_3D_SCENES[@]}"; do
			sc_rel="${sc_abs#${GAME_DIR}/}"
			sc_id="V10_3D_SCENE_$(basename "${sc_rel}" .tscn | tr '[:lower:]-' '[:upper:]_')"
			run_godot_headless_suite "${sc_id}" "${SKILL_CHECK_3D}" "${OUT_DIR}/logs/${sc_id,,}.log" -- "res://${sc_rel}"
		done
	fi
fi

# ------------------------------------------------------------------------------
# Stage 4: All V10 Godot 4.8 Headless Test Suites (game/tests/v10/*.gd)
# ------------------------------------------------------------------------------
REQUIRED_V10_TEST_SUITES=(
	"test_v10_epilogue_and_map.gd"
	"test_v10_audio_and_radio_live.gd"
	"test_v10_all_glbs_and_workbench.gd"
	"test_v10_content_integrity_gd.gd"
)

V10_TESTS=()
if [[ -d "${GAME_DIR}/tests/v10" ]]; then
	while IFS= read -r gd_test; do
		V10_TESTS+=("${gd_test}")
	done < <(find "${GAME_DIR}/tests/v10" -maxdepth 2 -name '*.gd' | sort)
fi

if [[ "${#V10_TESTS[@]}" -eq 0 ]]; then
	if [[ "${REQUIRE_V10}" -eq 1 ]]; then
		record_gate "V10_GODOT_TEST_SUITES" "REJECT" "No test scripts found under ${GAME_DIR}/tests/v10/"
	else
		record_gate "V10_GODOT_TEST_SUITES" "NOT_ASSESSED" "No scripts under game/tests/v10/ yet"
	fi
else
	for test_abs in "${V10_TESTS[@]}"; do
		test_rel="${test_abs#${GAME_DIR}/}"
		if [[ "${test_rel}" == "tests/v10/test_v10_all_glbs_and_workbench.gd" && "${WORKBENCH_SUITE_RAN}" -eq 1 ]]; then
			continue
		fi
		gate_name="V10_TEST_$(basename "${test_rel}" .gd | tr '[:lower:]-' '[:upper:]_')"
		run_godot_headless_suite "${gate_name}" "res://${test_rel}" "${OUT_DIR}/logs/${gate_name,,}.log"
	done
fi

for req_suite in "${REQUIRED_V10_TEST_SUITES[@]}"; do
	if [[ ! -f "${GAME_DIR}/tests/v10/${req_suite}" ]]; then
		req_gate="V10_TEST_$(basename "${req_suite}" .gd | tr '[:lower:]-' '[:upper:]_')"
		if [[ "${REQUIRE_V10}" -eq 1 ]]; then
			record_gate "${req_gate}" "REJECT" "Missing required v10 test suite: game/tests/v10/${req_suite}"
		else
			record_gate "${req_gate}" "NOT_ASSESSED" "v10 test suite not present yet: game/tests/v10/${req_suite}"
		fi
	fi
done

# ------------------------------------------------------------------------------
# Stage 5: V10 24-Frame RTX 3070 Visual Gallery Check (with G4_HUD_OVERLAP)
# ------------------------------------------------------------------------------
V10_PNG_COUNT=0
if [[ -d "${V10_CAPTURES_DIR}" ]]; then
	V10_PNG_COUNT="$(find "${V10_CAPTURES_DIR}" -maxdepth 1 -name '*.png' ! -name 'contact_sheet.png' | wc -l | tr -d ' ')"
fi

if [[ "${V10_PNG_COUNT}" -gt 0 ]]; then
	if [[ "${V10_PNG_COUNT}" -lt 24 ]]; then
		record_gate "V10_GALLERY_24_FRAMES" "REJECT" "Expected >=24 PNGs in ${V10_CAPTURES_DIR}, found ${V10_PNG_COUNT}"
	else
		V10_VIS_ARGS=(
			--dir "${V10_CAPTURES_DIR}"
			--out-sheet "${V10_CAPTURES_DIR}/contact_sheet.png"
			--json "${OUT_DIR}/v10_visual_captures.json"
		)
		[[ "${REQUIRE_GPU_MANIFEST}" -eq 1 ]] && V10_VIS_ARGS+=(--require-gpu-manifest)
		V10_VIS_LOG="${OUT_DIR}/logs/v10_visual_captures.log"
		set +e
		"${PYTHON_BIN}" "${QA_VISUAL}" "${V10_VIS_ARGS[@]}" \
			${STRICT_FLAG[@]+"${STRICT_FLAG[@]}"} \
			>"${V10_VIS_LOG}" 2>&1
		V10_VIS_RC=$?
		set -e
		cat "${V10_VIS_LOG}"
		if [[ "${V10_VIS_RC}" -eq 0 ]]; then
			V10_VIS_VERDICT="$("${PYTHON_BIN}" -c "import json; print(json.load(open('${OUT_DIR}/v10_visual_captures.json'))['verdict'])")"
			record_gate "V10_GALLERY_24_FRAMES" "${V10_VIS_VERDICT}" "frames=${V10_PNG_COUNT} report=${OUT_DIR}/v10_visual_captures.json"
		else
			record_gate "V10_GALLERY_24_FRAMES" "REJECT" "rc=${V10_VIS_RC} log=${V10_VIS_LOG}"
		fi
	fi
else
	if [[ "${REQUIRE_CAPTURES}" -eq 1 || "${REQUIRE_V10}" -eq 1 ]]; then
		record_gate "V10_GALLERY_24_FRAMES" "REJECT" "Missing >=24 PNG captures in ${V10_CAPTURES_DIR}"
	else
		record_gate "V10_GALLERY_24_FRAMES" "NOT_ASSESSED" "No PNG captures yet in ${V10_CAPTURES_DIR}"
	fi
fi

# ------------------------------------------------------------------------------
# Consolidate V9 + V10 JSON Master Report
# ------------------------------------------------------------------------------
FINAL_REPORT_PATH="${REPORT_PATH:-${OUT_DIR}/v10_all_gates_report.json}"
mkdir -p "$(dirname "${FINAL_REPORT_PATH}")"
"${PYTHON_BIN}" - "${REPO_ROOT}" "${RESULTS_TSV}" "${V9_REPORT}" "${FINAL_REPORT_PATH}" "${FAILURES}" <<'PY'
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

repo_root = Path(sys.argv[1])
tsv_path = Path(sys.argv[2])
v9_report_path = Path(sys.argv[3])
out_path = Path(sys.argv[4])
failures = int(sys.argv[5])

v10_gates = []
for line in tsv_path.read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    gid, status, detail = line.split("\t", 2)
    v10_gates.append({"gate_id": gid, "status": status, "detail": detail})

v9_gates = []
if v9_report_path.is_file():
    try:
        v9_data = json.loads(v9_report_path.read_text(encoding="utf-8"))
        v9_gates = v9_data.get("gates", [])
    except Exception:
        pass

try:
    sha = subprocess.check_output(["git", "-C", str(repo_root), "rev-parse", "HEAD"], text=True).strip()
    dirty = bool(subprocess.check_output(["git", "-C", str(repo_root), "status", "--porcelain"], text=True).strip())
except Exception:
    sha, dirty = "unknown", True

statuses = [g["status"] for g in v10_gates] + [g.get("status", "") for g in v9_gates]
if failures > 0 or "REJECT" in statuses:
    overall = "REJECT"
elif "NOT_ASSESSED" in statuses or "PASS_WITH_FIXES" in statuses:
    overall = "PASS_WITH_FIXES"
else:
    overall = "PASS"

report = {
    "schema": "pkson.v10.master_gates_report.v1",
    "overall_verdict": overall,
    "generated_at_utc": datetime.now(timezone.utc).isoformat(),
    "git_head_sha": sha,
    "git_dirty": dirty,
    "failures": failures,
    "v9_gates": v9_gates,
    "v10_gates": v10_gates,
}
out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"\n=== V10 MASTER GATES OVERALL VERDICT: {overall} (v9={len(v9_gates)}, v10={len(v10_gates)}, report={out_path}) ===")
PY

exit "$([[ "${FAILURES}" -eq 0 ]] && echo 0 || echo 1)"
