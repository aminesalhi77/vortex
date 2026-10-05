# Vortex — Character Creation (enriched)

> **How to read this file.** Sections 0–8 below are `15_character_creation.md`, unchanged: it is the authority for every number, id and rule. Parts II–VII after it are the task-15 pack's additions: the peoples' lore, trait texts, animation personality, voice and speech, the creation screen's feel, and the decisions the implementation made where the doc left room. Where the two ever disagree on a number, the doc wins and the addition is a bug.

---

# Vortex: Character Creation, Races, HD Player (design for tasks 15a–15f)

Design only. No code here. Revision 2, October 3, 2026, written against the October 2 project snapshot and checked in Godot 4.7.2.
Read with `VISION.md`, `PROJECT_BRIEF.md`, `.clinerules`, `docs/skills/character-customization.md`,
`docs/skills/character-classes-abilities.md`, `docs/skills/character-progression-system.md`,
`docs/skills/sandbox-visual-style-animation.md`.

**Revision 2 changes (user, Oct 3):** every category has **types** (shape/model), not only colors, clothing included; **every race has its own body art** (the reference picture is the Human male default only); **every race has male and female bodies and heads**; builds are Skinny / Average / Muscular / Fat; full animation set (walk, run, attack, dodge…); nothing is tied to one screen resolution.

---

## 0. Decisions this design is built on

| # | Decision | Why / evidence |
|---|---|---|
| D1 | **Player footprint stays 32×48 world px (2×3 tiles). Sprite art is 48×72 (1.5× density)**, shown at scale 2/3. | User decision. The reference picture is ~29×71 art px, so 48×72 keeps all its detail. |
| D2 | Every character layer uses one shader: **palette lookup + "sharp pixel" 4-tap filter**, texture filter *linear*. | Rendered in Godot 4.7.2: at 720p plain *nearest* drops whole pixels (an eye vanishes); the sharp filter keeps every pixel at any window size and zoom (0.7–2.5). |
| D3 | **Hitbox 14×44** (`HALF_W` 7 unchanged, `BODY_H` 26 → 44). Needs 3 tiles of headroom; 1-wide shafts still fit. Height option is cosmetic: hitbox never changes. | Fixes known issue #1 (head drawn inside the ceiling). |
| D4 | **Auto-crawl** in 2-tile gaps (hitbox 14×28, 50% speed). | Seed 20260227, x −800..800: **53% of walkable cave floor has exactly 2 tiles of headroom**. World gen stays untouched. |
| D5 | No fixed screen size. UI is laid out on the existing **1280×720 virtual canvas** (`stretch/mode = canvas_items`) with anchors/fractions, plus `stretch/aspect = expand`. | User plays at 1920×1080; others bigger. UI kit frames (2× art) land on whole pixels at 1080p (×3), 1440p (×4), 4K (×6). |
| D6 | Classes stay gameplay-only. Only class visual = the held weapon. Customization never draws in the weapon slot. | Brief constraint. |
| D7 | **Body and clothing are separate layers.** Base body = race × gender × build (each race has its own body art). Clothing = type × gender × build, **shared by all races** (all races of one gender × build share joint positions and anchors, so a tunic fits a Hollin and a Vessari). | User: types for everything, own body per race, female bodies. |
| D8 | **Appearance is data** (string ids), never baked textures. Every option works with every other option; a contact sheet tests it. | `character-customization.md`. |
| D9 | **Type and color are always separate choices.** Types swap art; colors swap palette ramps (no new art). Some "types" are palette-only where that looks identical (gloves/bracers recolor hand and wrist pixels; skin patterns switch on pixels already painted in the race body). | Keeps the art count finite. |
| D10 | **Art production route — decision needed, §7.4.** Full scope ≈ 25,000 animation frames + ~290 small images. Recommended: render bodies/clothing from 3D into the exact pixel format below; hand-pixel faces and hair. Code is identical whichever route is chosen. | Counted in §7.4. |

Evidence images in this folder: `15_size_compare.png`, `15_hd_sprite_render_1080p.png` / `_720p.png` (Godot render: current sprite · 48×72 nearest · 48×72 sharp shader), `15_creation_layout.png` (wireframe drawn at 1920×1080). `.gdignore` keeps Godot from importing them.

### Contradictions found in the docs (resolved here: confirm or overrule)
| Where | Conflict | Resolution |
|---|---|---|
| Task brief: "there is no character creation screen" | `scenes/ui/character_select.tscn` + `scripts/ui/character_select.gd` exist (class, name, 2 swatch rows; uses `StyleBoxFlat`, which breaks the `.clinerules` UITheme rule). | 15d replaces that script; scene path and `GameSession.CHARACTER_SELECT_SCENE` are kept. |
| Task brief: Confirm "moves to world creation" | Today: Main → **World create → Character** → Loading. | New flow: Main → **Character → World create** → Loading. 15d edits `main_menu.gd` + `world_create.gd`, so it lands **after 14i**. |
| VISION/brief: player 32×48 | Code: sprite 28×44, hitbox 14×26. | D1 + D3. |
| Combat pack 11A | `PlayerCombat.HITBOX = (14, 26)`. | 15c sets (14, 44) if 11A is in; otherwise 15c's prompt notes it for 11A. |
| Brief §18 "player light radius 4" | Code: `WorldRenderer.LIGHT_RADIUS = 24.0`, `LIGHT_MIN = 0.50` (consts). | Light traits are % of `LIGHT_RADIUS` and need a read-only hook (§1.4). |
| Brief: `cline_tasks/WORLDGEN_PIPELINE.md` | Not in the snapshot. | Not needed here. |
| Snapshot has no `assets/` | ui/tiles/weapons probes + boot fail **in the snapshot only** (missing PNGs, `blur_bg.gdshader`). cave 161/161, gameplay 27/27, perf 6.9 ms pass. | Every new check passes with or without art (fallback to procedural placeholders / `PlayerSprite`). |

---

## 1. Race system

### 1.1 Lore hook
When the Wells sealed, the expeditions below were sealed in with them. Two hundred years in the layers changed their descendants. Now the Wells are open and they are climbing out. Humans are the surface folk who never went down.

### 1.2 Base stats (Human = baseline, all race modifiers 0)
| Stat id | Human base | Unit | Hooked in code |
|---|---|---|---|
| `max_life` | 100 | life | 11A `PlayerCombat.max_hp` |
| `max_mana` | 100 | mana | 11A `PlayerCombat.max_mana` |
| `defense` | 0 | damage − def/2 | 11A `Health.defense` |
| `damage` | 100% | all damage | 11C |
| `melee/ranged/magic/summon_damage` | +0% | adds to `damage` per category | 11C |
| `crit` | 4% | chance | 11A |
| `life_regen` | 100% | × 11A `hp_regen` (1.0/s) | 11A |
| `mana_regen` | 100% | × 11A `mana_regen` (12/s) | 11A |
| `move_speed` | 100% | × `WALK_SPEED` 150 px/s | player.gd |
| `jump` | 100% | × `JUMP_SPEED` 420 | player.gd |
| `mining_speed` | 100% | divides break time | mining_controller.gd |
| `reach` | 5 tiles | `MAX_MINING_REACH` | mining_controller.gd |
| `light_radius` | 100% | × `LIGHT_RADIUS` (24) | **hook, 15f** |
| `dark_floor` | 0.50 | player's `LIGHT_MIN` | **hook, 15f** |
| `knockback_taken` | 100% | × knockback | 11A/11B |
| `fire_taken` / `lava_taken` | 100% | × damage | 12 / later |
| `notice_range` | 100% | × enemy detection range | 11B |
| `minion_slots` | 1 | count | later |
| flags | — | `immune_poison`, `immune_burn`, `immune_knockback`, `ore_sense` … | per system |

### 1.3 The six races (stats)
Budget: 1 pt ≈ 10 life / 20 mana / 2 def / 5% damage / 2% crit / 5% move / 5% jump / 15% mining / 50% life regen / 25% mana regen / 10% light / 25% knockback. Trait budgets: immunity 2 (knockback immunity 3), half lava 1, ore glint 1, Quiet Step 2, Nightsight 2, Sunshy 3, Quenched 3, Dense 2, Kindling 3. Every race nets within ±1 pt; 15a stores each trait's budget in `races.json` and the probe sums them.

