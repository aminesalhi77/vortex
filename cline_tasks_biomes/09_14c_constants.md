# Task 14c-09 — Constants, ids, registry, data, `GEN_VERSION` 5 → 6

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c — do this task FIRST.** Every other task names tiles and walls this one creates.
**Needs:** task 21's art (`cline_tasks_biomes/22_assets/` copied in, or `make_biome_tiles.py` run). **One Cline chat.** Plan mode first (7 files + data).

---

## CONTEXT

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

### Blocks: what the biomes need that the tree does not have

The brief says the 29 blocks the design names "already exist". They all exist **in `data/blocks_catalog.json` with art**, but nine of them have **no tile id** (no `T_*` constant), so world generation cannot place them. One more block the regions need has the same problem. These 10 get tile ids; **none needs new block art** — every one already has its 16×16 file (3 variants) in `assets/tiles/vortex/` and its smooth piece sheet in `assets/tiles/smooth/`.

| Id | Const | Catalog id | Why the biomes cannot ship without it |
|---|---|---|---|
| 97 | `T_FLOWER_GRASS` | flower_grass | Verdant's top tile is 15% flowering grass (strata, task 03) |
| 98 | `T_CRACKED_STONE` | cracked_stone | Crag stone pockets, Granite Deeps root, Stoneworks and Bone Pits blocks |
| 99 | `T_COBBLESTONE` | cobblestone | Stoneworks (the Stonebeds default region) and Old Mines blocks |
| 100 | `T_AETHER_GRASS` | aether_grass | the sky islands' surface |
| 101 | `T_AETHER_SOIL` | aether_soil | the sky islands' soil |
| 102 | `T_SKYSTONE` | skystone | sky island cores; Space's drifting shards |
| 103 | `T_SKYSTONE_BRICK` | skystone_brick | sky island shrines |
| 104 | `T_STARBRASS_PLATE` | starbrass_plate | shrine trim |
| 105 | `T_SUNGLASS` | sunglass | shrine lamp (emits light) |
| 106 | `T_RAIN_CLOUD` | rain_cloud | sky island rain-cloud basins |

