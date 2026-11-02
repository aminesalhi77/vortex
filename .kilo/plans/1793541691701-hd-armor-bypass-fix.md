# Rails Pack Implementation Plan — cline_tasks_rails — COMPLETE

All 3 tasks (R1, R2, R3) applied + Wells of Vael removed from world generation.

## Summary of Changes

### New files created (9)
| Path | Task | Purpose |
|------|------|---------|
| `scripts/world/rail_shapes.gd` | R1 | Rail geometry: shapes, heights, connectivity, forks, auto-shape |
| `scripts/world/rail_layer.gd` | R1 | HD rail drawing layer |
| `scripts/entities/minecart_rider.gd` | R2 | MinecartRider state machine |
| `scripts/world/gen/passes/p26_rail_plan.gd` | R3 | Planner pass "rail_plan" |
| `scripts/world/gen/passes/p27_railways.gd` | R3 | Stamper pass "railways" |
| `scripts/items/structure_loot.gd` | R3 | StructureLoot stub class |
| `scripts/entities/enemy_sprite_frames.gd` | R3 | EnemySpriteFrames stub class |
| `tools/make_rail_art.py` | R1 | Rail art generation tool |
| `.kilo/plans/1793541691701-hd-armor-bypass-fix.md` | — | This plan |

### Data files modified (2)
| Path | Task | Change |
|------|------|--------|
| `data/items_catalog.json` | R1 | +12 items (rails, carts) |
| `data/recipes.json` | R1 | +11 recipes |

### Asset files created (37)
| Path | Count |
|------|-------|
| `assets/sprites/rails/rails_hd.png` | 1 |
| `assets/sprites/minecarts/*_back.png` | 8 |
| `assets/sprites/minecarts/*_front.png` | 8 |
| `assets/sprites/minecarts/*_wheel.png` | 8 |
| `assets/items/*.png` | 12 |

### Existing files edited (14)
| File | Task | Change |
|------|------|--------|
| `scripts/core/constants.gd` | R1 | Rail tile IDs 109-118, palette, hardness, tile_name, is_rail(), is_solid guard |
| `scripts/world/world_renderer.gd` | R1 | Alias rail ids to air in tile buffers |
| `scripts/world/gen/world_grid.gd` | R1+R3 | rail_cells, chest_loot fields |
| `scripts/items/item_registry.gd` | R1 | TILE_ITEMS rail mappings |
| `scripts/main.gd` | R1+R2+R3 | rail_layer field, setup, notify, place_at logic, helpers, boarding, HUD, legacy saves |
| `scripts/entities/player.gd` | R2 | minecart field, physics branch, input, build |
| `scripts/core/input_bindings.gd` | R2 | "minecart": KEY_B |
| `scripts/world/gen/passes/p01_reset.gd` | R3 | Clear chest_loot, rail_cells |
| `scripts/entities/treasure_chest.gd` | R3 | chest_loot in _spawn_loot |
| `scripts/world/world_data.gd` | R3 | RAILWAY_PASSES, gen_version, disabled_passes |
| `scripts/core/save_manager.gd` | R3 | gen_version in save data |
| `scripts/world/gen/world_generator.gd` | R3+wells | Register railway passes, wells: 2 → 0 |
| `scripts/world/gen/worldgen_config.gd` | R3 | GEN_VERSION 13→14, RAILWAYS_GEN_VERSION, RAIL_* constants |

### Wells of Vael removed
Set `"wells": 2` → `"wells": 0` in `scripts/world/gen/world_generator.gd` pass config, so no wells generate in new worlds.

### Compilation
Godot headless compiles with zero errors.