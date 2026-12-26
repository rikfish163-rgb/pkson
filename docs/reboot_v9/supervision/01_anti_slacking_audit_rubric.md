# Reboot v9 Supervision — Anti-Slacking Audit Rubric

**Status:** Normative for all Stage 1B, Stage 2, Stage 3, and Stage 4 audits  
**Audience:** DeepSeek-V4.1-Flash department auditors and the Chief Supervision roll-up owner  
**Effective:** 2026-12-26  
**Scope:** Product, Narrative/Script, Art/Scene, Voice/Audio, Godot Engineering, and QA across the reboot v9 studio pipeline

This is the complete Pass/Fail bar for the four studio stages. It converts “looks done,” “should work,” and “the agent says it passed” into observable artifacts, commands, traces, and live captures. The rubric does not authorize an additional informal approval round: a stage passes only when every listed hard gate passes, and fails otherwise.

The baseline rules come from the repository's phase-gate and content-audit standards:

- Evidence must be inspected; missing evidence is never evidence of absence.
- A report cannot manufacture a pass by filling a missing input with an estimate.
- Logic, integration, visual/feel, and UI claims require their matching evidence types.
- A parse check is not a run; player-observable work must be launched and observed.
- Missing required inputs stop a clean verdict. In this binary rubric they produce `FAIL — UNPROVEN`.

The engineering baseline follows:

- `.skills_ref/godogen/skills/engine-guide/godot-gdscript.md`
- `.skills_ref/Claude-Code-Game-Studios/.claude/docs/coding-standards.md`
- `docs/game_design_v8/modules/05_dialogue_token_algebra_writing.md`
- `docs/game_design_v8/modules/11_art_direction_color_script.md`
- `docs/game_design_v8/modules/15_audio_music_soundscape.md`
- `docs/game_design_v8/modules/19_godot_client_architecture.md`
- `docs/game_design_v8/modules/23_qa_automated_testing_telemetry.md`
- `docs/reboot_v9/feishu_upper_half_snapshot/delivery_checklist.ndjson`

Where reboot v9 defines a stricter value or a different supported viewport, target platform, age matrix, or artifact set, the v9 definition wins. The thresholds below remain the floor.

## 1. Verdict And Evidence Rules

### 1.1 The only valid verdicts

| Verdict | Meaning |
|---|---|
| `PASS` | Every applicable hard gate passed. No instant-reject pattern exists. Every required evidence artifact exists and was inspected. There are zero missing inputs, zero unresolved contradictions, and zero untested `PASS` claims. |
| `FAIL` | Any instant-reject pattern exists; any applicable hard gate failed; any required artifact, denominator, log, capture, scene, stream, or branch result is missing; a `WARN`, `CONCERNS`, `NOT ASSESSED`, `UNKNOWN`, `SKIPPED`, or `TODO` remains; the evidence is stale, filtered, or belongs to another commit/build; or the audit cannot establish the claim. |

`N/A` is permitted only for a gate that the authoritative release scope explicitly excludes. The audit record must cite the scope file and exact line, and the exclusion must not be used to hide a mandatory requirement. `N/A` is never granted because a tool, GPU, voice file, branch fixture, or test fixture is missing.

No `WARN` state exists. A warning in a required verifier is a `FAIL`. Optional observations may be listed separately, but they do not change the verdict.

### 1.2 Evidence hierarchy

Use the strongest available evidence and inspect it directly:

1. The exact shipped binary/package or live running build.
2. Live runtime logs, traces, captured streams, and captured GPU frames from that build.
3. Exported data, source assets, scene files, scripts, and test code at the stated commit.
4. Human-readable reports, checklists, screenshots, and agent summaries.

An agent's report or a checked box is never primary evidence. A screenshot without provenance is a claim, not a capture. A pass count without its denominator is not a pass.

Every mandatory evidence record must carry:

- audit ID and gate ID;
- repository commit SHA and dirty/clean state;
- release build, export artifact, or content-pack SHA-256;
- authoring/export command and exact working directory;
- full stdout and stderr log paths;
- process exit code;
- execution time in UTC;
- Godot version, OS, display server, renderer, and GPU for live runs;
- viewport, text scale, locale, branch ID, scene ID, and input route for captures;
- SHA-256 for every retained capture, audio file, and package relied upon.

If any relevant source, asset, scene, data file, or build input changes after an audit, evidence from the prior hash is stale and cannot support a later `PASS`.

### 1.3 Evidence integrity

The following are fraudulent or invalid evidence and are `FAIL` regardless of how many other checks are green:

- filtering out warnings/errors with `grep`, `|| true`, redirected stderr, warning suppression, or a “happy-path excerpt” presented as the full log;
- reusing a screenshot, log, or test result across different commit/build hashes or different scene/route IDs;
- presenting a headless, editor, viewport, or software-rendered image as a live hardware-GPU capture;
- using identical capture hashes for distinct scene states;
- driving a test by assigning private runtime fields, bypassing the public input path, or asserting a hard-coded fixture return;
- deleting, skipping, weakening, quarantining, or marking a test expected-to-fail to obtain green output;
- claiming a branch passed without showing the branch cell, input trace, and resulting state;
- terminating the process before queued frees, lifecycle cleanup, or audio/resource release complete;
- hiding a missing required input behind fallback geometry, beep audio, dummy text, or a seeded mock.

When evidence is produced for a `PASS`, preserve the unedited full log beside the machine summary. A summary may point to failures, but it does not replace the full log.

### 1.4 Multi-agent supervision rule

Thirty to fifty agents may divide scanning, production, and auditing, but agent count is never a quorum and majority vote is never evidence.

- One primary auditor owns each gate ID and inspects its evidence.
- One adversarial verifier searches for a valid counterexample, stale hash, escaped defect, or fake pass.
- Duplicate reports for the same gate ID collapse into one result; they do not increase confidence.
- An unresolved contradiction between primary and adversarial reports is `FAIL`.
- An empty, partial, or self-contradictory audit record is `FAIL — UNPROVEN`.
- The Chief Supervision roll-up may not edit an auditor's observed result to turn a failure into a pass. The evidence must be rerun or corrected at the source.

## 2. Four-Stage Model

The stage IDs below are the audit stages for this supervision system. If a production document uses a synonymous label, the maturity level—not the label—determines which gates apply.