| Race (id) | Lore | Stat mods | Positives | Negatives | Starting item | Budget |
|---|---|---|---|---|---|---|
| **Human** (`human`) | Surface folk of the nine cities, the ones who stayed above. | none | — | — | none | 0 |
| **Hollin** (`hollin`) — Stonebeds | The quarry expedition, sealed in the Stonebeds. Stone dust settled into their skin; they feel the grain of rock like a pulse. | mining +30%, defense +4, knockback ×0, move −12%, jump −10%, max_mana −40, water move −30% | **Grainsense** +30% mining, ore within 3 tiles glints through walls. **Rooted** never knocked back. **Stonehide** +4 defense. | **Heavy** −12% move, −10% jump. **Dense** sinks: −30% move in water. **Dull Hum** −40 max mana. | 15 Torches | +8 / −8.4 |
| **Vessari** (`vessari`) — Crystal Caverns | The singers' expedition. When the Silence fell their voices froze into the crystal, and the crystal grew back into them. | max_mana +40, mana_regen +25%, light +20%, crit +3%, max_life −20, defense −4, knockback +50% | **Resonance** +40 mana, +25% mana regen. **Inner Light** +20% light radius. **Prism Eye** +3% crit. | **Brittle** −20 life, −4 def. **Echoing** +50% knockback. *(Glassbones ×1.5 fall damage once it exists.)* | Tuning Shard (crystal ore within 8 tiles pulses) | +6.5 / −6 |
| **Murrow** (`murrow`) — Fungal Deeps | The garden expedition survived by eating what grew in the Deeps, and it grew into them. | life_regen +100%, max_life +20, poison immune, damage −10%, fire_taken +50% (burns 2×), light −10% | **Mending Threads** life regen ×2. **Sporeblood** poison immune. **Hardy** +20 life. | **Kindling** +50% fire damage, burns last 2×. **Soft Hands** −10% damage. **Dim-eyed** −10% light. | 5 Mendcaps (+20 life over 5 s) | +6 / −6 |
| **Cindrel** (`cindrel`) — Ash Halls | The forge expedition went deepest before the Silence. Ember-hot blood under basalt skin. | damage +10%, burn immune, lava_taken −50%, light +10%, max_mana −40, life_regen −50%, water: −30% move + 2 dmg/s | **Ember Blood** burn immune, half lava damage. **Forge Temper** +10% damage. **Warm Glow** +10% light. | **Quenched** water: −30% move, 2 dmg/s. **Ashen Mind** −40 mana. **Slow Mend** −50% life regen. | Ember Flask (held light, works underwater) | +6 / −6 |
| **Hushed** (`hushed`) — The Mouth | Not descendants: people standing at a Well the night it sealed, swallowed and spat back out by the hum, unaged and memoryless. | dark_floor 0.70, notice_range −30%, move +10%, max_life −20, knockback +25%, on surface: damage −10%, life_regen ×0 | **Nightsight** unlit tiles stay ≥ 70% bright for you. **Quiet Step** enemies notice at 70% range. **Light-footed** +10% move. | **Hollow** −20 life. **Sunshy** on the surface −10% damage, no regen. **Unanchored** +25% knockback. | Hum-Stone (points to the nearest Well; to spawn until 14e) | +6 / −6 |

### 1.4 How each race feels in play
| Race | Feel |
|---|---|
| Human | Nothing to work around; the reference every number is balanced against. |
| Hollin | Digs the first layers fast, can't be shoved into pits; jumps short, wades slowly, casts little. The digger. |
| Vessari | Lights caves around them and casts more; every hit sends them flying. Plays from range. |
| Murrow | Out-heals fights they'd lose, shrugs off Fungal poison; kills slower, dreads the Ash Halls. |
| Cindrel | Hits harder, walks the Ash Halls almost carelessly; avoids water, heals slowly. |
| Hushed | Comfortable in the deep and in the dark; weakest on the surface where they start, which pushes them down early. On-theme. |

**Renderer hook (flag):** `light_radius` / `dark_floor` need `WorldRenderer` to read two numbers from the player instead of the consts, a read-only 2-line change with no change to the light grid. Without it, 15f swaps: Vessari Inner Light → "+20 mana, +1% crit"; Cindrel Warm Glow → "+2 defense"; Hushed Nightsight → "+10% more move"; Murrow Dim-eyed → "−5% jump".

### 1.5 Race looks: every race is drawn as its own people
The reference picture = **Human · male · Average · Wanderer tunic**, and it sets the quality bar and style. It is **not** the template for the other races. Each race × gender gets its own turnaround reference before any frames are made (§7.5).

| Race | Silhouette & posture | Avg height (art px; short −4, tall +3, max 71) | Skin tones (8 color ramps) | Skin pattern types (3) | Head shapes (4 per gender) | Ears (4 types) | Race features (3 types + 4 colors) | Race-only eye / hair colors |
|---|---|---|---|---|---|---|---|---|
| **Human** | balanced, upright | 67 | porcelain, fair, light olive, tan (ref), olive, brown, dark brown, deep | clear, freckled, weathered | oval, round, square, long | round small, round large, lobed, notched | — (none) | — |
| **Hollin** | broad shoulders, thick neck, low centre of gravity, slight forward lean | 63 | grey-ochre, slate, sandstone, granite, flint, rust-stone, chalk, basalt-grey | seamed (crack lines), veined (mineral flecks that glint), pitted | heavy brow, blocky, rounded, crag | blunt, ridged, studded, broad | crag-brow ridge, temple stones, knuckle ore-studs | eyes flint, ochre · hair slate, dust-white |
| **Vessari** | tall, slender limbs, very still upright stance | 69 | frost, lilac, pale cyan, rose quartz, smoky quartz, amethyst, aquamarine, pearl | clear, faceted (geometric light planes), clouded (milky inclusions); glow | narrow, heart, angular, long | 4 shard-tipped shapes | shard crown, shoulder shards, single brow shard | eyes prism, violet · hair pale cyan, lilac |
| **Murrow** | soft rounded silhouette, slight hunch, long arms | 65 | moss, fawn, mushroom-grey, lichen, olive-pale, umber-pale, lavender-grey, spore-cream | threaded (mycelium lines), spotted (glowing spore spots), mottled | round, bulb, gaunt, wide | frill short, frill long, torn, double | gill crown, spore lights, temple shelf-fungus | eyes spore-orange, moss · hair moss, fawn |
| **Cindrel** | angular, squared shoulders, heavy forearms | 68 | basalt, charcoal, ash, iron-red, rust, obsidian-violet, ember-brown, slag | cracked (glowing cracks), ash-scaled, smooth basalt with ember freckles | angular, square, hawk, long | swept short, swept long, split, hooked | short horns, swept horns, ember crest | eyes ember, gold · hair char, ember red |
| **Hushed** | thin, light, drifting posture | 67 | pale ash, bone, grey-blue, moon, dusk-lilac, smoke, pale slate, paper | ink-veined, clear pale, hollow shadows | gaunt, oval, narrow, soft | round small, round large, lobed, notched (they were human) | ink mask, hollow eyes, veil-mark | eyes void, ash · hair ink, white |

**Female bodies:** every race has its own female base body for each of the 4 builds (own shoulders, chest, waist, hips, stance) and 4 female head shapes. Nothing is gender-locked: every hair, beard, mark, clothing type and color is available to both.

---

## 2. Character customization

### 2.1 Every category: type and color
Ids are strings. "Type" = different art. "Color" = palette ramp (no new art). ★ = default (reference look, Human male).

| Tab | Category | Types | Colors | Race-specific? | Layer(s) |
|---|---|---|---|---|---|
| (race panel) | Race | 6 | — | — | everything below |
| (race panel) | Gender | male ★, female | — | every race has both | base body + head |
| Body | Body type | **skinny, average ★, muscular, fat** | — | own art per race × gender | base body, clothing fit |
| Body | Height | short, average ★, tall (cosmetic; hitbox fixed) | — | race sets the average | lower-body variant + offset of everything above the hip |
| Body | Skin | — | 8 tones per race | yes | slot `skin` |
| Body | Skin pattern | 3 per race (+ none) | 4 pattern colors per race | yes | slots `pattern_a/b/c` (pixels already painted in the race body; the type switches which set shows) |
| Head | Head shape | 4 per race × gender (48 total) | (skin) | yes | `Head` |
| Head | Ears | 4 per race | (skin) | yes | `Ears` |
| Head | Race feature | 3 per non-Human race (+ none) | 4 per race | yes | `RaceFeature` (+ `Glow`) |
| Face | Eyes | round ★, narrow, hooded, wide, sharp, tired (each with open / half / closed) | 6 natural + 2 race-only | colors partly | `Eyes` (`iris`, `sclera`) |
| Face | Eyebrows | straight ★, arched, thick, thin, scarred, angled | match hair ★ or 10 own | no | `Brows` |
| Face | Nose | straight ★, button, hooked, broad, long, flat | (skin) | no | `Nose` |
| Face | Mouth | neutral ★, thin, full, wide, smirk, stern (+ hurt grimace each) | natural ★ + 4 tints | no | `Mouth` (`lips`) |
| Face | Facial hair | none ★, stubble, mustache, goatee, short beard, full beard | match hair ★ or 10 own | no | `FacialHair` |
| Hair | Hair style | windswept ★, cropped, long loose, ponytail, braid, topknot, undercut, curly crown, buzz, twin braids, shaggy, swept back, bob, mohawk, bald (14 + bald) | 10 + 2 race-only | colors partly | `HairBack`, `HairFront` |
| Hair | Highlight | none ★, tips, streak, two-tone | 10 | no | slot `hair_highlight` (pixels marked in every hair style) |
| Clothes | Top | Wanderer tunic ★ (with cross strap), Delver vest (over shirt), padded jacket, wrap shirt, robe top, sleeveless jerkin | main 12 + trim 12 | no (fits all races) | `Top`, `SleeveFront`, `SleeveBack` |
| Clothes | Bottom | trousers ★ (tucked), loose pants, shorts, skirt, long robe | 12 | no | `Bottom` |
| Clothes | Footwear | tall boots ★, short boots, foot wraps, barefoot | leather 5 | no | `Footwear` (tall boots draw over the bottom; others under) |
| Clothes | Neckwear | neckerchief ★, scarf, cowl, none | trim 12 | no | `Neckwear` (neck anchor, 2 sway variants) |
| Clothes | Belt | buckle belt ★, sash, rope belt, none | leather 5 + metal 4 | no | `Belt` (hip anchor) |
| Clothes | Hands | bare ★, gloves, bracers | leather 5 | no | palette-only: `hand` / `wrist` slots of the arm |
| Marks | Scar | none ★, brow cut, cheek line, lip split, eye cross, burn patch, claw marks | — | no | `Marks` |
| Marks | Marking | none ★, Well-sigil, under-eye lines, jaw lines, freckles, warpaint band, dotted brow | ink 6 | no | `Marks` (`ink`) |
| Marks | Accessory | none ★, headband, hood (down), earring, eyepatch, goggles (on brow), circlet, bandana, nose ring | uses trim / metal | no | `HeadAccessory` |
| Bottom bar | Name | 1–20 chars, trimmed; letters, digits, space, `'` `-`; empty → "Wanderer" | — | — | — |
| Bottom bar | Class | warrior, mage, ranger, summoner | — | — | gameplay only |