**Block id ceiling:** `WorldRenderer` packs nine block ids into one 63-bit int for the smooth-block memo (`SMOOTH_KEY_BITS := 7`, `SMOOTH_KEY_MASK := 0x7F`), so a block id ≥ 127 aliases air (−1 & 0x7F = 127). This pack keeps blocks at 97–106, **leaves 107–126 free for future blocks** (14j's ruin bricks, the evil biomes), and starts walls at 127 — walls are drawn by `_build_wall_block` / `_cell_uv`, never through the smooth key. A wall id only has to fit the wall byte (≤ 254). `Constants.MAX_BLOCK_ID := 126` records it and biome_probe B3 enforces it.

The design's three *optional* blocks are **not** added: `darkwood_log` and `willow_leaves` (trees are drawn by `TreeLayer` as render-side props, not tiles; 14g decides biome trees), `hive_comb` (the Chitin Hive uses `spore_block`, which exists). Ruin and structure blocks (mossy_brick, sandstone_brick, ice_brick, cracked_brick, crystal_brick, crystal_glass, marble_brick, marble_tiles, obsidian_brick, ash_planks, red_brick, iron_block, charred_wood) are placed by 14g/14j, not by any biome pass; they get ids in the task that places them, from 107 up.

### Walls: 20, one per solid buildable biome material

Rule from the brief: a wall for a solid material players would build with; none for grass, loose sand/dune sand, gravel, leaves, wood, plants, ores, gems, crystal formations. ash_stone and voidstone already have walls (`ash_wall_item` ← ash_stone, `void_wall_item` ← voidstone), so they get none.

| Id | Const | Source block (recipe input) | Used naturally by |
|---|---|---|---|
| 127 | `T_SANDSTONE_WALL` | sandstone | Dunes soil, Coast soil, Buried Halls |
| 128 | `T_HARDENED_SAND_WALL` | hardened_sand | Dunes stone |
| 129 | `T_SNOW_WALL` | snow | Frostreach soil |
| 130 | `T_ICE_WALL` | ice | (built only) |
| 131 | `T_ICE_STONE_WALL` | ice_stone | Frostreach stone, Rime Caverns |
| 132 | `T_SLATE_WALL` | slate | Mirefen stone, Silkveil Nests, Echo Chasms |
| 133 | `T_GRANITE_WALL` | granite | Crag, Granite Deeps |
| 134 | `T_LIMESTONE_WALL` | limestone | Coast stone, Tidecaves, Bone Pits, Limestone Grottos |
| 135 | `T_MARBLE_WALL` | marble | Marble Vaults |
| 136 | `T_BASALT_WALL` | basalt | Basalt Colonnade, Basalt Pools |
| 137 | `T_OBSIDIAN_WALL` | obsidian | Magma Sea, Forge Ruins, Obsidian Spires, Magma Pockets |
| 138 | `T_MUD_WALL` | mud | Mirefen soil, Drowned Hollows, Rot Marsh |
| 139 | `T_CLAY_WALL` | clay | (built only) |
| 140 | `T_CRACKED_STONE_WALL` | cracked_stone | (built only) |
| 141 | `T_COBBLESTONE_WALL` | cobblestone | Old Mines |
| 142 | `T_MOSS_STONE_WALL` | moss_stone | Wildwood stone, Hollow Roots |
| 143 | `T_AETHER_SOIL_WALL` | aether_soil | (built only) |
| 144 | `T_SKYSTONE_WALL` | skystone | (built only) |
| 145 | `T_SKYSTONE_BRICK_WALL` | skystone_brick | (built only) |
| 146 | `T_STARBRASS_WALL` | starbrass_plate | (built only) |

Each wall: palette, `tile_name`, `TileGenerator.TYPES` + `IMAGE_TILES`, a wall item (`<name>_wall_item`, `places_wall`, `category: "placeable"`, `stack_size: 999`), a workbench recipe (1 block → 4 walls), `ItemRegistry.WALL_ITEMS`. Art: `make_biome_tiles.py` (task 21).

### Items
8 block items (the catalog `drop` of each new block): cracked_stone, cobblestone, aether_soil, skystone, skystone_brick, starbrass_plate, sunglass, rain_cloud. flower_grass drops `dirt` and aether_grass drops `aether_soil`, as grass and swamp grass drop the soil under them. 20 wall items. All 28 ids are new (checked against `data/items_catalog.json`, `data/items.json`).

### Probe lines this changes
`tests/cave_probe.gd` pins `TileGenerator.TYPES.size() == 96`. Adding tiles changes that count by definition (14b raised it the same way). It becomes 126 (96 + 10 blocks + 20 walls). `WORLD_LAYER_TILES` stays at 38 (cave_probe pins that too); the new blocks go in a separate `BIOME_TILES`.

### A pre-existing art defect fixed here
`sunglass_16x16.png`, `_v1`, `_v2` are byte-identical in the catalog art. `tiles_probe` requires a distinct second variant for every tile type, so once sunglass has a tile id it would fail. `make_biome_tiles.py` derives `_v1`/`_v2` from the base by a flip/rotation **only while the file is still a copy of the base** (`DUPLICATE_VARIANTS`). This is the only existing art file the pack rewrites.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "^const T_" scripts/core/constants.gd | tail -12
grep -n "SMOOTH_KEY_BITS\|SMOOTH_KEY_MASK" scripts/world/world_renderer.gd
grep -n "WORLD_LAYER_TILES.size() ==\|TYPES.size() ==" tests/cave_probe.gd
grep -n "WALL_ITEMS" -A9 scripts/items/item_registry.gd | head -12
python3 -c "
import json
cat={b['id']:b for b in json.load(open('data/blocks_catalog.json'))['blocks']}
for b in 'flower_grass cracked_stone cobblestone aether_grass aether_soil skystone skystone_brick starbrass_plate sunglass rain_cloud'.split(): print(b, cat[b]['existing'], cat[b]['file16'], cat[b]['hardness'], cat[b]['tier'], cat[b]['drop'])
"
ls assets/tiles/smooth/ | grep -c "flower_grass\|cracked_stone\|cobblestone\|aether\|skystone\|starbrass\|sunglass\|rain_cloud"
grep -n "GEN_VERSION :=" scripts/world/gen/worldgen_config.gd
```
Expected: highest const `T_VOID_WALL := 96`; the 7-bit key; `TYPES.size() == 96`; seven WALL_ITEMS; the ten catalog blocks with `existing: None`; 11 smooth piece sheets; `GEN_VERSION := 5`. If the highest id is not 96 (someone added tiles), **stop**: renumbering is forbidden, and every id in this pack must shift together.

---

## STEP 1 — Art in place (task 21)

```bash
cp -r cline_tasks_biomes/22_assets/tiles/vortex/. assets/tiles/vortex/
cp -r cline_tasks_biomes/22_assets/items/. assets/items/
mkdir -p cline_tasks/art_tools && cp cline_tasks_biomes/21_art_pipeline/make_biome_tiles.py cline_tasks/art_tools/
python3 cline_tasks/art_tools/make_biome_tiles.py --check
```
Expected: `88 outputs, 0 stale` (the sunglass variants are already fixed in 22_assets).

## STEP 2 — `scripts/core/constants.gd`

Apply this diff (tested): the ids, `MAX_BLOCK_ID`, `BIOME_TILES`, `WALL_IDS`, palettes (each block's = the average colour of its art, side = top × 0.62; each wall's from `make_biome_tiles.py --palettes`, side × 0.6), `HARDNESS` and `MIN_TIER` from the catalog, `TILE_BY_NAME` (also the seven existing walls 90–96, so biomes.json can name them), `is_solid()` now asks `is_wall()`, `tile_name()`.

```diff
--- a/scripts/core/constants.gd
+++ b/scripts/core/constants.gd
@@ -154,6 +154,50 @@
 const T_ASH_WALL := 95
 const T_VOID_WALL := 96
 
+# --- Biome blocks (tasks 14c/14d). ids 97-106, append-only. ---
+# Every one already has art in assets/tiles/vortex/ and a smooth piece sheet in
+# assets/tiles/smooth/ (the 121-block catalog); 14c only gives them tile ids so
+# world generation can place them.
+#
+# BLOCK ID CEILING: WorldRenderer packs nine block ids into one int for the
+# smooth-block memo, 7 bits each (SMOOTH_KEY_BITS), so a block id must stay
+# <= 126 (127 is what T_AIR masks to). 107-126 are left free for future
+# blocks. Walls never enter that path, so wall ids start at 127.
+const T_FLOWER_GRASS := 97
+const T_CRACKED_STONE := 98
+const T_COBBLESTONE := 99
+const T_AETHER_GRASS := 100
+const T_AETHER_SOIL := 101
+const T_SKYSTONE := 102
+const T_SKYSTONE_BRICK := 103
+const T_STARBRASS_PLATE := 104
+const T_SUNGLASS := 105
+const T_RAIN_CLOUD := 106
+const MAX_BLOCK_ID := 126
+
+# --- Biome walls (tasks 14c/14d). ids 127-146, append-only. ---
+# Backdrop-only, exactly like 90-96. Art: cline_tasks/art_tools/make_biome_tiles.py.
+const T_SANDSTONE_WALL := 127
+const T_HARDENED_SAND_WALL := 128
+const T_SNOW_WALL := 129
+const T_ICE_WALL := 130
+const T_ICE_STONE_WALL := 131
+const T_SLATE_WALL := 132
+const T_GRANITE_WALL := 133
+const T_LIMESTONE_WALL := 134
+const T_MARBLE_WALL := 135
+const T_BASALT_WALL := 136
+const T_OBSIDIAN_WALL := 137
+const T_MUD_WALL := 138
+const T_CLAY_WALL := 139
+const T_CRACKED_STONE_WALL := 140
+const T_COBBLESTONE_WALL := 141
+const T_MOSS_STONE_WALL := 142
+const T_AETHER_SOIL_WALL := 143
+const T_SKYSTONE_WALL := 144
+const T_SKYSTONE_BRICK_WALL := 145
+const T_STARBRASS_WALL := 146
+
 # A wall cell holds a T_*_WALL id. WALL_NONE encodes into WorldGrid.walls as 0,
 # exactly as T_AIR does in tiles.
 const WALL_NONE := T_AIR
@@ -168,6 +212,24 @@
 	T_ASH, T_OBSIDIAN_BLOCK, T_VOID_CRYSTAL, T_IMPOSSIBLE, T_WELL_STONE, T_SPORE_BLOCK,
 ]
 
