# Stage 1B Anti-Slacking Script Audit — Act III, Act IV & Cross-Act Continuity

## 1. Identity

- **Audit ID:** `S1B-ACT3-ACT4-CONTINUITY-20261226`
- **Stage:** Stage 1B — Foundation Lock
- **Department:** Narrative / Script
- **Auditor:** Stage 1B Anti-Slacking Script Supervisor (`workbuddy/deepseek-v4.1-flash`)
- **Adversarial verifier:** same auditor; independent counterexample pass recorded in §8
- **Scope (primary):**
  - `docs/reboot_v9/scripts/03_act3_being_loved.md` (653 lines, SHA-256 `ac0f42aa0389d35a92ad53a318d46372717bfe2fd4c21015c27fc4965b4516f2`)
  - `docs/reboot_v9/scripts/04_act4_love_others_finale.md` (977 lines, SHA-256 `b6e2c00e0d7acc85c6c19acfa1befd185a7d87a739eac832c0bff64f758e83aa`)
- **Cross-checked scripts:**
  - `docs/reboot_v9/scripts/00_prologue_huidao_dengxia.md` (540 lines)
  - `docs/reboot_v9/scripts/01_act1_love_self.md` (599 lines)
  - `docs/reboot_v9/scripts/02_act2_understand_love.md` (1,000 lines)
- **Authoritative references:**
  - `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` (§3 IR-01–IR-10, §4.2 N-01–N-05, §6 template)
  - `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`
  - `docs/reboot_v9/audio/00_VOICE_CAST_SUMMARY.md` (SHA-256 `742a79b4bc1824488e187e280015a8f15c755fe3392c684a21b599076db13933`)
  - `docs/reboot_v9/audio/04_full_voice_production_sheet.md` (SHA-256 `8daa4255e42b7124c4c1f3a824e6ab5a655a8faf5081abcd2bcf2a9c5e191fe3`)
- **Source commit SHA:** `3e2a449f7cb72942b5f827595b4107ae89036b56`
- **Working tree clean:** NO — `docs/reboot_v9/scripts/` and `docs/reboot_v9/supervision/` are untracked
- **Audit timestamp UTC:** `2026-12-26T15:18:10Z`
- **Godot version / OS / display / renderer / GPU:** N/A — document-only Stage 1B audit; no runtime capture is claimed
- **Evidence root:** `docs/reboot_v9/scripts/`, `docs/reboot_v9/audio/`, `/tmp/s1b_act3_act4_check.json`
- **Prior audit ID:** `S1B-SCRIPT-AUDIT-001` (`docs/reboot_v9/supervision/audit_s1b_scripts.md`), cross-checked; this audit adds the route-ID, prop-continuity, state-model and branch-wiring checks required by the current mandate

## 2. Verdict Summary

- **Binary Verdict:** `REJECT` (rubric equivalent: `FAIL`)
- **Instant-reject scan result:** `IR-05`, `IR-06`, `IR-10`
- **Applicable hard gates:** 5 (`N-01`–`N-05`)
- **Hard gates passed:** 0
- **Hard gates failed:** 5 (`N-01`, `N-02`, `N-03`, `N-04`, `N-05`)
- **Stage 1B gates failed:** `S1B-01`, `S1B-02`, `S1B-03`, `S1B-06`
- **Missing required evidence:** Act IV cue IDs / voice mapping / beat ledger; N-02 actual voiced read-aloud; N-04 runtime subtitle trace (Stage 2/3)
- **Stale evidence found:** none (scripts are untracked working-tree artifacts; hashes recorded below)
- **Unresolved primary/adversarial contradictions:** T5 character contradiction (`02:59` vs `03:94`); `voice_listen=finished` vs absent assignment; `keepsake_items` 0–3 cardinality vs `REQUIRE > 0` and `[0..2]` indexing

### Per-Script Verdict

| Script | Verdict | Summary |
|---|---|---|
| `03_act3_being_loved.md` | `REJECT (until fixed)` | Strong dialogue and boundary safety, but `yue_female_003.wav` is assigned to two incompatible lines/speakers (`03:132` vs `03:145`); `still_object` and `voice_listen=finished` have no assignment path; T5 posture contradicts Act II; `phone_face` drops `muted`. |
| `04_act4_love_others_finale.md` | `REJECT` | All route options are decorative: refusal/quiet choices are overridden by forced actions and unconditional results (`04:108-110` → `04:249`, etc.); `keepsake_items` dead-ends/overruns; journal contains forbidden `回家` and nonexistent actions; 0 subtitle/voice IDs; `voice_mode = null` violates its own enum. |

## 3. Instant-Reject Scan

| IR ID | Scope scanned | Command / inspection | Hits | Evidence ID | Result |
|---|---|---|---|---|---|
| IR-01 | 03 + 04 full text | `rg` scan for `TODO/TBD/FIXME/WIP/placeholder/待补/待定/占位/...` | 0 | E-04, E-05 | PASS |
| IR-02 | 03 + 04 player-facing strings; cross-check 00–02 | Python blacklist scan + manual context review | 0 player-facing blacklist hits; forbidden terms appear only in meta-rules | E-04, E-05 | PASS |
| IR-03 | 03 subtitle table + 04 `字幕：` lines | Python visible-char scan; official QA checker | 0 >22 chars, 0 >28 chars, 0 multi-line walls in authored text | E-04, E-05, E-10 | PASS (authoring level; runtime trace not yet available) |
| IR-04 | 03 + 04 | Manual inspection | 0 tutorial walls / control cards | E-04, E-05 | PASS |
| IR-05 | 03 audio table + audio production docs | `rg` + `sha256sum` + line comparison | **FAIL** — `03:145` assigns `yue_female_003.wav` to 阿珍's voice note while `03:132` and `01:101`/`02:107` assign the same WAV to the unrelated street line 「到時需要幫手就出聲」 | E-04, E-07, E-08, E-09 | **FAIL** |
| IR-06 | 04 routes, options, results, state transitions | Manual trace of all `route` / interface / result blocks | **FAIL** — hard-coded branch results; refusal/quiet options lead to the same forced action; `gesture_target` is write-only; `route_default`/`route_targets`/`quiet_choices` undefined | E-05 | **FAIL** |
| IR-07 | Script-only audit | N/A (no `.tscn` or runtime claim) | 0 | — | N/A |
| IR-08 | Script-only audit | No live frames; 03/04 contain lighting/silence rules only | 0 | — | N/A |
| IR-09 | 03 + 04 | Manual + `rg` for word tiles / `WordBoard` | 0; no word-tile mechanics | E-04, E-05 | PASS |
| IR-10 | 04 denominators, cue IDs, beat count, branch claims | Official checker + manual count | **FAIL** — Act IV has 0 beat headings, 0 subtitle/voice IDs, 57 un-ID'd `字幕：` occurrences, and an unverified `58` beat total (`04:976-977`); 03's declared cross-act outputs are not consumed by 04 | E-05, E-10 | **FAIL** |

