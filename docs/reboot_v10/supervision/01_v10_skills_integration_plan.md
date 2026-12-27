# v10.0 Skill Integration & Enforcement Plan

**Owner:** SUP-V10-2 — Independent 3-Repo Skill Compliance & Architecture Watchdog  
**Effective:** 2026-12-27  
**Status:** Release gate plan; current repository is **BLOCKED** until every gate below exits `0`  
**Normative inputs:** `docs/reboot_v10/00_STUDIO_100_AGENT_ROSTER.md`, `docs/reboot_v10/product/01_v10_directors_cut_prd.md`, `docs/reboot_v10/product/02_autonomous_interaction_space_prd.md`, `docs/reboot_v10/product/03_guidance_and_subtitle_richness_prd.md`, `docs/reboot_v10/product/04_teammate_cherrypick_spec.md`, `docs/reboot_v10/supervision/00_v10_anti_slacking_rubric.md`
**Audit snapshot:** 2026-12-27T02:17Z
Snapshot counts are diagnostic; the exit-code gates in Section 3 are authoritative.

[VERDICT] `BLOCKED` — the skill/agent inventory is present, but release enforcement is not yet clean.

[FINDINGS]
- `game-designer.md`, `producer.md`, and `qa-lead.md` declare five skills that are not installed in the curated 41-skill set.
- The ship rubric fixes `18/18` GLBs, `10/10` scenes, and `37/37` props, while the current runtime discovers 35 GLBs, has 7 scene PNGs, and has 45 prop PNGs on disk.
- The current v10 tests allow `PASS_WITH_PENDING`; the master gate does not reject pending suites.
- The audio auditor accepts non-SPDX license strings and does not reconcile the AI-disclosure count with the manifests.
- The current gallery manifest reports 24 PNGs but only 11 live v10 shots and 13 fallback/pending shots.

[VERIFIED]
- Installed skills: **41/41**; installed studio agents: **19/19**.
- Source split: `awesome-gamedev-agent-skills` **24**, `godogen` **2**, `Claude-Code-Game-Studios` **15**.
- **40/41** installed skills are byte-identical to their source; `engine-guide` is the intentional Godot-only curation.
- **19/19** installed agents are byte-identical to their `Claude-Code-Game-Studios` source.
- All **8** Python scripts shipped inside the 41 skills compile syntactically.

[NEEDS_DECISION]
- The rubric fixes **18/18** GLBs, the roster still says **16**, and the runtime catalog now dynamically discovers **35+**. This plan enforces **18/18** until the rubric and roster are explicitly amended.
- The five missing agent skill bindings must either be removed from the three agent files (keeps the curated 41-skill lock) or installed (expands the set to 46). Default: remove the stale declarations; do not expand the curated set implicitly.

## 1. Three-Repo Audit

| Source repository | HEAD | Installed skills | Installed agents | Audit result |
| :--- | :--- | ---: | ---: | :--- |
| `awesome-gamedev-agent-skills` | `2edd54a2af7234030770e862b155057df79988be` | 24 | 0 | 24/24 installed skills match source |
| `godogen` | `07eaa1d11e82dc15bfdee1fcda994ec09cb6d965` | 2 | 0 | `asset-gen` exact; `engine-guide` intentionally pruned |
| `Claude-Code-Game-Studios` | `abc0de79d6ceb0b5d7aa693945849b3937afbe6a` | 15 | 19 | 15/15 skills and 19/19 agents match source |

Source URLs: `https://github.com/gamedev-skills/awesome-gamedev-agent-skills`, `https://github.com/htdt/godogen`, `https://github.com/Donchitos/Claude-Code-Game-Studios`.

### 1.1 Skill/Agent Findings

1. **Dangling agent skill bindings.** `game-designer.md` → `balance-check`; `producer.md` → `scope-check`, `estimate`; `qa-lead.md` → `bug-report`, `release-checklist`. All five exist upstream in `Claude-Code-Game-Studios`, but none is in `.agents/skills/`.
2. **Engine-guide curation.** The installed `engine-guide` retains `SKILL.md`, `godot-gdscript.md`, `godot.md`, and `setup.md`; `babylon.md`, `bevy.md`, `html.md`, and `threejs.md` are intentionally absent. The retained prose still discusses other engines; v10 gates must use only its Godot 4.8 rows and `setup.md`.
3. **Cross-skill path ambiguity.** `godot-shaders`, `godot-signals-groups`, `godot-resources`, and `godot-ui-control` mention the project checker without the `../godot-nodes-scenes/` directory prefix. The canonical script is `.agents/skills/godot-nodes-scenes/scripts/check_godot_project.py`; every command in this plan uses the canonical path.
4. **v9 validators are not v10 validators.** `tools/reboot_v9/validate_full_story_graph.py` and `tools/reboot_v9/qa/check_subtitles_and_scripts.py` assume the v9 schema and report false structural failures on v10 data. They must not be used as the v10 release authority.

### 1.2 Normative Denominator Reconciliation

| Asset class | Roster | Ship rubric | Current runtime | Release rule in this plan |
| :--- | ---: | ---: | ---: | :--- |
| Blender GLBs | 16 | **18** | 35 discovered | **18/18** exact runtime files, backed by the asset manifest |
| Scenes | 10 | **10** | 7 PNGs | **10/10** exact `scene_00..scene_09` files |
| Props | 37 | **37** | 45 PNGs | **37/37** exact unique RGBA files |
| WeChat packs | 4 | 4+ | 5 conversation packs | At least 4 conversation packs; runtime exposes the required drawer |
| Radio channels | 4 | 4 | 6 data files | At least 4 unique stations; runtime exposes 4 tuneable stations |

The release denominator is the **runtime directory plus the v10 asset manifest**, never filesystem discovery. Extra runtime files are an asset-audit failure until they are moved out of `game/assets/` or explicitly excluded from the export preset.

## 2. Feature-to-Skill-to-Gate Matrix

