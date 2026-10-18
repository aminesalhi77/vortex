# SB-00 — Environment, rules, baseline

**Goal:** the tools run on this machine, the agent rules know about the pack, and there is a "before" capture to compare against.

## Read first
`.clinerules`, `cline_tasks/starbound_pack/START_HERE.md`, `docs/skills/character-art-hd.md`.

## Steps
1. **Godot 4.7.x** on the PATH as `godot` (the project says 4.7). Check: `godot --version` → `4.7.x.stable`. If it is missing: download the official build from https://godotengine.org/download (Windows: the `.exe`; put its folder on PATH or set `GODOT=<full path>` for the test scripts).
2. **Python 3.10+ with Pillow and numpy:** `python -m pip install pillow numpy` (Linux system Python: add `--break-system-packages`). Check: `python cline_tasks/starbound_pack/tools/sbclean.py` prints its usage.
3. **Image editor for pixel touch-ups (optional):** Aseprite (paid, or compiled free) or LibreSprite / Pixelorama (free). Only needed to fix a stray pixel in a cleaned PNG before `materials`; the pipeline never requires it.
4. **Agent rules** (the planner already added these; check they are there):
   - `.clinerules` skill table has the row for `docs/skills/character-art-hd.md`, and "Progress notes" names the SB pack as the current track.
   - `.kilocode/rules/00-vortex.md` exists and points Kilo Code at `.clinerules`.
   - Add `.test_logs/`, `.art_export/` and `art_src/work/` to `.gitignore` if they are not there.
5. **Baseline capture** (needs a display; on Linux use `xvfb-run -a`):
   `godot --path . --rendering-driver opengl3 -s res://cline_tasks/starbound_pack/tools/sprite_capture.gd -- race=human gender=male anims=idle,run,jump,attack weapon=ember_blade out=.test_logs/sb00_placeholder.png`
   Open the PNG: four rows of the placeholder hero, the ember blade drawn at the hand in the attack row.
6. Run the test suite once and write down the counts (they are the baseline for every later task): `GODOT=godot bash cline_tasks/tools/run_tests.sh`.

## Done when
- `godot --version` is 4.7.x, `sbclean.py` prints usage, the capture PNG exists and looks right.
- `.clinerules` has the new row and note; `.kilocode/rules/00-vortex.md` exists.
- Test suite ALL GREEN (unchanged from before the pack), boot check has no `SCRIPT ERROR`.