## 4. Department Gate Results (Narrative / Script)

| Gate ID | Requirement | Command / inspection | Observed result | Status |
|---|---|---|---|---|
| N-01 | Lived-in Chinese cinema dialogue; five-dimension mean ≥ 4.0; no dimension < 3; every line has speaker/age/context/place/time/concrete referent/subtext/consequence | Manual blind read of 03/04 + scorecard in §8 | Act III text mean 4.4; Act IV text mean 3.8 (generic optional phrases `04:665-678,685-688,726-729`; speaker ambiguity `04:264-283,468-474`; missing per-line speaker IDs) | **FAIL** |
| N-02 | Zero IR-02 lexicon / psych labels / forced reconciliation; every claim anchored; all spoken lines read aloud against actual voice | Python blacklist scan + manual review | Zero IR-02 player-facing hits; no psych-diagnosis or forced-reconciliation copy; however `04:780` breaks the family-safety rule and final voiced read-aloud is not yet produced | **FAIL — UNPROVEN (static lint passes; actual voiced read-aloud missing)** |
| N-03 | Real branching consequences; every branch point has materially different downstream outcomes; zero dead ends; real refusal/silence paths | Trace every route option → next scene → result; state cross-check 03 ↔ 04 | **FAIL** — Act IV's advertised choices do not branch (see BLOCKER-1); 03 legal `still_object=none` dead-ends at 04:52 (BLOCKER-2); `voice_listen=finished` unreachable; Act III outputs never read by Act IV | **FAIL** |
| N-04 | One-line subtitles, ≤24/≤16 glyph budget, ≤9 glyphs/s, ≥1.0 s, dedupe, zero duplicate static UI/notes | Python char counts + official checker; timing trace unavailable | Authoring-level max is 12 chars (03) and 10 chars (04), 0 >22, 0 multi-line; however 04 has no subtitle cue IDs or per-cue timing, so the complete cue trace / reading-rate / large-text render gate is unproven | **FAIL — UNPROVEN (full runtime cue trace missing)** |
| N-05 | Demographic/cultural accuracy; every line retains source, scene, speaker, branch, subtitle and voice-cue IDs; age-appropriate bands; Cantonese coverage where shipped | ID/state/voice cross-check across 00–04 | **FAIL** — Act IV has no cue/speaker/branch IDs; `voice_locale` is declared in 03 but absent from 04; `yue_female_003` reuse violates voice uniqueness; route/track ID crosswalk missing | **FAIL** |

## 5. Stage 1B Gate Results (Script Scope)

| Gate ID | Required result | Observed | Status |
|---|---|---|---|
| S1B-01 | Scope, denominators, and branch/content denominators complete | Act IV beat count `58` unverified; Act IV has 0 beat IDs; route/track crosswalk across 00→01/02→03/04 missing | **FAIL** |
| S1B-02 | Contracts linked to the same IDs across departments; zero orphan owners | 03 uses `A3_*` IDs, 04 has none; 03's six declared Act IV outputs (`door_item`, `voice_listen`, `still_object`, `still_place`, `reply_mode`, `phone_face`) are absent from 04 | **FAIL** |
| S1B-03 | Inventories record provenance; recurring props/voices match existing assets | `yue_female_003` cross-line reuse; sponge→cloth wind chime; 阿珍保温桶→陈阿婆保温桶; finale omits 风铃/语音/便签; Qiao 碗→饭盒 | **FAIL** |
| S1B-04 | Baseline Godot boot / scene manifest / runtime proof | N/A — this sub-audit is script-only; runtime proof is outside this record's scope | N/A (scope exclusion) |
| S1B-05 | Public-interface QA harness / live capture probe / subtitle probe / audio probe | Official static checker ran and returned `REJECT`; runtime/audio probes are outside this sub-audit scope | N/A (script sub-audit; static checker run documented in E-10) |
| S1B-06 | All department audit records complete and free of instant rejects in delivered scope | This record exists, but IR-05 / IR-06 / IR-10 and N-01 / N-03 / N-04 / N-05 fail | **FAIL** |

## 6. Findings (Exact Line Citations)

### BLOCKER-1 — Act IV choices are decorative; refusal/quiet options are overridden by forced actions, and results are unconditional (`IR-06` / `N-03` / `P-01`)

