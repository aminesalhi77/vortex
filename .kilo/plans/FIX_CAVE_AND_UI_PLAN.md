# Fix Cave and UI Plan

## Overview
Seven issues to fix in the Vortex project covering UI, rendering, world generation, and physics.

---

## Issue 1: Settings Menu Freeze (In-Game)

### Root Cause
The `KeybindMenu` is instantiated as a direct child of `main.gd` (line 385: `add_child(keybind_menu)`) rather than on a `CanvasLayer`. When opened, the menu renders but doesn't properly overlay the game world. The menu uses `PROCESS_MODE_ALWAYS` (already fixed) but needs proper layering.

### Fix Plan
1. **Wrap KeybindMenu in a CanvasLayer** in `main.gd:_build_hud()`:
   ```gdscript
   var settings_layer := CanvasLayer.new()
   settings_layer.name = "SettingsLayer"
   settings_layer.layer = 100
   add_child(settings_layer)
   settings_layer.add_child(keybind_menu)
   ```
2. **Ensure menu has full-screen anchors** (already done in keybind_menu.tscn)
3. **Background ColorRect** in keybind_menu.gd already uses `SKY_COLOR` - verify it covers full screen

### Files to Modify
- `scripts/main.gd`: Wrap keybind_menu in CanvasLayer with layer=100
- `scripts/ui/keybind_menu.gd`: Verify background covers full screen

### Testing
- Open inventory → click Settings → verify menu overlays game world
- Menu should be interactive (keybind changes work)
- Click Back → returns to inventory, world continues

---

## Issue 2: Terminal Spam "Parameter 'version' is null"

### Root Cause
In `character_rig.gd:_refresh_keys()` (line 439), HD armor sprites set `s.material = null` to bypass the palette shader. Then in `set_sharp()` (line 319), it accesses `s.material` without a null check:
```gdscript
func set_sharp(on: bool) -> void:
    sharp = on
    material_main.set_shader_parameter("sharp", on)
    material_glow.set_shader_parameter("sharp", on)
    for s: Variant in _sprites.values():
        (s as Sprite2D).texture_filter = ...
```

The error "Parameter 'version' is null" likely comes from the shader trying to read a uniform from a null material.

### Fix Plan
1. **Add null check in `set_sharp()`** (line 323-324):
   ```gdscript
   for s: Variant in _sprites.values():
       var sprite: Sprite2D = s as Sprite2D
       if sprite.material != null:  # ADD THIS GUARD
           sprite.texture_filter = ...
   ```
2. **Add null checks anywhere else accessing `s.material`** in character_rig.gd

### Files to Modify
- `scripts/entities/character_rig.gd`: Add guards in `set_sharp()` and any other material access

### Testing
- Equip HD armor → no console spam
- Toggle sharp setting → works without errors

---

## Issue 3: Underground Darkness is Gone

### Root Cause
`DayNightLighting` (extends `CanvasModulate` in `lighting_modulate.gd`) only changes color based on time of day (dawn/day/dusk/night). It doesn't consider player depth. The `WorldRenderer` shader has underground culling (`band_top`/`band_bottom`) but no darkness modulation.

### Fix Plan
**Option A: Modify DayNightLighting to track player depth** (recommended)
1. Add player reference to `DayNightLighting`
2. In `_process`, calculate depth below surface
3. Lerp color toward dark based on depth:
   ```gdscript
   var surface_z := world.get_surface_z(player_x, 0)
   var depth_below := surface_z - player.current_z
   var darkness := clampf(depth_below / 100.0, 0.0, 1.0)  # Full dark at 100 tiles down
   color = Color.WHITE.lerp(Color(0.1, 0.1, 0.15), darkness)
   ```

**Option B: Shader-based darkness in WorldRenderer**
- Add depth uniform to shader, darken based on tile Z

### Files to Modify
- `scripts/fx/lighting_modulate.gd`: Add depth-based darkness calculation
- Need access to `world` and `player` - may need to pass from main.gd

### Testing
- Go deep underground → screen gradually darkens
- At surface → normal brightness
- Night + deep underground = very dark

---

## Issue 4: Missing Cave Walls

### Root Cause
`WorldRenderer._push_wall()` (line 1301) has a guard at line 1313:
```gdscript
if z >= world.get_surface_z(x, 0) - WorldGenConfig.WALL_TOP_GAP:
    return
```
This prevents walls from rendering *above* `surface - WALL_TOP_GAP`. But caves are *below* surface. The issue is likely that the world generator doesn't place walls in cave air pockets, or `WALL_TOP_GAP` is too large.

Looking at `WorldGenConfig` (not read yet), `WALL_TOP_GAP` likely defaults to a value that prevents walls in caves.

### Fix Plan
1. **Check WorldGenConfig.WALL_TOP_GAP** value
2. **Modify wall generation** to place walls in cave air pockets (empty space below surface but not open to sky)
3. **Or adjust the render guard** to allow walls in caves:
   - Walls should exist where there's empty space underground
   - Current logic: walls only below `surface - WALL_TOP_GAP`
   - Cave walls need: walls in air pockets surrounded by solid tiles

### Files to Modify
- `scripts/world/world_generator.gd` (or relevant gen pass): Add cave wall placement
- `scripts/world/world_renderer.gd`: Possibly adjust `_push_wall` guard

### Testing
- Generate world → explore caves → verify background walls visible
- Walls should autotile correctly (connect to neighbors)

---

## Issue 5: Item Drop Physics

