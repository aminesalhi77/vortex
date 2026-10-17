# Task 14d-15 — Cave styles: each biome shapes its own tunnels

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, tasks 10–14 (the grid must hold roots, regions, pockets and rifts before the worm passes run; it works with any subset). **One Cline chat.** Small task.

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §5 ("each biome has its own cave shape").

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

**Do not write a new carver.** `CaveCarver.worm()` already takes a vertical damping (`vertical_damp`, the factor on `sin(angle)`: 0.5 by default, < 1 leans horizontal), a branch chance and a radius scale; `worms()` passed fixed values. This task makes `worms()` read the **biome at each worm's start cell** and multiply those four knobs by the biome's `cave_style` (biomes.json `"cave_styles"`). Everything else — the worm plan, the seeds, the disc sink, the threading, the cover rule — is unchanged.

| Style | radius | vertical | length | branch | Used by |
|---|---|---|---|---|---|
| `none` | 1.0 | 1.0 | 1.0 | 1.0 | sky islands, space, the 10 boss set pieces, the Nine Wells (no worm style applies: arenas and Wells are carved by their own passes) |
| `standard` | 1.0 | 1.0 | 1.0 | 1.0 | 27 biomes (every default, the others not listed) |
| `worm_twist` | 0.85 | 1.2 | 1.15 | 2.0 | hollow_roots |
| `vertical_shafts` | 1.0 | 1.8 | 0.9 | 0.5 | buried_halls |
| `wide_chambers` | 1.3 | 0.9 | 0.85 | 1.0 | rime_caverns |
| `long_flat` | 1.05 | 0.35 | 1.3 | 0.8 | drowned_hollows |
| `angular` | 1.1 | 1.0 | 0.9 | 1.5 | granite_deeps |
| `straight_shafts` | 0.9 | 0.25 | 1.4 | 0.5 | old_mines |
| `many_small` | 0.75 | 1.0 | 0.7 | 2.5 | silkveil_nests |
| `sunken_pits` | 1.15 | 1.4 | 0.8 | 1.0 | bone_pits |
| `vertical_chasms` | 1.0 | 2.0 | 1.0 | 0.6 | echo_chasms, obsidian_spires |
| `round_chambers` | 1.25 | 1.0 | 0.75 | 1.0 | amethyst_deeps |
| `wide_flat` | 1.2 | 0.4 | 1.1 | 1.0 | prism_lakes, magma_sea |
| `tall_vaults` | 1.2 | 1.5 | 0.9 | 1.0 | singing_hollows |
| `tall_open` | 1.3 | 1.2 | 1.0 | 1.0 | glowcap_forest, charred_forest |
| `low_flooded` | 0.9 | 0.4 | 1.2 | 1.2 | rot_marsh |
| `honeycomb` | 0.8 | 1.0 | 0.6 | 3.0 | chitin_hive |

- A worm planned by `cave_plan` in a cell of Old Mines runs long and flat (`straight_shafts`); one in Echo Chasms drops steeply (`vertical_chasms`: 0.5 × 2.0 = 1.0, isotropic); one in Chitin Hive splits often into short narrow tunnels (`honeycomb`).
- The style is read once per worm (cached per biome num), from the **start** cell; a worm that wanders into a neighbour keeps its own style, so borders blend.
- Only the two plain worm passes take styles: `topsoil_caves` (p15) and `rock_caves` (p16). Canals, ravines, big rooms, boss rooms, wells and entrances keep their own shapes.
- No biome grid (an old test grid, or `biome_grid` disabled) → every multiplier is 1.0: tiles are byte-identical to before the pack.
- Worm counts and positions do not change (they come from `cave_plan`), so W23 (cave volume per layer) and cave_probe stay inside their ranges (measured: both unchanged in PASS); only the shapes vary.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "static func worms\|static func worm(" -A4 scripts/world/gen/cave_carver.gd
grep -n "CaveCarver.worms" -r scripts/world/gen/passes/
grep -n "WORM_VERTICAL_DAMP" scripts/world/gen/worldgen_config.gd
grep -n "func cave_style" -A5 scripts/world/gen/biome_data.gd
```
Expected: `worm(grid, x, z, length, seed, category, cover, vertical_damp, down_bias, radius_override, branch_chance, radius_scale, sink, use_sink)`; `worms()` called from p15 (length 0.5) and p16 (length 1.0) only.

---

## STEP 1 — `scripts/world/gen/cave_carver.gd`: `worms()` takes `styles`

```diff
--- a/scripts/world/gen/cave_carver.gd
+++ b/scripts/world/gen/cave_carver.gd
@@ -235,13 +235,33 @@
 static var threads_enabled: bool = C.CAVE_THREADS
 
 
