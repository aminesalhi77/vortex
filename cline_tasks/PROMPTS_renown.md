# Renown pack — Cline prompts (16A → 16D)

One new Cline chat per task, in order. Paste the whole block. The task files in `cline_tasks/tasks/` are the authority; these prompts only drive the chat.

**Before 16A:** unzip this pack into your project root. It only adds files inside `cline_tasks/` (tasks, files/step16a-d, reference/renown, art_tools/renown_badges.py, this file, README_renown.md). Commit it on its own: `git add cline_tasks && git commit -m "Renown task pack"`.

| # | Task | What |
|---|---|---|
| 16A | `16A_renown_core.md` | Renown core: ranks, levels, earning, boss seals, mining perks |
| 16B | `16B_renown_hud.md` | Renown on the HUD: badge, bar, popups, rank-up banner |
| 16C | `16C_renown_screen.md` | Renown screen on N |
| 16D | `16D_renown_combat.md` | Renown x combat: kill Renown and body perks |

---

## 16A — Renown core: ranks, levels, earning, boss seals, mining perks

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 16A (Renown core: ranks, levels, earning, boss seals, mining perks).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/README_renown.md
- cline_tasks/tasks/16A_renown_core.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -5 --oneline and show it. The top commit should be a finished task (show it). No Renown files may exist yet (scripts/core/renown.gd, data/renown.json): if they do, STOP.
3. git switch -c task16a

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step16a/ to the same path in the project, byte for byte (cp). The code is already compiled and tested in Godot 4.7.2 on a copy of this project: don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the edits from the task file, nothing else. TABS only. Then show me `git diff scripts/main.gd scripts/entities/treasure_chest.gd scripts/ui/crafting_ui.gd scripts/entities/mining_controller.gd project.godot cline_tasks/tools/run_tests.sh`.
If an anchor line from the task file isn't there, or a STOP rule in the task file applies: STOP, show me the function, propose the equivalent spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. renown_probe PASS=59 FAIL=0. Every older line the same as the baseline. perf_walk avg within 10% of the baseline. Boot with no SCRIPT ERROR.

STEP 6 - VISUAL (WITHOUT --headless)
Nothing visible changes yet (the HUD is 16B). Open the debug menu with * : the entries "Renown +500" and "Renown: defeat the next gate boss" exist; click them and check the Godot output shows no error.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files and the files edited in STEP 4 (check git status)
git commit -m "renown: ranks, levels, earning, boss seals, mining perks (Task 16A)"
git switch main && git merge --ff-only task16a && git branch -d task16a

FINAL REPORT
1. start and final commit  2. files copied  3. the wiring diff  4. run_tests table before/after  5. visual result  6. what I should look at with F5
```

---

## 16B — Renown on the HUD: badge, bar, popups, rank-up banner

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 16B (Renown on the HUD: badge, bar, popups, rank-up banner).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/README_renown.md
- cline_tasks/tasks/16B_renown_hud.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -5 --oneline and show it. The top commit must be "renown: ranks, levels, earning, boss seals, mining perks (Task 16A)". If not: STOP, show, wait.
3. git switch -c task16b

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step16b/ to the same path in the project, byte for byte (cp). The code is already compiled and tested in Godot 4.7.2 on a copy of this project: don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the edits from the task file, nothing else. TABS only. Then show me `git diff scripts/main.gd cline_tasks/tools/run_tests.sh`.
If an anchor line from the task file isn't there, or a STOP rule in the task file applies: STOP, show me the function, propose the equivalent spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. renown_hud_probe PASS=15 FAIL=0. Every older line the same as the baseline. perf_walk avg within 10% of the baseline. Boot with no SCRIPT ERROR.

STEP 6 - VISUAL (WITHOUT --headless)
Take a screenshot in the game (F5), mine a few blocks and use the debug menu's "Renown +500" until a rank-up. Compare with cline_tasks/reference/renown/hud.png and banner.png: badge, title, stars and bar top-left under the debug text; popups to the right of the bar; the banner in the middle. FAILURE: overlapping text, default font, banner never closing.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files and the files edited in STEP 4 (check git status)
git commit -m "renown: HUD badge, bar, popups, rank-up banner (Task 16B)"
git switch main && git merge --ff-only task16b && git branch -d task16b

FINAL REPORT
1. start and final commit  2. files copied  3. the wiring diff  4. run_tests table before/after  5. visual result  6. what I should look at with F5
```

---

