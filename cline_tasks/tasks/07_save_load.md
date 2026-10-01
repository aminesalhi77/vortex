# Task 07 — Save and load

**This is an instruction to act, not a question.** First write a short plan (files + what changes in each), show it, then do it without waiting.

## Why
Without saving, nothing the player builds matters. The world is a pure function of the seed, so a save only needs the seed plus what the player changed. That keeps saves tiny.

Read first: `.clinerules`, `docs/skills/sandbox-gameplay-systems.md` (save/load section), `PROJECT_BRIEF.md` §3 ("JSON metadata + binary tile deltas").

## Format
Saves live in `user://saves/<folder>/`. The folder is the world name made filesystem-safe; add a number if it's taken.
- `world.json`:
  - `format_version: 1`, `name`, `seed`, `difficulty`, `created`, `last_played`, `play_seconds`
  - `player`: `{ x, z, hp, max_hp, selected_slot, character_name, character_class }`
  - `inventory`: `{ slots: [...], hotbar: [...] }`, using the existing slot dict format, null = empty
  - `felled_trees`: `[[x, y], ...]`
  - `object_state`: `[[x, y, z, value], ...]` (chest opened flags)
- `edits.bin`: little-endian. Header `"VXED"` + uint32 version (1) + uint32 count, then per edit: int32 x, int32 y, int16 z, int16 tile_id. Write it with `FileAccess.store_32/16` and read it back the same way.

Write each file to a `.tmp` first and rename it after a successful write, so a crash never corrupts a save.

## Code
- `scripts/core/save_manager.gd`, `class_name SaveManager`, static functions, not an autoload:
  - `save(main_node) -> Error`
  - `load_into(main_node, folder) -> Error`
  - `list_saves() -> Array[Dictionary]` (name, seed, last_played, folder)
  - `delete(folder)`
- `WorldData`:
  - Add `load_edits(edits: Dictionary)`. It sets the overlay and calls `_invalidate_column` per column. It must NOT emit `tile_changed` per tile; emit nothing, because load happens before the renderer builds.
  - Add `felled_trees` and `object_state` restore helpers.
- `GameSession`: add `load_folder: String` ("" = new world).
- `main.gd`:
  - In `_ready()`, if `GameSession.load_folder` is set, call `SaveManager.load_into` right after `WorldData.new(seed)` and before the player and chests are built. Also restore the player's position and inventory after `_build_player()`.
  - Autosave every 120 s (no hitch: the save must take under 16 ms for 10,000 edits; measure it).
  - Also save on "Quit to menu" and "Quit to desktop".
- **Main menu**: enable the "Load" button (`main_menu.gd` currently keeps it disabled). It opens a simple list of saves (name, last played, Play, Delete with a confirm step). Play sets `GameSession` and goes to the loading screen like a new world does.
- **Pause / inventory sheet**: add a "Save" button that shows "Saved" for 1.5 s.

## Tests — new `tests/save_probe.gd`
- Create a world, dig 50 tiles, place 20, fell a tree, open a chest flag, and give an inventory with items in both areas. Save, then load into a fresh `WorldData`. Every edited tile, the felled flag, the chest flag, the inventory and the player position match.
- A corrupted `edits.bin` (truncated) fails cleanly with an error, not a crash, and the old save is untouched.
- Saving 10,000 edits takes under 16 ms. Print the time.
- `format_version` is checked: a higher version refuses to load with a clear message.

## Rules
- Never save procedural tiles, only `edits`.
- Tile ids are stored as numbers, so tile constants must never be renumbered (already a rule from task 04). Add this to `.clinerules` invariants.

## Done when
`save_probe` passes, all other suites pass, and boot shows no `SCRIPT ERROR`. Manual check (tell the user): build a small house → quit to menu → Load → the house, the chopped trees and the inventory are all still there.

## Commit message
`feat: save/load (JSON metadata + binary edit deltas), load menu, autosave`
