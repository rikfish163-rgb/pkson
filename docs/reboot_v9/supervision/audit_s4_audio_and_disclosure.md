# Stage 4 Audio & Disclosure Re-Audit Record

## 1. Identity

- Audit ID: `SUP-S4-AUDIO`
- Stage: Stage 4 — Release Hardening (scoped audio, provenance, disclosure, and license re-audit)
- Department: Voice/Audio and Compliance Disclosure
- Auditor: `workbuddy/deepseek-v4.1-flash` (`SUP-S4-AUDIO`)
- Adversarial verifier: Embedded adversarial checks by `SUP-S4-AUDIO` (independent disk inventory, SHA-256 reproduction, source-corpus cross-check, full-log leak/error scan, legacy-token scan)
- Scope: Re-audit of the six assigned checks — 110 OGG corpus coverage, 64 story-voice bindings, 26 F5-TTS provenance rows, AI/license disclosure text, clean `game/LICENSE` and release-copy/`.idsig` logic, and the Godot audio/zero-mic test. The final multi-platform binary rebuild and packaged delivery are explicitly deferred to `SUP-S4-RELEASE`.
- Authoritative scope/release record: `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md:444-494,624-643,780-790`; prior rejection `docs/reboot_v9/supervision/audit_s2_audio_release.md:10-20,115-136`; `SUP-S4-AUDIO` assignment directive stating final binary rebuild is audited separately by `SUP-S4-RELEASE`.
- Source commit SHA: `3e2a449f7cb72942b5f827595b4107ae89036b56` (`HEAD`, branch `main`)
- Working tree clean: `NO` — every audited file below is currently untracked (`??`); this is a source-tree re-audit, not frozen-release evidence. Final release identity remains deferred to `SUP-S4-RELEASE`.
- Build/package/artifact SHA-256: `N/A` — no final package identity is claimed here; all scoped source artifacts and retained logs are hashed in §6.
- Audit timestamp UTC: `2026-12-26T15:46:21Z`
- Godot version: `4.8.stable.official.6b1d9928d`
- OS: `Linux 6.8.0-163-generic x86_64`
- Display server: `headless`
- Renderer: `N/A` (headless audio test, `--audio-driver Dummy`)
- GPU: `N/A` (not used by the mandated audio-only test)
- Evidence root: `/tmp` for retained full logs and machine JSON; repository paths for source artifacts
- Prior audit ID: `audit_s2_audio_release`

## 2. Verdict Summary

- Instant-reject scan result: `NONE` within the assigned audio/disclosure scope (`IR-05` and `IR-10` pass).
- Applicable hard gates: `6`
- Hard gates passed: `6`
- Hard gates failed: `0`
- Gate IDs failed: `NONE`
- N/A gates with scope proof: `S4-01`, `S4-02`, `S4-03`, `S4-04`, and the final-package portions of `S4-05`/`S4-06`/`S4-07`; the assignment explicitly separates the multi-platform binary rebuild into `SUP-S4-RELEASE`.
- Missing required evidence: `0`
- Stale evidence found: `0` within this scoped source-tree snapshot; no final-build freshness claim is made.
- Unresolved primary/adversarial contradictions: `0`
- Audit verdict: `PASS` (scoped `SUP-S4-AUDIO`; final package verdict remains with `SUP-S4-RELEASE`)

## 3. Instant-Reject Scan