| v10 feature | Required observable result | Required skills | Gates |
| :--- | :--- | :--- | :--- |
| 18 Blender GLBs + PBR materials | 18 unique GLBs, Blender source per GLB, PBR metallic-roughness materials, clean Godot import/load/unload | `asset-gen`, `godot-3d-essentials`, `create-game-assets`, `asset-audit` | G2 |
| 3D `SubViewport` keepsake workbench | Real-time 3D view, camera/lights/environment, orbit/zoom/flip/open/combine, persistence, clean teardown | `godot-3d-essentials`, `input-systems`, `godot-ui-control`, `save-systems`, `game-feel`, `camera-systems` | G2, G4, G6, G9 |
| Act IV wax-seal ritual | Select keepsake, paper/text, wax, stamp, cool, save/reload, accessible equivalent input | `asset-gen`, `godot-3d-essentials`, `game-feel`, `input-systems`, `save-systems` | G2, G4, G9 |
| GestureMemoryRibbon | Replays only an actually recorded gesture; neutral morning beat when none; no second story state | `visual-novel`, `godot-ui-control`, `save-systems`, `game-feel` | G4, G9 |
| Free-roam 10 scenes | `scene_00..scene_09`, `>=10` hotspots each, `>=100` total, exactly 3 non-empty tiers each, `>=300` tiers, anchor `y<=0.78` | `dialogue-systems`, `visual-novel`, `godot-ui-control`, `input-systems`, `game-feel` | G1, G4, G9 |
| WeChat drawer | Multi-turn text/voice, typing delay, equal-dignity silent exit, no penalty, focus-safe drawer, family-boundary lock | `dialogue-systems`, `visual-novel`, `godot-ui-control`, `audio-design`, `input-systems`, `save-systems` | G1, G4, G9 |
| Four FM radio stations | Tune/switch/play/return, real OGGs, seven age/Cantonese bands, captions, no forced completion | `dialogue-systems`, `audio-design`, `godot-audio`, `team-audio`, `input-systems`, `godot-ui-control` | G1, G4, G5, G9 |
| Real voices, optional mic, and zero-mic parity | No forced ambient-only mode; real voices remain audible; permitted mic and no-mic paths have equivalent story, choice, tactile, save, and ending outcomes | `audio-design`, `team-audio`, `godot-audio`, `input-systems`, `gate-check` | G4, G5, G6, G10 |
| Hard regression bans | Zero word-card/strikethrough systems, zero tutorial text walls, zero generic therapy copy, zero forced reconciliation under lock, zero HUD overlap, zero floating/duplicate cutouts, zero exit leaks | `gate-check`, `consistency-check`, `test-evidence-review`, `ux-review`, `game-ui-ux` | G1, G4, G6, G9, G10 |
| Diegetic guidance + four-layer text | 22-char subtitles, 36-char inner whispers, 14-char hover labels, top radio strip, no tutorial walls, `G4_HUD_OVERLAP=0` | `godot-ui-control`, `visual-novel`, `localize`, `game-ui-ux`, `ux-review` | G1, G4, G6, G9 |
| 1,000+ narrative units / six routes | Valid UTF-8 JSON, 6 route files, `>=1,000` beats+tiers+turns+segments, no legacy/placeholder/anti-cringe copy | `team-narrative`, `dialogue-systems`, `visual-novel`, `localize` | G1, G4 |
| 10 scenes + 37 unique RGBA props | 10 `1280x720` scene plates, 37 unique transparent RGBA props, no orphan/missing/duplicate assets | `art-bible`, `asset-spec`, `create-game-assets`, `asset-audit` | G3, G9 |
| 250+ real-voice/audio OGGs | `>=250` unique OGGs, zero runtime WAVs, zero silent/clipped, exact CC0-1.0/Apache-2.0 provenance, AI disclosure matches manifests | `team-audio`, `audio-design`, `godot-audio`, `asset-gen` | G5, G6 |
| Warm-paper UI + condensation feathering cherry-picks | Readable pause/choice/journal states, soft condensation wipe, no generic blur, no legacy word-card UI | `ux-design`, `ux-review`, `game-ui-ux`, `shader-programming`, `godot-shaders` | G4, G6, G9 |
| Engine/runtime integration | Import, compile, scene/project check, audio buses, named input actions, no raw key reads, zero leaks | `engine-guide`, `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources`, `input-systems`, `consistency-check` | G6, G10 |
| Performance | Headless CPU/physics frame budget plus live GPU evidence; no silent performance regression | `performance-optimization`, `godot-gdscript`, `godot-shaders` | G7, G9 |
| Offline release | Clean-checkout Linux/Windows/Android exports, PCK smoke, no network permission, checksums verified | `godot-export`, `smoke-check`, `engine-guide`, `test-evidence-review` | G8, G10 |
| 24-frame RTX 3070 Vulkan gallery + 120s demo | 24 distinct live frames, zero fallback/pending shots, zero HUD overlap, 120s clean demo | `test-evidence-review`, `qa-plan`, `smoke-check`, `playtest-report` | G9, G10 |

## 3. Exact Release Gates

Run every command from `/home/dianrobot/pkson`. A gate passes only when the command exits `0`, every output contains no `SCRIPT ERROR`, `ERROR:`, `ObjectDB`/resource/RID leak, and no `PASS_WITH_PENDING`, `NOT ASSESSED`, or equivalent partial state.

### G0 — Three-Repo Skill/Agent Integrity and Cited-Path Check

```bash
python3 - <<'PY'
from pathlib import Path
import hashlib
import re
import subprocess
import sys

root = Path("/home/dianrobot/pkson")
installed = root / ".agents/skills"
repos = {
    "awesome-gamedev-agent-skills": root / ".skills_ref/awesome-gamedev-agent-skills",
    "godogen": root / ".skills_ref/godogen",
    "Claude-Code-Game-Studios": root / ".skills_ref/Claude-Code-Game-Studios",
}
expected_counts = {
    "awesome-gamedev-agent-skills": 24,
    "godogen": 2,
    "Claude-Code-Game-Studios": 15,
}
errors = []

skills = sorted(p for p in installed.glob("*/SKILL.md") if p.is_file())
agents = sorted((root / ".claude/agents").glob("*.md"))
if len(skills) != 41:
    errors.append(f"installed skills: {len(skills)} != 41")
if len(agents) != 19:
    errors.append(f"installed agents: {len(agents)} != 19")

def tree_hash(path: Path) -> str:
    digest = hashlib.sha256()
    for file_path in sorted(p for p in path.rglob("*") if p.is_file()):
        digest.update(file_path.relative_to(path).as_posix().encode())
        digest.update(b"\0")
        digest.update(file_path.read_bytes())
        digest.update(b"\0")
    return digest.hexdigest()

source_by_name = {}
for repo_name, repo in repos.items():
    if not repo.is_dir():
        errors.append(f"missing source repo: {repo}")
        continue
    subprocess.run(
        ["git", "-C", str(repo), "rev-parse", "HEAD"],
        check=True,
        capture_output=True,
        text=True,
    )
    for skill_file in repo.rglob("SKILL.md"):
        if ".git" in skill_file.parts:
            continue
        source_by_name.setdefault(skill_file.parent.name, []).append((repo_name, skill_file.parent))

counts = {key: 0 for key in repos}
curated_diff = []
for skill_file in skills:
    text = skill_file.read_text(encoding="utf-8")
    frontmatter = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not frontmatter:
        errors.append(f"missing frontmatter: {skill_file}")
    elif not re.search(rf"^name:\s*{re.escape(skill_file.parent.name)}\s*$", frontmatter.group(1), re.M):
        errors.append(f"frontmatter name mismatch: {skill_file}")
    matches = source_by_name.get(skill_file.parent.name, [])
    if len(matches) != 1:
        errors.append(f"source match {skill_file.parent.name}: {len(matches)}")
        continue
    repo_name, source = matches[0]
    counts[repo_name] += 1
    if tree_hash(skill_file.parent) != tree_hash(source):
        curated_diff.append(skill_file.parent.name)

if counts != expected_counts:
    errors.append(f"source counts {counts} != {expected_counts}")
if curated_diff != ["engine-guide"]:
    errors.append(f"curated diffs {curated_diff} != [engine-guide]")

ccgs_agents = root / ".skills_ref/Claude-Code-Game-Studios/.claude/agents"
for agent_file in agents:
    text = agent_file.read_text(encoding="utf-8")
    frontmatter = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not frontmatter:
        errors.append(f"missing agent frontmatter: {agent_file}")
        continue
    if not re.search(rf"^name:\s*{re.escape(agent_file.stem)}\s*$", frontmatter.group(1), re.M):
        errors.append(f"agent name mismatch: {agent_file}")
    source_agent = ccgs_agents / agent_file.name
    if not source_agent.is_file() or agent_file.read_bytes() != source_agent.read_bytes():
        errors.append(f"agent source mismatch: {agent_file}")
    skill_refs = re.search(r"^skills:\s*\[([^\]]*)\]", frontmatter.group(1), re.M)
    if skill_refs:
        for ref in [item.strip() for item in skill_refs.group(1).split(",") if item.strip()]:
            if not (installed / ref / "SKILL.md").is_file():
                errors.append(f"dangling agent skill ref: {agent_file.name} -> {ref}")

required_scripts = [
    ".agents/skills/create-game-assets/scripts/asset_report.py",
    ".agents/skills/create-game-assets/scripts/build_preview_sheet.py",
    ".agents/skills/godot-3d-essentials/assets/check_3d_scene.gd",
    ".agents/skills/godot-audio/assets/check_audio_buses.gd",
    ".agents/skills/godot-gdscript/assets/check_scripts_compile.gd",
    ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py",
    ".agents/skills/performance-optimization/assets/frame_stats.gd",
    "tools/v10/validate_v10_world.py",
    "tools/v10/audit_v10_glbs.py",
    "tools/v10/audit_v10_audio_all.py",
    "tools/v10/run_v10_master_gates.sh",
    "tools/reboot_v9/validate_full_story_graph.py",
    "tools/reboot_v9/qa/check_subtitles_and_scripts.py",
    "tools/reboot_v9/qa/check_visual_captures.py",
    "game/scripts/v10/v10_prop_workbench_catalog.gd",
    "game/tests/test_audio_and_zero_mic.gd",
    "game/tests/unit/test_ui_accessibility_matrix.gd",
    "game/tests/v10/test_free_roam_and_guidance.gd",
    "game/tests/v10/test_glb_models_3d.gd",
    "game/tests/v10/test_keepsake_3d_workbench.gd",
    "game/tests/v10/test_v10_all_glbs_and_workbench.gd",
    "game/tests/v10/test_v10_audio_and_radio_live.gd",
    "game/tests/v10/test_v10_content_integrity_gd.gd",
    "game/tests/v10/test_v10_epilogue_and_map.gd",
    "game/tests/v10/test_v10_scene_registry.gd",
    "game/tests/v10/test_wechat_phone_and_radio.gd",
]
for rel_path in required_scripts:
    if not (root / rel_path).is_file():
        errors.append(f"missing cited script: {rel_path}")

for py_file in sorted(installed.rglob("*.py")):
    compile(py_file.read_text(encoding="utf-8"), str(py_file), "exec")

if errors:
    print("\n".join("FAIL: " + error for error in errors))
    sys.exit(1)
print(
    "PASS skills=41/41 agents=19/19 sources=24/2/15 "
    "exact=40 curated=engine-guide dangling_refs=0 scripts=%d/%d"
    % (len(required_scripts), len(required_scripts))
)
PY
```

