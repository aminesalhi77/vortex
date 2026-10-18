# SB-12 — Final verification and feel checklist

## Automated
1. `GODOT=godot bash cline_tasks/tools/run_tests.sh` → ALL GREEN, including every SB probe.
2. Boot: `godot --headless --path . res://scenes/main.tscn --quit-after 400` → no `SCRIPT ERROR`.
3. `perf_walk` within 10 % of the SB-00 baseline.
4. Contact sheets for every installed set: `.test_logs/sb12_<set>.png` (all anims, sword + bow + staff).
5. Search the code for leftovers: no `sprint` action left (except the migration), no base dodge input path without the gear check, no hard-coded weapon offsets in PlayerAttack when `look` is active.

## Feel checklist (play F5 for 10 minutes; write PASS / FAIL + a note for each)
| # | Check |
|---|---|
| 1 | Running starts instantly and stops crisply; turning snaps with a skid puff |
| 2 | Tap jump = small hop, hold = high jump; apex feels floaty for a moment; falling is a bit faster than rising |
| 3 | A long fall lands with squash, dust and a small shake |
| 4 | Feet never visibly slide on walk / run at full speed |
| 5 | Broadsword: 3-hit combo, the third lunges; enemies flinch with a short hitstop |
| 6 | Greatsword / hammer: clear wind-up, heavy impact, strong shake; dagger: fast, no hitstop spam |
| 7 | Pistol aims up / forward / down and kicks; shotgun pushes you back |
| 8 | Bow: visible draw, arrow leaves on release |
| 9 | Staff: raise, release at the tip; tome beam holds while channelling |
| 10 | Whip cracks at full extension; chakram / shuriken thrown from the hand |
| 11 | The weapon is in the hand in every frame, both facings |
| 12 | Every race reads as its own people at a glance (silhouette test: screenshot in greyscale) |
| 13 | Creator: every hairstyle, beard, outfit and colour shows on the preview and in game |
| 14 | Escape menu: portrait in gear, updates on equip, stats tooltips list sources |
| 15 | No dodge without gear; with dash gear the roll works |
| 16 | Shake 0 % and hitstop off in settings work |

Give the human the checklist with results and the contact sheets.
