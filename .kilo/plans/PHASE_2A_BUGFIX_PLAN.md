# Phase 2a Bug Fix Plan

## Bugs Found (evidence from console + code read)

### Bug A: [NPC] debug print spam
- **Evidence**: Console shows `[NPC] tailor state=idle timer=1.69` repeating every frame
- **File:line**: `scripts/npc/town_npc.gd:49`
- **Exact code**: `print("[NPC] %s state=%s timer=%.2f" % [npc_id, state, state_timer])`
- **Root cause**: A debug print statement was left in `_process()`, firing every frame for every NPC
- **Fix**: Delete line 49 entirely (it was a temporary debug aid; no debug flag needed)

### Bug B: Talk UI crashes on open — `meta` property access on Button
- **Evidence**: `SCRIPT ERROR: Invalid access to property or key 'meta' on a base object of type 'Button'. at: NPCTalkUI._rebuild_buttons (res://scripts/ui/npc_talk_ui.gd:339)`
- **File:line**: `scripts/ui/npc_talk_ui.gd:339` and line 346
- **Line 339**: `b.meta["label"] = label` — uses `meta` property syntax (`obj.meta["key"] = value`)
- **Line 346**: `var label: String = str(btn.meta.get("label", ""))` — same pattern
- **Root cause**: In Godot 4, `Object.meta` property access via bracket syntax (`obj.meta["key"]`) does not work reliably on all Object subclasses. The correct API is `set_meta("key", value)` / `get_meta("key", default)`
- **Fix**:
  - Line 339: `b.meta["label"] = label` → `b.set_meta("label", label)`
  - Line 346: `btn.meta.get("label", "")` → `btn.get_meta("label", "")`

### Bug C: `set_input_as_handheld` typo
- **Evidence**: `SCRIPT ERROR: Nonexistent function 'set_input_as_handheld' in base 'Window'. at: NPCTalkUI._input (res://scripts/ui/npc_talk_ui.gd:389)`
- **File:line**: `scripts/ui/npc_talk_ui.gd:389`
- **Exact line**: `get_viewport().set_input_as_handheld()`
- **Root cause**: Typo — Godot's method is `set_input_as_handled()`, not `set_input_as_handheld()`
- **Fix**: Line 389: `set_input_as_handheld()` → `set_input_as_handled()` (one character: `l` → `d`)

### Bug D: NPC wander state runs but sprite doesn't move
- **Evidence**: Console proves state machine works (`[NPC] tailor state=idle ... → state=wander ... → state=idle`), but sprite stays at spawn position
- **File:line**: `scripts/npc/town_npc.gd` — `_walk_toward()` (lines 124-141) and `_is_solid_at()` (lines 143-148)
- **Root cause**: `_is_solid_at(pos)` checks if the tile at the given screen position is solid. The NPC spawns on the ground surface. When wandering horizontally, `_walk_toward` computes `new_pos = global_position + step` and calls `_is_solid_at(new_pos)`. `screen_to_tile(new_pos)` maps to a tile at the same Z level as the NPC's feet — which is solid ground. Since ground tiles are solid, `_is_solid_at` returns `true`, movement is blocked, and `velocity` is zeroed (line 141). The state machine transitions (idle↔wander) still fire because they're timer-based, independent of movement.
- **Fix**: In `_walk_toward`, offset the collision check upward so it tests body/head height (air tiles) rather than foot height (ground tiles). Change `_is_solid_at(new_pos)` to `_is_solid_at(new_pos + Vector2(0, -8))` so the NPC's body (above its feet) is checked for wall collisions while feet can walk on solid ground. Alternative: check `w.get_tile(cell.x, 0, cell.y + 1)` (tile below feet) for ground support AND `w.get_tile(cell.x, 0, cell.y)` (tile at body height) for air. The offset approach is simpler and sufficient for a 2D side-view NPC that doesn't jump.
- **Verification**: After fix, NPC should visibly walk left/right during wander state and walk to its house at night.

### Bug E: Furniture shows colored squares, not item PNGs
- **Evidence**: User reports placing workbench/chair/chest shows flat colored blocks instead of item PNG icons
- **File:line**: `scripts/world/world_renderer.gd` — `_draw()` (line 1827) and `_draw_furniture_overlay()` (line 1853)
- **Rendering architecture**: Manual `_draw()` with `draw_mesh()` for block ArrayMeshes (colored quads from TILE_COLORS palette), plus `_draw_furniture_overlay()` which calls `draw_texture_rect()` with item PNGs
- **Current state**: `_draw_furniture_overlay()` already exists and attempts to load `res://assets/items/<item_id>.png` for each furniture tile. `ItemRegistry.tile_to_item()` reverse lookup exists (`scripts/items/item_registry.gd:141`). `EXTRA_TILES` includes all furniture tile IDs (`world_renderer.gd:251-259`).
- **Root cause (hypothesis)**: The overlay code exists but may not be working. Possible causes:
  1. `_tile_cached(bx, bz)` may not return furniture tile IDs — furniture tiles placed by the player go through `world.get_tile()`, which `_tile_cached` falls through to, so this should work
  2. PNG files may not exist at `res://assets/items/<id>.png` for all furniture IDs
  3. The overlay may draw but be obscured by the base mesh draw order
  4. `ItemRegistry.tile_to_item()` may not have been called yet (lazy init of `_tile_to_item` dict)