**Current audit:** exits `1` for the five dangling agent skill refs. Fix the refs before treating G0 as green.

### G1 — World Data, Narrative Units, and Copy Contract

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
python3 tools/v10/validate_v10_world.py \
  --require-all --require-oggs \
  --json build/v10/qa/v10_world.json
python3 - <<'PY'
from pathlib import Path
import json
import sys

root = Path("/home/dianrobot/pkson")
report = json.loads((root / "build/v10/qa/v10_world.json").read_text(encoding="utf-8"))
census = report["census"]
units = (
    census["beats_total"]
    + census["hotspot_tiers_total"]
    + census["phone_turns_total"]
    + census["radio_segments_total"]
)
if units < 1000:
    raise SystemExit(f"FAIL: authored units {units} < 1000")

errors = []

def walk(node, where):
    if isinstance(node, dict):
        for key, value in node.items():
            child = f"{where}.{key}"
            if key in ("choices", "optional_choices") and isinstance(value, list):
                for index, choice in enumerate(value):
                    if not isinstance(choice, dict):
                        continue
                    for label_key in ("label", "label_text"):
                        text = choice.get(label_key)
                        if isinstance(text, str) and text.strip():
                            length = len(text.strip())
                            if not 3 <= length <= 8:
                                errors.append(f"{child}[{index}].{label_key}: {length} chars: {text!r}")
            walk(value, child)
    elif isinstance(node, list):
        for index, value in enumerate(node):
            walk(value, f"{where}[{index}]")

for data_dir in (root / "game/data/story", root / "game/data/v10"):
    for json_file in sorted(data_dir.rglob("*.json")):
        try:
            payload = json.loads(json_file.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"{json_file.relative_to(root)}: {exc}")
            continue
        walk(payload, str(json_file.relative_to(root)))

if errors:
    print("\n".join("FAIL: " + error for error in errors[:80]))
    sys.exit(1)
print(
    f"PASS units={units} beats={census['beats_total']} tiers={census['hotspot_tiers_total']} "
    f"turns={census['phone_turns_total']} segments={census['radio_segments_total']} "
    "subtitles<=22 choices=3..8 legacy=0"
)
PY
```

The second Python block deliberately overrides the validator's `嗯` allowlist. The ship rubric has no one-character exception.

**Current audit:** `tools/v10/validate_v10_world.py` exits `1` with seven blockers (five subtitles over 22 characters and two locked-boundary copy leaks). The strict choice scan also catches the v9 `嗯` label in `beats_act3.json`.

### G2 — 18 GLBs, PBR Materials, Blender Provenance, and 3D Scene Check

Required data contract: `game/data/v10/assets_manifest.json` must be the single authoritative manifest. It must list exactly 18 `glbs`, 10 `scenes`, and 37 `props`; every GLB entry must carry `path` and `blender_source`. The manifest does not exist yet.

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
test -f game/data/v10/assets_manifest.json
mapfile -t GLBS < <(find game/assets/models/v10 -maxdepth 1 -type f -name '*.glb' | sort)
test "${#GLBS[@]}" -eq 18
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
python3 - "$TMP" "${GLBS[@]}" <<'PY'
from pathlib import Path
import json
import shutil
import sys

root = Path("/home/dianrobot/pkson")
tmp = Path(sys.argv[1])
disk_glbs = {Path(item).resolve() for item in sys.argv[2:]}
manifest = json.loads((root / "game/data/v10/assets_manifest.json").read_text(encoding="utf-8"))
entries = manifest.get("glbs", [])
if len(entries) != 18:
    raise SystemExit(f"FAIL: manifest glbs={len(entries)} != 18")
manifest_paths = set()
for entry in entries:
    raw = entry.get("path", "")
    if not isinstance(raw, str) or not raw.startswith("res://assets/models/v10/") or not raw.endswith(".glb"):
        raise SystemExit(f"FAIL: invalid GLB manifest path: {raw!r}")
    path = root / "game" / raw.removeprefix("res://")
    manifest_paths.add(path.resolve())
    if not path.is_file():
        raise SystemExit(f"FAIL: missing GLB: {raw}")
    blender_source = root / str(entry.get("blender_source", ""))
    if not blender_source.is_file():
        raise SystemExit(f"FAIL: missing Blender source for {raw}: {blender_source}")
    if "export_scene.gltf" not in blender_source.read_text(encoding="utf-8"):
        raise SystemExit(f"FAIL: Blender source has no glTF export: {blender_source}")
    shutil.copy2(path, tmp / path.name)
if manifest_paths != disk_glbs:
    raise SystemExit(
        f"FAIL: runtime GLBs != manifest; extra={sorted(p.name for p in disk_glbs - manifest_paths)} "
        f"missing={sorted(p.name for p in manifest_paths - disk_glbs)}"
    )
print("PASS manifest_glbs=18/18 blender_sources=18/18 runtime_glbs=18/18")
PY
python3 tools/v10/audit_v10_glbs.py \
  --models-dir "$TMP" --expected-count 18 --strict-expected \
  --json > build/v10/qa/v10_glbs_manifest18.json
python3 - "$TMP" <<'PY'
from pathlib import Path
import json
import struct
import sys

errors = []
for path in sorted(Path(sys.argv[1]).glob("*.glb")):
    raw = path.read_bytes()
    if len(raw) < 20:
        errors.append(f"{path.name}: truncated GLB")
        continue
    magic, version, total_length = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF" or version != 2 or total_length != len(raw):
        errors.append(f"{path.name}: invalid GLB header")
        continue
    chunk_length, chunk_type = struct.unpack_from("<II", raw, 12)
    if chunk_type != 0x4E4F534A:
        errors.append(f"{path.name}: first chunk is not JSON")
        continue
    gltf = json.loads(raw[20:20 + chunk_length].decode("utf-8").rstrip("\0 "))
    materials = gltf.get("materials") or []
    if not materials:
        errors.append(f"{path.name}: 0 materials")
        continue
    for index, material in enumerate(materials):
        if "KHR_materials_unlit" in (material.get("extensions") or {}):
            errors.append(f"{path.name}: material[{index}] is unlit")
        pbr = material.get("pbrMetallicRoughness")
        if not isinstance(pbr, dict):
            errors.append(f"{path.name}: material[{index}] has no pbrMetallicRoughness")
            continue
        if "baseColorFactor" not in pbr and "baseColorTexture" not in pbr:
            errors.append(f"{path.name}: material[{index}] has no authored base color")
        if "roughnessFactor" not in pbr and "metallicRoughnessTexture" not in pbr:
            errors.append(f"{path.name}: material[{index}] has no authored roughness")
        if "metallicFactor" not in pbr and "metallicRoughnessTexture" not in pbr:
            errors.append(f"{path.name}: material[{index}] has no authored metallic response")
if errors:
    print("\n".join("FAIL: " + error for error in errors))
    sys.exit(1)
print("PASS pbr_materials=18/18 unlit=0")
PY
timeout 120 godot --headless --path game --import > build/v10/qa/import_3d.log 2>&1
V10_GLB_TEST_DIR="$TMP" V10_GLB_STRICT=1 timeout 180 godot --headless --path game \
  --script res://tests/v10/test_glb_models_3d.gd \
  > build/v10/qa/test_glb_manifest18.log 2>&1
if grep -Eq '"verdict"[[:space:]]*:[[:space:]]*"PASS_WITH_PENDING"|"models_pending"[[:space:]]*:[[:space:]]*[1-9]' \
    build/v10/qa/test_glb_manifest18.log; then
  echo "FAIL: GLB suite reported pending models" >&2
  exit 1
fi
mapfile -t SCENES3D < <(find game/scenes/v10 -maxdepth 3 -type f -name '*.tscn' | sort)
test "${#SCENES3D[@]}" -ge 1
for scene_path in "${SCENES3D[@]}"; do
  scene_res="res://${scene_path#game/}"
  timeout 120 godot --headless --path game \
    --script /home/dianrobot/pkson/.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd \
    -- "$scene_res" \
    > "build/v10/qa/check_3d_$(basename "$scene_path" .tscn).log" 2>&1
done
```

