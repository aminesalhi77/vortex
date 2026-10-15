# FIX 05 — ores not visible (B5)

Self-contained. You do not need to read any other file in this pack.

---

## CONTEXT

**The report.** Ores are not visible in the current test save. The reasoning
given was: "Ore passes run at generation time; older saves were generated before
ores existed. On a fresh world with `GEN_VERSION = 4`, ore should appear. Verify
the ore passes and wall pass are both registered in `world_generator.gd`
`PASS_SCRIPTS` in a valid order (walls after ores, both after finalize)."

**Both halves of that reasoning are wrong, and I am telling you so rather than
sending you to change working code.**

### The pass registration is correct. Do not reorder it.

```gdscript
# scripts/world/gen/world_generator.gd:14-46
const PASS_SCRIPTS: Array[Script] = [
	p01_reset, p02_heightmap, p03_layer_lines, p04_fill_columns, p05_bedrock,
	# Phase 3 — ores, gems, topsoil pockets (task 14b). Run BEFORE caves so
	# worms cut through veins and ore shows in cave walls (Terraria order).
	p10_topsoil_pockets, p11_ore_bands, p12_gems,
	# Phase 4 — caves
	p13_cave_plan, p14_small_holes, p15_topsoil_caves, p16_rock_caves,
	p16a_canals, p16b_ravines, p17_big_rooms, p18_boss_rooms, p19_wells,
	p20_entrances, p09_surface_tunnels,
	# Phase 6 — pocket rocks. After caves so blobs never refill tunnels.
	p25_pocket_rocks,
	# Phase 11 — final validation
	p40_finalize,
	# Phase 11 — walls (task 44c)
	p41_walls,
]
```

The brief asks for "walls after ores, **both after finalize**". The ore passes
being after `finalize` would be **wrong**: `p40_finalize` is the validation pass
and it checks that every sampled tile id has a palette — ore placed after it is
never validated. More importantly ore must run **before** the cave passes so
that worms cut through veins and ore shows in a cave wall, which is the Terraria
order the comment cites and which `ore_bands.json`'s `pass.order` numbers
(`topsoil_pockets` 10, `ore_bands` 11, `gems` 12, `pocket_rocks` 25) agree with.

So: ores at 10/11/12 before caves at 13-20, `pocket_rocks` at 25 after caves,
`finalize` at 40, `walls` at 41. **This order is correct and matches both
`ore_bands.json` and Task 44c §4.1. Change nothing in `PASS_SCRIPTS`.**

### An "old save from before ores existed" is impossible

`scripts/core/save_manager.gd:7-8` states the format, and the code holds it:

```
The world is a pure function of (seed, size, GEN_VERSION), so a save only has
to carry the seed plus everything the player changed.
```

`build_world_data()` (line 276-294) writes `seed`, `seed_text` and `size`, plus
the edit deltas in `edits.bin`. **It never writes tiles.** `load_into()`
(line 471-479) calls `world.load_edits(read_edits(folder))` onto a world
`main.gd:102` already regenerated from `(seed, size)` under the *current*
`GEN_VERSION`:

```gdscript
# scripts/main.gd:101-102
var pre: WorldGrid = GameSession.take_pregenerated(world_seed, world_size)
world = WorldData.new(world_seed, world_size, pre)
```

`GEN_VERSION` appears in exactly one key, `WorldPregen.key_for()`
(`world_pregen.gd:40-41`), which is the *in-session preview cache* key. It is
not in the save and nothing compares it on load.

**So every save, however old, has ores the moment the ore passes exist. There is
no stale-world path to fix.** If you were told to make a fresh world to see ore,
that was a false lead.

### What is actually wrong — three real things

**1. `Constants.exposed_variant()` has zero call sites.**

```bash
# the only matches outside constants.gd / tile_generator.gd are item and boss lookups
scripts/items/item_registry.gd:45-49    # T_*_EXPOSED -> item id
scripts/bosses/bosses.gd:27-30          # T_*_EXPOSED -> boss id
```