+# Blocks the biome passes place (14c/14d). Kept apart from WORLD_LAYER_TILES,
+# which cave_probe pins at exactly 38 entries (ids 32-69).
+const BIOME_TILES: Array[int] = [
+	T_FLOWER_GRASS, T_CRACKED_STONE, T_COBBLESTONE, T_AETHER_GRASS, T_AETHER_SOIL,
+	T_SKYSTONE, T_SKYSTONE_BRICK, T_STARBRASS_PLATE, T_SUNGLASS, T_RAIN_CLOUD,
+]
+
+# Every background wall id (90-96, then 127+). is_wall() reads this.
+const WALL_IDS: Array[int] = [
+	T_DIRT_WALL, T_STONE_WALL, T_DARK_STONE_WALL, T_CRYSTAL_WALL, T_FUNGAL_WALL,
+	T_ASH_WALL, T_VOID_WALL,
+	T_SANDSTONE_WALL, T_HARDENED_SAND_WALL, T_SNOW_WALL, T_ICE_WALL, T_ICE_STONE_WALL,
+	T_SLATE_WALL, T_GRANITE_WALL, T_LIMESTONE_WALL, T_MARBLE_WALL, T_BASALT_WALL,
+	T_OBSIDIAN_WALL, T_MUD_WALL, T_CLAY_WALL, T_CRACKED_STONE_WALL, T_COBBLESTONE_WALL,
+	T_MOSS_STONE_WALL, T_AETHER_SOIL_WALL, T_SKYSTONE_WALL, T_SKYSTONE_BRICK_WALL,
+	T_STARBRASS_WALL,
+]
+
 # --- Sun / lighting ---
 const SUN_COLOR := Color(1.0, 0.96, 0.88)
 const AMBIENT_TINT := Color(0.72, 0.78, 0.92)
@@ -311,6 +373,38 @@
 	T_FUNGAL_WALL:		{ "top": Color(0.220, 0.200, 0.150), "side": Color(0.132, 0.120, 0.090) },
 	T_ASH_WALL:		{ "top": Color(0.200, 0.170, 0.165), "side": Color(0.120, 0.102, 0.099) },
 	T_VOID_WALL:		{ "top": Color(0.450, 0.330, 0.560), "side": Color(0.270, 0.198, 0.336) },