**Critical trap:** `.agents/skills/godot-3d-essentials/assets/check_3d_scene.gd` calls `root.get_camera_3d()` on the passed scene. A camera that exists only inside a `SubViewport` is not the root viewport camera. Ship at least one loadable `game/scenes/v10/*.tscn` 3D-content scene (with a current `Camera3D`, visible `Light3D`, and `WorldEnvironment`) for this gate; the workbench host alone will not satisfy it.

**Current audit:** 35 GLBs exist, not 18; no `game/scenes/v10/*.tscn` exists; the PBR scan reports missing authored base-color/roughness fields in `folded_umbrella_3d.glb`.

### G3 — 10 Scenes, 37 Unique RGBA Props, and Asset Audit

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
test -f game/data/v10/assets_manifest.json
mapfile -t SCENES < <(find game/assets/scenes -maxdepth 1 -type f -name 'scene_*.png' | sort)
test "${#SCENES[@]}" -eq 10
mapfile -t PROPS < <(find game/assets/props -type f -name '*.png' | sort)
test "${#PROPS[@]}" -eq 37
python3 - <<'PY'
from pathlib import Path
import json
import re
import sys

root = Path("/home/dianrobot/pkson")
manifest = json.loads((root / "game/data/v10/assets_manifest.json").read_text(encoding="utf-8"))
errors = []

def manifest_paths(key, prefix, count, suffix):
    entries = manifest.get(key, [])
    if len(entries) != count:
        errors.append(f"manifest {key}={len(entries)} != {count}")
    paths = set()
    for entry in entries:
        raw = entry.get("path", "")
        if not isinstance(raw, str) or not raw.startswith(prefix) or not raw.endswith(suffix):
            errors.append(f"invalid {key} manifest path: {raw!r}")
            continue
        paths.add((root / "game" / raw.removeprefix("res://")).resolve())
    if len(paths) != count:
        errors.append(f"manifest {key} unique paths={len(paths)} != {count}")
    return paths

scene_manifest = manifest_paths("scenes", "res://assets/scenes/", 10, ".png")
prop_manifest = manifest_paths("props", "res://assets/props/", 37, ".png")
scene_disk = {p.resolve() for p in (root / "game/assets/scenes").glob("scene_*.png")}
prop_disk = {p.resolve() for p in (root / "game/assets/props").rglob("*.png")}
if scene_manifest != scene_disk:
    errors.append(f"scene disk/manifest mismatch: extra={sorted(p.name for p in scene_disk - scene_manifest)} missing={sorted(p.name for p in scene_manifest - scene_disk)}")
if prop_manifest != prop_disk:
    errors.append(f"prop disk/manifest mismatch: extra={sorted(p.name for p in prop_disk - prop_manifest)} missing={sorted(p.name for p in prop_manifest - prop_disk)}")
for path in sorted(scene_manifest | prop_manifest):
    if not path.is_file():
        errors.append(f"manifest asset missing on disk: {path.relative_to(root)}")

scene_map = json.loads((root / "game/data/v10/explore/v10_scene_transitions_and_map.json").read_text(encoding="utf-8"))
scene_ids = {str(item.get("scene_id", "")) for item in scene_map.get("scenes", []) if isinstance(item, dict)}
if len(scene_ids) != 10:
    errors.append(f"scene map scene_ids={len(scene_ids)} != 10")
for scene_id in sorted(scene_ids):
    if not (root / "game/assets/scenes" / f"{scene_id}.png").is_file():
        errors.append(f"scene map has no scene plate: {scene_id}")

ref_re = re.compile(r"res://assets/(?:scenes|props)/[A-Za-z0-9_./-]+\.png")
for base in (root / "game/data/v10", root / "game/scripts", root / "game/scenes"):
    for file_path in sorted(p for p in base.rglob("*") if p.is_file() and p.suffix in {".json", ".gd", ".tscn"}):
        text = file_path.read_text(encoding="utf-8", errors="ignore")
        for raw in sorted(set(ref_re.findall(text))):
            if not (root / "game" / raw.removeprefix("res://")).is_file():
                errors.append(f"missing literal asset ref {raw} in {file_path.relative_to(root)}")

for path in sorted(scene_manifest):
    if not re.fullmatch(r"scene_\d\d_[a-z0-9_]+\.png", path.name):
        errors.append(f"bad scene filename: {path.name}")
for path in sorted(prop_manifest):
    if not re.fullmatch(r"prop_[a-z0-9_]+\.png", path.name):
        errors.append(f"bad prop filename: {path.name}")

if errors:
    print("\n".join("FAIL: " + error for error in errors))
    sys.exit(1)
print("PASS scenes=10/10 props=37/37 unique refs=0_missing")
PY
python3 .agents/skills/create-game-assets/scripts/asset_report.py \
  "${SCENES[@]}" --expect-size 1280x720 --json \
  > build/v10/qa/asset_report_scenes.json
python3 .agents/skills/create-game-assets/scripts/asset_report.py \
  "${PROPS[@]}" --require-alpha --json \
  > build/v10/qa/asset_report_props.json
