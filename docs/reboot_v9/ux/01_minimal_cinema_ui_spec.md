# 01 · Minimal Cinema UI Spec — “85% Pure Picture” Frame Rule

## [DIAGNOSIS]

The old build does not merely have “too much text”; it has **too many text systems competing for the same narrative moment**. Each subsystem independently explains the current scene, the current instruction, and the current feedback, so the player receives a document layout instead of a cinematic frame.

### Old-build clutter map

- **Title screen becomes a menu catalog.** The hero image is strong, but the left column stacks a title, a poetic subtitle, two primary story entries, two alternate modes, a brass divider, and three utility entries. See `unruly_words/scripts/ui/title_and_slots_ui.gd:736`, `unruly_words/scripts/ui/title_and_slots_ui.gd:782`, and `unruly_words/scripts/ui/title_and_slots_ui.gd:829`.
- **The top-left HUD duplicates location information.** The shell prints day, replay status, mood, chapter, and node title (`unruly_words/scripts/ui/hud_shell.gd:380`, `unruly_words/scripts/ui/hud_shell.gd:766`, `unruly_words/scripts/ui/hud_shell.gd:787`). Gameplay then repeats time, chapter title, and node title in a separate top narrative block (`unruly_words/scripts/ui/gameplay_stage_ui.gd:1095`).
- **The same screen carries at least two instructional voices.** Gameplay places a one-line control tutorial directly under the live draft (`unruly_words/scripts/ui/gameplay_stage_ui.gd:764`), while the HUD can open a second tiered hint banner elsewhere on screen (`unruly_words/scripts/ui/hud_shell.gd:423`).
- **Cards add headers, descriptions, percentages, reassurance, and next-step instructions.** The ritual sheet alone shows an eyebrow, title, percent, description, progress line, action button, status whisper, and quiet note (`unruly_words/scripts/ui/gameplay_stage_ui.gd:858`, `unruly_words/scripts/ui/gameplay_stage_ui.gd:875`, `unruly_words/scripts/ui/gameplay_stage_ui.gd:916`, `unruly_words/scripts/ui/gameplay_stage_ui.gd:926`).
- **Visual audio captions and dialogue both become text.** The shell spawns up to several caption bubbles around the frame (`unruly_words/scripts/ui/hud_shell.gd:525`, `unruly_words/scripts/ui/hud_shell.gd:553`), multiplying the subtitle problem instead of reducing it.
- **Bottom controls narrate every action.** The action dock exposes evidence, insert chips, undo, reset, route-keep, and commit as persistent words (`unruly_words/scripts/ui/gameplay_stage_ui.gd:943`), even when only one action is currently available.

**Core contradiction:** the design treats every state and every verb as something that deserves its own visible label. The repair is not smaller text; it is a single information authority.

## [RECOMMENDED_APPROACH] — The 85% Pure Picture Rule

At any ordinary narrative beat, **at least 85% of the viewport remains free of persistent UI text or opaque panels**. The scene itself carries time, mood, place, progress, and affordance. Text is a timed event, not a resident status system.

### 1. Title screen — breathtaking, then quiet

**Composition**

- Full-frame warm Chinese domestic scene: a lamp-lit desk with steam rising from a bowl, rain beading on a nearby window, and a small buzzing phone turned face down. The food and the rain must remain warm and restful, not clinical.
- The image is the design. No mode grid, no utility stack, no technical subtitle, no version badge, and no multi-slot catalog on the default screen.
- Clean title lockup placed in the calm third of the image, with one very short poetic line only if it remains under 14 characters. Default: **“字不听话”** and **“有些话，慢慢说。”**

**Controls**

- Exactly two quiet buttons:
  - **进入** — starts a fresh story.
  - **继续** — appears only when a save exists.
- Both use borderless warm-ink text, 0.20 opacity, and a soft brass underline on focus/hover.
- Progress details, slots, replay, codex, settings, and deletion are reached from a **pause sheet**, never placed on the title image.

### 2. In-scene HUD — one icon, one subtitle band

**Persistent elements**

- **One corner pause/memory icon.** It uses no visible text label. At rest it is a single subtle icon at 0.16–0.22 opacity; on hover, focus, or touch proximity it rises to 0.70 opacity and reveals the accessible tooltip “暂停 / 手账”.
- **No other persistent HUD.** The old day badge, four-button toolbar, quadrant switcher, hint strip, live control tutorial, top scene headers, subheaders, and bottom action dock are prohibited in the cinema frame.

**Cinema subtitle band**

- One bottom-centered translucent band, with a single centered line.
- It appears only when the current speaker, environment cue, or action result needs narration.
- It is never used to repeat a scene title, chapter title, button label, or tutorial command.
- One subtitle replaces the previous subtitle; no queue of stacked captions.
- Silence state: the band fades to fully invisible within 220–320 ms. It never leaves an empty panel or placeholder behind.

**Priority order for the single line**

1. Safety message.
2. Current speaker dialogue.
3. Action result requiring understanding.
4. One non-obvious environmental cue.

### 3. Interactive real-world objects — diegetic glow, not instruction boxes