| Stage | Required reality | Evidence that must exist | Exit condition |
|---|---|---|---|
| **Stage 1B — Foundation Lock** | Scope, contracts, production denominators, asset provenance, runnable skeleton, and audit harness are real and mutually linked. | Scope/acceptance matrix; content and branch denominators; art and voice inventories; architecture and scene manifest; one clean runnable baseline; working capture, audio, and subtitle probes. | Every in-scope contract and denominator is complete; the baseline is reproducible; no claimed artifact is placeholder-only. |
| **Stage 2 — Department Completion** | Each department has finished its own in-scope modules and content with no hidden stubs. | Complete copy/branch graph; complete art asset set; mapped real voice cues; modular typed GDScript; passing module tests; per-scene GPU verification for delivered scenes. | Every in-scope department item is implemented and linked to a consumer, command, and test; no placeholders, unknown stubs, or missing mappings remain. |
| **Stage 3 — Integration And Playable Build** | All departments are assembled into a playable build. Real routes, voices, scenes, lighting, UI, saves, and exits work together. | One integrated build hash; live GPU boot; full demographic/narrative automated playtest; full scene-state capture matrix; real audio runtime; subtitle-budget trace; clean lifecycle test. | All declared branches execute; all required visual/audio/scene states are verified in the integrated build; zero errors and warnings. |
| **Stage 4 — Release Hardening** | The final release artifacts, packages, videos, and evidence all correspond to one frozen release identity. | Clean-environment build; every declared target smoke-tested; final branch playtest; final GPU golden set; final audio/video stream audit; final subtitle audit; hashes and delivery checklist reconciliation. | Every final artifact and final check passes at the same release hash; zero stale, missing, silent, placeholder, or unverified deliverables remain. |

Stage 1B does not have to contain the entire finished game. It does fail if a Stage 1B deliverable is falsely presented as complete, lacks its required denominator, or cannot prove its foundation runs. A future asset listed as future work is allowed in an inventory; a future asset referenced as delivered or reachable in the baseline build is not.

## 3. Global Instant-Reject Patterns

Any hit in a delivered or reachable artifact is an immediate stage `FAIL`. The defect cannot be averaged away by other strong departments.

### IR-01 — Placeholder Or Fake Content

**Reject when:** player-facing text, documentation claimed as final, data, tests, scenes, or assets contain unfinished markers or fixtures.

**Detection:** source and runtime text scan for `TODO`, `TBD`, `FIXME`, `WIP`, `HACK`, `Lorem ipsum`, `placeholder`, `dummy`, `sample`, `coming soon`, `待补`, `待定`, `占位`, `测试文本`, `[insert`, `<fill`, isolated `...`, or an empty/meaningless line; zero-byte or undecodable required files; a repeated fixture returned as multiple distinct characters, branches, or scenes.

**Exclusion:** an audit tool may describe these patterns in its own source. They are forbidden in shipped copy, final documentation, production data, and reachable runtime paths.

### IR-02 — Generic AI Chicken Soup And Therapeutic Moralizing

**Reject when:** unironic player-facing copy uses generic advice, tidy moral closure, psych jargon, a universal “lesson,” or language that could be moved unchanged to any character, age, relationship, or project.

**Blacklist examples, including close paraphrases:**

- `爱自己才是终身浪漫的开始`
- `学会接纳不完美的自己`
- `愿你被这世界温柔以待`
- `一切都会好起来的`
- `你值得被爱`
- `成长就是学会和解`
- `先学会爱自己，才能被爱`
- `原来，我一直在等自己原谅自己`
- `治愈自己` / `疗愈内在小孩`
- `你肯定可以的，加油`
- English equivalents such as `love yourself first`, `you deserve to be loved`, `everything will be okay`, `heal your inner child`, and `accept your imperfect self`.

**Detection:** copy lint plus manual context review. A blacklist regex hit is an automatic failure. An unlisted sentence fails when it names an abstract lesson instead of a concrete action, object, time, or relational consequence; when it tells the player what to feel; or when it resolves a conflict with an aphorism rather than an event.

### IR-03 — Repeated, Redundant, Or Multi-Line Subtitles

**Reject when:** any supported viewport or accessibility text scale produces:

- two or more rendered subtitle lines for one cue;
- two or more simultaneously active subtitle blocks;
- overflow, clipping, auto-wrap, or collision with the subtitle safe area;
- more than 24 CJK-equivalent glyphs at 100% text scale, more than 16 CJK-equivalent glyphs at 125% or larger, or any cue wider than 90% of the subtitle-safe width;
- a reading rate above 9 CJK-equivalent glyphs per second, or a cue displayed for less than 1.0 second;
- the same normalized cue repeated within 10 seconds;
- a caption repeating static in-frame text verbatim without carrying a different spoken-audio event; or
- redundant stacked transcriptions of the same line by a dialogue layer, tutorial layer, or accessibility layer.

**Detection:** parse the runtime caption trace, compare it with rendered character/line boxes and retained frames at the narrowest supported viewport and at large-text scale, then OCR/visually confirm. One semantic caption may have a speaker marker, but the entire cue must still fit one rendered line.

### IR-04 — Tutorial Text Walls

**Reject when:** the main flow pauses to explain itself instead of teaching through the authored object or action.

This includes:

- an auto-opened tutorial/modal with more than two short sentences, more than 80 CJK-equivalent glyphs, or more than two simultaneous instruction groups;
- a control screen that requires more than one distinct action to dismiss;
- opening narration that explains controls, systems, or rules for more than 6 seconds;
- stacked instruction banners, HUD callouts, and subtitles that collectively narrate the same action; or
- a “how to play” card in the critical path rather than optional help/accessibility settings.

A single just-in-time cue of one short sentence is allowed. It must be proven non-blocking and must not duplicate another on-screen instruction.

### IR-05 — Missing, Silent, Synthetic, Or Reused Fake Audio

**Reject when:** a required sound or voice cue is absent or is represented by a non-functional substitute.

**Reject triggers:**

- a referenced stream path is missing, zero-byte, undecodable, or not packaged;
- a required human voice clip has duration below 0.25 seconds, mean RMS at or below `-50 dBFS`, peak at or below `-30 dBFS`, or all-zero PCM;
- a tone, beep, noise burst, placeholder loop, or fallback stream stands in for human dialogue;
- a human dialogue cue uses synthetic TTS or an outside recording when the stage requires the real corpus in `assets/audio/voices/`;
- the same file hash is assigned to different spoken lines, incompatible speakers, or multiple age bands as if it were distinct speech;
- a final recording, showcase video, or interactive route has no audio stream, a silent stream, or an audio duration differing from its picture by more than 0.15 seconds; or
- a voice cue exists on disk but is never connected to the runtime cue that the player experiences.

### IR-06 — Stubbed Or Unimplemented Production Functions

**Reject when:** a reachable production path contains an empty body, `pass` stub, `not implemented`, fixed dummy response, fake success JSON, a hard-coded branch result, or a callable that returns a placeholder instead of performing the action.

**Detection:** scan production code for unfinished markers and empty bodies, trace every exported or player-reachable entry point, and execute the path. A test-only stub is allowed only when it cannot enter a production scene or package. “The real implementation is in another branch” is a fail.