python3 .agents/skills/create-game-assets/scripts/build_preview_sheet.py \
  "${PROPS[@]}" --out build/v10/qa/props_contact_sheet.png \
  --columns 8 --cell-size 128 > build/v10/qa/props_contact_sheet.log
```

**Current audit:** 7 scene PNGs exist, not 10; 45 prop PNGs exist, not 37; the manifest is absent.

### G4 — v10 Runtime Suites and No-Pending Guard

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa/logs
TMP_XDG="$(mktemp -d)"
trap 'rm -rf "$TMP_XDG"' EXIT
shopt -s nullglob
tests=(game/tests/v10/*.gd)
test "${#tests[@]}" -ge 1
for test_path in "${tests[@]}"; do
  test_name="$(basename "$test_path" .gd)"
  log_path="build/v10/qa/logs/${test_name}.log"
  XDG_DATA_HOME="$TMP_XDG" timeout 180 godot --headless --audio-driver Dummy \
    --path game --script "res://${test_path#game/}" > "$log_path" 2>&1
  if grep -Eq 'SCRIPT ERROR|Parse Error:|Compile Error:|ObjectDB instances (were )?leaked at exit|resources still in use at exit|RID allocations of type .* were leaked|^[[:space:]]*ERROR:' "$log_path"; then
    echo "FAIL: $test_name emitted an error or leak; see $log_path" >&2
    exit 1
  fi
done
python3 - <<'PY'
from pathlib import Path
import re
import sys

bad = []
patterns = [
    r'"verdict"\s*:\s*"FAIL"',
    r'"verdict"\s*:\s*"PASS_WITH_FIXES"',
    r'"verdict"\s*:\s*"PASS_WITH_PENDING"',
    r'"modules_pending"\s*:\s*[1-9]',
    r'"pending_count"\s*:\s*[1-9]',
    r'"pending_checks"\s*:\s*[1-9]',
    r'"models_pending"\s*:\s*[1-9]',
    r'"status"\s*:\s*"(?:PENDING|PARTIAL_PENDING)"',
]
for log_path in sorted(Path("build/v10/qa/logs").glob("*.log")):
    text = log_path.read_text(encoding="utf-8", errors="ignore")
    if any(re.search(pattern, text) for pattern in patterns):
        bad.append(log_path.name)
if bad:
    print("FAIL: pending runtime suites: " + ", ".join(bad))
    sys.exit(1)
print("PASS v10_runtime_suites=all_pass pending=0 leaks=0")
PY
```

**Current audit:** not all v10 suites pass yet. The last local snapshot still had failing suites (including `test_free_roam_and_guidance` and `test_wechat_phone_and_radio`); re-run G4 for the authoritative current set.

### G5 — Audio, Voice, Provenance, and Radio Contract

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
python3 tools/v10/audit_v10_audio_all.py \
  --require-all-v10 --min-per-age-group 5 \
  --json build/v10/qa/v10_audio.json
python3 - <<'PY'
from pathlib import Path
import json
import sys

root = Path("/home/dianrobot/pkson")
manifest_paths = [
    root / "game/data/audio/voice_manifest.json",
    root / "game/data/audio/hero_lines_manifest.json",
    root / "game/data/audio/foley_bgm_manifest.json",
    root / "game/data/audio/v10_radio_voice_manifest.json",
    root / "game/data/audio/v10_hero_lines_manifest.json",
    root / "game/data/audio/v10_foley_manifest.json",
]
rows = []

def walk(node):
    if isinstance(node, dict):
        if any(isinstance(node.get(key), str) and node[key].endswith(".ogg")
               for key in ("res_path", "ogg_path", "rel_path")):
            rows.append(node)
        for value in node.values():
            walk(value)
    elif isinstance(node, list):
        for value in node:
            walk(value)

for manifest_path in manifest_paths:
    walk(json.loads(manifest_path.read_text(encoding="utf-8")))

unique_paths = {
    next(str(row[key]) for key in ("res_path", "ogg_path", "rel_path")
         if isinstance(row.get(key), str) and row[key].endswith(".ogg"))
    for row in rows
}
if len(unique_paths) < 250:
    raise SystemExit(f"FAIL: packaged OGG rows {len(unique_paths)} < 250")
if list((root / "game").rglob("*.wav")):
    raise SystemExit("FAIL: raw WAV file found under game/")

bad_license = []
for row in rows:
    license_value = row.get("license") or row.get("source_license")
    if license_value not in {"CC0-1.0", "Apache-2.0"}:
        bad_license.append(
            f"{row.get('cue_id') or row.get('id') or row.get('segment_id') or '<row>'}: {license_value!r}"
        )
if bad_license:
    print("FAIL: non-exact SPDX licenses: " + "; ".join(bad_license[:20]))
    sys.exit(1)

ai_rows = [
    row for row in rows
    if any(token in str(row.get("source_type", "")).lower() for token in ("tts", "ai"))
]
disclosure = (root / "game/AI_DISCLOSURE.md").read_text(encoding="utf-8")
if "F5-TTS" not in disclosure or str(len(ai_rows)) not in disclosure:
    raise SystemExit(
        f"FAIL: AI_DISCLOSURE.md does not reconcile F5-TTS/AI count {len(ai_rows)}"
    )
print(f"PASS oggs={len(unique_paths)} wavs=0 exact_spdx=100% ai_disclosed={len(ai_rows)}")
PY
timeout 120 godot --headless --path game \
  --script /home/dianrobot/pkson/.agents/skills/godot-audio/assets/check_audio_buses.gd \
  > build/v10/qa/audio_buses.log 2>&1
```

**Current audit:** `tools/v10/audit_v10_audio_all.py` passes 325/325 decoded OGGs with zero WAV/silent/clipped files and 7/7 age groups, but the exact-SPDX supplement fails 281/325 rows and the AI-disclosure count is 62 in the manifests versus 26 in `AI_DISCLOSURE.md`.

### G6 — Engine, UI, Input, and Static Integration

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
timeout 120 godot --headless --path game --import > build/v10/qa/import.log 2>&1
python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py \
  game --strict --json > build/v10/qa/project_check.json
timeout 120 godot --headless --path game \
  --script /home/dianrobot/pkson/.agents/skills/godot-gdscript/assets/check_scripts_compile.gd \
  > build/v10/qa/compile.log 2>&1
timeout 120 godot --headless --path game \
  --script /home/dianrobot/pkson/.agents/skills/godot-audio/assets/check_audio_buses.gd \
  > build/v10/qa/audio_buses.log 2>&1
python3 - <<'PY'
from pathlib import Path
import re
import sys

root = Path("/home/dianrobot/pkson")
errors = []
forbidden = re.compile(r"FusionWordCard|FusionActDirector|WordBoard")
raw_keys = re.compile(
    r"Input\.is_(?:physical_)?key_pressed|"
    r"InputEventKey[^\n]*(?:keycode|physical_keycode)|"
    r"key_ev\.(?:keycode|physical_keycode)|"
    r"\bKEY_(?:A|D|W|S|R|Q|E|N|P|LEFT|RIGHT|UP|DOWN|EQUAL|MINUS|"
    r"KP_ADD|KP_SUBTRACT|BRACKETLEFT|BRACKETRIGHT|[1-9])\b"
)
for base in (root / "game/scripts", root / "game/scenes"):
    for file_path in sorted(p for p in base.rglob("*") if p.is_file() and p.suffix in {".gd", ".tscn"}):
        text = file_path.read_text(encoding="utf-8", errors="ignore")
        if forbidden.search(text):
            errors.append(f"forbidden legacy symbol in {file_path.relative_to(root)}")
        for line_no, line in enumerate(text.splitlines(), 1):
            if raw_keys.search(line):
                errors.append(f"raw key read at {file_path.relative_to(root)}:{line_no}")

project_text = (root / "game/project.godot").read_text(encoding="utf-8")
input_section = re.search(r"^\[input\]\s*\n(.*?)(?=^\[|\Z)", project_text, re.M | re.S)
if not input_section:
    errors.append("project.godot has no [input] section")
else:
    parts = re.split(r"(?m)^([A-Za-z0-9_]+)=\{\s*$", input_section.group(1))
    for index in range(1, len(parts), 2):
        action = parts[index]
        body = parts[index + 1]
        if action.startswith("ui_"):
            continue
        if "InputEventKey" not in body and "InputEventMouseButton" not in body:
            errors.append(f"input action {action} has no keyboard/mouse binding")
        if "InputEventJoypadButton" not in body and "InputEventJoypadMotion" not in body:
            errors.append(f"input action {action} has no gamepad binding")

if errors:
    print("\n".join("FAIL: " + error for error in errors[:80]))
    sys.exit(1)
print("PASS project_check=clean compile=clean buses=clean raw_key_reads=0 input_actions=bound")
PY
```