+	# Biome blocks (14c/14d): the average colour of each tile's art.
+	T_FLOWER_GRASS:	{ "top": Color(0.373, 0.398, 0.183), "side": Color(0.231, 0.247, 0.113) },
+	T_CRACKED_STONE:	{ "top": Color(0.370, 0.370, 0.430), "side": Color(0.229, 0.229, 0.267) },
+	T_COBBLESTONE:	{ "top": Color(0.341, 0.341, 0.397), "side": Color(0.211, 0.211, 0.246) },
+	T_AETHER_GRASS:	{ "top": Color(0.326, 0.517, 0.575), "side": Color(0.202, 0.321, 0.357) },
+	T_AETHER_SOIL:	{ "top": Color(0.409, 0.469, 0.590), "side": Color(0.254, 0.291, 0.366) },
+	T_SKYSTONE:	{ "top": Color(0.362, 0.442, 0.573), "side": Color(0.225, 0.274, 0.355) },
+	T_SKYSTONE_BRICK:	{ "top": Color(0.351, 0.433, 0.565), "side": Color(0.218, 0.268, 0.350) },
+	T_STARBRASS_PLATE:	{ "top": Color(0.730, 0.559, 0.200), "side": Color(0.452, 0.346, 0.124) },
+	T_SUNGLASS:	{ "top": Color(0.835, 0.648, 0.222), "side": Color(0.518, 0.402, 0.138) },
+	T_RAIN_CLOUD:	{ "top": Color(0.503, 0.554, 0.650), "side": Color(0.312, 0.344, 0.403) },
+	# Biome walls (14c/14d): the average colour of each wall's art (make_biome_tiles.py --palettes).
+	T_SANDSTONE_WALL:	{ "top": Color(0.419, 0.323, 0.202), "side": Color(0.252, 0.194, 0.121) },
+	T_HARDENED_SAND_WALL:	{ "top": Color(0.499, 0.399, 0.250), "side": Color(0.299, 0.239, 0.150) },
+	T_SNOW_WALL:	{ "top": Color(0.481, 0.514, 0.572), "side": Color(0.288, 0.308, 0.343) },
+	T_ICE_WALL:	{ "top": Color(0.410, 0.525, 0.582), "side": Color(0.246, 0.315, 0.349) },
+	T_ICE_STONE_WALL:	{ "top": Color(0.214, 0.214, 0.254), "side": Color(0.128, 0.128, 0.152) },
+	T_SLATE_WALL:	{ "top": Color(0.159, 0.170, 0.195), "side": Color(0.095, 0.102, 0.117) },
+	T_GRANITE_WALL:	{ "top": Color(0.338, 0.269, 0.273), "side": Color(0.203, 0.161, 0.164) },
+	T_LIMESTONE_WALL:	{ "top": Color(0.382, 0.351, 0.294), "side": Color(0.229, 0.211, 0.176) },
+	T_MARBLE_WALL:	{ "top": Color(0.471, 0.471, 0.503), "side": Color(0.283, 0.283, 0.302) },
+	T_BASALT_WALL:	{ "top": Color(0.156, 0.156, 0.183), "side": Color(0.094, 0.094, 0.110) },
+	T_OBSIDIAN_WALL:	{ "top": Color(0.101, 0.075, 0.185), "side": Color(0.061, 0.045, 0.111) },
+	T_MUD_WALL:	{ "top": Color(0.181, 0.134, 0.092), "side": Color(0.109, 0.080, 0.055) },
+	T_CLAY_WALL:	{ "top": Color(0.402, 0.281, 0.229), "side": Color(0.241, 0.168, 0.138) },
+	T_CRACKED_STONE_WALL:	{ "top": Color(0.221, 0.221, 0.260), "side": Color(0.133, 0.133, 0.156) },
+	T_COBBLESTONE_WALL:	{ "top": Color(0.204, 0.204, 0.241), "side": Color(0.123, 0.123, 0.144) },
+	T_MOSS_STONE_WALL:	{ "top": Color(0.189, 0.208, 0.217), "side": Color(0.114, 0.125, 0.130) },
+	T_AETHER_SOIL_WALL:	{ "top": Color(0.244, 0.282, 0.359), "side": Color(0.147, 0.169, 0.215) },
+	T_SKYSTONE_WALL:	{ "top": Color(0.209, 0.265, 0.364), "side": Color(0.125, 0.159, 0.218) },
+	T_SKYSTONE_BRICK_WALL:	{ "top": Color(0.205, 0.260, 0.355), "side": Color(0.123, 0.156, 0.213) },
+	T_STARBRASS_WALL:	{ "top": Color(0.449, 0.332, 0.106), "side": Color(0.269, 0.199, 0.063) },
 }
 
 # --- Naming ---
@@ -428,6 +522,10 @@
 	T_RESONANCE_ORE: 1.50, T_GHOST_IRON: 1.50, T_BONE_BLOCK: 0.60, T_SULFUR: 1.00,
 	T_SUNSTONE: 1.80, T_VOIDSTONE_SHARD: 2.40, T_RUBY: 1.80, T_SAPPHIRE: 1.50,
 	T_EMERALD: 1.60, T_TOPAZ: 1.50, T_ONYX: 2.40, T_MOONSTONE: 1.50,
+	# Biome blocks (14c/14d), from data/blocks_catalog.json.
+	T_FLOWER_GRASS: 0.30, T_CRACKED_STONE: 0.70, T_COBBLESTONE: 0.90,
+	T_AETHER_GRASS: 0.40, T_AETHER_SOIL: 0.40, T_SKYSTONE: 1.20, T_SKYSTONE_BRICK: 1.20,
+	T_STARBRASS_PLATE: 1.50, T_SUNGLASS: 0.30, T_RAIN_CLOUD: 0.30,
 }
 
 
@@ -464,6 +562,8 @@
 	T_AETHER: 8, T_SUNSTONE: 8, T_VOIDSTONE_SHARD: 8, T_ONYX: 8,
 	# Hand-mined deposits.
 	T_FOSSIL: 0, T_SALT: 0, T_BONE_BLOCK: 0,
