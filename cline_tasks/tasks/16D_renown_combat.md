# Task 16D — Renown × combat: kills, life/mana/defense/damage/speed perks

**Part 4 of the Renown pack.** **Needs:** 16C committed **and** the combat pack's 11A + 11B committed (`PlayerCombat`, `Health`, `Combat.hit`, `Combat.enemy_killed`, `_on_enemy_killed` in main.gd). If 11A or 11B isn't in yet: STOP, this task waits.

## What this adds
- **Kills earn Renown**: ¼ of the enemy's max life × the depth multiplier (a surface slime = 6.5).
- **Rank perks reach the body**: max life (+10 at Silver, Emerald, Iron Sentinel, Keeper of the Wells), max mana (+10 at Gold, Sapphire, Starbound), defense (+2 at Obsidian, +2 at Iron Sentinel), damage (+3% at Ruby and Starbound, player attacks only), move speed (+5% at Ascendant). New max life also fills the new hearts.
- Perks are always recomputed from the base values (they never stack, however often Renown changes). When task 15a's stats pipeline arrives, this code moves into it.

## Copy
| Copy from `cline_tasks/files/step16d/` | to |
|---|---|
| `tests/renown_combat_probe.gd` | `tests/renown_combat_probe.gd` |

## Wiring
### scripts/main.gd
1. `_build_player()`: right after the 11A lines `player_combat.respawn_point = player.position` / `player.add_child(player_combat)`:
   ```gdscript
   	var renown: Node = _renown()
   	if renown != null:
   		renown.connect("changed", _apply_renown_perks)
   		_apply_renown_perks()
   ```
2. `_on_enemy_killed(enemy, drops)` (added by 11B): right after its `var cell := ...` line:
   ```gdscript
   	var renown: Node = _renown()
   	if renown != null:
   		renown.call("on_enemy_killed", int(enemy.get("max_hp")), _depth_at(cell.x, cell.z))
   ```
3. Right above `func _overlaps_player(` (below 16A's `_is_player_placed`):
   ```gdscript
   # Renown rank perks on the player's body (task 16D): max life, max mana,
   # defense. Base values are read once from PlayerCombat, so perks never stack.
   # Task 15a's stats pipeline takes this over later.
   var _combat_base: Dictionary = {}

   func _apply_renown_perks() -> void:
   	var renown: Node = _renown()
   	if renown == null or player_combat == null or player_combat.health == null:
   		return
   	var h: Health = player_combat.health
   	if _combat_base.is_empty():
   		_combat_base = {"max_hp": player_combat.max_hp, "max_mana": player_combat.max_mana, "defense": h.defense}
   	var hp_max: int = int(_combat_base["max_hp"]) + int(renown.call("stat_bonus", "max_life"))
   	var grow: int = hp_max - h.max_hp
   	player_combat.max_hp = hp_max
   	h.max_hp = hp_max
   	if grow > 0:
   		h.heal(grow)
   	h.hp = mini(h.hp, hp_max)
   	player_combat.max_mana = int(_combat_base["max_mana"]) + int(renown.call("stat_bonus", "max_mana"))
   	player_combat.mana = minf(player_combat.mana, float(player_combat.max_mana))
   	h.defense = int(_combat_base["defense"]) + int(renown.call("stat_bonus", "defense"))
   ```

### scripts/entities/player.gd
1. Right above `func _horizontal(delta: float) -> void:`:
   ```gdscript
   # Walk speed with the Renown move-speed perk (task 16D; 15a's stats take over later).
   func move_speed() -> float:
   	var renown: Node = get_node_or_null("/root/Renown")
   	if renown == null:
   		return WALK_SPEED
   	return WALK_SPEED * (1.0 + float(renown.call("stat_bonus", "move_speed")))
   ```
2. In `_horizontal()`, the line `var speed: float = WALK_SPEED` becomes `var speed: float = move_speed()`.

### scripts/combat/combat.gd — `hit()` (the ONE damage path), right after `if h == null: return 0`
```gdscript
	if info.team == DamageInfo.Team.PLAYER:
		var renown: Node = get_node_or_null("/root/Renown")
		if renown != null:
			info.amount = roundi(float(info.amount) * (1.0 + float(renown.call("stat_bonus", "damage"))))
```
This is the only damage change, inside `Combat.hit()` as `.clinerules` requires. Enemy attacks are untouched (the probe checks it).

### cline_tasks/tools/run_tests.sh — add one row inside the `TESTS="..."` list, as its new last row (the closing `"` moves to the end of the new row)
```
renown_combat_probe:13:16D
```

STOP if: `_on_enemy_killed` or the `player_combat` lines aren't in main.gd; `Combat.hit()` doesn't start with the `health` lookup shown; `_horizontal()` has no `var speed: float = WALK_SPEED` line (11C or another task changed it). Show the function, propose the spot, wait.

## Done when
- `run_tests.sh` → `ALL GREEN`, `renown_combat_probe` PASS=13, FAIL=0, `combat_probe_a` / `combat_probe_b` (and 11C/12 if in) exactly as before, everything else as before.
- F5: kill a slime → "+6.5 Renown". Debug "defeat the next gate boss" ×4 + "Renown +500" until Starbound: 130 max life (the hearts grow) and 130 max mana.

## Commit message
`renown: combat Renown and rank perks on life, mana, defense, damage, speed (Task 16D)`
