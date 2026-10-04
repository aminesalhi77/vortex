# Task 16A — Renown core: ranks, levels, earning, boss seals

**Part 1 of the Renown pack (16A → 16B → 16C → 16D).** Design: `cline_tasks/README_renown.md`.
**Needs:** nothing from the queue. Works before or after the combat pack (11A–12). **Doesn't touch:** `world_renderer.gd`, the light grid, autotiling, tiles, world generation, any existing art.

## What this adds
- `Renown` autoload (`scripts/core/renown.gd`): 15 ranks × 3 stars = 45 levels. Renown comes from **mining** (natural tiles; ores pay more; deeper pays more), **woodcutting**, **building** (new blocks above your record), **treasure chests**, **crafting** (first time per recipe), **depth records** (every 25 tiles deeper than ever), and later **combat, bosses and discoveries** (16D, 14l).
- **Boss seals**: the level stops at 12 / 21 / 30 / 36 / 42 until The Buried King / The Choir / The Rotmother / The Mouth's Keeper / The Mouth fall. Renown earned while sealed is kept and spent when the seal breaks.
- **No farming**: mining a block you placed gives nothing, and re-placing blocks only pays above your best count.
- **Rank perks** (small; the gear stays the main power): +15% mining speed and +1 tile reach work in this task (`mining_controller.gd`); life, mana, defense, damage and move speed come in 16D.
- `data/renown.json`: every number (curve, ranks, perks, seals, sources). Modders and balancing edit only this file.
- 45 badge PNGs (`assets/ui/renown/rank_NN_<id>_{32,64,96}.png`), cut from the user's reference sheet by `cline_tasks/art_tools/renown_badges.py`.
- Debug menu (`*`): "Renown +500" and "Renown: defeat the next gate boss".

## The code is finished and tested — copy it
Compiled and tested with Godot 4.7.2 on a copy of the October 2 project, before and after the combat pack (11A + 11B). **Copy byte for byte; don't rewrite, reformat or "improve".**

| Copy from `cline_tasks/files/step16a/` | to |
|---|---|
| `scripts/core/renown.gd` | `scripts/core/renown.gd` |
| `data/renown.json` | `data/renown.json` |
| `tests/renown_probe.gd` | `tests/renown_probe.gd` |
| `assets/ui/renown/` (45 PNG files) | `assets/ui/renown/` |

If a destination exists and is not empty: STOP and show it.

## Wiring (small edits, exactly these; TABS only)

### project.godot — under `[autoload]`, right after the `InputBindings=` line
```
Renown="*res://scripts/core/renown.gd"
```

### scripts/main.gd
1. In `_ready()`, right after `chunk_manager = ChunkManager.new(world)`:
   ```gdscript
   	var renown: Node = _renown()
   	if renown != null:
   		var saved: Variant = GameSession.character_draft.get("renown", {})
   		renown.call("start", saved if saved is Dictionary else {})
   ```
2. `_on_tile_broken(cell, tile)`: the first line of the function becomes the `was_placed` line, and the Renown call goes right after the `world.dig` check:
   ```gdscript
   	var was_placed: bool = _is_player_placed(cell)
   	if not world.dig(cell.x, 0, cell.z):
   		return
   	var renown: Node = _renown()
   	if renown != null:
   		renown.call("on_tile_mined", Constants.tile_name(tile), _depth_at(cell.x, cell.z), was_placed)
   ```
3. `_on_tree_felled(cell)`: at the end, after the `_spawn_drop(...)` line:
   ```gdscript
   	var renown: Node = _renown()
   	if renown != null:
   		renown.call("on_tree_felled")
   ```
4. `_place_at(cell)`: inside `if world.place(...)`, right after `player.inventory.remove_item(item_id, 1)` (and its `if`):
   ```gdscript
   		var renown: Node = _renown()
   		if renown != null:
   			renown.call("on_tile_placed")
   ```
5. `_update_hud()`: right after `var p: Vector2 = player.get_tile_pos()`:
   ```gdscript
   	var renown: Node = _renown()
   	if renown != null:
   		renown.call("on_depth", _depth_at(int(floor(p.x)), player.current_z))
   ```
6. `_toggle_debug_menu()`: after the last `_debug_menu.add_option(...)` line:
   ```gdscript
   		_debug_menu.add_option("Renown +500", _debug_renown_add.bind(500.0))
   		_debug_menu.add_option("Renown: defeat the next gate boss", _debug_renown_gate)
   ```
