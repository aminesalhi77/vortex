# Plan: Performance Optimization and Bug Fixes

## Goal
Identify and fix performance bottlenecks and potential bugs in the Vortex codebase to improve frame rates and reduce memory usage.

## High Priority Issues

### 1. WorldRenderer._process() Overhead
**File:** `scripts/world/world_renderer.gd` (lines 439-450)
**Problem:** Calls 6 heavy functions every frame:
- `_poll_edits()` - scans world.edits dictionary
- `_poll_wall_edits()` - scans world.wall_edits dictionary  
- `_stream_blocks()` - builds/evicts block meshes
- `_update_light()` - amortized light sweep (10 frames per rebuild)
- `_update_uniforms()` - shader parameter updates
- `queue_redraw()` - forces full render pass every frame

**Solution:**
- Only call `_stream_blocks()` when chunk version changes (already does via `last_drawn_version`)
- Only call `_update_light()` when light is dirty or region moved
- Only `queue_redraw()` when something actually changed (block mesh, light, view band)
- Add frame-time budget to `_stream_blocks()` (already has PREBUILD_BUDGET_MS = 3ms)

### 2. CharacterRig Armor Visual Updates
**File:** `scripts/entities/character_rig.gd` (lines 463-470)
**Problem:** `set_armor_piece()` calls three expensive operations:
1. `rebuild_palette()` - regenerates 8x32 palette image
2. `_refresh_keys()` - regenerates all 24 layer art keys
3. `apply()` - updates all 24 sprite textures

**Solution:**
- Cache the current armor state and only rebuild what changed
- Separate palette rebuild (rare) from key refresh (common)
- Defer `apply()` to next frame if multiple pieces change at once

### 3. TreeLayer.update() Per-Frame Cost
**File:** `scripts/world/tree_layer.gd` (lines 83-93)
**Problem:** Called every frame from main.gd. Checks chunk version and applies view band to ALL spawned trees.

**Solution:**
- Only run `_spawn_around_player()` on chunk version change (already does)
- Only run `_apply_band()` when band actually changes (already has `_band_dirty` flag)
- Consider using a timer for periodic cleanup instead of every frame

### 4. InventoryUI Always Processing
**File:** `scripts/ui/inventory_ui.gd`
**Problem:** `process_mode = PROCESS_MODE_ALWAYS` (implied by running while paused). Large UI with many controls redraws frequently.

**Solution:**
- Set `process_mode = PROCESS_MODE_WHEN_PAUSED` explicitly if needed, or `PROCESS_MODE_INHERIT`
- Only update crafting recipes when stations change
- Cache tooltip calculations

### 5. MiningController.update() Per-Frame Reach Checks
**File:** `scripts/entities/mining_controller.gd` (lines 78-100)
**Problem:** Called every frame from main.gd._process(). Does reach validation, hardness lookup, progress calculation.

**Solution:**
- Only run when mouse button is held or cell changed
- Cache tool properties instead of looking up every frame

## Medium Priority Issues

### 6. Player Biome Check Every Physics Frame
**File:** `scripts/entities/player.gd` (lines 306-309)
**Problem:** `_get_biome_name()` called every physics frame, uses `world.biome_id_at()`.

**Solution:**
- Cache biome and only recompute when player moves significantly (e.g., > 8 tiles)
- Or use a timer (0.5s interval)

### 7. EnemySpawner Runs Every Frame
**File:** `scripts/combat/enemy_spawner.gd` (line 98)
**Problem:** `_process(delta)` runs every frame but only spawns every `interval` seconds (3.5s).

**Solution:**
- Use a Timer node instead of accumulating delta in _process

### 8. ChunkManager.update() Every Frame
**File:** `scripts/core/main.gd` (line 158), `scripts/world/chunk_manager.gd` (line 33)
**Problem:** Called every frame but early-exits if chunk unchanged.

**Solution:**
- Only call when player tile position changes (already checks chunk + z_bucket)
- Could move to a 0.1s timer

### 9. Light System queue_redraw() Every Frame
**File:** `scripts/world/world_renderer.gd` (line 450)
**Problem:** Forces full render pass every frame even when nothing changed.

**Solution:**
- Track what changed (blocks, light, band) and only redraw when needed
- Add `needs_redraw` flag that's set by invalidation functions

## Potential Bugs

### A. Tree Layer Memory Leak
**File:** `scripts/world/tree_layer.gd`
**Problem:** `spawned_support_z`, `spawned_kind`, `spawned_height` dictionaries never cleaned up when chunks unload. Only `spawned` is cleared in `_despawn_far_trees()`.

**Fix:** Clean up all four dictionaries in `_despawn_far_trees()`.

### B. Light Map Rebuild on Far Edits
**File:** `scripts/world/world_renderer.gd` (line 1168)
**Problem:** Any tile edit anywhere triggers `_light_dirty = true`, causing full light rebuild.

**Fix:** Only dirty light map if edit is within `LIGHT_MARGIN` of current light region.

### C. Armor Visual Missing Asset Fallback
**File:** `scripts/entities/character_rig.gd` (lines 1222-1235)
**Problem:** Falls back to `male_average` but doesn't handle missing helmet types.

**Fix:** Add proper fallback chain for all armor piece types.

### D. Memory Leaks (RID/ObjectDB Warnings)
**Observed in:** Test output shows "126 RIDs of type CanvasItem leaked", "186 ObjectDB instances leaked"
**Likely causes:**
- Particles not freed (ParticleBurst)
- Dynamically created nodes not queue_freed
- ShaderMaterials not freed

**Fix:** Audit ParticleBurst, WeaponFX, dropped items for proper cleanup.

## Validation Plan

1. **Profile before/after:** Use Godot's built-in profiler (Debug > Profiler) to measure frame time
2. **Run perf_walk test:** `godot --headless --script tests/perf_walk.gd`
3. **Check for leaks:** Run tests with `--verbose` to see leaked objects
4. **Monitor frame time:** Add debug overlay showing frame_ms, light_frame_ms, blocks_built

## Implementation Order

1. Fix TreeLayer memory leak (quick, high impact)
2. Optimize WorldRenderer._process() redraw logic
3. Optimize CharacterRig armor updates
4. Fix EnemySpawner to use Timer
5. Cache Player biome checks
6. Audit memory leaks in ParticleBurst/WeaponFX
7. Fix Light map rebuild on far edits
8. Optimize InventoryUI process mode

## Rollback Plan
Each fix is isolated to a single file. If issues arise, revert the specific file.