### Root Cause
In `main.gd:_on_inventory_item_dropped` (line 1304), only horizontal velocity is applied:
```gdscript
item.set("toss_velocity", Vector2(randf_range(-TOSS_SPREAD, TOSS_SPREAD), 0.0))
```
No upward component → item spawns at player's feet and falls straight down, then magnet pulls it back immediately.

### Fix Plan
**Already partially implemented in previous plan** - need to verify:
1. **Upward + outward toss** in `main.gd:_on_inventory_item_dropped`:
   ```gdscript
   var toss := Vector2(randf_range(-TOSS_SPREAD, TOSS_SPREAD), randf_range(-200.0, -100.0))
   item.set("toss_velocity", toss)
   ```
2. **Pickup cooldown** in `dropped_item.gd` (1.5s) - already added
3. **Magnet disabled during cooldown** - already added

### Files to Modify
- `scripts/main.gd`: Update toss_velocity (may already be done)
- `scripts/entities/dropped_item.gd`: Verify cooldown logic (may already be done)

### Testing
- Drop items from inventory → they arc upward and outward
- Wait 1.5s → pickup works
- Immediate walk-over → no pickup during cooldown

---

## Issue 6: Start Time (Game Starts at Night)

### Root Cause
In `bosses.gd` line 70: `var clock: float = 120.0` — this is 120 seconds = 2:00 AM (since 60 seconds = 1 game hour, 24-hour day = 1440 seconds).

### Fix Plan
Change initial clock to 8:00 AM = 8 * 60 = 480 seconds:
```gdscript
var clock: float = 480.0  # 8:00 AM
```

Also verify `DayNight` autoload reads this correctly.

### Files to Modify
- `scripts/bosses/bosses.gd`: Line 70, change `clock = 120.0` to `clock = 480.0`

### Testing
- New game → verify clock shows ~8:00 AM (Day)
- Save/load → time persists correctly

---

## Issue 7: Flat Blocks (Add Inter-Block Shadows)

### Root Cause
Shader already has top-edge highlight and bottom-edge shadow (added in previous plan). But blocks still look flat because there's no shadow *between* adjacent blocks — the autotile textures don't have baked drop shadows at tile edges.

### Fix Plan
**Option A: Shader-based inter-block shadows** (no new assets)
- In fragment shader, detect tile boundaries using `fract(world_pos / TILE_SIZE)`
- Darken pixels near tile edges (where `tile_uv.x` or `tile_uv.y` near 0 or 1)
- Only apply when neighboring tile is different (requires neighbor lookup — complex)

**Option B: Bake 1-pixel dark border into autotile atlas** (recommended)
- In `WorldRenderer._build_atlas()` or `_fit_to_cell()`, add a 1-pixel dark border to each tile variant
- Or modify `_bleed_border_alpha()` to leave a dark edge instead of bleeding color

**Option C: Modify piece sheets** (for smooth blocks)
- Add dark pixel row/column at piece edges

### Recommended: Option B - Modify atlas generation
In `world_renderer.gd`, after `_fit_to_cell()` but before `merge_edges()`, add a 1-pixel dark inset at tile edges for non-air tiles.

### Files to Modify
- `scripts/world/world_renderer.gd`: Modify `_build_atlas()` or `_fit_to_cell()` to add inter-tile shadows

### Testing
- Place blocks adjacent → visible 1-pixel shadow at seam
- No artifacts at chunk boundaries
- Performance unchanged

---

## Implementation Order (Recommended)

1. **Issue 6 (Start Time)** - Single line change, immediate effect
2. **Issue 2 (Terminal Spam)** - Simple null guards, stops console noise
3. **Issue 5 (Item Drop Physics)** - Verify existing implementation, tweak if needed
4. **Issue 1 (Settings Menu Freeze)** - CanvasLayer wrapper, quick fix
5. **Issue 3 (Underground Darkness)** - Core gameplay feel, moderate complexity
6. **Issue 4 (Missing Cave Walls)** - World gen + render, may need iteration
7. **Issue 7 (Flat Blocks - Inter-Block Shadows)** - Visual polish, shader/atlas change

---

## Risk Assessment

| Issue | Risk | Mitigation |
|-------|------|------------|
| 1 - Settings | Low | CanvasLayer is standard Godot pattern |
| 2 - Terminal Spam | Low | Null guards are safe |
| 3 - Darkness | Medium | Balance darkness curve; don't make too dark |
| 4 - Cave Walls | Medium | World gen changes can have side effects |
| 5 - Item Drops | Low | Already partially implemented |
| 6 - Start Time | Trivial | Single constant change |
| 7 - Block Shadows | Low | Atlas-only change, reversible |

---

## Validation Checklist

- [ ] Settings menu opens over game world, fully interactive
- [ ] No "Parameter 'version' is null" spam in console
- [ ] Underground gets progressively darker with depth
- [ ] Caves have background walls that autotile correctly
- [ ] Dropped items fly outward/upward, 1.5s cooldown before pickup
- [ ] New game starts at ~8:00 AM (Day)
- [ ] Blocks show 1-pixel shadows at tile boundaries
- [ ] No regressions: saving, loading, combat, mining all work

---

## Notes for Implementation Agent

- Issues 2, 5, 6 are straightforward code changes
- Issues 1, 3, 4 require understanding Godot's CanvasLayer and world gen pipeline
- Issue 7 is atlas/shader work — test visually at different zoom levels
- Test each issue independently before combining