**Current audit:** the raw-key scan finds direct `Input.is_key_pressed` and `KEY_*` handling in the v10 workbench and radio panel; `game/tests/v10/test_v10_scene_registry.gd` also has a parse error for the missing `V10SceneExtensionRegistry` class.

### G7 — Performance Budget

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
timeout 240 godot --headless --fixed-fps 60 --path game \
  --script /home/dianrobot/pkson/.agents/skills/performance-optimization/assets/frame_stats.gd \
  -- res://scenes/main.tscn 600 33.3 \
  > build/v10/qa/frame_stats.log 2>&1
```

The command exits `1` when p95 exceeds `33.3 ms` (30 FPS floor). It measures CPU/script/physics headless work only; GPU/VRAM/first-use shader hitches are proven by G9, not by this command.

**Current audit:** the current main-scene headless run is well under budget (`p95=0.404 ms`), but it is not evidence for the v10 3D workbench or live GPU frame pacing.

### G8 — Clean Offline Exports, PCK Smoke, and Checksums

Run only at the frozen release commit with a clean working tree. This command creates a clean archive of `HEAD`, so untracked v10 work is correctly rejected.

```bash
set -euo pipefail
cd /home/dianrobot/pkson
test -z "$(git status --porcelain)"
export JAVA_HOME="${JAVA_HOME:-$HOME/.local/share/jdk-17}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"
OUT="$PWD/build/v10/release"
rm -rf "$OUT"
mkdir -p "$OUT/linux" "$OUT/windows" "$OUT/android" "$OUT/evidence"

build_platform() {
  local key="$1"
  local preset="$2"
  local artifact="$3"
  local tmp
  tmp="$(mktemp -d /tmp/pkson_v10_clean.XXXXXX)"
  git archive --format=tar HEAD game | tar -x -C "$tmp"
  timeout 180 godot --headless --path "$tmp/game" --import > "$OUT/$key/import.log" 2>&1
  timeout 900 godot --headless --path "$tmp/game" --export-release "$preset" \
    "$OUT/$key/$artifact" > "$OUT/$key/export.log" 2>&1
  if [[ "$key" == "linux" ]]; then
    timeout 300 godot --headless --path "$tmp/game" --export-pack Linux \
      "$OUT/linux/game.pck" > "$OUT/linux/pack.log" 2>&1
    timeout 300 godot --headless --main-pack "$OUT/linux/game.pck" --quit-after 300 \
      > "$OUT/linux/pck_smoke.log" 2>&1
    timeout 300 "$OUT/linux/$artifact" --headless --quit-after 300 \
      > "$OUT/linux/binary_smoke.log" 2>&1
  fi
  rm -rf "$tmp"
}

build_platform linux Linux SaveSomeForTomorrow.x86_64
build_platform windows "Windows Desktop" SaveSomeForTomorrow.exe
build_platform android Android SaveSomeForTomorrow.apk

if grep -REn 'SCRIPT ERROR|Parse Error:|Compile Error:|^[[:space:]]*ERROR:|ObjectDB instances (were )?leaked at exit|resources still in use at exit|RID allocations of type .* were leaked' \
    "$OUT/linux" "$OUT/windows" "$OUT/android"; then
  echo "FAIL: export smoke logs contain errors or leaks" >&2
  exit 1
fi

for dir_name in linux windows android; do
  cp game/AI_DISCLOSURE.md game/ASSETS_LICENSES.md game/LICENSE "$OUT/$dir_name/"
  (
    cd "$OUT/$dir_name"
    find . -type f ! -name SHA256SUMS.txt -printf '%P\n' | LC_ALL=C sort \
      | xargs -d '\n' sha256sum > SHA256SUMS.txt
    sha256sum -c SHA256SUMS.txt >/dev/null
  )
done

AAPT2="$(find "$ANDROID_HOME/build-tools" -type f -name aapt2 | sort -V | tail -n 1)"
APKSIGNER="$(find "$ANDROID_HOME/build-tools" -type f -name apksigner | sort -V | tail -n 1)"
! "$AAPT2" dump permissions "$OUT/android/SaveSomeForTomorrow.apk" \
  | grep -q 'android.permission.INTERNET'
"$APKSIGNER" verify --verbose "$OUT/android/SaveSomeForTomorrow.apk" >/dev/null
```

Target-runner evidence must also exist before G8 is accepted:

```bash
test -s build/v10/evidence/windows_smoke.log
test -s build/v10/evidence/android_smoke.log
grep -q 'EXIT=0' build/v10/evidence/windows_smoke.log
grep -q 'EXIT=0' build/v10/evidence/android_smoke.log
```

On the Windows runner, produce `windows_smoke.log` by running `SaveSomeForTomorrow.exe --headless --quit-after 300` and appending `EXIT=$?`. On an Android arm64 device/emulator, install the APK, launch `com.pkson.savesomefortomorrow`, verify the process stays alive, exit cleanly, and record `EXIT=0` in `android_smoke.log`. A missing target log is `FAIL — UNPROVEN`.

**Current audit:** no v10 release artifacts or target evidence logs exist.

### G9 — 24 Live RTX 3070 Vulkan Frames and 120s Demo

```bash
set -euo pipefail
cd /home/dianrobot/pkson
mkdir -p build/v10/qa
python3 tools/reboot_v9/qa/check_visual_captures.py \
  --dir build/v10/gallery \
  --out-sheet build/v10/gallery/contact_sheet.png \
  --json build/v10/qa/v10_visual_captures.json \
  --dark-max 0.0 --oversat-max 0.01 \
  --require-gpu-manifest --no-progression --strict
python3 - <<'PY'
from pathlib import Path
import hashlib
import json
import subprocess
import sys
from PIL import Image

root = Path("/home/dianrobot/pkson")
gallery = root / "build/v10/gallery"
manifest = json.loads((gallery / "gallery_manifest.json").read_text(encoding="utf-8"))
gpu = json.loads((gallery / "gpu_capture_manifest.json").read_text(encoding="utf-8"))
layout = json.loads((gallery / "ui_layout_dump.json").read_text(encoding="utf-8"))
frames = layout.get("frames") if isinstance(layout.get("frames"), dict) else layout
errors = []

pngs = sorted(p for p in gallery.glob("*.png") if p.name != "contact_sheet.png")
if len(pngs) < 24:
    errors.append(f"gallery PNGs={len(pngs)} < 24")
if int(manifest.get("captured_count", 0)) < 24:
    errors.append(f"manifest captured_count={manifest.get('captured_count')} < 24")
