# Terraria-Style Block Placement, Continuous Painting, and Hammer Shaping — Implementation Plan

## Overview
This plan addresses three interconnected features:
1. **Continuous Block Placement** — Hold right-click to "paint" blocks with a cooldown
2. **Player-Placed Blocks as Perfect Squares** — Bypass autotiling for manually placed blocks
3. **Hammer Tool Shape Cycling** — Cycle block shapes (square → half-block → slope left → slope right → connect)

---

## Current State Analysis

### Block Placement (`main.gd`)
- `_unhandled_input()` handles right-click via `_place_at(hover_cell)` (line 613)
- `_place_at()` validates: in reach, not overlapping player, has solid neighbour, target is empty
- Calls `world.place(x, y, z, tile)` which writes to `world.edits` dictionary
- **Single-click only** — no hold-to-place

### World Data (`world_data.gd`)
- `edits: Dictionary` — Key: `Vector3i(x, y, z)`, Value: tile id (player changes override generated tiles)
- `wall_edits: Dictionary` — Background wall overlay
- `felled_trees: Dictionary` — Column-based tree state
- `object_state: Dictionary` — Chest opened state, etc.
- `_is_player_placed(cell)` in `main.gd:976` checks `world.edits.has(key) and edits[key] != T_AIR`

### Rendering (`world_renderer.gd`)
- Autotiling: 16 masks (4-bit cardinal) × 3 jitter variants per tile type
- `_mask_for(x, z, tile)` computes mask from 4 neighbours via `TileGenerator.connects()`
- Smooth blocks (`SMOOTH_BLOCKS = true`): Uses `SmoothRules.decide()` with piece sheets
- `_push_tile()` → `_push_smooth()` or `_push_plain()` → `_push_quad()`
- `_cell_key(tile, mask, variant)` → atlas UV lookup

### Hammer Tool (Existing)
- Items exist in `items_catalog.json`: `wooden_hammer`, `copper_hammer`, `iron_hammer`, `gold_hammer`, `crystal_hammer`, `sporesteel_hammer`, `obsidian_hammer`, `emberite_hammer`, `vortexium_hammer`, `meteorite_hammer`, `mythril_hammer`, `adamantite_hammer`, `aether_hammer`
- All have `tool_kind: "hammer"` and `wall_power` property
- **Currently hammers ONLY work on walls** (`mining_controller.gd:140-146` — requires air cell with wall behind it)
- Hammers cannot mine blocks or affect block shapes

### Save System (`save_manager.gd`)
- `edits.bin` format: `VXED` + uint32 version + uint32 count + records (int32 x, int32 y, int16 z, int16 tile_id)
- `world.json` carries metadata, player, inventory, `felled_trees`, `object_state`, renown, mounts
- `load_into()` calls `world.load_edits(read_edits(folder))` and `_load_felled_trees()`, `_load_object_state()`

---

## Design Decisions

### 1. Block Shape Data Structure
Add `block_shapes: Dictionary` to `WorldData`:
- Key: `Vector3i(x, y, z)` — same coordinate system as `edits`
- Value: `int` shape enum (0=square, 1=half-bottom, 2=half-top, 3=slope-left, 4=slope-right, 5=connect)
- Only applies to **player-placed blocks** (entries in `edits`)

**Why a separate dictionary?**
- Keeps `edits` clean (tile id only)
- Allows independent save/load
- Shape only meaningful for player-placed blocks
- Easy to iterate for rendering

### 2. Shape Enum Definition (in `constants.gd`)
```gdscript
const BLOCK_SHAPE_SQUARE := 0      # Full 16x16 (default for player-placed)
const BLOCK_SHAPE_HALF_BOTTOM := 1 # Bottom half only
const BLOCK_SHAPE_HALF_TOP := 2    # Top half only
const BLOCK_SHAPE_SLOPE_LEFT := 3  # Slope rising left→right (▲)
const BLOCK_SHAPE_SLOPE_RIGHT := 4 # Slope rising right→left (△)
const BLOCK_SHAPE_CONNECT := 5     # Actuated/sloped connection (Terraria "hammered" state)
const BLOCK_SHAPE_COUNT := 6
```