`EXPOSED_FOR_ORE` (`constants.gd:339-345`) and `exposed_variant()` (line 348)
are never called by any pass, by the carver, or by the renderer. The five
`T_*_EXPOSED` ids (`T_COPPER_EXPOSED` = 24 … `T_OBSIDIAN_EXPOSED` = 28) are
therefore **never placed in the world**, despite having art
(`tile_generator.gd` `IMAGE_TILES`), palettes, hardness, pickaxe tiers, item
mappings and boss mappings.

Their whole purpose is stated at `constants.gd:242-243`: *"Exposed ore: the
stone body with the vein showing through, tinted to the metal so the two read
apart at a glance in a dark tunnel."* Compare the palettes — buried
`T_COPPER` is `(0.74, 0.50, 0.34)` against `T_STONE` `(0.50, 0.52, 0.56)`;
the exposed form is a deliberately brighter read. Ore in a cave wall currently
draws the **buried** art, which is exactly the "hard to spot in a dark tunnel"
case the exposed variant exists to solve.

**2. Ore starts deeper than the topsoil host suggests.**
`ore_bands.json` gives coal `depth_min: 10` and copper `depth_min: 12`, but the
`topsoil` layer's `host` list is `["T_STONE"]` only — and `p04_fill_columns`
fills dirt from the surface down to `grid.rock_line[cx]`, which
`p03_layer_lines.gd:44` puts `55-85` tiles below the surface (`8` on mountain
peaks). So in practice the shallowest ore sits at the rock line, not at depth
10-12. That is **not a bug** — it is Terraria-correct (no ore in the dirt layer)
— but it means "I dug 20 tiles and saw no ore" proves nothing. Step 0.2 measures
the real shallowest depth so you stop chasing it.

**3. Nothing surfaces `grid.ore_stats`.**
`WorldGrid.ore_stats` and `ore_layout` (`world_grid.gd:62-64`) are filled by
`OreConfig.record_ore_stat()` and never printed, logged or asserted anywhere
outside the (absent) probes. There is no way to tell at a glance whether ore
generated. Step 1 fixes that with one `print` behind the generator's existing
`verbose` flag.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it. **Step 0.2 is the whole point of this file:
it answers "is there ore in the world or not" with a number.**

### 0.1 — The registration and the save format, in the tree

```bash
sed -n '/^const PASS_SCRIPTS/,/^]$/p' scripts/world/gen/world_generator.gd
grep -n "^const GEN_VERSION" scripts/world/gen/worldgen_config.gd
sed -n '276,300p' scripts/core/save_manager.gd
sed -n '460,500p' scripts/core/save_manager.gd
sed -n '38,45p'   scripts/world/gen/world_pregen.gd
sed -n '96,106p'  scripts/main.gd
cat scripts/world/gen/passes/p11_ore_bands.gd
cat scripts/world/gen/passes/p12_gems.gd
grep -n "exposed_variant\|EXPOSED_FOR_ORE" -r scripts/
python3 -c "import json; d=json.load(open('data/ore_bands.json')); print(json.dumps({'layers':d['layers'],'passes':d['passes'],'never_replace':d['never_replace']}, indent=1))"
python3 -c "import json; d=json.load(open('data/ore_bands.json')); [print(b['ore'], b['tile_const'], b['pass'], b['depth_min'], b['depth_max'], b['layers'], b['clusters_per_1000_columns']) for b in d['bands']]"
```

### 0.2 — DECISION: does ore generate, and where?

Write `res://tests/tmp_b5_probe.gd`, run it, paste the output, delete it.
Read-only.

