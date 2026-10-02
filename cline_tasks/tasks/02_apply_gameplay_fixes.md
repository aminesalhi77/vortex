> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 02 — Apply the gameplay fixes

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 01 must already be applied.

## Why
In survival play the core loop was broken:
- Trees were decoration only, so there was no way to get wood, and therefore no planks, workbench or wooden tools.
- Tools did nothing.
- Placing blocks was free, had no range limit, and could put a block inside the player.
- The seed chosen in the world-create menu was ignored (`WORLD_SEED` was hard-coded).
- Ore veins were 3D blobs, but the 2D view only shows the y = 0 slice, so the player saw about 63 copper tiles per 1,000 columns.
- The player's head was never pushed out of a ceiling (the `elif was_falling` branch is never true while rising).
- Zoom wrote `settings.json` to disk on every mouse-wheel notch.

The fix is already written and tested. Apply it exactly.

## What the patch does
- **Trees** (`tree_layer.gd`, `mining_controller.gd`, `main.gd`): hold left-click on a tree to chop it (2.0 s by hand, divided by the axe's power). It drops wood (2–6), mushrooms or crystal shards. Felled trees are stored in `WorldData.felled_trees` so they don't grow back.
- **Tools** (`item_def.gd`, `items.json`, `constants.gd`, `mining_controller.gd`): items have `tool_kind`, `tool_power`, `tool_tier` and `damage`. Break time = hardness / power when the tool kind matches the tile (`Constants.tool_kind_for`). `Constants.MIN_TIER` gates ores: copper and iron need tier 1 (wood), gold tier 2, crystal tier 3, obsidian tier 4. The cursor turns red and the HUD says "Needs a Copper pickaxe".
- **Placing** (`main.gd`, `item_registry.gd`): right-click places the block in the selected hotbar slot and removes one from the inventory (`ItemRegistry.tile_for_item`). It must be within reach, in an empty cell, not inside the player, and touching an existing block. `const CREATIVE_MODE := false` keeps the old free-build mode for testing.
- **Seed** (`main.gd`): uses `GameSession.seed_value()` when the world-create menu was used, and `DEFAULT_SEED` otherwise.
- **Ore** (`world_data.gd`, `constants.gd`, `tests/cave_probe.gd`): veins are flat in the x/z plane of each slice. `ORE_BANDS` is retuned and `ORE_VEIN_MAX_SIZE` is 9. The ore flood-fill test is now 2D.
- **Bugs** (`player.gd`, `input_bindings.gd`): ceiling snap fixed; zoom is saved 0.5 s after the wheel stops (`InputBindings.set_setting_deferred`).
- **New test** `tests/gameplay_probe.gd`: 19 checks of the rules above, run on the real `main.tscn`.

## Steps
1. `git apply --check cline_tasks/patches/02_gameplay.patch`
2. If OK: `git apply cline_tasks/patches/02_gameplay.patch`
3. If the check FAILS, do NOT hand-merge. Copy every file under `cline_tasks/files/step2/` over the same path in the project (12 files), then tell the user you used the copy method.
4. `godot --headless --import`
5. Run the tests below.

## Rules
- Touch only the files in the patch.
- Do not change the numbers (tiers, powers, ore bands). Balancing is the user's decision.
- If a test fails, show the output and stop.

## Done when
- `godot --headless -s res://tests/cave_probe.gd` → `PASS=161 FAIL=0`
- `godot --headless -s res://tests/gameplay_probe.gd` → `PASS=19 FAIL=0`
- `godot --headless -s res://tests/perf_walk.gd` → `PERF PASS`
- Booting `main.tscn` for 400 frames → no `SCRIPT ERROR`

Then tell the user to press F5 and try this:
1. Chop a tree.
2. Craft planks, then a workbench, then a wooden pickaxe.
3. Mine copper.
4. Place dirt from the hotbar, and check it won't go inside the player or float in mid-air.

## Commit message
`gameplay: choppable trees, tool tiers, hotbar placing, menu seed, flat ore veins`
