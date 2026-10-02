# Cline prompts, in order

One **new Cline chat per prompt** (Act mode). Paste the whole code block. Don't change anything in it.
`START_HERE.md` has the order and what each step gives you.

| # | Prompt | Task |
|---|---|---|
| — | **R** | Resume a step Cline stopped in the middle of (usage limit, crash) |
| 1 | **U** | Install this pack update (once) |
| 2 | **10A** | The 208 weapons become items (icons, held by the handle, F8) |
| 3 | **11A** | Life, mana, death, hearts HUD |
| 4 | **11B** | Slimes, spawner, drops, F9 |
| 5 | **11C** | Every weapon attacks |
| 6 | **12** | Weapon animations |

`perf_walk` measures real frame times, so a busy PC can spoil one run; `run_tests.sh` retries it up to 3 times and the table may say "(run 2 of 3)". That is a pass. Three failed runs, or an average more than 10% slower than the baseline, is a real problem.

If your main branch is called `master` instead of `main`, Cline uses `master` wherever a prompt says `main`.

When Cline stops and asks you something, answer in that same chat. When it shows an error you don't understand, copy the error into a Claude chat.

**Before step 1:** in your project folder, delete the old `cline_tasks/` folder and unzip this one in its place. Everything from the old pack is inside the new one (patches, step files, art tools, block art, reference pictures), so nothing is lost.

All these steps were replayed on a copy of your October 2 project before handing them over; the numbers in "Expected" are the ones that replay printed.

---

## R — resume a step that stopped in the middle

Change only the `TASK` line.

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for.

TASK: 10A   (the step the previous chat was doing: U, 10A, 11A, 11B, 11C or 12)

A previous Cline chat was doing this step and stopped before the end (usage limit). Don't start over blindly and don't throw work away.
1. Run and show me: git status, git branch -a, git log -5 --oneline, git stash list.
2. Read completely: .clinerules, cline_tasks/START_HERE.md, cline_tasks/PROMPTS.md (the prompt for this TASK) and the task file it names.
3. Make a table: every step of that prompt -> done / half done / not done, with the evidence (commit, branch, changed file).
4. Then STOP and wait for me to reply "continue".
5. After "continue": finish the remaining steps exactly as that prompt says, with all its rules, tests, visual check, commit and final report. If half-done changes look wrong or you can't tell what they are, show them and ask; never delete them on your own.
```

---

## U — install this pack update (once, before 10A)

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE step: STEP U (commit the new task pack, small doc updates, baseline tests). No .gd, .tscn or project.godot change in this chat.

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/README.md

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command for the whole chat. Always pass --path . ; --headless for imports and tests.

STEP 1 - CHECK
1. git status: the only changes allowed are inside cline_tasks/ (I replaced the folder with the new pack). Any change outside cline_tasks/: STOP, show it, wait.
2. git log -3 --oneline and show it. The top commit should be task 04 ("feat: placeable planks and stone bricks, dark stone recipes" or similar). If the top commit is something else, STOP, show it, wait.
3. Check that cline_tasks/.gdignore exists (an empty file). If it's missing, create it (empty). It stops Godot from loading the pack's scripts.

STEP 2 - SMALL EDITS (docs and ignore rules only)
1. .gitignore: add these lines if missing: .test_logs/   screenshots_now/
2. .clinerules, "## Progress notes": replace the whole list under that heading with exactly:
   - Done: tasks 01-04 (renderer + light grid, trees, tool tiers, placing, 415 icons + Deep Well UI, 121 blocks, building blocks, torch).
   - Tile ids are saved in saves later: never renumber. 0-28 terrain, 29 torch, 30 planks, 31 stone brick. Next new tile id: 32.
   - Next: the combat steps in cline_tasks/START_HERE.md (10A, 11A, 11B, 11C, 12), one Cline chat each, prompts in cline_tasks/PROMPTS.md.
   - Tests: GODOT=<godot> bash cline_tasks/tools/run_tests.sh must end with ALL GREEN.
3. .clinerules, "### Key invariants": replace the line "- Combat: ONE damage pipeline function. Never compute damage inline." with
   "- Combat: ONE damage path, `Combat.hit()` (from task 11A). No `hp -=` anywhere else. Never compute damage inline."
   and replace the line "- Combat: i-frames tracked PER source, not globally." with
   "- Combat: the player gets i-frames after any hit (`Health.invuln_time`, Terraria-style); one swing or one projectile hits a given enemy only once."
4. .clinerules, "## Test workflow": in the code block, change "PASS=19 FAIL=0 (number grows as tasks add checks)" to "PASS=27 FAIL=0 (number grows as tasks add checks)" and add this line before the "- Boot:" line:
   "- Everything:  GODOT=godot bash cline_tasks/tools/run_tests.sh  → ALL GREEN (one table for all tests)"
Change nothing else. Show me `git diff .gitignore .clinerules`.

STEP 3 - BASELINE
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN with cave_probe 161, gameplay_probe 27, ui_probe 26, tiles_probe 7, perf_walk PERF PASS, boot ok; the weapons/combat tests show "-" (not added yet).
If anything else: STOP, show the table and the failing log, wait.

STEP 4 - COMMIT
git status must show only: cline_tasks/, .gitignore, .clinerules (and nothing from .test_logs/).
git add cline_tasks .gitignore .clinerules
git commit -m "cline_tasks: pack update (10A-12 tested), docs"

FINAL REPORT
1. start and final commit  2. the .gitignore/.clinerules diff  3. the run_tests table
```