- **Files:** `04_act4_love_others_finale.md:106-190,227-231,245-635`
- **Observed:**
  - `A4_REMEMBER_SOMEONE` offers refusal/silence options, but the following scene performs the opposite action unconditionally:
    - `04:108-110` (`去敲门 / 先不敲 / 只听一会儿`) → `04:249` (`玩家轻叩门三下。`)
    - `04:124-126` (`下楼去 / 明早再说 / 看看就好`) → `04:335` (`玩家伸手扶正红塑料凳。`)
    - `04:140-142` (`去阳台 / 先不动 / 收纸条`) → `04:401` (`玩家把花盆往里挪。`)
    - `04:156-158` (`陪到楼下 / 留份热饭 / 今天不出门`) → `04:458,464` (`玩家走近` / `玩家伸手扶住婴儿车一侧`)
    - `04:172-174` (`拍晚霞 / 先不上楼 / 关手机`) → `04:525,537` (`玩家按一下拍摄键` / `玩家把照片发给小顾`)
    - `04:188-190` (`给自己留 / 先睡觉 / 留一盏灯`) → `04:590,602` (`玩家倒一杯温水` / `玩家打开一盏微灯`)
  - `04:227-231` branches on `route_targets`, `quiet_choices`, and `route_default`, but none of those sets is defined anywhere in the file; `gesture_target` is assigned at `04:228,231` and never read again.
  - Within `A4_SMALL_GESTURE`, every interface block appears **after** the action it would supposedly control (`04:302-314`, `369-380`, `419-437`, `490-504`, `535-561`, `600-617`), and every result block (`04:318-322`, `384-388`, `441-445`, `508-512`, `565-569`, `621-625`) unconditionally sets `gesture_done = true`, `gesture_kind`, and `keepsake_item_added`. Example: Zhou already wrote and pressed the note (`04:414-422`), then offers `不署名 / 写名字 / 带回去` (`04:431-437`); Gu already sent the photo (`04:537`), then offers `只发照片 / 先撤回` (`04:559-561`); Qiao already placed the note (`04:496`), then offers `不留字` (`04:504`).
- **Trigger:** any Act IV route; e.g. choose `先不敲` on Chen route (`04:109`) → next scene still knocks (`04:249`); choose `关手机` on Gu route (`04:174`) → next scene still takes and sends photo (`04:525,537`).
- **Real player/system damage:** players who choose refusal/silence are forced into the exact action they declined; advertised branches produce no observable difference, violating `N-03` ("no branch differs only by a label") and `N-03`'s refusal/silence requirement.
- **Minimum acceptance condition to clear:** define `route_targets` / `quiet_choices` / `route_default` per route; put each choice before the action it controls; give each option a materially different observable outcome (action, prop, sound, journal entry, or refusal ending); consume `gesture_target` or remove it.

### BLOCKER-2 — Act III→IV legal path dead-ends; `keepsake_items` has contradictory cardinality and dual variable names (`N-03` / `P-02` / `S1B-01`)

- **Files:** `03_act3_being_loved.md:59-63,103-110,439-447,505`; `04_act4_love_others_finale.md:15,23,46,52,65-86,321,387,444,511,568,624,736-740,770`
- **Observed:**
  - `03:110` and `03:447` explicitly make `still_object = none` legal ("三件都没有时……`still_object = none` 合法"); `still_object` is declared at `03:61` and `03:105` but **never assigned by any scene/choice** (the scene 3.04 choices at `03:463-465` only assign `still_place`).
  - `04:52` requires `REQUIRE len(keepsake_items) > 0`, so a legal all-empty Act III state cannot enter Act IV.
  - `04:15` declares `keepsake_items = [本局实际留下的 3 件生活物]`; `04:46` says "桌上有……3 件生活物"; `04:23` says fewer than three is allowed; `04:65,75,85` unconditionally index `keepsake_items[0]`, `[1]`, `[2]`; `04:321` etc. write to a differently named variable `keepsake_item_added` that is never appended to `keepsake_items`.
  - `03:103-108` declares six outputs for Act IV to read (`door_item`, `voice_listen`, `still_object`, `still_place`, `reply_mode`, `phone_face`); none of those identifiers appears in 04 (`rg` result: 0 hits). `03:505` writes singular `keepsake`, while 04 uses plural `keepsake_items`.
- **Trigger:** Act III ends with `still_object = none` (legal per `03:110,447`) → Act IV `REQUIRE len(keepsake_items) > 0` (`04:52`) blocks entry; or 1–2 keepsakes → `ITEM_B`/`ITEM_C` (`04:75,85`) read missing indices.
- **Real player/system damage:** a legitimate non-hoarding path dead-ends before the finale; 1–2 item paths crash or render empty echoes; items earned in Act IV (`小碗与两瓣蒜`, `包好的风铃`, `留给乔乔的饭盒`, `晚霞照片`, `温水与微灯`, `很短的语音`, `短句便签`, `折纸印章`) are disconnected from `keepsake_items` and cannot appear in `04:770`.
- **Minimum acceptance condition to clear:** define one canonical collection/derivation from Act III outputs to `keepsake_items` (no `keepsake` / `keepsake_items` / `keepsake_item_added` split); assign `still_object` at scene 3.02; make `04:52` accept the legal 0-item path or disallow `still_object = none` in 03; replace fixed `[0..2]` indexing with length-aware rendering; either consume all six `03:103-108` outputs in 04 or delete the "Act IV 读取" claims.

### BLOCKER-3 — Player-facing journal violates family lock and invents actions that do not exist (`IR-06` / `N-03` / `N-05` / family-safety hard invariant)

- **Files:** `04_act4_love_others_finale.md:24-27,776-795,959-963`
- **Observed:**
  - `04:24-27` and `04:959-963` forbid `回家` and family-voice mentions when `family_boundary_locked=true`; `04:780` contains `- 你把语音留到了回家。` (forbidden term + ungrammatical + no such action in 03).
  - `04:776` claims "手账只回放 3–5 件真实动作", but `04:781` (`你把冷水推开了。`) has no matching action in 00–04 (Act I only offers `推开纸` at `01:236`), and `04:788` (`你把碗叠好了。`) has no matching action in any script.
  - `04:784` (`你把语音听完了。`) depends on `voice_listen = finished`, declared at `03:59,104` but never assigned in `03:404-415` (the "听完" beat only offers replay/put-down).
  - `04:794` (`你没有回那条语音。`) can surface in a locked run that has an unprocessed family voice, contrary to `04:27` ("手账不得提及玩家未处理的家庭语音").
