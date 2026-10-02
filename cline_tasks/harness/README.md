# Combat test environment (optional)

This is the small Godot project Claude used to build and test tasks 11A–12 without your full game.
It is not needed to run the tasks. It's here so you (or Cline) can test combat changes in seconds.

- `scripts/world/world_data.gd`, `constants.gd`, `item_*.gd`, `ui_theme.gd`, `data/*.json`: copies of your game files (from the task pack's step folders).
- `scripts/combat/`: exactly the files in `cline_tasks/files/step11a..step12`.
- `tests/harness/mock_main.gd`: a stand-in for `main.gd` with **exactly** the wiring the 11A–12 task files add. `stub_player.gd`: a stand-in for VortexPlayer (feet origin, 14×26 box).
- `assets/weapons/`: the 16-weapon Armory sample (the full 208 are in your game after task 10A).

Run (from the project root):
```
GODOT=<your godot> bash cline_tasks/harness/run.sh            # 51 + 21 harness checks + the 4 game probes
GODOT=<your godot> bash cline_tasks/harness/run.sh --shots    # also writes shots/*.png (needs a window)
bash cline_tasks/harness/sync_from_game.sh                      # refresh the copies from your game
```
Results on October 2 (Godot 4.7.2, harness copies synced from your October 2 project): combat_harness 51/51, fx_harness 21/21, combat_probe_a 26/26, combat_probe_b 12/12, combat_probe_c 25/25, weapon_fx_probe 4/4.
The harness only has the 16-weapon sample. The full 208-weapon checks run in your real game (`tools/run_tests.sh`), where the October 2 replay gave combat_probe_a 27, combat_probe_b 12, combat_probe_c 25, weapon_fx_probe 4.
The cline_tasks/.gdignore keeps your game from loading anything in here.
