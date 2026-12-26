# Stage 1 Audio Department Audit — 532-Voice Corpus

**Audit verdict:** `PASS_WITH_FIXES`  
**Scope:** Stage 1 foundation audit for the Voice/Audio department: 532-file real corpus, seven age/Cantonese groups, casting index schema, top-pick identity isolation, and zero-mic parity contract.  
**Auditor:** Stage 1 Anti-Slacking Supervisor (`workbuddy/deepseek-v4.1-flash`)  
**Rubric:** `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md`

`PASS_WITH_FIXES` means the real corpus is valid, but the department is **not ready for the Stage 2 audio build** until the P0 items below are closed. The evidence does not support a clean `PASS`, and it does not justify `REJECT` of the corpus itself because all 532 real WAV files exist and independently verify.

## Evidence Identity

- Repository commit: `3e2a449f7cb72942b5f827595b4107ae89036b56`
- Working tree: dirty; existing uncommitted work was not modified by this audit
- Verification timestamp: `2026-12-26T15:00:32Z`
- Working directory: `/home/dianrobot/pkson`

| Audited artifact | SHA-256 |
|---|---|
| `docs/reboot_v9/audio/00_VOICE_CAST_SUMMARY.md` | `742a79b4bc1824488e187e280015a8f15c755fe3392c684a21b599076db13933` |
| `docs/reboot_v9/audio/01_voice_cast_youth.md` | `148708081e049df6cfecf5f8682690918ef289158659347e0bedd7856cbadc2d` |
| `docs/reboot_v9/audio/02_voice_cast_adult_elder.md` | `c62aa79eb5e5c183bce0977490ddc05440d3e2861ca1bc6a820d0c86799a947e` |
| `docs/reboot_v9/audio/voice_cast_index.json` | `e6b355cf1fdc2be5c5294916239e497da627f22e6cad54638edb4279c5f3a00f` |
| `tools/reboot_v9/catalog_voices.py` | `d13c8df9888eb3d74bd217e1ddc8431554dbdee3ee64f03dc0381aaffea0a203` |
| `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` | `ebd3b30d76f1fd3b421181878fed62252351648cdfe6035df9e797064a5737a2` |

`docs/reboot_v9/audio/03_voice_tech_pipeline.md` is listed as `AUD-3` output in `docs/reboot_v9/stage1_wave1a_roster.json:26` but is absent from disk.

## Mandatory Command Evidence

Command executed directly in `/home/dianrobot/pkson`:

```bash
python3 /home/dianrobot/pkson/tools/reboot_v9/catalog_voices.py --verify-only
```

Exit code: **`0`**

```text
=== Reboot v9 Voice Catalog & Acoustic Verification ===
Manifest voices : 532 / Disk WAVs: 532
Verified valid  : 532 (123.57 MB, 44.98 min)
Broken paths    : 0 | Orphans: 0 | Pool broken: 0
Format mismatch : 0 | Silent: 0 | Clipped: 0
Waveform check  : max_dur_drift=0.005s, max_rms_drift=0.05dB, median_f0_diff=0.41%, measured_snr_min=13.4dB
Quality tiers   : {'A_clean': 133, 'B_ambient': 93, 'S_hero': 306}
Direct warm cues: 17 verified real clips
Curated roles   :
  - child                   : total=  7 (M= 4, F= 3, S= 3, regions= 6)
  - student                 : total= 44 (M=22, F=22, S=41, regions=21)
  - tired_young_worker      : total= 40 (M=20, F=20, S=35, regions=12)
  - gentle_peer             : total= 40 (M=20, F=20, S=35, regions=13)
  - mother                  : total= 44 (M= 0, F=44, S=36, regions=12)
  - father                  : total= 48 (M=48, F= 0, S=29, regions=17)
  - warm_neighborhood_elder : total= 17 (M= 5, F=12, S=11, regions= 4)
  - cantonese_elder         : total= 10 (M= 6, F= 4, S= 6, regions= 1)
  - radio_street_ambient    : total= 72 (M=38, F=34, S=25, regions=25)
[PASS] 0 broken paths, 100% WAV waveform integrity verified.
```

The command validates current disk truth; it does not compare the current computation against the existing on-disk `voice_cast_index.json`. The JSON checks below were therefore run independently against the file itself.

## Independent Verification

### 1. Seven Age / Cantonese Groups

All seven required folders are present and reconcile to 532 files:

| Group | Manifest | Disk WAV | Verified |
|---|---:|---:|---:|
| `01_child` | 7 | 7 | 7 |
| `02_teen` | 96 | 96 | 96 |
| `03_young_adult` | 226 | 226 | 226 |
| `04_adult` | 90 | 90 | 90 |
| `05_middle_aged` | 79 | 79 | 79 |
| `06_elderly` | 9 | 9 | 9 |
| `07_cantonese` | 25 | 25 | 25 |
| **Total** | **532** | **532** | **532** |

Additional independent checks:

- All 532 WAV files have distinct SHA-256 content hashes; no duplicate file content was found.
- Manifest records have no missing `source_id`, `source_url`, `license`, `age_group`, `transcript`, or path fields.
- Licenses reconcile to 215 `Apache-2.0` and 317 `CC0 1.0`; datasets reconcile to 215 AISHELL-3, 184 Common Voice zh-CN, 108 Common Voice zh-TW, and 25 Common Voice yue.
- Minimum duration is `2.23 s` and highest peak is `-1.5 dBFS`, satisfying the substantive duration and peak floor.

### 2. `voice_cast_index.json` Schema and Top-Pick Isolation

- The file parses as valid JSON with `schema_version = reboot_v9.voice_cast_index.v1`.
- Required top-level sections exist: `verification_report`, `role_aliases`, `sound_design_spec`, `narrative_track_casting_map`, `existing_ambient_assets`, `direct_playable_warm_moments`, and `roles`.
- All nine role records contain the required role identity, narrative function, playback strategies, mixing profile, selection criteria, pool counts, top picks, and pool.
- The nine pools contain 263 unique voice IDs. The 64 foreground-character `top_picks` are 64 unique IDs with zero cross-character overlap.
- An independent scan of all nine roles, including `radio_street_ambient`, also found zero top-pick ID reuse.
- No formal versioned JSON Schema file is currently present; schema validation is structural/ad hoc.

### 3. Zero-Mic Parity

The only zero-mic evidence in the canonical index is declarative:

- `voice_cast_index.json:203-206` sets `zero_mic_required = true`, states that the full arc remains playable with audio muted, and sets a caption rule.
- It does not define a per-interaction mapping from microphone actions to equivalent pointer/keyboard/visual actions, nor does it define same-outcome assertions for microphone-unavailable runs.
- No runtime audio probe, `force_mic_unavailable` test, `VoiceCastResolver`, or muted/zero-mic parity test exists in the repository scan.
- `scripts/desk_showcase.gd:428-433` only toggles the `Master` bus mute; it is not a microphone-unavailable or narrative-equivalence implementation.

**Zero-mic parity status: NOT PROVEN — contract declaration only.** This is a Stage 1B gap under the Voice/Audio rubric's requirement for mute-equivalence and a working runtime audio probe.

## Gaps To Close Before Stage 2 Audio Build

### BLOCKER-01 — TTS strategy conflicts with the normative audio gate

- **Evidence:** `docs/reboot_v9/audio/00_VOICE_CAST_SUMMARY.md:14` and `01_voice_cast_youth.md:78-88` propose zero-shot TTS cloning to generate authored dialogue.
- **Conflict:** The rubric rejects synthetic TTS as a substitute for real human dialogue at `01_anti_slacking_audit_rubric.md:180` and `:464`; Stage 2 also requires zero outside-corpus human speech.
- **Required closure:** Remove TTS-generated dialogue from the shipped voice plan, or obtain an explicit authoritative scope/rubric change before any cue is authored. The clean path is real corpus-backed cues plus human-recorded dialogue where the corpus has no matching line; TTS may only be used as an internal reference if it never enters a required dialogue cue.

### BLOCKER-02 — No cue-to-asset denominator and no per-file SHA-256 delivery binding

- **Evidence:** `voice_cast_index.json` contains source pools, direct moments, counts, and measured waveform statistics, but no authored `VoiceCue` denominator. Neither `voice_cast_index.json` nor `assets/audio/voices/manifest.json` contains file SHA-256 fields.
- **Rubric:** V-01 requires each cue's ID, transcript, age band, presentation/variant, speaker identity, source path, license/metadata, duration, and SHA-256 (`01_anti_slacking_audit_rubric.md:448-449`).
- **Required closure:** Add a canonical cue map with mandatory fields for every in-scope dialogue/ambient cue, bind every cue to a source ID and SHA-256, and regenerate it from the verified manifest. The denominator must be 100% authored and consumer-reachable before Stage 2 mapping.