+	# Biome blocks (14c/14d): the catalog's tier.
+	T_SKYSTONE: 1, T_SKYSTONE_BRICK: 1, T_STARBRASS_PLATE: 2,
 }
 const TIER_NAMES := [
 	"Hand", "Wooden", "Copper", "Iron", "Gold",
@@ -565,6 +665,43 @@
 	"T_TOPAZ": 87,
 	"T_ONYX": 88,
 	"T_MOONSTONE": 89,
+	"T_DIRT_WALL": 90,
+	"T_STONE_WALL": 91,
+	"T_DARK_STONE_WALL": 92,
+	"T_CRYSTAL_WALL": 93,
+	"T_FUNGAL_WALL": 94,
+	"T_ASH_WALL": 95,
+	"T_VOID_WALL": 96,
+	"T_FLOWER_GRASS": 97,
+	"T_CRACKED_STONE": 98,
+	"T_COBBLESTONE": 99,
+	"T_AETHER_GRASS": 100,
+	"T_AETHER_SOIL": 101,
+	"T_SKYSTONE": 102,
+	"T_SKYSTONE_BRICK": 103,
+	"T_STARBRASS_PLATE": 104,
+	"T_SUNGLASS": 105,
+	"T_RAIN_CLOUD": 106,
+	"T_SANDSTONE_WALL": 127,
+	"T_HARDENED_SAND_WALL": 128,
+	"T_SNOW_WALL": 129,
+	"T_ICE_WALL": 130,
+	"T_ICE_STONE_WALL": 131,
+	"T_SLATE_WALL": 132,
+	"T_GRANITE_WALL": 133,
+	"T_LIMESTONE_WALL": 134,
+	"T_MARBLE_WALL": 135,
+	"T_BASALT_WALL": 136,
+	"T_OBSIDIAN_WALL": 137,
+	"T_MUD_WALL": 138,
+	"T_CLAY_WALL": 139,
+	"T_CRACKED_STONE_WALL": 140,
+	"T_COBBLESTONE_WALL": 141,
+	"T_MOSS_STONE_WALL": 142,
+	"T_AETHER_SOIL_WALL": 143,
+	"T_SKYSTONE_WALL": 144,
+	"T_SKYSTONE_BRICK_WALL": 145,
+	"T_STARBRASS_WALL": 146,
 }
 
 static func tile_id(name: String) -> int:
@@ -620,13 +757,17 @@
 	# exactly why the guard is worth a line: a future mis-wire that leaks a wall
 	# id into tiles then fails visibly instead of quietly growing collidable
 	# backdrop.
-	if tile == T_DIRT_WALL or tile == T_STONE_WALL or tile == T_DARK_STONE_WALL \
-			or tile == T_CRYSTAL_WALL or tile == T_FUNGAL_WALL or tile == T_ASH_WALL \
-			or tile == T_VOID_WALL:
+	if is_wall(tile):
 		return false
 	return true
 
 
+# True for every background wall id (90-96 and 127+). Walls only ever live in
+# WorldGrid.walls; is_solid() uses this so a mis-wired wall id fails visibly.
+static func is_wall(tile: int) -> bool:
+	return WALL_IDS.has(tile)
+
+
 static func is_breakable(tile: int) -> bool:
 	if tile == T_AIR: return false
 	if tile == T_WATER: return false
@@ -737,6 +878,36 @@
 		T_FUNGAL_WALL: return "Fungal Wall"
 		T_ASH_WALL: return "Ash Wall"
 		T_VOID_WALL: return "Void Wall"
+		T_FLOWER_GRASS: return "Flowering Grass"
+		T_CRACKED_STONE: return "Cracked Stone"
+		T_COBBLESTONE: return "Cobblestone"
+		T_AETHER_GRASS: return "Aether Grass"
+		T_AETHER_SOIL: return "Aether Soil"
+		T_SKYSTONE: return "Skystone"
+		T_SKYSTONE_BRICK: return "Skystone Brick"
+		T_STARBRASS_PLATE: return "Starbrass Plate"
+		T_SUNGLASS: return "Sunglass"
+		T_RAIN_CLOUD: return "Rain Cloud"
+		T_SANDSTONE_WALL: return "Sandstone Wall"
+		T_HARDENED_SAND_WALL: return "Hardened Sand Wall"
+		T_SNOW_WALL: return "Snow Wall"
+		T_ICE_WALL: return "Ice Wall"
+		T_ICE_STONE_WALL: return "Ice Stone Wall"
+		T_SLATE_WALL: return "Slate Wall"
+		T_GRANITE_WALL: return "Granite Wall"
+		T_LIMESTONE_WALL: return "Limestone Wall"
+		T_MARBLE_WALL: return "Marble Wall"
+		T_BASALT_WALL: return "Basalt Wall"
+		T_OBSIDIAN_WALL: return "Obsidian Wall"
+		T_MUD_WALL: return "Mud Wall"
+		T_CLAY_WALL: return "Clay Wall"
+		T_CRACKED_STONE_WALL: return "Cracked Stone Wall"
+		T_COBBLESTONE_WALL: return "Cobblestone Wall"
+		T_MOSS_STONE_WALL: return "Moss Stone Wall"
+		T_AETHER_SOIL_WALL: return "Aether Soil Wall"
+		T_SKYSTONE_WALL: return "Skystone Wall"
+		T_SKYSTONE_BRICK_WALL: return "Skystone Brick Wall"
+		T_STARBRASS_WALL: return "Starbrass Wall"
 		_: return "Unknown"
 
 
```

## STEP 3 — `scripts/world/tile_generator.gd`

`TYPES` and `IMAGE_TILES` for all 30 ids, merge families matching `data/smooth_rules.json` (flower_grass → soil, cracked_stone/cobblestone → stone, aether → aether, skystone → skystone, rain_cloud → cloud), and the sunglass light (catalog `light: "#ffe9a0"`):

```diff
--- a/scripts/world/tile_generator.gd
+++ b/scripts/world/tile_generator.gd
@@ -46,6 +46,8 @@
 	Constants.T_VOIDSTONE_SHARD: {"color": Color(0.78, 0.85, 1.00), "radius": 3.5, "strength": 0.50},
 	Constants.T_TOPAZ: {"color": Color(1.00, 0.94, 0.38), "radius": 2.8, "strength": 0.25},
 	Constants.T_MOONSTONE: {"color": Color(0.91, 0.94, 1.00), "radius": 3.0, "strength": 0.35},
+	# Biome blocks (14c): sunglass is the sky shrines' lamp (catalog light #ffe9a0).
+	Constants.T_SUNGLASS: {"color": Color(1.00, 0.91, 0.63), "radius": 6.0, "strength": 0.8},
 }
 
 