---

## 10A — the 208 weapons become items

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 10 PART A (the 208 class weapons as items: icons, held by the handle, F8 gives weapons). Only Part A. Part B is replaced by task 11C: never do Part B.

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/tasks/10_weapons.md  (Part A only)

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

CONTEXT
- The patch cline_tasks/patches/10_weapons_items.patch was checked against this project on October 2: `git apply --check` passes (only line offsets in player.gd, item_registry.gd and main.gd) and all tests stay green with weapons_probe 13/13.
- Your main has more than the pack (light grid, autotiling, torch, 02b UI with blur, 02c tiles, task 04 blocks). All of it must survive. The patch only touches: data/weapons_catalog.json, assets/weapons/ (832 PNGs), scripts/items/item_registry.gd, scripts/entities/player.gd (set_held), scripts/main.gd (F8), tests/ui_probe.gd, tests/weapons_probe.gd.

STEP 1 - START CLEAN
1. git status must be clean. If it isn't: STOP, show, wait.
2. git log -3 --oneline: the top commit must be "cline_tasks: pack update (10A-12 tested), docs" (from step U). If not: STOP, show, wait.
3. git switch -c task10a

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - APPLY THE PATCH
git apply --check -v cline_tasks/patches/10_weapons_items.patch
- If the check passes: git apply cline_tasks/patches/10_weapons_items.patch
- If the check FAILS: STOP. Show me the exact error (file and hunk). Don't hand-merge, don't use --reject, don't copy whole files over existing ones. Wait for me.
Then: git diff --stat (expect the 7 paths above + assets/weapons/).

STEP 4 - TEST
GODOT --headless --path . --import   (imports 832 new PNGs; may take a minute)
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. weapons_probe PASS=13 FAIL=0. cave_probe 161, gameplay_probe 27, ui_probe 26, tiles_probe 7 exactly as the baseline. perf_walk PERF PASS, avg within 10% of the baseline. Boot ok.

STEP 5 - VISUAL (WITHOUT --headless)
GODOT --path . -s res://tests/screenshots.gd, then compare screenshots_now/ with cline_tasks/reference/ (same names): nothing may change except new weapon icons where weapons show. Then tell me: press F5, press F8 a few times, open the inventory: weapons with real icons, held by the handle.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any test below its baseline or a new FAIL; any SCRIPT ERROR; perf more than 10% worse; the patch check fails; a visual failure.
Never edit or disable a test to make it pass. Never start a second task in this chat.

