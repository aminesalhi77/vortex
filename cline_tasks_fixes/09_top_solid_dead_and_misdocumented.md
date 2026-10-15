# FIX 09 — `grid.top_solid` has no consumers, and three files document a dependency that does not exist

Self-contained. You do not need to read any other file in this pack.

This is a correctness-of-the-record fix. It deletes no behaviour and changes no
pixel, and it is worth doing because the false dependency it removes is the
reason the pass order looks more constrained than it is — which is exactly the
kind of thing that makes the next person afraid to touch the pipeline.

---

## CONTEXT

### The claim, in three places

```gdscript
# scripts/world/gen/world_generator.gd:41-45
	# Phase 11 — final validation (task 14i). Last validation pass, not the last
	# pass overall: p41_walls runs after it because walls read grid.top_solid.
	preload("res://scripts/world/gen/passes/p40_finalize.gd"),
	# Phase 11 — walls (task 44c). After finalize: it reads grid.top_solid.
	preload("res://scripts/world/gen/passes/p41_walls.gd"),
```

```gdscript
# scripts/world/gen/passes/p40_finalize.gd:3-6
# Pass 40 · Phase 11 · finalize
# The last VALIDATION pass of every world (task 44c's p41_walls runs after this,
# because walls read grid.top_solid, which this pass produces):
```

```gdscript
# scripts/world/gen/passes/p41_walls.gd:3-6
# Pass 41 · Phase 11 · walls
# Background-wall layer (task 44c). Runs AFTER p40_finalize because it reads
# grid.top_solid / grid.surface.
```

### `p41_walls` does not read `grid.top_solid`

It reads `grid.surface`, `grid.rock_line`, `grid.layer_lines[1..4]` and
`grid.tiles` — nothing else:

```gdscript
# scripts/world/gen/passes/p41_walls.gd:31-35, 50, 62
		var surf: int = grid.surface[cx]
		var rock: int = grid.rock_line[cx]
		var l1: int = grid.layer_lines[1][cx]
		...
		z = _run(col, z, surf - WC.WALL_TOP_GAP, Constants.T_DIRT_WALL)
		...
		var surf2: int = grid.surface[cx2]
```

And **that is correct** — Task 44c §4.3 says so explicitly:

> Use the **procedural surface line** `grid.surface[cx]`, not
> `grid.top_solid[cx]`. `top_solid` is the highest non-air tile, which a ravine
> or a cave entrance drags far below the real surface; keying off it would leave
> the whole ravine wall-free down to its floor.

So the pass is right and the three comments are wrong. `p41_walls` has **no**
dependency on `p40_finalize` whatsoever.

### Worse: `grid.top_solid` has no consumers at all

```bash
grep -rn "top_solid" scripts/ --include=*.gd | grep -v get_top_solid_z
```

returns only the declaration (`world_grid.gd:40`), the assignment
(`p40_finalize.gd:30`), and the three false comments above. **Nothing reads it.**

The renderer's sun seed uses `WorldData.get_top_solid_z()` instead
(`world_renderer.gd:1486`), which is the live, edit-aware per-column scan — and
that is the right choice, because `grid.top_solid` is a generation-time snapshot
that cannot see a player's dug shaft. But it means `p40_finalize` spends an
O(width) loop per world — 13,000 columns on a medium world — filling a
`PackedInt32Array` that is then carried in memory for the whole session and never
looked at.

`grid.top_solid` is also **not** in `compute_hash()` (`world_grid.gd:166-177`),
so it is not part of a world's identity either.

### Two options, and why only one of them is right

**Delete it** — tempting, and wrong. `top_solid` is the natural home for
"highest non-air tile per column", three separate task files reference it, and
`14j` (sky islands) will need exactly it. Deleting a correct, cheap,
well-named frame array because today's consumers happen to use the live variant
means re-adding it later.

**Keep it, make it correct, and tell the truth about who uses it** — what this
fix does. One real consumer appears for free: `p40_finalize`'s own validation
loop currently samples `for z in range(0, h, 3)` over the **whole** 4,000-tile
column of every 16th column, including the ~400 tiles of empty sky above every
surface. `top_solid` is exactly the bound that loop should use.

**Why it matters.** `.clinerules` and three task files describe a pass-order
constraint that does not exist. Anyone trying to move `p41_walls` — or to
understand why the wall pass runs after the validation pass — is reading
fiction, and the fiction is load-bearing in the sense that it is the only stated
reason for the current order.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