if int(manifest.get("live_v10_shots", 0)) < 24:
    errors.append(f"live_v10_shots={manifest.get('live_v10_shots')} < 24")
if int(manifest.get("fallback_pending_shots", 0)) != 0:
    errors.append(f"fallback_pending_shots={manifest.get('fallback_pending_shots')} != 0")
if int(manifest.get("pending_artifacts_count", 0)) != 0:
    errors.append(f"pending_artifacts_count={manifest.get('pending_artifacts_count')} != 0")
for shot in manifest.get("shots", []):
    if shot.get("v10_status") != "live":
        errors.append(f"non-live shot: {shot.get('id')} status={shot.get('v10_status')}")

adapter = str(gpu.get("adapter", ""))
vendor = str(gpu.get("vendor", ""))
display_server = str(gpu.get("display_server", ""))
renderer = str(gpu.get("renderer", ""))
if "RTX 3070" not in adapter:
    errors.append(f"adapter is not RTX 3070: {adapter!r}")
if "NVIDIA" not in vendor and "NVIDIA" not in adapter:
    errors.append(f"NVIDIA vendor not proven: {vendor!r}")
if display_server.lower() == "headless":
    errors.append("headless capture is forbidden")
if "vulkan" not in renderer.lower():
    errors.append(f"Vulkan renderer string missing from GPU manifest: {renderer!r}")

hashes = {}
for png in pngs:
    digest = hashlib.sha256(png.read_bytes()).hexdigest()
    hashes.setdefault(digest, []).append(png.name)
    with Image.open(png) as image:
        if image.size != (1280, 720):
            errors.append(f"{png.name}: size={image.size} != (1280,720)")
for digest, names in hashes.items():
    if len(names) > 1:
        errors.append(f"duplicate frame hash: {names}")

for png in pngs:
    entry = frames.get(png.name) or frames.get(png.stem)
    if not isinstance(entry, dict) or not isinstance(entry.get("hud_rects"), list):
        errors.append(f"missing ui_layout_dump entry for {png.name}")
        continue
    rects = entry["hud_rects"]
    for index, left in enumerate(rects):
        for right in rects[index + 1:]:
            x_overlap = max(0.0, min(left["x"] + left["w"], right["x"] + right["w"]) - max(left["x"], right["x"]))
            y_overlap = max(0.0, min(left["y"] + left["h"], right["y"] + right["h"]) - max(left["y"], right["y"]))
            if x_overlap * y_overlap > 0.0:
                errors.append(f"{png.name}: HUD overlap {left.get('node')} x {right.get('node')} = {x_overlap * y_overlap:.2f}px^2")

demo = root / "build/v10/demo.mp4"
if not demo.is_file():
    errors.append("missing build/v10/demo.mp4")
else:
    duration = float(subprocess.check_output(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "default=nw=1:nk=1", str(demo)],
        text=True,
    ).strip())
    if duration < 120.0:
        errors.append(f"demo duration {duration:.3f}s < 120.0s")
    subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(demo), "-f", "null", "-"],
        check=True,
    )

if errors:
    print("\n".join("FAIL: " + error for error in errors[:80]))
    sys.exit(1)
print("PASS frames=24/24 live=24/24 rtx3070=Vulkan hud_overlap=0 demo>=120s")
PY
```

**Current audit:** 24 PNGs exist, but `gallery_manifest.json` reports `live_v10_shots=11` and `fallback_pending_shots=13`; `gpu_capture_manifest.json` has no explicit Vulkan renderer string; no demo video exists.

### G10 — Aggregate Master Gate and Final Verdict

```bash
set -euo pipefail
cd /home/dianrobot/pkson
bash tools/v10/run_v10_master_gates.sh \
  --strict --require-v10 --require-captures --require-gpu-manifest
python3 - <<'PY'
from pathlib import Path
import json

report = json.loads(Path("build/v10/qa/v10_all_gates_report.json").read_text(encoding="utf-8"))
if report.get("overall_verdict") != "PASS":
    raise SystemExit(f"FAIL: master verdict={report.get('overall_verdict')}")
if report.get("git_dirty") is not False:
    raise SystemExit("FAIL: evidence was generated from a dirty working tree")
print("PASS master_verdict=PASS git_dirty=false")
PY
```

G10 is the aggregate smoke gate, **not** a substitute for G1/G2/G3/G5/G9. Its default v10 subcommands do not pass `--require-all`, `--expected-count 18`, `--require-all-v10`, or a pending-state guard. Run the strict gates first, then G10.

## 4. Studio Role Ownership

| Agent | Owns | Required gates |
| :--- | :--- | :--- |
| `creative-director` | Vision, tone, anti-cringe and anti-word-card final review | G1, G4, G10 |
| `producer` | Scope, release identity, clean tree, evidence bundle | G0, G8, G10 |
| `game-designer` | Free-roam/WeChat/radio interaction rules and silent exit | G1, G4 |
| `systems-designer` | Multi-turn state, persistence, route/profile consequences | G1, G4 |
| `narrative-director` | 1,000+ units, six routes, family-boundary canon | G1, G4 |
| `writer` | Dialogue, WeChat, radio, inner-thought copy limits | G1, G4 |
| `world-builder` | Scene/place/object canon and reference consistency | G1, G3 |
| `art-director` | 10 scenes, 37 unique props, visual identity | G3, G9 |
| `technical-artist` | GLB PBR pipeline, workbench rendering, asset imports | G2, G6, G9 |
| `audio-director` | Voice/radio direction, loudness, mix balance | G5, G9 |
| `sound-designer` | SFX/radio event specs and captions | G4, G5 |
| `ux-designer` | Four-layer text hierarchy, focus flow, safe areas | G4, G9 |
| `ui-programmer` | WeChat/radio/workbench UI, focus traps, text layout | G4, G6, G9 |
| `godot-specialist` | Scene/SubViewport architecture and Godot 4.8 API compliance | G2, G6 |
| `godot-gdscript-specialist` | Static typing, signals, coroutine/teardown safety | G4, G6 |
| `godot-shader-specialist` | Condensation feathering, material/shader parity | G6, G9 |
| `gameplay-programmer` | Free-roam/workbench/wax-seal interaction code | G4, G6 |
| `qa-lead` | Test strategy, regression matrix, release verdict | G4, G8, G9, G10 |
| `qa-tester` | Evidence retention, negative probes, platform checks | G4, G8, G9 |

Agents with `disallowedTools: Bash` author and review evidence but must not be recorded as having executed gates. Execution evidence must name a Bash-capable agent or the release runner.

## 5. Release Order and Ship Rule

1. Fix the five dangling agent skill bindings and confirm G0.
2. Freeze the 18-GLB / 10-scene / 37-prop manifest and clean runtime directories.
3. Run G1, G2, G3, G5; resolve every blocker.
4. Run G4; reject all failing, pending, or leaky v10 suites.
5. Run G6 and G7; resolve compile, bus, input, and performance failures.
6. Freeze the release commit, run G8, and retain target-run evidence.
7. Capture G9 on the RTX 3070 and produce the 120s demo.
8. Run G10 and require `overall_verdict=PASS`, `git_dirty=false`.

The only acceptable release line is:

`V10.0 DIRECTOR'S CUT SHIP VERDICT: PASS`

Any missing proof, `PASS_WITH_PENDING`, `NOT ASSESSED`, stale evidence, or dirty-tree evidence is `FAIL`.

## Appendix A — Installed 41 Skills