```gdscript
extends SceneTree

# Throwaway: does ore exist, how much, and how shallow?
const SEED := 12345        # <-- the seed of the save that shows the bug
const SIZE := "medium"     # <-- and its size

func _init() -> void:
	var gen := WorldGenerator.new()
	gen.verbose = true
	var grid: WorldGrid = gen.generate(SEED, SIZE)
	print("world_hash=%s  bad_cells=%d" % [grid.world_hash.substr(0, 16), grid.bad_cells])

	# 1 — the pass order actually executed
	print("pass_order = %s" % str(grid.pass_order))

	# 2 — the ore passes' own report
	print("ore_stats = %s" % str(grid.ore_stats))
	print("ore_layout triples = %d (cells placed by the ore/gem passes)" % (grid.ore_layout.size() / 3))

	# 3 — count every ore/gem tile in the finished grid, and the shallowest of each
	var counts: Dictionary = {}
	var shallowest: Dictionary = {}
	for cx in range(0, grid.width, 7):          # every 7th column; plenty for a count
		var x: int = cx - grid.half_width
		var surf: int = grid.surface[cx]
		for z in range(4, grid.height):
			var t: int = grid.tiles[cx * grid.height + z] - 1
			if t < 0:
				continue
			if not OreConfig.is_ore_gem(t):
				continue
			counts[t] = int(counts.get(t, 0)) + 1
			var d: int = surf - z
			if not shallowest.has(t) or d < int(shallowest[t]):
				shallowest[t] = d
	var ids: Array = counts.keys()
	ids.sort()
	print("--- ore/gem tiles found (1 of every 7 columns) ---")
	for t: int in ids:
		print("  %-22s id=%-3d count=%-7d shallowest=%d tiles below surface" % [
			Constants.tile_name(t), t, int(counts[t]), int(shallowest[t])])
	if ids.is_empty():
		print("  NONE — the ore passes placed nothing. Paste ore_stats above and STOP.")

	# 4 — exposed variants: are any in the world at all?
	var exposed: Array[int] = [Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED,
		Constants.T_GOLD_EXPOSED, Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED]
	var ex_total: int = 0
	for cx2 in range(0, grid.width, 7):
		for z2 in range(4, grid.height):
			if exposed.has(grid.tiles[cx2 * grid.height + z2] - 1):
				ex_total += 1
	print("exposed-ore tiles in world: %d (expect 0 today — exposed_variant() is never called)" % ex_total)

	# 5 — how many ore cells touch cave air? these are the ones a player SEES
	var touching: int = 0
	for cx3 in range(0, grid.width, 29):
		var x3: int = cx3 - grid.half_width
		for z3 in range(8, grid.height - 1):
			var t3: int = grid.get_tile(x3, z3)
			if not OreConfig.is_ore_gem(t3):
				continue
			if grid.get_tile(x3 - 1, z3) == Constants.T_AIR or grid.get_tile(x3 + 1, z3) == Constants.T_AIR \
					or grid.get_tile(x3, z3 - 1) == Constants.T_AIR or grid.get_tile(x3, z3 + 1) == Constants.T_AIR:
				touching += 1
	print("ore cells adjacent to air (1 of every 29 columns): %d" % touching)
	quit()
```

```bash
godot --headless -s res://tests/tmp_b5_probe.gd 2>&1 | tail -70
rm tests/tmp_b5_probe.gd
```

**Read the result like this:**

- **Ore counts in the thousands, `shallowest` around 55-85 for coal/copper** —
  ore generates correctly and the report is a visibility problem, not a
  generation one. Skip STEP 2; do STEP 1 and STEP 3. The real reasons you could
  not see it are `02_underground_darkness.md` (everything at a flat half
  brightness, no contrast) and the buried-vs-exposed art in STEP 3.
- **`ore_layout triples` large but `counts` empty** — the passes placed cells
  and a later pass overwrote them. Check `p25_pocket_rocks` and the cave passes;
  paste `ore_stats` and `pass_order` and report back before changing anything.
- **`ore_stats` showing high `rejects` and `counts` empty or tiny** — placement
  is failing its host test. Paste `ore_stats` in full and go to STEP 2.
- **`NONE`** — paste `ore_stats` and `pass_order`, confirm `p11_ore_bands` and
  `p12_gems` appear in `pass_order`, and report back. Do not start editing
  `ore_config.gd` on a guess.