### 3. Player-Placed Blocks = Perfect Square (Mask 15)
- When rendering a tile at `(x, z)`, check `world.block_shapes.has(Vector3i(x, 0, z))`
- If present → **force mask = 15 (MASK_COUNT - 1)** and **skip SmoothRules**
- This bypasses both autotile merge_edges and smooth block piece selection
- Result: clean 16×16 square with the tile's base art (variant 0, no jitter needed but keep for consistency)

### 4. Hammer Interaction
- **Right-click with hammer on a player-placed block** → cycles shape
- **Left-click with hammer** → mines walls (existing behavior, unchanged)
- Cycle order: `SQUARE → HALF_BOTTOM → HALF_TOP → SLOPE_LEFT → SLOPE_RIGHT → CONNECT → SQUARE`
- Only works on blocks where `world.block_shapes.has(cell)` is true (player-placed)
- Consumes no item durability (pure shaping tool)

### 5. Continuous Painting (Hold Right-Click)
- Move placement logic from `_unhandled_input` → `_process` / `_physics_process`
- Track `placing: bool` and `place_cooldown: float` (0.05s)
- While `Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)` and cooldown ready:
  - Call `_place_at(hover_cell)` if valid
  - Reset cooldown
- Release → stops immediately

---

## File Changes

### 1. `scripts/core/constants.gd`
**Add shape constants** (after line ~792, near other tile constants):
```gdscript
# Block shapes for hammer cycling (Terraria-style)
const BLOCK_SHAPE_SQUARE := 0
const BLOCK_SHAPE_HALF_BOTTOM := 1
const BLOCK_SHAPE_HALF_TOP := 2
const BLOCK_SHAPE_SLOPE_LEFT := 3
const BLOCK_SHAPE_SLOPE_RIGHT := 4
const BLOCK_SHAPE_CONNECT := 5
const BLOCK_SHAPE_COUNT := 6
```

### 2. `scripts/world/world_data.gd`
**Add `block_shapes` dictionary and accessors:**

```gdscript
# After wall_edits (line 50)
var block_shapes: Dictionary = {}  # Vector3i -> shape int (Constants.BLOCK_SHAPE_*)

# In place() — when player places a block, default to SQUARE shape
func place(x: int, y: int, z: int, tile_id: int) -> bool:
    # ... existing validation ...
    edits[Vector3i(x, y, z)] = tile_id
    # NEW: Initialize shape for player-placed blocks
    if not block_shapes.has(Vector3i(x, y, z)):
        block_shapes[Vector3i(x, y, z)] = Constants.BLOCK_SHAPE_SQUARE
    _invalidate_column(x, y, z)
    return true

# In dig() — clear shape when block removed
func dig(x: int, y: int, z: int) -> bool:
    # ... existing ...
    edits[Vector3i(x, y, z)] = Constants.T_AIR
    block_shapes.erase(Vector3i(x, y, z))  # NEW
    _invalidate_column(x, y, z)
    return true

# NEW: Cycle shape at a cell (called by hammer)
func cycle_block_shape(cell: Vector3i) -> bool:
    var key := Vector3i(cell.x, cell.y, cell.z)
    if not block_shapes.has(key):
        return false  # Not a player-placed block
    var current := block_shapes[key]
    var next_shape := (current + 1) % Constants.BLOCK_SHAPE_COUNT
    block_shapes[key] = next_shape
    tile_changed.emit(cell.x, cell.y, cell.z)  # Trigger renderer rebuild
    return true

# NEW: Get shape at cell
func get_block_shape(cell: Vector3i) -> int:
    return block_shapes.get(Vector3i(cell.x, cell.y, cell.z), Constants.BLOCK_SHAPE_SQUARE)

# In load_edits() — also load block_shapes (see SaveManager changes)
func load_edits_with_shapes(saved_edits: Dictionary, saved_shapes: Dictionary) -> void:
    edits = saved_edits.duplicate()
    block_shapes = saved_shapes.duplicate()
    # ... existing cache invalidation logic ...
```

### 3. `scripts/world/world_renderer.gd`
**Modify rendering to respect block_shapes:**

