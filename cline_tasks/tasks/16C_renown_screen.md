# Task 16C — Renown screen (N)

**Part 3 of the Renown pack.** **Needs:** 16B committed.

## What this adds
- **N** opens the Renown screen (rebindable in Settings → Controls, listed as "Renown"); **N** or **Esc** closes it. It pauses the game like the inventory, and never opens on top of another paused screen (inventory, crafting, pause menu, debug menu).
- Left: the current rank big (96 px badge), "Gold rank - star 2 of 3", "Level 11 of 45", progress bar and numbers, the seal message when sealed, total Renown, talent points (banked for the class talent trees), and the sum of all rank perks so far.
- Right: the ladder of all 15 ranks (badge, name, material, levels, perk), Current / Reached / Locked, with the 5 boss seals between them (red while sealed, green once broken). Opens scrolled to the current rank.
- Bottom: where the Renown came from (Mining, Woodcutting, Building, Treasure, Crafting, Exploration, Combat, Bosses) with bars.
- Deep Well UI only (`UITheme`), no `StyleBoxFlat`. Panel 960×590 on the 1280×720 virtual canvas, anchored to the centre, so it scales to any window size.
- Reference picture: `cline_tasks/reference/renown/screen.png`.

## The code is finished and tested — copy it
| Copy from `cline_tasks/files/step16c/` | to |
|---|---|
| `scripts/ui/renown_screen.gd` | `scripts/ui/renown_screen.gd` |
| `tests/renown_screen_probe.gd` | `tests/renown_screen_probe.gd` |

If a destination exists and is not empty: STOP and show it.

## Wiring
### scripts/core/input_bindings.gd — `DEFAULT_BINDINGS`, add one entry after `"zoom_out": KEY_MINUS,`
```gdscript
	"renown": KEY_N,
```
(Existing saved settings keep working: missing actions get their default.) If N is already used by another action in `DEFAULT_BINDINGS`: STOP, show the table, propose a free key, wait.

### scripts/main.gd — `_build_hud()`, right after the three RenownHUD lines from 16B
```gdscript

	var renown_screen: CanvasLayer = preload("res://scripts/ui/renown_screen.gd").new()
	renown_screen.name = "RenownScreen"
	add_child(renown_screen)
```
(It's a child of main, not of the HUD canvas: it is its own CanvasLayer, layer 8, under the debug menu's layer 10.)

### cline_tasks/tools/run_tests.sh — add one row inside the `TESTS="..."` list, as its new last row (the closing `"` moves to the end of the new row)
```
renown_screen_probe:16:16C
```

## Done when
- `run_tests.sh` → `ALL GREEN`, `renown_screen_probe` PASS=16, FAIL=0, everything else as before.
- Settings → Controls shows a "Renown" row bound to N.
- F5: press N → the screen opens and the world stops; Esc closes it. Open the inventory (E) and press N → nothing (no stacked screens). Debug "Renown +500" a few times + "defeat the next gate boss", then N: compare with `cline_tasks/reference/renown/screen.png`.

## Commit message
`renown: Renown screen with rank ladder, seals and sources (Task 16C)`