- **Trigger:** any Act IV finale hand账; locked run always sees `04:780` if the universal pool is rendered without gating; any run that chooses "先放门外"/"不碰" can still be shown `04:781`/`04:788` if the pool is not flag-filtered.
- **Real player/system damage:** a protected player sees `回家` in the finale, breaking the hard boundary promise; players see actions they never performed in a ledger advertised as "真实动作"; `语音听完了` is unreachable.
- **Minimum acceptance condition to clear:** remove `回家` from the ledger and gate `04:794` on non-family/unprocessed state; replace `04:781` and `04:788` with real state-backed actions; assign `voice_listen = finished` in 03 or remove `04:784`; attach an explicit state condition to every journal entry.

### BLOCKER-4 — Cantonese voice file reused for incompatible speakers/lines (`IR-05` / `N-05`)

- **Files:** `03_act3_being_loved.md:132,144-145,293,322,579-585`; `01_act1_love_self.md:101`; `02_act2_understand_love.md:107`; `audio/00_VOICE_CAST_SUMMARY.md:57,60,69`; `audio/04_full_voice_production_sheet.md:43,401`
- **Observed:**
  - `03:132` (`VO_YUE_HALL`) uses `assets/audio/voices/07_cantonese/yue_female_003.wav` for the street line 「到時需要幫手就出聲」; `01:101` and `02:107` use the same file for the same street line.
  - `03:145` (`azhen_yue`) reuses the exact same `yue_female_003.wav` as 阿珍's Cantonese voice-note anchor (`03:293,322,583-585`), a different speaker and different spoken lines.
  - `00_VOICE_CAST_SUMMARY.md:69` identifies `yue_female_003` as the recording of 「到時需要幫手就出聲」 (30–39 街坊); `:57,:60` require strict age/role separation; `04_full_voice_production_sheet.md:401` states 49 unique WAVs with zero cross-role overlap; `:43` locks `azhen` as 40–49 (`middle_female_020.wav`).
  - Separately, `chen_apo_yue` (`yue_female_005.wav`, `03:144`) and `azhen_yue` are not in the 14 locked foreground branches in `04_full_voice_production_sheet.md`.
- **Trigger:** `voice_locale = yue` on `zhen` route (`03:291-293,320-328,575-585`), or any run that also triggers `VO_YUE_HALL` (`03:132`).
- **Real player/system damage:** 阿珍's private voice note and the unrelated street call use the same recording/timbre; the same WAV is treated as two distinct lines/speakers, violating IR-05 and the audio sheet's zero-overlap rule; Cantonese route players hear the wrong speaker or line.
- **Minimum acceptance condition to clear:** assign a dedicated, verified Cantonese voice anchor for 阿珍 that is not used by any other line/speaker (or remove the 阿珍粤语 voice-note variant and keep Mandarin + Cantonese subtitle only); register any new Cantonese branch in the production sheet with a unique WAV; update `03:144-145` and the cue table.

### BLOCKER-5 — Route/track IDs change across acts without a crosswalk; T5 contradiction (`N-03` / `N-05` / `S1B-02` / `IR-10`)

- **Files:** `00_prologue_huidao_dengxia.md:436,440-445`; `01_act1_love_self.md:53-58`; `02_act2_understand_love.md:55-60`; `03_act3_being_loved.md:56,68-73,90-95`; `04_act4_love_others_finale.md:13`
- **Observed:**
  - 00 defines `route_hint` as `route_owe_fear` / `route_low_battery` / `route_half_sentence` / `route_care_others` / `route_evening_empty` / `route_family_overlay` (`00:440-445`); no mapping to `T1..T6` or to Act III/IV `route` exists.
  - 01/02 use `T1_HARD_CARRY`–`T6_FAMILY_LOCK` (`01:53-58`, `02:55-60`). In 02, `T5_SUNDAY_EMPTY` is 彭哥 + 陈阿婆 (`02:59`) and `T6_FAMILY_LOCK` is 小顾 / 邻里 overlay (`02:60`).
  - 03 introduces a separate character-route enum `route ∈ {chen, zhen, zhou, qiao, gu, self}` (`03:56`), mapping `gu` = 小顾 and `self` = 彭哥 (`03:68-73`), while still using `T1..T6` as "隐式姿态" (`03:90-95`). Its T5 row says `小顾把见面从今晚拿掉` (`03:94`), reassigning T5 from 彭哥/陈阿婆 (Act II) to 小顾 (which is route `gu`).
  - 04 uses only `route` (`04:13`) and contains no `T1..T6` / `route_hint` references.
- **Trigger:** any Act I/II state carrying T5 into Act III, or any implementation that tries to map `route_hint`/T-tracks to Act III/IV `route`.
- **Real player/system damage:** implementers cannot determine whether T5 maps to `self` (彭哥, per Act II) or `gu` (小顾, per Act III); the same player profile resolves to different mirror characters/actions depending on act; there is no canonical 6-way branch denominator across the five scripts.
- **Minimum acceptance condition to clear:** publish one explicit crosswalk (`route_hint → T1..T6 → route`), define whether T6/family lock is an overlay or a route, fix the T5 character attribution so 02/03 agree, and either carry `T1..T6` into 04 or explicitly retire them after Act III.

### RISK-1 — Act III cross-act state assignments and enum continuity are incomplete (`N-03` / `P-02`)

- **Files:** `03_act3_being_loved.md:46,59,61,104-108,110,404-415,439-447`; `01_act1_love_self.md:66`; `04_act4_love_others_finale.md:12-19`
- **Observed:**
  - `still_object` is never assigned (`03:61,105,110,439-447`).
  - `voice_listen = finished` is never assigned (`03:59,104,404-415`).
  - `phone_face` is inherited with `up / down / muted` (`03:46`; `01:66`), but `03:108` declares only `down / up` and `03:235` handles only up/down — a `muted` state from Act I/II is dropped or rejected.
  - `voice_locale ∈ {zh-CN, yue}` is declared in `03:58` and drives Cantonese variants (`03:291-304,575-585`), but `04:12-19` does not declare or consume `voice_locale`, and Act IV has no Cantonese variants.
