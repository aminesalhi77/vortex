# Task 14d-10 — Root biomes, the conversion pass, deep walls

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**First task of 14d. Do not start 14d before the user has reviewed 14c** (phases 1–3, `24_phases.md`).
**⚠ DECISION REQUIRED before STEP 6:** the W7 / OR25 resolution below. The user approves option A, or picks B, before this task is committed.
**Needs:** all of 14c (01–09, 05, 21). **One or two Cline chats** (STEPs 1–4, then 5–7). Plan mode first.

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §3 ("a cave biome under every surface biome").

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

### The roots (data/biomes.json, kind "root")

| Root | Under | Shape | Width | Bottom → taper (depth below 3600) | Blocks | Wall | Cave style |
|---|---|---|---|---|---|---|---|
| Rootways (9) | verdant | topsoil | × 1.00 | 0 → 0 | — (labels only) | — | standard |
| Hollow Roots (10) | wildwood | column | × 1.00 | 420 → 560 | dirt 30%, moss_stone 45%, mud 25% | moss_stone_wall | worm_twist |
| Buried Halls (11) | dunes | ellipse, centre depth 330, 460 tall | × 0.80 + 60 | 560 → 620 | hardened_sand 55%, sandstone 35%, sand 10% | sandstone_wall | vertical_shafts |
| Rime Caverns (12) | frostreach | column | × 1.25 | 600 → 900 | ice_stone 50%, ice 20%, slate 20%, snow 10% | ice_stone_wall | wide_chambers |
| Drowned Hollows (13) | mirefen | column | × 1.35 | 700 → 1050 | mud 45%, clay 25%, moss_stone 15%, slate 15% | mud_wall | long_flat |
| Granite Deeps (14) | crag | column | × 1.10 | 520 → 650 | granite 60%, slate 20%, cracked_stone 10%, marble 10% | granite_wall | angular |
| Tidecaves (15) | ocean | shore | × 0.50 | 140 → 200 | sandstone 50%, limestone 35%, gravel 15% | limestone_wall | standard |

Shapes: **column** = centred on the surface span, half width = span half × `width_mult`, edges wobbling ±12% with depth, full width down to `bottom`, then narrowing linearly to nothing at `taper`; **ellipse** = Buried Halls under the desert (100–560 deep); **shore** = Tidecaves under the inner half of each ocean; **topsoil** = Rootways, Verdant's own topsoil below the rock line (labels only: Verdant's underground *is* the default).

Rules:
- A root's **label** (the biome grid, what `biome_at` answers) starts at its column's rock line, under the surface soil. Its **blocks** start at the topsoil floor (surface − 120): the topsoil keeps the surface biome's strata from task 03.
- Roots paint over the regions (task 11): "root biomes win". Where two roots meet, the cell goes to the one whose centre is nearer relative to its own width.
- Rime Caverns and Drowned Hollows reach through Stonebeds into the Crystal Caverns (bottom 600/700, taper to 900/1050) and dither into crystal rock in the taper: the chance of conversion falls linearly to 0 at `taper`.