### 0.3 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/cave_probe.gd      2>&1 | tail -6 || echo "probe missing"
```

---

## STEP 1 — IMPLEMENT: make ore generation visible in the log

**File:** `scripts/world/gen/world_generator.gd`, `generate()` line 113-118.

`grid.ore_stats` is filled and never surfaced, so nobody can tell whether ore
generated without writing a probe. Add it to the existing `verbose` report —
behind the flag that is already there, so a normal boot prints nothing new.

After `grid.world_hash = grid.compute_hash()` (line 114), inside the existing
`if verbose:` block, add a second print:

```gdscript
	if verbose:
		print("[WorldGen] %s world (%d x %d), seed %d: %d ms, hash %s" % [
			size, grid.width, grid.height, world_seed, grid.gen_ms, grid.world_hash.substr(0, 16),
		])
		# The ore passes' own report (task 14b). Filled by
		# OreConfig.record_ore_stat() and otherwise never surfaced, so a world
		# with no ore looked identical to a world with ore in every log.
		var ore_cells: int = grid.ore_layout.size() / 3
		print("[WorldGen] ore/gem cells placed: %d across %d ore ids" % [
			ore_cells, grid.ore_stats.size()])
		var ore_ids: Array = grid.ore_stats.keys()
		ore_ids.sort()
		for ore_id: Variant in ore_ids:
			print("[WorldGen]   %-18s %s" % [str(ore_id), str(grid.ore_stats[ore_id])])
```

`verbose` is already set by `tests/` and by the debug tooling; the loading
screen leaves it `false`, so a normal launch is unchanged. Do not add an
unconditional print — `grid.ore_stats` has one entry per ore id and that is
twenty-odd lines.

---

## STEP 2 — IMPLEMENT: only if Step 0.2 says placement is failing

Skip this entirely if Step 0.2 reported ore in the thousands.

If `ore_stats` shows high rejects, the host test is the suspect.
`OreConfig._can_place()` (`ore_config.gd:344-371`) is the readable form of the
test that `growth_stamp()` (line 378) inlines, and the two must agree. Check in
this order, paste what you find, and **fix only the one that is wrong**:

1. `band["host_ids"]` — resolved from `ore_bands.json` `layers.*.host` via
   `Constants.TILE_BY_NAME`. Print it for each band and confirm the ids match
   what `p04_fill_columns` actually put at that depth.
2. `grid.layer_at(x, z)` versus `band["layer_ids"]` — `world_grid.gd:140-151`
   returns `LAYER_TOPSOIL` for `z > layer_lines[0][cx]`, and
   `layer_lines[0]` is `surface - 120 + wiggle`. An ore band whose
   `depth_max` exceeds `120` but whose `layers` list only has `"topsoil"` can
   never place below that line.
3. `grid.layer_depth(x, z)` (`world_grid.gd:156-161`) versus `depth_min` /
   `depth_max` — inside the topsoil it is the **local** `surf - z`; below it,
   the **flat** `SEA_LEVEL - z`. An ore band straddling `TOPSOIL_DEPTH = 120`
   sees a discontinuity there by design.
4. The `never_replace` list and the 4-neighbour "no different ore adjacent"
   rule (`_can_place` lines 364-370) — on a dense band these reject a lot.

**Do not** raise `ORE_PLACE_ATTEMPTS`, widen `ORE_COUNT_TOLERANCE`, or add host
ids to `ore_bands.json` to force the numbers up. Find which of the four tests is
rejecting and say which.

Any change under this step changes generated output, so bump
`GEN_VERSION` in `scripts/world/gen/worldgen_config.gd` line 12 from **`4` to
`5`** and say so.

---

## STEP 3 — IMPLEMENT: ore in a cave wall shows its exposed art

This is the fix that makes ore actually readable underground, and it is the
reason the `T_*_EXPOSED` ids, art, palettes, hardness and item mappings exist.

### 3.1 — A new pass, after the caves

`Constants.exposed_variant(ore)` maps the five mapped ores to their exposed
form and returns `T_AIR` for everything else. A cell qualifies when it holds a
mapped ore **and** has air on at least one of its four cardinal sides. That can
only be decided after every carve, so the pass runs with `p25_pocket_rocks` in
Phase 6 — after all cave passes, before `p40_finalize` so the validation pass
sees the result.

Create `scripts/world/gen/passes/p26_exposed_ore.gd`:

```gdscript
extends GenPass