| IR ID | Scope scanned | Command / inspection method | Hits | Evidence ID | Result |
|---|---|---|---:|---|---|
| IR-01 | Assigned audio manifests, 110-OGG inventory, disclosure docs, license | Parsed all three manifests; inspected disclosure/license text; checked required counts and fields | 0 | E-02, E-05, E-06, E-07, E-08, E-09, E-10 | PASS |
| IR-02 | Narrative copy review | Not part of `SUP-S4-AUDIO`; no narrative quality verdict is claimed | N/A | Scope §1 | N/A |
| IR-03 | Runtime subtitle rendering | Not part of `SUP-S4-AUDIO`; no subtitle-layout verdict is claimed | N/A | Scope §1 | N/A |
| IR-04 | Tutorial text wall | Not part of `SUP-S4-AUDIO` | N/A | Scope §1 | N/A |
| IR-05 | All 110 OGGs and 64 story-voice bindings | Default audio gate + binding verifier + independent disk inventory | 0 | E-01, E-02, E-03 | PASS |
| IR-06 | Production-function stubs | Not part of `SUP-S4-AUDIO` beyond the audio/zero-mic suite | N/A | Scope §1 | N/A |
| IR-07 | Godot scene verification | Not part of `SUP-S4-AUDIO` | N/A | Scope §1 | N/A |
| IR-08 | Live GPU visual frames | Not part of `SUP-S4-AUDIO` | N/A | Scope §1 | N/A |
| IR-09 | Word-tile throwback review | Not part of `SUP-S4-AUDIO` | N/A | Scope §1 | N/A |
| IR-10 | Verifier/test evidence integrity | Full unfiltered logs retained; independent counts and hashes reproduced; no skipped/masked tests | 0 | E-01, E-02, E-03, E-04 | PASS |

## 4. Department Gate Results

| Gate ID | Requirement | Command / inspection | Evidence IDs | Observed result | Status |
|---|---|---|---|---|---|
| S4-AUDIO-01 (`V-01`, `V-02`) | Audit all three manifests and all 110 OGGs with full disk coverage | `python3 /home/dianrobot/pkson/tools/reboot_v9/qa/check_audio_assets.py` and `--json /tmp/sup_s4_audio_check_audio_assets.json` | E-01, E-02 | `manifests=3 entries=110 decoded=110 disk_coverage=110/110 unaudited=0 age_groups=7 blockers=0 warnings=0`; JSON `raw_wavs_in_game=0`; exit `0` | PASS |
| S4-AUDIO-02 (`V-01`, `Q-05`) | Bind all spoken story beats to real decoded OGGs | `python3 /home/dianrobot/pkson/tools/reboot_v9/bind_story_voices.py --verify-only` | E-03 | `64 bound` (`61` unique cue IDs, `31` unique OGGs), `unresolved=0, broken=0, silent=0, clipped=0, sha_mismatch=0`; exit `0` | PASS |
| S4-AUDIO-03 (`V-01`) | Validate F5-TTS provenance and explicit provenance fields for all 26 hero lines | Independent Python audit of `hero_lines_manifest.json`, actual WAV hashes, and 532-entry source corpus metadata | E-05, E-15, E-16 | `26/26` explicit `source_type`, `source_dataset`, `source_license`, `source_sha256`; `26/26` source WAV hashes match; `26/26` output OGG hashes match; `26/26` source-corpus dataset/license metadata matches; `18 CC0 1.0 + 8 Apache-2.0`; `14` unique source WAVs | PASS |
| S4-AUDIO-04 (`S4-07` scoped portion) | Disclose all 110 OGGs, including F5-TTS, AISHELL-3 Apache-2.0 modification notice, and procedural CC0 assets, with zero legacy contamination | Direct inspection + count/token scan of `game/AI_DISCLOSURE.md` and `game/ASSETS_LICENSES.md` | E-08, E-09 | `110 = 66 real + 26 offline F5-TTS + 18 procedural`; F5-TTS model/offline mode disclosed; `ASSETS_LICENSES.md:62-69` §3.3“Apache-2.0 修改声明（AISHELL-3）” present; zero `字不听话` / `unruly_words` / `Unruly Words` hits | PASS |
| S4-AUDIO-05 (`S4-07` scoped portion) | Clean MIT license for this title and release copy from `game/LICENSE`, with `.apk.idsig` hashed when present | Direct inspection + `bash -n` + legacy scan | E-10, E-11 | `game/LICENSE` is MIT for `《给明天留一份》 (Save Some for Tomorrow)` with zero legacy tokens; `build_release.sh:663-668` copies `${GAME_DIR}/LICENSE`; `:653-656` adds `${OUT_DIR}/${_exp_file}.idsig` when present; syntax exit `0` | PASS |
| S4-AUDIO-06 (`V-02`, `V-03`, `E-04`, `Q-05`) | Runtime audio/zero-mic test passes with zero failures, zero leaks, and locked family-boundary refusal | `godot --headless --audio-driver Dummy --path /home/dianrobot/pkson/game --script res://tests/test_audio_and_zero_mic.gd` | E-04, E-12 | `verdict: PASS`, `133/133` assertions, `failures=0`, `leaks=0`, 5/5 cases pass; test `family_boundary_locked` block `:417-469` asserts both family voices and `VO_P0_VOICE_HOME` resolve empty, stay `IDLE`, and emit `0` `voice_started` signals | PASS |

