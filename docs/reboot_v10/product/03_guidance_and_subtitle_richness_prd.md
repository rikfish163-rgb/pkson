# PRD 03 — Guidance and Subtitle Richness

**Owner:** PM-V10-3, Dialogue Richness, Subtitles & Diegetic Guidance  
**Product promise:** Make every glance, line, silence, and object feel authored while preserving an 85% Pure Picture screen.  
**Scope:** Dialogue, inner monologue, environmental storytelling, player guidance, subtitle hierarchy, and pacing. Product and player experience only.

## 1. North Star

The player should feel accompanied by a perceptive film editor, never instructed by a game interface. Text earns its place by clarifying a human beat, sharpening a visual clue, or making a choice feel emotionally legible. The picture remains the dominant storyteller.

“100× richer” means more layers of meaning per moment, not more words on screen. A single line may reveal relationship, social pressure, place, time, and an actionable observation. Richness comes from contrast, implication, recurrence, and timing.

### Non-negotiable experience rules

- The camera, characters, sound, and environment carry the first read. Text supports the second read.
- No tutorial popups, modal instruction cards, floating button prompts, quest banners, or expository text walls.
- Never place two text layers in the same visual lane. No subtitle/button overlap, including during camera movement or close-ups.
- One text beat at a time. If two layers are essential, they have separate zones and different visual temperatures.
- Text must be dismissible through attention, movement, or time. The player is never forced to read a paragraph to continue.
- The absence of text is an authored state. Quiet is a valid line.

## 2. Four-layer text system

The layers are deliberately distinct in position, color, density, and voice. They should read as four different kinds of presence, never as a stacked HUD.

### Layer A — Primary spoken subtitle

**Purpose:** Preserve the exact human exchange and emotional timing.  
**Placement:** Bottom safe-area band, centered, clear of character feet, interaction affordances, and cinematic letterboxing.  
**Limit:** One line, **22 characters maximum** including spaces and punctuation. If a thought cannot fit, rewrite for compression and natural speech rather than wrap it.  
**Style:** High-contrast warm white, restrained weight, subtle shadow or translucent dark diffusion only where the picture needs it. Speaker identity is conveyed by voice, shot, and context. Avoid nameplates by default.  
**Timing:** Enter just before or with the audible phrase. Hold through the final consonant plus a short reading tail. Never queue a second spoken subtitle on top of the first.

**Writing standard:** Favor spoken fragments, withheld subjects, concrete nouns, and culturally specific rhythm. A line should sound sayable in one breath. Replace explanation with a detail that lets the player infer the explanation.

### Layer B — Inner-monologue whisper

**Purpose:** Give the player access to a private association without translating the scene into exposition.  
**Placement:** Above the subtitle band with a generous vertical gap. Keep it out of faces, hands, focal props, and the center of a composed shot.  
**Limit:** One short line, **36 characters maximum** including spaces and punctuation.  
**Style:** Warm soft-parchment color, lower contrast than spoken subtitles, light weight, slightly softer edges. It should feel like a remembered note, not a narrator card. No quotation marks, no “I think,” and no persistent text box.  
**Timing:** Trigger on a visual or sensory association, usually after the player has seen the cause. Let it fade before a new spoken line demands attention. It may remain absent for an entire exchange.

**Writing standard:** Use image, sensation, contradiction, or unfinished recollection. Never restate what the character just said. The whisper should complicate the image, not label it.

### Layer C — Diegetic hover/focus micro-label

**Purpose:** Make discoverable objects legible through the world’s own language.  
**Placement:** Directly near the hovered or focused object, anchored to the object’s screen position. It follows the object softly and stays within the safe area.  
**Limit:** **14 characters maximum**. Use a noun or a very short verb phrase.  
**Style:** Small, quiet, practical text with no panel unless contrast requires a barely visible local haze.  
**Unexplored cue:** A soft golden breath-dot sits beside the object. It gently brightens and dims once, then rests at low intensity. It disappears after the player meaningfully inspects or uses the object. The dot never pulses rapidly, rotates, rings, or competes with the picture.

**Writing standard:** Label the player’s likely recognition, not the database name. “Wet matchbox” beats “Interactable Item.” “Old receipt” beats “Evidence.” Labels describe presence and invitation without declaring importance.

### Layer D — Quiet radio caption strip

**Purpose:** Let distant radio, television, or public-address speech enrich the social world while the foreground remains playable.  
**Placement:** Top-center, narrow caption strip with substantial side margins. It never shares the bottom subtitle lane.  
**Limit:** One line whenever possible. Keep it short enough to scan in peripheral vision.  
**Style:** Cool, slightly desaturated text on a very light translucent strip, with a small radio-wave mark only while the source is audible. It should feel like sound leaking into the room, not a notification.  
**Timing:** Lower opacity than foreground dialogue. It may truncate, drift, or disappear when the source is occluded. When foreground speech begins, the radio caption yields immediately and may return at the next natural phrase.

**Writing standard:** Use fragments that reveal weather, local anxiety, commerce, sports, official language, or a distant cultural mood. Avoid lore dumps. A radio can contradict the scene or make an ordinary room feel historically located.

## 3. Spatial and typographic hierarchy

- The eye reads **picture first**, then Layer A, then Layer B, then local Layer C, with Layer D available as peripheral atmosphere.
- Maintain independent safe zones for all four layers. A subtitle, micro-label, and interaction target may not occupy the same screen region.
- Never place Layer B directly behind a character’s head or over a high-contrast prop. If the composition is crowded, delay or omit it.
- When a micro-label would cross a face, hand, subtitle lane, or screen edge, move it along the object’s nearest clear tangent. If no clear position exists, use the golden dot without the label until focus settles.
- Text enters with a soft opacity rise and exits with a clean fade. No bounce, typewriter effect, elastic motion, or notification sound.
- A text layer may be visually quiet, but its contrast must remain readable at the intended viewing distance and on a small screen.
- During a cinematic lock, suppress hover labels. During active play, foreground spoken subtitles always take priority over ambient captions.

