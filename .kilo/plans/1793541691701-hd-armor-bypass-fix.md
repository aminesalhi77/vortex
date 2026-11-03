# World Generation Crash Fix + Torch Spawn Plan — COMPLETE

## Changes Implemented

### 1. `scripts/world/gen/passes/p27_structures_plan.gd` — Fixed sort comparison
`_site_sort_callable` return type changed from `int` to `bool`. GDScript's `sort_custom` interprets non-zero returns as truthy, so returning both -1 and 1 made both `a<b` and `b<a` true → "bad comparison function" error that hung world generation.

### 2. `scripts/world/gen/structures/structure_lib.gd` — Fixed blueprint lookup
`blueprint()` now returns the Array directly instead of calling `.get("rows", [])` on it. Blueprint entries in `data/structures.json` are Arrays of strings, not Dictionaries with a "rows" key.

### 3. `scripts/items/race_items.gd` — Torch starting item
Every race now starts with 1 torch (`add_item("torch", 1)`) on first world load, in addition to their race-specific item.

### 4. `scripts/world/gen/world_grid.gd` — Already fixed earlier
Added `var chest_loot: Dictionary = {}` — `p01_reset.gd` calls `grid.chest_loot.clear()` but the property didn't exist.

## Files Modified (4)
| File | Change |
|------|--------|
| `scripts/world/gen/world_grid.gd` | Added `chest_loot` Dictionary field |
| `scripts/world/gen/passes/p27_structures_plan.gd` | `int` → `bool` return type for sort callable |
| `scripts/world/gen/structures/structure_lib.gd` | `blueprint()` returns Array directly |
| `scripts/items/race_items.gd` | Added torch to every race's starting inventory |

## Verification
- Godot compiles with zero errors
- World generation should complete without "bad comparison" or type errors
- Every new character starts with a torch in inventory for cave exploration

## Plan file path
`/home/cheester/Projects/vortex/.kilo/plans/1793541691701-hd-armor-bypass-fix.md`