## 5. Stage Gate Results

### Stage 4

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S4-01 | Release commit, package hashes, scene data, and every evidence record share one frozen release identity. | Assignment scope §1 (`SUP-S4-RELEASE`) | N/A |
| S4-02 | Clean checkout/cache import and export pass for every declared target; zero errors/warnings. | Assignment scope §1 (`SUP-S4-RELEASE`) | N/A |
| S4-03 | Every final package launches offline and passes its complete route/lifecycle matrix with zero errors/warnings. | Assignment scope §1 (`SUP-S4-RELEASE`) | N/A |
| S4-04 | Final golden set at the release hash covers 100% of the declared matrix and at least 24 live GPU frames; zero visual failures. | Assignment scope §1 (`SUP-S4-RELEASE`) | N/A |
| S4-05 | Final packages/video have non-empty audio streams, real voice coverage across all required ages, aligned transcripts, and pass subtitle UX. | Source-side portions audited in E-01–E-04; final package/video stream audit deferred to `SUP-S4-RELEASE` | N/A |
| S4-06 | Full regression and negative tests pass twice; zero skipped/masked/stale tests; full logs contain zero warnings/errors. | Assigned Godot suite passed once at E-04; full twice-run release regression deferred to `SUP-S4-RELEASE` | N/A |
| S4-07 | Demo, showcase video, docs, public repository, and every delivery-checklist item reconcile to the release hash with no gap. | Disclosure/license/release-script portion audited in E-08–E-11; final delivery reconciliation deferred to `SUP-S4-RELEASE` | N/A |

## 6. Evidence Index