### IR-07 — Unverified Or Dropped Godot Scenes

**Reject when:** a claimed player-facing `.tscn` cannot be imported, instantiated, entered through its real route, or observed in the live build; a referenced node/script/resource is missing; a generated scene silently loses nodes or owners; or the scene exists only in an editor screenshot.

**Required proof:** scene inventory, import result, instantiate count/path check, required signal/action smoke, clean headless boot, clean live boot, and at least one retained live capture at the stage-required viewport. A scene not in the manifest is not verified; a scene in the manifest without the proof fails.

### IR-08 — Dark Empty Voids And Dead Frames

**Reject when:** a live frame is blank or functionally unreadable.

Mandatory machine hard failures:

- transparent, pure-black, pure-white, or flat monochrome dead frame;
- mean luminance below `0.008`, dark-pixel ratio above `0.985` with luminance standard deviation below `0.015`, or a comparable dead-screen signature from the retained auditor;
- fully clipped exposure or no usable tonal separation over the scene.

Additional composition failure:

- more than 30% of the central 80% of the viewport is a contiguous near-black, low-detail region (luminance below `0.04` with no meaningful texture, gradient, depth cue, or foreground object);
- more than 35% of a non-modal gameplay viewport is one flat color across three consecutive sampled frames with no intentional transition; or
- no readable focal subject, no foreground/midground depth separation, or an empty dark stage standing in for an authored room.

An intentional night scene passes only when it retains material separation, local light, recognizable environment detail, a readable focal action, and the required contrast. A dim modal backdrop is allowed only when the modal itself has real content and meets contrast/readability gates.

### IR-09 — Word-Tile Throwbacks

**Reject when:** the playable fiction is presented mainly as detached text chips, word banks, or selectable tiles.

**Examples:**

- three or more detached text rectangles arranged as a grid, inventory, row, or selectable bank;
- tap-to-complete-a-sentence word puzzles, drag-a-chip-to-a-slot UI, score/coin/star rewards attached to words, or bouncing rectangular word blocks;
- a dark generic stage with rectangular text buttons as the emotional core; or
- reuse of old `WordBoard`/tile chrome, tile borders, tile physics, or tile-grid interactions as the main experience.

**Diegetic exception:** a handwritten note, letter, journal page, receipt, chat screen, paper scrap, or other physically authored story object is not a word tile when it has a narrative owner, physical/world placement, and contextual action. Utility menus may use ordinary controls; that does not license a word-bank core.

### IR-10 — Test Fabrication, Suppression, Or Scope Laundering

**Reject when:** green results are manufactured or coverage is overstated.

Examples include skipped/todo tests, expected-failure acceptance, `|| true`, suppressed warnings, logs filtered to hide errors, test-only shortcuts, direct mutation of internal state instead of the public route, mocked completion where the real path is required, an unpinned working tree labeled clean, exact capture reuse, missing denominators, or calling a sampled smoke test “all branches.”

An honest failure is recoverable. A fabricated pass is an immediate stage failure.

## 4. Department-Specific Hard Gates

Gate IDs below are mandatory (`HARD`) when within the stage scope. A department advances only when all of its stage-applicable gates pass.

### 4.1 Product Department

The Product gate rejects defensive-code bloat and vague emotional intentions. Product owns the sharpest, simplest statement of what the player does, notices, loses, can refuse, and should later recognize.

#### P-01 — Observable Emotional Contract

Each core beat and feature must define all of the following:

- the concrete trigger and player action;
- the immediate sensory response;
- the delayed residue in the next scene, object, relationship, save state, or ending;
- the player's legitimate refusal, silence, or non-reconciliation path where the scene permits one;
- the wrong/overreaching behavior that the experience must not reward;
- an observable acceptance signal and where it is verified.

`The player should feel moved`, `warm`, `healed`, or `seen` is not an acceptance criterion.

**Pass gate:** 100% of core beats have the six fields above; every feature ID has one owner and one evidence path; no core beat depends on narrator explanation to make sense.

#### P-02 — Single Source, No Bloat

**Pass gate:**

- zero mirrored mutable fields for one invariant;
- one authoritative owner for each state and one defined propagation path;
- external/network/user/data boundaries are validated once; internal helpers trust the resulting invariant;
- zero unpublished compatibility shims, speculative locks, arbitrary clamp-to-default behavior, catch-all exception handlers, or silent fallbacks;
- any retained compatibility layer names its external compatibility target and removal condition;
- every required feature has at most one authoritative configuration source and a direct path from source to runtime; and
- no defensive package exists only to hide an unverified upstream contract.

#### P-03 — Scope And Experience Red Team

**Pass gate:**

- 100% of P0/P1 features map to a narrative beat, UI/scene, runtime consumer, test, and evidence artifact;
- zero orphan feature IDs and zero unowned “nice to have” additions in the critical path;
- zero unresolved choices that would change architecture, external contract, or emotional meaning;
- the experience does not become a dashboard, score, therapy lesson, checklist, or moral test;
- a tired first-time player can identify the next concrete action without reading a tutorial wall; and
- every feature survives the question: “If this were removed, would a player-observable beat disappear?” If not, it is scope bloat.

#### Product Stage Escalation

| Stage | Required Product proof |
|---|---|
| **1B** | Authoritative P0/P1 scope and acceptance denominators exist; 100% of core beats carry the P-01 contract; the single-source map exists; zero unresolved critical architecture/meaning choices in delivered scope. |
| **2** | 100% of in-scope feature IDs resolve to implemented scenes/systems/tests; zero unlinked feature IDs; no blocked critical spec omitted from the handoff. |
| **3** | 100% of beats are observed in the integrated build across every declared demographic branch; zero “intended but unobserved” claims; zero silent fallback or defensive shim discovered at runtime. |
| **4** | 100% of release acceptance rows pass at the release hash; zero open P0/P1 experience defects; every exclusion is named in the release scope; zero spec-to-build drift. |

### 4.2 Narrative And Script Department

The Narrative gate demands lived-in contemporary Chinese film dialogue with subtext, specific people, and real consequences. Clever prose is not a substitute for audible behavior.

#### N-01 — Lived-In Chinese Cinema Dialogue

Every scene and branch must carry a speaker, age/context, place/time, concrete everyday referent, subtext, and actual relational consequence. Dialogue must sound speakable rather than like a literary essay.

**Mandatory blind-read test:** primary and adversarial auditors read the scene cold, then listen to the real voiced cue. Each independent review scores 1–5 on:

1. concrete contemporary detail;
2. spoken rhythm and natural interruption;
3. subtext without explanation;
4. demographic/relationship specificity;
5. zero cringe/moralizing.

**Pass gate:** each scene's five-dimension mean is at least 4.0, no dimension is below 3, and no IR-02 hit exists. A line that can be moved to a different character without changing its meaning or action fails specificity.

