# 04 · Stage 2 Scene Plates Asset Spec

> **Document role**: Production manifest for the 5 Signature Chinese-Realism Multi-Plane Scenes plus Title Key Art.  
> **Owner**: Art production + Godot integration  
> **Style lock**: contemporary 2026 Chinese realism, gouache/oil-painterly finish, watercolor soft edges, restrained Shinkai-like warmth and depth — no neon cyberpunk, no black voids, no stock-photo plastic PBR.  
> **Composition baseline**: design and wire all coordinates in `1280×720`; render/deliver final plates at `1920×1080` with 3% overscan where the layer needs parallax.  
> **Quality gates**: every final frame `lum_mean 0.22–0.65`, `dark_pixel_ratio <= 0.15`, `oversat_pixel_ratio <= 0.03`, at least one motivated practical warm light, and no baked Chinese text.  
> **Layer names**: each scene uses exactly `00_far`, `01_mid`, `02_hero`, `03_foreground`. Interactive props are separate cropped PNGs unless marked *baked*. All movable props keep identical pivot, footprint, and state canvas registration.

## Shared production contract

- **Generation**: use one style-locked `gflow` / Nano Banana prompt per complete shot first; do not generate unrelated isolated layers. After choosing the best full composition, hand-correct perspective, culture, and object scale, then separate layers and inpaint the plate beneath every removed prop.
- **Palette discipline**: cool surroundings occupy roughly 50–60% in night scenes, 20–35% in warm interior scenes; practical warm light is local and motivated. Shadows stay colored (`RGB >= (32,42,54)`), never pure black.
- **Texture discipline**: soft gouache grain and paper fibers dominate large surfaces; detailed material only on interaction contours, ceramic rims, rain beads, paper edges, cotton weave, and worn plastic/metal.
- **Parallax discipline at 720p**: far `0–1 px`, mid `1–2 px`, hero `2–4 px`, foreground `4–8 px`; freeze parallax during drag and close inspection.
- **Anchor discipline**: normalized coordinates are `(x, y)` in the full `1280×720` design frame, `0..1` inclusive, origin top-left. They mark visual centers, not hitbox bounds. Godot converts with `Vector2(x, y) * Vector2(1280.0, 720.0)`; each interactive prop gets a polygon tightly covering its silhouette.
- **Package**: `res://assets/cinema/<scene_id>/` contains the four plates, cropped prop PNGs/state variants, masks, and `scene_layers.json` recording paths, design-space position/size, pivot, parallax group, z-order, hit polygon, interaction ID, and socket transforms.

## 00 · `scene_00_title_warm_window`

**Moment**: Title — a rainy night turning warm at a balcony window; a dim amber desk lamp, a steaming bowl, and the quiet sense that someone has set down a hot meal.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic key art, 16:9, contemporary 2026 Chinese apartment balcony at night. View from inside toward a rain-streaked silver aluminum sliding window and a modest desk edge. Outside: soft blue-gray rain, a distant old residential building with sparse warm windows, muted wet air. Inside: amber 2700K desk lamp, warm wood grain, a ceramic bowl of noodles with gentle white steam, a folded paper note, and one small pothos leaf catching lamp glow. Balanced composition with 60% cool rain environment and a small, physically motivated warm light pool. Gouache and oil-painterly realism, soft watercolor edges, restrained Makoto Shinkai-like warmth, visible brush breathing, rich colored shadows, luminous midtones. No text, no UI, no neon, no cyberpunk, no pure-black void, no orange global filter, no plastic PBR sheen, no clutter.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Rain-blue neighborhood sky, opposite apartment building, sparse lit windows, faint wet-street glow, soft atmospheric haze. | `0.03×` |
| Mid | `01_mid.png` | Aluminum window frame, exterior rain streaks, security-net silhouette, balcony wall, curtain edge, and window backing. | `0.12×` |
| Hero | `02_hero.png` | Desk edge, amber lamp cone, ceramic noodle bowl, rising steam, folded note, pothos leaf, warm wall reflection. | `0.35×` |
| Foreground | `03_foreground.png` | Near curtain edge, desk corner, glass condensation, one blurred water bead, subtle paper grain. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| Noodle bowl | `(0.53, 0.63)` | Press to warm the rim and add one restrained steam curl. |
| Lamp switch | `(0.35, 0.44)` | Press to shift lamp warmth one step higher/lower without blacking out. |
| Paper note | `(0.66, 0.57)` | Tap to lift one fold; runtime text only. |
| Window glass | `(0.47, 0.35)` | Drag to wipe a small condensation arc. |
| Pothos leaf | `(0.73, 0.69)` | Touch to bend aside with delayed elasticity. |