```bash
# The claim
sed -n '38,46p'  scripts/world/gen/world_generator.gd
sed -n '1,16p'   scripts/world/gen/passes/p40_finalize.gd
sed -n '1,25p'   scripts/world/gen/passes/p41_walls.gd

# What p41 actually reads
grep -n "grid\." scripts/world/gen/passes/p41_walls.gd

# Who reads top_solid — expect NOTHING but the declaration, the assignment and
# the three comments
grep -rn "top_solid" scripts/ --include=*.gd
grep -rn "top_solid" cline_tasks/ docs/ .clinerules 2>/dev/null | head -20

# Is it hashed?
sed -n '164,178p' scripts/world/gen/world_grid.gd

# What p40's validation loop costs today
sed -n '18,50p'  scripts/world/gen/passes/p40_finalize.gd

# Baseline
grep -n "^const GEN_VERSION" scripts/world/gen/worldgen_config.gd
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -6 || echo "probe missing"
```

### DECISION

- `grep -rn "top_solid"` returns only the declaration, the assignment and the
  three comments — **proceed with every step below.**
- Something else reads it (a probe under `tests/`, say) — paste the call sites
  and **skip STEP 3**; `top_solid` has a real consumer and only the comments are
  wrong. STEP 1 and STEP 2 still apply.

Also run, and paste, a timing baseline for `p40_finalize` on a medium world:

```bash
cat > tests/tmp_f09_probe.gd <<'EOF'
extends SceneTree
func _init() -> void:
    var gen := WorldGenerator.new()
    gen.verbose = true
    var grid: WorldGrid = gen.generate(12345, "medium")
    print("finalize ms = %d   total gen_ms = %d   bad_cells = %d" % [
        int(grid.pass_times_ms.get("finalize", -1)), grid.gen_ms, grid.bad_cells])
    print("top_solid size = %d  (allocated and, today, read by nobody)" % grid.top_solid.size())
    print("hash = %s" % grid.world_hash)
    quit()
EOF
godot --headless -s res://tests/tmp_f09_probe.gd 2>&1 | tail -10
```

Keep `tests/tmp_f09_probe.gd` for VERIFY; delete it at the end.

---

## STEP 1 — IMPLEMENT: the comments tell the truth

Three comment-only edits. No behaviour changes.

### 1.1 — `scripts/world/gen/world_generator.gd`, lines 41-45

```gdscript
	# Phase 11 — final validation (task 14i). Last validation pass, not the last
	# pass overall: p41_walls runs after it so that grid.walls is part of the
	# world hash WorldGenerator computes once every pass has run, and so that a
	# future wall validation has somewhere to live. p41 does NOT depend on
	# anything p40 produces — it reads grid.surface, grid.rock_line,
	# grid.layer_lines and grid.tiles, all of which exist from phase 1.
	preload("res://scripts/world/gen/passes/p40_finalize.gd"),
	# Phase 11 — walls (task 44c). Keyed off grid.surface, deliberately NOT
	# grid.top_solid: a ravine or a cave entrance drags top_solid far below the
	# real surface and would leave the whole ravine wall-free down to its floor
	# (task 44c §4.3).
	preload("res://scripts/world/gen/passes/p41_walls.gd"),
```

### 1.2 — `scripts/world/gen/passes/p40_finalize.gd`, lines 3-12

```gdscript
# Pass 40 · Phase 11 · finalize
# The last VALIDATION pass of every world (task 44c's p41_walls runs after this,
# so the walls it writes land in the hash WorldGenerator computes after every
# pass — NOT because p41 reads anything this pass produces; it does not):
#   - grid.top_solid: the highest non-air tile of each column (cave entrances
#     and ravines open the surface, so it is not always the surface tile).
#     Consumed by the validation loop below. The renderer deliberately uses
#     WorldData.get_top_solid_z() instead, because that one tracks player digs
#     and this snapshot cannot.
#   - a sampled validation: every 16th column keeps its bedrock floor and
#     holds only tile ids that have a palette. A failure is pushed as an error
#     with the seed, so a bad world is caught the moment it is made.
```

### 1.3 — `scripts/world/gen/passes/p41_walls.gd`, lines 3-6

**Comment only. Do not touch a line of code in this file.**

```gdscript
# Pass 41 · Phase 11 · walls
# Background-wall layer (task 44c). Reads grid.surface, grid.rock_line,
# grid.layer_lines and grid.tiles — all available from phase 1, so this pass has
# no ordering dependency on p40_finalize. It runs last so grid.walls is included
# in the world hash WorldGenerator computes once every pass has run.
# Deliberately keyed off grid.surface and NOT grid.top_solid: top_solid is the
# highest non-air tile, which a ravine or a cave entrance drags far below the
# real surface, and keying off it would leave a whole ravine wall-free down to
# its floor (task 44c §4.3). Fills grid.walls, one byte per cell, +1 encoded
# (0 = WALL_NONE), same column-major index as tiles.
```

---

## STEP 2 — IMPLEMENT: `WorldGrid.top_solid` says who reads it

