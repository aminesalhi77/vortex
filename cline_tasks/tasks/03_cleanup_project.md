> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 03 — Clean up the project and fix the docs

**This is an instruction to act, not a question. Do it now; do not wait for "go".**

## Why
Leftover files and wrong docs make you (Cline) take wrong decisions. The docs contradict each other and the code, empty scripts pretend systems exist, and old logs show errors that are already fixed.

## Part A — Delete leftovers (root folder)
Delete these files. They are scratch output from earlier sessions and nothing references them:
`s.txt s1.txt s2.txt sk.txt tc.txt tg.txt wr.txt wc.txt dup.txt cpt.txt a1.log boot1.log chk.log _probe_a1.gd`

## Part B — Delete the empty placeholder scripts
These 32 scripts are 0 bytes. None is referenced by any `.gd`, `.tscn` or `project.godot` (checked). Before deleting, re-check with one search across the project (`grep -rl "<filename>" --include=*.gd --include=*.tscn --include=*.godot .`). Delete each `.gd` together with its `.gd.uid`. If one IS referenced now, keep it and tell the user.

**Only delete a file that is still 0 bytes** (`[ ! -s file ]`). Later tasks reuse some of these paths with real code (for example `scripts/combat/projectile.gd` in task 11C). A file with content is never deleted by this task: list it for the user instead.

```
scripts/game.gd
scripts/combat/damage.gd  scripts/combat/projectile.gd  scripts/combat/status_effects.gd
scripts/core/rng.gd  scripts/core/save_manager.gd  scripts/core/settings.gd  scripts/core/types.gd
scripts/entities/boss.gd  scripts/entities/enemy.gd  scripts/entities/enemy_ai.gd  scripts/entities/npc.gd
scripts/entities/player_skills.gd  scripts/entities/player_stats.gd
scripts/fx/damage_numbers.gd  scripts/fx/particle_pool.gd  scripts/fx/screen_shake.gd  scripts/fx/sound.gd
scripts/items/armor.gd  scripts/items/tools.gd  scripts/items/weapons.gd
scripts/ui/dialogue_ui.gd  scripts/ui/hud.gd  scripts/ui/minimap.gd
scripts/world/biome.gd  scripts/world/cave_gen.gd  scripts/world/chunk.gd  scripts/world/ore_gen.gd
scripts/world/terrain_gen.gd  scripts/world/tileset_builder.gd  scripts/world/tree_gen.gd  scripts/world/world.gd
```
Also delete the empty data files `data/biomes.json data/bosses.json data/enemies.json data/tiles.json`. Later tasks recreate them with real content.

## Part C — Fix `.gitignore`
The line `*~saves/` is a typo. Replace it with `*~` (editor backup files). Keep the `saves/` line.

## Part D — Fix the docs so they match the code
Edit only these doc files: `.clinerules`, `PROJECT_BRIEF.md`, `TILE_REFERENCE.md`. Do not touch any code.