| Skill | Source repository | Installed path | Source path |
| :--- | :--- | :--- | :--- |
| `art-bible` | `Claude-Code-Game-Studios` | `.agents/skills/art-bible/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/art-bible/SKILL.md` |
| `asset-audit` | `Claude-Code-Game-Studios` | `.agents/skills/asset-audit/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/asset-audit/SKILL.md` |
| `asset-gen` | `godogen` | `.agents/skills/asset-gen/SKILL.md` | `.skills_ref/godogen/skills/asset-gen/SKILL.md` |
| `asset-spec` | `Claude-Code-Game-Studios` | `.agents/skills/asset-spec/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/asset-spec/SKILL.md` |
| `audio-design` | `awesome-gamedev-agent-skills` | `.agents/skills/audio-design/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/audio-design/SKILL.md` |
| `camera-systems` | `awesome-gamedev-agent-skills` | `.agents/skills/camera-systems/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/camera-systems/SKILL.md` |
| `consistency-check` | `Claude-Code-Game-Studios` | `.agents/skills/consistency-check/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/consistency-check/SKILL.md` |
| `create-game-assets` | `awesome-gamedev-agent-skills` | `.agents/skills/create-game-assets/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/create-game-assets/SKILL.md` |
| `dialogue-systems` | `awesome-gamedev-agent-skills` | `.agents/skills/dialogue-systems/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/dialogue-systems/SKILL.md` |
| `engine-guide` | `godogen` | `.agents/skills/engine-guide/SKILL.md` | `.skills_ref/godogen/skills/engine-guide/SKILL.md` |
| `game-feel` | `awesome-gamedev-agent-skills` | `.agents/skills/game-feel/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/game-feel/SKILL.md` |
| `game-loop` | `awesome-gamedev-agent-skills` | `.agents/skills/game-loop/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/workflows/game-loop/SKILL.md` |
| `game-ui-ux` | `awesome-gamedev-agent-skills` | `.agents/skills/game-ui-ux/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/game-ui-ux/SKILL.md` |
| `game-visuals` | `awesome-gamedev-agent-skills` | `.agents/skills/game-visuals/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/game-visuals/SKILL.md` |
| `gate-check` | `Claude-Code-Game-Studios` | `.agents/skills/gate-check/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/gate-check/SKILL.md` |
| `godot-3d-essentials` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-3d-essentials/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-3d-essentials/SKILL.md` |
| `godot-animation` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-animation/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-animation/SKILL.md` |
| `godot-audio` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-audio/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-audio/SKILL.md` |
| `godot-export` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-export/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-export/SKILL.md` |
| `godot-gdscript` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-gdscript/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-gdscript/SKILL.md` |
| `godot-gdscript-headless-testing` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-gdscript-headless-testing/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-gdscript-headless-testing/SKILL.md` |
| `godot-nodes-scenes` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-nodes-scenes/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-nodes-scenes/SKILL.md` |
| `godot-resources` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-resources/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-resources/SKILL.md` |
| `godot-shaders` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-shaders/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-shaders/SKILL.md` |
| `godot-signals-groups` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-signals-groups/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-signals-groups/SKILL.md` |
| `godot-ui-control` | `awesome-gamedev-agent-skills` | `.agents/skills/godot-ui-control/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/godot/godot-ui-control/SKILL.md` |
| `input-systems` | `awesome-gamedev-agent-skills` | `.agents/skills/input-systems/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/input-systems/SKILL.md` |
| `localize` | `Claude-Code-Game-Studios` | `.agents/skills/localize/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/localize/SKILL.md` |
| `performance-optimization` | `awesome-gamedev-agent-skills` | `.agents/skills/performance-optimization/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/performance-optimization/SKILL.md` |
| `playtest-report` | `Claude-Code-Game-Studios` | `.agents/skills/playtest-report/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/playtest-report/SKILL.md` |
| `qa-plan` | `Claude-Code-Game-Studios` | `.agents/skills/qa-plan/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/qa-plan/SKILL.md` |
| `save-systems` | `awesome-gamedev-agent-skills` | `.agents/skills/save-systems/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/save-systems/SKILL.md` |
| `shader-programming` | `awesome-gamedev-agent-skills` | `.agents/skills/shader-programming/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/disciplines/shader-programming/SKILL.md` |
| `smoke-check` | `Claude-Code-Game-Studios` | `.agents/skills/smoke-check/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/smoke-check/SKILL.md` |
| `team-audio` | `Claude-Code-Game-Studios` | `.agents/skills/team-audio/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/team-audio/SKILL.md` |
| `team-narrative` | `Claude-Code-Game-Studios` | `.agents/skills/team-narrative/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/team-narrative/SKILL.md` |
| `test-evidence-review` | `Claude-Code-Game-Studios` | `.agents/skills/test-evidence-review/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/test-evidence-review/SKILL.md` |
| `ux-design` | `Claude-Code-Game-Studios` | `.agents/skills/ux-design/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/ux-design/SKILL.md` |
| `ux-review` | `Claude-Code-Game-Studios` | `.agents/skills/ux-review/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/ux-review/SKILL.md` |
| `vertical-slice` | `Claude-Code-Game-Studios` | `.agents/skills/vertical-slice/SKILL.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/skills/vertical-slice/SKILL.md` |
| `visual-novel` | `awesome-gamedev-agent-skills` | `.agents/skills/visual-novel/SKILL.md` | `.skills_ref/awesome-gamedev-agent-skills/skills/genres/visual-novel/SKILL.md` |

## Appendix B — Installed 19 Studio Agents

| Agent | Installed path | Source path |
| :--- | :--- | :--- |
| `art-director` | `.claude/agents/art-director.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/art-director.md` |
| `audio-director` | `.claude/agents/audio-director.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/audio-director.md` |
| `creative-director` | `.claude/agents/creative-director.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/creative-director.md` |
| `game-designer` | `.claude/agents/game-designer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/game-designer.md` |
| `gameplay-programmer` | `.claude/agents/gameplay-programmer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/gameplay-programmer.md` |
| `godot-gdscript-specialist` | `.claude/agents/godot-gdscript-specialist.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/godot-gdscript-specialist.md` |
| `godot-shader-specialist` | `.claude/agents/godot-shader-specialist.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/godot-shader-specialist.md` |
| `godot-specialist` | `.claude/agents/godot-specialist.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/godot-specialist.md` |
| `narrative-director` | `.claude/agents/narrative-director.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/narrative-director.md` |
| `producer` | `.claude/agents/producer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/producer.md` |
| `qa-lead` | `.claude/agents/qa-lead.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/qa-lead.md` |
| `qa-tester` | `.claude/agents/qa-tester.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/qa-tester.md` |
| `sound-designer` | `.claude/agents/sound-designer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/sound-designer.md` |
| `systems-designer` | `.claude/agents/systems-designer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/systems-designer.md` |
| `technical-artist` | `.claude/agents/technical-artist.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/technical-artist.md` |
| `ui-programmer` | `.claude/agents/ui-programmer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/ui-programmer.md` |
| `ux-designer` | `.claude/agents/ux-designer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/ux-designer.md` |
| `world-builder` | `.claude/agents/world-builder.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/world-builder.md` |
| `writer` | `.claude/agents/writer.md` | `.skills_ref/Claude-Code-Game-Studios/.claude/agents/writer.md` |

## Appendix C — Python Path Verification

The G0 command above is the executable path audit. On the 2026-12-27T02:17Z snapshot it verified:

- 41/41 installed `SKILL.md` paths, 41/41 source skill paths, 19/19 installed agent paths, and 19/19 source agent paths.
- 24 `awesome-gamedev-agent-skills`, 2 `godogen`, and 15 `Claude-Code-Game-Studios` skills.
- 40 exact skill trees plus the intentional `engine-guide` curation.
- 8 Python skill scripts compile in memory.
- Doc-wide Python extraction found **31/31** cited script paths and **127/127** cited skill/agent paths on disk; the only G0 failure is the five dangling agent skill references.
