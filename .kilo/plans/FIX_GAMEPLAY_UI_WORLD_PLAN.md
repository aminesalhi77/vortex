# Fix Gameplay, UI, and World Issues Plan

## Overview
Nine issues to fix covering gameplay, audio, enemy AI, inventory, settings, world generation, and physics.

---

## Issue 1: Game Starts at Night → Should Start in Morning

### Root Cause
In `bosses.gd` line 70: `var clock: float = 120.0` = 2:00 AM (60 seconds = 1 game hour).

### Fix Plan
1. Change initial clock to 8:00 AM = 480 seconds in `scripts/bosses/bosses.gd:70`
2. Verify `DayNight` autoload reads this correctly on startup

### Files
- `scripts/bosses/bosses.gd`

---

## Issue 2: Player Makes Too Many Sounds → Only Hurt Sound

### Root Cause
Player plays sounds for jump, land, step, dodge in `player.gd` and `player_motion.gd`:
- `player.gd:467` - jump sound
- `player.gd:623` - land sound  
- `player.gd:723` - step sound
- `player_motion.gd:219` - dodge roll sound
- `player_motion.gd:228` - dodge voice

### Fix Plan
1. Add a setting `PLAYER_SOUNDS_ENABLED` in `InputBindings` (default: false for hurt only, or add enum: "none" | "hurt_only" | "all")
2. In `player.gd` and `player_motion.gd`, wrap all `AudioManager.play_sfx*` calls with a check
3. Keep hurt sound always playing (it's likely in combat/damage code)

### Files
- `scripts/core/input_bindings.gd` - Add setting
- `scripts/entities/player.gd` - Guard jump/land/step sounds
- `scripts/entities/player_motion.gd` - Guard dodge sounds

---

## Issue 3: Enemies Spawn in Player's View → Spawn Outside Camera

### Root Cause
`enemy_spawner.gd` spawns enemies at `min_tiles` (26) to `max_tiles` (40) from player. At max zoom out, camera shows more area, so enemies can spawn on-screen.

### Fix Plan
1. In `enemy_spawner.gd:find_spawn_cell()`, calculate camera view bounds at max zoom
2. Ensure spawn position is outside camera view + margin
3. Use `get_viewport_rect().size / camera.zoom` to get world-space view size
4. Add `min_spawn_distance_from_camera` export variable

### Files
- `scripts/combat/enemy_spawner.gd` - Modify `find_spawn_cell()`

---

## Issue 4: Enemies Don't Chase Player → Add Chase Behavior

### Root Cause
Enemy AI scripts (Slimeling, Brawler, Charger, etc.) may not have proper chase logic when player flees.

### Fix Plan
1. Check each enemy archetype script for chase/follow behavior
2. Ensure `Charger` and `Brawler` have `chase_target` logic that persists when player moves away
3. Add `aggro_range` and `deaggro_range` to enemy info
4. In AI `_physics_process`, if player within aggro range → chase; if beyond deaggro → return to wander

### Files
- `scripts/combat/enemies/*.gd` - Check each archetype
- `scripts/combat/enemy_info.gd` - Add aggro/deaggro config

---

## Issue 5: Inventory Opens → Game Freezes (Add Toggle Setting)

### Root Cause
`main.gd:_on_inventory_toggled()` line 1249: `get_tree().paused = open` freezes entire game.

### Fix Plan
1. Add setting `PAUSE_ON_INVENTORY` in `InputBindings` (default: false)
2. In `main.gd:_on_inventory_toggled()`, check setting before pausing
3. Add toggle in `InterfaceSettings` (new row with checkbox)
4. When unpaused, ensure InventoryUI still processes (already `PROCESS_MODE_ALWAYS`)

### Files
- `scripts/core/input_bindings.gd` - Add setting
- `scripts/main.gd` - Check setting in `_on_inventory_toggled`
- `scripts/ui/interface_settings.gd` - Add checkbox UI

---

## Issue 6: More Cave Walls (Empty Caves Feel Hollow)

### Root Cause
`p41_walls.gd` only places walls in "enclosed" spaces (solid on both sides). Wide cave chambers have no walls because they fail the enclosure test.

### Fix Plan
1. In `p41_walls.gd:_add_cave_walls()`, also place walls in large air pockets
2. Use flood-fill or distance-from-solid to detect cave chambers
3. Place appropriate biome wall type based on depth layer
4. Ensure walls autotile correctly (connect to neighbors)

### Files
- `scripts/world/gen/passes/p41_walls.gd` - Enhance `_add_cave_walls()`

---

## Issue 7: Items Float Up in Caves + Need HD Look

### Root Causes
**Physics:** `dropped_item.gd:_fall()` scans DOWN for solid tile, but `_support_z()` may return wrong level in caves with air pockets above.

**Visual:** Dropped items use `Sprite2D` with `ICON_SCALE = 0.75` and nearest filtering - looks flat/2D.

### Fix Plan
**Physics:**
1. In `_support_z()`, ensure it finds the FIRST solid tile BELOW the item, not at or above
2. Add cooldown before magnet activates (1.5s)
3. Add upward toss velocity when dropped from inventory (already partially done)

**Visual (HD Look):**
1. Increase `ICON_SCALE` to 1.0 or 1.25
2. Add subtle drop shadow under sprite
3. Add slight rotation wobble when falling
4. Use `CanvasItemMaterial` with normal map if available, or shader for 3D effect

### Files
- `scripts/entities/dropped_item.gd` - Fix physics + visual
- `scripts/main.gd:_on_inventory_item_dropped` - Verify toss velocity

---

## Issue 8: Hammer Should Break Walls (Right Click)

### Root Cause
`MiningController` already supports hammer wall breaking (line 140-146). Right-click places walls, left-click hold mines walls with hammer.

### Fix Plan
1. Verify current behavior: left-click hold with hammer → breaks wall behind air
2. If user wants right-click to break walls: modify `MiningController.update()` to accept right-click for hammer walls
3. Or clarify: left-click hold = mine/break, right-click = place

### Files
- `scripts/entities/mining_controller.gd` - Verify/Adjust
- `scripts/main.gd:_unhandled_input` - Right-click handling

---

## Issue 9: Settings Menu Invisible (Frozen Game, Escape Works)

### Root Cause
`keybind_menu.gd` added as direct child of main (not CanvasLayer). Background uses `SKY_COLOR` which may render behind world. Also `process_mode = PROCESS_MODE_WHEN_PAUSED` but game pauses.

### Fix Plan
1. Wrap `keybind_menu` in `CanvasLayer` with `layer = 100` in `main.gd:_build_hud()`
2. Change `keybind_menu.gd:26` to `PROCESS_MODE_ALWAYS`
3. Ensure background ColorRect covers full screen (already `PRESET_FULL_RECT`)
4. Remove `get_tree().paused = true` from settings open/close (already done in previous fix)

### Files
- `scripts/main.gd:_build_hud()` - Wrap in CanvasLayer
- `scripts/ui/keybind_menu.gd:26` - Process mode

---

## Implementation Order

| Priority | Issue | Complexity |
|----------|-------|------------|
| 1 | Settings Menu Invisible (9) | Low - CanvasLayer wrap |
| 2 | Inventory Freeze Toggle (5) | Low - Setting + check |
| 3 | Start Time Morning (1) | Trivial - One constant |
| 4 | Player Sounds (2) | Low - Guard audio calls |
| 5 | Enemy Spawn Off-Screen (3) | Medium - Camera bounds math |
| 6 | Item Physics + HD Look (7) | Medium - Physics + visual |
| 7 | Cave Walls (6) | Medium - World gen |
| 8 | Enemy Chase (4) | High - Multiple AI scripts |
| 9 | Hammer Walls (8) | Low - Verify existing |

---

## Validation Checklist

- [ ] New game starts at ~8:00 AM (Day)
- [ ] Player only makes hurt sound (jump/land/step/dodge silent)
- [ ] Enemies spawn outside camera view at max zoom
- [ ] Enemies chase player when they flee
- [ ] Inventory toggle setting works (pause on/off)
- [ ] Cave chambers have background walls
- [ ] Dropped items fall to ground, don't float up
- [ ] Dropped items have HD appearance (scale, shadow, wobble)
- [ ] Hammer breaks walls (left-click hold)
- [ ] Settings menu visible and interactive over game world
- [ ] No regressions: saving, loading, combat, mining work

---

## Notes for Implementation

- **Issue 5 & 9 are related**: Both involve `get_tree().paused` and CanvasLayer
- **Issue 7 has two parts**: Physics fix (critical) + visual polish (can iterate)
- **Issue 4 may need design decision**: How aggressive should chase be? Configurable per enemy?
- **Test each issue independently** before combining
- **Settings persist** through `InputBindings` → `user://settings.json`