# Task 10 — The 208 special weapons

**This is an instruction to act, not a question.** Only **Part A** is in the current plan (prompt **10A** in `PROMPTS.md`). **Part B is replaced by tasks 11A–12** (finished, tested code): never do Part B. Part C comes later (see its notes).

What is in the pack for this task:
- `cline_tasks/patches/10_weapons_items.patch`: finished, tested code for Part A.
- `cline_tasks/files/step10/`: the same files, for the copy fallback.
- `cline_tasks/weapons/Vortex_Armory.html`: open it in a browser to see every weapon attacking. **This is how the weapons must look and feel in the game.**
- `cline_tasks/weapons/reference_engine.js`: the code that plays those attacks. Part B ports it to GDScript.
- `cline_tasks/weapons/tools/`: the Python generator (only to make new weapons later; don't run it in this task).

---

## Part A — Weapons become items (finished code: APPLY it)
Needs tasks 02 and 02b. It does not touch the renderer or world generation.

What the patch adds:
- `assets/weapons/<class>/<weapon_id>/*.png`: 832 PNGs (icons and animation strips).
- `data/weapons_catalog.json`: 208 weapons. Each has id, name, category `weapon`, damage, tier, desc (lore), icon path, `weapon_class`, `element`, `use`, `effect`, `rig` (how it attacks) and `sprites` (every sheet with frame w/h, frame count, fps, loop).
- `scripts/items/item_registry.gd`:
  - loads `data/weapons_catalog.json` after the items catalog;
  - new `is_special_weapon(id)`, `weapon_data(id)` and `special_weapon_ids(class = "")`.
  - The 72 basic tier weapons (copper_sword, ...) are not "special" and are unchanged.
- `scripts/entities/player.gd`: `set_held()` holds special weapons at full size, by their grip point (`rig.grip`).
- `scripts/main.gd`: `const DEV_WEAPON_KEY := true`. **F8** puts the next 10 special weapons into the inventory, so you can try them all.
- `tests/weapons_probe.gd` (new, 13 checks). `tests/ui_probe.gd` now reads each item's own icon path (weapons live in `assets/weapons/`, not `assets/items/`).

Steps:
1. `git apply --check cline_tasks/patches/10_weapons_items.patch`
2. If OK: `git apply cline_tasks/patches/10_weapons_items.patch`
3. If the check FAILS: copy `cline_tasks/files/step10/assets/weapons/`, `files/step10/data/weapons_catalog.json` and `files/step10/tests/weapons_probe.gd` into the project. Then make these four edits **by hand**, using the files in `cline_tasks/files/step10/scripts/` and `tests/ui_probe.gd` as the model:
   - `item_registry.gd`: add the `WEAPONS_PATH` constant, the `_merge_records()` loop over `[CATALOG_PATH, WEAPONS_PATH]` and the three new functions.
   - `player.gd` `set_held()`: the `weapon` / `big` lines and the grip offset block.
   - `main.gd`: `DEV_WEAPON_KEY`, `_dev_weapon_index`, the F8 branch in `_unhandled_input()` and `give_next_weapons()`.
   - `tests/ui_probe.gd`: use `def.icon_path` when it is set.

   Don't overwrite whole scripts from `files/step10/scripts/`. The user's versions may contain other work (for example the light grid).
4. `GODOT --headless --path . --import`

Done when:
- `weapons_probe` → `PASS=13 FAIL=0`
- `ui_probe` 26/26, `gameplay_probe` 27/27, `cave_probe` 161/161, `tiles_probe` 7/7, `perf_walk` PERF PASS (checked on your October 2 project)
- Booting `main.tscn` for 400 frames prints no `SCRIPT ERROR`
- Visual check (`tests/screenshots.gd` run without `--headless`): press F8 in the game, or have the screenshot script call `_main.call("give_next_weapons", 30)`. The weapons must show their real icons in the inventory and hotbar, and the held weapon sits in the hand by its handle.

Commit: `weapons: 208 special weapons as items (icons, catalog, F8 dev key)`

---

## Part B — REPLACED, don't do it
**Tasks 11A, 11B, 11C and 12 replace this part** with finished, tested code (`cline_tasks/files/step11a..step12`). The text below is the original plan, kept only as background for how the attacks should feel.

Port `cline_tasks/weapons/reference_engine.js` to GDScript. Read it completely first, and open `Vortex_Armory.html` to watch what each kind must look like.

Files:
- `scripts/combat/weapon_fx.gd` (`class_name WeaponFx extends Sprite2D`): plays one sheet from a catalog sprite entry. Use `hframes = frames`; advance `frame` at `fps`; free itself at the end unless `loop`. Nearest filtering. Optional rotation and anchor (the JS `ax/ay` become `offset`).
- `scripts/combat/projectile.gd` (it is an empty file today; fill it). `class_name Projectile extends Node2D`. A sprite (or a looping WeaponFx) moving at `speed` px/s toward a target point. Supports:
  - `arc` (a parabola height);
  - `home` (curves onto the nearest enemy);
  - `spin` (the icon itself, for chakram and shuriken);
  - `ret` (flies back to the player);
  - `trail_every` (spawns `trail_fx`);
  - `exhaust`;
  - `boom` (the hit plays the big `hit_fx`).

  Hitting a solid tile ends it (use `WorldData.get_tile` + `Constants.is_solid`). Hitting an enemy calls the damage function from task 05.
- `scripts/combat/minion.gd`: one node per summon. The `rig.mode` is hop, float, fly, dash, crawl or sentry. Behaviour follows the JS `summonStep`, but targets the nearest enemy within 400 px instead of the dummy. Sentries stay where they were placed. Minion slots: 1 per staff. Using a staff again replaces the oldest minion when the slots are full.
- `scripts/combat/whip.gd`: draws the lash from `whip_segment` sprites along the same curve as the JS `whipStep`. The tip hits. A hit "marks" the enemy for 4 s, and minions deal +`tier` damage to a marked enemy.
- `scripts/combat/weapon_controller.gd`: a child of the player. When the held item `is_special_weapon()` and the left mouse button is held, it runs the rig on a cooldown taken from `use`:

  | `use` | Cooldown |
  |---|---|
  | Insanely fast | 0.15 s |
  | Very fast | 0.25 s |
  | Fast | 0.35 s |
  | Average | 0.5 s |
  | Slow | 0.7 s |
  | Very slow | 0.9 s |
  | Rapid | 0.6 s |
  | Channel | continuous |
  | Summon / Sentry / Whip | 0.5 s |

  It must:
  - aim at the mouse (`get_global_mouse_position()`), not at a dummy;
  - flip with the player's facing;
  - for `swing`/`slam`/`thrust`, damage enemies inside the arc or thrust box in front of the player;
  - for mage weapons, spend mana from the `extra` text ("8 mana"). Add `mana` / `max_mana` (100, regen 8/s) to the player if task 05 did not add them, and fill the existing `assets/ui/bar_mana.png` bar in the HUD.

**Left click with a special weapon attacks and does not mine.** Mining stays on tools.

Keep `player.gd` changes small: create the controller in `_ready`, and make `set_held()` hide the static held sprite while an attack animation draws the weapon itself.

Tests: add `tests/combat_probe.gd`. It spawns the task-06 enemy in front of the player and, for one weapon of each rig kind, runs the controller for 2 s headless and checks that the enemy lost health. It also checks that no node leaks after 10 s: every WeaponFx and Projectile frees itself. `perf_walk` must still PASS with a minion out.

Done when: all suites pass, plus a short F5 check: F8, then try one weapon per class on the enemy.

Commit: `combat: special weapon attacks (fx, projectiles, minions, whips)`

---

## Part C — Where weapons come from (Cline writes this, LATER)
Needs task 11C (weapons attack). Chests and crafting can be done then. **The boss drops are blocked**: there is no boss system and no `data/bosses.json` yet; do that bullet only after a boss task exists. Use `WeaponCatalog` / `ItemRegistry.weapon_data()` to pick weapons.

- **Chests:** `TreasureChest` loot adds 1 special weapon with a chance that rises with depth. Pick a tier from the layer: surface 1–2, stonebeds 2–4, crystal 4–6, fungal 5–7, ash 7–8, the Mouth 8–9. Pick the element by biome when possible (frost in tundra, spore in the Fungal Deeps, fire in the Ash Halls, void in the Mouth, crystal in the Crystal Caverns).
- **Bosses:** in `data/bosses.json`, give each boss 2–3 weapons of its theme as drops. Use `weapon_data()` to find them by element and tier.
- **Crafting:** add 1 recipe per family at its lowest tier, at the anvil, using bars from the item catalog.
- Set `DEV_WEAPON_KEY := false` at the end of this part, so F8 is off for players.

Done when: all suites pass. Add a check to `weapons_probe` that every weapon is obtainable (chest, boss or recipe).

Commit: `weapons: drops, chest loot and recipes`
