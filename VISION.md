# Vortex — Vision Bible

The complete design contract for art, audio, environment, and content.
`PROJECT_BRIEF.md` defines gameplay. This defines what the game LOOKS and FEELS like.

Version 1.0 — locked [today's date]

---

## 0. THE VIBE

Vortex is a **hybrid pixel + painterly** 2D side-scroller. Think Terraria's blocks and physics, but with the atmospheric backgrounds of a Ghibli film. It is:
- Lonely
- Deep (literally and emotionally)
- Beautiful even when dangerous
- Quiet, then overwhelming
- Alive at every depth

Every decision below serves that vibe.

---

## 1. ART DIRECTION

### Hybrid rendering
- **Foreground (tiles, player, enemies, items):** pixel art, 16×16 base unit
- **Backgrounds (sky, distant scenery, parallax):** painterly, high-resolution watercolor/Ghibli
- **The seam between them is deliberate.** The pixel foreground is the "playable world." The painterly background is the "world beyond."

### Tile size
- **16×16 pixels** for every tile
- Chunky, crisp, no anti-aliasing
- Nearest-neighbor filter at all times
- Zero transparency *between* tiles — they tile seamlessly

### Player proportions
- **32×48 pixels** (2 tiles wide × 3 tiles tall)
- Hero-scale. Readable. You feel like a person, not a dot.
- Only 1 directional sprite + horizontal flip (side view)

### Palette
- Surface biomes: rich saturated
- Underground: cooler, dimmer, hue-shifts with depth
- Crystal Caverns: cyan + magenta + white glowing
- Fungal Deeps: purple + sickly green + orange bioluminescent
- Ash Halls: red + orange + black + white-hot
- The Mouth: near-black + violet accents

### Outlines
- 1px dark indigo (`#1a1a2e`) around sprites
- NOT between adjacent same-type tiles
- Deliberate transition lines between different tile types

---

## 2. BLOCK MANIFEST — 80+ blocks

Categories and priority. Filenames follow `snake_case_16x16.png`.

### 2.1 Surface blocks (universal + biome)
| Filename | Biome | Description | Priority |
|---|---|---|---|
| `grass_16x16.png` | Verdant Hills | Green, grass blades above top edge, small flowers | v1 ✓ |
| `dirt_16x16.png` | Universal | Brown, pebbles, root strands | v1 ✓ |
| `stone_16x16.png` | Universal | Cool grey, cracks, mineral flecks | v1 ✓ |
| `sand_16x16.png` | Desert | Pale gold, ripples, speckles | v1 ✓ |
| `snow_16x16.png` | Tundra | Near-white, blue shadows at bottom | v1 ✓ |
| `ice_16x16.png` | Tundra | Translucent cyan-blue | v1 |
| `ice_stone_16x16.png` | Tundra | Grey stone with ice crystals on top | v1 |
| `wood_16x16.png` | Trees | Vertical wood grain, one knot | v1 ✓ |
| `leaf_16x16.png` | Trees | Dense leaves, bushy | v1 ✓ |
| `dead_leaves_16x16.png` | Autumn variant | Brown-red falling leaves block | nice-to-have |
| `cactus_16x16.png` | Desert | Green cactus column | nice-to-have |
| `mud_16x16.png` | Swamp | Dark wet brown, glistening | nice-to-have |

### 2.2 Cave + structural blocks
| Filename | Depth | Description | Priority |
|---|---|---|---|
| `moss_stone_16x16.png` | Cave ceilings | Stone with green moss creeping | v1 ✓ |
| `dark_stone_16x16.png` | Depth 60-200 | Mid-dark grey, subtle cracks | v1 ✓ |
| `deep_stone_16x16.png` | Depth 200-500 | Blue-black with cyan flecks | v1 ✓ |
| `cave_gravel_16x16.png` | Cave floors | Loose pebbles | v1 ✓ |
| `cracked_stone_16x16.png` | Any depth | Stone with visible fracture lines | v1 |
| `cobble_16x16.png` | Any depth | Rounded stone bricks | v1 |
| `clay_16x16.png` | Depth 10-60 | Pale grey-brown | nice-to-have |
| `sandstone_16x16.png` | Desert + cave | Compressed sand, layers | v1 |
| `obsidian_16x16.png` | Depth 500+ | Black volcanic glass, purple sheen | v1 ✓ |
| `bedrock_16x16.png` | Z=0-3 | Unbreakable, near-black, deep texture | v1 |

### 2.3 Biomes — unique blocks (7 sets)

**Crystal Caverns (depth 200-500):**
- `crystal_formation_16x16.png` — cyan shards, glow (v1 ✓)
- `crystal_wall_16x16.png` — wall made of interlocked crystals
- `crystal_brick_16x16.png` — building block (crafted)
- `geode_16x16.png` — decorative, opens for gems

**Fungal Deeps (depth 500-700):**
- `fungal_cap_16x16.png` — dark purple cap with orange spots
- `fungal_stem_16x16.png` — pale cream stem
- `glow_mushroom_16x16.png` — orange, glowing (v1 ✓)
- `spore_block_16x16.png` — releases spores when broken
- `fungal_brick_16x16.png` — building block

**Ash Halls (depth 700-900):**
- `ash_stone_16x16.png` — dark grey, red cracks
- `emberstone_ore_16x16.png` — glowing orange ore (late-game)
- `lava_16x16.png` — bright orange molten (v1 ✓)
- `obsidian_brick_16x16.png` — building block
- `charred_wood_16x16.png` — burnt tree remnant

**The Mouth (depth 900+):**
- `voidstone_16x16.png` — near-black with purple void veins
- `voidstone_ore_16x16.png` — final-tier ore (glowing purple)
- `impossible_geometry_16x16.png` — decorative, doesn't quite make sense to look at
- `well_stone_16x16.png` — the ancient seals, story-only, unbreakable

### 2.4 Ore blocks (universal look, depth-banded)
| Filename | Depth band | Description | Priority |
|---|---|---|---|
| `coal_16x16.png` | 5-100 | Dark stone with black chunks | v1 |
| `copper_16x16.png` | 5-50 | Stone with orange-brown blobs | v1 ✓ |
| `iron_16x16.png` | 30-120 | Stone with silver-grey blobs (uses `silver_16x16.png`) | v1 ✓ |
| `silver_16x16.png` | 80-200 | Stone with pale silver blobs | v1 ✓ |
| `gold_16x16.png` | 100-280 | Stone with bright gold, veins | v1 ✓ |
| `diamond_16x16.png` | 200-500 | Stone with cyan crystal inclusions | v1 ✓ |
| `emberstone_16x16.png` | 700-950 | Stone with glowing orange | late-game |
| `voidstone_16x16.png` | 950+ | Stone with purple void | late-game |

### 2.5 Exposed ore variants (touching cave air)
Auto-render these when an ore vein borders air:
- `copper_exposed_16x16.png`
- `iron_exposed_16x16.png`
- `gold_exposed_16x16.png`
- `crystal_exposed_16x16.png`
- `obsidian_exposed_16x16.png`
- `emberstone_exposed_16x16.png`
- `voidstone_exposed_16x16.png`

Priority: v1. Reuse base ore art with a lighter outline on the air-facing side.

### 2.6 Building blocks (crafted, player-placed)
**Universal (used everywhere):**
- `plank_16x16.png` — crafted from wood
- `stone_brick_16x16.png` — crafted from stone
- `glass_16x16.png` — transparent, crafted from sand + furnace
- `wood_door_16x16.png` — opens/closes
- `stone_door_16x16.png`
- `wood_platform_16x16.png` — one-way collision
- `ladder_16x16.png`
- `rope_16x16.png`
- `sign_16x16.png`
- `torch_16x16.png` — light source
- `lantern_16x16.png` — bigger light source

**Biome-specific sets (7 total):**
1. **Verdant:** oak_plank, oak_door, mossy_brick
2. **Desert:** sandstone_brick, sandstone_door, sandstone_wall
3. **Tundra:** ice_brick, snow_brick, frozen_door
4. **Crystal:** crystal_brick, crystal_door, crystal_glass
5. **Fungal:** fungal_brick, fungal_door, living_wall
6. **Ash:** obsidian_brick, charred_plank, ember_torch
7. **Void:** voidstone_brick, void_door, void_lantern

### 2.7 Functional blocks
Each has an idle state and an active state (2 frames minimum):
| Filename | Function | Priority |
|---|---|---|
| `workbench_16x16.png` | Opens crafting UI | v1 |
| `furnace_off_16x16.png` / `furnace_on_16x16.png` | Smelts ore | v1 |
| `chest_closed_16x16.png` / `chest_open_16x16.png` | Item storage | v1 |
| `anvil_16x16.png` | Advanced crafting | v1 |
| `alchemy_table_16x16.png` | Potions | v1 |
| `altar_16x16.png` | Boss summon | v1 |
| `bed_16x16.png` | Skip night | v1 |
| `sign_post_16x16.png` | Readable text | v1 |
| `campfire_16x16.png` | Cook + light | v1 |
| `beacon_16x16.png` | Waypoint | nice-to-have |
| `portal_frame_16x16.png` | Fast travel | late-game |
| `pet_sanctuary_16x16.png` | Pet storage | late-game |
| `stable_16x16.png` | Mount storage | late-game |

### 2.8 Decorative blocks
- Vines (hanging from ceilings)
- Roots (underground)
- Bones (cave decor)
- Webs (spider caves)
- Flowers (surface, 3 colors)
- Grass tufts (surface, cosmetic overlay)
- Crystal shards (small, glowing)
- Mushroom clusters (small, on cave floors)
- Stalactites (hanging)
- Stalagmites (floor)
- Broken lanterns (abandoned mines)
- Minecart (props)
- Ruins (broken walls, pillars)

Priority: nice-to-have for v1, fully expanded for v2.

### 2.9 Water + lava (flowing)
- `water_source_16x16.png` — infinite water source
- `water_flow_16x16.png` — flowing water (used dynamically)
- `lava_source_16x16.png` — infinite lava
- `lava_flow_16x16.png` — flowing lava
- Both use a simple cellular automaton: source spreads to empty adjacent tiles, non-source drains after spreading.

---

## 3. BACKGROUNDS — 3-layer parallax

### 3.1 Layers per biome
Each biome has 3 layers:
1. **Sky layer** — huge, scrolls at 0.05× camera speed
2. **Distant layer** — mountains/hills, scrolls at 0.2×
3. **Mid layer** — trees/closer scenery, scrolls at 0.5×

### 3.2 Time-of-day variants
Each biome sky layer has 4 tinted variants driven by a color-shift shader (not 4 separate images):
- **Dawn** (0-6h): warm orange, low sun
- **Day** (6-14h): bright blue, high sun
- **Dusk** (14-18h): pink/purple, low sun
- **Night** (18-24h): deep blue, stars, moon

Implementation: one image per biome layer + a per-frame color multiply + a sun/moon sprite repositioned by time.

### 3.3 Underground backgrounds
Two-part composition:
- **Base gradient** — solid color from `_surface_z` down, fading to black by depth 20
- **Illustrated silhouettes** — very low-opacity far-cave shapes (30% opacity max) drawn as a sprite layer:
  - Topsoil: hanging roots, distant dirt walls
  - Stonebeds: rocky pillars, cracks
  - Crystal Caverns: distant glowing crystal formations
  - Fungal Deeps: giant mushroom silhouettes
  - Ash Halls: distant lava flows, ash clouds
  - The Mouth: silent void with faint violet stars

### 3.4 Weather effects (all implemented)
- **Rain** — surface biomes during day 10-14 (drops + splash particles + reduced visibility)
- **Snow** — Tundra (drifting flakes, slow, particles + accumulation visual)
- **Fog** — underground depths 60+ (screen-space dark overlay with drifting noise)
- **Lightning** — during rain (white screen flash + directional light burst)
- **Ash fall** — Ash Halls (drifting gray particles)
- **Spores** — Fungal Deeps (drifting orange + purple particles)

Weather is layered on top of the world; particles are drawn in a foreground CanvasLayer.

---

## 4. ENVIRONMENT PROPS

### 4.1 Surface props
Every biome has its own prop set. Spawned by hash chance per surface column.

| Prop | Spawn chance | Description |
|---|---|---|
| Tree | 8% (already implemented) | Biome-specific tree |
| Flower | 15% | Small, 2-frame sway |
| Bush | 5% | Dense foliage, no interaction |
| Rock | 4% | Small boulder prop, no collision |
| Grass tuft | 30% | Cosmetic overlay on grass |
| Mushroom | 3% | Small, edible |
| Fallen log | 2% | 2-tile wide wood log |
| Ruined pillar | 0.5% | Ancient stone, part of lore |

### 4.2 Trees (7 biome-specific types)
| Biome | Tree type | Look |
|---|---|---|
| Verdant Hills | Oak | Round canopy, brown trunk |
| Forest | Pine | Tall, conical, dark green |
| Desert | Palm | Thin curved trunk, spiky fronds |
| Tundra | Frost pine | Dark pine with snow on branches |
| Swamp | Willow | Drooping branches, sickly green |
| Ash Halls | Charred dead | Bare, blackened, no leaves |
| The Mouth | Void tree | Crystal trunk, purple leaves, no shadow |

Trees have 2 frames (idle sway) — later animated.

### 4.3 Underground props
Placed by depth + biome:
- Glowing mushrooms (fungal biome)
- Crystal formations (crystal biome)
- Bone piles (all depths, 2%)
- Abandoned minecart (depth 100-300, 0.3%)
- Broken lanterns (depth 60-400, 1%)
- Spider webs (depth 40-500, 3%)
- Stalactites/stalagmites (all, on ceilings/floors)
- Water pools (already implemented)
- Lava pools (already implemented)
- Ore veins (already implemented, exposed variants)

---

## 5. AUDIO

### 5.1 Music (adaptive + full soundtrack)
- **Surface themes** (2): peaceful, but with subtle melancholy
- **Forest** — one theme, morning birds over melody
- **Desert** — warm drone, distant wind
- **Tundra** — cold ambient pads, wind chimes
- **Topsoil caves** — low drone, occasional drips
- **Stonebeds** — rhythmic industrial pulse, distant thunder
- **Crystal Caverns** — echoing chimes, harmonic drones
- **Fungal Deeps** — wet drips, distant chittering
- **Ash Halls** — rumbling bass, distant roar
- **The Mouth** — silence + a single sustained note
- **Boss themes** — one per main boss (10 total)
- **Victory stinger** — 5 seconds, plays on boss defeat
- **Defeat drone** — plays on player death

**Adaptive behavior:**
- Music intensity scales with danger (enemy count × proximity)
- Drums fade in when combat starts
- Exploration music plays when no enemies nearby
- Boss music overrides everything

### 5.2 Sound effects (all implemented)

**Mining + building:**
- Pickaxe hit stone (thunk)
- Pickaxe hit dirt (soft)
- Pickaxe hit wood (dry)
- Pickaxe hit ore (metallic ring)
- Block break — different per material (stone crumble, dirt puff, wood crack, ore shatter)
- Block place — different per material
- Door open/close
- Chest open/close
- Sign interact

**Movement:**
- Footstep grass
- Footstep stone
- Footstep snow (crunch)
- Footstep sand
- Footstep wood
- Jump
- Land
- Fall damage hit

**Combat:**
- Melee swing (whoosh)
- Melee hit flesh
- Melee hit armor
- Bow draw
- Arrow release
- Arrow impact
- Magic cast
- Spell impact
- Player hurt
- Enemy hurt (per enemy class — brutes growl, casters shriek, beasts snarl)
- Enemy death (per enemy type)
- Boss roar (per boss)
- Boss hurt (deep thud)

**UI:**
- Menu hover
- Menu click
- Inventory open/close
- Item pickup (chime)
- Item drop
- Crafting success
- Crafting failure
- Level up (renown shield ding)
- Achievement unlock

**Ambient:**
- Wind (surface, looped)
- Birds (day only)
- Crickets (night only)
- Cave drips (underground, random)
- Lava bubbling (Ash Halls)
- Crystal resonance (Crystal Caverns)
- Distant thunder (during rain)

**Total SFX target: 60+ sounds.**

---

## 6. SCOPE & TIMELINE

### 6.1 Game length
**Target: 100+ hours to 100%.** Because:
- The world is infinite horizontally
- 1024 tiles of depth
- 10 main + 6 optional bosses
- 4 classes, each a different playthrough
- Pets, mounts, renown levels to max
- Rare loot, rare biome variants, hidden dungeons
- Post-game (The Mouth ending reveals New Game+)

### 6.2 Multiplayer
**Design around it now, ship it later.**
- No shared RNG state that breaks determinism
- Save format versioned (future multiplayer migrations)
- Entity IDs unique per session, not global
- No hardcoded "one player" assumptions in the renderer
- Do NOT build multiplayer now — just don't build against it

### 6.3 Mod support
**Finish the game first.** Then:
- Internal data files (JSON) are already moddable
- If the game sells, add Steam Workshop API
- If not, keep JSON modding as the only option

---

## 7. PRIORITIES — current order of operations

The user has committed to doing all 4 tracks concurrently. Here is the priority order:

1. **PRIORITY A — Stability:** fix bugs. Walking, mining, jumping, physics must be solid BEFORE anything else. Nothing else matters if the game doesn't play.
2. **PRIORITY B — Visual upgrade:** implement the hybrid art direction (pixel tiles + painterly backgrounds). Regenerate tiles with the correct style. Add biome backgrounds (3-layer parallax). Add weather.
3. **PRIORITY D — Systems:** inventory, crafting, hotbar, save/load, HUD. The meat.
4. **PRIORITY C — Content:** more blocks, more biomes, more enemies, more bosses.

### 7.1 Speed vs quality rule (Hybrid)
Polish what the player sees FIRST in the following order:
1. Surface biomes (grass, trees, sky)
2. Player sprite + movement feel
3. HUD + inventory
4. Underground biomes (caves, ores)
5. Bosses + cinematic moments
6. Endgame (The Mouth, NG+)

Anything not in that list yet → don't polish. Ship functional.

---

## 8. WHAT MAKES VORTEX DIFFERENT

Not trying to beat Terraria. Trying to beat it on:
- **Depth of atmosphere** — Ghibli backgrounds, ambient soundscapes, weather
- **The descent** — every layer down feels distinct and wrong
- **Loneliness** — this is a solo expedition. The Mood is part of the game.
- **The lore payoff** — the world has a story, and the story has two endings
- **Hybrid art** — pixel foreground + painterly background is rare and striking

The game is:
- A dig game
- A survival game
- A combat game
- A story about the cost of curiosity

Every design decision above serves one of those four pillars.

---

## 9. HOW TO USE THIS DOCUMENT

When Cline works on a visual, audio, or content feature:
1. Read the relevant section of this document
2. Match the style described (pixel or painterly — the section will say)
3. Match the priority (don't polish above-priority items unless told)
4. If a spec doesn't cover what you're building, ASK the user before inventing

When Nano Banana generates assets:
1. Match the description exactly
2. Save with the filename specified in the manifest
3. Pixel tiles → `assets/tiles/custom/`
4. Painterly backgrounds → `assets/reference/backgrounds/`
5. Bosses/enemies → `assets/reference/bosses/`, `assets/reference/enemies/`

When the user is unsure what to do next:
- Read section 7 (Priorities). Pick the top item that isn't done.

---

End of vision bible. If any code contradicts this, fix the code. If any code needs something not covered here, ASK.