STEP 6 - COMMIT
git add -A (check git status first: only the patch's files; nothing from .test_logs/ or screenshots_now/)
git commit -m "weapons: 208 special weapons as items (icons, catalog, F8 dev key)"
git switch main && git merge --ff-only task10a && git branch -d task10a
(If your main branch is called master, use master.)

FINAL REPORT
1. start and final commit  2. files changed (git diff --stat)  3. run_tests table before/after  4. visual result  5. where the catalog and sheets are (expected: data/weapons_catalog.json, assets/weapons/<class>/<id>/)
```

---

## 11A — life, mana, death, hearts HUD

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 11A (life, mana, death/respawn, hearts HUD).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/tasks/11A_life_and_hud.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -3 --oneline: the top commit must be "weapons: 208 special weapons as items (icons, catalog, F8 dev key)". If not: STOP, show, wait.
3. git switch -c task11a

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step11a/ to the same path in the project, byte for byte (cp). The code is already compiled and tested in Godot 4.7.2 on this project: don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the main.gd and project.godot edits from the task file, nothing else. TABS only. Then show me `git diff scripts/main.gd project.godot`.
If an anchor line from the task file isn't in main.gd: STOP, show me the function, propose the equivalent spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. combat_probe_a PASS=27 FAIL=0. Every older line the same as the baseline. perf_walk avg within 10% of the baseline.

STEP 6 - VISUAL (WITHOUT --headless)
GODOT --path . -s res://tests/screenshots.gd
screenshots_now/hud.png must now show hearts and mana stars top-right like cline_tasks/reference/combat/hud_hearts.png (taken from your game), with the pixel font. Every other screenshot unchanged from before. FAILURE: no hearts, hearts overlapping other HUD text, default font, anything else changed.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files, scripts/main.gd, project.godot (check git status)
git commit -m "combat: health, life/mana, death + respawn, hearts HUD (Task 11A)"
git switch main && git merge --ff-only task11a && git branch -d task11a

FINAL REPORT
1. start and final commit  2. files copied  3. the wiring diff  4. run_tests table before/after  5. visual result  6. what I should look at with F5
```

---

## 11B — slimes, spawner, drops, F9

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 11B (slimes, spawner, enemy drops, F9, drops land in caves).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/tasks/11B_enemies.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -3 --oneline: the top commit must be "combat: health, life/mana, death + respawn, hearts HUD (Task 11A)". If not: STOP, show, wait.
3. git switch -c task11b

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step11b/ to the same path, byte for byte (cp). Don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING + THE DROP FIX
Make exactly the main.gd edits and the dropped_item.gd fix from the task file, nothing else. TABS only. F9 goes right after the F8 branch in _unhandled_input(), with the same DEV_WEAPON_KEY guard (the task file shows it). Show me `git diff scripts/`.
If an anchor line isn't there: STOP, show the function, propose the spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. combat_probe_b PASS=12 FAIL=0. combat_probe_a and every older line the same as the baseline (gameplay_probe must still pass with the drop fix). perf_walk avg within 10% (the spawner is running; don't disable it to pass).

STEP 6 - VISUAL (WITHOUT --headless)
GODOT --path . -s res://tests/screenshots.gd -> every screenshot like before (slimes may appear in a shot: fine).

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files, scripts/main.gd, scripts/entities/dropped_item.gd (check git status)
git commit -m "combat: slimes, spawner, enemy drops, F9, drops land in caves (Task 11B)"
git switch main && git merge --ff-only task11b && git branch -d task11b