**File:** `scripts/world/gen/world_grid.gd`, line 40.

```gdscript
# Highest non-air tile per column, filled by pass finalize. A generation-time
# SNAPSHOT: it cannot see a player's dug shaft, so runtime code must use
# WorldData.get_top_solid_z() (which is edit-aware and memoised per column)
# instead. Read by p40_finalize's own validation loop; 14j (sky islands) is the
# next consumer. Deliberately NOT part of compute_hash() — it is derived from
# tiles, which is hashed.
var top_solid: PackedInt32Array = PackedInt32Array()
var carve_limits: PackedInt32Array = PackedInt32Array()	# CaveCarver.top_limits() cache
```

---

## STEP 3 — IMPLEMENT: `top_solid` gains its first real consumer

Skip if Step 0's DECISION found an existing consumer.

**File:** `scripts/world/gen/passes/p40_finalize.gd`, `run()` lines 39-46.

The validation loop walks the whole column of every 16th column:

```gdscript
	for cx in range(0, grid.width, 16):
		var base := cx * h
		for z in 4:
			if grid.tiles[base + z] != Constants.T_BEDROCK + 1:
				bad += 1
		for z in range(0, h, 3):
			if known[grid.tiles[base + z]] == 0:
				bad += 1
```

`h` is `4000` and the surface is near `3600`, so roughly 130 of every 1,333
samples per column are the empty sky above the surface — guaranteed air,
guaranteed `known[0] == 1`, and guaranteed to tell you nothing. `top_solid[cx]`
was computed two loops earlier and is exactly the right bound.

```gdscript
	var bad := 0
	for cx in range(0, grid.width, 16):
		var base := cx * h
		for z in 4:
			if grid.tiles[base + z] != Constants.T_BEDROCK + 1:
				bad += 1
		# Sample up to the column's highest non-air tile, not to the top of the
		# world: everything above top_solid is air by construction, so ~10% of
		# the samples were proving that air has a palette. top_solid is this
		# pass's own output from the loop above.
		var ceiling: int = mini(top[cx] + 1, h)
		for z in range(0, ceiling, 3):
			if known[grid.tiles[base + z]] == 0:
				bad += 1
```

Note `top[cx]`, the local array this pass just built, not `grid.top_solid[cx]` —
same values, one fewer indirection, and it makes the dependency obvious to the
reader.

**`bad_cells` must not change.** Every sample this removes was air, and
`known[0] = 1` (line 34) marks air as valid, so none of them could ever have
incremented `bad`. V2 proves it.

`grid.bad_cells` is not hashed (`compute_hash()` covers `tiles`, `meta`,
`walls`, `surface`, `biome` and `layer_lines` only) and the loop writes nothing,
so **`GEN_VERSION` stays at `4`**.

---

## CONSTRAINTS

- **Do not delete `grid.top_solid`, `WorldGrid.carve_limits`, or
  `p40_finalize`'s `top_solid` loop.** The array is correct, cheap, named right
  and referenced by three task files; `14j` needs it.
- **Do not change a single line of executable code in
  `scripts/world/gen/passes/p41_walls.gd`.** STEP 1.3 is a comment block and
  nothing else. `git diff` on that file must show only comment lines.
- **Do not reorder, add to or remove from `PASS_SCRIPTS`.** The order is
  correct; only its stated justification was wrong.
- **Do not change** `p40_finalize`'s `top_solid` scan itself. (If you are also
  applying `01_walls_above_surface.md`, **that** file changes the scan's starting
  point — apply it first or second, not interleaved, and the two edits do not
  conflict: this file changes the *validation* loop's ceiling, that one changes
  the *top_solid* loop's start.)
- **Do not change** the bedrock check, the `known[]` table, the `16`-column
  stride, the `3`-row stride, or `push_error`'s message.
- **Do not add a wall validation to `p40_finalize`.** It runs before
  `p41_walls`; a wall check there would read an array that does not have real
  data yet. If you want one, it is a new pass and a new task.
- **Do not touch** `WorldData.get_top_solid_z()` — it is the correct runtime
  accessor and `01_walls_above_surface.md` owns the one change it needs.
- **Do not touch** the light engine, the shader, `SkyLayer`, the renderer,
  combat, armor, bosses, renown, movement, audio or any UI.
- **`GEN_VERSION` stays at `4`.** This fix changes no generated output. If your
  session also applies `01_walls_above_surface.md` or `05_ores_verify.md`, those
  bump it — do not bump it twice.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the world is byte-identical

```bash
godot --headless -s res://tests/tmp_f09_probe.gd 2>&1 | tail -10
```

Required: `hash =` is **exactly** the string from Step 0, and `bad_cells` is
unchanged. A changed hash means you edited executable code somewhere you should
not have; find it before committing.

