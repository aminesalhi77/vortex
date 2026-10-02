# Vortex — Cline task pack

This folder holds tested fixes and ready-to-paste tasks for Cline. Do the tasks **in order, one per Cline chat**.

## Setup (once)

1. Copy this whole `cline_tasks` folder into your project root, next to `project.godot`:
   ```
   vortex/
   ├── project.godot
   ├── cline_tasks/      <- here
   ├── scripts/
   └── ...
   ```
   The empty `.gdignore` file inside it stops Godot from loading the scripts in here (otherwise you would get "class_name already declared" errors).
2. **Back up your project first.** Use a git commit or a copy of the folder, so you can undo anything.

## ⭐ Start here: MASTER_PROMPT.md
`MASTER_PROMPT.md` has the exact prompts to paste into Cline: a one-time setup check, the prompt for every task, and a visual check. `reference/` holds the screenshots your game should match after task 02c; `tools/screenshots.gd` takes the same 7 shots of your game so you can compare.

## How to run a task

1. Open a **new** Cline chat (a fresh chat costs less and gets confused less).
2. Type: `Do the task in cline_tasks/tasks/01_apply_performance_fix.md. This is an instruction, not a question: go.`
3. Let it finish. It runs the tests itself and must show the expected results listed under "Done when".
4. Play the game for 2 minutes (F5) and check the thing the task changed.
5. Commit (or copy the folder), then start the next task in a new chat.

If a task fails or Cline starts changing files the task doesn't list, stop it, undo (git checkout or your copy), and run the task again in a new chat.

## The tasks

| # | Task | Code already written & tested? |
|---|---|---|
| 01 | Fix the walking stutter (performance) | ✅ yes — apply patch |
| 02 | Gameplay fixes: choppable trees, tool tiers, real block placing, menu seed, more ore | ✅ yes — apply patch |
| 02b | **415 item icons + "Deep Well" UI** (inventory, hotbar, crafting, menus, tooltips, held item) | ✅ yes — apply patch |
| 02c | **121 blocks (16×16, 3 variants each)** for sky, surface and every underground layer; all 29 current tile types switch to the new art | ✅ yes — apply patch |
| 03 | Clean up the project (junk files, empty scripts, wrong docs) | Cline does it (simple) |
| 04 | Building blocks: make planks and stone bricks placeable, use dark stone | Cline writes it |
| 05 | Health, damage and death | Cline writes it |
| 06 | First enemy | Cline writes it |
| 07 | Save and load | Cline writes it |
| 08 | (Later) Make the world truly 2D | Plan only — don't run yet |
| 09 | Autotiling (Terraria edges) + every layer uses its own blocks in world generation | Cline writes it (3 parts). **Skip Part B: task 13 replaces it.** |
| 13 | **Smooth blocks**: touching blocks draw as one shape (rounded corners, steps become slopes, ragged borders between materials). Drawing only. | ✅ yes — apply patch (run after the combat pack) |

## What tasks 01 and 02 change (measured on your project with Godot 4.7.2)

| | Before | After |
|---|---|---|
| Average frame while walking | 48.6 ms | 6.9 ms |
| 99% of frames under | 133 ms | 7.5 ms |
| Copper / iron / gold tiles per 1,000 columns | 63 / 66 / 45 | 445 / 464 / 242 |
| Can you get wood? | No — trees can't be chopped | Yes — hold left-click on a tree |
| Do tools matter? | No | Pickaxe tier gates ores, and tools mine faster |
| Placing blocks | Free, any range, even inside the player | Uses the hotbar item, needs reach, can't float or go inside the player |
| Seed from the world-create menu | Ignored | Used |

Tests after all three patches: `cave_probe` 161/161, `gameplay_probe` 19/19, `ui_probe` 26/26, `perf_walk` PASS.

## Items and UI (task 02b)
- **415 items**, 32×32 pixel art: 9 material tiers (Wood → Copper → Iron → Gold → Crystal → Sporesteel → Obsidian → Emberite → Vortexium), each with tools, weapons and an armor set. Also ores, bars, gems, rings, amulets, potions, food, blocks, furniture, lore items, pet eggs and mount items. See `catalog_poster.png`.
- `data/items_catalog.json` has every item's name, stats and lore line. The game loads it next to `items.json`, so the items exist with icons and tooltips. Recipes and drops for the new items are yours to add later.
- `art_tools/` has the generator, so new items match the style.

## Blocks (task 02c)
- **121 blocks** at 16×16 (your game's tile size), 3 variants each, all seamless. See `block_art/blocks_poster_16.png`.
- `block_art/hd_32x32/` has the same blocks at 32×32: use them as item icons for blocks, or for a future zoomed-in mode.
- `data/blocks_catalog.json` has every block's layer, hardness, tier, merge family, light and drop. Task 09 uses it to put the blocks into each layer and add Terraria-style edges.

## Smooth blocks (task 13)
- Blocks keep their art and stay full squares for gameplay. Only the drawing changes, so a group of touching blocks reads as one shape. See `smooth_blocks/targets/` for before/after pictures, including two screenshots of the game itself.
- `smooth_blocks/smooth_ref.py` is the definition in code. It bakes the piece sheets (`assets/tiles/smooth/`) and the test cases.
- `tests/smooth_probe.gd` checks the game's decisions against the reference cell by cell: 4,975 cells.
- To turn it off: `SMOOTH_BLOCKS := false` in `scripts/world/world_renderer.gd`.

## Developer mode

In `scripts/main.gd`, `const CREATIVE_MODE := false`. Set it to `true` to get the old free-building mode back (the [R] tile palette, no reach limit) while you test things.
