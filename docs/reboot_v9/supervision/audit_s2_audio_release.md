# Stage 2/3 Supervision Audit — Audio & Release Compliance

- **Role**: Stage 2/3 Anti-Slacking Audio & Release Compliance Supervisor (`workbuddy/deepseek-v4.1-flash`)
- **Audit snapshot**: 2026-12-26 23:31:26 CST (15:31:26 UTC)
- **Workspace**: `/home/dianrobot/pkson`
- **Binary Verdict**: **REJECT**

> Concurrency note: `game/assets/audio/voices/lines/` and `game/data/audio/hero_lines_manifest.json` were still being regenerated during this audit (`hero_lines_manifest.json` updated at 23:30:56 CST). At 23:30:44 CST, 4/26 hero-line OGGs transiently mismatched manifest SHA-256s; by 23:30:56 the manifest was regenerated and at 23:31:07 all 26 entries matched and passed `check_audio_assets.py --manifest`. All measurements below are taken at 23:31:26 CST unless noted.

## [VERDICT]

**REJECT**

The mandated `game/export_presets.cfg` hygiene checks pass and `SHA256SUMS.txt` verifies 6/6 existing build files, but the release is not compliant:

1. The release bundle ships a legacy `LICENSE` naming `《字不听话》 (Unruly Words)` and `unruly_words/...`, directly contradicting `ASSETS_LICENSES.md` / `AI_DISCLOSURE.md`.
2. `game/assets/audio/voices/lines/` contains 26 F5-TTS voice-cloned lines (`99.467s`, `977,508 B`) that are undisclosed in `AI_DISCLOSURE.md` / `ASSETS_LICENSES.md`, carry no `source_type` / dataset / license fields, and contradict §2's "纯真人实录" statement and its own zero-shot-TTS disclosure promise.
3. All built artifacts (`SaveSomeForTomorrow.apk/.exe/.x86_64`) were built at 23:24:23–23:24:33 CST, before the 23:26–23:30 hero-line audio, manifests, and core script changes; the binaries do not contain `hero_lines_manifest.json` or `voices/lines/*`.
4. `check_audio_assets.py` / `run_all_gates.sh` only audits 66/98 OGGs (`voice_manifest.json → voices`), leaving 32 OGGs (26 hero lines + 3 ambient + 3 SFX) outside the standard audio gate.

## 1. Mandated Checks — Exact Output

| Check | Command | Result |
| :--- | :--- | :--- |
| Audio gate (default) | `python3 /home/dianrobot/pkson/tools/reboot_v9/qa/check_audio_assets.py` | `[G2 PASS] entries=66 decoded=66 age_groups=7 (01_child,02_teen,03_young_adult,04_adult,05_middle_aged,06_elderly,07_cantonese) blockers=0 warnings=0` (exit 0) |
| Audio gate (strict, 23:29) | `... check_audio_assets.py --manifest game/data/audio/voice_manifest.json --strict` | `[G2 PASS] entries=66 decoded=66 ... blockers=0 warnings=0` (exit 0) |
| Hero-lines gate | `... check_audio_assets.py --manifest game/data/audio/hero_lines_manifest.json` | `[G2 PASS] entries=26 decoded=26 age_groups=7 ... blockers=0 warnings=0` (exit 0, 23:31:07) |
| Verifier self-test | `... check_audio_assets.py --self-test` | `[SELF-TEST PASS] Caught all 5 deliberate negative audio faults; clean 4-age decoded OGG manifest PASSED.` (exit 0) |
| Release checksums | `cd build/save_some_for_tomorrow && sha256sum -c SHA256SUMS.txt` | 6/6 `成功`: `AI_DISCLOSURE.md`, `ASSETS_LICENSES.md`, `LICENSE`, `SaveSomeForTomorrow.apk`, `SaveSomeForTomorrow.exe`, `SaveSomeForTomorrow.x86_64` (exit 0) |
| Export presets token scan | `grep` / Python scan on `game/export_presets.cfg` | 0 hits for `unruly_words` / `unrulywords` / `wordshop` / `字不听话` / `运行字不听话` / `HANDOFF_FOR_CODEX` |