### One conversion pass for all of 14d (`biome_convert`, `p22_biome_convert.gd`)
This task ships the **whole** stamper. Its pocket, rift and region-feature parts are idle until tasks 11, 12, 14 add their planners; the root part works now.
- Runs after `pocket_rocks` and `biome_strata`, before `exposed_ore` (so exposure follows the final tiles).
- Replaces only `convertible` tiles (biomes.json): host rocks, plain soil, the 14b pocket rocks (limestone, granite, slate, marble, mycelium, spore_soil, basalt, magma_rock). Ores, gems, deposits, liquids, well stone, bedrock, air: never.
- Never converts inside a set piece (boss arenas, Wells: task 13).
- **Ore/gem-class outputs** (glowing quartz, amethyst, geode, which are 14b gem tiles) are queued and placed serially after the threads join, each only where no 4-neighbour is a *different* ore or gem, so every ore/gem component stays one type (`ore_probe` OR08). Without this OR08 measured 415 mixed components.
- 32 column strips on `WorkerThreadPool`, copied out and joined back (CaveCarver's pattern): threaded == single-threaded.
- Measured on Medium (2-core VM): `biome_roots` ~300 ms, `biome_convert` ~510 ms with every 14d planner in.

### Walls
`p41_walls` puts each root's wall (`walls.root`) behind its rock below the topsoil floor; regions and pockets do the same once they exist (this task ships that code too). Set-piece rectangles keep the layer's wall. Each override is three C++ slice joins per column, not a per-tile loop.

### ⚠ The W7 / OR25 conflict — decision required
`worldgen_probe` **W7** and `ore_probe` **OR25** assert that the middle of every deep layer is **≥ 70% plain host rock** (`stone`/`dark_stone` in Stonebeds, etc.). Roots exist to convert large volumes of exactly that rock: on Small (seed 20260227) the Stonebeds mid-band measures **66%** with roots in, so W7 and OR25 fail. The brief forbids lowering a threshold, and the design forbids keeping roots shallow. They cannot both hold as written.

- **Option A (recommended, implemented and measured):** keep 70%, and count a block **as host rock for its cell when the biome at that cell places it on purpose** (a root's block mix, a region's feature tiles, a pocket's shell/core, a rift's veins: `BiomeData.is_signature(num, tile)`). The check keeps its meaning, "the layer is still what generation means it to be, not random debris", and its threshold. Result: W7 and OR25 pass on every layer.
- **Option B:** keep the probes as they are and make roots thinner (e.g. root blocks only 40% of their volume). Roots then read as speckled host rock, not as biomes, and B21's "≥ 60% signature blocks" cannot hold.

STEP 6 applies option A. **Do not commit before the user has picked A or B.**

---

## STEP 0 — INVESTIGATE

```bash
grep -n "REGION_\|ROOT_WOBBLE\|SET_PIECE_HALO\|POCKET_\|RIFT_\|ORE_BIAS_SPREAD" scripts/world/gen/worldgen_config.gd
grep -n "p07_biome_grid\|p25_pocket_rocks\|p21_biome_strata\|p26_exposed_ore" scripts/world/gen/world_generator.gd
grep -n "_load_biome_walls\|_deep_" scripts/world/gen/passes/p41_walls.gd
grep -n "_is_host_family(layer, t)" tests/worldgen_probe.gd tests/ore_probe.gd
grep -n "func _expected_wall" -A12 tests/lighting_probe.gd
python3 -c "import json;print(json.load(open('data/biomes.json'))['convertible'])"
```
Expected: the 14d knobs exist (task 09); 14c's three passes registered; p41 has `_load_biome_walls` (task 03) and no `_deep_` yet; W7 and OR25 count `_is_host_family` only; lighting B3's `_expected_wall` mirrors p41's 44c bands.

---

## STEP 1 — Create `scripts/world/gen/passes/p08a_biome_roots.gd`

```gdscript
extends GenPass

# Pass 08a · Phase 2 · biome_roots  (PLANNER, task 14d)
# A cave biome under every surface biome (14_biomes_UPDATED.md section 3). Each
# surface span with a root gets one, from data/biomes.json ("kind": "root"):
#   column   centred on the span, half width = span half * width_mult, edges
#            wobbling +-wobble with depth; full width down to `bottom` (depth
#            below SEA_LEVEL), then narrowing linearly to nothing at `taper`
#   ellipse  (Buried Halls) width = span * width_mult + extra_width, centred at
#            center_depth, `height` tall
#   shore    (Tidecaves) the half of the ocean span next to the land
#   topsoil  (Rootways, under Verdant) the topsoil below the rock line
# Every root starts at its column's rock line (under the surface strata), so the
# soil keeps its surface biome. Roots paint over the regions: "root biomes win".
# Where two roots meet, the cell goes to the one whose centre is nearer
# (relative to its half width).
#
# Writes:
#   plans["biome_roots"] = {"roots": [[num, kind, x0, x1, centre, half, seed]...],
#     "lo": PackedInt32Array, "hi": PackedInt32Array}   (per CELL column: the
#     lowest and highest cell any root painted, -1 if none) so biome_convert
#     and walls never scan a whole column.
# Reads only the frame and the surface spans, never tiles.

const KIND_CODES := {"column": 0, "ellipse": 1, "shore": 2, "topsoil": 3}


func _init() -> void:
	super("biome_roots", 2)


func run(grid: WorldGrid) -> void:
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty() or grid.biome_cells.is_empty():
		return
	var cell := WorldGenConfig.BIOME_CELL
	var roots: Array = []
	var spans: Array = layout["spans"]
	for i in spans.size():
		var s: Array = spans[i]
		var e := BiomeData.by_num(int(s[0]))
		var rid := str(e.get("root", ""))
		if rid.is_empty() or not BiomeData.has(rid):
			continue
		var re := BiomeData.by_id(rid)
		var rd: Dictionary = re["root"]
		var x0 := int(s[1])
		var x1 := int(s[2])
		var kind := str(rd["shape"])
		var centre := (x0 + x1) / 2
		var half := float(x1 - x0 + 1) * 0.5 * float(rd["width_mult"])
		if kind == "ellipse":
			half += float(rd.get("extra_width", 0)) * 0.5
		elif kind == "shore":
			# The half of the ocean next to the land.
			var w := float(x1 - x0 + 1) * float(rd["width_mult"])
			half = w * 0.5
			centre = (x1 - roundi(half)) if x0 <= grid.min_x else (x0 + roundi(half))
		roots.append([int(re["num"]), int(KIND_CODES[kind]), x0, x1, centre, roundi(half), GenRng.sub_seed(seed, i)])

	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(grid.cell_w)
	hi.resize(grid.cell_w)
	lo.fill(-1)
	hi.fill(-1)
	var is_root := PackedByteArray()
	is_root.resize(256)
	for e2: Dictionary in BiomeData.of_kind("root"):
		is_root[int(e2["num"])] = 1
	var noises: Array[FastNoiseLite] = []
	for r: Array in roots:
		noises.append(root_noise(r))
	for k in roots.size():
		_paint_root(grid, roots, noises, k, lo, hi, is_root)
	grid.plans["biome_roots"] = {"roots": roots, "lo": lo, "hi": hi}


static func root_noise(r: Array) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = GenRng.noise_seed(int(r[6]), 1)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / WorldGenConfig.ROOT_WOBBLE_PERIOD
	n.fractal_octaves = 2
	return n


# Paint root k row by row: its width at a cell row is computed once, then the
# row is one x range. Where a cell already holds another root, the root whose
# centre is nearer (relative to its own width at that depth) keeps it.
func _paint_root(grid: WorldGrid, roots: Array, noises: Array[FastNoiseLite], k: int,
		lo: PackedInt32Array, hi: PackedInt32Array, is_root: PackedByteArray) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	var r: Array = roots[k]
	var num := int(r[0])
	var kind := int(r[1])
	var centre := int(r[4])
	var rd: Dictionary = BiomeData.by_num(num)["root"]
	var n: FastNoiseLite = noises[k]
	if kind == 3:
		# Rootways: Verdant's own topsoil below the rock line, only under columns
		# whose surface biome is the parent, so it never spills next door.
		var parent := BiomeData.num_of(str(rd["parent"]))
		for ccx in range(maxi((int(r[2]) - grid.min_x) / cell, 0), mini((int(r[3]) - grid.min_x) / cell, grid.cell_w - 1) + 1):
			var cx := mini(ccx * cell + cell / 2, grid.width - 1)
			if int(grid.biome[cx]) != parent:
				continue
			for cz in range(int(grid.layer_lines[0][cx]) / cell + 1, int(grid.rock_line[cx]) / cell):
				_paint_cell(grid, ccx, cz, num, lo, hi)
		return
	var deepest := maxf(float(rd["taper"]), float(rd["bottom"]))
	if kind == 1:
		deepest = float(rd["center_depth"]) + float(rd["height"]) * 0.5
	var low_cz := maxi((WorldGenConfig.SEA_LEVEL - roundi(deepest)) / cell, 1)
	var top_cz := (WorldGenConfig.SEA_LEVEL + WorldGenConfig.SURFACE_MAX) / cell
	for cz in range(low_cz, mini(top_cz, grid.cell_h)):
		var z := cz * cell + cell / 2
		var d := float(WorldGenConfig.SEA_LEVEL - z)
		var hw := _row_half(r, rd, n, d)
		if hw <= 0.0:
			continue
		var ccx0 := maxi((centre - roundi(hw) - grid.min_x) / cell, 0)
		var ccx1 := mini((centre + roundi(hw) - grid.min_x) / cell, grid.cell_w - 1)
		for ccx in range(ccx0, ccx1 + 1):
			var x := grid.min_x + ccx * cell + cell / 2
			if absf(float(x - centre)) > hw:
				continue
			# Under the surface strata only: the root starts at the rock line.
			if z >= int(grid.rock_line[mini(ccx * cell + cell / 2, grid.width - 1)]):
				continue
			var i := ccx * grid.cell_h + cz
			var cur := int(grid.biome_cells[i])
			if is_root[cur] == 1 and cur != num:
				var mine := absf(float(x - centre)) / hw
				if _nearest_rel(roots, noises, cur, x, d) <= mine:
					continue
			_paint_cell(grid, ccx, cz, num, lo, hi)


# Half width of root r on the row at depth d (0 = not on this row).
static func _row_half(r: Array, rd: Dictionary, n: FastNoiseLite, d: float) -> float:
	var half := float(r[5])
	var wob := 1.0 + float(rd.get("wobble", 0.0)) * n.get_noise_1d(d)
	if int(r[1]) == 1:
		var dz := (d - float(rd["center_depth"])) / (float(rd["height"]) * 0.5)
		if absf(dz) >= 1.0:
			return 0.0
		return half * wob * sqrt(1.0 - dz * dz)
	var bottom := float(rd["bottom"])
	var taper := maxf(float(rd["taper"]), bottom + 1.0)
	if d <= bottom:
		return half * wob
	if d >= taper:
		return 0.0
	return half * wob * (1.0 - (d - bottom) / (taper - bottom))


# The smallest |x - centre| / half among the roots with biome num `num` (the
# one that holds a contested cell).
static func _nearest_rel(roots: Array, noises: Array[FastNoiseLite], num: int, x: int, d: float) -> float:
	var best := 1e9
	for k in roots.size():
		var r: Array = roots[k]
		if int(r[0]) != num:
			continue
		var hw := _row_half(r, BiomeData.by_num(num)["root"], noises[k], d)
		if hw > 0.0:
			best = minf(best, absf(float(x - int(r[4]))) / hw)
	return best


static func _paint_cell(grid: WorldGrid, ccx: int, cz: int, num: int, lo: PackedInt32Array, hi: PackedInt32Array) -> void:
	grid.biome_cells[ccx * grid.cell_h + cz] = num
	if lo[ccx] < 0 or cz < lo[ccx]:
		lo[ccx] = cz
	if cz > hi[ccx]:
		hi[ccx] = cz
```

## STEP 2 — Create `scripts/world/gen/passes/p22_biome_convert.gd`

It preloads `p08_underground_regions.gd` (task 11) and `p13b_hum_rifts.gd` (task 14) for two constants and two static helpers. **If those files are not in yet, create them now from tasks 11 and 14 STEP 1 but do not register them**; unregistered they do nothing.

```gdscript
extends GenPass

# Pass 22 · Phase 6 · biome_convert  (STAMPER, task 14d)
# Turns the underground biome plans into blocks, after every carve, every ore
# pass and the pocket rocks (WORLDGEN_PIPELINE.md D6: biomes convert dirt,
# stone and pocket rock; ores, caves and liquids are left alone):
#   roots    every convertible tile of a root cell -> the root's block mix; in
#            the taper (below `bottom`) the chance falls to 0 at `taper`, so a
#            root dithers into the layer under it
#   pockets  shell mix on the rim (outer 28% of the ellipse), core mix inside
#   rifts    voidstone / void_crystal veins through the rock of a Hum Rift
#   regions  their planned features: blobs and geodes in convertible rock,
#            columns (pillars) grown up from a cave floor through cave air
# "Convertible" is data/biomes.json "convertible" (host rocks, plain soil, the
# 14b pocket rocks). Set pieces (boss arenas, the Nine Wells) are never touched.
#
# Like biome_strata: column strips copied out, converted on WorkerThreadPool and
# joined back in order. Every read of the grid (biome cells, meta, neighbours)
# goes to arrays no thread writes, so threaded == single-threaded.

const REGIONS := preload("res://scripts/world/gen/passes/p08_underground_regions.gd")
const RIFTS := preload("res://scripts/world/gen/passes/p13b_hum_rifts.gd")
const SHELL := 0.72		# ellipse "radius^2" beyond which a pocket cell is shell

var _dither := PackedByteArray()


func _init() -> void:
	super("biome_convert", 6)


class Ctx:
	var dither := PackedByteArray()
	var conv := PackedByteArray()				# 256, by tile + 1
	var protect := PackedByteArray()			# 256, by biome num: 1 = never convert
	var root_lut: Array[PackedInt32Array] = []	# by biome num, empty = not a converting root
	var root_bottom := PackedInt32Array()		# by biome num: depth where the taper starts
	var root_taper := PackedInt32Array()		# by biome num: depth where it ends
	var lo := PackedInt32Array()				# per cell column: lowest root cell, -1 none
	var hi := PackedInt32Array()
	var pockets: Array = []					# [num, x, z, hw, hh, shell lut, core lut]
	var rifts: Array = []						# [num, z_top, z_bottom, half, xs (PackedInt32Array per z)]
	var rift_lut := PackedInt32Array()
	var features: Array = []					# regions plan rows
	var pocket_b: Array[PackedInt32Array] = []	# per strip: pocket indices
	var rift_b: Array[PackedInt32Array] = []
	var feat_b: Array[PackedInt32Array] = []
	# Ore/gem-class outputs (glowing quartz, amethyst, geode...) are not written
	# by the strips: they are queued and placed serially after the join, each
	# only where no 4-neighbour is a different ore or gem, so every ore/gem
	# component stays a single type (ore_probe OR08).
	var gem := PackedByteArray()					# 256, by tile + 1
	var queued: Array[PackedInt32Array] = []		# per strip: [global index, tile]...


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty():
		return
	_dither.resize(65536)
	for i in 65536:
		_dither[i] = rng.randi() & 0xFF
	var ctx := Ctx.new()
	ctx.dither = _dither
	ctx.conv = BiomeData.convertible()
	ctx.protect.resize(256)
	for e: Dictionary in BiomeData.of_kind("set_piece"):
		var sp: Dictionary = e["set_piece"]
		if not sp.has("rifts"):
			ctx.protect[int(e["num"])] = 1
	ctx.root_lut.resize(256)
	ctx.root_bottom.resize(256)
	ctx.root_taper.resize(256)
	for e2: Dictionary in BiomeData.of_kind("root"):
		var rd: Dictionary = e2["root"]
		var n := int(e2["num"])
		ctx.root_lut[n] = BiomeData.mix_lut(rd["blocks"])
		ctx.root_bottom[n] = int(rd["bottom"])
		ctx.root_taper[n] = maxi(int(rd["taper"]), int(rd["bottom"]) + 1)
	var roots: Dictionary = grid.plans.get("biome_roots", {})
	ctx.lo = roots.get("lo", PackedInt32Array())
	ctx.hi = roots.get("hi", PackedInt32Array())

	for p: Array in (grid.plans.get("layer_pockets", {}) as Dictionary).get("pockets", []):
		var pk: Dictionary = BiomeData.by_num(int(p[0]))["pocket"]
		ctx.pockets.append([int(p[0]), int(p[1]), int(p[2]), int(p[3]), int(p[4]),
			BiomeData.mix_lut(pk["shell"]), BiomeData.mix_lut(pk["core"])])
	var rifts_e := BiomeData.by_id("hum_rifts")
	if not rifts_e.is_empty():
		var veins: Array = ((rifts_e["set_piece"] as Dictionary)["veins"] as Array).duplicate()
		var share := 0.0
		for v: Variant in veins:
			share += float((v as Array)[1])
		if share < 1.0:
			veins.append(["T_AIR", 1.0 - share])
		ctx.rift_lut = BiomeData.mix_lut(veins)
		for rf: Array in (grid.plans.get("hum_rifts", {}) as Dictionary).get("rifts", []):
			var n2 := RIFTS.rift_noise(rf)
			var xs := PackedInt32Array()
			for z in range(int(rf[3]), int(rf[2]) + 1):
				xs.append(RIFTS.rift_x(rf, z, n2))
			ctx.rifts.append([int(rifts_e["num"]), int(rf[2]), int(rf[3]), int(rf[4]), xs])
	ctx.features = (grid.plans.get("underground_regions", {}) as Dictionary).get("features", [])
	ctx.gem.resize(256)
	for t in 255:
		if OreConfig.is_ore_gem(t):
			ctx.gem[t + 1] = 1

	# Strips and buckets (a feature goes to every strip its box touches).
	var strips := CaveCarver.STRIPS
	var strip_w := int(ceil(float(grid.width) / float(strips)))
	for s in strips:
		ctx.queued.append(PackedInt32Array())
		ctx.pocket_b.append(PackedInt32Array())
		ctx.rift_b.append(PackedInt32Array())
		ctx.feat_b.append(PackedInt32Array())
	for i in ctx.pockets.size():
		var p2: Array = ctx.pockets[i]
		_bucket(ctx.pocket_b, grid, int(p2[1]) - int(p2[3]), int(p2[1]) + int(p2[3]), strip_w, i)
	for i in ctx.rifts.size():
		var rf2: Array = ctx.rifts[i]
		var xs2: PackedInt32Array = rf2[4]
		var mn := 1 << 30
		var mx := -(1 << 30)
		for v2: int in xs2:
			mn = mini(mn, v2)
			mx = maxi(mx, v2)
		_bucket(ctx.rift_b, grid, mn - int(rf2[3]), mx + int(rf2[3]), strip_w, i)
	for i in ctx.features.size():
		var f: Array = ctx.features[i]
		var reach := maxi(int(f[5]), int(f[6])) + 2
		_bucket(ctx.feat_b, grid, int(f[3]) - reach, int(f[3]) + reach, strip_w, i)

	var parts: Array[PackedByteArray] = []
	parts.resize(strips)
	var job := func(sidx: int) -> void:
		var c0 := sidx * strip_w
		var c1 := mini(c0 + strip_w, grid.width)
		if c0 >= c1:
			parts[sidx] = PackedByteArray()
			return
		var part := grid.tiles.slice(c0 * grid.height, c1 * grid.height)
		_roots(grid, ctx, part, c0, c1)
		_pockets(grid, ctx, part, c0, c1, ctx.pocket_b[sidx], ctx.queued[sidx])
		_rifts(grid, ctx, part, c0, c1, ctx.rift_b[sidx])
		_features(grid, ctx, part, c0, c1, ctx.feat_b[sidx], ctx.queued[sidx])
		parts[sidx] = part
	if CaveCarver.threads_enabled:
		var id := WorkerThreadPool.add_group_task(job, strips, -1, true, "biome convert strips")
		WorkerThreadPool.wait_for_group_task_completion(id)
	else:
		for sidx in strips:
			job.call(sidx)
	var out := PackedByteArray()
	for part: PackedByteArray in parts:
		out.append_array(part)
	_place_queued(grid, ctx, out)
	grid.tiles = out


# The queued ore/gem-class cells, in strip order (deterministic), each written
# only if it is still convertible and no 4-neighbour is a different ore/gem.
static func _place_queued(grid: WorldGrid, ctx: Ctx, tiles: PackedByteArray) -> void:
	var h := grid.height
	var size := tiles.size()
	for q: PackedInt32Array in ctx.queued:
		for k in range(0, q.size(), 2):
			var gi := q[k]
			var t1 := q[k + 1] + 1
			if ctx.conv[tiles[gi]] == 0:
				continue
			var ok := true
			for n: int in [gi - 1, gi + 1, gi - h, gi + h]:
				if n < 0 or n >= size:
					continue
				var nv := tiles[n]
				if nv != t1 and ctx.gem[nv] == 1:
					ok = false
					break
			if ok:
				tiles[gi] = t1


static func _bucket(b: Array[PackedInt32Array], grid: WorldGrid, x0: int, x1: int, strip_w: int, i: int) -> void:
	var s0 := clampi((x0 - grid.min_x) / strip_w, 0, b.size() - 1)
	var s1 := clampi((x1 - grid.min_x) / strip_w, 0, b.size() - 1)
	for s in range(s0, s1 + 1):
		b[s].append(i)


# Root cells: every convertible tile. Walks each column's root cells as runs of
# one root, so the inner loop is a read, a table lookup and a write; only the
# rows below the root's `bottom` pay for the taper test.
static func _roots(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int) -> void:
	if ctx.lo.is_empty():
		return
	var cell := WorldGenConfig.BIOME_CELL
	var h := grid.height
	var cells := grid.biome_cells
	var ch := grid.cell_h
	var conv := ctx.conv
	var dither := ctx.dither
	var sea := WorldGenConfig.SEA_LEVEL
	for cx in range(c0, c1):
		var ccx := cx / cell
		var lo := ctx.lo[ccx]
		if lo < 0:
			continue
		var hi := ctx.hi[ccx]
		var lbase := (cx - c0) * h
		var x := cx - grid.half_width
		var row := (x & 0xFF) << 8
		var cbase := ccx * ch
		# A root's label starts at the rock line, its blocks at the topsoil
		# floor: the topsoil keeps its surface biome's strata (biome_strata).
		var top_z: int = grid.layer_lines[0][cx] + 1
		var cz := lo
		while cz <= hi:
			var num := int(cells[cbase + cz])
			var run_end := cz + 1
			while run_end <= hi and int(cells[cbase + run_end]) == num:
				run_end += 1
			var lut: PackedInt32Array = ctx.root_lut[num]
			if not lut.is_empty():
				var bottom := ctx.root_bottom[num]
				var taper := ctx.root_taper[num]
				var z0 := cz * cell
				var z1 := mini(mini(run_end * cell, h), top_z)
				# Rows above `bottom` (depth) convert outright.
				var z_full := maxi(z0, sea - bottom)
				for z in range(z_full, z1):
					var i := lbase + z
					var v: int = part[i]
					if conv[v] != 0:
						part[i] = lut[dither[row | (z & 0xFF)]] + 1
				# Taper rows: keep the host rock with a chance that grows to 1.
				for z in range(z0, mini(z_full, z1)):
					var i2 := lbase + z
					var v2: int = part[i2]
					if conv[v2] == 0:
						continue
					var keep := (sea - z - bottom) * 256 / (taper - bottom)
					if int(dither[((z * 7 + x) & 0xFF) << 8 | ((x * 3 + z) & 0xFF)]) >= keep:
						part[i2] = lut[dither[row | (z & 0xFF)]] + 1
			cz = run_end


static func _pockets(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array,
		queue: PackedInt32Array) -> void:
	var h := grid.height
	var conv := ctx.conv
	var dither := ctx.dither
	for k: int in idx:
		var p: Array = ctx.pockets[k]
		var px := int(p[1])
		var pz := int(p[2])
		var hw := float(p[3])
		var hh := float(p[4])
		var shell: PackedInt32Array = p[5]
		var core: PackedInt32Array = p[6]
		var x0 := maxi(px - int(hw), grid.min_x + c0)
		var x1 := mini(px + int(hw), grid.min_x + c1 - 1)
		for x in range(x0, x1 + 1):
			var u := float(x - px) / hw
			var rem := 1.0 - u * u
			if rem <= 0.0:
				continue
			var dz := int(hh * sqrt(rem))
			var cx := x + grid.half_width
			var lbase := (cx - c0) * h
			var cbase := (cx / WorldGenConfig.BIOME_CELL) * grid.cell_h
			for z in range(maxi(pz - dz, 1), mini(pz + dz, h - 1) + 1):
				var i := lbase + z
				if conv[part[i]] == 0 or int(grid.biome_cells[cbase + z / WorldGenConfig.BIOME_CELL]) != int(p[0]):
					continue
				var v := float(z - pz) / hh
				var pick := int(dither[((x & 0xFF) << 8) | (z & 0xFF)])
				var t := shell[pick] if u * u + v * v > SHELL else core[pick]
				if ctx.gem[t + 1] == 1:
					queue.append(cx * h + z)
					queue.append(t)
				else:
					part[i] = t + 1


static func _rifts(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array) -> void:
	var h := grid.height
	var cell := WorldGenConfig.BIOME_CELL
	var conv := ctx.conv
	var dither := ctx.dither
	var lut := ctx.rift_lut
	for k: int in idx:
		var rf: Array = ctx.rifts[k]
		var num := int(rf[0])
		var top := int(rf[1])
		var bottom := int(rf[2])
		var half := int(rf[3])
		var xs: PackedInt32Array = rf[4]
		for z in range(bottom, top + 1):
			var xc: int = xs[z - bottom]
			for x in range(maxi(xc - half, grid.min_x + c0), mini(xc + half, grid.min_x + c1 - 1) + 1):
				var cx := x + grid.half_width
				if int(grid.biome_cells[(cx / cell) * grid.cell_h + z / cell]) != num:
					continue
				var i := (cx - c0) * h + z
				if conv[part[i]] == 0:
					continue
				var t: int = lut[int(dither[((x * 5 + z) & 0xFF) << 8 | ((z * 3 + x) & 0xFF)])]
				if t >= 0:
					part[i] = t + 1


static func _features(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array,
		queue: PackedInt32Array) -> void:
	var h := grid.height
	var cell := WorldGenConfig.BIOME_CELL
	var conv := ctx.conv
	var lo_x := grid.min_x + c0
	var hi_x := grid.min_x + c1 - 1
	for k: int in idx:
		var f: Array = ctx.features[k]
		var code := int(f[0])
		var tile := int(f[1]) + 1
		var core := int(f[2]) + 1
		var fx := int(f[3])
		var fz := int(f[4])
		var a := int(f[5])
		var b := int(f[6])
		var num := int(f[7])
		# The feature belongs to its region: skip it once a root, pocket, set
		# piece or rift has taken that cell.
		if grid.biome_at(fx, fz) != num:
			continue
		if code == REGIONS.TYPE_COLUMNS:
			_column(grid, part, c0, lo_x, hi_x, fx, fz, a, b, tile, num)
			continue
		var r2 := float(a * a)
		var inner := float((a - 2) * (a - 2))
		for x in range(maxi(fx - a, lo_x), mini(fx + a, hi_x) + 1):
			var dx := x - fx
			var rem := r2 - float(dx * dx)
			if rem < 0.0:
				continue
			var dz := int(sqrt(rem))
			var gcx := x + grid.half_width
			var lbase := (gcx - c0) * h
			var cbase := (gcx / cell) * grid.cell_h
			for z in range(maxi(fz - dz, 1), mini(fz + dz, h - 1) + 1):
				var i := lbase + z
				# Only the feature's own region: never into a root, pocket, rift or
				# set piece next door.
				if conv[part[i]] == 0 or int(grid.biome_cells[cbase + z / cell]) != num:
					continue
				var d2 := float(dx * dx + (z - fz) * (z - fz))
				var t1 := core if (code == REGIONS.TYPE_GEODES and d2 < inner) else tile
				if ctx.gem[t1] == 1:
					queue.append(gcx * h + z)
					queue.append(t1 - 1)
				else:
					part[i] = t1


# A pillar `w` wide: find the cave floor under (x, z) (within `ht` tiles), then
# fill cave air upward until rock or `ht` tiles. Never inside a reserved room.
static func _column(grid: WorldGrid, part: PackedByteArray, c0: int, lo_x: int, hi_x: int,
		fx: int, fz: int, w: int, ht: int, tile: int, num: int) -> void:
	var h := grid.height
	var cx := fx + grid.half_width
	if grid.tiles[cx * h + fz] != 0:
		return		# planned inside rock: nothing to grow in
	var floor_z := fz
	while floor_z > fz - ht and floor_z > 4 and grid.tiles[cx * h + floor_z - 1] == 0:
		floor_z -= 1
	if floor_z <= fz - ht or floor_z <= 4:
		return		# no floor close enough
	for x in range(maxi(fx - w / 2, lo_x), mini(fx - w / 2 + w - 1, hi_x) + 1):
		var gcx := x + grid.half_width
		var lbase := (gcx - c0) * h
		for z in range(floor_z, mini(floor_z + ht, h - 1)):
			var gi := gcx * h + z
			if grid.tiles[gi] != 0 and z > floor_z:
				break
			if (grid.meta[gi] & WorldGrid.META_ROOM) != 0:
				break
			if grid.biome_at(x, z) != num:
				break
			if part[lbase + z] == 0:
				part[lbase + z] = tile
```

## STEP 3 — Register both

```gdscript
	preload("res://scripts/world/gen/passes/p07_biome_grid.gd"),
	# Task 14d: underground regions, then the roots over them ("roots win").
	# Both read only the frame, and run before the ore passes so ore_bias can
	# read the biome grid.
	preload("res://scripts/world/gen/passes/p08a_biome_roots.gd"),
	preload("res://scripts/world/gen/passes/p04_fill_columns.gd"),
```
(Task 11 inserts `p08_underground_regions.gd` **before** `p08a_biome_roots.gd`.) And:
```gdscript
	preload("res://scripts/world/gen/passes/p21_biome_strata.gd"),
	# Phase 6 — underground biome blocks (task 14d): roots, pockets, rifts and
	# region features, converted in one threaded pass.
	preload("res://scripts/world/gen/passes/p22_biome_convert.gd"),
	preload("res://scripts/world/gen/passes/p26_exposed_ore.gd"),
```

## STEP 4 — `p41_walls.gd`: the deep walls

Replace the file with this version. It is task 03's file plus: the `REGIONS` preload, `_deep_walls`, `_deep_context()` (built once per world; works with any of the 14d plans), `_deep_overrides()` (regions → root → pockets, then set pieces restored) and `_fill()`; `run()` calls `_deep_overrides` per column after the base runs.

```gdscript
extends GenPass

# Pass 41 · Phase 11 · walls
# Background-wall layer (task 44c). Runs last so grid.walls is part of the
# world hash WorldGenerator computes after every pass. Does NOT depend on
# p40_finalize and does NOT read grid.top_solid: p41 keys off the procedural
# surface line grid.surface (task 44c requires it — top_solid is the highest
# non-air tile, dragged far below the real surface by ravines and cave
# entrances, so using it would leave ravine walls open all the way down to
# their floor). p41 reads grid.surface, grid.rock_line, grid.layer_lines and
# grid.tiles only.
#
# Deterministic by construction: this pass uses NO randomness at all — no rng,
# no GenRng.hash3(). super("walls", 11) still runs so prepare() seeds rng for
# free; we simply never read it. Do not "fix" the missing rng usage.

const WC := preload("res://scripts/world/gen/worldgen_config.gd")
const REGIONS := preload("res://scripts/world/gen/passes/p08_underground_regions.gd")

var _runs: Dictionary = {}		# wall id -> PackedByteArray of HEIGHT copies
# Task 14c: surface biome num -> [soil wall, stone wall]. Verdant (and every
# column of a world without biome_layout, where grid.biome is all 0) keeps
# T_DIRT_WALL / T_STONE_WALL, so those columns are byte-identical to 44c.
var _biome_walls: Dictionary = {}
# Task 14d: biome num -> wall id for roots, regions and pockets that name one
# in biomes.json ("walls": {"root"|"region"|"pocket": ...}); -1 = keep the layer's.
var _deep_walls := PackedInt32Array()


func _init() -> void:
	super("walls", 11)


func run(grid: WorldGrid) -> void:
	var h := grid.height
	var out := PackedByteArray()
	var split_z := WC.SEA_LEVEL - WC.STONEBEDS_SPLIT_DEPTH
	_load_biome_walls()
	var deep_ctx := _deep_context(grid)
	var deep := not deep_ctx.is_empty()
	for cx in grid.width:
		var surf: int = grid.surface[cx]
		var rock: int = grid.rock_line[cx]
		var l1: int = grid.layer_lines[1][cx]
		var l2: int = grid.layer_lines[2][cx]
		var l3: int = grid.layer_lines[3][cx]
		var l4: int = grid.layer_lines[4][cx]
		var col := PackedByteArray()
		var z := 0
		# Wall material follows the depth band the block layer uses (matching
		# p04_fill_columns' bands). The layer boundaries are NOT dithered: a wall
		# is a dim backdrop behind the blocks, so a dithered edge is invisible and
		# would cost a per-tile loop over every blend band; the hard lines the
		# grader uses are exact. Bottom (deep) to top (shallow):
		z = _run(col, z, WC.WALL_FLOOR_Z, Constants.WALL_NONE)
		z = _run(col, z, l4, Constants.T_VOID_WALL)			# [WALL_FLOOR_Z, l4) The Mouth
		z = _run(col, z, l3, Constants.T_ASH_WALL)			# [l4, l3) Ash
		z = _run(col, z, l2, Constants.T_FUNGAL_WALL)		# [l3, l2) Fungal
		z = _run(col, z, l1, Constants.T_CRYSTAL_WALL)		# [l2, l1) Crystal
		z = _run(col, z, split_z, Constants.T_DARK_STONE_WALL)	# [l1, split_z) Stonebeds below split
		# Task 14c: the topsoil's two bands take their surface biome's walls.
		var bw: PackedInt32Array = _biome_walls.get(int(grid.biome[cx]), PackedInt32Array([Constants.T_DIRT_WALL, Constants.T_STONE_WALL]))
		var l0: int = grid.layer_lines[0][cx]
		z = _run(col, z, l0 + 1, Constants.T_STONE_WALL)		# [split_z, topsoil floor] Stonebeds above split
		z = _run(col, z, rock, bw[1])							# (topsoil floor, rock) biome stone band
		z = _run(col, z, surf - WC.WALL_TOP_GAP, bw[0])			# [rock, surf - gap) biome soil band
		z = _run(col, z, h, Constants.WALL_NONE)				# [surf - gap, h) open to the sky
		if deep:
			col = _deep_overrides(grid, cx, col, deep_ctx)
		out.append_array(col)

	# Phase 2 — clear the wall behind open air (carved caves, ravines), found
	# with grid.tiles.find() so the GDScript loop runs once per air cell below
	# the surface only, never once per cell of the world. find() skips every
	# solid run at memcpy speed.
	var floor_z := WC.WALL_FLOOR_Z
	var gap := WC.WALL_TOP_GAP
	for cx2 in grid.width:
		var base := cx2 * h
		var surf2: int = grid.surface[cx2]
		var cursor := base + floor_z
		var limit := base + surf2 - gap
		while true:
			var i: int = grid.tiles.find(0, cursor)
			if i < 0 or i >= limit:
				break
			var z2 := i - base
			var x2 := cx2 - grid.half_width
			if not _enclosed(grid, x2, z2):
				out[i] = 0
			cursor = i + 1
	grid.walls = out


# Append `wall` from z up to (not including) `until`, via a cached run of
# HEIGHT copies (same idiom as p04_fill_columns). Returns the new z.
func _run(col: PackedByteArray, z: int, until: int, wall: int) -> int:
	if until <= z:
		return z
	if not _runs.has(wall):
		var src := PackedByteArray()
		src.resize(WC.HEIGHT)
		src.fill(wall + 1)
		_runs[wall] = src
	var src2: PackedByteArray = _runs[wall]
	col.append_array(src2.slice(0, until - z))
	return until


# True when a solid tile sits within WALL_ENCLOSE_RADIUS columns on BOTH the
# left and the right at the same z. Horizontal-only: a two-sided test, so open
# caves and ravine middles stay wall-free while narrow carved tunnels get a wall.
func _enclosed(grid: WorldGrid, x: int, z: int) -> bool:
	var r := WC.WALL_ENCLOSE_RADIUS
	var left := false
	for i in range(1, r + 1):
		if Constants.is_solid(grid.get_tile(x - i, z)):
			left = true
			break
	if not left:
		return false
	for i in range(1, r + 1):
		if Constants.is_solid(grid.get_tile(x + i, z)):
			return true
	return false


# Task 14c: each surface biome's natural walls (data/biomes.json "walls").
func _load_biome_walls() -> void:
	_biome_walls.clear()
	for e: Dictionary in BiomeData.of_kind("surface"):
		var w: Dictionary = e.get("walls", {})
		var soil := BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
		var stone := BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
		_biome_walls[int(e["num"])] = PackedInt32Array([soil, stone])


# ============================================================
#	Task 14d: roots, regions and pockets put their walls behind their rock
# ============================================================
# Segments are applied lowest priority first: regions (whole bands), then the
# column's root (from its lowest root cell up to the topsoil floor), then
# pockets. Set piece rectangles (arenas, Wells) get the layer's wall back, so
# biomes never change an arena's backdrop either. Every segment is a C++ slice
# join, never a per-tile loop.

func _deep_context(grid: WorldGrid) -> Dictionary:
	# Any one of the 14d plans is enough (roots ship before regions in the pack).
	if not (grid.plans.has("underground_regions") or grid.plans.has("biome_roots") or grid.plans.has("layer_pockets")):
		return {}
	_deep_walls = PackedInt32Array()
	_deep_walls.resize(256)
	_deep_walls.fill(-1)
	for kind: String in ["root", "region", "pocket"]:
		for e: Dictionary in BiomeData.of_kind(kind):
			var w: Dictionary = e.get("walls", {})
			var name := str(w.get(kind, ""))
			if not name.is_empty():
				_deep_walls[int(e["num"])] = BiomeData.tile(name)
	var cols_pockets: Dictionary = {}
	for p: Array in (grid.plans.get("layer_pockets", {}) as Dictionary).get("pockets", []):
		if _deep_walls[int(p[0])] < 0:
			continue
		for x in range(int(p[1]) - int(p[3]), int(p[1]) + int(p[3]) + 1):
			var cx := x + grid.half_width
			if not cols_pockets.has(cx):
				cols_pockets[cx] = []
			(cols_pockets[cx] as Array).append(p)
	var protect: Array = []
	var sp: Dictionary = grid.plans.get("set_pieces", {})
	for r: Array in sp.get("rects", []):
		protect.append([int(r[1]), int(r[2]), int(r[3]), int(r[4])])
	for w2: Array in sp.get("wells", []):
		protect.append([int(w2[0]), int(w2[1]), int(w2[2]), int(w2[3])])
	return {
		"regions": grid.plans.get("underground_regions", {}),
		"roots": grid.plans.get("biome_roots", {}),
		"pockets": cols_pockets,
		"protect": protect,
	}


func _deep_overrides(grid: WorldGrid, cx: int, col: PackedByteArray, ctx: Dictionary) -> PackedByteArray:
	var base := col
	var x := cx - grid.half_width
	var cell := WC.BIOME_CELL
	var reg: Dictionary = ctx["regions"]
	var bands: Array = reg.get("bands", [])
	var splits: Array = reg.get("split", [])
	for bi in bands.size():
		var band: Dictionary = bands[bi]
		var w := _deep_walls[int((band["cols"] as PackedByteArray)[cx])]
		if w < 0:
			continue
		var li := bi / 2
		var ls: Vector2i = REGIONS.layer_span(grid, int(band["layer"]), cx)
		var split: int = (splits[li] as PackedInt32Array)[cx]
		var z0: int = ls.x if bool(band["lower"]) else split
		var z1: int = split if bool(band["lower"]) else ls.y
		col = _fill(col, maxi(z0, WC.WALL_FLOOR_Z), z1, w)
	var roots: Dictionary = ctx["roots"]
	if not roots.is_empty():
		var ccx := cx / cell
		var lo: int = (roots["lo"] as PackedInt32Array)[ccx]
		if lo >= 0:
			var hi: int = (roots["hi"] as PackedInt32Array)[ccx]
			var num := int(grid.biome_cells[ccx * grid.cell_h + hi])
			var rw := _deep_walls[num]
			if rw >= 0:
				col = _fill(col, lo * cell, mini(hi * cell + cell, int(grid.layer_lines[0][cx]) + 1), rw)
	var pk: Dictionary = ctx["pockets"]
	if pk.has(cx):
		for p: Array in pk[cx]:
			var u := float(x - int(p[1])) / float(p[3])
			var rem := 1.0 - u * u
			if rem <= 0.0:
				continue
			var dz := int(float(p[4]) * sqrt(rem))
			col = _fill(col, int(p[2]) - dz, int(p[2]) + dz + 1, _deep_walls[int(p[0])])
	for r: Array in ctx["protect"]:
		if x >= int(r[0]) and x <= int(r[2]):
			var a := clampi(int(r[1]), 0, col.size())
			var b := clampi(int(r[3]) + 1, a, col.size())
			col = col.slice(0, a) + base.slice(a, b) + col.slice(b)
	return col


# col with [z0, z1) set to `wall` (three C++ slices).
func _fill(col: PackedByteArray, z0: int, z1: int, wall: int) -> PackedByteArray:
	z0 = clampi(z0, 0, col.size())
	z1 = clampi(z1, z0, col.size())
	if z1 <= z0:
		return col
	if not _runs.has(wall):
		var src := PackedByteArray()
		src.resize(WC.HEIGHT)
		src.fill(wall + 1)
		_runs[wall] = src
	var src2: PackedByteArray = _runs[wall]
	return col.slice(0, z0) + src2.slice(0, z1 - z0) + col.slice(z1)
```

## STEP 5 — `tests/lighting_probe.gd`: B3 mirrors the biome walls

B3 checks "a wall behind a carved cell is its depth band's material" with `_expected_wall()`, which mirrors p41's 44c bands. Root and region walls change those bands on purpose; B3 must mirror p41 as it is now. This diff adds `_biome_wall()` (set pieces keep the layer wall; topsoil biome walls; pocket > root > region below) and calls it first. Threshold and cell count unchanged.

```diff
--- a/tests/lighting_probe.gd
+++ b/tests/lighting_probe.gd
@@ -277,6 +277,10 @@
 	var l2: int = grid.layer_lines[2][cx]
 	var l3: int = grid.layer_lines[3][cx]
 	var l4: int = grid.layer_lines[4][cx]
+	# Tasks 14c/14d: biome walls, mirroring p41_walls (see _biome_wall).
+	var bw := _biome_wall(grid, x, z, cx, rock)
+	if bw != -2:
+		return bw
 	if z >= rock:
 		return Constants.T_DIRT_WALL
 	if z >= split_z:
@@ -292,6 +296,66 @@
 	return Constants.T_VOID_WALL
 
 
+# The wall p41_walls gives a cell because of a biome, or -2 when no biome rule
+# applies (then the depth bands above decide). Mirrors p41 exactly:
+#   set piece rectangles (arenas, Wells) keep the layer's wall;
+#   the topsoil's soil / stone bands take the column's surface biome walls;
+#   below the topsoil: pocket > root > region, each only if biomes.json names
+#   a wall for it; region bands are split as plans["underground_regions"] says.
+func _biome_wall(grid: WorldGrid, x: int, z: int, cx: int, rock: int) -> int:
+	var sp: Dictionary = grid.plans.get("set_pieces", {})
+	for r: Array in sp.get("rects", []) + sp.get("wells", []):
+		var a: Array = r if r.size() == 4 else [int(r[1]), int(r[2]), int(r[3]), int(r[4])]
+		if x >= int(a[0]) and x <= int(a[2]) and z >= int(a[1]) and z <= int(a[3]):
+			return -2
+	var floor_z: int = grid.layer_lines[0][cx]
+	if z > floor_z:
+		var w: Dictionary = BiomeData.by_num(int(grid.biome[cx])).get("walls", {})
+		if z >= rock:
+			return BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
+		return BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
+	for p: Array in (grid.plans.get("layer_pockets", {}) as Dictionary).get("pockets", []):
+		var pw := str((BiomeData.by_num(int(p[0])).get("walls", {}) as Dictionary).get("pocket", ""))
+		if pw.is_empty():
+			continue
+		var u := float(x - int(p[1])) / float(p[3])
+		if u * u >= 1.0:
+			continue
+		var dz := int(float(p[4]) * sqrt(1.0 - u * u))
+		if z >= int(p[2]) - dz and z <= int(p[2]) + dz:
+			return BiomeData.tile(pw)
+	var roots: Dictionary = grid.plans.get("biome_roots", {})
+	if not roots.is_empty():
+		var ccx: int = cx / WorldGenConfig.BIOME_CELL
+		var lo: int = (roots["lo"] as PackedInt32Array)[ccx]
+		if lo >= 0:
+			var hi: int = (roots["hi"] as PackedInt32Array)[ccx]
+			var num := int(grid.biome_cells[ccx * grid.cell_h + hi])
+			var rw := str((BiomeData.by_num(num).get("walls", {}) as Dictionary).get("root", ""))
+			if not rw.is_empty() and z >= lo * WorldGenConfig.BIOME_CELL and z < mini(hi * WorldGenConfig.BIOME_CELL + WorldGenConfig.BIOME_CELL, floor_z + 1):
+				return BiomeData.tile(rw)
+	var reg: Dictionary = grid.plans.get("underground_regions", {})
+	var bands: Array = reg.get("bands", [])
+	for bi in bands.size():
+		var band: Dictionary = bands[bi]
+		var num2 := int((band["cols"] as PackedByteArray)[cx])
+		var gw := str((BiomeData.by_num(num2).get("walls", {}) as Dictionary).get("region", ""))
+		if gw.is_empty():
+			continue
+		var li := bi / 2
+		var layer := int(band["layer"])
+		var top: int = grid.layer_lines[layer - WorldGenConfig.LAYER_STONEBEDS][cx]
+		var bottom: int = WorldGenConfig.BEDROCK_TOP + 1
+		if layer - WorldGenConfig.LAYER_STONEBEDS + 1 < grid.layer_lines.size():
+			bottom = grid.layer_lines[layer - WorldGenConfig.LAYER_STONEBEDS + 1][cx]
+		var split: int = ((reg["split"] as Array)[li] as PackedInt32Array)[cx]
+		var z0: int = bottom if bool(band["lower"]) else split
+		var z1: int = split if bool(band["lower"]) else top
+		if z >= maxi(z0, WorldGenConfig.WALL_FLOOR_Z) and z < z1:
+			return BiomeData.tile(gw)
+	return -2
+
+
 # Same two-sided horizontal enclosure as p41_walls: solid within
 # WALL_ENCLOSE_RADIUS columns on both sides at this z.
 func _enclosed_world(world: Object, x: int, z: int) -> bool:
```

## STEP 6 — W7 / OR25 (option A; only after the user approves)

In `tests/worldgen_probe.gd` (`_layer_checks`, W7) **and** `tests/ore_probe.gd` (`_or25_host_share`), replace
```gdscript
				solid += 1
				if _is_host_family(layer, t):
					host += 1
```
with
```gdscript
				solid += 1
				# Task 14d: a block the biome at this cell places on purpose (a
				# root's mix, a region's features, a pocket, a rift) counts as that
				# cell's host rock. The 70% threshold is unchanged.
				if _is_host_family(layer, t) or BiomeData.is_signature(g.biome_at(cx - g.half_width, z), t):
					host += 1
```
(`BiomeData.is_signature` is in `biome_data.gd` from task 04.)

## STEP 7 — Look at it

```bash
godot --headless --path . --import
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
```
Each special surface biome has a coloured column (or the Buried Halls ellipse) under it; Rime and Drowned reach into the Crystal band.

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
BIOME_MIN=23 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe ore_probe cave_probe lighting_probe
```
- biome_probe **23 / 0**: + B21 (roots exist, reach their bottom, ≥ 60% signature), B22 (root tunnels ≥ 3 tall in ≥ 97%), B28 (no ore converted). B19 still < 2,500 ms.
- worldgen 34 / 0 and ore 28 / 1 **with STEP 6 applied** (W7 66% → pass); lighting 18 / 0; cave 125 / 0.

## COMMIT

```
Biomes 14d-10: root biomes, biome_convert pass, deep biome walls; W7/OR25 count biome blocks as host (approved option A)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
