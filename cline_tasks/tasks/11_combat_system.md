# Task 11 — Combat system (index)

**The first version of this file (one big task with `# ADAPT` spots) is replaced. Don't run it.**
It was written without Godot. Tested in Godot 4.7.2, it had these problems, all fixed in the parts below:
- it didn't compile: `WorldData.is_solid()` doesn't exist, and `ItemRegistry.has_method()` is a parse error on a static class;
- enemies would have collided with the wrong tiles: Vortex draws tile z at screen y = −z×16, the old code used +y;
- the 72 basic weapons never attacked (`ItemRegistry.get_item()` returns an `ItemDef`, not a Dictionary), and "thrown" weapons would have swung;
- the catalog's `cls` field was ignored, and item `attack_speed` / `reach` were misread;
- the hearts HUD had size 0 (invisible), and the last weapon stayed drawn in the hand forever after an attack;
- most of the Armory animation sheets (swing_fx, hit_fx, muzzle_fx, cast_fx...) were never used.

Do the parts in order, one Cline chat each:

| Part | File | Adds |
|---|---|---|
| 11A | `11A_life_and_hud.md` | Health, damage, life + mana, death/respawn, hearts + stars HUD |
| 11B | `11B_enemies.md` | Slimes, spawner, enemy drops, F9, drops land in caves |
| 11C | `11C_weapon_attacks.md` | All weapons attack (9 rigs), projectiles, minions, mana use |
| 12 | `12_weapon_animations.md` | Each weapon's own animation sheets |

Each part's code is in `cline_tasks/files/step11a`, `step11b`, `step11c`, `step12`: finished, compiled and tested.

**October 2:** all four parts (after 10A) were replayed on a copy of your real project, in order, with the exact wiring in the task files: ALL GREEN after every part. Two problems that only the full 208-weapon catalog showed were fixed then: 11C ignored the catalog's `rig.kind` (orbs never did their nova), and 12 had no effect for `erupt_fx` / `cloud_fx`, a nova ring that never disappeared, and an effects test that missed on sloped ground.
Task 05 and task 06 are replaced by 11A and 11B. Task 10 Part B is replaced by 11C.