- **Trigger:** player ends Act III with `still_object = none`, finishes the voice note without replay, or ends Act II with `phone_face = muted`; player selects `voice_locale = yue` before Act IV.
- **Real player/system damage:** Act IV cannot derive the chosen still object or "语音听完了" journal fact; `muted` phone orientation is lost; the Cantonese branch silently reverts to Mandarin in Act IV.
- **Minimum acceptance condition to clear:** assign `still_object` and `voice_listen = finished` in 03; add `muted` to 03's `phone_face` enum with an explicit behavior; declare and handle `voice_locale` in 04 or explicitly state Act IV is Mandarin-only with a scope note.

### RISK-2 — Act IV state machine has enum violations and undefined/unused variables (`P-02` / `N-03`)

- **Files:** `04_act4_love_others_finale.md:17-18,66,76,86,227-231,647,713-741,814`
- **Observed:**
  - `04:17` declares `voice_mode ∈ {mic, click, silence}`, but `04:647` sets `voice_mode = null`; options at `04:717-719` are `轻说一句 / 点一句 / 不说话`; `04:735-740` checks only `"mic"` and `"click"` and maps `ELSE` to `折纸印章`. `silence` is never assigned; silence/unknown falls into the fold branch.
  - `keepsake_exit` (`04:18`) is declared but never set or read; `actual_interactions` (`04:66,76,86`), `player_selected_short_phrase` (`04:814`), `route_default` / `route_targets` / `quiet_choices` (`04:227-231`) are undefined.
- **Trigger:** player selects `不说话` (`04:719`) or any non-mic/non-click path; player selects `带走一句` (`04:824`).
- **Real player/system damage:** a silent/non-speaking choice becomes a paper-fold keepsake or vanishes; `带走一句` has no defined selection source; the runtime cannot determine which mode was selected without inventing behavior.
- **Minimum acceptance condition to clear:** make `voice_mode` assignments conform to its enum (`mic/click/fold` or `mic/click/silence/fold`); map each option explicitly; define `actual_interactions` and `player_selected_short_phrase`; remove or implement `keepsake_exit`.

### RISK-3 — Recurring prop / spatial continuity mismatches between Act II and Act III/IV (`S1B-03` / `N-05`)

- **Files:** `02_act2_understand_love.md:421,444`; `04_act4_love_others_finale.md:120,330,341,347`; `00_prologue_huidao_dengxia.md:342,352,355`; `01_act1_love_self.md:6,35,94`; `02_act2_understand_love.md:6,133`; `03_act3_being_loved.md:6,68-69,181-182,280`; `04_act4_love_others_finale.md:241,387,453-496,511,736-740,770`
- **Observed:**
  - Wind chime: Act II wraps it with a **dishwashing sponge** (`02:421` 「洗碗海绵裹住」, `02:444` 「把滑开的海绵重新勒住」); Act IV repeatedly uses **cloth** (`04:120` 「风铃布料」, `04:330` 「风铃包布」, `04:341` 「风铃布角」, `04:347` 「把布边掖进去」). The wrapping material changes between acts.
  - Door-handle container: Prologue/Act I/II establish the door-handle 保温袋/保温桶/姜粥 as **阿珍's** (`00:342,352,355`; `01:35,94`; `02:133,453`); Act III gives 陈阿婆 a door-handle 保温桶 (`03:68,181,280`) while 阿珍 has half a sweet bun (`03:69,182`), with no reconciliation of the earlier container.
  - Finale list: `04:387` (`包好的风铃`) and `04:736-740` (`很短的语音`, `短句便签`, `折纸印章`) are not in the finale display list at `04:770` (`小碗、照片、折纸、饭盒、纸条、温水与微灯`). Qiao's `03:71` 粗瓷碗 becomes `04:479-496,511` 热饭/饭盒 without a transition.
  - Space / food handoff: `04:241` invents a `客厅` between the desk and the building, while Act I–III consistently establish an old rental room with no living room (`01:6`, `02:6`, `03:6`). On Qiao route, Qiao takes the elevator up and says `明早我放门口` (`04:488`), then the player `回屋，把留给乔乔的热饭放在门口` (`04:492`) with note `热饭在门口` (`04:496`) — the script never says whose door; if it is the player's door, the already-upstairs Qiao cannot receive it.
- **Trigger:** Zhen route wind-chime scene (`04:326-388`), Chen route (`03:68-280`), Qiao route (`04:453-496`), or any finale whose keepsake is 风铃/语音/便签.
- **Real player/system damage:** players see a sponge turn into cloth, 阿珍's container reassigned to 陈阿婆, an invented living room, an impossible hot-meal handoff, and earned keepsakes missing from the finale; prop/space provenance becomes inconsistent for art/audio handoff.
- **Minimum acceptance condition to clear:** choose one winding material (sponge or cloth) and describe it identically in 02/04; reconcile the 保温桶 owner and container; replace `客厅` with the established room/door/threshold geography; state whose door receives Qiao's meal and how Qiao gets it; add every `keepsake_item_added` value to the finale list or explicitly mark `04:770` as illustrative; map Qiao's 碗 to the 饭盒 or explain the container change.

### RISK-4 — Act IV lacks cue IDs, voice/audio table, beat ledger and version parity (`N-05` / `S1B-01` / `S1B-02`)

- **Files:** `04_act4_love_others_finale.md:1-6,838-953,976-977`; contrast `03_act3_being_loved.md:4,114-147,534-591,639-648`
- **Observed:**
  - `04:6` marks `Production draft v1.0`, while `01:4`, `02:4`, `03:4` are `v9.0`; 04 has no `上位依据` / reference to the script chain.
  - 04 has zero `speaker_branch_id`, zero reference WAV paths, zero audio bus assignments, and zero `A4_S*` subtitle IDs; `04:838-953` lists plain `字幕：` lines (57 `字幕：` occurrences across the file, duplicated between scenes and appendix), without IDs.
  - 04 has 0 beat headings and no per-beat denominator; `04:976-977` asserts `节拍总数：58` without a breakdown (03 has a per-scene beat table at `03:639-648`).