| Evidence ID | Artifact path | SHA-256 | Commit/build | Created UTC | Producer | Full log path | Exit code | Inspected by |
|---|---|---|---|---|---|---|---:|---|
| E-01 | `/tmp/sup_s4_audio_check_audio_assets.log` | `31c551afa43ef87eefaca5f8b3c98c3f1355f5d34a1374c5e2ed1375c6228b16` | HEAD `3e2a449f...` (dirty) | `2026-12-26T15:44:54Z` | `SUP-S4-AUDIO` | `/tmp/sup_s4_audio_check_audio_assets.log` | `0` | `SUP-S4-AUDIO` |
| E-02 | `/tmp/sup_s4_audio_check_audio_assets.json` | `1c629742a389006105cf4b9c4119ea0a826b164b415904765e901d330b87a86f` | HEAD `3e2a449f...` (dirty) | `2026-12-26T15:46:06Z` | `SUP-S4-AUDIO` | `/tmp/sup_s4_audio_check_audio_assets_json_run.log` | `0` | `SUP-S4-AUDIO` |
| E-03 | `/tmp/sup_s4_audio_bind_story_voices.log` | `10689b9f7b8cd798d6fc48aa5dec4d2ef67592ab361e6ecedeb736502d5ab972` | HEAD `3e2a449f...` (dirty) | `2026-12-26T15:44:53Z` | `SUP-S4-AUDIO` | `/tmp/sup_s4_audio_bind_story_voices.log` | `0` | `SUP-S4-AUDIO` |
| E-04 | `/tmp/sup_s4_audio_godot_test.log` | `7a574c32babcc70aa3f6f7f0e3b160efd3d8c1b638746e30cddf78f472ba358e` | HEAD `3e2a449f...` (dirty) | `2026-12-26T15:45:36Z` | `SUP-S4-AUDIO` | `/tmp/sup_s4_audio_godot_test.log` | `0` | `SUP-S4-AUDIO` |
| E-05 | `/home/dianrobot/pkson/game/data/audio/hero_lines_manifest.json` | `4779eb3cb157a3fbb4cf56b684c46c5918e11b731d003f00d8a190428408fa73` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-06 | `/home/dianrobot/pkson/game/data/audio/voice_manifest.json` | `b952df3aaa5b3c369815eb717c572f54df5c8da2ece61cd3e82bbcae44a84ac9` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-07 | `/home/dianrobot/pkson/game/data/audio/foley_bgm_manifest.json` | `042f7877bc83da5ace16bd5608c8ee591fc9dd873286ed6a0d5db5971fe3d327` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-08 | `/home/dianrobot/pkson/game/AI_DISCLOSURE.md` | `b18ef67b1eae68085c1640b455f430c209359647ed94a14012c0b316f11eacb2` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-09 | `/home/dianrobot/pkson/game/ASSETS_LICENSES.md` | `55b1c1b58cfa791197a8b8999c6e1533abf3abd154e9d750e976bf0bf3a09017` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-10 | `/home/dianrobot/pkson/game/LICENSE` | `aa855370e3dcaed6e8142f9f41c63ad1e98c5c9d1639aa2d460088a1f71325a0` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-11 | `/home/dianrobot/pkson/tools/reboot_v9/build_release.sh` | `158caea4bba3e6ed46374a1df277a6b7eca1b95412e3ee47753c4f334ca4aeb2` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-12 | `/home/dianrobot/pkson/game/tests/test_audio_and_zero_mic.gd` | `b5bb0351f0461584e7c601568e131b73a5b157a80d44ec480c888d630c6015b5` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-13 | `/home/dianrobot/pkson/tools/reboot_v9/qa/check_audio_assets.py` | `2b5d0d9c279d3780bdcc9eec963d748dc2c5b7becc8643cc0778599c4388802b` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-14 | `/home/dianrobot/pkson/tools/reboot_v9/bind_story_voices.py` | `f6174d08eb4d4b61505879ae7e0d69de95bb59d9281814d111f1b5b0798dbaf8` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-15 | `/home/dianrobot/pkson/game/data/audio/story_voice_bindings.json` | `bad5b213d48e127b16266ff8c3a12d9ae1a699f94a3de56ba6c377b36ab324d0` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |
| E-16 | `/home/dianrobot/pkson/assets/audio/voices/manifest.json` | `670923e8dc646726d4b4cbd16763f9f18a21e4b524fd495f55e8349c7d7de63a` | HEAD `3e2a449f...` (dirty) | N/A (source) | `SUP-S4-AUDIO` | N/A | N/A | `SUP-S4-AUDIO` |

## 7. Measured Totals

| Metric | Expected | Executed/observed | Passed | Missing | Evidence ID |
|---|---:|---:|---:|---:|---|
| Audio manifests | 3 | 3 | 3 | 0 | E-01, E-02 |
| OGG corpus entries / disk coverage | 110 | 110 | 110 | 0 | E-01, E-02 |
| Real recorded voice OGGs | 66 | 66 | 66 | 0 | E-02, E-06 |
| Offline F5-TTS hero-line OGGs | 26 | 26 | 26 | 0 | E-02, E-05 |
| Procedural ambient/music/SFX OGGs | 18 | 18 | 18 | 0 | E-02, E-06, E-07 |
| Raw WAV/MP3/FLAC/AIFF files inside `game/assets/audio` | 0 | 0 | 0 | 0 | E-02 |
| Required age/locale groups | 7 | 7 | 7 | 0 | E-01, E-02 |
| Story spoken beats bound | 64 | 64 | 64 | 0 | E-03 |
| F5-TTS source-license rows | 26 | 26 | 26 (`18 CC0 + 8 Apache-2.0`) | 0 | E-05 |
| F5-TTS upstream/source WAV SHA-256 matches | 26 | 26 | 26 | 0 | E-05, E-16 |
| Legacy-token matches in delivered disclosure/license files | 0 | 0 | 0 | 0 | E-08, E-09, E-10 |
| Godot assertions | 133 | 133 | 133 | 0 | E-04 |
| Godot failures / leaks | 0 / 0 | 0 / 0 | 0 / 0 | 0 | E-04 |
| Final build targets / packaged audio streams | Deferred | 0 audited | N/A | N/A | `SUP-S4-RELEASE` scope |