@@ -191,6 +193,15 @@
 	Constants.T_SNOW: "cold",
 	Constants.T_ICE: "cold",
 	Constants.T_ICE_STONE: "cold",
+	# Biome blocks (14c/14d). Same families as data/smooth_rules.json where one
+	# exists; the sky set gets its own so islands do not fuse to ground rock.
+	Constants.T_FLOWER_GRASS: "soil",
+	Constants.T_CRACKED_STONE: "stone",
+	Constants.T_COBBLESTONE: "stone",
+	Constants.T_AETHER_GRASS: "aether",
+	Constants.T_AETHER_SOIL: "aether",
+	Constants.T_SKYSTONE: "skystone",
+	Constants.T_RAIN_CLOUD: "cloud",
 }
 
 # The merge rule. Same type always joins; different types join only inside a
@@ -281,6 +292,19 @@
 	Constants.T_DIRT_WALL, Constants.T_STONE_WALL, Constants.T_DARK_STONE_WALL,
 	Constants.T_CRYSTAL_WALL, Constants.T_FUNGAL_WALL, Constants.T_ASH_WALL,
 	Constants.T_VOID_WALL,
+	# Biome blocks (14c/14d): ids 97-106.
+	Constants.T_FLOWER_GRASS, Constants.T_CRACKED_STONE, Constants.T_COBBLESTONE,
+	Constants.T_AETHER_GRASS, Constants.T_AETHER_SOIL, Constants.T_SKYSTONE,
+	Constants.T_SKYSTONE_BRICK, Constants.T_STARBRASS_PLATE, Constants.T_SUNGLASS,
+	Constants.T_RAIN_CLOUD,
+	# Biome walls (14c/14d): ids 127-146. Backdrop only, like 90-96.
+	Constants.T_SANDSTONE_WALL, Constants.T_HARDENED_SAND_WALL, Constants.T_SNOW_WALL,
+	Constants.T_ICE_WALL, Constants.T_ICE_STONE_WALL, Constants.T_SLATE_WALL,
+	Constants.T_GRANITE_WALL, Constants.T_LIMESTONE_WALL, Constants.T_MARBLE_WALL,
+	Constants.T_BASALT_WALL, Constants.T_OBSIDIAN_WALL, Constants.T_MUD_WALL,
+	Constants.T_CLAY_WALL, Constants.T_CRACKED_STONE_WALL, Constants.T_COBBLESTONE_WALL,
+	Constants.T_MOSS_STONE_WALL, Constants.T_AETHER_SOIL_WALL, Constants.T_SKYSTONE_WALL,
+	Constants.T_SKYSTONE_BRICK_WALL, Constants.T_STARBRASS_WALL,
 ]
 
 # Tiles that fill their whole square with one material, so they get no lit
@@ -410,6 +434,38 @@
 	Constants.T_FUNGAL_WALL: "fungal_wall_16x16.png",
 	Constants.T_ASH_WALL: "ash_wall_16x16.png",
 	Constants.T_VOID_WALL: "void_wall_16x16.png",
+	# Biome blocks (14c/14d): already in the 121-block set.
+	Constants.T_FLOWER_GRASS: "flower_grass_16x16.png",
+	Constants.T_CRACKED_STONE: "cracked_stone_16x16.png",
+	Constants.T_COBBLESTONE: "cobblestone_16x16.png",
+	Constants.T_AETHER_GRASS: "aether_grass_16x16.png",
+	Constants.T_AETHER_SOIL: "aether_soil_16x16.png",
+	Constants.T_SKYSTONE: "skystone_16x16.png",
+	Constants.T_SKYSTONE_BRICK: "skystone_brick_16x16.png",
+	Constants.T_STARBRASS_PLATE: "starbrass_plate_16x16.png",
+	Constants.T_SUNGLASS: "sunglass_16x16.png",
+	Constants.T_RAIN_CLOUD: "rain_cloud_16x16.png",
+	# Biome walls (14c/14d): ids 127-146, art from make_biome_tiles.py.
+	Constants.T_SANDSTONE_WALL: "sandstone_wall_16x16.png",
+	Constants.T_HARDENED_SAND_WALL: "hardened_sand_wall_16x16.png",
+	Constants.T_SNOW_WALL: "snow_wall_16x16.png",
+	Constants.T_ICE_WALL: "ice_wall_16x16.png",
+	Constants.T_ICE_STONE_WALL: "ice_stone_wall_16x16.png",
+	Constants.T_SLATE_WALL: "slate_wall_16x16.png",
+	Constants.T_GRANITE_WALL: "granite_wall_16x16.png",
+	Constants.T_LIMESTONE_WALL: "limestone_wall_16x16.png",
+	Constants.T_MARBLE_WALL: "marble_wall_16x16.png",
+	Constants.T_BASALT_WALL: "basalt_wall_16x16.png",
+	Constants.T_OBSIDIAN_WALL: "obsidian_wall_16x16.png",
+	Constants.T_MUD_WALL: "mud_wall_16x16.png",
+	Constants.T_CLAY_WALL: "clay_wall_16x16.png",
+	Constants.T_CRACKED_STONE_WALL: "cracked_stone_wall_16x16.png",
+	Constants.T_COBBLESTONE_WALL: "cobblestone_wall_16x16.png",
+	Constants.T_MOSS_STONE_WALL: "moss_stone_wall_16x16.png",
+	Constants.T_AETHER_SOIL_WALL: "aether_soil_wall_16x16.png",
+	Constants.T_SKYSTONE_WALL: "skystone_wall_16x16.png",
+	Constants.T_SKYSTONE_BRICK_WALL: "skystone_brick_wall_16x16.png",
+	Constants.T_STARBRASS_WALL: "starbrass_wall_16x16.png",
 }
 
 # filename -> texture, loaded once. Absent files are simply missing from this.
