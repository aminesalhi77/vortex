---
name: vortex-tiles-and-saves
description: >
  Vortex tile ids, the single tile/wall edit API, the save layout (world.json + edits.bin) and
  recipe/item data files. Use when adding tiles or items, touching save/load, migrating save data,
  or fixing crafting sources in Vortex.
---

# Tiles, edits, saves and crafting data in Vortex

## Tile ids
- Ids are saved as plain int16 numbers in `edits.bin`. **Never renumber, never reuse, never
  reorder.** A new tile takes the next free id; read the current max in
  `scripts/core/constants.gd` (it is far above the "32" written in `.clinerules`, which is stale).
- Removing a tile: keep the id reserved and map it to a harmless tile on load, never delete it.

## Edits
- Tiles: `WorldData.dig()` / `WorldData.place()` only; they emit `tile_changed`, the renderer
  listens. Loading uses `WorldData.load_edits()`, never a dig/place loop.
- Walls: same idea through the wall API (`wall_changed`, `wall_edits`). Check that walls are saved
  (HANDOFF P6 says they were not).

## Save layout (`scripts/core/save_manager.gd`)
- `user://saves/<folder>/world.json` (metadata, player, inventory, renown) and `edits.bin`
  ("VXED" + uint32 version + uint32 count, then int32 x, int32 y, int16 z, int16 tile_id).
- `FORMAT_VERSION` / `EDITS_VERSION`: bump when the layout changes. A newer save refuses to load;
  an older one must still load, so write a migration, never a breaking change.
- Writes go to `.tmp` then rename. Add a `.bak` of the previous file and fall back to it on a
  failed load (gamedev skill `save-systems`, pattern 2). On Windows the rename deletes the target
  first, so a crash there can lose both files without the `.bak`.
- Everything belonging to one world lives in its save folder (boss kills, day, clock), not in a
  file keyed by seed. Moving data needs a one-time migration that reads the old file if present.
- Test: `godot --headless --path . -s res://tests/save_probe.gd`; add a round-trip check for
  every new field.

## Crafting data
- `data/recipes*.json` loaded by `RecipeRegistry`; `data/items*.json` / `items_catalog.json`.
- After any data change, check every item has a source (recipe, drop, shop, world) and every
  recipe input is obtainable. Write that check as a probe, so it keeps passing.