### `game/export_presets.cfg` (requested criteria: PASS)

- `permissions/internet=false`: lines 72 (Android) and 200 (Android Emulator).
- All five other network permissions (`access_network_state`, `access_wifi_state`, `change_network_state`, `change_wifi_multicast_state`, `change_wifi_state`) are `false` at lines 67–71 and 195–199.
- `permissions/record_audio=true`: lines 73 and 201.
- Android release preset (`preset.0`): `architectures/arm64-v8a=true` (line 33); `armeabi-v7a=false`, `x86=false`, `x86_64=false` (lines 32, 34, 35).
- Android Emulator preset (`preset.3`) intentionally targets `x86_64=true` / `arm64-v8a=false` (lines 160–163) and is non-runnable.
- Package identity: `com.pkson.savesomefortomorrow` (line 38), label `给明天留一份` (line 39).
- Include filter: `AI_DISCLOSURE.md,ASSETS_LICENSES.md,default_bus_layout.tres,data/*,assets/*,shaders/*` (line 10); excludes `tests/*,tools/*,docs/*,*.blend,.skills_ref/*,*.bak,*.tmp` (line 11).
- **Coverage caveat**: `data/*,assets/*` will package `data/audio/hero_lines_manifest.json` and `assets/audio/voices/lines/*.ogg` on the next build, even though those 26 F5-TTS lines are not loaded by runtime (`audio_stage.gd:16` only loads `voice_manifest.json`) and are not disclosed in the release docs.

### Release checksums and built artifacts

- `SHA256SUMS.txt` is internally valid (6/6 OK) and covers `AI_DISCLOSURE.md`, `ASSETS_LICENSES.md`, `LICENSE`, `.apk`, `.exe`, `.x86_64`.
- `SHA256SUMS.txt` does **not** include `SaveSomeForTomorrow.apk.idsig` (present in the build directory, `366,003 B`).
- **Currency failure**: build artifact mtimes are 23:24:23–23:24:33 CST and `SHA256SUMS.txt` is 23:24:36, while current tree inputs were modified at 23:26:18–23:30:56 CST:
  - `game/scripts/core/branch_router.gd`, `story_runtime.gd`, `main_scene_controller.gd`: 23:26:18
  - `game/assets/audio/voices/lines/*.ogg`: 23:26:15–23:30:22 (26 files, `977,508 B`)
  - `game/scenes/main.tscn`: 23:26:28
  - `game/project.godot`: 23:27:41
  - `game/scripts/core/scene_transition_bridge.gd`: 23:30:15
  - `game/data/audio/hero_lines_manifest.json`: 23:30:56
- APK `unzip -l` + Linux/Windows `strings` show **no** `hero_lines_manifest` or `voices/lines` entries in the current binaries.
- APK embedded `assets/AI_DISCLOSURE.md` SHA-256 `06413d9a...` and `assets/ASSETS_LICENSES.md` SHA-256 `9f7b4650...` match the current source docs (which still claim all 66 voices are pure real recordings and omit the 26 F5-TTS lines).

### Android APK verification

- `aapt2 dump badging SaveSomeForTomorrow.apk`:
  - `package: name='com.pkson.savesomefortomorrow' versionCode='1' versionName='0.1.0'`
  - `application-label:'给明天留一份'`
  - `uses-permission: name='android.permission.RECORD_AUDIO'` only — **no `INTERNET` or other network permission**
  - `native-code: 'arm64-v8a'`
  - 1 non-blocking `aapt2` warning about missing `res/mipmap-anydpi-v26/themed_icon.xml`.
- `apksigner verify --verbose --print-certs`:
  - v2: true, v3: true, 1 signer
  - Certificate DN: `CN=Android Debug, O=Android, C=US` (SHA-256 `0fc550b539e925c21ca678360c3d14ab1b72f8d3be00ec9cf5b3406cc39ef0da`) — **debug-signed**, not a production release key.
