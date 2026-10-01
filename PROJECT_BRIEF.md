# Vortex — Project Brief

Version: 2.1 (2D Side-View, Hybrid Art Edition)
Last updated: [today's date]

Companion documents (must read together):
- `VISION.md` — art direction, block manifest, audio, priorities. THE authority on visuals.
- `.clinerules` — technical rules, test workflow, response protocol.

If this file and VISION.md disagree on a visual detail, VISION.md wins.

---

## 0. YOUR MISSION

You are building **Vortex** — a 2D side-scrolling survival-crafting game in **Godot 4.7.2** (GDScript only, no C#). This is a solo project. Every task must be surgical, testable, and reversible.

Read this entire document, then `VISION.md`, then `.clinerules`, before writing any code.

This is a **rewrite**. The previous isometric project is frozen elsewhere. Do NOT read or import from it. The current project IS the game.

---

## 1. THE GAME

**Vortex** is a 2D side-scrolling survival game where you dig deeper into a world that never ends. Under a night sky, you build, fight, and descend — one tile at a time — through biomes that grow stranger the further down you go.

**One-line pitch:** *Dig deep. Build shelter. Survive the descent.*

**Comparable to:** Terraria, Starbound, Core Keeper — with Ghibli painterly backgrounds and Project Zomboid's moody atmosphere.

**Genre:** 2D side-scrolling survival-crafting-sandbox with RPG progression
**View:** Side-scroller. Camera follows player left-right. World extends vertically.
**Session:** 30–60 minutes per sitting.
**Length target:** 100+ hours to 100% (per VISION.md section 6.1).

---

## 2. VISUAL STYLE — HYBRID PIXEL + PAINTERLY

The single most important visual rule: **foreground is pixel art, background is painterly.**

### Foreground (tiles, player, enemies, items, props)

- **16×16 pixel tiles** — flat squares, not diamonds, not hexagons.
- Laid out on a grid. Horizontal neighbors touch. Vertical neighbors touch.
- One texture per tile type. No top/side split. No side walls.
- **Crisp pixel art.** Nearest-neighbor filter always. Visible pixel grid.
- 1px dark indigo (`#1a1a2e`) outline on sprite silhouettes only — NOT between two adjacent same-type tiles.
- Edge lines between different tile types (grass→dirt) use a soft dark transition, not a hard outline.
- Limited palette per tile: 4–6 hues max, no gradients.

### Player

- **32×48 pixels** (2 tiles wide × 3 tiles tall). Hero-scale.
- Side-view character, faces left or right. One sprite + horizontal flip.
- Animations per class: idle (2), walk (6), attack (4), hurt (1), die (6).
- Reuse the character design from `assets/reference/`.

### Background (sky, distant scenery, parallax)

- **Painterly watercolor/Ghibli style**, high resolution.
- Loaded as full images per biome.
- 3 parallax layers per biome (sky / distant / mid).
- Color-shift shader drives time-of-day tinting.
- Underground backgrounds: dark gradient + low-opacity illustrated silhouettes.

### Biomes and ambient depth

- **Verdant Hills** — warm, sunlit, green.
- **Topsoil Caves** — dirt brown, hanging roots.
- **Stonebeds** — cool grey, dim.
- **Crystal Caverns** — cyan/magenta bioluminescence.
- **Fungal Deeps** — dim purple with orange spores.
- **Ash Halls** — red-orange, lava-lit.
- **The Mouth** — near-black with violet accents.

Color temperature tells you where you are.

### Reference games

Terraria, Starbound, Core Keeper, Noita, Eastward, Hyper Light Drifter.

### Do NOT do

- No isometric diamonds, hexagons, or 3D meshes.
- No top/side splits on tiles.
- No chunky 8-bit pixel art.
- No flat single-color tiles with no texture.
- No painterly foreground tiles (tiles stay pixel art).
- No pixel-art backgrounds (backgrounds stay painterly).
- No default Godot materials, no photorealistic textures.

Full block manifest: `VISION.md` section 2.
Full background spec: `VISION.md` section 3.

---

## 3. TECHNICAL CONSTRAINTS

- **Engine:** Godot 4.7.2 (Forward+ renderer)
- **Language:** GDScript ONLY
- **Target platforms:** Linux (primary), Windows, Steam Deck
- **Performance target:** 60 FPS on NVIDIA MX330, < 1.5 GB RAM peak
- **Save format:** JSON metadata + binary tile deltas
- **Project location:** `~/Projects/vortex/`

### GDScript 4.7 strictness rules (CRITICAL)

1. Every `var x := value` needs a resolvable type. Dictionary lookups return Variant → use explicit `: type` annotations.
2. `abs()` returns Variant → use `absf()` for floats, `absi()` for ints.
3. `const X := Vector2(...).normalized()` fails → pre-compute as a literal.
4. Single-line `if x: statement` fails → expand to indented block.
5. Empty `.tscn` files crash the project — never `touch` a scene file.
6. Never use `class_name` that collides with a Godot native class.
7. **TABS for indentation, NOT spaces.**
8. Type everything: `var x: float = 0.0`.
9. **Keep existing class names** — `TileGenerator`, `WorldRenderer`, `Player`, `TreeLayer`, `HoverOverlay`, `DroppedItem`, `TreasureChest`, `PlayerSprite`, `PlayerAnimation`. Do NOT rename to `*2D`.

### File structure
vortex/
├── project.godot
├── icon.svg
├── .clinerules
├── PROJECT_BRIEF.md (this file)
├── VISION.md (art direction authority)
├── scenes/
│ ├── main.tscn
│ └── ui/
├── scripts/
│ ├── core/ — constants, types, RNG, save, game_session, input_bindings, renown
│ ├── world/ — WorldData, ChunkManager, WorldRenderer, TileGenerator,
│ │ TreeLayer, HoverOverlay, SkyLayer, Lighting
│ ├── entities/ — Player, PlayerSprite, PlayerAnimation, enemies, NPCs,
│ │ DroppedItem, TreasureChest, Torch
│ ├── items/ — item registry, item defs
│ ├── crafting/ — recipes, stations
│ ├── combat/ — damage, projectiles, status effects
│ ├── fx/ — particles, screen shake, damage numbers
│ └── ui/ — menus, HUD, inventory, crafting
├── assets/
│ ├── tiles/custom/ — 16×16 PNG tiles, loaded when USE_IMAGE_TILES = true
│ ├── sprites/ — characters, enemies, pets, mounts, props
│ ├── fonts/
│ ├── audio/
│ └── reference/ — Nano Banana art bible (not loaded by game)
│ ├── tiles/files/ — raw AI tile outputs
│ ├── backgrounds/ — painterly biome backgrounds
│ ├── bosses/
│ └── enemies/
├── data/ — JSON content (items, recipes, enemies, bosses, pets, mounts)
└── saves/ — runtime saves (gitignored)

text

---

## 4. WORLD ARCHITECTURE

### Vertical structure — 1024 tiles tall

Surface at Z ≈ 890–940. Bedrock at Z 0. Surface varies by ±50 tiles. **Higher Z = closer to sky. Lower Z = deeper underground.**

| Depth (below surface) | Layer Name | Biome | Notable |
|---|---|---|---|
| Surface +0 to +50 above | **Verdant Hills** | Grass, trees, wildlife, safe at day |
| 0 to −10 | **Topsoil** | Dirt, first caves, easy ores |
| −10 to −60 | **Stonebeds** | Stone, copper, iron, boss 1 chamber |
| −60 to −200 | **Crystal Caverns** | Crystals, gold, luminous fungi, boss 2 |
| −200 to −500 | **Fungal Deeps** | Massive mushrooms, poison, boss 3 |
| −500 to −900 | **Ash Halls** | Lava, obsidian, endgame ores, boss 4 |
| −900 to −1024 | **The Mouth** | Final chamber, story climax, boss 5 |

### Horizontal — infinite

The world is a **pure function** of (x, y, z) and a seed. Same seed → same world. Player edits stored in a sparse `edits: Dictionary` keyed `Vector3i(x, y, z)`.

`WorldData.get_tile(x, y, z)` works for ANY integer (x, y). The **2D view reads the `y = 0` slice.** X = horizontal, Z = vertical, Y locked to 0. This keeps the world function unchanged.

### Chunks

- **CHUNK_X = 64**, **CHUNK_Y = 64** (in tiles)
- Load radius: 3 horizontally, 2 vertically
- Each chunk stores all Z layers for its X-range

### Camera

- Side-scroller orthographic camera
- Follows player horizontally with smoothing
- Follows player vertically when underground (Z < 880)
- Above ground: fixed Y height near the surface, scrolls horizontally only
- Zoom range 0.7 to 2.5, default 1.3. No rotation.

### Current implementation state

**Working (verify before assuming):**
- WorldData procedural infinite world with edits overlay
- ChunkManager loading/unloading chunks around player
- WorldRenderer drawing flat 16×16 tiles in a side-scroller view, batched into BLOCK×BLOCK meshes
- TileGenerator loading PNG tiles from `assets/tiles/vortex/` (121 blocks × 3 variants, all 29 tile types on PNG art) with procedural fallback
- Player horizontal movement **both directions** (ZQSD or arrow keys)
- Jump, gravity, tile collision
- Dig & place with Z tracking; placing uses the selected hotbar item, needs reach, can't float or go inside the player
- Choppable trees — hold left-click on a tree to get wood
- Tool tiers — pickaxe tier gates which ore you can mine; higher tiers mine faster
- Seed typed in the world-create menu is used by world generation
- Performance: ~6.9 ms average frame while walking (was 48.6 ms)
- Caves, ores, biomes, depth gradient, flat ore veins
- Sky layer (sun, clouds, gradient)
- Depth cull (surface disappears at depth ≥ 6)
- Inventory, hotbar, crafting, menus, item tooltips, held item
- Item + block art from the catalogs in `data/`

**Not yet built:** enemies, combat, bosses, health/damage/death, pets, mounts, day/night tinting, lighting system, torches, NPCs, save/load, audio, weather, building blocks (task 04), character skills.

---

## 5. LORE — THE WORLD OF VAEL

### The World Before

Long ago, the world above was called **Vael** — a green continent ruled by nine city-states, each built around a **Well**. The Wells were not water. They were holes in the world that went down, past stone, past fire, past everything. Each city sent expeditions down. None returned.

### The Silence

Two hundred years ago, the Wells **sealed themselves**. Overnight. The expeditions stopped. The cities emptied. Something happened that nobody wrote down, because nobody who knew it survived.

### The Present

You wake up on the surface of Vael with no memory. The sky is dark. The wells are open again — but they hum now. A low, endless resonance that the surface people call **the Vortex**. It pulls at the deep. It pulls at you.

You have nothing. You have a hand. And you have the overwhelming feeling that **something is calling you down**.

### The Truth

Every layer of the world is a **memory** — a fossilized moment from before the Wells sealed. The ores are compressed grief. The crystals are frozen voices. The deeper you dig, the closer you get to the moment of the Silence itself.

### The Two Endings

1. **Seal** — Rebuild the Wells' seals using materials from every layer. Safe, quiet, forgetful.
2. **Descend** — Reach the bottom, meet what's there, choose to stay. The world changes. You change.

### Story beats

- **Depth 0–60:** Carved stones with a language you can almost read.
- **Depth 60–200:** The Chronicler NPC translates. First lore dump. Nine cities named.
- **Depth 200–500:** Journals from past expeditions. They describe going deeper and never returning.
- **Depth 500–900:** Journals become desperate. Something is down there.
- **Depth 900–1024:** The Mouth. No enemies. Atmosphere and the final choice.

---

## 6. BIOMES — 7 TOTAL

Each biome defines tileset, ambient lighting, enemy pool, ambient sound, background layers, and hazards.

1. **Verdant Hills** (surface) — grass, trees, safe
2. **Topsoil Caves** — dirt, first ores, easy enemies
3. **Stonebeds** — stone, iron, rock golems
4. **Crystal Caverns** — cyan/magenta, luminous, crystal spiders
5. **Fungal Deeps** — purple/sick green, spores, poison
6. **Ash Halls** — red/orange/black, lava, fire elementals
7. **The Mouth** — pure black/violet, no enemies, final choice

Each biome's background is a 3-layer parallax set (see VISION.md section 3). Underground biomes get illustrated silhouettes layered on a depth gradient.

---

## 7. PLAYER SYSTEMS

### Classes (4)

**Warrior** — melee, rage. Sword + shield. +50% melee, +25% max HP.
**Mage** — ranged magic, mana. Staff. +75% spell, +50% max mana.
**Ranger** — bows & thrown, focus. Bow. +50% ranged, +30% movespeed.
**Summoner** — minions, soul slots. Wand. +1 minion slot, minions scale with level.

### Survival Meters

Health (100 base), Hunger (8 min), Thirst (5 min), Fatigue (12 hrs), Temperature (biome-dependent), Stress (increases underground, reduces near light/shelter).

### Skills (level 1–10)

Mining, Combat, Crafting, Survival, Exploration. Level by doing. No skill points.

### Movement

- Walk left/right (Q / D on AZERTY, or the arrow keys, rebindable)
- Jump (Space, rebindable)
- Drop the selected item (A, rebindable)
- Fall with gravity
- All keys are rebindable in the in-game keybind menu (Esc → Settings → Controls)
- Dodge roll (later phase)

---

## 8. COMBAT

- **Melee** — left-click swing in facing direction. Hitbox arc 90°. Damage: blunt, slash, pierce.
- **Ranged** — bows, thrown, magic projectiles. Aim with cursor.
- **Abilities** — class-specific actives on cooldown.
- **Status effects** — burn, poison, bleed, slow, stun, freeze, shock.
- **Enemy AI** — state machine: idle → spot → chase → attack → flee-low-hp → call-for-help.

See `ENEMY_DESIGN.md` for enemy classes and biome rosters.

---

## 9. ENEMIES — ~85 REGULAR + ~30 ELITES

Full design in `ENEMY_DESIGN.md`. Summary:

- Every enemy has a class: Brute, Caster, Archer, Summoner, Rogue, Beast.
- Each biome has ~12 regular + 4–5 elites.
- Cross-class hybrids for mid-to-late game.

---

## 10. BOSSES — 10 MAIN + 6 OPTIONAL = 16 TOTAL

### Main bosses

1. **The Buried King** (Stonebeds, ~50) — Brute. Throne room.
2. **The Choir** (Crystal Caverns, ~150) — Summoner. Kill together or revive.
3. **The Rotmother** (Fungal Deeps, ~350) — Summoner/Caster. Burn spores.
4. **The Mouth's Keeper** (Ash Halls, ~700) — Brute. Breaking bridge.
5. **The Mouth** (depth 1024) — Beyond classes. Two endings.

### Optional bosses (unique loot)

6. Warden of the Deep Verdant — surface altar
7. The Iron Congregation — Stonebeds forge
8. The Frozen Vigil — tundra
9. The Drowned Choir-Below — deep water
10. The First Visitor — deepest optional, rotates classes
11. The Grinning Trader — disguised NPC
12. Hive Mother — Fungal side area
13. The Singed One — Ash magma chamber
14. The Silence — doesn't attack
15. The Tides of Vael — world-edge ocean
16. The Forgotten King of Crystal — Crystal secret chamber

Full art in `assets/reference/bosses/`.

---

## 11. PETS — 16 TYPES

Follow you, grant passive bonuses, do NOT fight. One active at a time. Stored in a Pet Sanctuary block.

---

## 12. MOUNTS — 8 TYPES

Speed + special traversal. One active at a time. Stored in a Stable block. M to mount/dismount.

---

## 13. ITEMS

| Category | Count |
|---|---|
| Blocks (placeable tiles) | **80+** (see VISION.md section 2) |
| Ores | 8 |
| Tools | 16 |
| Weapons | 24 |
| Armor sets | 8 |
| Consumables | 25 |
| Quest items | 15 |
| Pets (items) | 16 |
| Mounts (items) | 8 |
| **Total** | **~200 items** |

All defined in `data/items.json` — never hardcoded.

---

## 14. CRAFTING

Recipes in `data/recipes.json`. Stations: workbench, furnace, anvil, alchemy table, altar, pet sanctuary, stable. ~220 recipes. UI: grid, filter by "can craft", search.

---

## 15. BASE BUILDING

Place blocks anywhere. Functional blocks: door, bed, chest, furnace, workbench, anvil, torch, campfire, portal, pet sanctuary, stable. Room detection: enclosed rooms give bonuses.

---

## 16. NPCs — 5 RECRUITABLE

- **The Guide** — tips, never fights
- **The Merchant** — buys/sells
- **The Blacksmith** — upgrades gear
- **The Alchemist** — crafting and potions
- **The Chronicler** — lore, hints at endings

---

## 17. DAY / NIGHT + WEATHER

20 minutes real-time per day.

- **Day** (0:00–8:00): safe on surface
- **Dusk** (8:00–10:00): enemies begin spawning
- **Night** (10:00–18:00): dangerous above, safer below
- **Dawn** (18:00–20:00): enemies retreat

Sky changes tint (not separate images — a color-shift shader on the biome background): dawn orange → day blue → dusk pink → night black. Stars appear at night.

**Weather** (per VISION.md section 3.4):
- Rain (surface, day 10–14)
- Snow (Tundra)
- Fog (depth 60+)
- Lightning (during rain)
- Ash fall (Ash Halls)
- Spores (Fungal Deeps)

All weather is particle-based, drawn in a foreground CanvasLayer.

---

## 18. LIGHTING

- Surface: sunlit, gradient sky, shadow direction
- Torches emit light (8-tile radius), propagate around corners
- Light level affects enemy spawns, damage, visibility
- Bioluminescence in deeper biomes
- Depth darkening: multiply brightness by `depth_darken(z)`
- Player emits a small ambient light (radius 4)

---

## 19. AUDIO

Per VISION.md section 5. Summary:

- **Music:** 1 adaptive track per biome + 10 boss themes + stingers. Music intensity scales with danger; drums fade in on combat.
- **SFX: 60+ sounds** across categories — mining, building, movement, combat, UI, ambient.
- **Ambient:** wind, birds, drips, lava bubbling, crystal resonance, distant thunder.

---

## 20. UI SCREENS

Main Menu, World Creation, Character Select, Loading, HUD, Inventory, Crafting, Character, Pet Sanctuary UI, Stable UI, Map, Pause Menu, Dialogue, Boss Intro.

Ported from the previous project. See `scripts/ui/` and `scenes/ui/`.

---

## 21. DESIGN PILLARS

1. **The descent is the game.** Everything pushes you down. Going down makes the world angrier.
2. **Every action leaves a mark.** Dig a hole — it stays.
3. **The player is always vulnerable, never helpless.**
4. **Collection is a reward.** Pets, mounts, items — hunting them is half the fun.

---

## 22. PERFORMANCE TARGETS

- 60 FPS on NVIDIA MX330
- < 1.5 GB RAM peak
- < 100 MB install
- < 5 sec world load
- Instant main menu

---

## 23. WORKFLOW RULES FOR YOU (CLINE)

1. **Read `VISION.md` and `.clinerules` before starting any visual/audio/content task.**
2. **Plan mode first** for any task touching 2+ files.
3. **One feature per task.** Don't bundle.
4. **Test after every change.** `cave_probe.gd` must stay 161/161.
5. **Surgical edits.** Don't rewrite files that work.
6. **Commit after every working task.**
7. **Ask before assuming.**
8. **Type everything. TABS only.**
9. **No comments unless "why" is non-obvious.**
10. **No features not asked for.**
11. **No refactoring "while you're at it".**
12. **No isometric math. No 3D. No top/side tile splits.**
13. **Keep existing class names.** No `*2D` renames.
14. **NEVER edit files outside the allowed list** for the current task.
15. **Report numbers, not adjectives.** "Player moved +180px over 60 frames" beats "movement works."

---

## 24. PRIORITIES (from VISION.md section 7)

When deciding what to work on:

1. **A — Stability.** Fix bugs first. Walking, mining, jumping, physics must be solid. Nothing else matters if the game doesn't play.
2. **B — Visual upgrade.** Hybrid art (pixel tiles + painterly backgrounds), biome layers, weather.
3. **D — Systems.** Inventory, crafting, hotbar, save/load, HUD.
4. **C — Content.** More blocks, biomes, enemies, bosses.

**Polish order** (what the player sees first):
1. Surface biomes (grass, trees, sky)
2. Player sprite + movement feel
3. HUD + inventory
4. Underground biomes (caves, ores)
5. Bosses + cinematic moments
6. Endgame (The Mouth, NG+)

Anything not in that list yet → don't polish. Ship functional.

---

## 25. ART PIPELINE

The pipeline for generating and integrating visual assets:

### Step 1 — Generate reference

Nano Banana generates raw art into `assets/reference/`:
- Tiles → `assets/reference/tiles/files/`
- Backgrounds → `assets/reference/backgrounds/`
- Bosses → `assets/reference/bosses/`
- Enemies → `assets/reference/enemies/`

Prompts for tiles must specify: **16×16 pixel art, flat square, transparent background, 1px #1a1a2e outline, 4–6 hues max, no anti-aliasing, no text labels.**

Prompts for backgrounds must specify: **painterly watercolor, Ghibli-inspired, 1920×1080, horizontal composition, bottom 15% fades to darkness.**

### Step 2 — Approve

User reviews. If style is off, iterate in Nano Banana with specific corrections.

### Step 3 — Integrate tiles

Copy approved tiles to `assets/tiles/custom/<name>_16x16.png`. Cline's `TileGenerator` loads them automatically when `USE_IMAGE_TILES = true`. Missing tiles fall back to procedural.

### Step 4 — Integrate backgrounds

Backgrounds stay in `assets/reference/backgrounds/`. A future biome-background feature reads them directly from that folder (no need to copy).

### Filename conventions

- Tiles: `snake_case_16x16.png` (e.g. `copper_16x16.png`)
- Exposed ores: `snake_case_exposed_16x16.png`
- Backgrounds: `biome_NN_name.png` (e.g. `biome_01_verdant_hills.png`)
- Bosses: `boss_NN_optional_NN_name.jpeg`

---

## 26. CURRENT BLOCKERS

As of this version:

1. **Tiles were rendering smaller than their cells** — claimed fixed, verify.
2. **Tiles were only visible when jumping** — claimed fixed (missing `queue_redraw()`), verify.
3. **No biome backgrounds yet** — spec is ready in VISION.md section 3, implementation pending.

Walking left is fixed (`input_bindings.gd`), so it is no longer a blocker.

Fix blockers in order before starting anything new.

### Known issues

1. **Hitbox (26 px tall) is much shorter than the sprite (44 px)**, so the player fits 2-tile tunnels and the head draws inside the ceiling. Decide: 3-tile-tall hitbox, or smaller sprite.
2. The player proportions above (32×48) don't match the code: the sprite is 28×44 (`player_sprite.gd` `W`/`H`) and the hitbox is 14×26 (`player.gd` `HALF_W`/`BODY_H`).

---

End of project brief. If any code contradicts VISION.md, fix the code. If any code needs something not covered in VISION.md or here, ASK.