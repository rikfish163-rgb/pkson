# Stage 1 Product & UX Anti-Slacking Audit

**Audit ID:** S1-PRODUCT-UX-20261226  
**Stage:** Stage 1B Foundation Lock (Product / UX contract review)  
**Auditor:** workbuddy/deepseek-v4.1-flash, Stage 1 Anti-Slacking Supervisor  
**Audit time:** 2026-12-26T15:00:54Z  
**Source HEAD:** `3e2a449f7cb72942b5f827595b4107ae89036b56`  
**Working tree:** DIRTY; the reboot v9 documents are untracked, so the file SHA-256 values below identify the exact reviewed content. No build or package PASS is claimed.

## 1. Verdict

**REJECT**

The Product/UX foundation is not frozen. The delivered documents contain direct contradictions about the title, core word-tile prohibition, subtitle behavior and accessibility budgets, spatial and temporal scope, choice UI, supported inputs, and Stage 1 denominators. Several rules would create planned instant-reject patterns under IR-03 and IR-09 if implemented as written. Product must reconcile the six documents before Stage 2 code starts.

This is not a style objection. A tired player would see the old title, a two-line or absent subtitle system, sentence/character manipulation described as core interaction, or three detached text pills over the scene. Engineering would receive mutually incompatible contracts and would have to invent behavior.

## 2. Evidence And Scope

Reviewed directly:

| Artifact | SHA-256 |
|---|---|
| `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` | `ebd3b30d76f1fd3b421181878fed62252351648cdfe6035df9e797064a5737a2` |
| `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md` | `5f9eb78451c04e5dd897b9d9a0c68b0d6e688aec5e99e845de259746106fadb2` |
| `docs/reboot_v9/product/01_title_and_vision.md` | `e560c3e0857060e655a81cc1b209a71f575f04eafd74846d03b0861d7a66602e` |
| `docs/reboot_v9/product/02_implicit_profiling_prd.md` | `7129f646b216ca102a57cdf9a2daa85b7ce614f1fd10b69bdbe85188d78e2671` |
| `docs/reboot_v9/product/03_core_gameplay_prd.md` | `076b7b4ed17b0fb370ce04457f5645b616014f87abde4c2e361c3fe7a58abf20` |
| `docs/reboot_v9/product/04_voice_interaction_prd.md` | `c9d855ac2c1bff2a3946a263643221ce8d8423a3dcfbd2fca2c21cb7d83c1215` |
| `docs/reboot_v9/ux/01_minimal_cinema_ui_spec.md` | `6a87b91dee8cdfa66d2e9988bf65f8e98df4570201069c5d760bc3ecceae93ef` |

Method: direct line-by-line inspection plus a cross-document scan for rejected names, word-tile language, subtitle limits, durations, spatial terms, unfinished decisions, and defensive patterns. Runtime-only Stage 2/3 gates are outside this document audit; no runtime gate is marked PASS.

## 3. Hard Gate Result

| Gate | Result | Finding |
|---|---|---|
| P-01 Observable emotional contract | **FAIL** | The beats describe picture, interaction, feedback, and emotional purpose, but there is no frozen 100% table carrying all six P-01 fields and an evidence path for every beat. |
| P-02 Single source, no bloat | **PASS for defensive-code bloat; FAIL for product contract authority** | No defensive implementation or compatibility scaffolding is specified, but subtitle, duration, space, choice, and input rules have multiple conflicting owners. |
| P-03 Scope and experience red team | **FAIL** | Unresolved architecture/UX decisions remain, durations and node counts conflict, and the UX pill row plus character dragging preserve word-tile behavior. |
| Stage 1B scope denominators | **FAIL** | No authoritative P0/P1 feature IDs, beat count, scene count, input matrix, or evidence map is frozen; the node count is still phrased as a suggestion. |
| Stage 1B cross-department linkage | **FAIL** | The same player-facing behavior has incompatible contracts in PM, UX, and Charter files, so engineering cannot receive one unambiguous handoff. |

Design-level instant-reject exposure:

- **IR-03:** `product/03_core_gameplay_prd.md:337-338` specifies subtitles off by default and two lines when enabled; `ux/01_minimal_cinema_ui_spec.md:111` permits 34 characters and a two-line fallback in elder mode.
- **IR-09:** `ux/01_minimal_cinema_ui_spec.md:68-75` makes a row of up to three detached text pills the core choice UI; `product/04_voice_interaction_prd.md:131` explicitly instructs dragging two text characters onto a note; `product/01_title_and_vision.md:68` keeps a sentence-strikeout interaction.

## 4. Priorities And Exact Resolution Status

### F-01 — Old title remains in two player-facing specifications