#### N-02 — Zero Cringe, Lint, And Read-Aloud

**Pass gate:**

- zero hits from the IR-02 lexicon and concrete equivalents;
- zero psych-diagnosis labels, forced reconciliation, therapist voice, virtue performance, or “lesson learned” closing narration;
- no character exists only to deliver the theme;
- no two consecutive lines are polished aphorisms or matched slogan couplets;
- every claim is anchored to a concrete object, action, memory, timing, or relationship fact; and
- all spoken lines pass the read-aloud review at least once against the actual voice cue.

#### N-03 — Real Branching Consequences

The story graph is machine-readable and contains every declared branch. A branch is real only if the player can observe a different downstream state.

**Pass gate:**

- 100% of advertised branch points have at least two materially different downstream outcomes;
- each outcome differs in at least one observable layer: later dialogue, prop/world state, voice cue, journal entry, saved record, access to a next beat, or ending;
- no branch differs only by a label, color token, score, or hidden counter;
- every consequence reference resolves to an existing node/state/consumer; zero unreachable nodes and zero dead ends;
- every conflict arc has a real refusal, silence, boundary, or non-reconciliation path (or a cited scope proof why that path is inapplicable); and
- at least one delayed consequence recurs after the immediate scene when the narrative promises memory.

#### N-04 — Subtitle And Copy Budget

**Pass gate:**

- 100% of cues render as exactly one line and no more than one active authored caption layer;
- default text scale: at most 24 CJK-equivalent glyphs and never more than 90% of subtitle-safe width;
- large text at 125% or greater: at most 16 CJK-equivalent glyphs and never more than 90% of subtitle-safe width;
- reading rate no greater than 9 CJK-equivalent glyphs per second; minimum display 1.0 second;
- zero repeated normalized cues within 10 seconds;
- zero captions that merely duplicate static in-frame UI or a visible note; and
- zero overlap, clipping, wrapping, missing ink, or speaker/pronoun mismatch.

#### N-05 — Demographic And Cultural Accuracy

**Pass gate:**

- zero unconfirmed gendered pronouns, kin terms, occupation/living arrangements, or family assumptions;
- every declared demographic branch has a distinct, plausible lived context rather than swapped labels or rewarmed generic lines;
- no stereotype replaces an observed person;
- child, teen, young adult, adult, middle-aged, and elderly branches use age-appropriate rhythm, vocabulary, references, and silence where those bands are in scope; and
- every line retains source, scene, speaker, branch, subtitle, and voice-cue IDs.

#### Narrative Stage Escalation

| Stage | Required Narrative proof |
|---|---|
| **1B** | Character/story bible and branch graph exist; 100% of declared nodes have speaker/context/outcome contracts; zero empty branch nodes; IR-02 lint is installed. |
| **2** | 100% of in-scope scripts and variants are authored; every branch contract resolves; all scenes pass the blind-read threshold; zero N-01–N-05 violations. |
| **3** | Integrated runtime observes 100% of branch consequences; captions/voice align; zero repeated or multi-line cues; real read-aloud evidence for all in-scope arcs. |
| **4** | Script and subtitle set are frozen to the release hash; every final cue is listened to and matched; zero cringe, formulaic closures, forced reconciliation, or subtitle-budget failures. |

### 4.3 Art And Scene Department

The Art gate rejects generic “warm beige AI room” imagery, flat stages, dark voids, stock contemporary-Chinese signifiers, and editor-only proof. Warmth must come from specific material life and layered light.

#### A-01 — Real Contemporary Chinese Warmth

Each hero environment and major scene must have at least three concrete life markers from different categories:

- material/furniture/climate detail;
- food, household object, object wear, or everyday utility;
- time-of-day/weather/light evidence;
- a region/class/generation-specific lived cue that is not a tourist cliché.

**Pass gate:** 100% of hero scenes carry these markers; no blind “Chinese skin” on a generic Western/Japanese/Korean set; no single beige filter is used as cultural specificity; no character or prop is an unexplained stock sticker; and a reviewer can name the time, room function, occupant activity, and emotional pressure from the frame without dialogue.

#### A-02 — Layered Atmosphere And Lighting

**Pass gate:**

- every gameplay/hero shot has readable foreground, midground, and background separation or an intentional silhouette composition with equivalent depth;
- at least two motivated light contributors (for example practical + bounce/fill, window + rim, screen + room fill);
- distinct material roughness/specular behavior; no uniform plastic sheen;
- a visible warm/cool relational beat or equivalent authored color script;
- all declared time/weather/focus phases have a lighting state, transition rule, and retained capture; if the narrative spans a day cycle, at least four distinct phases are required;
- no light state is tied to player performance, hesitation, or moral correctness; and
- zero flat, untextured geometry covering more than 25% of the central viewport except intentionally authored paper, sky, shadow, or modal surfaces.

#### A-03 — Complete Scene And Asset Coverage

**Pass gate:**

- 100% of declared rooms, cameras, transition states, lighting phases, endings, and demographic-critical scene states exist in the asset/scene manifest;
- every manifest row maps to a live scene state and a capture;
- zero missing required assets, zero placeholders, zero orphan art files presented as used, and zero reused captures standing in for different states;
- no scene is considered complete from a static Blender/editor image alone; and
- assets are normalized for the target budget and renderer without losing the authored look.

#### A-04 — Live Hardware-GPU Verification And Readability

**Pass gate:**

- every required capture comes from a running build with a non-headless display server and a hardware renderer;
- evidence records renderer string, GPU, viewport, OS, build hash, scene/state ID, and capture SHA-256;
- software renderers such as `llvmpipe`, `lavapipe`, or `swiftshader` satisfy neither hardware-GPU proof nor final `PASS`;
- zero IR-08 dead/void frames; zero auditor hard failures; zero required visual `WARN`;
- body/dialogue text contrast is at least `7.0:1`; UI/auxiliary text is at least `4.5:1`; large text is at least `3.0:1`;
- non-modal HUD/edge occlusion stays within the retained auditor's limits (currently 28% HUD estimate and 26% edge threshold); modal content stays within its documented 42% modal limit; and
- no subtitle, journal, note, receipt, or critical prop clips or changes line count at any supported viewport/text scale.

#### A-05 — Anti-Pastiche Review

Primary and adversarial reviewers score 1–5 on:

1. contemporary specificity;
2. material warmth without beige sameness;
3. layered light and atmosphere;
4. composition/depth;
5. tactile and narrative coherence.

**Pass gate:** mean at least 4.0 for every hero scene, no dimension below 3, zero generic AI-art signature, and zero word-tile lookalike core.

#### Art Stage Escalation

