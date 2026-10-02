# Task 09 — Autotiling + every layer gets its own blocks

**This is an instruction to act, not a question.** It's a big task, so do it in **3 parts, one Cline chat each**. For each part, write a short plan, show it, then do it. Task 02c must be done.

Read first: `.clinerules`, `docs/skills/tile-rendering-lighting.md`, `docs/skills/sandbox_worldgen.md`, `data/blocks_catalog.json`, `scripts/world/tile_generator.gd`, `scripts/world/world_renderer.gd`, `scripts/world/world_data.gd`.

---

## Part A — Register all 121 blocks as tiles
Today the engine knows 32 tile ids (`Constants.T_*`, 0..31: 29 terrain types, the torch, planks and stone brick). `data/blocks_catalog.json` has 121 blocks; the 29 existing ones are marked with `"existing": "T_..."`.

1. Add a tile constant for every block without `existing`. **Append ids from 32 upward, in catalog order; never renumber.** Ids in use today: 0–28 terrain, 29 `T_TORCH` (a placeable prop, not in `TileGenerator.TYPES`), 30 `T_PLANKS`, 31 `T_STONE_BRICK`. Saves will store these numbers. The catalog's `planks` and `stone_brick` blocks have no `existing` field: map them to 30 and 31 instead of adding new ids. The torch is not in the catalog; leave it as it is.
2. Generate these tables from the catalog instead of typing 121 entries by hand: tile id ↔ block id, `IMAGE_TILES` (file16), `HARDNESS` (hardness; `-1` = unbreakable), `MIN_TIER` (tier), `is_solid` (solid), the light colour, and the drop item (drop).
   - Recommended: a small `scripts/world/block_registry.gd` that loads the catalog once at startup.
   - Keep `Constants.T_*` for the ids the code already uses.
   - `TileGenerator.TYPES` and `WorldRenderer.TILE_COUNT` must cover all blocks. `TILE_COUNT` should already be derived from `TYPES`.
   - The atlas grows to 121 × 48 cells. Check that it stays under 4096×4096 px (it is 32 cells wide); if not, widen `ATLAS_COLS`.
3. Make every block placeable and minable:
   - `ItemRegistry.TILE_ITEMS` gets block id → item id for each block.
   - Each block that drops itself needs an item. Add the missing ones to `data/items_catalog.json`. Use the block's `_16x16.png` scaled ×2 as the icon until art is made: copy `cline_tasks/block_art/hd_32x32/<id>_32x32.png` to `assets/items/<id>.png`. It's already 32×32.
4. Tests:
   - Update `cave_probe`'s "31 tile types generated" check (`TileGenerator.TYPES.size() == 31` today) to the new count.
   - Add to `tiles_probe`: every catalog block has a tile id, art, hardness and a drop item that exists.

## Part B — Terraria-style autotiling (edge framing)
Today blocks join with no border. Make exposed edges look like Terraria: a dark outline, a lit rim on top, a shaded rim at the bottom, and rounded corners. The engine already computes a 4-bit mask per tile (`MASK_N/E/S/W` = that side touches a block of the same merge family).

**The reference implementation** is `frame()` in `cline_tasks/art_tools/tiler.py` (Python). Port it to GDScript as `TileGenerator.frame_edges(img: Image, mask: int, kind: String)` and call it in `WorldRenderer._build_atlas()` for image tiles, where `merge_edges` was skipped. For each side that is **not** connected:
- the outermost pixel row/column becomes the outline colour: the darkest pixel of the tile blended 55% with `#1a1a2e`;
- the next row/column inward: top side +65% toward the tile's lightest colour; bottom side +45% toward its second-darkest; left side lighter, right side darker;
- a corner where two open sides meet: clear the corner pixel (transparent) and make the two pixels next to it outline colour, which rounds the corner;
- `kind == "soft"` (dirt, sand, snow, mud, clay, ash, leaves, cloud): about 28% of the outline pixels along an open side are pushed in by one pixel, so soft blocks get a bumpy silhouette;
- `kind == "liquid"` (water, lava): no outline; only a 1 px highlight on an open top;
- glass: outline only, keep alpha.