- **Trigger:** Stage 2 audio/subtitle/QA handoff of Act IV; any machine check of cue IDs, reading rate, branch denominator, or voice mapping.
- **Real player/system damage:** Act IV dialogue cannot be bound to verified voice cast, subtitles cannot be traced through the cue budget, and the claimed 58-beat denominator cannot be reconciled; version drift breaks release identity.
- **Minimum acceptance condition to clear:** align Act IV version/status and upstream references to v9.0; add `A4_S*` subtitle IDs, voice/sound cue IDs, speaker/branch mapping, and an explicit beat ledger matching the total.

### RISK-5 — Act IV hand账/pacing claims are unverified and conflict with Act I–III pacing rules (`N-03` / `N-04` / `S1B-01`)

- **Files:** `04_act4_love_others_finale.md:776-798,850-851,876,882,907,909,971-972`; `03_act3_being_loved.md:24`
- **Observed:**
  - `04:776` promises 3–5 real actions but lists 16 entries (`04:780-795`) with no selection/eligibility conditions and no mapping to state flags.
  - `04:971-972` claims "全程保持 40% 以上沉默与停顿" and "关键动作后默认 1.5–3 秒空场"; 01–03 set "关键动作后强制留白 2.5–5.0 s" and "无字呼吸占本幕时长 ≥ 30%" (`03:24`), and 04 has no silence ledger/timing table.
  - Appendix counts at `04:850-851` (`云还没散。`/`水快凉了。` claimed 6, actual visible 5), `04:876` (`风小了，谢谢。` claimed 6, actual 7), `04:882` (`我今天只能陪到这里。` claimed 9, actual 10), `04:907` (`……嗯。` claimed 2, actual 4), `04:909` (`谢谢你。` claimed 3, actual 4) use inconsistent counting.
- **Trigger:** Act IV journal selection and pacing QA; machine check of the appendix counts.
- **Real player/system damage:** journal count and 40% silence cannot be verified from the script; the appendix produces false arithmetic; pacing rules visibly differ from the previous acts.
- **Minimum acceptance condition to clear:** add explicit flag conditions for each journal entry; add an Act IV silence ledger using the same 2.5–5.0 s standard (or state and justify a different standard); recompute appendix counts with one documented glyph rule.

### RISK-6 — Player dialogue labeling/speaker ambiguity in Act IV (`N-01` / `N-05`)

- **Files:** `04_act4_love_others_finale.md:270-271,470-474,662-678,721-730`
- **Observed:**
  - `04:470` says "玩家开口" but `04:473` labels the spoken line `**内心**`; similarly `04:662` says "玩家轻声说" (mic) but `04:665-678` labels the five spoken lines `**内心**`; `04:268-271` labels the spoken request "我来借两瓣蒜" as `**内心**` even though 陈阿婆 answers it at `04:279-283`.
  - `04:721-730` lists four mic options (`我还在 / 谢谢你 / 明天见 / 我爱你`), while `04:665-678` lists five including `……嗯。`.
- **Trigger:** Chen route, Qiao route, or `A4_VOICE_OR_FOLD` microphone path.
- **Real player/system damage:** the voice/subtitle pipeline cannot tell whether a line is spoken into the mic, spoken aloud to an NPC, or inner monologue; audio may be muted or routed to the wrong bus, and the Chen reply has no audible antecedent.
- **Minimum acceptance condition to clear:** define explicit speaker types (`玩家-开口`, `玩家-麦克风`, `玩家-内心`, `角色`), relabel each line, add speaker/voice-cue IDs, and reconcile the optional-phrase lists.

## 7. Measured Verification

### 7.1 Commands executed

```text
python3 tools/reboot_v9/qa/check_subtitles_and_scripts.py \
  docs/reboot_v9/scripts/03_act3_being_loved.md \
  docs/reboot_v9/scripts/04_act4_love_others_finale.md \
  --json /tmp/s1b_act3_act4_check.json
# exit 1; verdict REJECT; subtitles=97; choices=57; blockers=1; warnings=0

python3  # per-file visible-character counts for subtitle/capsule tables
python3  # IR-01 placeholder scan + IR-02 blacklist scan + family-lock player-facing scan
python3  # route/track ID presence and cross-act state-variable usage scan
python3  # all assets/audio paths referenced by 03 checked for existence
sha256sum  # five scripts, rubric, audio sheets, yue_female_003.wav
```

### 7.2 Measured Budgets

| Script | Lines | Beat headings | Subtitle cues (official) | Max subtitle chars | >22 / >28 | Multi-line walls | Choices (official) | Max choice chars | WAV paths / missing |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `03_act3_being_loved.md` | 653 | 18 | 76 | 12 | 0 / 0 | 0 | 16 | 8 (`嗯` = 1, mandated) | 11 unique / 0 missing |
| `04_act4_love_others_finale.md` | 977 | 0 | 21 | 8 | 0 / 0 | 0 | 41 | 5 (six 2-char options) | 0 referenced / 0 missing |

- **Total official check:** 97 subtitles, 57 choices, 0 warnings, **1 blocker** (`G3.5_FAMILY_BOUNDARY_LEDGER_TERM` at `04:780`).
- **Manual 04 `字幕：` scan:** 57 occurrences (scene + appendix duplicates), max visible length 10; no string exceeds 16 (large-text authoring ceiling) or 22/24.
- **Banned / placeholder scan:** 0 IR-01 hits; 0 player-facing IR-02 hits; 1 family-lock hit at `04:780` (`回家`), plus locked-path risk at `04:794`.
- **Audio paths:** all 11 unique paths referenced in Act III exist on disk; `yue_female_003.wav` SHA-256 `0a7563a548c50ac88a8158be22c02e562879ff38037cfb8aefa898a5b17c0755`.

