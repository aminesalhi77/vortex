# Spawn Edge Bug & Vertical Mining Bug — Install Plan

## Problem 1: Player spawns at X=0 (world edge), falls forever

### Root cause
`scripts/world/world_data.gd:386-389` — `find_spawn()`:
```gdscript
func find_spawn() -> Vector3i:
    var z := grid.surface_at(width / 2)
    return Vector3i(width / 2, 0, z + 1)
```

`width` is a `WorldData` member defaulting to `0` (line 34) and set in `_init()` from `grid.width` (line 82). If `width` is `0` when `find_spawn()` is called, `width / 2 = 0` → spawn X = 0. The player spawns at screen X = 0, and the Y-clamp snaps them to the void floor boundary, causing infinite fall.

`scripts/main.gd:254-277` — `_build_player()` calls `world.find_spawn()` and sets `player.global_position = tile_to_screen(spawn_x, spawn_z)`. If `spawn_x = 0`, screen X = 0.

### Fix 1
In `scripts/world/world_data.gd`, `find_spawn()`: guard against `width == 0` by using a fallback center X (e.g., `4500` for a 9000-tile-wide world). Verify `grid.surface_at()` receives a valid X within grid bounds.

## Problem 2: Mining deletes vertical line of blocks below clicked block

### Root cause
`scripts/main.gd:1360-1404` — `_on_tile_broken()` "floating block gravity" loop:
```gdscript
var fall_limit: int = 50
var fall_z: int = cell.z - 1
while fall_limit > 0 and fall_z >= 0:
    var above_tile: int = world.get_tile(cell.x, 0, fall_z)
    if above_tile == Constants.T_AIR:
        break
    if not Constants.is_breakable(above_tile):
        break
    world.dig(cell.x, 0, fall_z)
    ...
    fall_z -= 1
    fall_limit -= 1
```

Z increases upward (sky). `cell.z - 1` goes **downward** (toward bedrock). The loop digs **every** contiguous breakable block below the clicked block down to Z=0 (bedrock), capped at 50 blocks. Blocks below a broken block do not fall — only blocks above should be affected. This deletes an entire vertical column instead of just the clicked block.

### Fix 2
Remove the entire gravity loop (lines 1360-1404) from `_on_tile_broken()`. Mining one block should only break that one block. If floating-block gravity is desired in a future pass, it should spawn falling block entities for blocks directly above (higher Z), not dig blocks below from the grid.

## Validation
- `godot --headless --script res://scripts/tests/compile_check.gd` → `compile_check: 235 scripts, 0 bad`
- Player spawns at center X, not X=0
- Mining one block removes only that block, not a column below it