**Status: UNRESOLVED (BLOCKER)**

- Charter lock: `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md:9` permanently removes 《字不听话》 and locks 《给明天留一份》.
- Contradiction: `docs/reboot_v9/product/03_core_gameplay_prd.md:1` still titles the core gameplay PRD 《字不听话》.
- Contradiction: `docs/reboot_v9/ux/01_minimal_cinema_ui_spec.md:28` makes “字不听话” the default title and adds “有些话，慢慢说。”; the Charter title-screen lock at `00_MASTER_REBOOT_CHARTER.md:31` allows only the clean new title, entry/continue, and at most a minimal mute/subtitle control.

**Player damage:** The closing/title screen surfaces a killed brand and an extra poetic line before the player enters the new game.

The negative kill-list mentions at `product/01_title_and_vision.md:101-105` and `00_MASTER_REBOOT_CHARTER.md:3,9` are historical prohibitions, not active copy; they do not excuse the active title defaults above.

### F-02 — PM-3 bans word tiles while PM-1, PM-4, and UX reintroduce them

**Status: UNRESOLVED (BLOCKER / planned IR-09 rejection)**

- Zero-tile rule: `product/03_core_gameplay_prd.md:5,23-24,382`.
- Lingering sentence manipulation: `product/01_title_and_vision.md:68` says the first interaction is “划掉一句苛责、客套或嘴硬的话”.
- Explicit character dragging: `product/04_voice_interaction_prd.md:131` tells the player to drag the two characters “我收到了” onto a note. That is a text-chip interaction, not a life-object action.
- Detached choice text row: `ux/01_minimal_cinema_ui_spec.md:68-75` and `:125` make three floating text pills the primary choice interaction. `product/02_implicit_profiling_prd.md:196` also defines button language, while `product/03_core_gameplay_prd.md:61` says the game does not show choice buttons.
- Size drift: Charter allows 3–8 characters per action capsule (`00_MASTER_REBOOT_CHARTER.md:33`), while UX allows 3–10 (`ux/01_minimal_cinema_ui_spec.md:72,125`).

**Player damage:** The central interaction reverts from touching real objects to tapping, dragging, or sorting detached text, recreating the rejected “字不听话” game feel.

Diegetic notes, paper scraps, and handwritten messages are allowed only when they are physical world objects with a narrative owner and contextual action. They do not license character dragging, sentence puzzles, or detached choice pills.

### F-03 — Subtitle contracts directly contradict Charter and rubric

**Status: UNRESOLVED (BLOCKER / planned IR-03 rejection)**

| Source | Current rule | Conflict |
|---|---|---|
| Charter `00_MASTER_REBOOT_CHARTER.md:33` | Default ON; one line; 22 characters target, 28 hard cap | 28 exceeds the rubric's 24-character default-scale ceiling and cannot protect 16 characters at 125%+ scale |
| PM-3 `product/03_core_gameplay_prd.md:337-338` | Default OFF; up to two lines when enabled | Violates default-ON lock, one-rendered-line rule, and large-text budget |
| PM-4 `product/04_voice_interaction_prd.md:184-208` | One-line principle | Correct direction, but examples and the rest of the corpus disagree |
| UX `ux/01_minimal_cinema_ui_spec.md:47-51` | One centered line | Correct direction |
| UX `ux/01_minimal_cinema_ui_spec.md:111` | 34 characters; two lines allowed in elder mode | Violates 24/16 character ceilings, 90% safe-width rule, and exact-one-line rule |
| UX `ux/01_minimal_cinema_ui_spec.md:108,127` | Elder mode around 28 px / 1.20 scale | Does not establish the rubric-required 125%+ large-text matrix |
| PM-4 `product/04_voice_interaction_prd.md:186,190-191` | Says captions should not repeat what was heard, then rewrites the spoken sentence as a caption | Conflicts with the rubric's transcript/caption alignment gate and leaves accessible copy semantics ambiguous |

Rubric authority: `01_anti_slacking_audit_rubric.md:142-155,333-343,610-622`.

**Player damage:** Players who need captions can receive zero captions, two rendered lines, clipped text, or an oversized large-text cue; visual captions can also compete with in-frame text.

### F-04 — “Single desk” contradicts the locked five-space world and the timeline contradicts itself

**Status: UNRESOLVED (BLOCKER)**

