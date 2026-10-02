# Prompts to paste into Cline

Use **one new Cline chat per task**. Paste prompt 0 once, in the very first chat. For every task after that, paste prompt 1 and change only the `TASK FILE` line. After the patches are in, prompt 2 checks the look against the reference pictures.

---

## Prompt 0 — first chat only (setup check, changes nothing in the game)

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only).
A task pack is in cline_tasks/ at the project root. Read cline_tasks/README.md and cline_tasks/MASTER_PROMPT.md completely.

This chat is only a setup check. Do NOT change any game file.
1. Find the Godot 4.7.2 executable on this machine. Try: godot, godot4, then search for "Godot_v4.7*" in common install folders. Run it with --version and tell me the exact command you will use as GODOT in all later chats.
2. If this folder is not a git repository: run git init. Make sure .gitignore contains .godot/, saves/ and screenshots_now/ (add the missing lines). Then commit everything as "baseline before cline_tasks".
3. If it IS a git repository: make sure `git status` is clean. If it isn't, show me the changes and ask before committing them as "baseline before cline_tasks".
4. Check that cline_tasks/.gdignore exists. It stops Godot from loading the pack's scripts.
5. Run: GODOT --headless --path . --import, then GODOT --headless --path . -s res://tests/cave_probe.gd and show me the last line (PASS=.. FAIL=..).
6. Report: the Godot command, the git state, and the test result. Then stop.
```

---

## Prompt 1 — every task (change only the TASK FILE line)

```
You are working on my Godot 4.7.2 game "Vortex" (2D side-view, GDScript only).
The task pack is in cline_tasks/. Read these completely before acting: .clinerules, cline_tasks/README.md, and the task file below.

TASK FILE: cline_tasks/tasks/01_apply_performance_fix.md

This message is an instruction to act, not a question. It counts as the "go" that .clinerules asks for.

HOW TO WORK
1. Start clean. `git status` must show no changes. If it shows any, stop and show them to me. Then make sure the previous task's commit exists (git log -3) and tell me which commit you are starting from.
2. Follow the task file step by step. It is the authority. If .clinerules and the task file disagree, the task file wins for this task.
3. Tasks 01, 02, 02b, 02c and 13 contain FINISHED, TESTED code. APPLY them exactly with `git apply` (run `git apply --check` first). If the check fails, use the copy-files fallback the task file describes. Do NOT rewrite, reformat, "improve", partially apply, or hand-merge these patches. Do NOT touch files the patch doesn't touch. One exception: if the check for task 13 fails, follow its step 3, which ports the world_renderer.gd change by hand.
4. For tasks where you write the code yourself (03 to 09): write a short plan first (files + what changes in each), then implement it. Make small, surgical edits. Follow .clinerules (typed GDScript, tabs, no invented Godot API). Use UITheme for any UI. Never hand-edit the art PNGs.
5. Use the Godot command from the setup chat (call it GODOT). Always pass --path . to it. Use --headless for tests and imports, never for screenshots.
6. After the code: run GODOT --headless --path . --import, then EVERY command in the task's "Done when" section, and also:
   GODOT --headless --path . -s res://tests/cave_probe.gd
   GODOT --headless --path . -s res://tests/gameplay_probe.gd   (after task 02)
   GODOT --headless --path . -s res://tests/ui_probe.gd         (after task 02b)
   GODOT --headless --path . -s res://tests/tiles_probe.gd      (after task 02c)
   GODOT --headless --path . -s res://tests/smooth_probe.gd     (after task 13)
   GODOT --headless --path . -s res://tests/perf_walk.gd
   GODOT --headless --path . res://scenes/main.tscn --quit-after 400   (must print no "SCRIPT ERROR")
   Show me the exact PASS/FAIL lines.
7. If any test fails or Godot prints SCRIPT ERROR: STOP. Show the full error and the file/line, explain the cause in one or two sentences, propose the smallest fix, and wait for my OK. Don't try random fixes, and don't disable or edit tests to make them pass.
8. From task 02b on, also do the VISUAL CHECK below.
9. When everything passes, commit with the commit message from the task file.
10. Finish with a short report: what changed (files), the test results, the visual-check result, and what I should look at in the game myself (F5).

VISUAL CHECK (from task 02b on)
a. If tests/screenshots.gd doesn't exist, copy cline_tasks/tools/screenshots.gd to tests/screenshots.gd.
b. Run WITHOUT --headless (it opens a window and closes itself after about 5 seconds):
   GODOT --path . -s res://tests/screenshots.gd
c. It writes screenshots_now/menu.png, hud.png, inventory.png, crafting.png, held_item.png, terrain_close.png and cave.png. Compare each one with the file of the same name in cline_tasks/reference/. If you can view images, look at both and list every difference. If you can't, tell me to open both folders side by side.
d. Differences that are FINE: my own painterly sky/background images, my own menu blur shader, the FPS number, and tiny 1-pixel offsets.
   Differences that are NOT fine: colored squares instead of item icons, default grey Godot buttons/panels, flat single-color blocks, a blurred inventory panel, missing gold frames, missing pixel font, an empty hotbar, no pickaxe in the player's hand. Report any of these as a failure.

NEVER
- edit or delete art in assets/items, assets/ui, assets/tiles/vortex or assets/tiles/custom by hand
- change project.godot unless the task says so
- run more than one task in this chat
- skip a test or mark a task done with a failing test
```

Task order (one chat each, change the TASK FILE line):
1. `cline_tasks/tasks/01_apply_performance_fix.md`
2. `cline_tasks/tasks/02_apply_gameplay_fixes.md`
3. `cline_tasks/tasks/02b_items_and_ui.md`
4. `cline_tasks/tasks/02c_blocks.md`
5. Then prompt 2 below (full visual check)
6. `cline_tasks/tasks/03_cleanup_project.md`
7. `cline_tasks/tasks/04_building_blocks.md`
8. `cline_tasks/tasks/05_health_damage_death.md`
9. `cline_tasks/tasks/06_first_enemy.md`
10. `cline_tasks/tasks/07_save_load.md`
11. `cline_tasks/tasks/09_blocks_autotile_worldgen.md`: Part A in one chat, Part B in the next, Part C in the next. Add the line `PART: A` (or B, or C) under TASK FILE.
12. Skip 08 for now.

---

## Prompt 2 — full visual check after 02c (changes nothing)

```
You are working on my Godot 4.7.2 game "Vortex". Tasks 01, 02, 02b and 02c are applied.
This chat is only a check. Don't change any game file.

1. Run all tests and show the PASS/FAIL lines:
   cave_probe, gameplay_probe, ui_probe, tiles_probe, perf_walk (GODOT --headless --path . -s res://tests/<name>.gd),
   and GODOT --headless --path . res://scenes/main.tscn --quit-after 400 (no SCRIPT ERROR).
2. Copy cline_tasks/tools/screenshots.gd to tests/screenshots.gd if missing. Run it WITHOUT --headless:
   GODOT --path . -s res://tests/screenshots.gd
3. Compare screenshots_now/*.png with cline_tasks/reference/*.png (same names). For each of the 7 pictures, say "matches" or list the differences. Use the FINE / NOT FINE lists in cline_tasks/MASTER_PROMPT.md.
4. If something is NOT fine: find which task's change is missing (compare the files with cline_tasks/files/step2b/ and step2c/). Report the cause and the smallest fix, then wait for my OK.
```
