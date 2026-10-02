# Task 12 — Weapon animations (the Armory sheets in the game)

**Part 4 of the combat system — the last one.** **Needs:** 11C committed.
**Doesn't touch:** `world_renderer.gd`, the light grid, tiles, any art PNG (it only *reads* the 10A sheets).

## What this adds
Every weapon from the Vortex Armory plays its own animation sheets during the attack, like on the preview page:

| Sheet in the catalog | Played |
|---|---|
| `swing_fx` | the slash arc at the hand, timed to the swing, scaled to the weapon's reach |
| `thrust_fx` | the stab streak along the aim |
| `slam_fx` | the hammer shockwave on the ground |
| `cast_fx` | the flash at the staff tip, and the summon portal |
| `muzzle_fx` | the flash at the muzzle of guns and bows |
| `trail_fx` | puffs left behind arrows, bolts and rockets |
| `exhaust_fx` | the looping flame behind rockets |
| `beam_fx` | the looping beam stretched from the hand to where it ends |
| `nova_fx` | the orbs' ring: grows out of the player and fades in 0.7 s |
| `erupt_fx` | the rune tablets' pillar, rising from the ground under the target |
| `cloud_fx` | the censers' cloud (drawn by the projectile itself since 11C) |
| `hit_fx` | on every enemy hit, wall hit and explosion (explosions scaled to their radius) |
| `whip_handle/segment/tip` | the lash (already in 11C) |

A weapon without a sheet (like the 72 basic item weapons) keeps the code-drawn effect from 11C. Nothing is ever drawn twice.

## The code is finished and tested — copy it
| Copy from `cline_tasks/files/step12/` | to |
|---|---|
| `scripts/combat/fx_sprite.gd` | `scripts/combat/fx_sprite.gd` |
| `scripts/combat/weapon_fx.gd` | `scripts/combat/weapon_fx.gd` |
| `tests/weapon_fx_probe.gd` | `tests/weapon_fx_probe.gd` |

Don't rewrite or reformat them.

## Wiring — main.gd
1. Under the other `var` lines:
   ```gdscript
   var weapon_fx: WeaponFX
   ```
2. At the end of `_build_player()`, after the PlayerAttack lines from 11C:
   ```gdscript
   	weapon_fx = WeaponFX.new()
   	weapon_fx.name = "WeaponFX"
   	add_child(weapon_fx)
   	weapon_fx.setup(player_attack)
   ```

## Step — sprite names (already done)
All 18 sprite names used by your 208 weapons are mapped (October 2: `erupt_fx` got its own `erupt` event, `cloud_fx` is drawn by the projectile). `weapon_fx_probe` must print **no** `WARN sprite names` line. If it does (a new weapon set with new names), show the names to the user and stop; don't edit `WeaponFX` on your own.

## Done when
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` prints `ALL GREEN`, with `weapon_fx_probe` PASS=4, FAIL=0 (it attacks with one weapon of every rig + sheet combination, 14 groups on your catalog, and checks each expected sheet plays, including the nova ring and the eruption pillar; then that every animation frees itself), all other tests unchanged, `perf_walk` within 10%.
- Visual: run `GODOT --path . -s res://tests/combat_shots.gd` (WITHOUT --headless) and compare `screenshots_now/combat_*.png` with `cline_tasks/reference/combat/attacks_1_melee.png`, `attacks_2_ranged_magic.png`, `attacks_3_beam_nova_summon_whip.png` and `attacks_4_aiming_left.png`.
  - These references were taken from your game with exactly this code, so they should match closely. Expected differences: your painted sky background (missing in the references), random spark positions, damage numbers.
  - FAILURE: a slash arc pointing the wrong way or not following the hand, effects drawn upside down when aiming left, a code-drawn arc AND a sheet slash at the same time, flashes that never disappear, a beam that doesn't reach its end.
- Tell the user to press F5 → F8 → F9 and attack with each class: slashes, muzzle flashes, arrow trails, rocket exhaust + explosion, staff flashes, the tome beam, summon portals, hit sparks.

## Commit message
`combat: weapon animation sheets - slashes, muzzle flashes, trails, beams, hits (Task 12)`

## After 12 (tuning, no new task)
- Weapon feel per family: `WeaponCatalog.classify()`.
- Slime difficulty per depth: `enemy_spawner.gd` `BANDS` and `spawn_slime()`.
- Swing arc angle: `PlayerAttack.SWING_TILT`.