### Lighting hexes

`#101E2E` rain shadow · `#304954` cool reflection · `#858878` wall midtone · `#C4B89F` warm paper · `#F2BE72` amber lamp pool · `#FFD18A` steam rim · `#6E8F50` pothos leaf · `#B8613E` tiny ceramic accent

## 01 · `scene_01_rain_commute_store`

**Moment**: Prologue — the last rainy bus window on the way home, then a small 24-hour convenience store with fogged amber windows and wet asphalt reflections.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic split-space street scene, 16:9, contemporary 2026 Chinese late-night rain. Foreground-left: inside a quiet low-floor bus, a gray-blue seat edge, stainless handrail, folded umbrella in a clear bag, and a rain-covered window reflecting faint shoulders without a clear face. Through the glass, the camera settles toward a small 24-hour convenience store: old green canvas awning, warm fogged display glass, a modest food warmer with oden and bamboo steamers, one pulled-out red plastic stool, and a dim wet asphalt street reflecting flattened amber light. Cool blue rain dominates, but all warmth is physically motivated by the shop's 2900K food light and 3500K interior fluorescent glow. Gouache and oil-painterly realism, soft watercolor depth, restrained Makoto Shinkai-like warmth, colored shadows, believable perspective, no neon cyberpunk, no text, no UI, no mirror-like wet street, no black void, no plastic PBR shine, no crowded signage.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Night street depth, closed shopfront, residential building, passing soft traffic light, slow rain, distant blue city glow. | `0.06×` |
| Mid | `01_mid.png` | Bus window and interior backing, shop architecture, shelves, food case, green awning, street edge, and wet ground. | `0.22×` |
| Hero | `02_hero.png` | Oden glass with hand-wiped fog, steamer, red plastic stool, hot-paper cup, bus handrail, umbrella tip, and seat edge. | `0.48×` |
| Foreground | `03_foreground.png` | Near bus seat frame, blurred stainless handrail, rain bead cluster, wet asphalt edge, and one awning drip in the lower frame. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| Fogged food-case glass | `(0.52, 0.45)` | Drag to wipe a clear arc that gradually re-fogs. |
| Red plastic stool | `(0.68, 0.63)` | Drag 8 cm max on the awning dry zone; four soft contact taps. |
| Hot paper cup | `(0.43, 0.62)` | Press to warm hands; steam briefly curls around the rim. |
| Folded umbrella | `(0.16, 0.63)` | Tap to steady its clear water bag and trigger a soft plastic drip. |
| Rain window | `(0.31, 0.42)` | Drag to redirect one rain bead and clear a small inside-fog streak. |

### Lighting hexes

`#15242D` night shadow · `#304954` seat reflection · `#7195A1` cold rain · `#8D9994` stainless midtone · `#FFD18A` food-case warmth · `#F7D497` interior fluorescent glow · `#C79A62` wet asphalt reflection · `#9C493B` red stool accent

## 02 · `scene_02_apt_night_desk`

**Moment**: Act I, Friday 23:47 — a worn rental-apartment desk at night, aluminum rain window, amber desk lamp, and warm wood grain. The room is tired but not dead black.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic night interior, 16:9, contemporary 2026 Chinese old rental apartment at 23:47. Side-on view of a modest warm-toned wood desk; a silver aluminum sliding window on the left with rain streaks and soft blue city light; an amber 2700K desk lamp on the right creates a small, believable light cone over a steaming bowl, a face-down phone, a folded paper note, a closed notebook, and a small potted pothos. Warm wood grain is readable, the wall and floor have colored gray-brown shadows, and a faint blue window rim balances the amber pool. The room feels lived-in and breathable, not dramatic or empty. Gouache and oil-painterly realism, soft watercolor transitions, restrained Makoto Shinkai-like warmth, controlled detail, visible paper grain, no text, no UI, no black void, no orange overlay, no neon, no plastic PBR, no cyberpunk.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Night city and opposite residential windows seen through rain glass, faint cool rainfall, and distant warm room lights. | `0.04×` |
| Mid | `01_mid.png` | Aluminum window frame, wall, floor, socket, chair, bookshelf edge, curtain edge, and window backing. | `0.16×` |
| Hero | `02_hero.png` | Wood desk surface, amber lamp cone, bowl, phone, paper note, notebook, pen, pothos, and warm contact shadows. | `0.40×` |
| Foreground | `03_foreground.png` | Near desk edge, chair back, curtain corner, floating dust in the lamp beam, and soft window condensation. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| Hot bowl | `(0.47, 0.58)` | Press to settle the bowl and release a subtle steam ribbon. |
| Face-down phone | `(0.64, 0.63)` | Tap to briefly pulse its edge light; no message UI appears. |
| Folded note | `(0.58, 0.70)` | Tap to lift one fold; runtime text only. |
| Lamp switch | `(0.78, 0.53)` | Press to shift amber warmth by one step while retaining the window balance. |
| Window handle | `(0.21, 0.44)` | Press to open 3–4 cm: rain sound and curtain motion gently increase. |