- Locked world: `00_MASTER_REBOOT_CHARTER.md:25` defines five Chinese everyday spaces.
- Single-room rule: `product/01_title_and_vision.md:54` says the game always stays around one desk and one window; `product/03_core_gameplay_prd.md:74,92,392` repeats the single-room/four-quadrant model.
- Timeline conflict: Charter `00_MASTER_REBOOT_CHARTER.md:17-21` runs Friday 21:47 to Monday dawn; `product/03_core_gameplay_prd.md:146` proposes 22 nodes across Day 1–25; `product/01_title_and_vision.md:44,76` mixes a 5–8 minute short and “故事走过几天”.
- Duration conflict: `product/01_title_and_vision.md:44` says 5–8 minutes; `product/03_core_gameplay_prd.md:94` says 45–75 minutes.
- Fictional route versus profiling timeline: `product/02_implicit_profiling_prd.md:90` runs Friday night to Sunday night, matching the Charter, while PM-3's Day 1–25 claim extends beyond it.

**Player damage:** Players cannot understand whether this is a single-room short, a five-location film, or a multi-week chapter game; art, scene, and route denominators cannot be counted.

### F-05 — UI accessibility rules are weaker than the normative rubric

**Status: UNRESOLVED (BLOCKER)**

- `ux/01_minimal_cinema_ui_spec.md:35` sets title-button text to 0.20 opacity, which conflicts with readable contrast and with the same document's WCAG claim at `:112`.
- `ux/01_minimal_cinema_ui_spec.md:112,127` requires only 4.5:1 for body text and 3:1 for large title/choice text.
- Rubric `01_anti_slacking_audit_rubric.md:407-411` requires at least 7.0:1 for body/dialogue, 4.5:1 for UI/auxiliary text, and 3.0:1 for large text, plus verification at 125%+ text scale.
- `ux/01_minimal_cinema_ui_spec.md:42` leaves the only persistent control at 0.16–0.22 opacity at rest and exposes its label only on hover/focus/proximity, creating an undiscoverable pause/memory affordance.

**Player damage:** Low-vision users and first-time players cannot reliably read the title, subtitle, choice, or pause affordance.

### F-06 — UX still contains an open decision and duplicates the text authority

**Status: UNRESOLVED (BLOCKER for Stage 1 lock)**

- `ux/01_minimal_cinema_ui_spec.md:101-103` leaves memory-icon placement open.
- `ux/01_minimal_cinema_ui_spec.md:97` proposes routing gameplay, HUD, audio, **and choices** through `CinemaSubtitleRouter`. Choices are not subtitles; routing both choice pills and captions through one text channel creates a duplicate-text risk under IR-03.
- Rubric P-03 at `01_anti_slacking_audit_rubric.md:277` requires zero unresolved choices that change architecture, external contract, or emotional meaning.

**Player damage:** The first screen can place the only pause affordance against reach expectations, while a choice label can be rendered simultaneously as a pill and as a caption.

### F-07 — Supported input matrix is different in three documents

**Status: UNRESOLVED**

- `product/02_implicit_profiling_prd.md:35`: mouse or gamepad.
- `product/03_core_gameplay_prd.md:19,377`: desktop mouse and mobile touch only.
- `ux/01_minimal_cinema_ui_spec.md:76`: keyboard, gamepad, and touch.

**Player damage:** A supported platform can receive an interaction that cannot be focused, activated, or paused on that device.

### F-08 — Stage 1 denominators and P-01 acceptance mapping are not frozen

**Status: MISSING (BLOCKER; no Pass-by-assumption allowed)**

- `product/03_core_gameplay_prd.md:146` calls 22 nodes a suggestion that is “可作为生产拆分”, not a locked denominator.
- `product/04_voice_interaction_prd.md:160` uses advisory “尽量准备”, not a countable delivery denominator.
- `product/02_implicit_profiling_prd.md:3` still labels the document version 0.1.
- Rubric P-01 at `01_anti_slacking_audit_rubric.md:244-257` requires every core beat to carry trigger/action, immediate response, delayed residue, legitimate refusal/silence, wrong/overreaching behavior that must not be rewarded, acceptance signal, and verification location.
- The six documents do not provide that complete matrix. P-03 at `01_anti_slacking_audit_rubric.md:271-280` also requires every P0/P1 feature to map to a story beat, UI/scene, runtime consumer, test, and evidence artifact. No authoritative ID table exists.

**System damage:** Engineering and QA cannot establish coverage denominators, and an auditor cannot prove 100% completion without inventing counts.

### F-09 — Microphone privacy and the silent equivalent are only partially specified

**Status: PARTIAL / UNRESOLVED**

- Charter lock: `00_MASTER_REBOOT_CHARTER.md:29` requires local `AudioStreamMicrophone` energy detection, zero upload, zero recording persistence, and a 100% silent equivalent.
- PM-3 `product/03_core_gameplay_prd.md:280-284` adds persistent-sounding recording, playback, and re-recording without restating the local-only/no-upload/no-persistence boundary.
- PM-4 `product/04_voice_interaction_prd.md:115-135` makes the microphone optional but does not lock permission-denial behavior, storage, upload, and exact input parity.