- **Proposed fix (Option A — simple)**: Verify `_draw_furniture_overlay` works by:
  - Confirming PNG files exist for all furniture IDs (door, chair, table, campfire, candle, lantern, bed, chest, furnace, anvil, alchemy_table, loom, sawmill, workbench, door_open)
  - Ensuring `_tile_cached` returns furniture tile IDs (it falls through to `world.get_tile` which should have them)
  - If overlay still doesn't work, change approach: instead of overlay on top of colored mesh, skip the colored mesh draw for furniture tiles entirely and only draw the PNG overlay
- **Risk**: If PNGs are missing, furniture will be invisible (no fallback). Need to verify assets exist.

### Bug F: Talk UI buttons not appearing after B and C are fixed
- **Evidence**: Unknown yet — blocked by B and C crashes
- **File:line**: `scripts/ui/npc_talk_ui.gd` — `_show_line()` (line 314), `_rebuild_buttons()` (line 323)
- **Root cause analysis**:
  1. `_show_line()` calls `_rebuild_buttons(entry)` at line 321 — correct
  2. `_rebuild_buttons()` clears existing buttons, then builds from `["Talk"] + services + ["Happiness"] + ["Close"]` (lines 328-334)
  3. Each button is created with `Button.new()`, text set, meta set, and added to `_button_container` (lines 337-343)
  4. `_button_container` is added to `vb` (line 105), which is added to `_root` (line 48) — hierarchy is correct
  5. Buttons are visible by default
- **Verification needed**:
  - `data/npc/npcs.json` guide entry must have `"services": ["guide_tips", "recipe_browser"]` — need to verify
  - `_button_container.visible` defaults to true — no issue expected
- **Fix**: Likely none needed once B and C are fixed. Verify `services` array exists in NPC defs.

## Architecture Notes

- **Renderer**: Manual `_draw()` in `WorldRenderer` (extends Node2D). Tiles are baked into `ArrayMesh` blocks drawn via `draw_mesh()`. Furniture is drawn as colored quads in the mesh (from `PALETTES` in `constants.gd`) with an optional PNG overlay via `_draw_furniture_overlay()` using `draw_texture_rect()`.
- **Talk UI buttons**: Built in code in `_rebuild_buttons()`. Iterates over `def.get("services", [])` plus hardcoded `["Talk", "Happiness", "Close"]`. Each button is a `Button` node added to an `HBoxContainer`. Meta stored via `meta` property (broken — see Bug B).
- **NPC movement**: `TownNPC` extends `Node2D`. Movement is manual `global_position` updates in `_walk_toward()`, with collision via `_is_solid_at()` checking `WorldData.get_tile()`. No physics body, no `move_and_slide()`.

## Proposed Fix Order

1. **Bug C** (1 char) — `set_input_as_handheld` → `set_input_as_handled` — trivial, unblocks talk UI input
2. **Bug B** (2 lines) — `meta` property → `set_meta`/`get_meta` — unblocks talk UI button clicks
3. **Bug A** (1 line) — remove debug print — eliminates console spam
4. **Bug D** (1-2 lines) — offset collision check upward — enables NPC wandering
5. **Bug E** (variable) — verify/fix furniture PNG overlay — may need asset checks
6. **Bug F** (verify only) — confirm `services` array in NPC defs — likely no code change

## Risks

- **Bug D fix**: Offset collision check might allow NPC to walk through walls if offset is too small (8px = half a tile). Should verify NPC can't clip through solid walls at body height.
- **Bug E fix**: If PNG assets are missing for some furniture IDs, those furniture types will be invisible. Need to verify all 15 furniture PNGs exist in `assets/items/`.
- **Bug B fix**: `set_meta`/`get_meta` is the standard Godot 4 API — low risk.
- **Bug C fix**: `set_input_as_handled` is the correct Godot 4 method — low risk.

## Estimated scope

- Bug A: 1 line (delete)
- Bug B: 2 lines (set_meta/get_meta)
- Bug C: 1 line (1 char fix)
- Bug D: 1-2 lines (offset in `_is_solid_at` call)
- Bug E: 0-10 lines (verify overlay works; may need asset verification only)
- Bug F: 0 lines (verify only)
- Total: ~4-16 lines across ~3 files

## Validation Plan

After fixes:
1. `godot --headless --import` — no Parse/Script/Compile errors
2. Game boots to main menu without NPC print spam
3. New world: Guide spawns at player spawn
4. Guide wanders during day (sprite moves left/right)
5. Guide goes home at night if housed
6. Right-click Guide → talk UI opens with portrait and buttons
7. Talk UI buttons work (Talk, Shop, Close) without crashes
8. ESC closes talk UI without `set_input_as_handheld` error
9. Place workbench/chair/chest → shows item PNG, not colored square
