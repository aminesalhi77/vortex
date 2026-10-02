> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 04 — Building blocks: placeable planks and stone bricks, and a use for dark stone

**This is an instruction to act, not a question.** First write a short plan (files + what changes in each), show it, then do it without waiting.

## Why
- Crafted blocks (`planks`, `stone_brick`) are items with no tile, so they can't be placed. Building, half of the game, doesn't work.
- `dark_stone` and `deep_stone` make up about 72% of the underground, but no recipe uses them, so mining gives useless items.

## Goal
1. Add two new tiles, `T_PLANKS` and `T_STONE_BRICK`, that can be placed, mined and rendered.
2. Recipes that turn dark stone and deep stone into useful things.

## Read first
`.clinerules`, `docs/skills/sandbox-gameplay-systems.md`, `scripts/core/constants.gd`, `scripts/world/tile_generator.gd`, `scripts/items/item_registry.gd`, `data/recipes.json`.

## Steps
1. **Constants** (`constants.gd`): add `const T_PLANKS := 29` and `const T_STONE_BRICK := 30` (as applied: torch = 29, planks = 30, stone brick = 31) after the last tile id. Then add to each table:
   - `PALETTES`: planks are warm light brown (top `#a9752f`, side darker); stone brick is grey (top `#9a9aa4`, side darker).
   - `HARDNESS`: planks 0.5 (axe kind), stone brick 1.0.
   - `tile_name()`: "Planks" and "Stone Brick".
   - `tool_kind_for()`: planks → "axe".
   - Check every other table that lists tile ids and add the new tiles where it makes sense. Search for `T_WOOD` to find them all.
2. **TileGenerator** (`tile_generator.gd`):
   - Add both to `TYPES`.
   - Add procedural art. Planks: horizontal boards with 1 px dark seams every 4 px and a few nail dots. Stone brick: a brick pattern with offset rows and mortar lines. Follow the style of the existing procedural tiles in that file: same outline colour, 4–6 hues, no gradients.
   - Add `IMAGE_TILES` entries `planks_16x16.png` and `stone_brick_16x16.png`, so the user can drop in hand-drawn art later (the procedural art is the fallback when the PNG is missing).
   - `MERGE_FAMILY`: leave both out, so each joins only to itself.
3. **WorldRenderer**: replace `const TILE_COUNT := 29` with a value derived from `TileGenerator.TYPES.size()`, so adding tiles never needs this edit again. Keep the atlas layout logic unchanged.
4. **ItemRegistry**: add `T_PLANKS: "planks"` and `T_STONE_BRICK: "stone_brick"` to `TILE_ITEMS`. Placing then works through `tile_for_item` automatically.
5. **Recipes** (`data/recipes.json`), data only:
   - `stone_brick_from_dark_stone`: 1 dark_stone → 4 stone_brick, station `hand`.
   - `stone_brick_from_deep_stone`: 1 deep_stone → 4 stone_brick, station `workbench`.
   - `furnace_from_dark_stone`: 12 dark_stone → 1 furnace, station `workbench`.

   First check that the recipe registry and crafting UI allow two recipes with the same output (ids differ). If they don't, report it and ask.
6. **Tests**:
   - `tests/cave_probe.gd` asserts "29 tile types". Change it to 31.
   - In `tests/gameplay_probe.gd`, add checks: placing `planks` from the hotbar creates `T_PLANKS`; mining `T_STONE_BRICK` drops `stone_brick`; recipe `stone_brick_from_dark_stone` exists and is craftable with 1 dark_stone in the inventory (use `RecipeRegistry.can_craft`).

## Rules
- Tile ids are appended, never renumbered. Saves will depend on them later.
- Don't touch world generation: the new tiles only come from the player.

## Done when
- cave_probe `PASS=161 FAIL=0`, gameplay_probe all pass (19 + your new checks), perf_walk `PERF PASS`, boot without `SCRIPT ERROR`.
- Manual check (tell the user): chop a tree → planks → place a plank wall; mine dark stone → craft stone bricks → place them. Both tiles look distinct and join to their own kind without seams.

## Commit message
`feat: placeable planks and stone bricks, dark stone recipes`