### 7.3 Route / State Cross-Act Matrix

| Concept | 00_prologue | 01_act1 / 02_act2 | 03_act3 | 04_act4 | Cross-act result |
|---|---|---|---|---|---|
| Soft route hint | `route_owe_fear` … `route_family_overlay` (`00:440-445`) | not referenced | not referenced | not referenced | No mapping to T1–T6 or `chen..self` |
| Implicit tracks | not referenced | `T1_HARD_CARRY` … `T6_FAMILY_LOCK` (`01:53-58`, `02:55-60`) | `T1`–`T6` posture (`03:90-95`) | none (`rg` 0 hits) | T5 character conflicts (`02:59` 彭哥+陈阿婆 vs `03:94` 小顾); 04 drops T-tracks |
| Character route | none | none | `route ∈ {chen,zhen,zhou,qiao,gu,self}` (`03:56,68-73`) | same enum (`04:13`) | 03↔04 route IDs align; 00–02→03 mapping absent |
| Cross-act evidence | door bag (`00:342,469`) | `phone_face` incl. `muted` (`01:66`) | `door_item`, `voice_listen`, `still_object`, `still_place`, `reply_mode`, `phone_face` (`03:103-108`) | none of the six identifiers appear in 04 | Declared readers do not exist; legal `still_object=none` dead-ends at `04:52` |
| Voice locale | none | optional Cantonese street voice (`01:101`, `02:107`) | `voice_locale ∈ {zh-CN,yue}` (`03:58`) | not declared; no Cantonese variants | Cantonese continuity lost in Act IV |
| `keepsake` collection | none | `save_tomorrow`, `zhou_note`, etc. | `keepsake` candidate (`03:505`) | `keepsake_items` [3] / `keepsake_item_added` (`04:15,321`) | Three names, contradictory 0/1/2/3 cardinality, no append rule |

## 8. Qualitative Review & Adversarial Verification

### Narrative / Script Scorecard (text-only)

| Scene or ID | Concrete detail | Spoken rhythm | Subtext | Demographic / relationship specificity | Anti-cringe | Mean | Evidence |
|---|---:|---:|---:|---:|---:|---:|---|
| `A3_DOORSTEP` / `A3_VOICE_NOTE` / `A3_STILL_MOMENT` | 5 | 4 | 4 | 4 | 5 | **4.4** | `03:163-507` |
| `A4_REMEMBER_SOMEONE` | 4 | 4 | 3 | 3 | 4 | **3.6** | `04:42-233` |
| `A4_SMALL_GESTURE` | 4 | 4 | 3 | 4 | 4 | **3.8** | `04:237-635` |
| `A4_VOICE_OR_FOLD` / `A4_FINALE_KEEPSAKE` | 4 | 4 | 3 | 3 | 4 | **3.6** | `04:637-835` |

- Act III is strong: concrete objects (保温桶, 馒头, 干伞, 粗瓷碗, 取件条), natural pauses, 0:03 release point, and equal-weight mic/tap/silence paths (`03:471-495`). No IR-02 hit.
- Act IV's character lines are mostly specific (`蒜还没坏`, `凳子别坐湿的`, `风小了，谢谢`), but the generic player-optional phrases (`我还在 / 谢谢你 / 明天见 / 我爱你`, `04:665-678,685-688,726-729`) could be moved unchanged to almost any project, and the speaker labels (`内心` vs `玩家开口/轻声说`) are contradictory. Text-only N-01 mean for Act IV falls below 4.0.
- **Voice read-aloud gap:** Stage 1B has voice anchors, not produced line recordings; blind-read against actual voiced cues is a Stage 2/3 evidence requirement and is not claimed as passed here.

### Adversarial Findings

- Attempted counterexample to BLOCKER-1: checked whether `gesture_target` or `route_targets` is consumed in a later scene — `rg` confirms `gesture_target` appears only at `04:16,25,228,231` and `route_targets`/`quiet_choices`/`route_default` appear only at `04:227-231`; no scene reads them. Counterexample fails; BLOCKER stands.
- Attempted counterexample to BLOCKER-2: checked whether `still_object` is assigned in 03 by any other spelling/ID — `rg` across 00–04 finds no assignment; only declaration/description at `03:61,105,110,447`. Counterexample fails.
- Attempted counterexample to BLOCKER-4: checked whether `yue_female_003.wav` is merely a TTS timbre anchor rather than a played line — `03:134` calls the table "合成参考", but `00_VOICE_CAST_SUMMARY.md:69` and `01:101`/`02:107`/`03:132` use the exact same WAV as the recorded street line, and the audio sheet requires zero cross-role overlap (`04_full_voice_production_sheet.md:401`); even as a timbre anchor, assigning a 30–39 street voice to 40–49 阿珍 violates the age-band separation rule. Finding stands.
- Attempted counterexample to BLOCKER-5: checked whether `T5` is merely a posture label unrelated to characters — in Act II T5 has explicit mirror characters 彭哥+陈阿婆 (`02:59`), while `03:94` names 小顾; no rule states that posture labels may change character between acts. Finding stands.
- Attempted counterexample to family-lock blocker: checked whether `04:780` is only an appendix/non-shippable note — it is inside the "实事手账" runtime entry pool (`04:774-796`), not a forbidden-example list; the official checker also flags it as a blocker. Finding stands.

## 9. Evidence Index

