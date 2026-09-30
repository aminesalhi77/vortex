# Vortex — Project Brief

Version: 2.0 (2D Side-View Edition)
Last updated: [today's date]

---

## 0. YOUR MISSION

You are building **Vortex** — a 2D side-scrolling survival-crafting game in **Godot 4.7** (GDScript only, no C#). This is a solo project. Every task you do must be surgical, testable, and reversible.

**Read this entire document before writing any code.** Then read `.clinerules` in the project root. Then start on the task I give you.

**This is a rewrite.** The previous project (isometric view) is frozen at `~/Projects/vortex/`. Do NOT read or import from it beyond the files listed in the migration notes at the bottom of this document.

---

## 1. THE GAME

**Vortex** is a 2D side-scrolling survival game where you dig deeper into a world that never ends. Under a night sky, you build, fight, and descend — one tile at a time — through biomes that grow stranger the further down you go.

**One-line pitch:** *Dig deep. Build shelter. Survive the descent.*

**Comparable to:** Terraria (side-view dig/build, gravity, jumping), Starbound, Core Keeper — with Project Zomboid's moody atmosphere and a deep pet/mount system.

**Genre:** 2D side-scrolling survival-crafting-sandbox with RPG progression
**View:** Side-scroller. Camera follows player left-right. World extends vertically (sky above, caves below).
**Session:** 30–60 minutes per sitting, 40–60 hours to "beat"

---

## 2. VISUAL STYLE — SIDE-VIEW 2D

**The user has never played Terraria. Describe everything explicitly.**

### What side-view 2D means

The world is seen from the side. The player faces left or right. The ground is a floor beneath them. Sky is above. Caves extend down.

Think: Terraria, Starbound, Noita, King Arthur's Gold.

### Tiles

- **32×32 pixel flat squares** (not isometric diamonds, not hexagons)
- Laid out in a grid. Horizontal neighbors touch. Vertical neighbors touch.
- One texture per tile type. No top/side split. No side walls.

### Player sprite

- **Side-view character.** Faces left or right. Two sprites: `facing_right` and mirror it for `facing_left`.
- Roughly 20×32 pixels (smaller than the tile so they fit inside a 1-tile-wide corridor).
- Animations needed per class: idle (2 frames), walk (6 frames), attack (4 frames), hurt (1 frame), die (6 frames).
- Reuse the character design from the isometric version (`assets/reference/` still applies).

### Color palette

- **Rich, saturated, varied.** Every biome has 4–6 dominant hues plus accent colors.
- Grass is a range of greens from `#7ba85c` (sunlit) to `#3d5e2a` (shadowed).
- Stone is cool grey with warm highlights: `#8a8a92` top, `#5a5a62` shadow.
- Every tile has **visible texture** — grass blades, pebbles on dirt, cracks on stone.
- NOT flat single-color tiles. NOT chunky 8-bit.

### Shading

- **Three-tone**: top face brightest, left side mid-tone, right side darkest.
- 1px dark indigo (`#1a1a2e`) outline on sprite silhouettes only — NOT between two adjacent same-type tiles.
- Edge lines between different tile types (grass→dirt) use a soft dark transition, not a hard outline.

### Ambient depth

- **Surface**: warm, sunlit.
- **Underground**: progressively cooler and darker with depth.
- **Crystal caverns**: glow cyan/magenta.
- **Fungal deeps**: dim purple with bioluminescent orange spores.
- **Ash halls**: lit red-orange by lava.
- **Deepest**: near-black with only player light and glowing tiles.

Color temperature tells you where you are.

### Reference games

- **Terraria** — side-view, gravity, jumping, digging, biome progression
- **Starbound** — richer palette, planetary biomes
- **Core Keeper** — mining feel, glowing caves, boss designs
- **Noita** — atmospheric underground with light systems
- **Eastward** — high-detail pixel art, smooth shading

### Do NOT do

- No isometric diamonds
- No top/side splits on tiles
- No chunky 8-bit pixel art
- No flat single-color tiles
- No 3D meshes anywhere
- No photorealistic textures
- No default Godot materials

---

## 3. TECHNICAL CONSTRAINTS

- **Engine:** Godot 4.7.2 (Forward+ renderer)
- **Language:** GDScript ONLY
- **Target platforms:** Linux (primary), Windows, Steam Deck
- **Performance target:** 60 FPS on integrated GPU (NVIDIA MX330 baseline), < 1.5 GB RAM peak
- **Save format:** JSON metadata + binary tile deltas
- **Project location:** `~/Projects/vortex2d/`

### GDScript 4.7 strictness rules (CRITICAL)

1. Every `var x := value` needs a resolvable type. Dictionary lookups return Variant → use explicit `: type` annotations.
2. `abs()` returns Variant → use `absf()` for floats, `absi()` for ints.
3. `const X := Vector2(...).normalized()` fails → pre-compute as a literal.
4. Single-line `if x: statement` fails → expand to a proper indented block.
5. Empty `.tscn` files crash the project — never `touch` a scene file.
6. Never use `class_name` that collides with a Godot native class (Tree, Sky, Node, Viewport, CanvasItem, Resource, RefCounted, MeshInstance3D, etc.).
7. Use **TABS** for indentation, NOT spaces.
8. Type everything: `var x: float = 0.0`, not `var x = 0.0`.

### File structure
vortex2d/
├── project.godot
├── icon.svg
├── .clinerules
├── PROJECT_BRIEF.md (this file)
├── TILE_REFERENCE.md
├── ROADMAP_ADDITIONS.md
├── ENEMY_DESIGN.md
├── scenes/
│ ├── main.tscn
│ └── ui/ — Godot UI scenes
├── scripts/
│ ├── core/ — constants, types, RNG, save, game_session, input_bindings
│ ├── world/ — WorldData, ChunkManager, WorldRenderer2D, TileGenerator2D, TreeLayer, HoverOverlay2D
│ ├── entities/ — Player2D, PlayerSprite2D, enemies, NPCs, dropped items, treasure chests
│ ├── items/ — item registry, item defs
│ ├── crafting/ — recipes, stations
│ ├── combat/ — damage, projectiles, status effects
│ ├── fx/ — particles, screen shake, damage numbers
│ └── ui/ — menus, HUD, inventory
├── assets/
│ ├── tiles/custom/ — PNG tiles when USE_IMAGE_TILES is enabled
│ ├── sprites/ — characters, enemies, pets, mounts, props
│ ├── fonts/
│ ├── audio/
│ └── reference/ — Nano Banana art bible (not loaded by game)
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
| −900 to −1024 | **The Mouth** | Final chamber, story climax, boss 5 (final) |

### Horizontal — infinite

The world is a **pure function** of (x, y, z) and a seed. Same seed always produces the same world. Player edits are stored in a sparse overlay dictionary.

`WorldData.get_tile(x, y, z)` works for ANY integer (x, y) — no bounds. The world streams chunks around the player.

### Chunks

- **CHUNK_X = 32**, **CHUNK_Y = 32** (in tiles)
- Load radius: 3 chunks horizontally, 2 vertically
- Each chunk stores all Z layers for its X-range

### Camera

- Side-scroller orthographic camera
- Follows player horizontally with smoothing
- Follows player vertically when underground (Z < 880)
- **Above ground**: camera stays at a fixed Y height near the surface, only scrolls horizontally
- Zoom range: 0.7 to 2.5, default 1.3
- No rotation

### Current implementation state

**Working:**
- WorldData — procedural infinite world with edits overlay
- ChunkManager — loads/unloads chunks around player
- WorldRenderer2D — draws flat 32×32 tiles in a side-scroller view
- TileGenerator2D — procedural tile textures
- TreeLayer — trees as 2D sprites
- Player2D — left/right movement, jump, gravity, tile collision
- Dig & place with Z tracking
- 60 FPS on MX330
- Caves, ores, biomes, depth gradient
- Inventory, hotbar, crafting
- Menus

**Not yet built:** enemies, combat, bosses, pets, mounts, day/night, lighting, NPCs, save/load, audio.

---

## 5. LORE — THE WORLD OF VAEL

### The World Before

Long ago, the world above was called **Vael** — a green continent ruled by nine city-states, each built around a **Well**. The Wells were not water. They were holes in the world that went down, past stone, past fire, past everything. Each city sent expeditions down. None returned.

### The Silence

Two hundred years ago, the Wells **sealed themselves**. Overnight. The expeditions stopped. The cities emptied. Something happened that nobody wrote down, because nobody who knew it survived.

### The Present

You wake up on the surface of Vael with no memory. The sky is dark. The wells are open again — but they hum now. A low, endless resonance that the surface people call **the Vortex**. It pulls at the deep. It pulls at you.

You have nothing. You have a hand. And you have the overwhelming feeling that **something is calling you down**.

### The Truth (revealed through gameplay)

Every layer of the world is a **memory** — a fossilized moment from the world before the Wells sealed. The ores are compressed grief. The crystals are frozen voices. The deeper you dig, the closer you get to the moment of the Silence itself — and to the thing that lives at the bottom that caused it.

### The Two Endings

1. **Seal** — Rebuild the Wells' seals using materials from every layer, locking the Vortex again. Safe, quiet, forgetful. The world returns to what it was.

2. **Descend** — Reach the bottom, meet what's there, and choose to stay. The world changes. You change. The game ends, but differently.

### Story beats

- **Depth 0–60:** Carved stones with a language you can almost read. Small hints.
- **Depth 60–200:** Meet the Chronicler NPC who translates. First real lore dump. Nine cities named.
- **Depth 200–500:** Found journals from past expeditions. They describe going deeper and never returning.
- **Depth 500–900:** Journals become desperate. Something is down there. Something wants visitors.
- **Depth 900–1024:** The Mouth. No enemies. Just atmosphere and the final choice.

---

## 6. BIOMES — 7 TOTAL

Each biome defines tileset, ambient lighting, enemy pool, ambient sound, and hazards.

1. **Verdant Hills** (surface) — grass, trees, safe
2. **Topsoil Caves** — dirt, first ores, easy enemies
3. **Stonebeds** — stone, iron, rock golems
4. **Crystal Caverns** — cyan/magenta, luminous, crystal spiders
5. **Fungal Deeps** — purple/sick green, spores, poison
6. **Ash Halls** — red/orange/black, lava, fire elementals
7. **The Mouth** — pure black/violet, no enemies, final choice

---

## 7. PLAYER SYSTEMS

### Classes (4)

**Warrior** — melee, rage resource. Sword + shield. +50% melee damage, +25% max HP.
**Mage** — ranged magic, mana resource. Staff. +75% spell damage, +50% max mana.
**Ranger** — bows & thrown, focus resource. Bow. +50% ranged damage, +30% movement speed.
**Summoner** — minions, soul slots resource. Wand. +1 minion slot, minions scale with player level.

### Survival Meters

Health (100 base), Hunger (8 min), Thirst (5 min), Fatigue (12 hrs), Temperature (biome-dependent), Stress (increases underground, reduces near light/shelter).

### Skills (level 1–10)

Mining, Combat, Crafting, Survival, Exploration. Level by doing. No skill points. XP bar per action.

### Movement

- Walk left/right (or A/D, or arrow keys, rebindable)
- Jump (Space, rebindable)
- Fall with gravity
- Dodge roll (later phase)
- No fly, no swim (for now)

---

## 8. COMBAT

- **Melee** — left-click swing in facing direction. Hitbox arc 90°. Damage types: blunt, slash, pierce.
- **Ranged** — bows, thrown weapons, magic projectiles. Aim with cursor. Draw, release.
- **Abilities** — class-specific active skills on cooldown.
- **Status effects** — burn, poison, bleed, slow, stun, freeze, shock.
- **Enemy AI** — state machine: idle → spot → chase → attack → flee-low-hp → call-for-help.
- **Sound propagation** — mining is loud. Sneaking is silent.

See `ENEMY_DESIGN.md` for the full enemy class system (Brute/Caster/Archer/Summoner/Rogue/Beast) and biome rosters.

---

## 9. ENEMIES — ~85 REGULAR + ~30 ELITES

Full design lives in `ENEMY_DESIGN.md`. Summary:

- Every enemy has a **class** (Brute, Caster, Archer, Summoner, Rogue, Beast)
- Each biome has ~12 regular + 4–5 elites
- Bosses use the same classes
- Cross-class hybrids for mid-to-late game

---

## 10. BOSSES — 10 MAIN + 6 OPTIONAL = 16 TOTAL

### Main bosses (required for story)

1. **The Buried King** (Stonebeds, ~50) — Brute. Arena: throne room. Drops: King's Blade, Iron Crown, Key.
2. **The Choir** (Crystal Caverns, ~150) — Summoner. Arena: crystal amphitheater. Kill within 5s of each other or they revive.
3. **The Rotmother** (Fungal Deeps, ~350) — Summoner/Caster. Spores. Burn them with fire.
4. **The Mouth's Keeper** (Ash Halls, ~700) — Brute. Arena: obsidian bridge. Bridge breaks in stages.
5. **The Mouth** (depth 1024) — Beyond classes. Story-driven. Two endings.

### Optional bosses (unique loot)

6. **Warden of the Deep Verdant** — surface, secret altar. Drops: Living Bark, Sapling Sprite pet, Forest Walker mount.
7. **The Iron Congregation** — Stonebeds forge. Drops: Gearwork Shield, Cog Sprite pet.
8. **The Frozen Vigil** — tundra. Drops: Frostbite Blade, Snow Fox pet, Ice Drake mount.
9. **The Drowned Choir-Below** — deep water. Drops: Tidecaller Trident, Abyssal Eel pet.
10. **The First Visitor** — deepest optional. Rotates between all 4 player classes. Drops: Visitor's Echo, Void Cub pet, Void Steed mount.

### Additional optional

11. **The Grinning Trader** — disguised NPC. Drops: Merchant's Coin, Shadow Cat pet.
12. **Hive Mother** — Fungal side area. Drops: Chitin Plate, Bee Swarm pet.
13. **The Singed One** — Ash magma chamber. Drops: Ember Core, Magma Cub pet, Ember Charger mount.
14. **The Silence** — a boss that doesn't attack. Drops: Silence Fragment, Whisper pet.
15. **The Tides of Vael** — world-edge ocean. Drops: Tide Stone, Wave Serpent pet, Sea Drake mount.
16. **The Forgotten King of Crystal** — Crystal Caverns secret chamber. Drops: Radiant Crown, Prism Dragonling pet, Crystal Wyrm mount.

Full art reference lives in `assets/reference/bosses/`.

---

## 11. PETS — 16 TYPES

Pets follow you, grant passive bonuses, do NOT fight. One active at a time. Stored in a Pet Sanctuary block.

Full list in `ENEMY_DESIGN.md` and `assets/reference/`.

---

## 12. MOUNTS — 8 TYPES

Mounts give speed + special traversal. One active at a time. Stored in a Stable block. Press M to mount/dismount.

---

## 13. ITEMS

| Category | Count |
|---|---|
| Blocks (placeable tiles) | 40 |
| Ores | 8 (copper, iron, silver, gold, crystal, obsidian, emberstone, voidstone) |
| Tools | 16 (pickaxe/axe/sword/shovel × 4 tiers) |
| Weapons | 24 (melee, ranged, magic, summoner) |
| Armor sets | 8 |
| Consumables | 25 |
| Quest items | 15 |
| Pets (items) | 16 |
| Mounts (items) | 8 |
| **Total** | **~160 items** |

Items defined in `data/items.json` — never hardcoded.

---

## 14. CRAFTING

Recipes in `data/recipes.json`. Stations: workbench, furnace, anvil, alchemy table, altar, pet sanctuary, stable. ~220 recipes total. UI: grid, filter by "can craft", search.

---

## 15. BASE BUILDING

Place blocks anywhere. Functional blocks: door, bed, chest, furnace, workbench, anvil, torch, campfire, portal, pet sanctuary, stable. Room detection: enclosed rooms give bonuses. NPC housing: valid room → NPC moves in.

---

## 16. NPCs — 5 RECRUITABLE

- **The Guide** — tips, never fights
- **The Merchant** — buys/sells
- **The Blacksmith** — upgrades gear
- **The Alchemist** — crafting and potions
- **The Chronicler** — lore, hints at endings

---

## 17. DAY/NIGHT CYCLE

20 minutes real-time per day. Day (0:00–8:00): safe on surface. Dusk (8:00–10:00): enemies begin spawning. Night (10:00–18:00): dangerous above, safer below. Dawn (18:00–20:00): enemies retreat.

Sky changes color: dawn orange → day blue → dusk pink → night black. Stars appear at night.

---

## 18. LIGHTING

- Surface: sunlit, gradient sky, shadow direction
- Torches emit light (8-tile radius), propagate around corners
- Light level affects enemy spawns, damage, visibility
- Bioluminescence in deeper biomes
- Depth darkening: multiply brightness by `depth_darken(z)`

---

## 19. AUDIO

- Ambient: wind, birds, drips, low drone deeper down
- ~50 SFX: dig, break, footsteps, enemy hits, UI clicks, level up, pet chirps, mount gallops
- 5 adaptive music tracks: surface, underground, boss, cave, ending

---

## 20. UI SCREENS

Main Menu, World Creation, Character Select, Loading, HUD, Inventory, Crafting, Character, Pet Sanctuary UI, Stable UI, Map, Pause Menu, Dialogue, Boss Intro.

All port over from the previous project. See `scripts/ui/` and `scenes/ui/`.

---

## 21. DESIGN PILLARS

1. **The descent is the game.** Everything pushes you down. Going down makes the world angrier.
2. **Every action leaves a mark.** Dig a hole — it stays. Kill a boss — its drop matters.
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

1. **Plan mode first** for any task that touches 2+ files. Describe what you'll change.
2. **One feature per task.** Don't bundle.
3. **Test after every change.**
4. **Surgical edits.** Don't rewrite files that work.
5. **Commit after every working task.**
6. **Ask before assuming.**
7. **Type everything.**
8. **No comments unless "why" is non-obvious.**
9. **No features not asked for.**
10. **No refactoring "while you're at it".**
11. **Do NOT read the frozen project at `~/Projects/vortex/`** unless explicitly told to. It's the old isometric version.
12. **No isometric math anywhere.** This is side-view 2D.