# files/ — the tested end state, for reference

Every source file the pack creates or changes, exactly as it was when the whole
pack (14c + 14d + 14l) passed the full suite (`00_SUMMARY.md`, "Measured results").

- `scripts/`, `tests/`, `tools/` — the files at the END of the pack. A task file
  shows each file (or the diff) in the state that task needs; for a file several
  tasks touch (`p41_walls.gd`: 03 then 10; `world_generator.gd`: one registration
  per task; `worldgen_probe.gd`: 02 then 10), the copy here is the last state.
- `patches/` — `diff -u` of each changed existing file, original snapshot -> end
  state (`git apply` from the project root).
- Not here: art (`22_assets/`), data (`20_data_files/`), the art script
  (`21_art_pipeline/`). `project.godot` is not changed by the pack.

Use these to diff against your work when a VERIFY disagrees; implement from the
task files, in the order of `24_phases.md`.