**Totals:** 22 type categories · 15 color categories. Every type works with every other type; the contact sheet (15b) renders them all.

### 2.2 Storage: the palette-index system
| Piece | Format | Notes |
|---|---|---|
| Authoring art | normal PNG painted with the race's **key palette** (each slot × shade has one exact key color), + an anchor PNG with marker pixels | From Pixelorama, or from the 3D render pipeline (§7.4). In `assets/reference/character/`. |
| Game art (generated) | **index map PNG**: R = `slot*8 + shade` (32 slots × 8 shades), G = B = 0, A = 255; transparent = A 0 | Built by `cline_tasks/art_tools/charsmith.py`, which **fails loudly on any color not in the key palette**. In `assets/sprites/character/`. |
| Palettes | `data/character_palettes.json`: every ramp as hand-tuned hex lists | Start ramps from the hue-shift `ramp()` (customization skill), tune by eye, store final hex. |
| Per-character palette texture | 8×32 RGBA8 `ImageTexture` (row = slot, column = shade), rebuilt on change | One uniform shared by every layer of the rig. |

| Slot | Shades | Fed by |
|---|---|---|
| 0 `fixed` | outline `#1a1a2e`, white, deep shadow | — |
| 1 `skin` | 6 | skin tone |
| 2–4 `pattern_a/b/c` | 3 each | skin pattern type (selected one = pattern color, the other two = skin) |
| 5 `lips` | 3 | mouth color (natural = derived from skin) |
| 6 `hair` | 6 | hair color |
| 7 `hair_highlight` | 3 | highlight type + color (none = hair) |
| 8 `brows` | 3 | brow color (default = hair) |
| 9 `facial_hair` | 4 | facial hair color (default = hair) |
| 10 `iris` | 3 | eye color |
| 11 `sclera` | 2 | white; Hushed "void" eye = dark |
| 12 `hand` / 13 `wrist` | 4 / 4 | hands type: bare = skin, gloves = leather, bracers = wrist leather + metal |
| 14 `cloth_main` | 6 | top main color |
| 15 `cloth_trim` | 4 | trim (neckwear, shirt under vest, hems) |
| 16 `cloth_bottom` | 5 | bottom color |
| 17 `leather` | 5 | belts, straps, boots |
| 18 `metal` | 4 | buckles, studs, jewelry |
| 19 `ink` | 3 | marking ink |
| 20 `feature` | 5 | race feature color |
| 21 `glow` | 3 | emissive (Vessari facets, Murrow spots, Cindrel cracks); drawn again by `Glow` |
| 22–31 | — | reserved (armor, dyes) |

### 2.3 Layer stack (base body + hair + top/bottom ≈ 80% of the look; the rest is additive)
| Order (back → front) | Node in `CharacterRig` | Kind | Art key |
|---|---|---|---|
| 1 | `HairBack` | head-space | `hair/<style>_back_<sway>` |
| 2 | `RaceBack` | back anchor | `race/<race>_<feature>_back` (shoulder shards, shelf-fungus) |
| 3 | `ArmBack` | upper frames | `body/<race>_<gender>_<build>_arm_back` |
| 4 | `SleeveBack` | upper frames | `top/<type>_<gender>_<build>_sleeve_back` |
| 5 | `BodyLower` | lower frames | `body/<race>_<gender>_<build>_lower` (+ height rows) |
| 6 | `Footwear` (under) | lower frames | `feet/<type>_<gender>_<build>` |
| 7 | `Bottom` | lower frames | `bottom/<type>_<gender>_<build>` |
| 8 | `Footwear` (over: tall boots) | lower frames | same art, drawn here when `over_bottom` |
| 9 | `BodyUpper` | upper frames | `body/<race>_<gender>_<build>_upper` |
| 10 | `Top` | upper frames | `top/<type>_<gender>_<build>` |
| 11 | `Belt` | hip anchor | `belt/<type>_<gender>_<build>` |
| 12 | `Neckwear` | neck anchor | `neck/<type>_<build>_<sway>` |
| 13 | `Head` | head-space | `head/<race>_<gender>_<shape>` |
| 14 | `Ears` | head-space | `ears/<race>_<type>` |
| 15 | `Marks` | head-space | `marks/<scar>`, `marks/<marking>` |
| 16 | `Eyes`, `Brows`, `Nose`, `Mouth` | head-space | `eyes/<type>_<open/half/closed>` … `mouth/<type>_<neutral/grimace>` |
| 17 | `FacialHair` | head-space | `facial_hair/<type>` |
| 18 | `HairFront` | head-space | `hair/<style>_front_<sway>` |
| 19 | `RaceFeature` | head-space | `race/<race>_<feature>` (flag can put it behind `HairFront`) |
| 20 | `HeadAccessory` | head-space | `acc/<type>` (helmets later: `hairMode`) |
| 21 | `HeldSlot` | `Node2D` | the existing `_held_pivot`; class weapon / tool |
| 22 | `ArmFront` | upper frames | `body/<race>_<gender>_<build>_arm_front` |
| 23 | `SleeveFront` | upper frames | `top/<type>_<gender>_<build>_sleeve_front` |
| 24 | `Glow` | copies of 2, 3, 5, 9, 13, 19, 22 | only slot `glow` pixels, unshaded |

- **Frame strips**: 48×72 frames on a **50×74 stride** (1 px gutter so the filter never bleeds); `region_rect` picks the frame; origin = feet (bottom-centre).
- **Head-space** images: 24×24 canvas (hair 32×40), pivot = head anchor pixel; placed every frame at that frame's head anchor (x, y, rotation in 90° steps for the die frames, which is lossless). One image works for every race body, build, height and animation, because all bodies of a gender × build share anchors.
- **Height**: `BodyLower`, `Footwear`, `Bottom` get short/tall variants made by **charsmith** (adds/removes rows in a marked thigh-shin band); everything above the hip shifts by the same delta.

