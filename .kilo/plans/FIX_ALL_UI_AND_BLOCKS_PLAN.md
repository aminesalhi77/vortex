# Fix All UI and Blocks Plan

## Overview
Four major issues to fix in the Vortex project. This plan documents the root causes and step-by-step fixes for each.

---

## Issue 1: Inventory Freeze (Must Play While Open)

### Root Cause
In `scripts/main.gd:1202`, the inventory toggle handler pauses the entire game tree:
```gdscript
func _on_inventory_toggled(open: bool) -> void:
    get_tree().paused = open  # <-- THIS FREEZES THE GAME
```

The `InventoryUI` already sets `process_mode = Node.PROCESS_MODE_ALWAYS` (inventory_ui.gd:131), so it continues running while paused. However, the player movement, physics, enemies, and world simulation all stop because they run in `_physics_process` / `_process` (not `PROCESS_MODE_ALWAYS`).

### Fix Plan
1. **Remove `get_tree().paused = open`** from `_on_inventory_toggled` in `main.gd`
2. **Ensure InventoryUI handles input correctly without pause**:
   - The UI already uses `MOUSE_FILTER_STOP` and `_unhandled_input` for Escape
   - Player's `_unhandled_input` (player.gd:860) explicitly avoids handling Escape for this reason
3. **Hide HUD elements only** (already done in lines 1205-1212)
4. **Verify player movement continues**: Player movement is in `_physics_process` which will now run normally

### Files to Modify
- `scripts/main.gd`: Remove line 1202 (`get_tree().paused = open`)

### Testing
- Open inventory with E → move player with WASD → verify movement works
- Close inventory → verify HUD restores
- Drop item from inventory → verify it spawns in world

---

## Issue 2: Item Dropping (Sticks to Player)

### Root Causes
1. **No pickup cooldown**: In `dropped_item.gd:_try_pickup()` (line 165), items can be picked up immediately on the same frame they spawn
2. **Weak toss velocity**: In `main.gd:_on_inventory_item_dropped` (line 1307), only horizontal velocity is applied:
   ```gdscript
   item.set("toss_velocity", Vector2(randf_range(-TOSS_SPREAD, TOSS_SPREAD), 0.0))
   ```
   No upward component → item spawns at player's feet and falls straight down
3. **Magnet pulls immediately**: The magnet in `dropped_item.gd:_magnet_resting()` (line 125) and `_magnet_airborne()` (line 143) activates instantly within `MAGNET_RANGE` (2 tiles)
4. **Collision not disabled**: Dropped item uses same collision layer as player (no temporary disable)

### Fix Plan
1. **Add `pickup_cooldown` timer** (1.5 seconds) in `dropped_item.gd`:
   - New variable: `var _pickup_cooldown: float = 1.5`
   - Decrement in `_process`
   - Skip `_try_pickup()` while cooldown > 0

2. **Add upward + outward toss velocity** in `main.gd:_on_inventory_item_dropped`:
   ```gdscript
   var toss := Vector2(randf_range(-TOSS_SPREAD, TOSS_SPREAD), randf_range(-200.0, -100.0))
   item.set("toss_velocity", toss)
   ```
   Negative Y = upward in Godot 2D coordinates

3. **Disable magnet during cooldown**: In `dropped_item.gd`, skip `_magnet_resting` and `_magnet_airborne` while `_pickup_cooldown > 0`

4. **Optional: Add collision layer masking** for first second (requires physics layer setup)

### Files to Modify
- `scripts/entities/dropped_item.gd`: Add cooldown, gate pickup + magnet
- `scripts/main.gd`: Update toss_velocity to include upward component

### Testing
- Open inventory → drop stack of items → verify they fly outward/upward
- Wait 1.5s → walk over items → verify pickup works
- Immediately walk over dropped item → verify NOT picked up during cooldown

---

## Issue 3: Settings Menu Freeze (After World Gen)

### Root Causes
1. **Tree pause in `_on_settings_scene_requested`** (main.gd:1226):
   ```gdscript
   get_tree().paused = true  # <-- FREEZES GAME
   ```
2. **KeybindMenu uses `PROCESS_MODE_WHEN_PAUSED`** (keybind_menu.gd:26) instead of `PROCESS_MODE_ALWAYS`
3. **Menu added as direct child of main** (main.gd:385), not as CanvasLayer overlay — but this is actually fine since it uses full-screen anchors
4. **Blank screen**: The menu's background ColorRect uses `Constants.SKY_COLOR` (keybind_menu.gd:35) which may render before world is ready, but the real issue is the pause

### Fix Plan
1. **Remove `get_tree().paused = true`** from `_on_settings_scene_requested` in `main.gd`
2. **Change KeybindMenu process mode** to `PROCESS_MODE_ALWAYS` (keybind_menu.gd:26)
3. **Remove `get_tree().paused = false`** from `_on_keybind_back` (main.gd:1239)
4. **Verify menu renders correctly**: The menu builds its own full-screen background (ColorRect + PanelContainer), so it should overlay properly without pause