| Stage | Required Art proof |
|---|---|
| **1B** | Art bible, palette/lighting plan, camera/room/asset denominators, and provenance rules exist; at least one representative foundation scene has a live hardware-GPU capture and a reproducible capture command. |
| **2** | 100% of in-scope art assets and scenes exist; all delivered gameplay/hero scenes have live GPU captures; zero missing/placeholder/known-flat scenes. |
| **3** | 100% of declared scene-state, lighting, transition, ending, and demographic-critical captures exist from the integrated build; all supported viewport/text-scale variants pass. |
| **4** | Final golden set is at the exact release hash: 100% of the declared matrix and at least 24 retained live-GPU frames; zero dead frames, dark voids, contrast failures, occlusions, pastiche failures, or word-tile throwbacks. |

### 4.4 Voice And Audio Department

The Voice/Audio gate verifies that the experience uses real multi-age human voices from the repository's voice corpus, with an honest speaker manifest, coherent playback, and non-empty shipped streams.

The required source root is `assets/audio/voices/`. The current verified bands are:

`01_child`, `02_teen`, `03_young_adult`, `04_adult`, `05_middle_aged`, `06_elderly`, and `07_cantonese`.

The six numbered age bands are the floor for multi-age coverage. `07_cantonese` is required whenever a Cantonese branch, speaker, or locale is in release scope.

#### V-01 — Real Source Binding And Age Coverage

**Pass gate:**

- 100% of in-scope human voice cues resolve to an actual, packaged audio file under `assets/audio/voices/` (or an explicitly traced derived/encoded copy with the original source path and license);
- the manifest records cue ID, transcript, age band, presentation/variant, speaker identity, source path, source license/metadata, duration, and SHA-256;
- every active age band has real used speech, and all six numbered age bands are used by Stage 4; if no scripted character exists for an in-scope band, the release scope must prove why yet must not claim multi-age coverage;
- at least two distinct, non-identical source clips from each active numeric age band are used where multiple lines are authored, proving the band is not represented by one repeated file;
- a named character keeps one verified speaker identity across its lines and scenes;
- a file-number suffix is not accepted as proof of speaker identity; use source-speaker metadata or a listened identity mapping;
- no age band is faked by merely relabeling or pitch-shifting another band; and
- source licenses and provenance are preserved in the delivery documentation.

#### V-02 — Non-Empty Human Audio

**Pass gate:**

- every required clip decodes successfully;
- every required human clip is at least 0.25 seconds long, not all-zero, has mean RMS above `-50 dBFS`, and has peak above `-30 dBFS`;
- zero missing imports, missing runtime paths, zero-byte assets, dead resources, or unreachable cue mappings;
- no beep, tone, noise, placeholder loop, TTS, or external synthetic voice is used as a substitute for real human speech when this gate applies;
- no identical hash is reused as different dialogue, different demographic speakers, or different age identities; and
- the runtime actually plays the mapped cue at the player-visible event.

#### V-03 — Cohesive Voice UX And Mix

**Pass gate:**

- the same character/scene chain does not change voice identity without a narrative cause;
- voice remains intelligible against the music bed (target at least 10 LU above the bed during dialogue unless an intentional, documented masking event is part of the scene);
- same-speaker cue loudness stays within 3 LU; all dialogue cues stay within 6 LU; true peak is no higher than `-1.0 dBTP` and never exceeds the repository's hard ceiling of `-0.3 dBFS`;
- cue starts/ends are click-free and transitions do not hard-cut during a sentence;
- captions lead/trail audible speech within 100 ms;
- mute, low-audio, and accessibility paths preserve the semantic event with a one-to-one visual cue;
- save/load, retry, interruption, and exit do not leak players, replay unintended speech, or leave a voice stuck; and
- no spoken cue is hidden under a modal, tutorial wall, or overlapping line that violates the one-active-caption rule.

#### V-04 — Final Streams And Transcript Alignment

**Pass gate:**

- every packaged route and final showcase/video has at least one decodable audio stream;
- final audio is non-silent, duration-aligned within 0.15 seconds of picture, contains real speech/music/ambience as authored, and has no clipped/empty delivery segment;
- 100% of voiced cues have matching transcript/caption text after normalization;
- 100% of in-scope age bands and language branches have retained listened evidence; and
- zero missing streams, silent tracks, placeholder voices, or off-corpus human voices remain in final packages.

#### Voice/Audio Stage Escalation

| Stage | Required Voice/Audio proof |
|---|---|
| **1B** | Complete voice source inventory across all seven folders; speaker/age/language provenance method; cue-to-asset denominator; at least one decoded non-empty sample per active age band; voice-UX, timing, mute-equivalence, and loudness contracts; working runtime audio probe. |
| **2** | 100% of authored voice cues are mapped to valid source files; all active age/speaker slots have stable identity entries; zero unmapped cues, silent clips, hash double-claims, or outside-corpus human speech. |
| **3** | Real voices play in the integrated build; 100% of route cues trigger; 100% voice-caption alignment; measured loudness, timing, ducking, mute equivalence, and lifecycle checks pass; full six-band coverage (plus Cantonese if in scope). |
| **4** | Final package/video streams are non-empty and duration-aligned; final cue manifest is hashed to the release; 100% of final cues and age/language branches are listened/verified; zero substitutes, silent streams, sync failures, or voice-UX failures. |

### 4.5 Godot Engineering Department

The Engineering gate enforces clean, typed, modular GDScript and proof that Godot scenes actually load, run, render, and shut down. A clean parse alone is not a pass.

#### E-01 — Modular Typed GDScript And No Defensive Bloat

**Pass gate:**

- domain/state logic lives in pure `RefCounted` or equivalent testable units with no scene-tree dependency;
- scene controllers/UI coordinate their own surface and do not own unrelated gameplay state;
- public APIs carry doc comments; declarations and signatures are statically typed; dynamic untyped dictionaries/arrays are narrowed at their boundary;
- gameplay/balance values are data-driven rather than buried in magic constants;
- no production script exceeds 600 lines and no production function exceeds 80 lines; any temporary exception is listed in the audit and must be gone by Stage 4;
- no single monolithic state-machine script, no hard-coded level-index business branch, and no business/visual node in an Autoload unless its single responsibility is documented;
- validation occurs once at external boundaries; internal helpers do not add duplicate “just in case” guards;
- zero unpublished compatibility shims, mirrored state, swallowed errors, catch-all fallback behavior, `pass`-only reachable functions, or speculative concurrency controls; and
- no stale compatibility code remains after an internal contract changes; only a named external compatibility target with a removal condition may remain.

#### E-02 — Zero-Error, Zero-Warning Godot Verification

Run all of the following against the exact project state and retain full stdout/stderr:

1. clean import (`godot --headless --import` or the repository-equivalent clean import);
2. check-only parse/type verification for every changed production script;
3. scene instantiate/required-node verification;
4. headless boot and route smoke;
5. live hardware-GPU boot and route smoke;
6. exit/shutdown verification.

**Pass gate:**

- every command exits `0`;
- zero `ERROR`, `SCRIPT ERROR`, `Parse Error`, `WARNING`, `ObjectDB`/`Resource still in use`, missing-resource, orphan-node, invalid-owner, or leak messages;
- the exact Godot version matches the project pin; and
- the full log is preserved without suppression, warning downgrade, or selective grep.

The Godot-guidance note that some ObjectDB/RID warnings may be benign does not relax this project gate. The stage requirement is zero warnings.

#### E-03 — Scene Integrity

**Pass gate:**

- 100% of player-facing scenes in the manifest exist, import, instantiate, acquire required nodes, connect required signals, and reach their real entry state;
- generated scenes validate owner chains and packed-node counts; no node drop is accepted;
- no `.gdignore`, stale `.godot` cache, missing imported resource, broken remap, or orphan exported dependency is required to hide an error;
- empty/placeholder scenes are forbidden;
- all delivered scenes have at least one headless instantiate/boot proof and, once visually player-facing, one live GPU capture; and
- every scene ID maps to a source, a runtime route, a test, and an evidence artifact.

#### E-04 — Runtime Lifecycle And Save/Restart Integrity

**Pass gate:**

- start, branch, scene switch, save, load, restart, settings change, language/text scale, mute, exit, and return-to-title paths run without error or warning;
- tracked tweens/resources/audio/players are released; no post-free callback or leaked player/resource remains;
- no direct quit bypasses the project's required shutdown contract;
- save data is attributable to the authoritative owner and survives restart without duplicated mirror state; and
- repeat starts and route transitions do not accumulate listeners, nodes, audio players, or capture state.

#### E-05 — Build And Release Portability

**Pass gate:**

- a clean checkout plus clean import cache builds every target declared for release;
- no artifact depends on a developer's global path, cached `.godot`, unpinned plugin, network resource, or manual editor click;
- each exported package launches from its final location, offline, at stable exit/restart;
- the build/version/hash is visible in logs and matches the audited commit; and
- all platform-specific failures are fixed at the common source, not bypassed by a target-only dummy stub.

#### Engineering Stage Escalation

| Stage | Required Engineering proof |
|---|---|
| **1B** | Clean skeleton imports and boots headless plus live GPU with zero errors/warnings; architecture boundary, scene manifest, typed GDScript rule, and reproducible commands exist; no placeholder production code. |
| **2** | 100% of in-scope modules and scenes are implemented; every changed script passes check-only; module unit/integration tests pass; zero stubs, missing resources, scene drops, or script/function hard-limit breaches. |
| **3** | Integrated headless and live boots are clean; all declared routes traverse the build; save/restart/exit are clean; zero runtime errors/warnings or leaks; all scene-state live captures are tied to the build. |
| **4** | Clean-checkout/clean-cache build succeeds for every declared target; each package boots offline, passes lifecycle/route smoke, and exits cleanly; zero errors/warnings, stale cache dependencies, placeholders, or unverified scenes; final package hashes match the release record. |

### 4.6 QA Department

QA owns the denominator, the automated route execution, the live visual matrix, the subtitle trace, and the final stream checks. A sampled smoke test is not “all branches.”

#### Q-01 — Complete Demographic And Narrative Playtest

The authoritative branch matrix must enumerate every branch that can change copy, art, voice, UI, presentation, audio, save state, prop, journal record, accessibility, or ending.

**Pass gate:**

- 100% of declared narrative routes and demographic presentation branches are represented in the matrix;
- every valid intersection between demographic and narrative dimensions that changes output is enumerated; the auditor cannot shrink the denominator to a convenient sample;
- every cell executes from the public boot/input path through the real choices to a terminal result, then through save/load or restart and clean exit where applicable;
- a branch is not covered by a static fixture, direct internal assignment, or “same code path” assumption;
- two deterministic reruns with the same seed/input produce the same reported outcome;
- zero errors, warnings, dead ends, unreachable nodes, unhandled fallbacks, missing outputs, or wrong endings; and
- for the current v8-derived baseline, the known dimension floors are six numbered age bands, every shipped presentation variant, and the 64 route cells; any v9 matrix that keeps those dimensions must preserve all declared intersections.

An empty matrix, an unlisted branch, a skipped demographic cell, or a missing expected count is `FAIL`.

#### Q-02 — Live GPU Screenshot Matrix

**Pass gate:**

- the capture matrix covers 100% of declared scene, camera, lighting, transition, ending, HUD, and demographic-critical states;
- every required supported viewport and large-text state has at least one retained capture;
- every capture is from the live hardware-GPU build, never a headless or editor stand-in;
- capture metadata and SHA-256 are present; distinct states do not reuse one capture;
- a minimum 24-frame golden set is retained where the project requires a showcase/visual proof set, in addition to any larger declared matrix;
- zero corrupted images, wrong resolutions, dead screens, dark voids, contrast failures, occlusions, missing focal subjects, or word-tile throwbacks; and
- the capture command is deterministic and does not depend on human live keyboard input or a one-off environment state.

#### Q-03 — Automated Subtitle Budget Check

Parse runtime caption events, not just the script file. For every cue, record ID, text, start/end time, speaker, viewport, font scale, safe rect, measured text rect, rendered line count, wrap count, active caption count, overlap count, and screenshot ID.

**Pass gate:**

- 100% of cues have exactly one rendered line and no overflow or clipping at the narrowest supported viewport and at 100% and 125%+ text scales;
- no cue exceeds 24 CJK-equivalent glyphs at default scale or 16 at large text, and every cue stays within 90% of subtitle-safe width;
- reading rate is at most 9 CJK-equivalent glyphs per second; display time is at least 1.0 second;
- at most one authored caption layer is active; no identical normalized cue repeats within 10 seconds;
- no subtitle duplicates a static on-screen sentence as a second transcription layer;
- subtitle timing is within 100 ms of the real voice cue; and
- `mute` and non-mute runs produce the same semantic accessibility cue without a second overlapping caption block.

#### Q-04 — Final Audio/Stream And Delivery Proof

**Pass gate:**

- every required voice cue and package has a real, decodable audio stream;
- final video/package audio is non-silent, duration-aligned within 0.15 seconds, and contains actual authored speech/music/ambience;
- the final cue manifest hashes match the packaged assets and transcript/caption mappings;
- all six numeric age bands are verified in use, plus `07_cantonese` where that branch/locale is shipped;
- no missing audio path, silent stream, reused hash, synthetic substitute, or unreachable cue remains; and
- the final demo, showcase video, docs, public repository, and other checklist deliverables are reconciled to the exact release build.