### 2.4 Creation preview rendering
| Item | Rule |
|---|---|
| Node | The same `CharacterRig` as in game. |
| Scale | **4× on the virtual canvas** = 6 screen px per art px at 1920×1080, 8 at 2560×1440, 12 at 3840×2160. Always whole pixels → plain nearest. |
| Size | 192×288 virtual units. |
| Animations | Idle · Walk · Run · Attack (the chosen class's weapon family) · Dodge. |
| Turn | ◀ ▶ flips facing. |
| Backdrop | Surface / Cave / Dark, to check contrast. |
| True-size inset | The character at real in-game size (32×48 × zoom 1.3, sharp shader) on a strip of real tiles. |

---

## 3. Character creation screen
Wireframe: `docs/design/15_creation_layout.png` (drawn at 1920×1080).

### 3.1 Layout (1280×720 virtual canvas; anchors as fractions; `stretch/aspect = expand`)
| Region | Virtual px (x, y, w, h) | Anchors (l, t, r, b) | Contents |
|---|---|---|---|
| Title plate | 440, 8, 400, 44 | 0.344, 0.011, 0.656, 0.072 | "Who climbs out of the dark?" |
| **Preview** | 16, 60, 384, 496 | 0.0125, 0.083, 0.3125, 0.772 | backdrop toggles · 4× preview · anim buttons · turn ◀ ▶ · true-size inset · **🎲 Randomize** · Undo · Redo |
| **Race** | 408, 60, 352, 496 | 0.319, 0.083, 0.594, 0.772 | 2×3 race cards (164×84, portrait = this race's head in the current gender) · **Male / Female** · details (lore, + traits green, − traits red, stat chips vs Human) |
| **Customize** | 768, 60, 496, 496 | 0.600, 0.083, 0.9875, 0.772 | 6 tabs **Body · Head · Face · Hair · Clothes · Marks**; per-tab 🎲 and 🔒; scrolls |
| **Name** | 16, 564, 384, 148 | 0.0125, 0.783, 0.3125, 0.989 | LineEdit (20 chars) · 🎲 race-flavoured name |
| **Class** | 408, 564, 592, 148 | 0.319, 0.783, 0.781, 0.989 | 4 class cards (140×100) |
| **Actions** | 1008, 564, 256, 148 | 0.7875, 0.783, 0.9875, 0.989 | **Create ▶** · Back |

Wider screens: bottom bar keeps its height; Race and Customize take the extra width (grid columns computed from width); Preview min width 384. Taller screens: extra height goes to race details and Customize. Minimum virtual canvas 1280×720.

### 3.2 Tab contents: every category shows a **Type** row (thumbnails) and, if it has one, a **Color** row (swatches)
| Tab | Categories, in order |
|---|---|
| Body | Body type (4 full-body silhouettes) · Height (3) · Skin (8 swatches) · Skin pattern (3 + none, + 4 colors) |
| Head | Head shape (4) · Ears (4) · Race feature (3 + none, + 4 colors; hidden for Human) |
| Face | Eyes (6 + color) · Eyebrows (6 + color) · Nose (6) · Mouth (6 + color) · Facial hair (6 + color) |
| Hair | Style (15) · Color (12) · Highlight (4 + color) |
| Clothes | Top (6 + main/trim) · Bottom (5 + color) · Footwear (4 + leather) · Neckwear (4) · Belt (4 + metal) · Hands (3) |
| Marks | Scar (7) · Marking (7 + ink) · Accessory (9) |

Thumbnails (48×48) are rendered live from the real art **on this character** (current race, gender, build, colors): a head crop for Head/Face/Hair/Marks, the torso or legs for Clothes, a 1× full body for Body. Changing race re-renders every thumbnail.

### 3.3 States (all `UITheme`; no `StyleBoxFlat`)
| Element | Normal | Hover | Selected | Locked / disabled |
|---|---|---|---|---|
| Race card | `box("slot")` | `slot_hover`, name `GOLD_LIGHT`, 1 px raise | `slot_selected`, name `VIOLET_LIGHT` | — |
| Type thumbnail / swatch | `slot` | `slot_hover` + tooltip | `slot_selected` | 🔒 dimmed (randomize skips) |
| Tab | `tab` | `GOLD_LIGHT` text | `tab_active` | — |
| Class card | `slot` | `slot_hover` + bonuses tooltip | `slot_selected` | — |
| Create ▶ | `button` | `button_hover` | `button_pressed` | `button_disabled` while the name is invalid |
Focus order Preview → Race → Customize → Name → Class → Create; arrows move inside grids; Esc = Back; fully usable with a controller.

### 3.4 Live preview update
| Change | Effect | Cost |
|---|---|---|
| A color | rebuild 8×32 palette → 1 uniform | < 0.1 ms |
| A type | swap one layer's texture | < 0.5 ms |
| Race / gender / body type / height | swap base body + clothing fits + head; re-render thumbnails; 120 ms white flash | < 3 ms |
| Race change | keeps every type id that exists for the new race; race-specific ids (skin, pattern, head shape, ears, feature) go to that race's default ★ | — |

### 3.5 Randomize
- 🎲 under the preview: everything not 🔒 (race, gender, body, height, all types and colors; never name or class). 🎲 in a tab header: that tab only.
- Skin and pattern from the race lists; hair color 80% natural / 20% race or dyed; clothes: one base hue → complementary or analogous main/trim/bottom; **top and bottom lightness differ ≥ 0.15**; beard 35% male / 3% female; scar 20%, marking 25%, accessory 30%.
- Seeded RNG; the seed shows in a tooltip so a look can be shared. Undo/redo history (50).

### 3.6 Confirm
1. Validate the name. 2. Build the character dict (§4), `level = 0`, `derived` from `PlayerStats.compute()`. 3. `GameSession.character = dict` (`character_name()` / `character_class()` keep working). 4. `go_to(WORLD_CREATE_SCENE)`; world create's Back returns with every choice intact. No file is written until task 07.

---

## 4. Save format

### 4.1 Character block
```json
{
  "format": "vortex.character",
  "version": 1,
  "id": "c_7f3a9e21",
  "name": "Brann",
  "created": "2026-10-03T14:02:11Z",
  "race": "hollin",
  "class": "warrior",
  "appearance": {
    "gender": "female", "body": "muscular", "height": "short",
    "skin": "skin_hollin_granite", "pattern": "hollin_veined", "pattern_color": "pat_hollin_gold",
    "head": "hollin_f_crag", "ears": "hollin_ridged",
    "feature": "hollin_temple_stones", "feature_color": "feat_hollin_quartz",
    "eyes": "hooded", "eye_color": "eye_hollin_flint",
    "brows": "thick", "brow_color": "match_hair",
    "nose": "broad", "mouth": "stern", "lip_color": "lip_natural",
    "facial_hair": "none", "facial_hair_color": "match_hair",
    "hair": "braid", "hair_color": "hair_ash_blond", "highlight": "tips", "highlight_color": "hair_white",
    "top": "delver_vest", "top_color": "cloth_rust", "trim_color": "cloth_bone",
    "bottom": "loose_pants", "bottom_color": "cloth_charcoal",
    "footwear": "short_boots", "leather": "leather_dark",
    "neckwear": "scarf", "belt": "buckle_belt", "metal": "metal_iron", "hands": "bracers",
    "scar": "brow_cut", "marking": "none", "ink": "ink_soot", "accessory": "headband"
  },
  "progress": { "level": 0, "xp": 0, "xp_overflow": 0, "talents": {} },
  "derived": {
    "version": 1,
    "max_life": 125, "max_mana": 60, "defense": 4, "move_speed": 0.88, "jump": 0.90,
    "mining_speed": 1.30, "melee_damage": 0.50, "flags": ["immune_knockback", "ore_sense"]
  }
}
```

### 4.2 Rules
| Rule | Detail |
|---|---|
| Ids, not indices | Reordering or adding options never breaks a save. |
| Missing field | Default from `data/character_options.json`. |
| Unknown id | That race's default + one `push_warning`, never a crash. |
| Race-specific id from another race | Replaced by the race default (e.g. a Human head on a Hollin). |
| Higher `version` | Refuse with a clear message (same rule as 07). |
| `derived` | Display cache only; recomputed on load and every tick; never read for gameplay. |
| `id` | `c_` + 8 hex from `Crypto.generate_random_bytes`. |

### 4.3 Fit with task 07 (not built yet)
07 plans `player: { x, z, hp, max_hp, selected_slot, character_name, character_class }` in `world.json`. Change: replace `character_name` / `character_class` with `"character": <block>`. Position, hp and inventory stay per world. Characters as their own files (Terraria-style) later use the same block.

---

## 5. Stats pipeline

### 5.1 Where it lives
| File | Role |
|---|---|
| `scripts/entities/player_stats.gd` (`class_name PlayerStats`, RefCounted) | `compute(character, ctx) -> { values, flags, sources }`, pure |
| `data/stats_base.json` | Human baseline |
| `data/races.json` | per race: `add`, `pct`, `flags`, `situational`, traits (name, text, budget), option lists, average height |
| `data/classes.json` | warrior melee +50%, max_life +25%; mage magic +75%, max_mana +50%; ranger ranged +50%, move +30%; summoner minion_slots +1 |

### 5.2 Order (every physics tick, from scratch)
| Step | Source |
|---|---|
| 1 | Base |
| 2 | Race (innate) |
| 3 | Class |
| 4 | Level (progression doc; level 0 = nothing) |
| 5 | Talents (later) |
| 6 | Equipment (later) |
| 7 | Buffs / debuffs |
| 8 | Situational (in water, on surface, crawling, in lava) |
| 9 | Final multipliers (rare) |
| 10 | Flags (immunities override numbers) |
| 11 | Clamp (move 0.25–2.0×, crit 0–100%, knockback ≥ 0, life ≥ 1) |

`value = (base + Σ add) × (1 + Σ pct) × Π final`. All `pct` (race, class, level, gear, buffs) share one additive pool. Examples: Hollin Ranger move = 150 × (1 − 0.12 + 0.30) = **177 px/s**; Human Ranger **195**; Hushed Ranger **210**.

### 5.3 Rules
| Rule | Detail |
|---|---|
| Never permanent | Only `compute()` writes stats; everything reads `player.stats.values[...]`. |
| Sources recorded | `sources["defense"] = [["race:hollin", 4], …]` for the character sheet. |
| Race vs buffs | Race mods are innate (source `race:<id>`, not dispellable); debuffs add into the same pool. |
| Flags beat numbers | `immune_knockback` → 0 even under a +25% debuff; `immune_poison` → poison rejected at application. |
| Appearance never changes stats | Body type, height, gender: cosmetic only (probe: identical stats across 1,000 random looks of one race + class). |
| Situational ctx | `{ in_water, underground, crawling, in_lava }` from `player.gd`. |
| Wiring | `WALK_SPEED`, `JUMP_SPEED`, `break_time`, `MAX_MINING_REACH`; 11A `PlayerCombat` max_hp/max_mana/regens and `Health.defense` if present. |

---

## 6. In-game rendering

### 6.1 The player node
| Today | After 15c |
|---|---|
| `player.sprite: Sprite2D`, 28×44 procedural | `player.rig: CharacterRig` (24 layers, §2.3), scale 2/3 → 32×48 world px |
| `PlayerSprite` builds 8 textures | kept as the last-resort fallback |
| `PlayerAnimation` → 1 frame | `PlayerAnimation` (same name) → `lower_frame`, `upper_frame`, `hair_sway`, `eye_state`, `mouth_state` |
| `_held_pivot` at `HAND = (7, −13)` | reparented to `rig.HeldSlot`, placed at this frame's `hand_front` anchor × 2/3 |
| hitbox 14×26 | 14×44; crawl 14×28 |

### 6.2 How layers animate together
- Lower layers show `lower_frame` (locomotion). Upper layers (`BodyUpper`, `Top`, arms, sleeves) show `upper_frame`: locomotion, **or an action pose while a weapon/tool is used** (legs keep walking while the arms swing).
- Upper layers are offset by the lower frame's **hip anchor** + height delta; head-space layers follow the upper frame's **head anchor**; `Belt` the hip anchor; `Neckwear` the neck anchor.
- Anchors per frame in `data/character_rig.json`, extracted by charsmith from marker pixels (head `#ff00ff`, neck `#00ffff`, hip `#ffff00`, hand_front `#ff0000`, hand_back `#00ff00`, back `#0000ff`). **All race bodies of one gender × build use the same anchors** (charsmith rejects a race body whose anchors differ by > 1 px). That's what lets clothing and head parts fit every race.
- Facing: every layer `flip_h`; `HeldSlot` keeps its mirroring math. Asymmetric details mirror with the character.
- Missing art: missing frame/type → charsmith placeholder of the same id; missing placeholder → `PlayerSprite`. The game never shows a hole.

### 6.3 Class visuals never conflict
| Rule | Detail |
|---|---|
| Weapons only in `HeldSlot` | between head and front arm; the hand closes over the grip |
| Action pose from the weapon's `rig.kind` (`weapons_catalog.json`) | swing / slam / whip / throw → **swing** · thrust → **thrust** · shoot / beam → **aim** · cast / cloud / erupt / meteor / nova / radial / rain / summon → **cast** |
| Hands type (gloves/bracers) | palette only, never a shape on the hand, so grips line up for every weapon |
| Helmets (later) | `hairMode` full / partial / hidden; partial maps the 15 hair styles to 3 hat-hair shapes |

### 6.4 Shader (`assets/shaders/character_layer.gdshader`)
4 `texelFetch` taps on the index map → 4 palette lookups → premultiplied colors → blended with the sharp-pixel weights (`clamp((uv − seam) / fwidth(uv), −0.5, 0.5)`). Never blend raw index values (garbage colors). One `ShaderMaterial` per rig; `Glow` copies draw only slot 21, unshaded.

---

## 7. Animation and art production

### 7.1 Animation table (data in `data/character_rig.json`)
| Anim | Frames | Strips | Driver | Tier |
|---|---|---|---|---|
| idle | 4 | lower + upper | 4 fps; blink every 2.5–6 s (eyes half/closed, 0.12 s) | 1 |
| walk | 8 | lower + upper | distance: 1 frame / 15 world px (≈10 fps at 150 px/s), no foot slide | 1 |
| jump | 2 | lower + upper | takeoff → rise | 1 |
| fall | 2 | lower + upper | 6 fps loop | 1 |
| crawl | 6 | lower + upper | distance: 1 frame / 8 px | 1 |
| swing | 4 | upper | swing progress 0/25/50/75% (`SWING_FROM` → `SWING_TO`) | 1 |
| run | 8 | lower + upper | distance: 1 frame / 19 px (sprint 262 px/s ≈ 14 fps), lean forward | 2 |
| land | 2 | lower + upper | 0.1 s after a fall > 3 tiles | 2 |
| dodge | 6 | lower + upper | 0.32 s | 2 |
| hurt | 2 | lower + upper | 0.2 s on `Health.damaged`; mouth → grimace | 2 |
| die | 6 | lower + upper | on `Health.died`; head anchor rotates 90° on the last 2 frames | 2 |
| thrust | 3 | upper | use progress | 2 |
| aim | 3 | upper | angle to cursor: up > 30°, forward, down < −30° | 2 |
| cast | 3 | upper | raise → hold while channeling → release | 2 |
| climb | 4 | lower + upper | distance on ladder/rope | 3 |
| swim | 6 | lower + upper | 8 fps | 3 |
| **Totals** | lower 56 · upper 69 | | | |

Fallbacks in data: run → walk, land → idle, dodge → crawl, thrust/aim/cast → swing, swim → fall, climb → idle. Tiers ship one at a time.

**Per-race posture**: each race body is drawn (or rendered) with its own stance from §1.5 (Hollin forward lean, Vessari still and upright, Murrow hunch, Cindrel squared, Hushed drift). Anchors stay shared (§6.2), so posture lives in the body art, not in offsets.

### 7.2 Secondary motion
| Part | Behaviour |
|---|---|
| Hair | 3 variants per style (rest / trail / swing-forward): moving → trail; stopping → swing-forward 2 frames, then rest; falling → trail |
| Neckwear | 2 sway variants, same rule as hair |
| Eyes / mouth | blink; hurt = closed eyes + grimace; dodge frame 2 = open mouth |
| Breath | 1 art px chest rise on idle frames 2–3 |

### 7.3 Movement mechanics the animations need
| Mechanic | Rules | Task |
|---|---|---|
| **Crawl** | Auto when walking into a gap with ≥ 2 and < 3 tiles of headroom, or hold S / ↓ on the ground. Hitbox 14×28, 50% speed, no jump. Stands only with ≥ 3 tiles of headroom. | 15c |
| **Dodge roll** | **Ctrl** (rebindable; Z/S/Q/D/Shift/Space/E/C/A/F/R are taken) or double-tap ←/→ within 0.25 s. 6 tiles (96 px) in 0.32 s (300 px/s, faster than sprint's 262), i-frames 0.26 s via `Health` (11A), cooldown 0.8 s, crawl-height hitbox (rolls under 2-tile gaps, then crawls). Not while crawling or airborne. | 15e |
| **Run** | existing sprint (Shift, ×1.75) gets its own animation | 15e |

### 7.4 Art volume — and how to produce it (DECISION D10)
| Group | Strips (types × fits) | Frames per strip | All tiers | Tier 1 only |
|---|---|---|---|---|
| Base bodies | 6 races × 2 genders × 4 builds = 48, × (lower, upper, arm F, arm B) | 56 / 69 | **12,624** | 4,800 |
| Tops | 6 types × 8 fits × (torso + 2 sleeves; jerkin has none) | 69 | **8,832** | 3,328 |
| Bottoms | 5 × 8 | 56 | **2,240** | 880 |
| Footwear | 3 drawn (barefoot = none) × 8 | 56 | **1,344** | 528 |
| **Animation frames** | | | **25,040** | **9,536** |
| Small images (head-space, anchors) | heads 48, hair 63, neckwear 48, belts 24, ears 24, eyes 18, race features 15, mouths 12, marks 12, accessories 8, brows 6, noses 6, facial hair 6 | 1 each | **290** | 290 |
Height variants are generated by charsmith and add nothing to draw.

**Route A: draw every frame (Pixelorama / Nano Banana).** Best possible pixel quality, but 25,000 frames isn't doable for one person. It only works by cutting the scope hard (e.g. 2 builds, 2 tops, Tier 1 only ≈ 2,000 frames).

**Route B (recommended): 3D-to-pixel render pipeline for bodies, clothing and animation; hand pixel art for faces and hair.** Dead Cells-style.
| Step | What |
|---|---|
| Meshes | 12 base bodies (6 races × male/female; AI 3D generators can start them), each with **shape keys skinny / muscular / fat** and a height bone scale; 14 clothing meshes (6 tops, 5 bottoms, 3 footwear) with the same gender + build shape keys. |
| Rig + animation | One shared skeleton; the 16 animations made **once** (Mixamo covers idle, walk, run, jump, roll, hit, death, swim, climb; swing/thrust/aim/cast posed by hand) + a small additive per-race posture layer. |
| Render script (Blender, headless) | Orthographic side camera, exactly 48×72 px per frame at 50×74 stride; **material id → palette slot**, light (N·L) quantized into the slot's shade bands → shade index; 1 px outline pass; anchors from bone positions. Output = the exact index-map strips of §2.2. |
| Hand work | Faces, ears, hair, features, marks, accessories: 290 small images in Pixelorama (3D renders are poor at 6-px faces). Optional touch-up of key frames. |
| Cost | ~26 meshes + 16 animations + 1 script, instead of 25,000 drawings. A new top, or a 5th build, is one mesh or one shape key and then a re-render. |

**Route C: charsmith procedural paper-doll only.** Ships no matter what (§8, 15b) as the placeholder for every id, so the game works from day one. Too plain to be the final art at the reference's level.

All three routes produce the same files, so the code (15a–15f) doesn't change. **Choose the route before 15b's art work starts.**

### 7.5 Reference turnarounds (needed under any route)
One per race × gender = **12 references** (your picture is Human male), made in Nano Banana before modelling or drawing. Prompt template:
> Pixel art character, side view facing right, 48×72 pixels, 1px #1a1a2e outline, 5–6 shade hue-shifted ramps, no anti-aliasing, transparent background, same style and detail level as [the Human reference]. **[Race], [gender]**, [silhouette & posture from §1.5], [skin tone] skin with [skin pattern], [head shape], [ears], [race feature], wearing a plain teal tunic, dark brown trousers, tall brown boots. Full body, neutral idle stance.

Same outfit on all 12 so the race and gender differences are what stand out; clothing types get their own sheets later.

---

## 8. Task files (Cline, in order; each ends `bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**)

| Task | One-line purpose | Creates | Edits | Depends on | Probe checks | Done when |
|---|---|---|---|---|---|---|
| **15a** | Races, stats pipeline, character data + save schema (data only) | `data/stats_base.json`, `data/races.json`, `data/classes.json`, `data/character_options.json` (every type/color id, per race lists, defaults), `data/character_palettes.json`, `scripts/entities/player_stats.gd`, `scripts/core/character_data.gd`, `tests/character_probe.gd` | `game_session.gd` (+`character`, accessors kept), `run_tests.sh` | — | Human = base; every race 1–3 pos + 1–3 neg, budget ±1; examples (Hollin Ranger 177, Human Ranger 195); flags beat numbers; appearance never changes stats (1,000 looks); 1,000 recomputes identical + < 0.1 ms; dict round-trip; missing → defaults; unknown/foreign-race id → race default + warning; higher version refused; name rules; ids unique; every race has 8 skins, 3 patterns, 4 heads × 2 genders, 4 ears, features (3, Human 0); every ramp has its shade count | ALL GREEN; `character_probe` ≥ 40; game unchanged |
| **15b** | `CharacterRig` + palette shader + charsmith (importer **and** procedural placeholders for every id) + contact sheet | `scripts/entities/character_rig.gd`, `assets/shaders/character_layer.gdshader`, `data/character_rig.json`, `cline_tasks/art_tools/charsmith.py`, `assets/sprites/character/**` (generated), `tests/rig_probe.gd` | `run_tests.sh` | 15a | 500 random looks: every layer has a texture; frames 48×72 in 50×74 cells with clean gutters; anchors on every frame; race bodies of one gender × build share anchors ± 1 px; palette texture matches the JSON; CPU compositor equals golden pixels for 3 looks; flip symmetry; **contact sheet** (`.test_logs/contact_sheet.png`: every race × gender × build × top × bottom on tier-1 frames, plus every head part) | ALL GREEN; user checks the contact sheet |
| **15c** | The HD player in game: rig, 32×48 footprint, hitbox 14×44, crawl, tier-1 anims, weapon anchors | `tests/player_rig_probe.gd` | `player.gd`, `player_animation.gd` (v2), `main.gd` (pass `GameSession.character`), `player_combat.gd` `HITBOX` if 11A is in | 15b; best after 14e | 200 sampled 2-tile gaps: crawls through, never stuck, never inside solid; stands only with 3 tiles headroom; held item at hand anchor ± 1 px on every frame, both facings; walk frame by distance; fallback works without art; `gameplay_probe` 27, `perf_walk` within 10% | ALL GREEN; F5: the hero walks, jumps, crawls, swings a pickaxe |
| **15d** | Creation screen + new menu flow | (rewrites) `scripts/ui/character_select.gd`, `tests/creation_probe.gd` | `main_menu.gd`, `world_create.gd`, `project.godot` (`window/stretch/aspect="expand"`) | 15c, **after 14i** | No overlap at virtual 1280×720, 1680×720, 1280×800; preview scale exactly 4; every tab's type + color counts == data (per race); race switch resets only race-specific ids; 1,000 randomizes → valid + contrast; Confirm writes a schema-valid character; Back from world create keeps choices; undo/redo; focus chain | ALL GREEN; F5: New → Character → World → game, same look in game |
| **15e** | Tier-2 anims + run + dodge roll + hurt/die + thrust/aim/cast | `tests/anim_probe.gd` | `player.gd`, `player_animation.gd`, `input_bindings.gd` (+`dodge`) | 15c; uses 11A if present | dodge 96 ± 2 px, i-frames 0.26 s, cooldown, never ends inside tiles (fuzz 1,000); every weapon `rig.kind` maps to an action; every fallback resolves | ALL GREEN |
| **15f** | Race traits in gameplay + starting items | 4 items in `data/items.json` + icons via `art_tools`, `tests/race_probe.gd` | `player.gd` (situational ctx), `mining_controller.gd` (ore glint), combat hooks if 11A–12 present; optional 2-line `world_renderer.gd` hook (§1.4) | 15a, 15c | each situational rule fires; immunities block their status; starting items granted once; Hum-Stone points to spawn until Wells exist | ALL GREEN |
| **15-ART** (separate track) | The real art, by the route chosen in §7.4 | `assets/reference/character/**` → charsmith → `assets/sprites/character/**` | — | 15b | the rig_probe + contact sheet re-run on every art drop | each drop ALL GREEN, placeholders replaced id by id |

Queue fit: 14i → 14e → combat pack (11A–12) can interleave with 15a/15b (no shared files). 15c after 14e. Real art order: Human M+F Average, Wanderer tunic + trousers + tall boots, tier 1 (**444 frames**) first, then the other races' Average bodies, then builds, then clothing types, then tiers 2–3.

Next step: choose the art route (§7.4), then say **"write 15a"** (15a doesn't depend on the route).


---

# Part II — The six peoples

*Who climbs out of the dark?* Two hundred years ago the nine cities sent expeditions down the Wells. Then the Silence fell and the Wells sealed. Now the hum is back and the caps have cracked — and five peoples who were once those expeditions are waiting below, with the humans who chose to follow them.

## Human — *The ones who chose to go down.*

**Home:** The nine cities · **Average height:** 67 px · **Silhouette:** balanced, upright

The surface folk of the nine cities, the ones who never went down. Curious, adaptable, unremarkable — and that is their strength. When the Wells opened, humans were the ones who chose to go down. They have no inherited memory of the Silence, only the hunger to know what happened to their ancestors.

For two hundred years the cities kept the Wells capped with stone and story. Children were told the expeditions had found something wonderful and stayed for it; adults knew better and said nothing. Every family on the surface has a name carved on a Well-rim — a great-great-somebody who climbed down with a lamp and a rope and never pulled on it again. When the hum started and the caps cracked, the cities argued for a season. Then the curious ones packed.

Humans meet the other peoples as cousins who stayed too long in a strange house. Hollin find them quick and careless; Vessari remember their grandparents' names and say them aloud, which unsettles everyone; Murrow feed them; Cindrel test them; the Hushed simply watch them, as if a human face might remind them of something. What humans fear is not the dark. It is finding out the expeditions went down on purpose, and knowing they would have gone too.

- **What they want:** To know what happened below, and to bring someone home.
- **What they fear:** Learning the expeditions went down on purpose.
- **Animation personality:** neutral, upright, curious, unhurried.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 0 / moving 0, head bob x1.0, arm swing x1.0, idle 4.0 fps.
- **Signature moment — Well-sigil:** A small Well-sigil glows on their palm when they stand near a Well.
- **Starting item:** none — humans bring only what the surface gave them.
- **Voice:** neutral, familiar, warm, the baseline; plain speaking voice, unhurried.
- **They say:** “I should have stayed on the surface.” · “The cities are quiet now.” · “I chose to come down.”
- **Names:** Mara, Tobin, Elsie, Corin, Ada, Willem, Jory, Nell…

*No traits: the baseline every other people is measured against (doc §1.3).*

## Hollin — *The mountain does not flinch.*

**Home:** Stonebeds · **Average height:** 63 px · **Silhouette:** broad shoulders, thick neck, low centre of gravity, slight forward lean

The quarry expedition, sealed in the Stonebeds when the Wells closed. Two hundred years of stone dust settled into their skin. They feel the grain of rock like a pulse — they know where a fault line is before they touch it. Slow, patient, unbreakable. They sing in low notes that carry through stone.

They went down to cut the pale stone the nine cities were built from, and they were very good at it. When the Silence fell the galleries did not collapse — the Hollin made sure of that, shoring every arch by lamplight while the air went thick. They stayed because leaving meant digging up through a mountain that had stopped answering, and they had all the time in the world. Somewhere in the second century the dust stopped washing off. Their grandchildren were born the colour of the walls.

Hollin remember everything that was ever carved, and nothing that was only said. They trade with Murrow for food and with Cindrel for tools, and they do not trust Vessari, who ring when you strike them. They think humans are loud and the Hushed are an unfinished sentence. Now that the Wells are open they want one thing: to see whether the cities still stand on the stone their ancestors cut. They fear the one sound a mountain makes before it moves.

- **What they want:** To see whether the cities still stand on the stone their ancestors cut.
- **What they fear:** The sound a mountain makes before it moves.
- **Animation personality:** heavy, deliberate, slight forward lean, low centre — never rushed.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 1 / moving 1, head bob x0.5, arm swing x0.7, idle 3.2 fps.
- **Signature moment — Grain-pulse:** Ore glints pulse through nearby stone as they walk past.
- **Starting item:** 15 × Torch (already in the game)
- **Voice:** deep, gravelly, slow and resonant, like a voice heard through stone; a little vocal fry.
- **They say:** “The stone remembers me.” · “I can feel the fault line.” · “Two hundred years is one breath.”
- **Names:** built from syllables like Bra/Gri/Ko/Tam + nn/st/rk/mm.

| Trait | | What it says on the card | What it does | Budget |
|---|---|---|---|---|
| **Grainsense** | ＋ | Stone has a grain, and you can feel it. Ore glints through the rock within 3 tiles, and you cut it faster than anyone alive. | +30% mining speed; ore within 3 tiles glints through walls | +3.0 |
| **Rooted** | ＋ | You do not move when struck. The mountain does not flinch. | Never knocked back | +3.0 |
| **Stonehide** | ＋ | Two hundred years of dust, pressed into skin. Blades find it harder going than they expect. | +4 defense | +2.0 |
| **Heavy** | − | You were built to stand, not to leap. Every step lands like a dropped block. | -12% move speed, -10% jump | -4.4 |
| **Dense** | − | Water does not hold you up. It barely lets you through. | -30% move speed in water | -2.0 |
| **Dull Hum** | − | The Wells' hum reaches you through a mountain's worth of stone. Magic comes slow and thin. | -40 max mana | -2.0 |

Budget (doc §1.3): positives +8.0, negatives -8.4, net -0.4.

## Vessari — *The song never ended.*

**Home:** Crystal Caverns · **Average height:** 69 px · **Silhouette:** tall, slender limbs, very still upright stance

The singers' expedition. When the Silence fell, their voices froze into the crystal around them, and the crystal grew back into their bodies. They are beautiful, brittle, and always humming a note that never ends. They remember everything — every song, every name, every death. They do not remember why they went down.

The cities sent a choir to sound the caverns: to sing into the dark and listen to what sang back. The last note they held is still held. It runs through every Vessari as a faint, endless hum, and each child is born already carrying it, the way a struck glass carries its ring. Their memory is the crystal's memory — perfect, layered, unforgiving — and the one gap in it is the reason for the descent, which sits at the centre of their history like a flaw in a gem.

Vessari recite the names of the dead to anyone who stands still long enough, including the dead's own descendants, which humans find either beautiful or unbearable. They pity the Hushed, who lost what Vessari cannot lose. They find Hollin restful and Cindrel too loud; they cannot be near Murrow spores without coughing harmonics. They want to finish the song — to find the note that answers theirs. What they fear is a clean break: one hard blow, and a voice two hundred years long goes quiet.

- **What they want:** To find the note that answers theirs.
- **What they fear:** One clean break, and a voice two hundred years long goes quiet.
- **Animation personality:** still, precise, minimal sway, tall.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 0 / moving 0, head bob x0.0, arm swing x0.5, idle 2.8 fps.
- **Signature moment — Held note:** Crystal shards drift into a slow orbit around them during a long idle.
- **Starting item:** Tuning Shard — A sliver of the Crystal Caverns that still hums. Carried, it makes crystal ore within 8 tiles pulse.
- **Voice:** light, clear and musical, slightly echoing as if in a crystal cave; notes ring a moment after.
- **They say:** “I can hear the crystal hum.” · “The song never ended.” · “I remember every name.”
- **Names:** built from syllables like Ae/Ly/Sil/Vae + rien/ssa/lune/theal.

| Trait | | What it says on the card | What it does | Budget |
|---|---|---|---|---|
| **Resonance** | ＋ | The note in you never stops. Mana gathers to it like dew on glass. | +40 max mana, +25% mana regeneration | +3.0 |
| **Inner Light** | ＋ | You carry a little of the caverns' glow with you. The dark gives way a few steps further. | +20% light radius | +2.0 |
| **Prism Eye** | ＋ | Light splits in your eyes and shows you the seams in things — and in things that want to kill you. | +3% critical chance | +1.5 |
| **Brittle** | − | Crystal is hard, not tough. What breaks you does not have to hit twice. | -20 max life, -4 defense | -4.0 |
| **Echoing** | − | Strike a Vessari and they ring — and the ring carries them. Blows send you flying. | +50% knockback taken | -2.0 |

Budget (doc §1.3): positives +6.5, negatives -6.0, net +0.5.

## Murrow — *Everything grows in the dark.*

**Home:** Fungal Deeps · **Average height:** 65 px · **Silhouette:** soft rounded silhouette, slight hunch, long arms

The garden expedition survived by eating what grew in the Deeps, and it grew into them. They are soft, kind, and poisonous under the skin. They out-heal wounds that should kill them. They have forgotten what silence sounds like. They have not forgotten hunger.

They were gardeners and cooks, sent to grow food for the deeper camps. When the Wells closed the deeper camps stopped calling, and the gardeners ate their seed-stock, then their rope, then the pale mushrooms that grew wherever their dead were buried. The mushrooms were good. Their children came out with mycelium threading under the skin, gills behind the ears, and a body that knits itself back together overnight. The Deeps are never quiet — they creak, drip and spore — and a Murrow alone in true silence will start humming to fill it.

Murrow feed everyone, first and without asking: it is the one law they kept. They love Hollin, who eat slowly and say thank you; they are wary of Cindrel, who smell of burning; they leave food out for the Hushed the way you would for a stray. They want the Deeps to be a place people visit rather than a place people end up. What they fear is fire — not the pain of it but the way it keeps going — and, quietly, being hungry again.

- **What they want:** For the Deeps to be a place people visit, not a place people end up.
- **What they fear:** Fire that keeps going. And, quietly, being hungry again.
- **Animation personality:** soft, rolling, slight hunch, always a little off-balance.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 1 / moving 1, head bob x1.0, arm swing x1.0, idle 4.4 fps.
- **Signature moment — Sprouting:** Little mushrooms sprout at their feet when they stand still too long.
- **Starting item:** 5 × Mendcap — A soft red cap from the Fungal Deeps. Eaten: +20 life over 5 seconds.
- **Voice:** soft, wet and breathy, slightly gurgling; kind, a little hoarse.
- **They say:** “Everything grows in the dark.” · “I am never hungry.” · “The rot knows me.”
- **Names:** built from syllables like Pob/Mur/Fen/Tuft + ble/kin/rew/wort.

| Trait | | What it says on the card | What it does | Budget |
|---|---|---|---|---|
| **Mending Threads** | ＋ | Something under your skin is always sewing. Wounds close while you watch. | Life regeneration x2 | +2.0 |
| **Sporeblood** | ＋ | You are already the poison. The Deeps' toxins slide off you like rain. | Immune to poison | +2.0 |
| **Hardy** | ＋ | Soft is not the same as weak. You bend where others snap. | +20 max life | +2.0 |
| **Kindling** | − | Fire remembers you. It burns twice as long, twice as hot. | +50% fire damage taken; burns last twice as long | -3.0 |
| **Soft Hands** | − | Gardener's hands, not a soldier's. Your blows land kindly whether you mean them to or not. | -10% damage | -2.0 |
| **Dim-eyed** | − | Your eyes grew up by spore-light. Lamps never seem to reach quite as far for you. | -10% light radius | -1.0 |

Budget (doc §1.3): positives +6.0, negatives -6.0, net +0.0.

## Cindrel — *The forge still burns.*

**Home:** Ash Halls · **Average height:** 68 px · **Silhouette:** angular, squared shoulders, heavy forearms

The forge expedition went deepest before the Silence. They stoked the Wells' fires and stayed to keep them burning. Ember-blood runs under basalt skin. They are hot-tempered, generous, and afraid of nothing except water. They will not go near the ocean.

The cities sent smiths down to tend the great fires that drove the Wells' machinery, and when everything else stopped, the fires did not — the Cindrel would not let them. Two hundred years of breathing forge-air turned their blood to slow embers and their skin to cooling stone. A Cindrel's cracks glow brighter when they are angry, which is often, and dimmer when they are ashamed, which they will deny. They count their history in rekindlings: every time the great fire nearly died and someone fed it.

Cindrel give gifts loudly and take offence quickly, and both pass like weather. They respect Hollin, who make things that last, and quarrel with Murrow, whose halls they once tried to light. They think Vessari are beautiful and too easily broken, and they are oddly gentle with the Hushed. They want the world above to know who kept the fires burning while it slept. They fear water: the hiss of it, the way it steals heat, the way an ember goes black and does not come back.

- **What they want:** For the world above to know who kept the fires burning.
- **What they fear:** Water. The hiss of it, and the ember that goes black and does not come back.
- **Animation personality:** sharp, angular, quick, squared shoulders.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 0 / moving 1, head bob x0.5, arm swing x1.0, idle 5.0 fps.
- **Signature moment — Steam and sparks:** Ember sparks drift off them while they are in water.
- **Starting item:** Ember Flask — Forge-fire in thick glass. Held, it lights the way, even underwater.
- **Voice:** hot, rough and quick, with a crackle in the throat like embers; clipped and forceful.
- **They say:** “The heat doesn't bother me.” · “Water is for other people.” · “The forge still burns.”
- **Names:** built from syllables like Ash/Kal/Vor/Tyr + ka/rek/dra/ix.

| Trait | | What it says on the card | What it does | Budget |
|---|---|---|---|---|
| **Ember Blood** | ＋ | Your blood is slow fire. Flame cannot burn what is already burning, and lava is merely very warm. | Immune to burning; half lava damage | +3.0 |
| **Forge Temper** | ＋ | Two centuries of hammer-work in your shoulders. You hit like the anvil hits back. | +10% damage | +2.0 |
| **Warm Glow** | ＋ | Your cracks shed a little light of their own. The dark keeps a polite distance. | +10% light radius | +1.0 |
| **Quenched** | − | Water steals your heat. In it you slow, hiss, and hurt. | In water: -30% move speed and 2 damage per second | -3.0 |
| **Ashen Mind** | − | The forge burned the patience for spellwork out of you. | -40 max mana | -2.0 |
| **Slow Mend** | − | Stone cools slowly and heals slower. A Cindrel wears a wound for a long time. | -50% life regeneration | -1.0 |

Budget (doc §1.3): positives +6.0, negatives -6.0, net +0.0.

## Hushed — *...where was I?*

**Home:** The Mouth · **Average height:** 67 px · **Silhouette:** thin, light, drifting posture

Not descendants. People standing at a Well the night it sealed, swallowed and spat back out by the hum. Unaged, memoryless. They do not remember their names. They do not remember why they are here. They see in the dark better than anyone, and they are uncomfortable in the sun. They are kind, quiet, and something is missing from them that will never come back.

They come up out of the Mouth one at a time, years apart, wearing clothes two centuries out of fashion, with ink-dark veins and eyes that have learned the dark too well. Some carry a ring or a letter they cannot read the meaning of. None of them carry a name, so they take one — from an object, a word they like the sound of, the first thing someone calls them. They are the same age they were the night the Well sealed. They will not say what they saw inside, because they do not know, and the not-knowing has a shape they can feel.

Every other people treats the Hushed as a question. Humans search their faces for family resemblance. Vessari try to sing the missing memory back and fail. Murrow feed them, Cindrel guard them, Hollin set them to work, because work is a kind of remembering. The Hushed want to find the moment they lost — or, failing that, to make enough new moments that the gap stops mattering. What they fear is the sun, which shows them too clearly, and the hum, which sometimes says their old name.

- **What they want:** To find the moment they lost — or to make enough new ones that the gap stops mattering.
- **What they fear:** The sun, which shows them too clearly. And the hum, which sometimes says their old name.
- **Animation personality:** drifting, weightless, delayed reactions.
  - In numbers (runtime posture layer, never more than 1 px): lean idle 0 / moving 0, head bob x0.5, arm swing x0.6, idle 3.4 fps, reactions 0.08 s late, drifts.
- **Signature moment — Late shadow:** Their shadow lags 0.2 seconds behind them.
- **Starting item:** Hum-Stone — It hums a little louder toward the nearest Well. Held, it points the way.
- **Voice:** hollow, thin, whisper-adjacent; slightly delayed, as if the sound arrives late.
- **They say:** “...where was I?” · “I forgot my own name again.” · “The dark is friendlier than the sun.”
- **Names:** Moth, Vesper, Quill, Lull, Wick, Seam, Murmur, Dusk…

| Trait | | What it says on the card | What it does | Budget |
|---|---|---|---|---|
| **Nightsight** | ＋ | The dark is not a stranger to you. Unlit places stay bright. | Unlit tiles stay at least 70% bright for you | +2.0 |
| **Quiet Step** | ＋ | You were swallowed by the hum and it left no sound on you. Things notice you late. | Enemies notice you at 70% of their usual range | +2.0 |
| **Light-footed** | ＋ | You weigh less than you should, as if part of you never came back up. | +10% move speed | +2.0 |
| **Hollow** | − | Something is missing from you, and it was holding some of your life. | -20 max life | -2.0 |
| **Sunshy** | − | Under open sky you feel watched, and you flinch from your own blows. Nothing mends up here. | On the surface: -10% damage, no life regeneration | -3.0 |
| **Unanchored** | − | Nothing holds you to the ground but habit. A hard blow moves you further than it should. | +25% knockback taken | -1.0 |

Budget (doc §1.3): positives +6.0, negatives -6.0, net +0.0.

# Part III — The four callings

| Class | Weapon | Bonuses (doc §5.1) | In one line |
|---|---|---|---|
| **Warrior** | Sword + shield | +50% melee damage, +25% max life | Stands at the front and stays there. |
| **Mage** | Staff | +75% magic damage, +50% max mana | Turns the Wells' hum into fire and light. |
| **Ranger** | Bow | +50% ranged damage, +30% move speed | Never where the enemy is looking. |
| **Summoner** | Wand | +1 minion slot, minions scale with player level | Never fights alone. |

Class lines (spoken from the V menu): Warrior: “Stand behind me.” / “Hold the line.” / “Through me, not past me.” · Mage: “Knowledge is a weapon.” / “Everything is a pattern.” / “One spell is worth a thousand swords.” · Ranger: “You won't see me coming.” / “Slow and steady.” / “I already won.” · Summoner: “Meet my friends.” / “I am never alone.” / “They come when I call.”

# Part IV — Voice (task 15g) and speech (task 15h)

Every action can voice, and every people sounds like itself. 12 voice sets (6 races × 2 genders) × 13 categories = 156 sounds, in `assets/audio/voice/player/<race>_<gender>_<category>.ogg`.

| Category | When | Direction |
|---|---|---|
| `hurt_light` | damage below 20% of max life (any damage while 11A is absent) | "ah", "ugh", a small inhale |
| `hurt_heavy` | damage of 20%+ of max life, or life left at 25% or less | real pain, gasping |
| `death` | player.dead false -> true (interrupts everything) | long, final |
| `attack_light` | swing / thrust / aim start with a weapon | effort grunt |
| `attack_heavy` | every 4th weapon swing in a chain, or a cast start (50%) | real yell |
| `dodge` | player.dodging false -> true | quick breath out |
| `land` | landing after a fall of more than 3 tiles (48 px, = the land anim) | small "oof" |
| `jump` | leaving the floor with upward speed (not a walk off a ledge) | small effort |
| `mine` | swing start with a tool or an empty hand | effort per swing |
| `level_up` | character.progress.level goes up, or PlayerVoice.level_up() | triumphant |
| `boss_taunt` | a node in group "boss" comes within 480 px, or PlayerVoice.boss_taunt() | competitive shout |
| `idle_breath` | standing still: one breath every 4-8 s | subtle |
| `idle_sigh` | after 20 s of standing still, 15% of breaths become a sigh | rare, ambient |

| People | Voice | Pitch | Formants | Tempo | Colour |
|---|---|---|---|---|---|
| Human | neutral, familiar, warm, the baseline; plain speaking voice, unhurried | ×1.00 | ×1.00 | ×1.00 | none |
| Hollin | deep, gravelly, slow and resonant, like a voice heard through stone; a little vocal fry | ×0.78 | ×0.90 | ×0.82 | gravel, echo |
| Vessari | light, clear and musical, slightly echoing as if in a crystal cave; notes ring a moment after | ×1.12 | ×1.04 | ×0.95 | shimmer, echo |
| Murrow | soft, wet and breathy, slightly gurgling; kind, a little hoarse | ×0.96 | ×0.97 | ×0.93 | wet |
| Cindrel | hot, rough and quick, with a crackle in the throat like embers; clipped and forceful | ×1.04 | ×1.00 | ×1.22 | gravel, crackle |
| Hushed | hollow, thin, whisper-adjacent; slightly delayed, as if the sound arrives late | ×1.02 | ×1.06 | ×0.91 | echo, whisper, delay |

Gender: male = lower register, chest resonance; female = higher register, slightly brighter. The settings screen has **voice pitch** (0.8×–1.2×) and **voice volume** sliders; voices play on their own `Voice` bus, separate from sound effects.

**Speech.** Press **V**: eight slices — Greetings, Confidence, Taunts, Fear / Pain, Lore, *your people*, *your calling*, Here & Now — each opening up to five lines (67 lines in all). The line appears in a speech bubble over the head and is voiced as *babble*: your voice set's syllables, one per two letters, rising on a question, lifted on an exclamation, falling and slowing on a trailing “…”. Hollin talk slowest, Cindrel fastest; the Hushed speak in whisper bubbles. Every 3–8 minutes, when nothing is fighting you, your character says something on their own — about the boss ahead, their wounds, the water, the kill they just made, the cave or the sky — or something only their people or calling would say.

Lore lines: “The Wells were never holes.” · “Nine cities.” · “Two hundred years.” · “What did they find?” · “The Silence wasn't silence.”

# Part V — The creation screen's feel

The first thing the player sees, titled *Who climbs out of the dark?* It should feel like meeting a stranger you will spend forty hours with, not filling in a form.

- **Sound.** A low bed under the screen: a distant hum that swells and fades, water dripping somewhere in a cave, now and then a slow breath (`assets/audio/ambient/creation_dark.ogg`, a 24 s seamless loop). Clicking a people plays a sample of their voice.
- **Alive, not posed.** The preview idles with the people's own rhythm: Hollin barely breathe, Vessari hold perfectly still, Murrow sway, Cindrel shift their weight, the Hushed drift and react a beat late.
- **Opening a book.** Each race card is a portrait; choosing one shows the people's name, tagline, lore and trait cards with their texts (green ＋, red −) and stat chips.
- **Randomize surprises.** Usually a harmonious scheme; now and then a wild one (contrast stays legible).
- **The true-size inset** in the corner shows the character at its real in-game size, on the ground.

# Part VI — Decisions the implementation made

- **Height is a runtime band** (§2.2 "height variants are generated"): the thigh–shin band (rows 49–63 of a lower frame) is stretched by the same integer row formula in charsmith (`band_rows`) and the rig (`band_source_row`); delta = race average − 67 + {short −4, average 0, tall +3}, clamped at 71 px (Vessari tall = 71, not 72). No extra files.
- **Race posture is a runtime layer** of at most 1 px on the anchors (lean, head bob, arm swing, idle speed, reaction delay, Hushed drift), so all races of one fit still share anchors ±1 px (§6.2).
- **Small-image counts as built:** hair is 14 drawn styles + bald, each front piece in 3 sway states (rest / trail / swing) plus back pieces — 69 images where §7.4 estimated 63; neckwear is 24 (no gender split: it sits on the neck anchor of every fit).
- **Ids are strings everywhere** (save, options, palettes, lines, voice sets); unknown ids fall back to the race default with a warning (§4.2).
- **Stats are recomputed every physics tick** by `PlayerStatsRuntime` from scratch (§5.2) and pushed to mining (speed, reach), the light hook and task 11A's combat / health when they exist (duck-typed: no hard dependency). `PlayerStats.sources` lists only the stats a source touches.
- **The light hook** is the optional 2-line `world_renderer.gd` edit (§1.4); without it the light traits fall back as the doc says.
- **The Well** doesn't exist yet: the spawn point stands in for "the nearest Well" (Human sigil, Hum-Stone).
- **Movement fixes found by the 200-gap fuzz** (15c): the horizontal sweep tests every body row from feet to head (it only tested the feet before, which let a crawling body slide into a ceiling); while falling, the vertical axis resolves first (a falling body no longer treats the floor as a wall); `inside_solid` allows the resolver's 1 px side grace; standing up needs the floor and an exact headroom fit.
- **Dodge** (§7.3): 96 px in 0.32 s, i-frames 0.26 s, cooldown 0.8 s from the start, crawl-height hitbox, momentum reset at the end, not while crawling or airborne; Ctrl or double-tap (0.25 s).
- **Armor pack v2** (only when tasks 36–40 are in the project): task 37's placeholder rig is retired; armor is drawn by the character rig through palette slots 22–29 in the class's style (warrior plate, mage robe, ranger leather, summoner wraps) with ramps from each piece's icon colours; the set ability moves from F (already `interact`) to **G**.
- **Voices and the creation ambience are synthesised placeholders** (`voicesmith.py`), like Route C art: real recordings drop in under the same file names.
- **Task 14's `speech_bubble.gd`** is used for the player's lines when it exists and has `say(text, seconds)`; otherwise the pack's own bubble (screen-space, UITheme font, three styles: normal, shout, whisper).

# Part VII — Art routes in this pack

- **Route C ships** (task 15b): `charsmith.py build` draws a placeholder for every id — 831 files, about 7.6 MB. `docs/character_creation/route_c_turnarounds.png` shows the 12 default looks.
- **Route B is the final art** (`cline_tasks/art_tools/route_b/`): `vortex_render.py` renders rigged Blender bodies and garments into the same index-map strips (same resolve, outline and anchors as Route C); `ROUTE_B.md` lists the scene conventions; `--selftest` renders a test mannequin.
- **Turnarounds first:** the 12 prompts are in `cline_tasks/art_tools/turnaround_prompts.md`.
- **Voices:** `voicesmith.py` synthesises the 156 placeholder sounds + 96 speech syllables + the creation ambience; `voice_prompts.md` has the prompt for every final recording (same file names).

