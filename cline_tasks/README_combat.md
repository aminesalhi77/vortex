# Vortex — Cline task pack

This folder holds tested code and ready-to-paste prompts for Cline. Do the steps **in order, one per Cline chat**.

## ⭐ Start here: START_HERE.md, then PROMPTS.md
- `START_HERE.md`: what's done, what's next, what to skip (updated October 2, 2026 from your project).
- `PROMPTS.md`: the exact prompt for every step (U, 10A, 11A, 11B, 11C, 12, and R to resume).
- `tools/run_tests.sh`: runs every test and prints one table that ends in `ALL GREEN`.
- `reference/`: pictures your game should match. `reference/combat/` was taken from your real game.

## Setup
This folder lives in your project root, next to `project.godot`:
```
vortex/
├── project.godot
├── cline_tasks/      <- here (replace the old one with this one)
├── scripts/
└── ...
```
The empty `.gdignore` file inside it stops Godot from loading the scripts in here (otherwise you would get "class_name already declared" errors). Keep it.

## The tasks
| # | Task | Status | Code |
|---|---|---|---|
| 01 | Walking stutter fix (block-mesh renderer) | ✅ done | patch |
| 02 | Trees, tool tiers, block placing, menu seed, more ore | ✅ done | patch |
| 02b | 415 item icons + "Deep Well" UI | ✅ done | patch |
| 02c | 121 blocks (16×16, 3 variants each) | ✅ done | patch |
| 03 | Clean up the project, fix the docs | ✅ done | Cline |
| 04 | Placeable planks and stone bricks, dark-stone recipes | ✅ done | Cline |
| U | Install this pack update | **next** | prompt only |
| 10A | The 208 class weapons as items (F8) | to do | patch, checked on your project |
| 11A | Life, mana, death, hearts HUD | to do | finished files + small wiring |
| 11B | Slimes, spawner, drops, F9 | to do | finished files + small wiring |
| 11C | Every weapon attacks (9 kinds) | to do | finished files + small wiring |
| 12 | Each weapon's own animation sheets | to do | finished files + small wiring |
| ~~05~~ | ~~Health, damage, death~~ | replaced by 11A | — |
| ~~06~~ | ~~First enemy~~ | replaced by 11B + 11C | — |
| ~~10B~~ | ~~Weapons attack~~ | replaced by 11C | — |
| 07 | Save and load | later | Cline writes it |
| 08 | Make the world truly 2D | plan only | — |
| 09 | Register all blocks (ids from 32), Terraria edges, layer world-gen | later, 3 parts | Cline writes it |
| 10C | Where weapons come from (chests, recipes; bosses need a boss system) | later | Cline writes it |

## Tests (your October 2 project)
| Test | Checks | Expected |
|---|---|---|
| `cave_probe` | world gen, caves, ores, top-Z, chests, 31 tile types | 161 |
| `gameplay_probe` | seed, trees, tool tiers, placing, planks/bricks, recipes | 27 |
| `ui_probe` | icons, UI frames, font, recipe art | 26 |
| `tiles_probe` | every tile has 16×16 art + variants, block catalog matches | 7 |
| `perf_walk` | 99% of frames under 16.7 ms while walking | PERF PASS (≈ 6.9 ms avg) |
| `weapons_probe` (10A) | 208 weapons are items, icons, grip | 13 |
| `combat_probe_a` (11A) | health, life + mana, death/respawn, HUD | 27 |
| `combat_probe_b` (11B) | slimes, spawner, contact damage, drops in caves, F9 | 12 |
| `combat_probe_c` (11C) | catalog, 9 rigs, rig.kind for all 208, hits, mana, minions, wiring | 25 |
| `weapon_fx_probe` (12) | every weapon group plays its sheets, nothing leaks | 4 |

## What's in here
- `tasks/`: one file per task (the authority for that task).
- `patches/` + `files/step1 … step2c, step10`: the patches and their copy-fallback files.
- `files/step11a … step12`: the finished combat code and its tests.
- `weapons/`: the Vortex Armory page (open `Vortex_Armory.html` in a browser to see every weapon attack), its JS engine and the generator.
- `art_tools/`, `block_art/`, `catalog_poster.png`: the item and block art generators and posters.
- `tools/`: `run_tests.sh`, `screenshots.gd` (7 UI/world shots), `combat_shots.gd` (every weapon type, both directions).
- `harness/`: an optional small Godot project to test combat changes in seconds (see its README).

## Developer keys
- **F8** gives the next 10 Armory weapons (after 10A), **F9** spawns a slime (after 11B). Both are behind `DEV_WEAPON_KEY` in `scripts/main.gd`; task 10C turns it off for players.
- `const CREATIVE_MODE := false` in `scripts/main.gd`: set it to `true` for the old free-building mode while testing.

## Tuning later (no new task needed)
Weapon feel per family: `WeaponCatalog.classify()`. Slime strength per depth: `enemy_spawner.gd`. Swing angle: `PlayerAttack.SWING_TILT`.