- **Steaming bowl:** a soft warm rim-light intensifies on hover/focus; the spoon or bowl edge becomes brighter, not boxed.
- **Rainy window:** hovered condensation gently clears to reveal a soft warm street glow.
- **Phone:** the phone gives a soft electric-blue rim-light and a low tactile pulse when it becomes available.
- **Journal, seal, and utensils:** only the physically relevant object lights up. At most one interactive object is highlighted at a time.
- **No floating “按住这里拖到那里” instructions.** If an action is non-obvious, the subtitle uses one short action-result phrase, e.g. “把那句话轻轻划掉”, and the object itself provides the visual affordance.

### 4. Choice UI — three short glass/paper pills

Choices appear as a single horizontal or softly stacked row of **at most three pills**, floating over a local scene dim.

- Each option is **3–10 characters**.
- Pill body: cotton-paper or smoked-glass material at 0.80–0.88 opacity.
- Idle: no border. Hover/focus: soft brass edge light.
- Selected: gentle 150 ms settle, then scene transition.
- Keyboard, gamepad, and touch all move one visible focus ring. The ring uses shape plus contrast, never color alone.

### 5. Voice-note UI — warm WeChat-style bar

- A single horizontal warm card, WeChat-inspired but cinema-toned, containing:
  - a soft rounded voice bar,
  - a live animated waveform,
  - an exact duration such as `0:07`,
  - no explanatory paragraph.
- Playing state: waveform animates from a soft graphite line to a warm brass waveform.
- Ended state: waveform settles and the duration remains until the subtitle fades.
- Focus/hover uses a subtle rim-light. The play state is also encoded by waveform motion and duration, not color alone.

## [ALTERNATIVE_PIVOT]

A simpler implementation would be a “one-frame, one-card” rule: whenever dialogue, hints, choices, or scene context appear, replace the entire cinema layer with one paper card, then clear it during silence. This removes nearly all layout coordination and is easier to audit.

**Tradeoff:** it is cleaner to build, but it loses the living-room feeling. The recommended approach keeps the picture primary while allowing object glow and one floating choice/voice component; it therefore better satisfies the “real-world scene carrying meaning” goal. The pivot remains useful as a conservative fallback during migration, not as the target design.

## [HIDDEN_TRAPS]

- **The old HUD and Gameplay Stage can both own captions.** They are separate roots; deleting only one leaves a second text channel. The new contract must define one `CinemaSubtitleRouter`, then route gameplay, HUD, audio cues, and choices through it.
- **Actions need an available-but-invisible state.** Removing the bottom action dock means actions must become object-triggered and context-aware. Otherwise the player loses undo, commit, and journal access; expose these only in the pause sheet or as diegetic object states.
- **Accessibility must not be solved by restoring permanent tutorials.** Keep keyboard focus, high contrast, and scalable subtitles as modal capabilities; do not park instructions permanently on screen.

## [OPEN_DECISIONS]

- **Memory icon placement:** lower-right maximizes picture symmetry; upper-right better matches mouse and touch reach. Recommended: lower-right, with gamepad/keyboard focus order preserving title-to-scene flow.

## Typography, Contrast, and Elder-Friendly Readability

- **Font:** one humanist CJK family with open counters and regular weight; no condensed display font for dialogue.
- **Subtitle size:** minimum 24 px at 1280×720, scaled with viewport height; elder mode increases to 28 px and 1.20 line spacing.
- **Choice text:** minimum 22 px; elder mode 26 px.
- **Title:** 56–64 px depending on safe-area width.
- **Subtitles:** max 34 CJK characters, single line. If a line must break, break once; two lines are the absolute ceiling and only in elder mode.
- **Contrast:** all text meets WCAG AA against its actual local background: minimum 4.5:1 for body text and 3:1 for large title/choice text.
- **Legibility aids:** soft 2–3 px drop shadow or a 0.28–0.35 local scrim under text. Never use a full-width opaque band.
- **Motion:** fades are 150–320 ms; reduced-motion mode swaps animations for instant show/hide.
- **Line height:** 1.25–1.35; letterspacing stays neutral. Chinese punctuation is allowed to sit naturally rather than being padded with extra UI separators.

## Acceptance Checklist

- Default title screen shows only scene, title, optional 14-character line, and 1–2 buttons.
- Ordinary gameplay contains no persistent tutorial banner.
- No scene header, subheader, and action description appear simultaneously.
- Visible persistent icon count is exactly one.
- Active subtitle band count is exactly one, and no empty subtitle panel remains.
- Hover/focus instructions are replaced by diegetic object glow.
- Choices contain at most three pills and each option is 3–10 characters.
- Voice-note bar contains waveform and duration, with no instructional paragraph.
- Text meets WCAG AA in normal, high-contrast, and 1.20 elder-scale modes.
- During ordinary silence, at least 85% of the viewport is free of persistent UI text and opaque panels.

## Summary

Replace the old “many simultaneous narrators” model with **one picture, one quiet icon, one subtitle channel**. The scene teaches affordance through light; text appears only when meaning genuinely needs it, then leaves.

Deliverable: `/home/dianrobot/pkson/docs/reboot_v9/ux/01_minimal_cinema_ui_spec.md`