```gdscript
# In _push_tile() — check for player-placed shape BEFORE smooth/autotile logic
func _push_tile(x: int, z: int, interior: bool, ...) -> void:
    var tile: int = _tile_cached(x, z)
    var cell_key := Vector3i(x, 0, z)
    
    # NEW: Player-placed block with custom shape?
    if world.block_shapes.has(cell_key):
        var shape: int = world.block_shapes[cell_key]
        if shape != Constants.BLOCK_SHAPE_SQUARE:
            _push_shaped_tile(x, z, tile, shape, verts, uvs, colors, indices)
            return
        # SQUARE shape: force mask 15 (no autotile), skip smooth
        if SMOOTH_BLOCKS and not _piece_origin.is_empty():
            # Draw as plain quad with mask 15
            var variant: int = _variant_for(tile, x, z)
            var uv: Variant = _cell_uv.get(_cell_key(tile, Constants.MASK_COUNT - 1, variant))
            if uv != null:
                _push_quad(Constants.tile_rect(x, z), uv, _tile_color(x, z), verts, uvs, colors, indices)
            return
        else:
            # Legacy path: plain with mask 15
            var variant: int = _variant_for(tile, x, z)
            var uv: Variant = _cell_uv.get(_cell_key(tile, Constants.MASK_COUNT - 1, variant))
            if uv != null:
                _push_quad(Constants.tile_rect(x, z), uv, _tile_color(x, z), verts, uvs, colors, indices)
            return
    
    # ... existing interior/smooth/plain logic ...
```

**Add `_push_shaped_tile()` for half-blocks, slopes, connect:**
```gdscript
# NEW: Draw a tile with a non-square shape using sub-quads
func _push_shaped_tile(x: int, z: int, tile: int, shape: int, verts, uvs, colors, indices) -> void:
    var variant: int = _variant_for(tile, x, z)
    # Use mask 15 (full tile art) as source, clip to shape
    var uv: Variant = _cell_uv.get(_cell_key(tile, Constants.MASK_COUNT - 1, variant))
    if uv == null:
        return
    var uv_rect: Rect2 = uv
    var cell_rect: Rect2 = Constants.tile_rect(x, z)
    var color: Color = _tile_color(x, z)
    
    match shape:
        Constants.BLOCK_SHAPE_HALF_BOTTOM:
            # Bottom 8 pixels
            _push_quad(Rect2(cell_rect.position, Vector2(cell_rect.size.x, cell_rect.size.y * 0.5)),
                      Rect2(uv_rect.position, Vector2(uv_rect.size.x, uv_rect.size.y * 0.5)),
                      color, verts, uvs, colors, indices)
        Constants.BLOCK_SHAPE_HALF_TOP:
            # Top 8 pixels
            _push_quad(Rect2(cell_rect.position + Vector2(0, cell_rect.size.y * 0.5), Vector2(cell_rect.size.x, cell_rect.size.y * 0.5)),
                      Rect2(uv_rect.position + Vector2(0, uv_rect.size.y * 0.5), Vector2(uv_rect.size.x, uv_rect.size.y * 0.5)),
                      color, verts, uvs, colors, indices)
        Constants.BLOCK_SHAPE_SLOPE_LEFT:
            # Triangle: bottom-left to top-right (two triangles)
            _push_triangle(cell_rect, uv_rect, color, verts, uvs, colors, indices, true)
        Constants.BLOCK_SHAPE_SLOPE_RIGHT:
            # Triangle: bottom-right to top-left
            _push_triangle(cell_rect, uv_rect, color, verts, uvs, colors, indices, false)
        Constants.BLOCK_SHAPE_CONNECT:
            # "Actuated" / half-slope — Terraria's hammered slope state
            # Draw as half-block with slope indicator (or just half-block for now)
            _push_quad(Rect2(cell_rect.position, Vector2(cell_rect.size.x, cell_rect.size.y * 0.5)),
                      Rect2(uv_rect.position, Vector2(uv_rect.size.x, uv_rect.size.y * 0.5)),
                      color, verts, uvs, colors, indices)
```

