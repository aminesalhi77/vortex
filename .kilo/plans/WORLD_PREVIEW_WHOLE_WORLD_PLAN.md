# Plan: Show Whole World in Map Preview

**Project:** `/home/cheester/Projects/vortex`
**Plan file:** `.kilo/plans/WORLD_PREVIEW_WHOLE_WORLD_PLAN.md`

## Problem

The world creation screen (`scripts/ui/world_create.gd`) shows a tiny (256x128 px), fake noise-based cross-section preview instead of the actual generated world. The `WorldPregen` system (`scripts/world/gen/world_pregen.gd`) already generates a real whole-world preview image via `WorldgenDebug.preview()` on a background thread and emits `preview_ready`, but `world_create.gd` never connects to it — it uses its own `_make_preview_image()` FastNoiseLite fake instead.

## Goal

The map preview on the world creation screen should show the **entire world width** at a readable resolution, using real generated world data (surface, caves, layers, spawn marker), not a tiny fake noise cross-section.

## Design Decisions

1. **Use `WorldPregen` for real previews.** `GameSession.pregen.request(seed, size)` generates the full WorldGrid on `WorkerThreadPool`, renders via `WorldgenDebug.preview(grid, 560)`, and emits `preview_ready(image, seed_value, size_name)`. Connect this signal in `world_create.gd`.

2. **Keep instant fake preview as fallback.** `_make_preview_image()` runs instantly and shows something immediately while the real pregen is computing in the background. Replace the texture with the real one when `preview_ready` fires.

3. **Show pregen progress.** The existing `_preview_bar` ProgressBar in the preview column currently does nothing (hidden in `_process`). Wire it to `GameSession.pregen.progress()` while pregen is running, showing pass status text in `_preview_status`.

4. **Scale the preview image for display.** `WorldgenDebug.preview()` returns an image 560px wide (scale = grid.width / 560). For Small (9000 tiles) that's ~16 tiles per pixel — readable enough to see biomes, caves, and surface shape. Display it at `PREVIEW_SIZE` (560x250) in the UI via `TextureRect.STRETCH_SCALE` (already set).

5. **Re-request on seed/size change.** `_schedule_preview()` already triggers on seed text change. Add it to size/difficulty handlers too (size changes the world width, so a new pregen is needed).

6. **Guard against stale results.** `preview_ready` carries `seed_value` and `size_name`; only apply the image if they match the current `_effective_seed_text()` and `_size`.

## Files to Modify

- `scripts/ui/world_create.gd` — main changes:
  - `_ready()`: connect `GameSession.pregen.preview_ready` to `_on_preview_ready()`
  - `_request_preview()`: call `GameSession.pregen.request(seed, size)`; show instant fake preview immediately; show progress bar
  - New `_on_preview_ready(image, seed_value, size_name)`: apply real preview image when keys match
  - `_process(delta)`: poll `GameSession.pregen.progress()` and `is_busy()` to drive the progress bar and status text
  - `_on_size_pressed()` / `_on_difficulty_pressed()`: call `_schedule_preview()` (size already does; add difficulty for consistency though size is what matters)
  - Clean up the now-redundant fake-only logic where appropriate but keep it as fallback

## Validation

- Import check passes (`godot --headless --import`): no Parse/Script/Compile errors
- Game boots to main menu without errors
- On world creation screen, preview shows a full-width world map (not a tiny 256px slice)
- Changing seed updates the preview (instant fake first, then real)
- Changing world size updates the preview (different width)
- Spawn marker (yellow post) appears at center surface
- Progress bar advances while real pregen computes

## Out of Scope

- Changing the actual world generation pipeline or tile data
- Saving/exporting the preview image
- Interactive preview (zoom/pan)