## 4. Richness model by storytelling channel

### Dialogue

Give each recurring speaker a private objective, a public mask, and one subject they avoid. Lines should carry at least two of these signals through subtext, interruption, syntax, or a concrete detail. Let relationships evolve through what becomes easier to say and what becomes harder to say.

Use callbacks with variation. A repeated phrase can move from politeness to defense to tenderness. Let silence, a changed honorific, a delayed answer, or an offered object carry the turn that exposition would normally carry.

### Inner monologue

Treat monologue as selective access, not a second script. It should arrive when the player notices something that the character cannot comfortably say aloud. Reserve the clearest lines for emotional reversals. Keep mundane transitions quiet so the important whispers have room to resonate.

### Environmental storytelling

Build meaning in three passes: visible condition, human trace, and player inference. A repaired chair, a missing photograph, a damp calendar, or a radio station left on can imply a history without a lore panel. Use recurring objects to let the player revise an earlier interpretation.

### Player guidance

Guide by attraction and consequence. The player learns where to look through light, framing, sound, movement, object placement, character gaze, and the golden breath-dot. Micro-labels confirm recognition after attention lands. Never state the optimal route when the scene can make the route emotionally or visually obvious.

When a player misses a necessary clue, change the world’s invitation before adding text. Reposition a character’s gaze, let a sound recur, open a sightline, or let a relevant object catch available light. Text is the final gentle nudge, not the first reflex.

## 5. Anti-cringe rhythm for 6–10-turn exchanges

A multi-turn exchange should feel lived-in, interrupted by thought and environment, with no obligation to deliver a beat every turn. Use this shape as a flexible rhythm rather than a visible formula.

1. **Open ordinary.** Start with the immediate practical matter. No thesis statement.
2. **Establish friction.** One person answers slightly beside the question or withholds a useful detail.
3. **Offer a concrete object.** A cup, receipt, key, jacket, sound, or view carries the emotional subtext.
4. **Allow a small deflection.** Humor, correction, mundane logistics, or silence keeps the exchange human.
5. **Reveal one asymmetry.** One person knows, wants, remembers, or fears more than the other.
6. **Let the picture interrupt.** A train, neighbor, phone vibration, weather change, or character action creates breathing room.
7. **Change the relationship temperature.** A line becomes softer, sharper, more formal, or unexpectedly honest.
8. **Withhold the clean answer.** Resolve the immediate need while leaving the deeper question alive.
9. **Give the player a readable after-image.** A glance, object transfer, environmental cue, or optional micro-label says what words decline to say.
10. **Exit early.** End on an image, unfinished sentence, or practical action. Do not summarize the scene’s meaning.

For 6 turns, combine steps 3 and 4, and steps 8 and 9. For 7–8 turns, keep one silence or visual interruption. For 9–10 turns, include one genuine tonal turn and one line that can be reinterpreted later.

### Hard anti-cringe rules

- No one names the theme of the scene.
- No character delivers another character’s emotional diagnosis.
- No “as you know” information exchange.
- No inspirational aphorism unless the character has earned a history of speaking that way, and even then let it land imperfectly.
- Do not stack three emotionally explicit lines in succession. After a direct line, answer with action, evasion, concrete detail, or silence.
- Do not make every turn witty. Let awkwardness and plain speech survive.
- Do not make every exchange player-facing. Some conversations should be overheard, partial, or misunderstood.
- Keep the final line smaller than the emotional event when possible. The player should feel the weight after the text disappears.

## 6. Player-facing guidance cadence

- First discovery of a new hotspot: golden breath-dot only until the player focuses or the scene has had time to settle.
- On focus: reveal the micro-label after a short, calm delay. Do not flash it in at the same instant as the dot.
- After inspection: retire the unexplored cue. The object can retain a neutral label when focused again.
- If the player repeatedly circles a required clue, strengthen environmental affordance first. A single revised micro-label may clarify the object’s identity, but it must remain within 14 characters.
- Never present more than one unexplored breath-dot at full visual salience in the same composition. Sequence attention through staging.
- During emotionally important spoken dialogue, pause nonessential hover labels and ambient captions. The player should know what deserves listening.

## 7. Quality bar and acceptance criteria

A scene passes when:

- The picture remains the dominant read in a paused screenshot.
- Every spoken subtitle is one line and no longer than 22 characters.
- Every inner-monologue whisper is no longer than 36 characters and adds a new layer of meaning.
- Every micro-label is no longer than 14 characters and sits beside its object without collision.
- Radio captions stay top-center, quiet, and yield to foreground speech.
- No text wall, tutorial popup, button overlap, or simultaneous competing text stack appears.
- A 6–10-turn exchange contains at least one deflection or silence, one concrete object or environmental interruption, one temperature shift, and an ending that leaves interpretive space.
- A player can infer the next meaningful place to look from the scene’s composition and cues, without a tutorial instruction.

Review each scene with sound on and off, at the intended viewing distance, and with the camera at its most crowded composition. Remove any line whose absence makes the scene clearer or more human.

## 8. Example of the intended layering

A woman studies a damp receipt near a window. The spoken exchange stays in the bottom band: “You kept it?” The private whisper appears above it only after her hand pauses: “Ink runs before memory.” The focused object receives a local label: “Damp receipt,” with a soft golden breath-dot before discovery. A distant radio uses the top strip for a fragment about rain warnings. No layer explains what the receipt means. The player learns by seeing the hand, hearing the room, and choosing whether to focus.
