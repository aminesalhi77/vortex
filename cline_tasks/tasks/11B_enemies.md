# Task 11B — First enemy: slimes, spawner, drops

**Part 2 of the combat system. Replaces task 06.** **Needs:** 11A committed.
**Doesn't touch:** `world_renderer.gd`, the light grid, autotiling, tiles, any art PNG.

## What this adds
- `Enemy` base class (gravity + tile collision through `Combat.move_box`, contact damage, hit flash, drops) and `Slime`: hops toward the player within 30 tiles, squashes when it lands, drawn in code (no art files). Hops keep their sideways speed in the air, so slimes climb 1–3 tile steps.
- `EnemySpawner`: a slime every 3.5 s just off-screen (26–40 tiles away), max 6. Colour and strength by depth below the local surface: green (surface) → blue (25+) → purple (140+) → orange (320+).
- Killed slimes drop **gel** (already in `items_catalog.json`, with its icon) through main.gd's `_spawn_drop`, the same function mined blocks use.
- **Bug fix found while testing:** `DroppedItem._fall()` falls to `world.get_top_solid_z()`, the top of the whole column. A drop inside a cave therefore rises through the rock to the surface, and the player underground can never pick it up (this already happens to mined ore today). 11B makes drops land on the first solid tile below them.
- **F9** (debug) spawns a slime in front of the player.

## The code is finished and tested — copy it
| Copy from `cline_tasks/files/step11b/` | to |
|---|---|
| `scripts/combat/enemy.gd` | `scripts/combat/enemy.gd` |
| `scripts/combat/slime.gd` | `scripts/combat/slime.gd` |
| `scripts/combat/enemy_spawner.gd` | `scripts/combat/enemy_spawner.gd` |
| `tests/combat_probe_b.gd` | `tests/combat_probe_b.gd` |

Don't rewrite or reformat them. If a destination exists and is not empty: STOP and show it.
Note: there may still be an empty placeholder `scripts/entities/enemy.gd` (task 03 deletes it). It has no `class_name`, so it doesn't clash. Leave it.

## Wiring — main.gd
1. At the end of `_build_entities()`:
   ```gdscript
   	var spawner: Node = preload("res://scripts/combat/enemy_spawner.gd").new()
   	spawner.name = "EnemySpawner"
   	add_child(spawner)
   	Combat.enemy_killed.connect(_on_enemy_killed)
   ```
2. A new function, next to `_spawn_drop()`:
   ```gdscript
   # A slime (or any enemy) died: drop its loot like a mined block.
   func _on_enemy_killed(enemy: Node2D, drops: Array) -> void:
   	var p: Vector2 = enemy.global_position
   	var cell := Vector3i(floori(p.x / Constants.TILE_W), 0, ceili(-(p.y - 1.0) / Constants.TILE_H))
   	for d: Variant in drops:
   		var drop: Dictionary = d
   		_spawn_drop(String(drop["id"]), cell, int(drop["count"]))
   ```
3. F9 in `_unhandled_input()`. Task 10A added an F8 branch guarded by `DEV_WEAPON_KEY`: put F9 right after it **with the same guard**, i.e. the code below with `OS.is_debug_build()` replaced by `DEV_WEAPON_KEY` and the keycode test written like the F8 one (`(event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_F9`). Only if there is no F8, add this at the top of `_unhandled_input()`:
   ```gdscript
   	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
   			and (event as InputEventKey).keycode == KEY_F9:
   		var spawner: Node = get_node_or_null("EnemySpawner")
   		if spawner != null and player != null:
   			var dir: float = -1.0 if player.facing.x < 0.0 else 1.0
   			spawner.call("spawn_slime", player.global_position + Vector2(48.0 * dir, -2.0))
   		return
   ```

## Fix — scripts/entities/dropped_item.gd
In `_fall()`, replace the line
```gdscript
	var target: float = float(world.get_top_solid_z(tile_x, 0))
```
with
```gdscript
	var target: float = float(_ground_z())
```
and add this function below `_fall()`:
```gdscript
# The first solid tile at or below the drop, so a drop in a cave lands on the
# cave floor instead of rising to the surface. Falls back to the column top.
func _ground_z() -> int:
	var z: int = int(ceilf(tile_z))
	for i in 256:
		if z - i < 0:
			break
		if Constants.is_solid(world.get_tile(tile_x, 0, z - i)):
			return z - i
	return world.get_top_solid_z(tile_x, 0)
```
If `_fall()` doesn't look like that (someone changed it): STOP and show it.

## Done when
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` prints `ALL GREEN`, with `combat_probe_b` PASS ≥ 12, FAIL=0, `combat_probe_a` unchanged, every older test unchanged, `perf_walk` PASS within 10% of before.
  - perf_walk: if the spawner makes it fail, that is a real problem (slimes too slow). STOP and report; don't disable the spawner to pass.
  - `gameplay_probe` checks mining drops: they must still pass with the dropped_item fix.
- Tell the user to press F5: walk around until slimes come (or press F9), let one touch you (a heart empties, you blink), dig 30 tiles down and break some ore in a cave: the drop stays in the cave and you can pick it up.

## Commit message
`combat: slimes, spawner, enemy drops, F9, drops land in caves (Task 11B)`
