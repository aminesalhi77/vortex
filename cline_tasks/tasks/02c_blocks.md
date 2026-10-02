> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 02c — The Vortex block set (121 blocks, 16×16)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01, 02 and 02b must already be applied.

## Why
The world tiles were a mix of a few hand-made PNGs and procedural art. This patch adds a full block set:
- **121 blocks**, 16×16, 3 variants each (363 PNGs) in `assets/tiles/vortex/`.
- Blocks cover sky islands, surface, stonebeds, deep stone, Crystal Caverns, Fungal Deeps, Ash Halls, the Mouth, ores and building blocks.
- They are seamless, so each block tiles with itself and its own variants.
- `data/blocks_catalog.json` lists every block: id, display name, layer, hardness, pickaxe tier, merge family, light colour, solid/transparent, drop item, and its file names.

The old hand-made tiles in `assets/tiles/custom/` are **not touched**.

## What the patch changes
- `scripts/world/tile_generator.gd`:
  - `CUSTOM_TILE_DIR` now points to `res://assets/tiles/vortex/`.
  - `IMAGE_TILES` maps **all 29** existing tile types to new art. Before, only 12 had PNGs. Exposed ores get their own brighter files.
  - New `_image_variant()`: variant `v` loads `<name>_16x16_v1.png` / `_v2.png` if present, otherwise the main file.
  - New `is_image_tile()`.
- `scripts/world/world_renderer.gd`: `merge_edges()` (the 4 px border smear made for the old procedural tiles) is skipped for PNG tiles, so the art is drawn untouched.
- New test `tests/tiles_probe.gd` (7 checks).

## Steps
1. `git apply --check cline_tasks/patches/02c_blocks.patch`
2. If OK: `git apply cline_tasks/patches/02c_blocks.patch`
3. If the check FAILS, do NOT hand-merge. Copy everything under `cline_tasks/files/step2c/` over the project, then tell the user.
4. `godot --headless --import`
5. Run the tests below.

## Rules
- Don't edit the PNGs by hand. Regenerate them with `cline_tasks/art_tools/` (`python3 build_all.py out`).
- To go back to the old hand-made tiles, set `CUSTOM_TILE_DIR` back to `res://assets/tiles/custom/`.

## Done when
- `tests/tiles_probe.gd` → `PASS=7 FAIL=0`
- `cave_probe` 161/161, `gameplay_probe` 19/19, `ui_probe` 26/26, `perf_walk` PASS
- Booting `main.tscn` for 400 frames → no `SCRIPT ERROR`

## Commit message
`art: Vortex block set (121 blocks x 3 variants, 16x16), all 29 tile types on PNG art`