### V2 — the validation loop still validates

Prove STEP 3 removed only air samples. Add to the throwaway probe and paste:

```gdscript
	# Every sample STEP 3 stopped taking must have been air.
	var h: int = grid.height
	var non_air_above: int = 0
	for cx in range(0, grid.width, 16):
		var base: int = cx * h
		for z in range(grid.top_solid[cx] + 1, h, 3):
			if grid.tiles[base + z] != 0:
				non_air_above += 1
	print("non-air samples above top_solid: %d (must be 0 — STEP 3 is then provably lossless)" % non_air_above)
```

Required: `0`.

Then force a failure to prove the check is still live. Temporarily, in
`p40_finalize.run()`, after `grid.top_solid = top`, insert
`grid.tiles[(grid.width / 2) * h + 100] = 200` (an id with no palette), re-run,
confirm `bad_cells` is non-zero and the `push_error` fires, then **remove the
line**. Paste both runs.

### V3 — generation timing

```bash
godot --headless -s res://tests/tmp_f09_probe.gd 2>&1 | grep -E "finalize ms|gen_ms|\[WorldGen\]"
rm tests/tmp_f09_probe.gd
```

Paste the per-pass table and the `finalize ms` line against Step 0's. The
`finalize` row should drop slightly (about 10 % fewer samples). An increase means
something is wrong.

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -10
godot --headless -s res://tests/save_probe.gd     2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0 baselines, `FAIL=0`. `worldgen_probe` is the one that
matters — if it asserts a `world_hash`, V1 already proved it has not moved. If
`tests/` is absent on your machine, say so explicitly.

### V5 — the comments are accurate

```bash
git diff scripts/world/gen/passes/p41_walls.gd | grep "^[-+]" | grep -v "^[-+][-+]" | grep -v "^[-+]#"
```

Must print **nothing** — every changed line in that file is a comment.

```bash
grep -rn "walls read grid.top_solid\|it reads grid.top_solid\|reads grid.top_solid / grid.surface" scripts/ || echo "CLEAN"
```

Must print `CLEAN`.

No in-game check is needed: this fix changes no behaviour and V1 proves the
world hash is identical. Boot once anyway and confirm no new error:

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 300 2>&1 | grep -i "script error" | head
```

---

## COMMIT

One commit, after V1-V5 are clean:

```
Correct the record on grid.top_solid, and give it its first real consumer

world_generator.gd, p40_finalize.gd and p41_walls.gd all stated that p41_walls
runs after p40_finalize "because walls read grid.top_solid". It does not: it
reads grid.surface, grid.rock_line, grid.layer_lines and grid.tiles, all of
which exist from phase 1 — and reading grid.surface rather than top_solid is
exactly what task 44c §4.3 requires, because a ravine drags top_solid far below
the real surface. p41 has no dependency on p40; it runs last so grid.walls lands
in the world hash. All three comments now say so.

grid.top_solid had no consumers at all — p40_finalize filled a 13,000-entry
array per medium world that nothing ever read, and the renderer correctly uses
the edit-aware WorldData.get_top_solid_z() instead. Rather than delete a
correct, cheap frame array that three task files reference and 14j will need,
p40_finalize's own validation loop now uses it as its sampling ceiling: it was
walking the full 4,000-tile column including the ~400 tiles of guaranteed air
above every surface. Every sample removed was air, and known[0] = 1 marks air
valid, so bad_cells cannot change — proved in VERIFY.

WorldGrid.top_solid's declaration documents that it is a generation-time
snapshot, who reads it, and why runtime code must not.

No executable line of p41_walls.gd changed. World hash is byte-identical.
GEN_VERSION unchanged (4).
```

---

## REPORT BACK

1. Step 0 output, raw — in particular the `grep -rn "top_solid"` result showing
   zero consumers, and `grep -n "grid\." p41_walls.gd` showing it never reads
   it.
2. **Step 0's DECISION**: zero consumers, or a consumer you found (with its call
   sites).
3. Step 0's baseline `hash`, `bad_cells`, `finalize ms` and `gen_ms`.
4. V1's `hash` and `bad_cells` after — the hash must match character for
   character.
5. V2's `non-air samples above top_solid: 0`, and the two forced-failure runs.
6. V3's per-pass table, `finalize` row before vs after.
7. V4's probe table, baseline → final; or an explicit statement that `tests/` is
   absent.
8. V5's two greps.
9. `git diff --stat`. Expect exactly four files:
   `scripts/world/gen/world_generator.gd`,
   `scripts/world/gen/passes/p40_finalize.gd`,
   `scripts/world/gen/passes/p41_walls.gd` (comments only),
   `scripts/world/gen/world_grid.gd` (comment only).
10. Anything you could not do, and the exact blocker.
