# Kilo Plan — Smooth Lighting, Storage UI, and World Save/Load Feel

**Repo:** /home/cheester/Projects/vortex
**Mode:** PLAN MODE (an implementation attempt introduced two parse errors that must be fixed first; source changes are partially applied but do not compile)

## Current Blockers (must fix before anything else)

1. `main.gd:1187` — Wrong indentation on `var cell: Vector3i = hover_cell` — it is indented further than the preceding `var world_pos:` line, causing "Expected statement, found Indent". Must align with line 1186.
2. `storage_ui.gd:139` — `contents.erase_at(slot.index)` — Godot 4.x Array has no `erase_at()`. Must use `contents.remove_at(slot.index)`.
3. `storage_ui.gd:175` — `return stack if stack["count"] > 0 else nil` — `nil` is not a GDScript keyword. Must use `null`.
4. `main.gd:36` — Duplicate `const ZOOM_REDRAW_DELAY` — verify only one declaration exists (prior fix may not have persisted).
5. `storage_ui.gd:166` — `def != null ? int(def.stack_size) : 999` — GDScript does not support `?` ternary. Must use `int(def.stack_size) if def != null else 999`.

## Goal
Five player-facing improvements:
1. Torches, lava, and other light emitters cast smooth light (not squared/blocky).
2. Darkness transitions smoothly (no visible per-tile squared shadows).
3. Opening a chest/openable shows a storage UI instead of spawning loot on the ground.
4. World save/load and rendering feel smooth (not like regenerating a new world each time).

---

## Findings (from read-only inspection)

### 1 & 2 — Smooth lighting & smooth darkness
- `TileGenerator.EMISSION` (`scripts/world/tile_generator.gd:23-51`) already registers light emitters: T_TORCH (radius 8, strength 1.0), T_LAVA (radius 6, strength 0.9), T_GLOW_MUSHROOM, T_CRYSTAL_FORMATION, and many ores/blocks.
- `world_renderer.gd` builds a per-tile light grid via `_seed_region()` + `_sweep_forward()`/`_sweep_backward()` propagation (`light_work` buffer), uploaded to `light_tex`.
- The fragment shader (`TILE_SHADER_CODE`, `world_renderer.gd:326-373`) samples `light_tex` with `filter_nearest, repeat_disable` (line 334). **`filter_nearest` is the root cause of squared/blocky light and squared shadow edges.**
- `LIGHT_MIN := 0.0` (`world_renderer.gd:301`) means light falls to zero at the radius edge, creating abrupt darkness boundaries.
- The shader computes per-tile lighting (`texture(light_tex, uv)` with nearest filtering), so each tile gets one flat light value — visible as squared bands.

### 3 — Chest storage UI
- `main.gd:1009-1011` — `_open_chest_at(_cell)` is a stub: `print("[CHEST] Chest UI not yet implemented — placeholder")`.
- `treasure_chest.gd:_open()` (`scripts/entities/treasure_chest.gd:94-104`) spawns loot as `DroppedItem` nodes on the ground (Phase 4 system), sets `opened = true`, and disables processing.
- `_open_chest_at` is called from `main.gd:1177` (interact handler) when the player faces a chest tile.
- No storage UI scene or script exists anywhere in `scripts/ui/`.

### 4 — World save/load/render feel
- `SaveManager` (`scripts/core/save_manager.gd`): saves two files per world — `user://saves/<folder>/world.json` (metadata, player, inventory) and `user://saves/<folder>/edits.bin` (binary tile deltas). The world is a pure function of `(seed, size, GEN_VERSION)`, so only player-made edits are persisted. This is the correct Terraria-like model.
- `WorldData.load_edits()` (`scripts/world/world_data.gd:257-275`) applies edits in bulk without per-tile signals.
- Loading regenerates the world from seed, then applies edits. The user perceives this as "creating a new world each time" — likely due to generation time and lack of progress feedback during load.
- `GameSession.pregen` (`scripts/core/game_session.gd:109-123`) handles pregeneration with progress polling (`loading_screen.gd:74-112`).

---

## Fix Plan

### Task A — Smooth light for torches, lava, and emitters
**Files:** `scripts/world/world_renderer.gd`, `scripts/world/tile_generator.gd`

1. In `TILE_SHADER_CODE` (`world_renderer.gd:334`), change `light_tex` sampler hint from `filter_nearest` to linear filtering (remove `filter_nearest` or add `filter_linear`). This makes the light grid interpolate between tiles instead of showing per-tile blocks.
2. In `_shade_for()` (`world_renderer.gd:1663-1671`), replace the hard `if d >= LIGHT_RADIUS` cutoff with a smooth `smoothstep()` falloff so light fades to zero gradually at the radius edge.
3. Optionally raise `LIGHT_MIN` slightly above 0.0 (e.g. 0.15) so darkness never goes fully pitch-black at the radius edge, or rely on the shader's `ambient = vec3(0.02, 0.02, 0.05)` floor (already present at line 369).
4. Verify `TileGenerator.EMISSION` already covers T_TORCH, T_LAVA, glow mushrooms, crystals, ores — no new emitter registrations needed unless the user wants additional light sources (e.g. campfire, lantern).

### Task B — Smooth darkness (no squared shadows)
**File:** `scripts/world/world_renderer.gd`

1. Same sampler fix as Task A (linear filtering on `light_tex`) — this is the primary fix for squared shadows.
2. In the shader, increase the light falloff smoothness: change `t * t` to `smoothstep(0.0, 1.0, t)` or keep `t * t` but with linear-filtered `light_tex` the transitions between adjacent tiles will already be smooth.
3. Consider adding a small blur or a second lighter pass if per-tile banding persists after linear filtering (optional, can be deferred).

