# Task 11A — Life, mana, death and the hearts HUD

**Part 1 of the combat system (11A → 11B → 11C → 12). Replaces task 05.**
**Needs:** step U and task 10A committed (the prompts check the commit order). **Doesn't touch:** `world_renderer.gd`, the light grid, autotiling, tiles, any art PNG.

## What this adds
- `Health` component (defense, crits, i-frames, death signal) and `DamageInfo` (one hit).
- `Combat` autoload: the ONE damage path (`Combat.hit`), hit queries, tile collision for enemies and projectiles, damage numbers, bursts.
- `PlayerCombat` on the player: 100 life, 100 mana, life + mana regeneration, blink while invulnerable, death, respawn at the spawn point after 5 s.
- `CombatHUD`: Terraria-style hearts + mana stars top-right, "The Silence takes you..." death screen. Uses UITheme colours and the pixel font.

## The code is finished and tested
All 5 scripts were compiled and tested with Godot 4.7.2 on a copy of your October 2 project (after 10A), with exactly the wiring below. **Copy them; don't rewrite, reformat or "improve" them.**

| Copy from `cline_tasks/files/step11a/` | to |
|---|---|
| `scripts/combat/damage_info.gd` | `scripts/combat/damage_info.gd` |
| `scripts/combat/health.gd` | `scripts/combat/health.gd` |
| `scripts/combat/combat.gd` | `scripts/combat/combat.gd` |
| `scripts/combat/player_combat.gd` | `scripts/combat/player_combat.gd` |
| `scripts/combat/combat_hud.gd` | `scripts/combat/combat_hud.gd` |
| `tests/combat_probe_a.gd` | `tests/combat_probe_a.gd` |

If one of these paths already exists **and is not empty** (0 bytes is fine, it's an old placeholder): STOP and show it to the user.

## How it fits Vortex (already handled in the code — read, don't change)
- Screen y = −z × 16 (`Constants.tile_to_screen`). `Combat.is_solid_tile(tx, ty)` returns `Constants.is_solid(world.get_tile(tx, 0, -ty))` — the same rule as `VortexPlayer._is_solid`. The probe compares the two on 1,271 cells.
- `VortexPlayer`'s origin is its feet, its box 14×26 → `PlayerCombat.hurt_rect()`.
- Respawn moves the player with `set_tile_pos()`, never by writing `global_position`, because the player derives its screen position from its tile position.
- Opening the inventory pauses the tree, so combat pauses with it. No extra code.

## Wiring — main.gd (small edits, exactly these)
1. Under the other `var` lines at the top:
   ```gdscript
   var player_combat: PlayerCombat
   ```
2. In `_ready()`, on the line right after `world = WorldData.new(world_seed)`:
   ```gdscript
   	Combat.world = world
   ```
3. At the end of `_build_player()`, after `entities_root.add_child(player)`:
   ```gdscript
   	Combat.effects_root = entities_root
   	player_combat = PlayerCombat.new()
   	player_combat.name = "PlayerCombat"
   	player_combat.respawn_point = player.position
   	player.add_child(player_combat)
   ```
4. In `_build_hud()`, after the hotbar is added to `canvas`:
   ```gdscript
   	var combat_hud: Control = preload("res://scripts/combat/combat_hud.gd").new()
   	combat_hud.name = "CombatHUD"
   	canvas.add_child(combat_hud)
   ```
If a function or anchor line isn't there (your main.gd changed since 02b): STOP, show the function, propose the equivalent spot, wait.

## project.godot
Add one line under `[autoload]` (keep every existing line):
```
Combat="*res://scripts/combat/combat.gd"
```
No other project.godot change.

## Also
- `.test_logs/` in `.gitignore` and the `Combat.hit()` rule in `.clinerules` were added in step U. Nothing to do here.
- `run_tests.sh` stays in `cline_tasks/tools/`; run it from the project root.

## Done when
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` prints `ALL GREEN`, with:
  - `combat_probe_a` PASS=27, FAIL=0 (what the replay on your October 2 project printed)
  - every older test exactly as before (cave_probe 161, gameplay_probe 27, ui_probe 26, tiles_probe 7, weapons_probe 13), `perf_walk` PERF PASS and avg within 10% of before, boot with no SCRIPT ERROR.
- Visual: run `GODOT --path . -s res://tests/screenshots.gd`. `hud.png` now has hearts + stars top-right (compare with `cline_tasks/reference/combat/hud_hearts.png`). Everything else unchanged.
- Tell the user to press F5: hearts and stars top-right. (There's nothing that hurts yet; 11B adds slimes.)

## Commit message
`combat: health, life/mana, death + respawn, hearts HUD (Task 11A)`