### BLOCKER-03 — Zero-mic parity is asserted but not specified or tested

- **Evidence:** `voice_cast_index.json:203-206` contains one boolean and two prose strings; no per-action parity mapping or runtime probe exists.
- **Rubric:** Voice/Audio Stage 1B requires voice-UX, timing, mute-equivalence, and loudness contracts plus a working runtime audio probe; V-03 requires a one-to-one visual cue when audio is muted (`01_anti_slacking_audit_rubric.md:477`).
- **Required closure:** Define the exact non-microphone path for every microphone-capable interaction, assert equal narrative outcome/continue/exit rights, define the one-to-one visual semantic cue for muted playback, and provide a working audio probe that can run with `force_mic_unavailable = true`.

### RISK-01 — Subtitle contract is looser than the hard rubric

- **Evidence:** `voice_cast_index.json:205` allows `<= 28` Chinese characters.
- **Conflict:** The rubric allows at most 24 CJK-equivalent glyphs at 100% scale and 16 at 125%+ scale, with exactly one rendered line (`01_anti_slacking_audit_rubric.md:616-617`).
- **Required closure:** Replace the 28-character rule with the 24/16 limits and require measured one-line rendering, no overflow, and <=90% of subtitle-safe width.

### RISK-02 — Direct-play and casting documents disagree with the canonical index

- **Evidence:** `01_voice_cast_youth.md:38-50` labels nine clips as directly usable, but four of them (`teen_male_007`, `young_male_010`, `teen_female_015`, `young_male_014`) are absent from `direct_playable_warm_moments`; three of those (`teen_male_007`, `young_male_010`, `young_male_014`) are in no curated role pool.
- **Evidence:** `00_VOICE_CAST_SUMMARY.md:58` calls `yue_male_010` and `yue_female_003` radio top picks, while the JSON's `radio_street_ambient.top_picks` excludes them (they remain in that role's broader pool).
- **Required closure:** Make `voice_cast_index.json` the sole generated source of truth and regenerate the Markdown shortlists from it, or explicitly label advisory cast sheets as non-canonical.

### RISK-03 — IR-02 aphorism and repeated-transcript clip are promoted as direct dialogue

- **Evidence:** `01_voice_cast_youth.md:43` promotes `teen_male_007` as directly usable “电台金句” with the abstract aphorism `人生沒有過不去的坎，只有爬不完的坑`.
- **Evidence:** `02_voice_cast_adult_elder.md:59` presents `elderly_female_002` with the duplicated transcript `早已知道必有相似之處。早已知道必有相似之處。` and assigns it an “ideal narrative role.”
- **Rubric:** IR-02 rejects abstract lesson/aphorism copy, and IR-03/IR-05 treat repeated or duplicated delivery as a quality failure.
- **Required closure:** Remove `teen_male_007` from direct-play recommendations or restrict it to reference-only; remove `elderly_female_002` from direct-dialogue shortlists or use only a clean non-duplicated excerpt after listening verification.

### RISK-04 — Documentation overstates corpus cleanliness and omits the listed technical pipeline

- **Evidence:** `00_VOICE_CAST_SUMMARY.md:14` describes the 532 archive as studio/clean, but most files are not `S_hero`; the verified tier distribution is 306 `S_hero`, 133 `A_clean`, and 93 `B_ambient`.
- **Evidence:** `stage1_wave1a_roster.json:26` lists `03_voice_tech_pipeline.md`, but the file is missing.
- **Required closure:** Correct the quality claim to match measured tiers and add the technical pipeline document (or explicitly fold its contract into the canonical index) covering runtime format/compression, bus routing, timing, ducking, loudness, captions, mute/no-mic equivalence, and probe commands.

## Stage 2 Entry Condition

The corpus verification result is real and reproducible, and the seven-group coverage plus top-pick isolation pass. Stage 2 audio build must not start from the current documentation until:

1. The TTS-vs-real-corpus contradiction is resolved in favor of a normatively valid plan.
2. A complete cue-to-asset denominator with SHA-256 bindings exists.
3. Zero-mic parity has an explicit per-action contract and executable audio probe.
4. The subtitle contract and cross-document direct-play lists are reconciled with the rubric and canonical JSON.

---

`/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1_audio.md`

**Binary Verdict: `PASS_WITH_FIXES`**