```

## STEP 4 — `scripts/items/item_registry.gd`

`TILE_ITEMS` (what each new block drops) and `WALL_ITEMS` (20 more):

```diff
--- a/scripts/items/item_registry.gd
+++ b/scripts/items/item_registry.gd
@@ -102,6 +102,14 @@
 	Constants.T_VOIDSTONE_SHARD: "voidstone_shard", Constants.T_RUBY: "ruby",
 	Constants.T_SAPPHIRE: "sapphire", Constants.T_EMERALD: "emerald",
 	Constants.T_TOPAZ: "topaz", Constants.T_ONYX: "onyx", Constants.T_MOONSTONE: "moonstone",
+	# Biome blocks (14c/14d): each drops the item data/blocks_catalog.json names.
+	# Flowering grass drops dirt and aether grass drops aether soil, as grass
+	# and swamp grass drop the soil under them.
+	Constants.T_FLOWER_GRASS: "dirt", Constants.T_CRACKED_STONE: "cracked_stone",
+	Constants.T_COBBLESTONE: "cobblestone", Constants.T_AETHER_GRASS: "aether_soil",
+	Constants.T_AETHER_SOIL: "aether_soil", Constants.T_SKYSTONE: "skystone",
+	Constants.T_SKYSTONE_BRICK: "skystone_brick", Constants.T_STARBRASS_PLATE: "starbrass_plate",
+	Constants.T_SUNGLASS: "sunglass", Constants.T_RAIN_CLOUD: "rain_cloud",
 	# T_LAVA is deliberately absent: it is unbreakable, so digging never
 	# succeeds and no drop is ever requested. The item def exists for later use.
 }
@@ -122,6 +130,27 @@
 	Constants.T_FUNGAL_WALL: "fungal_wall_item",
 	Constants.T_ASH_WALL: "ash_wall_item",
 	Constants.T_VOID_WALL: "void_wall_item",
+	# Biome walls (14c/14d): ids 127-146.
+	Constants.T_SANDSTONE_WALL: "sandstone_wall_item",
+	Constants.T_HARDENED_SAND_WALL: "hardened_sand_wall_item",
+	Constants.T_SNOW_WALL: "snow_wall_item",
+	Constants.T_ICE_WALL: "ice_wall_item",
+	Constants.T_ICE_STONE_WALL: "ice_stone_wall_item",
+	Constants.T_SLATE_WALL: "slate_wall_item",
+	Constants.T_GRANITE_WALL: "granite_wall_item",
+	Constants.T_LIMESTONE_WALL: "limestone_wall_item",
+	Constants.T_MARBLE_WALL: "marble_wall_item",
+	Constants.T_BASALT_WALL: "basalt_wall_item",
+	Constants.T_OBSIDIAN_WALL: "obsidian_wall_item",
+	Constants.T_MUD_WALL: "mud_wall_item",
+	Constants.T_CLAY_WALL: "clay_wall_item",
+	Constants.T_CRACKED_STONE_WALL: "cracked_stone_wall_item",
+	Constants.T_COBBLESTONE_WALL: "cobblestone_wall_item",
+	Constants.T_MOSS_STONE_WALL: "moss_stone_wall_item",
+	Constants.T_AETHER_SOIL_WALL: "aether_soil_wall_item",
+	Constants.T_SKYSTONE_WALL: "skystone_wall_item",
+	Constants.T_SKYSTONE_BRICK_WALL: "skystone_brick_wall_item",
+	Constants.T_STARBRASS_WALL: "starbrass_wall_item",
 }
 
 
```

## STEP 5 — Data: items, recipes, smooth ids, biomes.json

```bash
python3 cline_tasks_biomes/20_data_files/merge_biome_data.py --check   # lists what is missing
python3 cline_tasks_biomes/20_data_files/merge_biome_data.py           # adds it (idempotent)
python3 cline_tasks_biomes/20_data_files/merge_biome_data.py --check   # "0 missing"
```
It appends 28 items to `data/items_catalog.json`, 20 recipes to `data/recipes.json`, ids 97–106 to `data/smooth_rules.json` `constants_tile_ids` (so the smooth renderer uses their existing piece sheets), and copies `data/biomes.json`. Each JSON file is written back with the indent it already uses (2 / 2 / 1), so the diff is only the new entries. Run twice: the second run reports `0 changes`.

## STEP 6 — `scripts/world/gen/worldgen_config.gd`: `GEN_VERSION` 6 and every biome knob

One bump for the whole pack (every world changes). The biome block holds the 14c **and** 14d knobs, so later tasks only read them:

```diff
--- a/scripts/world/gen/worldgen_config.gd
+++ b/scripts/world/gen/worldgen_config.gd
@@ -9,7 +9,7 @@
 
 # Bump whenever any pass's output changes on purpose. It is part of a world's
 # identity (seed + size + GEN_VERSION), so cached worlds regenerate.
-const GEN_VERSION := 5
+const GEN_VERSION := 6
 
 # --- Frame ---
 const HEIGHT := 4000
@@ -259,6 +259,58 @@
 	return SIZES.has(size_name)
 
 