7. New functions. Put these two right above `func _debug_full_heal()`:
   ```gdscript
   func _debug_renown_add(amount: float) -> void:
   	var renown: Node = _renown()
   	if renown != null:
   		renown.call("award", "debug", amount, "debug menu")


   func _debug_renown_gate() -> void:
   	var renown: Node = _renown()
   	if renown == null:
   		return
   	var gate: Dictionary = renown.call("current_gate")
   	if gate.is_empty():
   		var caps: Array = (renown.get("data") as Dictionary).get("caps", [])
   		var bosses: Dictionary = renown.get("bosses")
   		for g: Variant in caps:
   			if not bosses.has(str((g as Dictionary)["boss"])):
   				gate = g
   				break
   	if not gate.is_empty():
   		renown.call("boss_defeated", str(gate["boss"]))
   ```
   and these three right above `func _overlaps_player(`:
   ```gdscript
   # Renown (task 16A). Reached by path so main.gd still runs without the autoload.
   func _renown() -> Node:
   	return get_node_or_null("/root/Renown")


   # Tiles below the local surface (0 at or above it).
   func _depth_at(x: int, z: int) -> int:
   	return maxi(0, world.get_surface_z(x, 0) - z)


   # True when the tile in this cell was put there by the player, not the world.
   func _is_player_placed(cell: Vector3i) -> bool:
   	var key := Vector3i(cell.x, 0, cell.z)
   	return world.edits.has(key) and int(world.edits[key]) != Constants.T_AIR
   ```

### scripts/entities/treasure_chest.gd — in `_open()`, inside `if world != null:` after `world.set_chest_opened(cell)`
```gdscript
		var renown: Node = get_node_or_null("/root/Renown")
		if renown != null:
			renown.call("on_chest_opened", maxi(0, world.get_surface_z(cell.x, 0) - cell.z))
```

### scripts/ui/crafting_ui.gd — in `_on_craft_pressed()`, inside `if made > 0:` after the `print(...)` line
```gdscript
		var renown: Node = get_node_or_null("/root/Renown")
		if renown != null:
			renown.call("on_crafted", _selected_recipe.id)
```

### scripts/entities/mining_controller.gd
1. `break_time()`: replace the last three lines
   ```gdscript
   	if tool_kind == kind:
   		return base / maxf(tool_power, 0.01)
   	return base
   ```
   with
   ```gdscript
   	var speed: float = 1.0 + _renown_bonus("mining_speed")
   	if tool_kind == kind:
   		return base / maxf(tool_power, 0.01) / speed
   	return base / speed
   ```
2. `is_in_reach()`: replace its last line `return dx <= MAX_MINING_REACH and dy <= MAX_MINING_REACH` with
   ```gdscript
   	var reach: float = MAX_MINING_REACH + _renown_bonus("reach") * float(Constants.TILE_W)
   	return dx <= reach and dy <= reach
   ```
3. Below `is_in_reach()`:
   ```gdscript
   # Renown rank perks (task 16A). Task 15a's stats pipeline takes these over later.
   func _renown_bonus(stat: String) -> float:
   	var renown: Node = get_node_or_null("/root/Renown")
   	if renown == null:
   		return 0.0
   	return float(renown.call("stat_bonus", stat))
   ```

### cline_tasks/tools/run_tests.sh — add one row inside the `TESTS="..."` list, as its new last row (the closing `"` moves to the end of the new row; keep every existing row)
```
renown_probe:59:16A
```

### STOP rules for the wiring
- An anchor line above isn't there (main.gd changed since): STOP, show the function, propose the equivalent spot, wait.
- **`world.edits` doesn't exist** (14a may have changed how WorldData stores player edits): STOP and show WorldData's `dig()` and `place()`. The fix is one query in WorldData, `is_player_placed(x, z) -> bool`, used by `_is_player_placed()`. Don't guess it.
- `world.get_surface_z(x, 0)` doesn't exist or means something else after 14a: STOP and show it.

## Later hooks (not in this task; already supported by `Renown`)
- **Save/load (07):** save `Renown.to_dict()` with the character (`GameSession.character_draft["renown"]` today, the character block of design 15a later) and restore by putting it back there before `main.tscn` loads. `start()` reads it.
- **Biomes (14l):** on `biome_changed`, call `Renown.discover("biome", biome_id)`. Wells: `discover("well", id)`. Sky islands: `discover("sky_island", id)`. Structures (14j): `discover("structure", id)`.
- **Bosses:** each boss calls `Renown.boss_defeated("<id>")` on death. Ids: `buried_king`, `the_choir`, `rotmother`, `mouths_keeper`, `the_mouth`; optional bosses use their own id (3,000 first-kill Renown).
- **Stats (15a):** `PlayerStats` reads `Renown.stat_bonus(stat)` as source `"renown"`; the small perk code in `mining_controller.gd` (and 16D's in main.gd/player.gd) is then removed.

## Done when
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` prints `ALL GREEN`, with `renown_probe` PASS=59, FAIL=0, every older test exactly as before, `perf_walk` within 10% of before, boot with no SCRIPT ERROR. (One mined tile costs ~11 µs in Renown; the probe fails above 50 µs.)
- Tell the user to press F5: nothing visible changes yet (the HUD is 16B). Open the debug menu (`*`): "Renown +500" and "Renown: defeat the next gate boss" exist and print nothing alarming.

## Commit message
`renown: ranks, levels, earning, boss seals, mining perks (Task 16A)`
