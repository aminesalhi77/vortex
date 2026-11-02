# Plan: Smooth single-block breaking in WorldRenderer

## Current state

Core fix is implemented in `scripts/world/world_renderer.gd`:
- `notify_tile_edited()` writes the edited cell into the block's tile buffer in place, then synchronously rebuilds the edited block + 8 neighbours via `_rebuild_block()`/`_rebuild_around()` instead of erasing them.
- `_poll_edits()` and `_poll_wall_edits()` use `_rebuild_around()` instead of `_invalidate_around()`.
- `_invalidate_around()` removed.

Verified: compiles cleanly; `tests/smooth_probe.gd` passes (PASS=4981 FAIL=0); `tests/lighting_probe.gd` runs (3 pre-existing failures unrelated to block breaking).

## Remaining issue

User reports blocks still disappear "less than before." Two likely causes:

1. **No immediate redraw**: `notify_tile_edited()` updates meshes but doesn't call `queue_redraw()`. The screen waits up to 50ms for the throttled `_draw()` in `_process()`, making the edit appear delayed.
2. **`_poll_edits()` rebuilds with stale tile buffers**: edits made outside `notify_tile_edited()` (direct `world.set_tile`, etc.) rebuild cached blocks using potentially stale `_tile_blocks` data, because `_poll_edits()` doesn't refresh the buffer before `_rebuild_around()`.

## Changes needed

File: `scripts/world/world_renderer.gd`

1. **Add `queue_redraw()` at end of `notify_tile_edited()`** — forces an immediate screen redraw after a tile edit so the player sees the change on the next frame instead of waiting for the 20Hz throttle.

2. **Extract tile-buffer update into helper `_apply_edit_to_buffer(cell: Vector3i)`** — writes `world.get_tile(cell.x, 0, cell.z)` into the owning block's `_tile_blocks` buffer at the correct ring offset. No-op if block not cached.

3. **Call `_apply_edit_to_buffer(key)` in `_poll_edits()` before `_rebuild_around()`** — ensures cached blocks rebuilt by the edit poll use current tile data.

## Verification

- `tests/smooth_probe.gd` — must pass (PASS=FAIL=0).
- Manual play test: break blocks at block borders and interiors, various materials; confirm only the broken cell disappears immediately, neighbours update masks without holes, no lingering missing blocks.
- Rapid mining test: hold left-click to break multiple blocks quickly; confirm no visible holes or hitches.

## Rollback

Revert `notify_tile_edited`, `_poll_edits`, `_poll_wall_edits` to previous erase-based behaviour; remove `_rebuild_block`, `_rebuild_around`, `_apply_edit_to_buffer`.