**Add `_push_triangle()` helper:**
```gdscript
func _push_triangle(cell_rect: Rect2, uv_rect: Rect2, color: Color, verts, uvs, colors, indices, slope_left: bool) -> void:
    var base: int = verts.size()
    if slope_left:
        # Bottom-left, bottom-right, top-right
        verts.append(cell_rect.position)
        verts.append(cell_rect.position + Vector2(cell_rect.size.x, 0))
        verts.append(cell_rect.position + cell_rect.size)
        uvs.append(uv_rect.position)
        uvs.append(uv_rect.position + Vector2(uv_rect.size.x, 0))
        uvs.append(uv_rect.position + uv_rect.size)
    else:
        # Bottom-left, bottom-right, top-left
        verts.append(cell_rect.position)
        verts.append(cell_rect.position + Vector2(cell_rect.size.x, 0))
        verts.append(cell_rect.position + Vector2(0, cell_rect.size.y))
        uvs.append(uv_rect.position)
        uvs.append(uv_rect.position + Vector2(uv_rect.size.x, 0))
        uvs.append(uv_rect.position + Vector2(0, uv_rect.size.y))
    for i in 3:
        colors.append(color)
    indices.append(base)
    indices.append(base + 1)
    indices.append(base + 2)
```

**In `_poll_edits()` — also check `block_shapes` for changes:**
```gdscript
# Add watermark for block_shapes
var _shapes_seen: int = 0

func _poll_edits() -> void:
    # ... existing ...
    # NEW: Poll block_shapes changes
    var n_shapes: int = world.block_shapes.size()
    if n_shapes != _shapes_seen:
        if n_shapes < _shapes_seen:
            _blocks.clear()
            _tile_blocks.clear()
            _warming.clear()
            _warming_buf.clear()
            _wall_blocks.clear()
        # Invalidate around all shape keys (simpler: full rebuild of affected blocks)
        for key_v in world.block_shapes.keys():
            var key: Vector3i = key_v
            _invalidate_around(key.x, key.z)
        _shapes_seen = n_shapes
        _light_dirty = true
```

### 4. `scripts/main.gd`
**Continuous Painting — replace single-click with hold logic:**

```gdscript
# Add member variables (after hover_in_reach, line 73)
var _placing: bool = false
var _place_cooldown: float = 0.0
const PLACE_COOLDOWN: float = 0.05  # 20 placements/second max

# In _process(delta) — add continuous placement (after _update_mining)
func _process(delta: float) -> void:
    # ... existing ...
    _update_continuous_placement(delta)

# NEW: Continuous right-click placement
func _update_continuous_placement(delta: float) -> void:
    if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _place_cooldown -= delta
        if _place_cooldown <= 0.0:
            # Check if we're placing a wall item (existing logic)
            var held: ItemDef = _hotbar_item()
            var placing_wall: bool = held != null and ItemRegistry.wall_for_item(held.id) != Constants.WALL_NONE
            if CREATIVE_MODE:
                placing_wall = _hotbar_wall() != Constants.WALL_NONE
            
            if not placing_wall:
                _place_at(hover_cell)
            else:
                _place_wall_at(hover_cell, held.id if held != null else "")
            _place_cooldown = PLACE_COOLDOWN
    else:
        _place_cooldown = 0.0  # Reset on release

# Modify _unhandled_input — REMOVE right-click placement, keep hammer cycle
func _unhandled_input(event: InputEvent) -> void:
    # ... existing creative mode cycle ...
    # ... existing debug menu ...
    
    if event is InputEventMouseButton:
        var mb := event as InputEventMouseButton
        if not mb.pressed:
            return
        
        # Left click handled by mining controller (hold)
        # Right click: NOW handled in _process for continuous placement
        # EXCEPTION: Hammer right-click on placed block cycles shape
        if mb.button_index == MOUSE_BUTTON_RIGHT:
            var held: ItemDef = _hotbar_item()
            if held != null and held.tool_kind == "hammer":
                # Try to cycle shape at hover_cell
                if _try_hammer_cycle(hover_cell):
                    return  # Consumed the click
            # Boss summon items
            if held != null and Bosses.try_use_item(held.id):
                return
            # Wall placement is now in _process, but keep instant for walls
            if held != null and ItemRegistry.wall_for_item(held.id) != Constants.WALL_NONE:
                _place_wall_at(hover_cell, held.id)
                return
            if CREATIVE_MODE and _hotbar_wall() != Constants.WALL_NONE:
                _place_wall_at(hover_cell, "")
                return
            # Block placement moved to _process — do nothing here for blocks

# NEW: Try hammer cycle on player-placed block
func _try_hammer_cycle(cell: Vector3i) -> bool:
    if cell.x < -1000:
        return false
    if not world.edits.has(Vector3i(cell.x, 0, cell.z)):
        return false  # Not player-placed
    if not hover_in_reach:
        return false
    if world.cycle_block_shape(Vector3i(cell.x, 0, cell.z)):
        # Play hammer sound
        if audio_manager != null:
            audio_manager.play_sfx("hammer_hit", Constants.tile_rect(cell.x, cell.z).get_center())
        return true
    return false

# REMOVE the block placement branch from _place_at()'s right-click handling
# (keep wall placement, boss items)
```