**Player damage:** A private whisper can be retained or uploaded contrary to the Charter, or a user who denies microphone access can lose the same narrative outcome.

## 5. Pure-Product Confirmation

**Confirmed:** the audited Product/UX PM documents contain zero defensive-code bloat: no catch-all exception handling, retry wrappers, clamp-to-default helpers, unpublished compatibility shims, mirrored runtime state, speculative locks, or defensive call chains. The documents are written as player experience and contract specifications, not implementation patches.

`ux/01_minimal_cinema_ui_spec.md:9-14` cites legacy script paths only as diagnosis, and `:97` names `CinemaSubtitleRouter` as a proposed single text authority. That is architecture-adjacent wording rather than defensive coding; engineering should own the implementation name while Product owns the observable rule. The correct contract is “one caption authority and no simultaneous duplicate sources”, not “route choices through subtitles”.

## 6. Mandatory Fixes Before Stage 2 Code Starts

1. **Apply the title lock everywhere.** Replace `product/03_core_gameplay_prd.md:1` and `ux/01_minimal_cinema_ui_spec.md:28` with the canonical 《给明天留一份》 title. Remove the extra poetic line from the default title screen unless the Charter is formally amended.
2. **Eliminate every word-tile loophole.** Remove sentence strikeout (`product/01_title_and_vision.md:68`), character dragging (`product/04_voice_interaction_prd.md:131`), and the three-text-pill core choice row (`ux/01_minimal_cinema_ui_spec.md:68-75`). Replace them with physical-object actions, diegetic notes with contextual object handling, or a single non-core utility menu. Freeze one choice vocabulary and remove the 3–8 versus 3–10 conflict.
3. **Freeze one subtitle contract.** Default ON; exactly one rendered line at every supported viewport and at 125%+ text scale; at most 24 CJK-equivalent glyphs at 100%, 16 at 125%+, at most 90% safe width, at most 9 glyphs/second, minimum 1.0 second, timing within 100 ms, at most one active authored cue, no duplicate normalized cue within 10 seconds, and no duplicate of static in-frame text. Correct the Charter's 28-character hard cap, PM-3's default-OFF/two-line rule, and UX's 34-character/two-line rule.
4. **Choose one world scope and one experience length.** Apply the Charter's five spaces unless the Charter itself is revised. Replace “single desk/window” claims, freeze Friday-to-Monday versus Day 1–25, and choose one duration instead of 5–8 minutes versus 45–75 minutes. State the locked node count and whether the 3-minute route is an excerpt only.
5. **Raise accessibility to the rubric floor.** Change body/dialogue contrast to 7.0:1, UI/auxiliary text to 4.5:1, and large text to 3.0:1. Opacity may affect ornament or underline, never the readable label. Add 125%+ text-scale and narrowest-viewport subtitle checks. Do not let the pause control fall below usable contrast without a labeled/touch-discoverable affordance.
6. **Freeze the text architecture.** Define one caption authority that receives spoken cues and action-result captions only. Choices must not be routed through the subtitle authority. Resolve the memory-icon placement at `ux/01_minimal_cinema_ui_spec.md:101-103` before UI implementation.
7. **Freeze the input matrix.** Name the exact required platforms and actions for mouse, keyboard, gamepad, and touch; make every core action, focus ring, pause access, and voice-note action reachable through the declared routes.
8. **Create the P-01/P-03 contract table.** Give every P0/P1 feature and beat an ID and list: trigger/action, immediate sensory response, delayed residue, refusal/silence path, harmful overreach that must not be rewarded, acceptance signal, scene/UI consumer, audio/voice cue, test, and evidence path. Remove “建议”, “尽量”, and versioned draft language from frozen delivery contracts.
9. **Lock microphone privacy and parity.** Add the Charter's local-only, zero-upload, zero-recording-persistence rule to the relevant Product and UX contracts, and prove that denied permission, no microphone, mute, and silent tactile input all reach the same narrative outcome.
10. **Re-audit the corrected documents before implementation handoff.** A Stage 2 handoff is valid only when the six files contain no remaining contradictory value for title, subtitle, space, duration, input, choice, accessibility, or microphone behavior, and the P-01/P-03 denominator is complete.

## 7. Final Declaration

I inspected all six requested documents and the normative rubric directly. I executed cross-document line scans and verified exact line references. I did not inspect runtime code or claim a runtime pass. The Product/UX foundation remains contradictory and therefore cannot authorize Stage 2 implementation.

`/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1_product_ux.md`  
**VERDICT: REJECT**