- APK contains `assets/AI_DISCLOSURE.md`, `assets/ASSETS_LICENSES.md`, `assets/assets/fonts/OFL.txt`, font payload, `voice_manifest.json`, and voice assets; it does **not** contain `LICENSE` or `hero_lines_manifest.json` / `voices/lines/*`.

## 2. Audio Inventory & Measurements

### Disk inventory (`game/assets/audio/`)

| Group | OGG count | Bytes |
| :--- | ---: | ---: |
| `voices/anchors` | 14 | 658,297 |
| `voices/beds` | 35 | 1,404,088 |
| `voices/direct` | 17 | 629,692 |
| `voices/lines` (F5-TTS) | 26 | 977,508 |
| `ambient` | 3 | 124,354 |
| `sfx` | 3 | 14,222 |
| **Total** | **98** | **3,808,161** |

Independent decode of all 98 OGGs with `ffmpeg` + `numpy`:

- Decoded: **98/98**; non-finite: **0**; silent (< -44 dBFS): **0**; clipped (`peak > -0.5 dBFS` or `|x| >= 0.999`): **0**
- Total duration: **395.71 s**; min duration: **0.144 s** (`sfx/sfx_lamp_click.ogg`); max duration: **8.043 s**
- Min RMS: **-26.43 dBFS**; max peak: **-1.79 dBFS**
- Note: `sfx_lamp_click.ogg` is `0.144 s`, below the checker's generic `MIN_DURATION_SEC=0.25`, but SFX are currently not audited by `check_audio_assets.py`; if SFX are added to the gate, duration thresholds must be category-aware.

### Manifest verification

| Manifest group | Entries | Bytes | Missing | SHA-256 mismatch | Notes |
| :--- | ---: | ---: | ---: | ---: | :--- |
| `voice_manifest.json → voices` | 66 | 2,692,077 | 0 | 0 | 14 anchor + 35 bed + 17 direct; 7 age groups |
| `voice_manifest.json → ambient_assets` | 3 | 124,354 | 0 | 0 | not covered by `check_audio_assets.py` |
| `voice_manifest.json → sfx_assets` | 3 | 14,222 | 0 | 0 | not covered by `check_audio_assets.py` |
| `hero_lines_manifest.json → voices` | 26 | 977,508 | 0 | 0 | all `tts_engine=f5-tts`; 14 unique source WAVs; not covered by default `run_all_gates.sh` |

`voice_manifest.json` distribution (verified against disk + `assets/audio/voices/manifest.json`):

- Categories: `anchor` 14, `bed` 35, `direct` 17 (66 total).
- Age groups: `01_child` 6, `02_teen` 9, `03_young_adult` 9, `04_adult` 9, `05_middle_aged` 12, `06_elderly` 8, `07_cantonese` 13 (7 groups).
- Datasets: `AISHELL-3` 8, `Common Voice 21.0 (zh-CN)` 13, `Common Voice 25.0 (zh-TW)` 32, `Common Voice 22.0 (yue)` 13.
- Licenses: `CC0 1.0` 58, `Apache-2.0` 8; `source_type` is `direct_verified` for all 66.
- Source corpus `assets/audio/voices/manifest.json`: **532** entries — AISHELL-3 215, CV21 184, CV25 108, CV22 yue 25; CC0 317 / Apache-2.0 215; age groups 7/96/226/90/79/9/25; gender female 294 / male 238. These match the 532→66 claims in `ASSETS_LICENSES.md` for the original 66 voices.

`hero_lines_manifest.json` (F5-TTS) distribution:

- 26 entries, 14 speaker branches, 7 age groups, total duration **99.467 s**, total size **977,508 B** (~0.932 MiB), `silent_count=0`, `clipped_count=0`, max true peak `-1.8 dBTP`.
- Runtime metadata: `tts_engine="f5-tts"`, `tts_model="SWivid/F5-TTS/F5TTS_v1_Base/model_1250000.safetensors"`, `vocoder="charactr/vocos-mel-24khz"`, `device="cuda"`, `offline_mode=true`.
- 14 unique `source_wav` references from the real corpus: 12 CC0 + 2 Apache-2.0 (26 line references: 18 CC0 + 8 Apache-2.0).
- **Fields absent**: `source_type` (none for all 26), `dataset` (none), `license` (none); file text contains no `AISHELL`, `Common Voice`, `CC0`, or `Apache` mentions.

## 3. [FINDINGS / CHANGES]

| Severity | Location | Real Harm / Trigger Path |
| :--- | :--- | :--- |
| **BLOCKER** | `build/save_some_for_tomorrow/LICENSE:3,24-25`; `LICENSE:3,24-25`; `tools/reboot_v9/build_release.sh:651-654,216-227,620-627` | Release bundle ships `Copyright (c) 2026 《字不听话》 (Unruly Words) contributors` and `unruly_words/...` pointers, contradicting `ASSETS_LICENSES.md:14` and `AI_DISCLOSURE.md:43`; triggers on every `build_release.sh` run because Stage 1 scans only `game/export_presets.cfg`, Stage 5 checks only APK filenames, and Stage 6 copies root `LICENSE` unchecked. |
| **BLOCKER** | `game/data/audio/hero_lines_manifest.json` (26 entries); `game/assets/audio/voices/lines/*.ogg`; `game/AI_DISCLOSURE.md:15,27,28`; `game/ASSETS_LICENSES.md:29-39,81` | 26 F5-TTS zero-shot cloned voice lines (`ref_text_prompt` + `spoken_text`, 14 real reference WAVs, 2 Apache-2.0 sources) are undisclosed; docs state all voices are "否（纯真人实录）" / 66 pure real recordings and promise zero-shot TTS would set `source_type` in `voice_manifest.json`, but `hero_lines_manifest.json` has no `source_type`, dataset, or license fields; trigger: shipping the current `game/` tree or passing the competition compliance review. |
| **BLOCKER** | `build/save_some_for_tomorrow/SaveSomeForTomorrow.{apk,exe,x86_64}` (23:24:23–23:24:33) vs `game/assets/audio/voices/lines/*` (23:26–23:30), `game/data/audio/hero_lines_manifest.json` (23:30:56), `game/scripts/core/*.gd` (23:26–23:30), `game/project.godot` (23:27:41) | Users receive stale binaries missing the 26 newly generated hero lines and post-23:24 script/scene changes; APK zip/strings confirm `hero_lines_manifest` and `voices/lines` are absent; `SHA256SUMS.txt` still passes 6/6 because it only hashes those stale files. |
| **BLOCKER** | `tools/reboot_v9/qa/check_audio_assets.py:239-252,659`; `tools/reboot_v9/qa/run_all_gates.sh:217-222` | Standard G2 reports `entries=66` PASS while skipping 32/98 OGGs (26 hero lines + 3 ambient + 3 SFX); `extract_manifest_entries` returns once `voices` exists and ignores `ambient_assets`/`sfx_assets`, and `run_all_gates.sh` never runs `--manifest hero_lines_manifest.json`; trigger: running the official QA/release gate, which silently green-lights unchecked audio. |
| **RISK** | `export_presets.cfg:11-12,33,35,38-39` (repo root legacy prototype) | Manual Godot export from repo root produces `com.pkson.actionproto` / `PKSON 3D Proto` APK with both `arm64-v8a` and `x86_64`, no `permissions/internet=false`, and excludes `assets/audio/voices/*`; `build_release.sh` uses `game/export_presets.cfg` (`:28-30,458`), so only manual/root export paths are affected. |
| **RISK** | `build/save_some_for_tomorrow/SaveSomeForTomorrow.apk`; `tools/reboot_v9/build_release.sh:440-446` | Current APK is signed with `CN=Android Debug, O=Android, C=US` because no release keystore is configured and the script falls back to `~/.android/debug.keystore`; users upgrading to a production-signed build will face signature mismatch/install failure unless they uninstall and lose local data. |
| **RISK** | `game/export_presets.cfg:10`; APK zip listing | APK packages compiled original scripts plus `OFL.txt` and disclosure docs, but omits the project `LICENSE` (MIT) text because `include_filter` does not include `LICENSE` and `game/` has no `LICENSE`; shipping without the MIT notice is a license-compliance gap. |
| **RISK** | `build/save_some_for_tomorrow/SHA256SUMS.txt` | Omitted from checksums: `SaveSomeForTomorrow.apk.idsig` (`366,003 B`, present in build dir); consumers cannot verify the v4 sidecar file if distributed. |

