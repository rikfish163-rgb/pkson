# 《字不听话》（Unruly Words）v8.0 Round-2 独立审计报告（Gemini）

**VERDICT: FAIL_NEEDS_FIX**

`v8.0-rc2` (`8.0.3`) made major genuine progress: all 7 `soul_state.json` v3 JSON blocks now pass true `jsonschema.Draft202012Validator` (with `$ref` resolution) against both `02_CANONICAL_CONTRACTS_v8.json` and M20's embedded schema with 0 errors; Commit-Before-Publish cascade delete, corrupt save quarantine, and silence/Tier-D decoupling are cleanly designed; and live Feishu Base (`Cdj8b6gazaFV82sLtbOconK9nsd`) genuinely holds all 26 full module specs verbatim across 5 Volume Docx files inside folder `bflhqroLpIvNSW5v`, with 0 empty select tags, 0 empty owners, 0 dead 404 v8 GitHub links, 0 `C01..C18`, 0 `transition_gray`, preserved partner comments, and honest `待双模型审计` status.

However, independent full-corpus reading of all 26 `modules/*.md` + cross-table FK verification + live Feishu checks uncovered **3 genuine BLOCKERs and 3 genuine MAJORs**:

1. **`R2-BLOCKER-01` — Broken 24-GLB-Slot & 22-Prop Foreign Keys (`Contracts` vs `M12` vs `M09` vs `M20`)**
   - `02_CANONICAL_CONTRACTS_v8.json:286-311` (`glb_slots_24`) includes 5 slots absent from `M12:68-101` (`phone_prop`, `polaroid_frame`, `soup_bowl`, `tea_canister`, `thermos_bag`), omitting 5 slots M12 defines (`cardboard_box`, `ornate_mirror`, `phone_facedown`, `soul_journal`, `takeout_bag`).
   - `02_CANONICAL_CONTRACTS_v8.json:312-335` disagrees with `M09:205-226` on 11/22 `prop_*` IDs; `M20:373,398` maps to `soup_bowl`/`tea_canister`; `M10:35`/`M18:214`/`M26:52` still say `13 槽位`.
2. **`R2-BLOCKER-02` — Corrupted rc2 Edits: Orphaned Duplicate Contradictory Tables (`M25`, `M20`) & Corrupted Physics Threshold (`M06`)**
   - `M25:163-171` orphaned old 8-row WBS table; `M20:1216-1221` orphaned old 4-Autoload table; `M06:106` `seam_gap >= 0.0` regex corruption; garbled artifacts at `M16:218` and `M21:179`.
3. **`R2-BLOCKER-03` — Unclosed Safety, Crisis-Gate & Offline-AI Contradictions (`M21`, `M18`, `M04`)**
   - `M21:58-80` missing Stage 0 `CrisisSafetyGate`; `M21:192` V1.0 column still lists 4-vendor LLM adapter; `M18:146` still says `family_reconcile`; `M04:80` invalid `safety_boundaries` object (`topic: "family"`, `scope: "player"`, missing `enabled`).
4. **`R2-MAJOR-01` — 9-Node Divergence in M07 vs Contracts & Remaining M05 Token Algebra Bugs**
   - `M07:59-100` diverges on 9/22 nodes (`INT_01` Day 1 vs 2, `LVL_10` Day 13 vs 14, quadrants/verbs); `M05:203,206` (`LVL_07`/`LVL_10` algebra) & `Contracts:901` dangling comma in `LVL_11` `HALF_STRIKE_PREF`.
5. **`R2-MAJOR-02` — Unclosed Keymap Conflicts (`E` Double-Bind + 3 Keymaps) & 4-Way Cursor Lv.1–5 Table Split**
   - `M17:35,42` still double-binds `` `E` ``; 3 conflicting keymaps (`M17` vs `M18` vs `Contracts`); 4 conflicting Cursor Lv.1–5 tables (`Contracts` vs `M04` vs `M09` vs `M15`); `M06:74` (`Lv1→Lv4`); `M09:187` (`50ms`).
6. **`R2-MAJOR-03` — Residual Module Prose Contradictions, Wrong Module Numbers (`N-01`), & Stale Feishu `tbldVXzl3yWdwNix` Summaries**
   - `M10:19,39,40,251,270`, `M26:39,41,66`, `M19:322`, `M22:213`, `M07:181`/`M12:48-52,183`/`M13:151`/`M14:14,166` (4 light phases), `M05:260`/`M13:200`/`M23:131` (`720×1280`), `01_MASTER:5` (`6 项`), `N-01` module numbers (`M06/M12/M13/M16/M21/M22/M24/M26`), and stale `Sxx`/`M09` text in `tbldVXzl3yWdwNix`.