### 5. `scripts/core/save_manager.gd`
**Extend save format for block_shapes:**

**edits.bin format v2:**
```
"VXED" + uint32 version(2) + uint32 tile_edit_count + tile_records
+ uint32 shape_count + shape_records (int32 x, int32 y, int16 z, uint8 shape)
```

**Changes:**
```gdscript
const EDITS_VERSION := 2  # Bump from 1
const SHAPE_RECORD_BYTES := 10  # int32 x, int32 y, int16 z, uint8 shape (padded to 10)

static func _decode_edits(raw: PackedByteArray) -> Dictionary:
    # ... existing header parsing ...
    if version == 1:
        # Old format: only tile edits
        # ... existing decode loop ...
        return {"edits": out, "shapes": {}}
    elif version == 2:
        # New format: tile edits + shapes
        var edits_out: Dictionary = {}
        var shapes_out: Dictionary = {}
        var at := HEADER_BYTES
        for i in tile_count:
            # ... decode tile edit ...
        # Read shape count
        var shape_count := int(raw.decode_u32(at))
        at += 4
        if raw.size() < at + shape_count * SHAPE_RECORD_BYTES:
            push_error("...")
            return {"edits": {}, "shapes": {}}
        for i in shape_count:
            var x := _to_signed(int(raw.decode_u32(at)), 32)
            var y := _to_signed(int(raw.decode_u32(at + 4)), 32)
            var z := _to_signed(int(raw.decode_u16(at + 8)), 16)
            var shape := int(raw.decode_u8(at + 10))
            shapes_out[Vector3i(x, y, z)] = shape
            at += SHAPE_RECORD_BYTES
        return {"edits": edits_out, "shapes": shapes_out}

static func pack_edits(edits: Dictionary, shapes: Dictionary) -> PackedByteArray:
    # Write version 2 format with both edits and shapes
    var out := PackedByteArray()
    var total_size := HEADER_BYTES + edits.size() * RECORD_BYTES + 4 + shapes.size() * SHAPE_RECORD_BYTES
    out.resize(total_size)
    # ... write header, tile edits ...
    # Write shape count
    out.encode_u32(at, shapes.size())
    at += 4
    for key in shapes.keys():
        var cell: Vector3i = key
        out.encode_u32(at, cell.x)
        out.encode_u32(at + 4, cell.y)
        out.encode_u16(at + 8, cell.z)
        out.encode_u8(at + 10, shapes[key])
        at += SHAPE_RECORD_BYTES
    return out

# In load_into():
static func load_into(game: Node, folder: String) -> Error:
    # ...
    var edits_data := read_edits(folder)  # Returns {"edits": {}, "shapes": {}}
    world.load_edits_with_shapes(edits_data.edits, edits_data.shapes)
    # ...

# In save():
static func save(game: Node) -> Error:
    # ...
    var edits_err := write_edits(folder, world.edits, world.block_shapes)
    # ...
```