## 4. [NEEDS_DECISION]

The 26 F5-TTS hero lines are currently generated and present in `game/` but are not referenced by `audio_stage.gd` (`game/scripts/audio/audio_stage.gd:16` loads only `voice_manifest.json`) and not present in the built binaries.

- **Option A — Ship and disclose**: Keep the 26 F5-TTS lines; add `source_type` (synthetic/TTS), per-entry dataset/license attribution, F5-TTS model/version and offline-synthesis disclosure to `AI_DISCLOSURE.md` / `ASSETS_LICENSES.md` (including AISHELL-3 Apache-2.0 modification statement for the 2 Apache-2.0 reference voices), wire them into the runtime/audio manifest if intended for gameplay, extend G2 to audit them, and rebuild all targets.
- **Option B — Defer/exclude**: Remove or exclude `game/assets/audio/voices/lines/*.ogg` and `game/data/audio/hero_lines_manifest.json` from the release scope (and from `game/` or via `exclude_filter`) until they are properly wired, disclosed, and tested; retain only the 66 real-recorded voices in release docs and rebuild all targets.

License fix is not optional: replace root `LICENSE` (or add `game/LICENSE`) with a clean MIT license naming `《给明天留一份》 (Save Some for Tomorrow) contributors`, have `build_release.sh` copy that file, and include it in export payloads.

## 5. [VERIFIED / GAPS]

Verified:
- `game/export_presets.cfg`: `permissions/internet=false`, all network permissions false, Android release `arm64-v8a=true` only, zero legacy `unruly_words` / `字不听话` tokens.
- `check_audio_assets.py` default (66/66 PASS), strict (66/66 PASS), hero-lines manifest (26/26 PASS at 23:31:07), and `--self-test` (5 negative faults caught; clean manifest PASS).
- All 98 OGG files decode (98/98), 0 silent, 0 clipped, 0 non-finite; manifest hashes match for 66 voices + 3 ambient + 3 SFX + 26 lines at 23:31:26.
- 532-file source corpus counts match `ASSETS_LICENSES.md` claims for the original 66 installed voices.
- `sha256sum -c build/save_some_for_tomorrow/SHA256SUMS.txt` passes 6/6.
- `aapt2 dump badging` confirms `com.pkson.savesomefortomorrow`, `给明天留一份`, `arm64-v8a`, only `RECORD_AUDIO`, no `INTERNET`; `apksigner` confirms v2+v3 signatures and debug certificate subject.
- APK zip and Linux/Windows binary strings confirm `hero_lines_manifest` / `voices/lines` are not in the 23:24 build.

Gaps / not performed:
- Did not execute the full end-to-end `tools/reboot_v9/build_release.sh` (would rewrite artifacts and requires Godot export templates/keystore); inspected script and artifacts directly instead.
- Did not perform subjective listening tests or device/emulator boot tests; audio checks are decoded PCM acoustic/hash verification only.
- Workspace was actively changing during audit (`hero_lines_manifest.json` rewritten at 23:30:56; 4 transient hash mismatches at 23:30:44 resolved by 23:31:07); remeasure after all audio generation settles and before the final rebuild.

---

Audit file: `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s2_audio_release.md`
Binary verdict: **REJECT**