### Files to Modify
- `scripts/main.gd`: Remove lines 1226 and 1239 (pause/unpause)
- `scripts/ui/keybind_menu.gd`: Change line 26 to `process_mode = Node.PROCESS_MODE_ALWAYS`

### Testing
- Open inventory → click Settings → verify menu opens without freeze
- Change a keybind → verify it works
- Click Back → verify returns to inventory (not main menu)
- Close inventory → verify world continues simulating

---

## Issue 4: "Sad" Blocks (HD Blocks / Visual Depth)

### Current State
- `WorldRenderer` uses **smooth blocks** (SMOOTH_BLOCKS = true) with piece sheets from `res://assets/tiles/smooth/`
- Tiles are 16×16 with 16 autotile masks × 3 jitter variants
- Shader (`TILE_SHADER_CODE`) does per-pixel lighting but tiles themselves are flat colored
- No normal maps, no depth shading, no ambient occlusion between tiles

### Enhancement Options (Choose One or Combine)

#### Option A: Shader-Based Depth Shading (Fastest, No New Assets)
Modify `TILE_SHADER_CODE` in `world_renderer.gd` to add:
- **Top-edge highlight**: Brighten top 2-3 pixels of each tile
- **Bottom-edge shadow**: Darken bottom 2-3 pixels
- **Side gradients**: Subtle left/right gradient based on neighbor tiles
- **Fake AO**: Darken corners where 4 tiles meet

Implementation: In fragment shader, use `fract(world_pos / TILE_SIZE)` to get intra-tile UV, apply shading based on V coordinate.

#### Option B: Normal Map Support (Medium Effort)
- Generate or create normal maps for each tile type
- Add second atlas for normals or pack into existing atlas alpha channel
- Update shader to sample normal map and do simple Lambertian lighting

#### Option C: Higher-Resolution Tile Assets (Most Work, Best Look)
- Create 32×32 or 64×64 tile variants with baked shading
- Update `TILE_W`, `TILE_H` constants and atlas generation
- Requires artist time or procedural generation script

#### Option D: Screen-Space Effects (Post-Process)
- Add a `WorldEnvironment` with SSAO or custom shader effect
- Drop shadows between tile layers

### Recommended Approach: Option A (Shader-Based)
Low risk, no new assets, immediate visual improvement. Can be iterated on.

**Shader Changes** in `world_renderer.gd:TILE_SHADER_CODE`:
```glsl
// After computing 'light' but before COLOR multiplication
vec2 tile_uv = fract(world_pos / vec2(%d.0, %d.0));
// Top highlight (v near 0)
float top_highlight = smoothstep(0.0, 0.15, 1.0 - tile_uv.y) * 0.15;
// Bottom shadow (v near 1)
float bottom_shadow = smoothstep(0.85, 1.0, tile_uv.y) * -0.2;
// Side gradient based on horizontal position
float side_grad = (tile_uv.x - 0.5) * 0.05;
light += vec3(top_highlight + bottom_shadow + side_grad);
```

### Files to Modify
- `scripts/world/world_renderer.gd`: Modify `TILE_SHADER_CODE` constant

### Testing
- Run game → observe blocks have subtle 3D depth (top lighter, bottom darker)
- Verify no visual artifacts at tile boundaries
- Check performance impact (should be negligible)

---

## Implementation Order (Recommended)

1. **Issue 1 (Inventory Freeze)** - Simplest, highest impact, unblocks gameplay
2. **Issue 3 (Settings Freeze)** - Similar pattern, quick fix
3. **Issue 2 (Item Drop Physics)** - Requires testing physics feel
4. **Issue 4 (HD Blocks)** - Visual polish, can iterate independently

---

## Risk Assessment

| Issue | Risk | Mitigation |
|-------|------|------------|
| 1 - Inventory | Low | Single line removal; UI already PROCESS_MODE_ALWAYS |
| 3 - Settings | Low | Same pattern; menu builds own background |
| 2 - Item Drop | Medium | Physics feel may need tuning (cooldown, toss force) |
| 4 - HD Blocks | Low | Shader-only change; easily revertible |

---

## Validation Checklist

- [ ] Inventory opens/closes with E, player moves freely while open
- [ ] Settings opens from inventory, no freeze, Back returns to inventory
- [ ] Dropped items fly outward/upward, 1.5s cooldown before pickup
- [ ] Blocks show subtle top/bottom shading for 3D depth appearance
- [ ] No regressions: saving, loading, combat, mining all work

---

## Notes for Implementation Agent

- All changes are localized to 3-4 files
- No new dependencies or assets required
- Shader change in Issue 4 is the only non-trivial code modification
- Test each issue independently before combining