# Task 16B — Renown on the HUD: badge, bar, popups, rank-up banner

**Part 2 of the Renown pack.** **Needs:** 16A committed. **Doesn't touch:** anything outside the files below.

## What this adds
- Top-left, under the three debug text lines: the rank badge (32 px), rank title, 3 stars, a progress bar in the rank's colour, and "Level 7 - 412 / 669".
- "+12 Renown" popups to the right of the bar. Gains within half a second merge into one popup; older popups step up so they never overlap.
- Level-up: the bar flashes and "Level 8!" pops; plays `assets/audio/sfx/level_up_1.wav` if the audio pack is installed (silent otherwise).
- Rank-up: a banner in the middle of the screen (Deep Well panel) with the 96 px badge, the rank name, its lore line and the new perks. Several rank-ups from one gain (a boss kill) collapse into **one** banner ("RANK UP x3") listing every perk. Plays `achievement_1.wav` and the `discovery.ogg` stinger if present.
- When sealed: "Defeat The Buried King to rise further" under the bar, and the bar turns grey.
- Reference pictures (taken from the game at 1920×1080): `cline_tasks/reference/renown/hud.png`, `banner.png`.

## The code is finished and tested — copy it
| Copy from `cline_tasks/files/step16b/` | to |
|---|---|
| `scripts/ui/renown_hud.gd` | `scripts/ui/renown_hud.gd` |
| `tests/renown_hud_probe.gd` | `tests/renown_hud_probe.gd` |

If a destination exists and is not empty: STOP and show it.

## Wiring
### scripts/main.gd — `_build_hud()`, right after `hotbar.setup(player)`
```gdscript

	var renown_hud: Control = preload("res://scripts/ui/renown_hud.gd").new()
	renown_hud.name = "RenownHUD"
	canvas.add_child(renown_hud)
```
(If 11A is in, its CombatHUD lines are also after `hotbar.setup(player)`; put the Renown lines after `hotbar.setup(player)` all the same. Order between the two doesn't matter.)

### cline_tasks/tools/run_tests.sh — add one row inside the `TESTS="..."` list, as its new last row (the closing `"` moves to the end of the new row)
```
renown_hud_probe:15:16B
```

If `hotbar.setup(player)` isn't in `_build_hud()`: STOP, show the function, propose the spot, wait.
If the HUD block overlaps something on screen (the debug lines moved, or another task put UI top-left): STOP, take a screenshot, propose new offsets in `renown_hud.gd` `_build()` (`offset_left/top`), wait.

## Done when
- `run_tests.sh` → `ALL GREEN`, `renown_hud_probe` PASS=15, FAIL=0, everything else as before.
- F5: the Wanderer badge, title and an empty bar sit top-left under the debug text. Mine a few blocks: "+1 Renown" popups appear and merge. Debug menu → "Renown +500" several times: level-ups flash, and at level 4 the Delver banner appears in the middle and fades after 4 s. "Renown: defeat the next gate boss" + more "+500": one banner for several ranks. Compare with `cline_tasks/reference/renown/hud.png` and `banner.png`.

## Commit message
`renown: HUD badge, bar, popups, rank-up banner (Task 16B)`