## 16C — Renown screen on N

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 16C (Renown screen on N).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/README_renown.md
- cline_tasks/tasks/16C_renown_screen.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -5 --oneline and show it. The top commit must be "renown: HUD badge, bar, popups, rank-up banner (Task 16B)". If not: STOP, show, wait.
3. git switch -c task16c

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step16c/ to the same path in the project, byte for byte (cp). The code is already compiled and tested in Godot 4.7.2 on a copy of this project: don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the edits from the task file, nothing else. TABS only. Then show me `git diff scripts/main.gd scripts/core/input_bindings.gd cline_tasks/tools/run_tests.sh`.
If an anchor line from the task file isn't there, or a STOP rule in the task file applies: STOP, show me the function, propose the equivalent spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. renown_screen_probe PASS=16 FAIL=0. Every older line the same as the baseline. perf_walk avg within 10% of the baseline. Boot with no SCRIPT ERROR.

STEP 6 - VISUAL (WITHOUT --headless)
F5, debug menu: "Renown +500" a few times and "defeat the next gate boss", then press N. Compare with cline_tasks/reference/renown/screen.png. Esc closes it. With the inventory open, N does nothing. Settings -> Controls lists "Renown" on N.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files and the files edited in STEP 4 (check git status)
git commit -m "renown: Renown screen with rank ladder, seals and sources (Task 16C)"
git switch main && git merge --ff-only task16c && git branch -d task16c

FINAL REPORT
1. start and final commit  2. files copied  3. the wiring diff  4. run_tests table before/after  5. visual result  6. what I should look at with F5
```

---

## 16D — Renown x combat: kill Renown and body perks

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only). This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for. This chat does ONE task: TASK 16D (Renown x combat: kill Renown and body perks).

REQUIRED READS (completely, before running anything)
- .clinerules
- cline_tasks/README_renown.md
- cline_tasks/tasks/16D_renown_combat.md  <- the authority for this chat

SETUP
- GODOT = the Godot 4.7.2 executable (try godot, godot4, then search for Godot_v4.7*). Confirm with GODOT --version. Same command all chat. Always pass --path . ; --headless for imports and tests; never for screenshots.

STEP 1 - START CLEAN
1. git status must be clean. If not: STOP, show, wait.
2. git log -5 --oneline and show it. The top commit must be "renown: Renown screen with rank ladder, seals and sources (Task 16C)". AND git log --oneline must contain the Task 11A and Task 11B commits. If either is missing: STOP, show, wait.
3. git switch -c task16d

STEP 2 - BASELINE
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh -> keep the whole table. It must be ALL GREEN, or STOP.

STEP 3 - COPY THE FINISHED CODE
Copy every file the task file lists from cline_tasks/files/step16d/ to the same path in the project, byte for byte (cp). The code is already compiled and tested in Godot 4.7.2 on a copy of this project: don't rewrite, reformat or "improve" it. If a destination exists and is not empty: STOP.

STEP 4 - WIRING
Make exactly the edits from the task file, nothing else. TABS only. Then show me `git diff scripts/main.gd scripts/entities/player.gd scripts/combat/combat.gd cline_tasks/tools/run_tests.sh`.
If an anchor line from the task file isn't there, or a STOP rule in the task file applies: STOP, show me the function, propose the equivalent spot, wait.

STEP 5 - TEST
GODOT --headless --path . --import
GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh
Expected: ALL GREEN. renown_combat_probe PASS=13 FAIL=0, combat_probe_a/b (and c / weapon_fx if present) unchanged. Every older line the same as the baseline. perf_walk avg within 10% of the baseline. Boot with no SCRIPT ERROR.

STEP 6 - VISUAL (WITHOUT --headless)
F5: kill a slime and watch for the Renown popup. Debug: "defeat the next gate boss" x4 and "Renown +500" until Starbound: max life 130, max mana 130.

STOP CONDITIONS - stop, show the full output, explain in 1-2 sentences, propose the smallest fix, wait:
any FAIL or number below the baseline; any SCRIPT ERROR; perf more than 10% worse; a needed change outside the task file; a visual failure.
Never edit the copied files or a test to make something pass. Never start a second task in this chat.

STEP 7 - COMMIT
git add only: the copied files and the files edited in STEP 4 (check git status)
git commit -m "renown: combat Renown and rank perks on life, mana, defense, damage, speed (Task 16D)"
git switch main && git merge --ff-only task16d && git branch -d task16d

FINAL REPORT
1. start and final commit  2. files copied  3. the wiring diff  4. run_tests table before/after  5. visual result  6. what I should look at with F5
```
