# v10.0 Teammate Cherry-Pick Specification

**Source branch:** `origin/swarm/ultimate-fusion`  
**Reviewed range:** `origin/main..origin/swarm/ultimate-fusion`  
**Curation rule:** adopt craft improvements that strengthen warmth, tactility, and replay continuity. Preserve the canonical story, route, voice, and accessibility contracts.

## ACCEPT list

These are product-worthy craft gems for v10.0. Cherry-pick selectively and re-express them through the v10 runtime contracts.

### 1. Warm-paper UI polish and pause contrast

Accept the visual language and interaction refinements represented by:

- `game/scripts/ui/quiet_pause_menu.gd`
- `game/scripts/ui/choice_pills.gd`
- `game/scripts/ui/warm_keepsake_journal.gd`

Keep the warm paper surface, clear pause-state contrast, readable choice pills, and keepsake-journal intimacy. The pause state must remain immediately legible and keyboard, touch, and controller accessible.

**Evidence:** `e3db28d`, `ec17826`, and the source files above.

### 2. Soft feathering for condensation wipe

Accept the soft feathering treatment in `game/shaders/condensation_wipe.gdshader`. It improves the tactile glass/condensation transition while retaining a restrained, material-specific edge. Preserve performance suitable for the supported runtime and avoid turning the wipe into a generic blur.

**Evidence:** file present on `origin/swarm/ultimate-fusion` and the condensation-mask work in `d99aa94`.

### 3. Act IV morning-light replay of an early tactile gesture

Accept a poetic Act IV morning-light replay that remembers one meaningful early tactile gesture and lets it reappear as a quiet visual echo. Model this as a `GestureMemoryRibbon`, inspired by `SecondPenRibbon`.

Product constraints:

- Read from the canonical player interaction history or its v10 equivalent.
- Replay only a gesture the player actually performed.
- Keep the replay diegetic, brief, and emotionally legible without adding a new route or profiling signal.
- If no eligible gesture exists, use the authored neutral morning-light beat.

This is a continuity device. It must not become a second story state store or an implicit route selector.

**Evidence:** Act IV morning-light material and the tactile interaction lineage in the reviewed fusion/prototype commits. The named ribbon is a v10 design direction and requires an implementation mapping during integration.

### 4. Tactile 3D matte wax-seal keepsake ritual

Accept the matte 3D wax-seal keepsake ritual using `heart_wax_seal_3d.glb` as the v10 asset name. The reviewed branch currently provides the related matte seal asset as `game/assets/fusion/models/heart_wax_seal.glb`.

Product constraints:

- Keep the seal matte, weighty, and hand-placed rather than glossy or ornamental.
- Tie the ritual to an existing keepsake/finale state.
- Preserve deterministic save/reload behavior and accessibility-equivalent input.
- Treat the GLB rename or relocation as an asset-integration detail, with no duplicate runtime ownership.

**Evidence:** `ec17826` and `e3db28d` add and refine the Blender-backed wax seal, with the binary asset at the path above.

## REJECT / HARD BAN list

The following changes are outside the v10 product contract and must not be cherry-picked or recreated.

### 1. Word-editing and strikethrough cards

Hard ban `FusionWordCard` / `FusionActDirector` behavior that turns the experience into word editing, card manipulation, or strikethrough-driven progression. Do not import the fusion card/director semantics as a new player-facing system.

**Evidence:** fusion implementation changes in `e3db28d` and `7a7e3b6`.

### 2. Bypassing `StoryRuntime` six-route implicit profiling

Hard ban any path that bypasses `StoryRuntime` or replaces its six-route implicit profiling contract with fusion-local branching. All route resolution, state ownership, and player-history interpretation remain under the canonical runtime.

### 3. The 20→54 red-heart cursor counter

Hard ban the 20-to-54 red-heart cursor growth/counter as a progression or reward signal. It changes the product meaning of the cursor and introduces an explicit accumulation mechanic that v10 does not adopt.

**Evidence:** `d4f564b` and the cursor-related changes through `ec17826` and `7a7e3b6`.

### 4. Silencing F5-TTS character voices

Hard ban `ambient_beds_only` or any equivalent change that silences F5-TTS character voices. Ambient beds may support the scene, but they cannot replace the established character-voice contract.

**Evidence:** `1c5cb8a` explicitly switches to ambient beds only and silences F5-TTS.

### 5. Disabling mic input or permissions

Hard ban disabling mic input or permissions as a product shortcut. Retain the existing zero-mic parity and consent model. Players without a microphone or permission must still receive equivalent tactile and story outcomes, while the permitted local interaction path remains available under the established privacy contract.

**Evidence:** `1c5cb8a` removes mic permissions, while the branch documentation records the zero-mic parity contract. The v10 decision is to preserve parity without deleting the capability.

## Integration gate

A candidate is adoptable only when it preserves the canonical `StoryRuntime` route/state ownership, the established character-voice contract, zero-mic parity, and accessible input equivalence. Visual polish and tactile ritual may be cherry-picked. Fusion-specific progression, profiling, and story-authority behavior may not.