1. **`TILE_REFERENCE.md`**: tiles are **16×16**, not 32×32 (check `Constants.TILE_W`). Fix every "32×32". Fix `tile_generator_2d.gd` → `scripts/world/tile_generator.gd`.
2. **`PROJECT_BRIEF.md` §4 "Current implementation state"**: remove "left is broken" (fixed in `input_bindings.gd`). Update the "Working" and "Not yet built" lists to match reality. Working now includes: choppable trees, tool tiers, hotbar block placing, menu seed, block-mesh renderer.
3. **`PROJECT_BRIEF.md` §7 Movement**: default keys are ZQSD (AZERTY): Q left, D right, Space jump, arrows also work, A = drop. Say they are rebindable.
4. **Player size**: the brief says 32×48. The real sprite is 28×44 (`player_sprite.gd` W/H) and the hitbox is 14×26 (`player.gd` HALF_W/BODY_H). Don't change code. Add a line under "Known issues" in the brief: "Hitbox (26 px tall) is much shorter than the sprite (44 px), so the player fits 2-tile tunnels and the head draws inside the ceiling. Decide: 3-tile-tall hitbox, or smaller sprite."
5. **`.clinerules` skill table**:
   - Fix the path `docs/skills/sandbox-worldgen.md` → `docs/skills/sandbox_worldgen.md` (the real file name), OR rename the file to use a hyphen like the others and update the table. Pick renaming, so all names are consistent.
   - Add the missing docs to the table: `character-classes-abilities.md`, `character-customization.md`, `character-progression-system.md`, `sandbox-juice-vfx-transitions.md`, `sandbox-ui-hud-inventory.md`, `sandbox-visual-style-animation.md`, each with one line saying when to read it (read each file's first lines to decide).
6. **`.clinerules` "Key invariants"**: make them true for this codebase:
   - "ONE entry point for tile edits — `World.set_tile()`" → "`WorldData.dig()` / `WorldData.place()` (they emit `tile_changed`; the renderer listens). Never write `edits` directly."
   - "No magic numbers. All config in one WorldGenConfig object" → "World-gen numbers live in `Constants` (`ORE_BANDS`, `CAVE_*`, `MIN/MAX_SURFACE_Z`). Don't add new literals in `world_data.gd`."
   - "Rendering: no Light2D per torch. Light grid texture" → "Light is a shader uniform in `WorldRenderer` (`TILE_SHADER_CODE`). Never bake light into meshes, because that forces rebuilds."
   - Add: "Rendering: the world is drawn in BLOCK×BLOCK meshes. Never rebuild every block; edits go through `tile_changed`."
7. **`.clinerules` "GDScript 4.7 strictness" rule 4** ("Single-line `if x: statement` fails") is false: `constants.gd` uses it and it works. Change it to: "Prefer multi-line `if` blocks for readability. Single-line `if x: return y` is allowed."
8. **`.clinerules` "Test workflow"**: replace it with:
   ```
   - Import:      godot --headless --import
   - World gen:   godot --headless -s res://tests/cave_probe.gd      → PASS=161 FAIL=0
   - Gameplay:    godot --headless -s res://tests/gameplay_probe.gd  → PASS=19 FAIL=0 (number grows as tasks add checks)
   - UI/art:      godot --headless -s res://tests/ui_probe.gd        → PASS=26 FAIL=0
   - Performance: godot --headless -s res://tests/perf_walk.gd       → PERF PASS
   - Everything:  GODOT=godot bash cline_tasks/tools/run_tests.sh  → ALL GREEN (one table for all tests)
   - Boot:        godot --headless --path . res://scenes/main.tscn --quit-after 400 → no SCRIPT ERROR
   - Test scripts run with -s cannot see autoloads at compile time: never type a variable as
     VortexPlayer / DroppedItem / TreasureChest in tests/*.gd; use Node2D + get()/call().
   ```
9. **`.clinerules` UI rule**: add a section "UI": every UI uses `UITheme` (`scripts/ui/ui_theme.gd`): `theme = UITheme.theme()` on the root, `UITheme.box(...)` for frames, `UITheme.make_icon(id)` for items. No `StyleBoxFlat`, no hard-coded colors. New item art comes from `cline_tasks/art_tools/`, never hand-edited.
10. **`.clinerules` "Progress notes"**: replace it with the current state in 4–6 lines (what works, and "what's next: see cline_tasks/START_HERE.md").
10b. **`.clinerules` "Key invariants"**: add "All damage goes through `Combat.hit()` (from task 11A). No `hp -=` anywhere else."
11. **`ROADMAP_ADDITIONS.md`**: the "~40 hours / 3-4 weeks" estimate is unrealistic for 26 phases. Replace it with "Estimate per phase when starting it; first goal is the vertical slice (see cline_tasks/START_HERE.md)".

## Rules
- Part D edits docs only. No `.gd` or `.tscn` changes in this task.
- Keep the docs' existing style and headings. Change only what's listed.

## Done when
- None of the files in Parts A and B exist.
- `godot --headless --import` shows no errors, and booting `main.tscn` for 400 frames shows no `SCRIPT ERROR`.
- `GODOT=<godot> bash cline_tasks/tools/run_tests.sh` → ALL GREEN, every number the same as before this task.
- Show the user a short list of every doc line you changed.

## Commit message
`chore: remove leftovers and empty stubs, make docs match the code`