Merge families come from the catalog's `family` field: blocks with the same family join seamlessly. For example, grass + dirt are `soil`, and all stone-hosted ores are `stone`. Replace `TileGenerator.MERGE_FAMILY` with the catalog value.

Tests: the atlas cell for (stone, mask 0) has a transparent corner pixel; (stone, mask 15) is identical to the source image; (water, mask 0) has no outline.

## Part C — World generation per layer
Use the blocks in the right layers. Depth = `surface_z - z` (tiles below the local surface). Blend every layer boundary with noise (±8 tiles) so layers don't end in a straight line.

| Layer | Depth / place | Base block | Also place |
|---|---|---|---|
| **Sky islands** | z 960–1010, rare (about 1 island per 300 columns), floating | skystone | aether_soil + aether_grass on top, cloud and rain_cloud around the edges; rare small ruin of skystone_brick + starbrass_plate + sunglass with a chest |
| **Surface – Verdant** | biome 0/1 | grass over dirt | flower_grass patches, trees (wood + leaves), autumn_leaves in some forests |
| **Surface – Forest (cold)** | biome 1 when cold | grass over dirt | pine trees (wood + pine_leaves) |
| **Surface – Desert** | biome 2 | sand, dune_sand | sandstone and hardened_sand 4–12 tiles under the sand, cactus columns on top |
| **Surface – Tundra** | biome 3 | snow | ice patches, ice_stone instead of stone in the top 20 tiles |
| **Surface – Swamp** | humid + low | swamp_grass over mud | clay pockets, water pools |
| **Mountains** | surf ≥ 925 | rock | snow above 930 (as now) |
| **Topsoil** | 0–10 | dirt | clay and gravel pockets, coal_ore, copper_ore |
| **Stonebeds** | 10–60 | stone | cracked_stone, moss_stone on cave ceilings, cave_gravel on cave floors, slate / limestone / granite / marble pockets, iron_ore, silver_ore |
| **Crystal Caverns** | 60–200 | crystal_rock | crystal_formation and amethyst_cluster on cave walls, glowing_quartz, rare geode, gold_ore, crystal_ore, diamond_ore |
| **Fungal Deeps** | 200–500 | fungal_rock | spore_soil cave floors with mycelium on top, giant mushrooms (fungal_stem + fungal_cap), spore_block, glow_mushroom, sporesteel_ore |
| **Ash Halls** | 500–900 | basalt | ash floors, ash_stone, magma_rock around lava lakes, obsidian, charred_wood, obsidian_ore, emberite_ore |
| **The Mouth** | 900+ | voidstone | void_crystal, impossible_geometry (rare), well_stone in the final chamber, vortexium_ore |
| **Transitions** | between layers | dark_stone / deep_stone | |
| **Bottom** | z < 4 | bedrock (as now) | |

Rules:
- World gen stays a pure function of (seed, x, z). No `randf()`. Use `_hash` with a new salt per feature.
- Ore bands: update `Constants.ORE_BANDS` with the new ores and their layer. Keep veins flat (task 02 made them per-slice).
- Performance: `get_tile` is cached (task 01), but the first generation of a column must stay under ~40 µs per tile on average. `perf_walk` must still PASS.
- Update `cave_probe` for the new tile mix. Keep its invariants (bedrock, no ore above its band, entrances, chambers). Add a check that each layer's base block makes up more than 50% of solid tiles in its depth band.

## Done when (after Part C)
- All suites pass, including `perf_walk` and `tiles_probe`.
- Show the user screenshots, or have them press F5: digging straight down passes through visibly different layers (stone → blue crystal rock → purple fungal → black basalt with lava → violet voidstone).

## Commit messages
`blocks: register 121 blocks as tiles from blocks_catalog.json` · `render: Terraria-style edge framing for image tiles` · `worldgen: layer-specific blocks, sky islands, surface biomes`