#### Q-05 — Test And Evidence Integrity

**Pass gate:**

- zero skipped, expected-failure, commented-out, weakened, or quarantined required tests;
- no test edits private runtime fields to bypass the real transition;
- every pass count has its denominator and is tied to the manifest, not a typed-in total;
- every full log is retained and checked for warnings/errors, not only a summary line;
- screenshots, logs, and audio metadata point to the same commit/build/hash; and
- a deliberate missing-file/corrupt-input negative test proves the validator actually fails rather than printing a green default.

#### QA Stage Escalation

| Stage | Required QA proof |
|---|---|
| **1B** | The complete branch denominator, scene-state denominator, caption denominator, and asset/voice denominators exist; the public-interface harness, live GPU capture probe, subtitle trace probe, audio probe, and negative tests exist; a real baseline run and its failures are recorded. |
| **2** | All module/unit/integration tests pass; every in-scope asset, scene, line, branch, and voice has a test or verifier; zero masked/skipped/stubbed verifiers; delivered scenes have live GPU captures. |
| **3** | 100% of branch cells execute on the integrated build; 100% of declared scene/lighting/UI states have live GPU captures; 100% of subtitle cues pass the budget; 100% of voice cues play and align; zero errors/warnings/leaks. |
| **4** | On the exact final release artifacts: clean-environment tests, 100% branch playtest, 100% final capture matrix, final subtitle trace, final audio/video stream audit, negative corruption test, and delivery-checklist reconciliation all pass with no missing or stale evidence. |

## 5. Stage Exit Matrix

The supervisor collapses all agent reports into the following matrix. A blank cell, missing department report, or missing denominator is `FAIL`.

| Stage | All six departments | Global instant rejects | Product / Narrative | Art / Voice | Engineering / QA |
|---|---|---|---|---|---|
| **1B** | Complete linked contract + denominator pack | `0` | P0/P1 scope and 100% beat/branch contracts | Art/voice inventory with live GPU and decoded voice baseline | Clean runnable skeleton + working audit harness with real baseline output |
| **2** | All in-scope modules complete | `0` | Frozen in-scope scripts, branch resolution, and consequence wiring | All in-scope assets/scenes captured; all voice cues mapped to real files | Modular typed code, all scenes verified, module tests and asset verifiers pass |
| **3** | One integrated build identity | `0` | All declared branches and emotional beats observed live | Full scene-state GPU matrix and full voice mix/caption/age coverage | End-to-end playtest, subtitle budget, lifecycle clean, zero warnings/errors |
| **4** | One frozen release identity across every artifact | `0` | Release acceptance matrix and final listening/read review | Final golden set, all targets, all ages, non-empty final streams | Clean build, all branches, all scenes, all subtitles, all packages, all hashes |

## 6. Exact Supervisor Audit Checklist Template

Every DeepSeek-V4.1-Flash auditor in Stage 1B, Stage 2, Stage 3, and Stage 4 uses this template without deleting required rows. Copy it into a new audit record named:

`docs/reboot_v9/supervision/audits/<stage>/<department>/<audit_id>.md`

Replace every `REQUIRED` field with observed data. Do not write prose in a status cell. Do not leave a cell blank; use `FAIL — UNPROVEN` when evidence is absent.