+# --- Biomes (tasks 14c/14d) ---
+# Per-biome numbers (widths, counts, terrain, strata, roots, regions...) live in
+# data/biomes.json, loaded by BiomeData, the same split 14b made for ores
+# (D14b-4). These are the global knobs the biome passes share.
+const BIOMES_PATH := "res://data/biomes.json"
+const BIOME_REF_WIDTH := 13000.0		# biome widths in biomes.json are Medium tiles; scaled by width / this
+const BIOME_SPAWN_HALF := 400			# spawn Verdant covers x -400..399 (800 wide)
+const BIOME_FILLER_MIN := 200			# Verdant fillers between special biomes, Medium tiles (scaled)
+const BIOME_LAYOUT_TRIES := 200			# deterministic shuffles tried per side before taking the best order
+const BIOME_HEIGHT_BLEND := 120			# surface heights ease between two biomes over this many columns
+const BIOME_BORDER_WOBBLE := 24.0		# strata borders: x = border + noise(z) * this (never a straight line)
+const BIOME_BORDER_PERIOD := 70.0		# period (tiles of z) of that wobble
+const BIOME_BLEND := 24				# dithered blend zone, centred on the wobbling border
+const BIOME_CELL := 4					# biome grid cell edge, tiles (WorldGrid.biome_cells)
+const BIOME_NONE := 255				# "no biome here" in the biome grid
+# W4 (worldgen_probe) holds every non-feature column within +-HILL_AMPLITUDE, so
+# a biome whose shape can leave that band (Crags, the Coast) is recorded as a
+# heightmap feature, the way 14a's mountains were.
+const BIOME_FEATURE_SHAPES: Array[String] = ["ridged", "coast"]
+# Valleys (14a) are kept, but only where they fit wholly inside a Verdant span.
+const BIOME_VALLEY_HOST := "verdant"
+# The sea: Coast and Mirefen columns whose surface is below SEA_LEVEL are filled
+# with still water up to SEA_LEVEL by the strata pass (14f adds flowing water).
+# The coast floor stays at or above SURFACE_MIN (sea floor -44, not the design's
+# -70: W3 holds every surface inside SURFACE_MIN..SURFACE_MAX).
+const SEA_FILL_TILE := Constants.T_WATER
+# Underground regions (14d, section 4.1): upper/lower band split and borders.
+const REGION_SPLIT_WOBBLE := 45.0		# band split = layer mid-depth +- this
+const REGION_SPLIT_PERIOD := 300.0
+const REGION_BORDER_WOBBLE := 40.0		# region border x = base + noise(z) * this
+const REGION_BORDER_PERIOD := 90.0
+# Roots (14d, section 3): edge wobble period (tiles of depth).
+const ROOT_WOBBLE_PERIOD := 80.0
+# Set pieces (14d, section 4.4): the host region is pulled this far around an
+# arena (x, z), so a boss always fights in its own biome.
+const SET_PIECE_HALO := Vector2i(120, 40)
+# Pockets (14d, section 4.3): tries per pocket before it is dropped, and how far
+# a pocket keeps from the edges of its layer.
+const POCKET_TRIES := 40
+const POCKET_LAYER_MARGIN := 12
+# Hum Rifts (14d): they start this far below a Well's bottom and the wobble
+# eases in over this many tiles, so a rift leaves the Well straight down.
+const RIFT_START_GAP := 6
+const RIFT_EASE := 150.0
+# Ore bias (14d): extra clusters a biome's ore_bias asks for land within this
+# many tiles (x, z) of the cluster that triggered them.
+const ORE_BIAS_SPREAD := Vector2i(60, 30)
+# Sky islands and space (14c). Z bands come from biomes.json (sky_islands.z,
+# space.z_min); this is only the rock the islands may never overlap.
+const SKY_ISLAND_CLEARANCE := 40		# island bottom at least this far above the highest ground under it
+
+
 # --- Ores, gems and pocket rocks (task 14b) ---
 # Every placement number lives in data/ore_bands.json; these are the global
 # knobs the passes read, plus the paths to the three JSON tables.
```

## STEP 7 — `tests/cave_probe.gd`: the tile-type count

```gdscript
	_assert(TileGenerator.TYPES.size() == 126,
		"126 tile types generated, got %d" % TileGenerator.TYPES.size())
```
(was 96).

## STEP 8 — Import

```bash
godot --headless --path . --import
```

### For reference: the full pass list at the end of the pack (each pass is registered by its own task)

```
reset, biome_layout(01), heightmap(02 extends), layer_lines, biome_grid(06), underground_regions(11), biome_roots(10),
fill_columns, bedrock, topsoil_pockets, ore_bands, gems, cave_plan, set_pieces(13), hum_rifts(14), layer_pockets(12),
small_holes, topsoil_caves, rock_caves, canals, ravines, big_rooms, boss_rooms, wells, entrances, surface_tunnels,
pocket_rocks, biome_strata(03), biome_convert(10), exposed_ore, sky_islands(05), finalize, walls
```

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh tiles_probe cave_probe smooth_probe ui_probe gameplay_probe worldgen_probe
```
tiles 7 / 0, cave 125 / 0, smooth 4981 / 0, ui 27 / 2 (pre-existing), gameplay 82 / 0, worldgen 34 / 0 (W32: GEN_VERSION 6 ≥ 3). Every new id, item, recipe and art file is also checked headlessly by biome_probe B3 / B4 (task 08, same phase); nothing needs clicking in the editor.

## COMMIT

```
Biomes 14c-09: tile ids 97-106 (biome blocks) and 127-146 (20 walls), items, recipes, smooth ids, biome config, GEN_VERSION 6
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