### Task C — Chest storage UI
**New files:** `scripts/ui/storage_ui.gd` (+ optionally `scenes/ui/storage.tscn`)
**Modified:** `scripts/main.gd`, `scripts/entities/treasure_chest.gd`

1. Create `StorageUI` (CanvasLayer or PanelContainer-based) with a grid of slots (recommend 4 columns x 4 rows = 16 chest slots) plus the player's inventory hotbar/slots below, mirroring the existing `InventoryUI` pattern.
2. `StorageUI` holds a reference to the chest cell + world; on open it reads the chest's stored items (from `WorldData` object_state or a new `chest_contents` dict keyed by cell) and populates slots; on close it writes back.
3. Replace the stub `_open_chest_at()` in `main.gd:1009-1011` to instantiate and show `StorageUI`, passing the chest cell.
4. Modify `treasure_chest.gd:_open()` to NOT spawn loot on the ground. Instead, store the loot roll in `WorldData.object_state` (or a new `chest_contents` dictionary) keyed by cell, so the chest persists its contents across save/load.
5. Add open/close interaction: pressing Interact near a chest toggles the storage UI open/closed instead of auto-opening on proximity.

**Open question:** Does the chest persist loot in `WorldData.object_state` already, or is a new `chest_contents` dict needed? The `_tag`/`_lock` system uses `world.chest_tag(cell)` and `world.object_state`. Need to check if items can be stored there or if a new structure is required.

### Task D — World save/load/render feel
**Files:** `scripts/core/save_manager.gd`, `scripts/world/world_data.gd`, `scripts/core/game_session.gd`, `scripts/ui/loading_screen.gd`

1. **Keep the seed+edits model** — it is correct (small saves, no world dump). Do NOT switch to saving full world chunks.
2. Add a load-time progress indicator: when loading a save, show "Generating world..." with a progress bar during `WorldGenerator.generate()`, then "Applying edits..." during `load_edits()`. Reuse the existing `loading_screen.gd` progress infrastructure.
3. Optionally cache the last N generated world columns/chunks in memory so revisiting nearby areas doesn't regenerate (check if `ChunkManager` already caches — if not, add a small LRU cache).
4. Verify `edits.bin` is not bloated: each edit is 12 bytes; a heavily modified world could have thousands of edits. Confirm `pack_edits()` is efficient (it is — binary, one call per field).

### Task E — Dropped items fall to ground, never float
**File:** `scripts/entities/dropped_item.gd`

1. **Root cause:** `_support_z()` (`dropped_item.gd:124-132`) scans downward from `floor(tile_z)` for the first solid tile. `_fall()` (`dropped_item.gd:85-119`) then clamps `tile_z` to `resting` (the support level), meaning the drop rests AT the same level as the solid floor tile — inside it, not on top of it. `_update_position()` (`dropped_item.gd:179-183`) sets `position.y = -tile_z * TILE_H` (top edge of the support tile), and the sprite is offset further up by `ICON_SIZE * ICON_SCALE / 2`. The result: items appear half-embedded in the floor, half above it — visually "floating."

2. **Fix resting position:** In `_fall()`, change the rest target from `resting` to `resting - 1` so the drop sits one tile ABOVE the solid floor (on top of it), not at the same level as the floor tile.

3. **Fix edge case — drop spawned below floor:** If a drop is spawned below the surface level (e.g., chest loot at `cell.z - 1` where that tile is solid, or dropped while underground), `_support_z()` scans downward from the drop's position and never finds the floor above it, so the drop floats indefinitely. Add logic: if no solid tile is found scanning downward, scan upward from `floor(tile_z)` to `0` to find the surface/floor and rest just above it.

4. **Sprite positioning:** Verify `_update_position()` places the sprite sitting flush on the ground surface, not offset above it. May need to adjust the sprite offset or node Y position.

**Open question:** Should items rest at `resting - 1` (on top of floor tile) or at `resting` with adjusted sprite offset? Recommend `resting - 1` as it's simpler and puts the item clearly above the ground.

---

## Validation
- Start a world at night/in a cave, place a torch: light should spread smoothly with no squared bands; lava pools should glow their surroundings.
- Look at a darkness boundary: transition from lit to dark should be a smooth gradient, not a sharp per-tile step.
- Walk up to a chest and interact: a storage UI panel should appear with chest slots + player inventory; items moved into the chest persist on save/load; closing and reopening shows the same items.
- Drop items in a cave and on the surface: each should land on the ground surface with no visible gap or embedment (no floating).
- Save a world, quit, reload: player position, inventory, and chest contents should be preserved; load should show a progress bar rather than appearing to hang.
- Run the existing test suite (`scripts/tests/`) to ensure no regressions.

---

## Open Questions (to confirm before implementation)
1. **Chest storage persistence:** Should chest contents live in `WorldData.object_state` (existing mechanism) or a new `chest_contents: Dictionary` keyed by `Vector3i`? The object_state dict currently stores `int` values; storing item stacks would need a different value type.
2. **Storage UI slot count:** Recommend 4x4 (16 chest slots) + player hotbar below. Confirm or adjust.
3. **Light radius for torches:** Currently 8 tiles with strength 1.0. Confirm this is sufficient or if torches should be brighter/larger radius.
4. **Item resting level:** Should items rest at `resting - 1` (on top of floor tile) or at `resting` with adjusted sprite offset? Recommend `resting - 1`.