### 6. `scripts/entities/mining_controller.gd`
**Allow hammer to cycle shapes on right-click (already handled in main.gd, but ensure hammer doesn't try to "mine" the block):**

No changes needed — hammer right-click is now handled in `main.gd:_unhandled_input` before mining controller sees it. Mining controller only runs on left-click hold.

---

## Implementation Order

1. **Constants** — Add shape enums to `constants.gd`
2. **WorldData** — Add `block_shapes` dict, `cycle_block_shape()`, `get_block_shape()`, update `place()`, `dig()`, `load_edits_with_shapes()`
3. **WorldRenderer** — Add shape-aware rendering (`_push_shaped_tile`, `_push_triangle`), modify `_push_tile`, update `_poll_edits`
4. **SaveManager** — Bump `EDITS_VERSION`, update `_decode_edits`, `pack_edits`, `read_edits`, `write_edits`, `load_into`, `save`
5. **Main** — Move block placement to `_process` with cooldown, add `_try_hammer_cycle`, modify `_unhandled_input`
6. **Testing** — Verify: continuous placement, square rendering, hammer cycling, save/load persistence

---

## Edge Cases & Validation

| Scenario | Expected Behavior |
|----------|-------------------|
| Hold RMB on empty air with block in hand | Places block every 0.05s while hovering valid cells |
| Release RMB | Stops placing immediately |
| Place block on generated terrain | Block is square (mask 15), tracked in `edits` + `block_shapes` |
| Place block on background wall | Allowed (wall is behind, block in front) |
| Hammer RMB on generated block | No effect (not in `block_shapes`) |
| Hammer RMB on player-placed block | Cycles shape, plays sound, persists in save |
| Hammer LMB on wall | Mines wall (existing behavior) |
| Dig player-placed block | Removes from `edits` AND `block_shapes` |
| Save & reload world | Block shapes restored, rendering correct |
| Stack blocks vertically | Each gets independent shape |
| Place block adjacent to different material | No autotile fusion (mask 15 = no connections) |

---

## Open Questions

1. **Collision** — Shaped blocks (half, slope) currently only affect rendering. Should collision also change?
   - *Recommendation*: **Phase 1 = rendering only**. Collision changes require `VortexPlayer` physics updates and are a separate task.

2. **Connect shape (5)** — What does "connect" look like visually?
   - *Recommendation*: Render as half-block for now. Full Terraria "actuated" state needs wire logic.

3. **Cooldown value** — 0.05s (20/sec) feels good? Terraria is ~15/sec.
   - *Recommendation*: Start at 0.05s, tune via playtest.

4. **Shape preview** — Show ghost of next shape while hammer hovers?
   - *Recommendation*: Defer to polish phase. Core cycling works without.

5. **Sound** — Use existing `hammer_hit` or add new?
   - *Check*: `audio_catalog.json` has hammer sounds. Use `audio_manager.play_sfx("hammer_hit", ...)`.

---

## Acceptance Criteria

- [ ] Hold RMB → places blocks continuously at 20/sec max while cursor over valid empty cells
- [ ] Release RMB → placement stops instantly
- [ ] Player-placed blocks render as perfect squares (no autotile blending with neighbours)
- [ ] Hammer RMB on player-placed block cycles through 6 shapes
- [ ] Shape persists across save/load
- [ ] Hammer LMB still mines walls
- [ ] Digging a shaped block removes it cleanly
- [ ] No regression: generated world blocks still autotile/smooth normally

---

## Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Save format bump breaks old saves | Medium | High | Version check in `_decode_edits` returns empty for v2+ on v1 build; v2 reads v1 gracefully |
| Renderer performance with shape checks | Low | Medium | `_push_tile` check is one dict lookup; shapes are rare (only player-placed) |
| Hammer cycle conflicts with wall placement | Low | Low | Wall placement requires wall item in hand; hammer has no wall item mapping |
| Continuous placement places inside player | Low | Medium | `_place_at` already checks `_overlaps_player()` |

---

## Files to Modify (Summary)

1. `scripts/core/constants.gd` — Shape constants
2. `scripts/world/world_data.gd` — `block_shapes` dict, cycle/get/load logic
3. `scripts/world/world_renderer.gd` — Shape-aware rendering, `_push_shaped_tile`, `_push_triangle`, poll shapes
4. `scripts/core/save_manager.gd` — Version 2 edits format with shapes
5. `scripts/main.gd` — Continuous placement in `_process`, hammer cycle in `_unhandled_input`

No new files needed. All changes are additive/backward-compatible.