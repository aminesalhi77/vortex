# Task 11C — Every weapon attacks

**Part 3 of the combat system. Replaces task 10 Part B.** **Needs:** 11B committed and task 10A applied (the 208 weapons as items + `data/weapons_catalog.json` + `assets/weapons/<class>/<id>/`).
**Doesn't touch:** `world_renderer.gd`, the light grid, autotiling, tiles, any art PNG.

## What this adds
- `WeaponCatalog`: reads `weapons_catalog.json` (task 10A) and the 72 basic item weapons from `ItemRegistry`, and turns each into one attack "rig" with numbers: **swing, thrust, shoot, cast, beam, nova, eruption, summon, whip**.
  - Families are recognised from the rig/class/name words: scythes throw a crescent, hammers slam a shockwave, shotguns spread 5 pellets, repeaters fire bursts of 3, launchers explode, chakrams come back, wands/staffs/scepters/tridents/scrolls/meteors/rain each behave differently, tomes channel a beam, summons stay beside you (max 2), whips lash up to 88 px.
  - Your catalog's own numbers win (damage, use time, knockback, mana, reach). Item `attack_speed` and `reach` (in tiles) from `items_catalog.json` are understood. Field `cls` / `weapon_class` = class.
  - **The catalog's `rig.kind` decides the attack** (October 2 fix): the 15 Armory kinds map onto the 9 rigs (`WeaponCatalog.KIND_RIGS`: slam→swing, throw→shoot, meteor/rain/radial/cloud→cast, erupt→eruption, …). So the 4 orbs do their nova, "Shard Sword" swings, halberds swing. Censers fire their `cloud_fx` as a slow cloud that never turns upside down.
- `PlayerAttack` on the player: aims at the mouse, left-click attacks when a weapon is in the hotbar, draws the weapon in the hand (swords diagonal, guns/crossbows/launchers horizontal, bows upright, tomes flat; flipped when aiming left, never upside down), spends mana via `PlayerCombat`.
- `Projectile` (sub-steps so fast shots never skip through tiles or enemies; uses the weapon's projectile sheet) and `Minion` (uses the weapon's minion sheet).
- Effects are code-drawn arcs/flashes for now. Task 12 swaps in each weapon's own animation sheets.

## The code is finished and tested — copy it
| Copy from `cline_tasks/files/step11c/` | to |
|---|---|
| `scripts/combat/weapon_catalog.gd` | `scripts/combat/weapon_catalog.gd` |
| `scripts/combat/player_attack.gd` | `scripts/combat/player_attack.gd` |
| `scripts/combat/projectile.gd` | `scripts/combat/projectile.gd` |
| `scripts/combat/minion.gd` | `scripts/combat/minion.gd` |
| `tests/combat_probe_c.gd` | `tests/combat_probe_c.gd` |

`scripts/combat/projectile.gd` may exist as an empty placeholder (0 bytes) if task 03 wasn't run: overwrite it. If it has content: STOP.

## Step 1 — find task 10A's catalog (read only)
Run `grep -rn "weapons_catalog" scripts/ tests/ | head` and `ls data assets/weapons 2>/dev/null | head`.
- Expected on your project: `data/weapons_catalog.json` (with `res://` sprite paths). `WeaponCatalog.CATALOG_PATHS` already tries `res://data/weapons_catalog.json`, `res://data/weapons/weapons_catalog.json` and `res://assets/weapons/weapons_catalog.json`. If 10A put it somewhere else, add that path **first** in `CATALOG_PATHS`. This is the only edit allowed inside the copied files.
- Sprite paths in the catalog are relative (`ember_cleaver/icon.png`). They're tried against the catalog's own folder, then `SHEET_ROOTS`. `combat_probe_c` checks every sheet resolves. If it reports missing files, add the right folder to `SHEET_ROOTS`.
- If there is no catalog at all (10A not applied): STOP and tell the user to run 10A first.

## Step 2 — wiring, main.gd
1. Under the other `var` lines:
   ```gdscript
   var player_attack: PlayerAttack
   ```
2. At the end of `_build_player()`, after the PlayerCombat lines from 11A:
   ```gdscript
   	player_attack = PlayerAttack.new()
   	player_attack.name = "PlayerAttack"
   	player.add_child(player_attack)
   ```
3. Replace the body of `_update_mining(delta)` so a weapon in the hand attacks instead of mining. Keep any line your version has that isn't shown here (for example 10A's grip code), and keep the order:
   ```gdscript
   func _update_mining(delta: float) -> void:
   	if mining == null:
   		return
   	mining.player_position = player.position if player != null else Vector2.ZERO
   	mining.set_tool(_hotbar_item())
   	# A weapon in the hand attacks (PlayerAttack) instead of mining.
   	var held: ItemDef = _hotbar_item()
   	var held_id: String = held.id if held != null else ""
   	var fighting: bool = WeaponCatalog.is_weapon(held_id)
   	var dead: bool = player_combat != null and player_combat.dead
   	if player_attack != null:
   		player_attack.held_id = held_id
   		player_attack.ui_blocking = crafting_ui != null and crafting_ui.visible
   	mining.update(delta, hover_cell, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not fighting and not dead)
   	if player != null:
   		# PlayerAttack draws the weapon while it attacks, so the hand sprite hides.
   		var attacking: bool = player_attack != null and player_attack.is_attacking()
   		player.set_held("" if attacking else held_id, mining.holding)
   ```
4. Optional: if `GameSession` stores the class chosen in the character menu (search `game_session.gd` for "class"), set `player_attack.player_class` to `"warrior"`, `"ranger"`, `"mage"` or `"summoner"` once in `_build_player()`. Matching class = +15% damage. If it isn't stored, skip this.

## Done when
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` prints `ALL GREEN`, with `combat_probe_c` PASS=25, FAIL=0 (it must find ≥ 200 catalog weapons, every one of the 9 rigs, and every weapon attacking the way its `rig.kind` says), and every older test unchanged, `perf_walk` within 10%.
- Visual: copy `cline_tasks/tools/combat_shots.gd` to `tests/combat_shots.gd` and run it WITHOUT --headless: `GODOT --path . -s res://tests/combat_shots.gd`. Open `screenshots_now/combat_*.png` next to `cline_tasks/reference/combat/attacks_1_melee.png`, `attacks_2_ranged_magic.png`, `attacks_3_beam_nova_summon_whip.png` and `attacks_4_aiming_left.png`. Those were taken from your game **after task 12**, so expected differences now are: code-drawn arcs, rings and flashes instead of the sheet animations (slashes, nova ring, eruption pillar, muzzle flashes come in task 12), and your own sky background. Same weapon in the hand by its grip, same shots, beam, cloud, minions.
  FAILURE: weapons upside down when aiming left, weapon floating away from the hand, no projectile sprite (just a dot) for a weapon that has a `projectile` sheet, the pickaxe stops mining.
- Tell the user to press F5, F8 for weapons, F9 for slimes, and try a sword, a bow, a staff (stars drain), a tome, a summon staff and a whip. Then switch to the pickaxe: mining works as before.

## Commit message
`combat: every weapon attacks - swing/thrust/shoot/cast/beam/nova/summon/whip (Task 11C)`
