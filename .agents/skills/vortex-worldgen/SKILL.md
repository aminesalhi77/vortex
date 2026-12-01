---
name: vortex-worldgen
description: >
  Vortex world generation rules: the ordered pass pipeline in scripts/world/gen/, determinism,
  per-pass seeds, and how to gate any change to generated output behind a GEN_VERSION bump so
  existing saves keep their world. Use for any change to caves, walls, ores, biomes, structures,
  railways or world-creation speed in Vortex.
---

# Vortex world generation

## Shape of the pipeline
- `scripts/world/gen/world_generator.gd` runs an ordered list of passes from
  `scripts/world/gen/passes/pNN_*.gd` (each extends `GenPass`) over a `WorldGrid`.
- Every tuning number lives in `WorldGenConfig` (`worldgen_config.gd`). Tile ids, hardness and
  pickaxe tiers live in `Constants`. Never add literals to passes or `world_data.gd`.
- Randomness: each pass uses its own `rng` / `GenRng.hash3(x, z, seed)` from
  `GenRng.pass_seed(world_seed, pass_name)`. **Pass names are frozen once shipped**: renaming a
  pass changes its seed and so the world. A planner never reads `grid.tiles`.
- A save stores only seed + size + player edits. **Loading regenerates the world from the seed**,
  so world-creation speed is also load speed.

## Changing generated output (the GEN_VERSION gate)
Any change that alters which tile/wall/meta ends up in a cell for a given seed must not change
worlds that already exist. Do it the way the railways change was done:

1. Find that precedent first: `grep -rn "GEN_VERSION\|gen_version" scripts tests` and read how the
   railway pass checks the version the world was created with. Copy that pattern exactly.
2. Bump `WorldGenConfig.GEN_VERSION` by one, and note in a comment what this version changed.
3. Make the new behaviour conditional on the world's creation version (`>= new version`); keep the
   old code path for older worlds, byte for byte.
4. Make sure the creation version is what the save records, so an old save reloads with old rules.
5. Tests: `worldgen_probe` must still pass; add a check that the old version produces the old
   output (hash) and the new version the new one. `world_grid.gd` has a SHA-256 over every array.

Changes that only affect **speed** with identical output (e.g. skipping work whose result is
overwritten later) need no bump, but **prove** identical output: compare the grid hash before and
after on 2–3 seeds and all sizes you can afford ("test" is fast).

Changes to **visual-only** data that is not saved and not part of edits (walls, per HANDOFF) still
change what an old world looks like; gate them anyway unless the user says otherwise.

## Measuring
- Time each pass: the generator/debug code (`worldgen_debug.gd`) can report per-pass ms; if not,
  wrap `run()` with `Time.get_ticks_usec()` in a probe, never in shipped code.
- Report world creation time before/after for "test" and "small" sizes, same seed.

## Tests
`godot --headless --path . -s res://tests/worldgen_probe.gd`, `cave_probe.gd`, `ore_probe.gd`,
`biome_probe.gd`, `lighting_probe.gd` (walls). Record PASS/FAIL counts before you start so you
can tell new failures from old ones.