# Pass 26 · Phase 6 · exposed_ore
# An ore cell that borders cave air shows its EXPOSED art: the stone body with
# the vein breaking through, tinted to the metal so the two read apart at a
# glance in a dark tunnel (Constants, "Exposed ore"). Constants.exposed_variant()
# and the five T_*_EXPOSED ids existed from the start with art, palettes,
# hardness, pickaxe tiers and item mappings, and nothing ever called it — so ore
# in a cave wall drew its dark buried art and was easy to walk straight past.
#
# Runs AFTER every cave pass (a cell's exposure depends on the final carve) and
# BEFORE p40_finalize (so the validation pass sees these ids). Mining an exposed
# cell still yields the buried ore's item — ItemRegistry.TILE_ITEMS already maps
# every T_*_EXPOSED id to the same item as its buried form.
#
# Deterministic by construction: a pure function of grid.tiles. No rng, no
# GenRng.hash3(). super() still seeds rng for free; we never read it. Do not
# "fix" the missing rng usage.

const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _init() -> void:
	super("exposed_ore", 6)


func run(grid: WorldGrid) -> void:
	var h := grid.height
	# Which buried id becomes which exposed id, resolved once.
	var swap: Dictionary = {}
	for ore: Variant in Constants.EXPOSED_FOR_ORE.keys():
		swap[int(ore)] = Constants.exposed_variant(int(ore))
	# Written into a copy so a freshly exposed cell never makes its neighbour
	# count as exposed in the same pass.
	var out := grid.tiles.duplicate()
	for cx in grid.width:
		var x := cx - grid.half_width
		var base := cx * h
		for z in range(1, h - 1):
			var cur: int = grid.tiles[base + z] - 1
			if not swap.has(cur):
				continue
			var open := false
			for d: Vector2i in NEIGHBORS:
				if grid.get_tile(x + d.x, z + d.y) == Constants.T_AIR:
					open = true
					break
			if open:
				out[base + z] = int(swap[cur]) + 1
	grid.tiles = out
```

### 3.2 — Register it

**File:** `scripts/world/gen/world_generator.gd`, `PASS_SCRIPTS`.

Insert **one line**, immediately after `p25_pocket_rocks.gd` and before
`p40_finalize.gd`:

```gdscript
	# Phase 6 — pocket rocks (task 14b). After caves so blobs never refill tunnels.
	preload("res://scripts/world/gen/passes/p25_pocket_rocks.gd"),
	# Phase 6 — exposed ore. After every carve (exposure depends on the final
	# cave shape), before finalize (so its ids are validated).
	preload("res://scripts/world/gen/passes/p26_exposed_ore.gd"),
	# Phase 11 — final validation (task 14i). ...
	preload("res://scripts/world/gen/passes/p40_finalize.gd"),
```

Move nothing else. `"exposed_ore"` is the frozen pass name from this commit on.

### 3.3 — Check the five exposed ids are drawable before you run it

All five are already in `TileGenerator.TYPES` (`tile_generator.gd:256-257`) and
in `IMAGE_TILES`, and all five have `PALETTES`, `HARDNESS` and `MIN_TIER`
entries, so the atlas already carries their cells and no renderer change is
needed. Confirm, do not add:

```bash
grep -n "T_COPPER_EXPOSED\|T_IRON_EXPOSED\|T_GOLD_EXPOSED\|T_CRYSTAL_EXPOSED\|T_OBSIDIAN_EXPOSED" \
  scripts/world/tile_generator.gd scripts/core/constants.gd scripts/items/item_registry.gd
