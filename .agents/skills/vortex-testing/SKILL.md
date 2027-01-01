---
name: vortex-testing
description: >
  How to test and measure Vortex in Godot 4.7: import, boot check, the headless probes in tests/,
  performance timing with perf_probe.gd (sleep_usec = 0), screenshot tours that need a window,
  and how to report before/after numbers. Use after every Vortex change, for any speed problem,
  and when writing a new probe.
---

# Testing and measuring Vortex

## Every fresh checkout
```
godot --headless --path . --import
```
Without it `class_name` types do not resolve and assets fail to load.

## Boot check (after every change)
```
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error|Invalid call|Invalid assignment"
```
Must print nothing. Compare against the count before your change if the baseline is not clean.

## Probes
- Run one: `godot --headless --path . -s res://tests/<name>.gd` and read its PASS/FAIL lines.
- All: `GODOT=godot bash cline_tasks/tools/run_tests.sh` (ends with ALL GREEN when healthy).
- **Record the baseline before changing code**; several probes already fail (see HANDOFF P12).
- Godot exits 0 even on SCRIPT ERROR: always grep the output, never trust the exit code alone.
- Test scripts run with `-s` cannot see autoload types at compile time: never type a variable as
  `VortexPlayer`, `DroppedItem`, `TreasureChest`, `PauseMenu`; use `Node2D` + `get()`/`call()`.
- A probe that does not parse fails silently from the runner's point of view: check for
  `Parse Error` first.

## Performance
- **Always set `OS.low_processor_usage_mode_sleep_usec = 0`** in a timing probe. Headless Godot
  otherwise sleeps ~6.9 ms per frame and the numbers mostly measure the sleep.
- `tests/perf_probe.gd`: `godot --headless --path . -s res://tests/perf_probe.gd -- dig`
  (scenarios: `travel`, `dig`, `torch`; extra args = node names to disable for differential timing).
  It prints avg / p50 / p95 / p99 / worst ms, frames over 16.7 and 8.3 ms, spikes, and the
  renderer's block-build and light time.
- Report speed as a before/after table from the same scenario, same seed, same machine, run 2–3
  times (take the median). Name the scenario.
- Per-call cost: wrap the suspect function with `Time.get_ticks_usec()` in the probe, not in
  shipped code.

## Screenshots (need a real or virtual window, not `--headless`)
- `godot --path . -s res://tests/vortex_tour.gd` walks, attacks with 9 weapons, cycles time of
  day, rain and 5 biomes, and saves PNGs to `user://tour_shots/`.
- On Linux without a display: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . -s res://tests/vortex_tour.gd`.
- `tests/screenshots.gd` is the older single-shot version.
- Look at the images yourself before claiming a visual change works.