### Lighting hexes

`#1B2A38` window shadow · `#304954` blue rim light · `#858878` wall midtone · `#C4B89F` warm paper · `#D19B5E` sun-warm wood · `#F2BE72` amber lamp core · `#FFD18A` steam highlight · `#6E8F50` pothos leaf

## 03 · `scene_03_hallway_outage_awning`

**Moment**: Act II, Saturday outage night — a dim old-building hallway with light leaking under a door, then A-Zhen's warm congee stall under an awning with red plastic stools and rising white heat.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic night scene, 16:9, contemporary 2026 Chinese old residential district during a brief power outage. Foreground: narrow half-landing hallway, green-gray lower wall paneling, worn concrete stair edge, faint blue outdoor light, and a soft amber glow leaking under a closed apartment door. Through the open stairwell toward the street below: A-Zhen's small congee stall under a modest rain awning, one warm-white bulb, steam rising from a covered pot, red plastic stools, a folded cloth, and a wet alley ground with soft warm reflections. The hallway is dim but breathable with colored shadows; the stall is a grounded practical light source, not a fantasy glow. Gouache and oil-painterly realism, soft watercolor depth, restrained Makoto Shinkai-like warmth, honest old-building materials, no horror atmosphere, no neon, no text, no UI, no pure black, no red lantern, no cyberpunk.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Distant residential windows during outage, blue rainy night, one or two faint neighbor lights, and street depth. | `0.04×` |
| Mid | `01_mid.png` | Stairwell walls, concrete steps, wall skirt, electric box, open doorway, stall canopy, counter backing, and wet ground. | `0.18×` |
| Hero | `02_hero.png` | Door-under light, stair handrail edge, congee pot, warm-white bulb, rising steam, red stools, and awning dry zone. | `0.42×` |
| Foreground | `03_foreground.png` | Near stair rail, wall corner, doorway edge, rain line, and soft blurred stool edge in the lower-left. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| Door-under light | `(0.30, 0.69)` | Tap to leave the neighbor's light on; no score or popup. |
| Congee pot lid | `(0.72, 0.49)` | Drag 2–3 cm sideways; a stronger steam plume escapes. |
| Red plastic stool | `(0.60, 0.69)` | Press for a familiar plastic knock; drag 8 cm max under the awning. |
| Awning drip point | `(0.86, 0.72)` | Tap to release one bead and a tiny wet-ground ripple. |
| Stair handrail | `(0.16, 0.47)` | Touch to shift focus toward the stall without camera shake. |

### Lighting hexes

`#101E2E` outage shadow · `#304954` stairwell blue · `#858878` concrete midtone · `#C4B89F` door underglow · `#FFF3D9` warm-white bulb · `#F2BE72` steam warmth · `#B8422F` red stool · `#35454A` wet alley reflection

## 04 · `scene_04_dusk_doorway_kitchen`

**Moment**: Act III, Sunday tangerine dusk — an old-apartment door handle with an insulated food bag, then a home cooking corner glowing under a warm practical light.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic dusk interior, 16:9, contemporary 2026 Chinese old apartment doorway and home kitchen corner. Foreground-right: aged metal door handle with a soft insulated food bag hanging from it, a small warm hand shadow, and one tangerine nearby. Through the doorway-left: a modest family kitchen corner with off-white square wall tiles, a gas stove, a steaming pot, a wooden chopping board, soy-sauce bottle, ceramic spoon, floral thermos, and a warm range-hood bulb. Late Sunday dusk enters as tangerine-gold light, mixing with a small 2900K practical kitchen light. The scene is warm, lived-in, materially specific, and restful, with clean counter space and visible everyday wear. Gouache and oil-painterly realism, soft watercolor edges, restrained Makoto Shinkai-like warmth, colored shadows, no text, no UI, no orange grading overload, no black void, no plastic PBR, no cyberpunk.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Tangerine dusk neighborhood through a small window, distant balcony foliage, and warm haze. | `0.04×` |
| Mid | `01_mid.png` | Door frame, doorway, kitchen wall tiles, window frame, shelf backing, range hood, and dusk backing light. | `0.18×` |
| Hero | `02_hero.png` | Door handle, insulated bag, tangerine, pot, chopping board, thermos, ceramic spoon, and warm food steam. | `0.42×` |
| Foreground | `03_foreground.png` | Near door edge, table corner, folded napkin, dusk light shaft edge, and gentle paper/cloth grain. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| Door handle | `(0.68, 0.52)` | Press to unlatch and receive the insulated bag. |
| Insulated food bag | `(0.73, 0.61)` | Drag 6 cm toward the kitchen counter; its soft shadow follows. |
| Pot lid | `(0.34, 0.47)` | Drag 2–3 cm sideways; steam plume briefly strengthens. |
| Floral thermos | `(0.55, 0.52)` | Tap to pop the cap with one faint steam wisp. |
| Tangerine | `(0.81, 0.69)` | Press to roll it 1 cm across the door threshold. |