ls assets/tiles/vortex/ | grep -i exposed
```

If any of the five art files is missing, the procedural fallback covers it
(`tile_generator.gd:471-475`) — note which in REPORT BACK and carry on.

### 3.4 — `GEN_VERSION`

STEP 3 changes `grid.tiles`, which `WorldGrid.compute_hash()` hashes.

**File:** `scripts/world/gen/worldgen_config.gd`, line 12.
**Current value: `4`. New value: `5`.**

```gdscript
const GEN_VERSION := 5
```

If you also took STEP 2, that is the same single bump — do not bump twice.
Nothing in `save_manager.gd` changes.

---

## CONSTRAINTS

- **Do not reorder, add to or remove from `PASS_SCRIPTS`** beyond the one
  `p26_exposed_ore.gd` line in STEP 3.2. In particular do **not** move the ore
  passes after `p40_finalize` — the brief's "both after finalize" is wrong and
  would leave ore unvalidated and invisible in cave walls.
- **Do not touch `scripts/core/save_manager.gd`.** The save carries
  `(seed, size)` plus edit deltas and regenerates the world; there is no stale
  tile data to migrate.
- **Do not change** `data/ore_bands.json`, `data/ore_definitions.json` or
  `data/gem_definitions.json` unless Step 0.2 sent you to STEP 2, and then only
  the one entry you identified. Never widen a host list or a tolerance to make a
  count look better.
- **Do not change** `ORE_PLACE_ATTEMPTS`, `ORE_COUNT_TOLERANCE`,
  `ORE_PASS_BUDGET_MS` or `OCEAN_EDGE_COLUMNS`.
- **Do not change** `OreConfig.growth_stamp()` or `_can_place()` without saying
  which of the four tests in STEP 2 was wrong — the two must stay in agreement
  (`growth_stamp` inlines `_can_place`).
- **Do not renumber a tile id.** STEP 3 adds no ids; it places five that already
  exist.
- **Never put a wall id in `grid.tiles`** — the seven `T_*_WALL` ids live only
  in `grid.walls`.
- **No `randf()` / `randi()`** under `scripts/world/gen/`. `p26_exposed_ore` is
  a pure function of `grid.tiles` and reads no rng.
- **No literal tile ids** in a pass — `p26_exposed_ore` takes every id from
  `Constants.EXPOSED_FOR_ORE` / `Constants.T_AIR`. **No literal generation
  numbers** — it has none.
- **Do not touch** the light engine, the shader, `SkyLayer`, the wall layer,
  `player_light_min`, or any UI. Other files in this pack own those.
- **Do not touch** combat, armor, bosses, renown, movement, audio or crafting.
  `bosses.gd:27-30` already maps the exposed ids; it needs no change.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate and run `tests/tmp_b5_probe.gd`, paste, delete. Required after STEP 3:

- `pass_order` contains `exposed_ore` between `pocket_rocks` and `finalize`.
- The ore/gem table is **unchanged in total** from the Step 0.2 baseline for
  every unmapped ore (coal, silver, mythril, gems …) — STEP 3 only relabels the
  five mapped ones.
- `exposed-ore tiles in world:` is now **greater than 0**, and roughly matches
  the Step 0.2 `ore cells adjacent to air` figure for the five mapped ores.
- `bad_cells=0` — `p40_finalize`'s validation still passes with the new ids
  present (they are in `PALETTES`, so they are in its `known[]` table).

### V2 — generation budget

```bash
godot --headless -s res://tests/tmp_b5_probe.gd 2>&1 | grep "\[WorldGen\]"
```

Paste the whole per-pass timing table plus the two new `ore/gem cells placed`
lines from STEP 1. Required: the new `exposed_ore` row is **under 400 ms** on a
medium world (it is one `duplicate()` plus a column walk with an early `continue`
on the common case), and total `gen_ms` rises by no more than that. Paste
`gen_ms` before and after.

### V3 — mining an exposed cell still yields the buried ore

```bash
grep -n "T_COPPER_EXPOSED\|T_IRON_EXPOSED\|T_GOLD_EXPOSED\|T_CRYSTAL_EXPOSED\|T_OBSIDIAN_EXPOSED" scripts/items/item_registry.gd
```

Paste it. All five must map to the same item id as their buried form
(`item_registry.gd:45-49` already does). Then in game, mine an exposed copper
cell and confirm a `copper_ore` item drops.

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -10
godot --headless -s res://tests/tiles_probe.gd    2>&1 | tail -8
godot --headless -s res://tests/save_probe.gd     2>&1 | tail -8
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.3 baselines, `FAIL=0`. `save_probe` matters here: it asserts
the save/regenerate round trip, and a `GEN_VERSION` bump is exactly what it
covers. If `tests/` is absent on your machine, say so explicitly.

### V5 — manual, in game

`02_underground_darkness.md` should be in first, or everything underground looks
the same shade and this check is meaningless.

1. Create a **new** world (GEN_VERSION changed, so an existing save regenerates
   anyway — do both).
2. Dig straight down. You should hit nothing but dirt to the rock line
   (55-85 tiles), then stone, then the first coal and copper within a few tiles
   of it. That is correct Terraria behaviour; note the depth you first see ore
   and compare it against Step 0.2's `shallowest`.
3. Find a natural cave in the Stonebeds and walk it with a torch. Ore in the
   cave walls shows the lighter, metal-tinted **exposed** art and is visibly
   distinct from the surrounding stone. Ore you expose yourself by mining into a
   vein still shows the buried art — that is expected; the exposed form is a
   generation-time read, not a runtime one.
4. Mine an exposed cell; the correct ore item drops.

Paste a screenshot of (3) showing exposed ore in a lit cave wall.

---

## COMMIT

One commit, after V1-V5 are clean:

```
Fix B5: ore was generating all along; make it readable and make it visible in logs