FINAL REPORT
1. start and final commit  2. files copied  3. the diff of main.gd and dropped_item.gd  4. run_tests table before/after  5. what I should try with F5 (slimes, F9, getting hurt, a drop in a cave)
```

---

## 11C — every weapon attacks

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 11C (every weapon attacks: 9 attack rigs, projectiles, minions, mana).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/tasks/11C_weapon_attacks.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -3 --oneline: the top commit must be "combat: slimes, spawner, enemy drops, F9, drops land in caves (Task 11B)". If not: STOP, show, wait.
3. git switch -c task11c

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step11c/ to the same path, byte for byte (cp). If a destination exists and is not empty: STOP.

STEP 4 - CHECK THE 10A CATALOG (task file, Step 1)
Run the two commands from the task file and tell me where weapons_catalog.json and the sheets are. Expected: data/weapons_catalog.json and assets/weapons/<class>/<id>/ (already in WeaponCatalog.CATALOG_PATHS; the catalog's paths are res:// paths). Only if they're somewhere else: add the path (the only allowed edit in the copied files) and show me the diff.

STEP 5 - WIRING
Make exactly the main.gd edits from the task file (Step 2), nothing else. TABS only. Keep lines your _update_mining() has that aren't in the task's version. Show me `git diff scripts/main.gd`.
If an anchor isn't there: STOP, show the function, propose the spot, wait.

STEP 6 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. combat_probe_c PASS=25 FAIL=0 (208 catalog weapons, all 9 rigs, every weapon attacks the way its rig.kind says, every sprite sheet resolves). Every older line the same as the baseline. perf_walk within 10%.

STEP 7 - VISUAL (WITHOUT --headless)
Copy cline_tasks/tools/combat_shots.gd to tests/combat_shots.gd. Run GODOT --path . -s res://tests/combat_shots.gd
Open screenshots_now/combat_*.png next to cline_tasks/reference/combat/attacks_1_melee.png, attacks_2_ranged_magic.png, attacks_3_beam_nova_summon_whip.png and attacks_4_aiming_left.png (taken from your game after task 12). Use the expected-differences and FAILURE lists in the task file. Also run GODOT --path . -s res://tests/screenshots.gd: the 7 old screenshots unchanged.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure; the pickaxe no longer mines.
Never edit the copied files (except CATALOG_PATHS / SHEET_ROOTS) or a test to make something pass. Never start a second task in this chat.

STEP 8 - COMMIT
git add only: the copied files, tests/combat_shots.gd, scripts/main.gd (check git status; screenshots_now/ must not be staged)
git commit -m "combat: every weapon attacks - swing/thrust/shoot/cast/beam/nova/summon/whip (Task 11C)"
git switch main && git merge --ff-only task11c && git branch -d task11c

FINAL REPORT
1. start and final commit  2. files copied  3. catalog + sheet paths found  4. the main.gd diff  5. run_tests table before/after  6. visual result per reference sheet  7. what I should try with F5 (F8, F9, one weapon of each class, then the pickaxe)
```

---

## 12 — weapon animations

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 12 (each weapon plays its own animation sheets).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/START_HERE.md
- cline_tasks/tasks/12_weapon_animations.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -3 --oneline: the top commit must be "combat: every weapon attacks - ... (Task 11C)". If not: STOP, show, wait.
3. git switch -c task12

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step12/ to the same path, byte for byte (cp). If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the main.gd edits from the task file, nothing else. TABS only. Show me `git diff scripts/main.gd`.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. weapon_fx_probe PASS=4 FAIL=0. Every older line the same as the baseline. perf_walk within 10%.
Then open .test_logs/weapon_fx_probe.log. Expected: NO "WARN sprite names" line (all 18 sprite names of the 208 weapons are mapped). If there is one, show me the names and STOP.

STEP 6 - VISUAL (WITHOUT --headless)
GODOT --path . -s res://tests/combat_shots.gd
Compare screenshots_now/combat_*.png with cline_tasks/reference/combat/attacks_1_melee.png, attacks_2_ranged_magic.png, attacks_3_beam_nova_summon_whip.png and attacks_4_aiming_left.png. They were taken from your game with exactly this code, so they should match closely (only your sky background may differ). Use the FAILURE list in the task file. Also run GODOT --path . -s res://tests/screenshots.gd: the 7 old screenshots unchanged.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files, scripts/main.gd (check git status; screenshots_now/ must not be staged)
git commit -m "combat: weapon animation sheets - slashes, muzzle flashes, trails, beams, novas, eruptions, hits (Task 12)"
git switch main && git merge --ff-only task12 && git branch -d task12

FINAL REPORT
1. start and final commit  2. files copied  3. the main.gd diff  4. run_tests table before/after  5. visual result per reference sheet  6. what I should try with F5
```