### Lighting hexes

`#4A5560` dusk shadow · `#707C74` cool tile shadow · `#DAD5C8` tile base · `#F5C77D` tangerine window light · `#E8A558` warm wall patch · `#FFD18A` range-hood bulb · `#B23E32` thermos red · `#C77E2D` tangerine peel accent

## 05 · `scene_05_morning_open_window`

**Moment**: Act IV & Finale, Monday morning — a freshly opened sunny old window, drying white cloth moving in the breeze, pothos new leaves, and warm memorial objects at the desk edge.

### `gflow` / Nano Banana prompt

```text
Painterly-realist cinematic morning finale, 16:9, contemporary 2026 Chinese old apartment. A warm old window is pushed open left-of-center; clear pale-blue morning sky and neighboring trees breathe outside. A steel drying rack holds soft white cotton cloth moving in a light breeze, sunlight passes through it into warm interior dust. On the sill and desk edge: pothos with a small unfurling new leaf, a warm ceramic mug, a natural wood photo frame with the face respectfully cropped, a folded note, and a small keepsake dish. Bright terrazzo, cream curtain, and warm wood carry sunlight without glare. The room feels reset, hopeful, and quietly alive, with one clean breathing area for UI. Gouache and oil-painterly realism, soft watercolor edges, restrained Makoto Shinkai-like warmth, luminous midtones, detailed paper/cotton/ceramic only where touched, no text, no UI, no black void, no plastic PBR, no cyberpunk, no overexposed bloom.
```

### Layers

| Layer | File | Content | Parallax |
| --- | --- | --- | --- |
| Far | `00_far.png` | Clear morning sky, neighboring apartment edge, distant balcony, foliage, and clean atmospheric haze. | `0.04×` |
| Mid | `01_mid.png` | Open window frame, outdoor foliage, curtain rod, upper cloth, tiled sill, terrazzo floor, and wall. | `0.16×` |
| Hero | `02_hero.png` | Sunlit desk, drying rack, white cotton cloth, pothos new leaf, mug, photo frame, folded note, and keepsake dish. | `0.40×` |
| Foreground | `03_foreground.png` | Near curtain edge, desk corner, sunbeam dust motes, and one soft foliage shadow in the lower frame. | `1.0×` |

### Interactive prop anchors

| Prop | Anchor `(x, y)` | Interaction |
| --- | --- | --- |
| White cotton cloth | `(0.46, 0.34)` | Drag to ripple and release a few warm dust motes. |
| Pothos new leaf | `(0.29, 0.59)` | Touch to bend aside with delayed elasticity. |
| Folded note | `(0.57, 0.61)` | Tap to open one fold; runtime text only. |
| Photo frame | `(0.65, 0.55)` | Press to tilt 5 degrees; a warm specular travels across glass. |
| Window handle | `(0.19, 0.48)` | Press to open the breeze one level; curtain and dust speed gently increase. |

### Lighting hexes

`#707C74` breathable shadow · `#AEC8D4` morning sky · `#E4D8C7` sun-washed concrete · `#EEE7D7` curtain cream · `#F7D9A0` translucent cloth glow · `#FFF0C9` sunlight patch · `#6E8F50` pothos leaf · `#A9BBA8` celadon mug

## Total manifest

| Scene | Act / role | Plates |
| --- | --- | --- |
| `scene_00_title_warm_window` | Title Key Art | 4 |
| `scene_01_rain_commute_store` | Prologue | 4 |
| `scene_02_apt_night_desk` | Act I | 4 |
| `scene_03_hallway_outage_awning` | Act II | 4 |
| `scene_04_dusk_doorway_kitchen` | Act III | 4 |
| `scene_05_morning_open_window` | Act IV & Finale | 4 |

**File path:** `/home/dianrobot/pkson/docs/reboot_v9/art/04_scene_plates_asset_spec.md`  
**Total plate count:** **24**