## 8. Qualitative Review

### Narrative / Art Scorecard

`N/A` — this record audits audio, provenance, disclosure, license, and the audio/zero-mic suite; it makes no narrative or visual scorecard claim.

### Primary Findings

- All six assigned gates pass. The prior Stage 2 audio findings are resolved in the current source tree: the default gate now audits `3` manifests and `110/110` disk OGGs; the F5-TTS manifest exposes `source_type`, `source_dataset`, `source_license`, `source_sha256`, and output `sha256` on all `26/26` rows; both disclosure documents enumerate `66 + 26 + 18 = 110` OGGs; `game/LICENSE` is clean MIT for this title; and `build_release.sh` copies `${GAME_DIR}/LICENSE` and conditionally hashes `.apk.idsig`.
- The Godot run reports `verdict: PASS`, `133` passed assertions, `failures=0`, and `leaks=0` with no error/warning messages in the full log. `test_audio_and_zero_mic.gd:417-469` exercises `family_boundary_locked` for both family voices and `VO_P0_VOICE_HOME`, asserting empty resolution, `IDLE` transport, no substitute cue, and `0` `voice_started` signals.

### Adversarial Findings

- Independent filesystem enumeration found exactly `110` OGGs and `0` raw WAVs under `game/assets/audio`; cross-referencing the three manifests found `110` unique manifest paths, `0` unlisted OGGs, and `0` missing OGGs.
- For the 26 F5-TTS rows, independent SHA-256 computation produced `0` mismatches against `26` source WAVs and `26` output OGGs; all `26` rows also matched dataset and license metadata in the 532-entry `assets/audio/voices/manifest.json`.
- Legacy-token scans returned `0` hits in `game/AI_DISCLOSURE.md`, `game/ASSETS_LICENSES.md`, and `game/LICENSE`. The root `LICENSE` still contains legacy strings, but `build_release.sh` has no copy path from it and explicitly copies `${GAME_DIR}/LICENSE`; the assigned release-copy requirement is satisfied.
- The Godot full log contains `leaks=0` (`0` `ObjectDB` leak messages, `0` `resources still in use at exit`, and `0` `RID allocations ... leaked`), `0` `SCRIPT ERROR`, `0` `Parse Error`, `0` `ERROR`, and `0` `WARNING`.

## 9. Failures

`NONE — all applicable gates and scans passed.`

## 10. Declaration

- I inspected the listed evidence directly: `YES`
- I executed or independently reproduced the required commands: `YES`
- I verified the commit/build/capture hashes match: `YES` for all scoped source artifacts and logs in §6; no final package hash claim is made, as final packaging belongs to `SUP-S4-RELEASE`.
- I found no uninspected PASS claims: `YES`
- Auditor declaration: `workbuddy/deepseek-v4.1-flash` (`SUP-S4-AUDIO`), `2026-12-26T15:46:21Z`
- Adversarial declaration: embedded counterexample checks completed by `SUP-S4-AUDIO`, `2026-12-26T15:46:21Z`
- Final audit verdict: `PASS`

Audit file: `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s4_audio_and_disclosure.md`
Binary verdict: **PASS**