The pass registration was already correct: ores at 10/11/12 run BEFORE the cave
passes (Terraria order, so worms cut veins and ore shows in cave walls),
pocket_rocks at 25 after them, finalize at 40, walls at 41. PASS_SCRIPTS is
unchanged. And a save cannot be "from before ores existed": save_manager writes
only (seed, size) plus edit deltas and the world is regenerated from
(seed, size, GEN_VERSION) on every load.

What was actually wrong: Constants.exposed_variant() and the five T_*_EXPOSED
ids had art, palettes, hardness, pickaxe tiers and item mappings and ZERO call
sites, so ore bordering cave air drew its dark buried art — the exact case the
exposed variant exists to solve. New pass p26_exposed_ore relabels ore cells
that touch air, after every carve and before finalize.

WorldGenerator's verbose report now prints grid.ore_stats and the ore_layout
cell count, which were filled and never surfaced.

GEN_VERSION 4 -> 5.
```

If Step 0.2 showed ore generating and you took only STEP 1 and STEP 3, that
commit is right. If you took STEP 2 as well, add a paragraph naming which of its
four tests was rejecting and what you changed.

---

## REPORT BACK

1. Step 0.1 output, raw — in particular the `PASS_SCRIPTS` block and the
   `exposed_variant` grep showing zero call sites.
2. **Step 0.2's DECISION**: which of the four readings the probe gave, with the
   full ore/gem table and `ore_stats`.
3. V1's table after, side by side with Step 0.2's, plus the `exposed-ore tiles
   in world:` count.
4. V2's per-pass timing table, `exposed_ore` row called out, and `gen_ms`
   before vs after.
5. V3's `item_registry` grep and the in-game drop result.
6. V4's probe table, baseline → final; or an explicit statement that `tests/` is
   absent.
7. The V5 (3) screenshot and the depth you first saw ore in (2).
8. `git diff --stat`. Expect at most three files:
   `scripts/world/gen/passes/p26_exposed_ore.gd` (new),
   `scripts/world/gen/world_generator.gd`,
   `scripts/world/gen/worldgen_config.gd`.
   **`scripts/core/save_manager.gd` must not appear. `data/ore_bands.json` must
   not appear unless Step 0.2 sent you to STEP 2.**
9. Anything you could not do, and the exact blocker. If Step 0.2 reported
   `NONE`, stop at REPORT BACK and do not implement STEP 3 — say so.
