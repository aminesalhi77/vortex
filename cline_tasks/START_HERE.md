# Vortex — where we are and what's next

Updated October 2, 2026, from your project snapshot of that day. Read this first (you and Cline).

## Where the game is (checked in Godot 4.7.2 on a copy of your project)
| Task | What | Status |
|---|---|---|
| 01 | Block-mesh renderer, tile cache, light in the shader | ✅ done |
| 02 | Choppable trees, tool tiers, hotbar placing, menu seed, flat ore veins | ✅ done |
| 02b | 415 item icons, "Deep Well" UI, pixel font | ✅ done |
| 02c | 121 blocks, 3 variants each | ✅ done |
| 03 | Clean-up + docs (empty stubs moved to `docs/archive/`) | ✅ done |
| 04 | Placeable planks + stone bricks, dark-stone recipes (+ placeable torch) | ✅ done |

Tests on that snapshot: `cave_probe` 161/161, `gameplay_probe` **27/27** (task 04 added 8), `ui_probe` 26/26, `tiles_probe` 7/7, `perf_walk` PASS (6.9 ms average frame), boot with no SCRIPT ERROR.

Tile ids in use: 0–28 terrain, **29 = torch**, **30 = planks**, **31 = stone brick**. The next new tile id is **32**.

## The plan, in order (one new Cline chat per row)
The prompts are in **`PROMPTS.md`**, ready to paste.

| # | Prompt | Task | What you get |
|---|---|---|---|
| 1 | **U** | Install this pack update | Pack committed, `.gitignore` + `.clinerules` up to date, baseline test table |
| 2 | **10A** | `tasks/10_weapons.md` Part A | The 208 Armory weapons as items, held by the handle, F8 gives 10 |
| 3 | **11A** | `tasks/11A_life_and_hud.md` | Hearts, mana stars, death screen, respawn |
| 4 | **11B** | `tasks/11B_enemies.md` | Slimes, spawner, gel drops, F9, drops land in caves |
| 5 | **11C** | `tasks/11C_weapon_attacks.md` | Every weapon attacks (9 kinds) |
| 6 | **12** | `tasks/12_weapon_animations.md` | Each weapon's own slashes, flashes, trails, novas, eruptions, hits |

After step 6 the combat system is complete.

**Every step was replayed on a copy of your October 2 project, in this order, exactly as the task files say, and each one ended ALL GREEN:**

| After | weapons_probe | combat_probe_a | combat_probe_b | combat_probe_c | weapon_fx_probe |
|---|---|---|---|---|---|
| 10A | 13/13 | – | – | – | – |
| 11A | 13/13 | 27/27 | – | – | – |
| 11B | 13/13 | 27/27 | 12/12 | – | – |
| 11C | 13/13 | 27/27 | 12/12 | 25/25 | – |
| 12 | 13/13 | 27/27 | 12/12 | 25/25 | 4/4 |

The older tests stayed at 161 / 27 / 26 / 7, `perf_walk` PASS, boot clean, after every step.

## What changed in this update (October 2)
- One pack: your old pack + the combat update (11A–12) + the weapons add-on (task 10) merged into one folder.
- **11C fix:** the code now reads each weapon's `rig.kind` from the 208-weapon catalog. Before, the 4 orbs never did their nova (the test failed), "Shard Sword" became a magic spell, and halberds thrust instead of swing. A new test check compares all 208 weapons with their `rig.kind`.
- **12 fix:** rune tablets play their `erupt_fx` pillar from the ground, censers fire their `cloud_fx` as a slow cloud that never turns upside down, the orbs' nova ring grows and fades (it looped forever before), and the effects test puts its target on the ground (it missed on your sloped spawn).
- **New reference pictures** in `reference/combat/`, taken from your real game (your player, your tiles), including a sheet of every weapon type aiming left. The plain sky in them is only because your `assets/reference/backgrounds/` pictures weren't in the snapshot.
- `tools/combat_shots.gd` now also shoots the special families (meteor, rain, scroll, censer, nova, eruption, chakram, halberd, warhammer) and aims left.
- Tasks 01–04 are marked done; 05 and 06 are "don't run" stubs; 09 uses tile id 32; 10 Part B is replaced; the 10A prompt no longer stops on the task 04 commit; `.test_logs/` goes into `.gitignore` in step U.

## Don't run these
- `01`–`04`: done.
- `05_health_damage_death.md` → replaced by **11A**.
- `06_first_enemy.md` → replaced by **11B + 11C**.
- Task 10 **Part B** → replaced by **11C**.
- `08` → only after save/load exists.

## Decide before step 3 (11A)
**Character size.** The combat code uses the player's current hitbox, 14×26 px (`PlayerCombat.HITBOX`, the same as `player.gd`). If you later make a Terraria-tall hero (~20×42, 3-tile tunnels), the redesign task changes `player.gd` and `HITBOX` together. A compact hero (~20×30) keeps the 2-tile tunnels. Nothing blocks 11A either way; it's just cheaper to decide now.

## Later (after step 6; not in this plan yet)
- **07** save and load (no blockers; tile ids are now fixed, see above).
- **09** A/B/C: every block registered (new ids from 32), Terraria edges, layer-specific world generation.
- **10 Part C**: where weapons come from. Chest loot and recipes can be done after 11C. The boss drops need a boss system first (none exists, and there is no `data/bosses.json`).
- Fall and lava damage (through `Combat.hit()`), more enemies (the `Enemy` base from 11B is the template), bosses, audio, weather, NPCs, pets and mounts (none of these exist yet).

## How to run one step
1. Open a **new** Cline chat in Act mode and paste the prompt from `PROMPTS.md`.
2. Cline stops when it needs you: it shows a plan, a diff, or a problem. Read it, then reply `approved`, or copy the message to Claude if you're unsure.
3. At the end Cline shows a test table that must say `ALL GREEN`, and commits.
4. Press **F5** and try what the report says. Then the next step, in a new chat.
If Cline stops in the middle (usage limit), open a new chat and use prompt **R**.

## One command for all tests
From the project root:
```
GODOT=<your godot command> bash cline_tasks/tools/run_tests.sh
```
It prints one table (every test, its result and the minimum expected) and `ALL GREEN` or what failed. Logs go to `.test_logs/`.