| Evidence ID | Artifact path | SHA-256 | Commit / build | Created UTC | Producer | Full log path | Exit code | Inspected by |
|---|---|---|---|---|---|---|---|---|
| E-01 | `docs/reboot_v9/scripts/00_prologue_huidao_dengxia.md` | `7a476180a622e77503ab6c268d61eb0b05d9d2a21a161a9679836b1b85385394` | `3e2a449f…` dirty | 2026-12-26 | Lead Screenwriter | n/a (source) | n/a | this auditor |
| E-02 | `docs/reboot_v9/scripts/01_act1_love_self.md` | `1de4a9d979b55be3e3c1b7e5f44aadc0f8502c0b582b48c0269bd37725e5611b` | `3e2a449f…` dirty | 2026-12-26 | Lead Screenwriter | n/a (source) | n/a | this auditor |
| E-03 | `docs/reboot_v9/scripts/02_act2_understand_love.md` | `a8062eb948dea643e6272ac259bd8e9d411e82c3cb768d9257f79bdd15a88c97` | `3e2a449f…` dirty | 2026-12-26 | Lead Screenwriter | n/a (source) | n/a | this auditor |
| E-04 | `docs/reboot_v9/scripts/03_act3_being_loved.md` | `ac0f42aa0389d35a92ad53a318d46372717bfe2fd4c21015c27fc4965b4516f2` | `3e2a449f…` dirty | 2026-12-26 | Lead Screenwriter | n/a (source) | n/a | this auditor |
| E-05 | `docs/reboot_v9/scripts/04_act4_love_others_finale.md` | `b6e2c00e0d7acc85c6c19acfa1befd185a7d87a739eac832c0bff64f758e83aa` | `3e2a449f…` dirty | 2026-12-26 | Lead Screenwriter | n/a (source) | n/a | this auditor |
| E-06 | `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md` | `ebd3b30d76f1fd3b421181878fed62252351648cdfe6035df9e797064a5737a2` | `3e2a449f…` | 2026-12-26 | Supervision | n/a | n/a | this auditor |
| E-07 | `docs/reboot_v9/audio/00_VOICE_CAST_SUMMARY.md` | `742a79b4bc1824488e187e280015a8f15c755fe3392c684a21b599076db13933` | `3e2a449f…` | 2026-12-26 | Voice/Audio | n/a | n/a | this auditor |
| E-08 | `docs/reboot_v9/audio/04_full_voice_production_sheet.md` | `8daa4255e42b7124c4c1f3a824e6ab5a655a8faf5081abcd2bcf2a9c5e191fe3` | `3e2a449f…` | 2026-12-26 | Voice/Audio | n/a | n/a | this auditor |
| E-09 | `assets/audio/voices/07_cantonese/yue_female_003.wav` | `0a7563a548c50ac88a8158be22c02e562879ff38037cfb8aefa898a5b17c0755` | `3e2a449f…` | 2026-12-26 | Audio corpus | n/a | n/a | this auditor |
| E-10 | `/tmp/s1b_act3_act4_check.json` | `a7e84e7fff5cc9b567a734a237e0f5f1a77739fe45a88c35f1fd3d88cd3f61ce` | `3e2a449f…` dirty | 2026-12-26T15:18:54Z | `check_subtitles_and_scripts.py` | stdout in audit run | 1 | this auditor |
| E-11 | `docs/reboot_v9/supervision/audit_s1b_scripts.md` | `895e2c348ba312674c512c1a076e6e061ae35be201ca4be9f70873876a738ebd` | `3e2a449f…` dirty | 2026-12-26 | prior Script Supervisor | n/a | n/a | cross-checked |

## 10. Failures & Minimum Acceptance Conditions

### FAIL-REQUIRED

- **Gate / IR IDs:** `IR-05`, `IR-06`, `IR-10`, `N-01`, `N-02`, `N-03`, `N-04`, `N-05`, `S1B-01`, `S1B-02`, `S1B-03`, `S1B-06`
- **Exact evidence:** BLOCKER-1 through BLOCKER-5 and RISK-1 through RISK-6 above; machine blocker at `04:780` (`/tmp/s1b_act3_act4_check.json`).
- **Trigger and reproduction path:** follow `04:106-190` choices into `04:245-635`; choose `先不敲` (`04:109`) → forced knock (`04:249`); or end 03 with `still_object = none` (`03:110,447`) → `REQUIRE len(keepsake_items) > 0` (`04:52`); or run `voice_locale=yue` on `zhen` (`03:291-293,320-328`) with `VO_YUE_HALL` (`03:132`); or open the Act IV journal (`04:780`).
- **Real player/system damage (one sentence):** Players are forced into actions they refused, protected players see the forbidden word `回家`, a legal Act III path dead-ends before Act IV, and 阿珍's Cantonese voice note shares its recording with an unrelated street line.
- **Minimum acceptance condition to clear:** fix BLOCKER-1 (`route_default`/choice wiring and real branching), BLOCKER-2 (`keepsake_items` cardinality and 03→04 state contract), BLOCKER-3 (journal family-lock/nonexistent actions), BLOCKER-4 (unique Cantonese voice anchor), BLOCKER-5 (route/track crosswalk and T5); then close RISK-1–RISK-6 and rerun the official checker + character/route scans.
- **Evidence required after the fix:** updated script hashes, `check_subtitles_and_scripts.py` exit 0 with zero blockers/warnings, route/state crosswalk diff, and Stage 2 voice/subtitle cue IDs.

## 11. Declaration

- I inspected the listed evidence directly: **YES**
- I executed or independently reproduced the required commands: **YES** (official QA checker exited 1 with 1 blocker; Python char/blacklist/route/state/audio scans executed)
- I verified the commit/build/capture hashes match: **YES** (source commit `3e2a449f…`; script SHA-256s recorded; working tree untracked/dirty documented)
- I found no uninspected PASS claims: **YES** (runtime/voice-playback claims are not made; Stage 2/3 evidence gaps are marked)
- **Auditor declaration:** Stage 1B Anti-Slacking Script Supervisor (`workbuddy/deepseek-v4.1-flash`), 2026-12-26T15:18:10Z
- **Adversarial declaration:** same auditor, counterexample pass recorded in §8, 2026-12-26T15:18:10Z
- **Final audit verdict:** `REJECT`

**Audit file:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1b_act3_act4_continuity.md`  
**Binary Verdict:** `REJECT`