-static func worms(grid: WorldGrid, list: Array, category: int, length_scale: float, branch_chance: float) -> void:
+# styles (task 14d): when true, each worm takes the cave style of the biome at
+# its start cell (data/biomes.json "cave_style" -> "cave_styles"): multipliers
+# on its radius, vertical damping, length and branch chance. The same worm
+# carver, nothing new; with no biome grid every multiplier is 1.0.
+static func worms(grid: WorldGrid, list: Array, category: int, length_scale: float, branch_chance: float,
+		styles: bool = false) -> void:
 	var threaded := threads_enabled
 	var t0 := Time.get_ticks_usec()
 	var discs := PackedFloat32Array()
+	var cache := {}
 	for w: Array in list:
-		worm(grid, float(w[0]), float(w[1]), float(w[2]) * length_scale, int(w[3]), category,
-			C.CAVE_COVER_MIN, C.WORM_VERTICAL_DAMP, 0.0, Vector2.ZERO, branch_chance, 1.0, discs, true)
+		var rs := 1.0
+		var vd := C.WORM_VERTICAL_DAMP
+		var ls := length_scale
+		var bc := branch_chance
+		if styles and not grid.biome_cells.is_empty():
+			var num := grid.biome_at(int(w[0]), int(w[1]))
+			if num != C.BIOME_NONE:
+				if not cache.has(num):
+					cache[num] = BiomeData.cave_style(str(BiomeData.by_num(num).get("cave_style", "standard")))
+				var st: Dictionary = cache[num]
+				rs = float(st.get("radius", 1.0))
+				vd *= float(st.get("vertical", 1.0))
+				ls *= float(st.get("length", 1.0))
+				bc *= float(st.get("branch", 1.0))
+		worm(grid, float(w[0]), float(w[1]), float(w[2]) * ls, int(w[3]), category,
+			C.CAVE_COVER_MIN, vd, 0.0, Vector2.ZERO, bc, rs, discs, true)
 	carve_discs(grid, discs, category, t0)
 
 
```

## STEP 2 — `p15_topsoil_caves.gd` and `p16_rock_caves.gd` pass `true`

```diff
--- a/scripts/world/gen/passes/p15_topsoil_caves.gd
+++ b/scripts/world/gen/passes/p15_topsoil_caves.gd
@@ -9,5 +9,6 @@
 
 
 func run(grid: WorldGrid) -> void:
+	# Task 14d: styles = true, each worm follows its biome's cave style.
 	CaveCarver.worms(grid, grid.plans["cave_plan"]["topsoil_worms"], Constants.CAVE_TUNNEL, 0.5,
-		WorldGenConfig.WORM_BRANCH_CHANCE)
+		WorldGenConfig.WORM_BRANCH_CHANCE, true)
```

```diff
--- a/scripts/world/gen/passes/p16_rock_caves.gd
+++ b/scripts/world/gen/passes/p16_rock_caves.gd
@@ -9,5 +9,6 @@
 
 
 func run(grid: WorldGrid) -> void:
+	# Task 14d: styles = true, each worm follows its biome's cave style.
 	CaveCarver.worms(grid, grid.plans["cave_plan"]["worms"], Constants.CAVE_TUNNEL, 1.0,
-		WorldGenConfig.WORM_BRANCH_CHANCE)
+		WorldGenConfig.WORM_BRANCH_CHANCE, true)
```

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

```bash
godot --headless --path . --import
BIOME_MIN=29 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh cave_probe worldgen_probe biome_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
```
- cave_probe 125 / 0, worldgen 34 / 0 (W23 cave volume per layer, W24 entrances, W25 every cave cell categorised), biome_probe: B22 still ≥ 97% (root tunnels ≥ 3 tall), B19 still < 2,500 ms (the style lookup is one dictionary read per worm).
- `tiles_vael_medium_top.png`: Old Mines tunnels visibly flatter and longer, Echo Chasms steeper.

## COMMIT

```
Biomes 14d-15: per-biome cave styles (multipliers on the existing worm carver)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