```markdown
# Supervisor Audit Record

## 1. Identity

- Audit ID: REQUIRED
- Stage: REQUIRED [Stage 1B | Stage 2 | Stage 3 | Stage 4]
- Department: REQUIRED [Product | Narrative/Script | Art/Scene | Voice/Audio | Godot Engineering | QA]
- Auditor: REQUIRED [DeepSeek-V4.1-Flash agent ID/name]
- Adversarial verifier: REQUIRED
- Scope: REQUIRED [artifact IDs and paths]
- Authoritative scope/release record: REQUIRED [path and exact section/line]
- Source commit SHA: REQUIRED
- Working tree clean: REQUIRED [YES / NO — reason]
- Build/package/artifact SHA-256: REQUIRED
- Audit timestamp UTC: REQUIRED
- Godot version: REQUIRED
- OS: REQUIRED
- Display server: REQUIRED
- Renderer: REQUIRED
- GPU: REQUIRED
- Evidence root: REQUIRED
- Prior audit ID (if rerun): REQUIRED [ID or NONE]

## 2. Verdict Summary

- Instant-reject scan result: REQUIRED [NONE / IR-IDs]
- Applicable hard gates: REQUIRED [integer]
- Hard gates passed: REQUIRED [integer]
- Hard gates failed: REQUIRED [integer]
- Gate IDs failed: REQUIRED [IDs or NONE]
- N/A gates with scope proof: REQUIRED [IDs or NONE]
- Missing required evidence: REQUIRED [integer and list or NONE]
- Stale evidence found: REQUIRED [integer and list or NONE]
- Unresolved primary/adversarial contradictions: REQUIRED [integer and list or NONE]
- Audit verdict: REQUIRED [PASS / FAIL]

`PASS` is valid only when instant rejects are NONE, every applicable hard gate is PASS,
the missing-evidence count is 0, the stale-evidence count is 0, and unresolved
contradictions are 0.

## 3. Instant-Reject Scan

| IR ID | Scope scanned | Command / inspection method | Hits | Evidence ID | Result |
|---|---|---|---|---|---|
| IR-01 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-02 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-03 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-04 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-05 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-06 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-07 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-08 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-09 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |
| IR-10 | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL] |

## 4. Department Gate Results

List every applicable department gate for this stage. All gates are HARD.

| Gate ID | Requirement | Command / inspection | Evidence IDs | Observed result | Status |
|---|---|---|---|---|---|
| REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED [PASS / FAIL / N/A] |

N/A is valid only with a scope-proof Evidence ID; otherwise write FAIL.

## 5. Stage Gate Results

Fill only the selected stage table. A missing row is an incomplete audit and therefore
FAIL.

### Stage 1B

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S1B-01 | Scope, P0/P1 acceptance denominators, and branch/content denominators are complete. | REQUIRED | REQUIRED |
| S1B-02 | Product, narrative, art, voice, engineering, and QA contracts are linked to the same IDs; zero orphan owners. | REQUIRED | REQUIRED |
| S1B-03 | Art/voice inventories record provenance; every item claimed as delivered exists and validates; future items are marked as future, not complete. | REQUIRED | REQUIRED |
| S1B-04 | Baseline Godot project boots headless and live GPU with zero errors/warnings; a reproducible scene/asset/scene manifest exists. | REQUIRED | REQUIRED |
| S1B-05 | Public-interface QA harness, live capture probe, subtitle probe, audio probe, and negative tests have real baseline output. | REQUIRED | REQUIRED |
| S1B-06 | All six department audit records are present, complete, and free of instant rejects in delivered scope. | REQUIRED | REQUIRED |

### Stage 2

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S2-01 | 100% of in-scope department deliverables exist and contain no placeholder, stub, TODO, or dummy output. | REQUIRED | REQUIRED |
| S2-02 | Product/narrative contracts, scripts, graph nodes, and branch consequences resolve end to end. | REQUIRED | REQUIRED |
| S2-03 | Art scenes/assets and real voice cues are complete, mapped, decoded, and non-empty. | REQUIRED | REQUIRED |
| S2-04 | Modules/scenes are implemented in typed modular GDScript; check-only, import, instantiate, headless tests, and live scene captures pass with zero errors/warnings. | REQUIRED | REQUIRED |
| S2-05 | Module QA coverage equals the authoritative denominator; no skipped/mock/private-state bypass remains. | REQUIRED | REQUIRED |
| S2-06 | Every department ID has a downstream consumer, a runnable proof, and a retained evidence reference; zero orphaned handoffs. | REQUIRED | REQUIRED |

### Stage 3

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S3-01 | Clean headless import and boot pass with zero errors/warnings. | REQUIRED | REQUIRED |
| S3-02 | Live hardware-GPU boot passes with zero errors/warnings and no dead/empty/void scene. | REQUIRED | REQUIRED |
| S3-03 | 100% of declared demographic/narrative branch cells execute twice deterministically through the public path. | REQUIRED | REQUIRED |
| S3-04 | 100% of required voice cues play real, non-empty, corpus-backed audio; all active bands are covered; mix/timing/mute/lifecycle pass. | REQUIRED | REQUIRED |
| S3-05 | 100% of declared scene/lighting/UI states have live GPU captures across supported viewports; zero visual/contrast/word-tile failures. | REQUIRED | REQUIRED |
| S3-06 | 100% of runtime subtitle cues pass one-line, width, reading-rate, timing, active-layer, dedupe, and large-text checks. | REQUIRED | REQUIRED |
| S3-07 | Start/save/load/restart/exit/switching pass with zero leaks, warnings, errors, or post-free callbacks. | REQUIRED | REQUIRED |
| S3-08 | Department coverage denominators and IDs agree; zero unresolved contradictions or stale evidence. | REQUIRED | REQUIRED |

### Stage 4

| Gate ID | Required result | Evidence IDs | Status |
|---|---|---|---|
| S4-01 | Release commit, package hashes, scene data, and every evidence record share one frozen release identity. | REQUIRED | REQUIRED |
| S4-02 | Clean checkout/cache import and export pass for every declared target; zero errors/warnings. | REQUIRED | REQUIRED |
| S4-03 | Every final package launches offline and passes its complete route/lifecycle matrix with zero errors/warnings. | REQUIRED | REQUIRED |
| S4-04 | Final golden set at the release hash covers 100% of the declared matrix and at least 24 live GPU frames; zero visual failures. | REQUIRED | REQUIRED |
| S4-05 | Final packages/video have non-empty audio streams, real voice coverage across all required ages, aligned transcripts, and pass subtitle UX. | REQUIRED | REQUIRED |
| S4-06 | Full regression and negative tests pass twice; zero skipped/masked/stale tests; full logs contain zero warnings/errors. | REQUIRED | REQUIRED |
| S4-07 | Demo, showcase video, docs, public repository, and every delivery-checklist item reconcile to the release hash with no gap. | REQUIRED | REQUIRED |

## 6. Evidence Index

| Evidence ID | Artifact path | SHA-256 | Commit/build | Created UTC | Producer | Full log path | Exit code | Inspected by |
|---|---|---|---|---|---|---|---|---|
| REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |

## 7. Measured Totals

Fill the rows relevant to the selected stage. Every denominator comes from an
authoritative manifest, not from the executed sample.

| Metric | Expected | Executed/observed | Passed | Missing | Evidence ID |
|---|---|---|---|---|---|
| Scope/feature IDs | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Narrative nodes/route cells | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Demographic presentation branches | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Demographic × narrative valid intersections | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Art assets/scenes/states | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Scene manifests/instantiated scenes | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Voice cues / source files | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Required age bands in use | REQUIRED [6 + Cantonese when in scope] | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Live GPU captures | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Subtitle cues | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Final build targets | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |
| Final video/package audio streams | REQUIRED | REQUIRED | REQUIRED | REQUIRED | REQUIRED |

## 8. Qualitative Review

### Narrative / Art Scorecard (when applicable)

| Scene or asset ID | Concrete detail | Spoken rhythm / material | Subtext / lighting depth | Demographic / cultural specificity | Anti-cringe / anti-pastiche | Mean | Evidence ID |
|---|---|---|---|---|---|---|---|
| REQUIRED | REQUIRED 1–5 | REQUIRED 1–5 | REQUIRED 1–5 | REQUIRED 1–5 | REQUIRED 1–5 | REQUIRED | REQUIRED |

Pass requires mean >= 4.0, no dimension below 3, and zero IR-02/IR-08/IR-09 hits.

### Primary Findings

- REQUIRED: observed result, not an intention.

### Adversarial Findings

- REQUIRED: counterexample attempted, result, and evidence; write NONE only after an
  explicit scan.

## 9. Failures

For every failed gate or instant reject:

### FAIL-REQUIRED

- Gate / IR ID:
- Exact file, scene, asset, branch, or log evidence:
- Trigger and reproduction path:
- Real player/system damage in one sentence:
- Minimum acceptance condition to clear:
- Evidence required after the fix:

If there are no failures, write `NONE — all applicable gates and scans passed`.

## 10. Declaration

- I inspected the listed evidence directly: REQUIRED [YES / NO]
- I executed or independently reproduced the required commands: REQUIRED [YES / NO]
- I verified the commit/build/capture hashes match: REQUIRED [YES / NO]
- I found no uninspected PASS claims: REQUIRED [YES / NO]
- Auditor declaration: REQUIRED [name + UTC timestamp]
- Adversarial declaration: REQUIRED [name + UTC timestamp]
- Final audit verdict: REQUIRED [PASS / FAIL]
```

## 7. Chief Supervision Roll-Up

The Chief Supervision owner consolidates every department record into the Stage Exit Matrix and keeps a separate list of all `FAIL — UNPROVEN` cells. The roll-up owner may not:

- replace a missing gate with a confidence statement;
- average a failed department against strong departments;
- count duplicate agent passes as additional evidence;
- change a capture, log, count, or status without rerunning the source proof; or
- label a sample as complete coverage.

The stage result is exactly:

`STAGE <1B|2|3|4> VERDICT: PASS` only when every applicable instant-reject scan, department gate, stage gate, denominator, artifact hash, and evidence row passes at the same stage identity. Otherwise the result is `FAIL`, with every failing Gate/IR ID and reproduction evidence attached.
