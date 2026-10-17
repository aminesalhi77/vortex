# Task 14c-08 — `tests/biome_probe.gd` (the 14c checks, ready for 14d)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c** (lands with the layout, grid and map; later tasks switch on their own checks).
**Needs:** 09, 04, 01, 06, 07.

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §10. One probe for the whole biome pack, built like `tests/worldgen_probe.gd`: **every check names the pass (or hook) it needs; a check whose pass is not in the pipeline prints `SKIP` and is not counted.** So the same file is correct after every task, and each task switches on exactly its own lines.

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

Worlds it builds: the layout pass alone for 40 seeds × 4 sizes (cheap: a bare `WorldGrid` with only `biome` allocated); one Small world with every pass, twice (determinism); one Medium world without the walls pass (time budget, debug map, region checks); two Test worlds with `biome_convert` on and off (set pieces untouched). Runtime ≈ 85 s on a 2-core VM.

Hooks that count as "passes" for SKIP (they live inside existing passes): `biome_heights` (the heightmap plan says `"biomes": true`, task 02), `biome_walls` (`p41_walls` has `_load_biome_walls`, task 03), `ore_bias` (`OreConfig` has `_biased_extras`, task 16).

### Every check, and the task that switches it on

| Id | Needs | Checks | On after |
|---|---|---|---|
| B1 | biome_layout | 58 biomes, nums unique, 58–63 free, every entry `spreads=false converts=[] weakness=""` | 01 |
| B2 | biome_layout | every tile name, ore id, music/ambience key and cave style in biomes.json exists | 01 |
| B3 | biome_layout | the 10 biome blocks (97–106): palette, name, art, drop item, smooth id; every block id ≤ 126 | 01 (+09) |
| B4 | biome_layout | 27 walls: item that places it, workbench recipe, art, palette, never solid | 01 (+09) |
| B5 | biome_layout | same seed + size → same spans and column biomes | 01 |
| B6 | biome_layout | counts per size exactly as biomes.json (40 seeds × 4 sizes) | 01 |
| B7 | biome_layout | widths in their scaled ranges, fillers ≥ 200 (scaled), oceans 300 at both edges | 01 |
| B8 | biome_layout | spawn Verdant; Frostreach/Mirefen opposite, 2nd or 3rd from spawn; no two Crags/Dunes in a row; Dunes never next to Frostreach | 01 |
| B9 | biome_grid | identical biome grid hash twice; `biome_layout` has a plan hash | 06 |
| B10 | biome_heights | every column beyond ±25 lies in a heightmap feature (W4 stays true); Crags ≥ +60 | 02 |
| B11 | biome_strata | sea columns hold water up to SEA_LEVEL, none dry | 03 |
| B12 | biome_strata | top tile of ≥ 95% of open columns is in the biome's top set | 03 |
| B13 | biome_strata | soil / subsoil / stone bands hold their mix in ≥ 95% of solid samples | 03 |
| B14 | biome_walls | topsoil walls follow the surface biome | 03 |
| B15 | sky_islands | island count per size, tops 3700–3840, over land, ≥ 150 apart, clear of the ground, stamped | 05 |
| B16 | sky_islands | shards above 3880; every cell above it is Space | 05 |
| B17 | biome_grid | `WorldData.biome_at` / `biome_id_at` correct on every span's surface, < 5 µs a call | 06 |
| B18 | biome_grid | borders never straight: ≥ 10 distinct shifts over 200 z; grid border at ≥ 4 cell columns | 06 |
| B19 | biome_layout | **all biome passes together < 2,500 ms on Medium** (timed per pass) | 01 |
| B20 | biome_grid | `.test_logs/biomes_vael_medium.png` written, 1 px = 1 cell | 06/07 |
| B21 | biome_roots | every surface biome but Verdant has its root, reaching its bottom ± 10%, ≥ 60% signature blocks | 10 |
| B22 | biome_roots | tunnels in root biomes ≥ 3 tall in ≥ 97% of column crossings | 10 |
| B23 | underground_regions | 10 bands fully covered, every kind in every band (Medium), widths in range, no kind twice in a row | 11 |
| B24 | underground_regions | each band's default region covers 25–60% of the width | 11 |
| B25 | layer_pockets | every pocket kind present, apart in its layer, in its layer, never painted over | 12 |
| B26 | set_pieces | 10 boss set pieces + 9 Wells, once each, no overlaps, each inside its host region | 13 |
| B27 | hum_rifts | count per size; each from a Well's bottom to The Mouth; continuous | 14 |
| B28 | biome_convert | conversion leaves every ore alone (sampled ore cells) | 10 |
| B29 | ore_bias | coal + iron per cell in Old Mines ≥ 1.4 × Stoneworks | 16 |
| B30 | set_pieces | every set-piece tile identical with `biome_convert` on and off | 13 |

Expected PASS counts: **13** after phase 1 (B1–B9, B17–B20) · **18** after phase 2 · **20** after phase 3 (end of 14c) · 23 after 10 · 25 after 11 · 26 after 12 · 28 after 13 · 29 after 14 · **30** after 16. FAIL = 0 at every step; the rest SKIP.

---

## STEP 0 — INVESTIGATE

```bash
sed -n 1,40p tests/worldgen_probe.gd
grep -n "func _check" -A10 tests/worldgen_probe.gd
ls tools/biome_map.gd scripts/world/gen/passes/p06_biome_layout.gd
```

---

## STEP 1 — Create `tests/biome_probe.gd`

```gdscript
extends SceneTree

# Biome probe (tasks 14c/14d; design 14_biomes_UPDATED.md section 10).
# Run headless: godot --headless -s res://tests/biome_probe.gd
#
# Like worldgen_probe: every check names the pass it needs. A check whose pass
# is not in the pipeline yet prints SKIP and is not counted, so 14d's checks can
# live here before 14d lands.
#
# Worlds: layouts only (pass biome_layout on its own) for 40 seeds x 4 sizes;
# one Small world with every pass; one Medium world without the walls pass for
# the time budget and the debug map.

const SEED := 20260227
const SEEDS := 40
const SIZES: Array[String] = ["small", "medium", "large", "massive"]
const LAYOUT := preload("res://scripts/world/gen/passes/p06_biome_layout.gd")
const BIOME_MAP := preload("res://tools/biome_map.gd")
const BUDGET_MS := 2500
const BIOME_PASSES: Array[String] = ["biome_layout", "heightmap", "biome_grid", "biome_strata", "sky_islands",
	"biome_roots", "underground_regions", "set_pieces", "layer_pockets", "hum_rifts", "biome_convert"]

var _pass := 0
var _fail := 0
var _skip := 0
var _passes: Array[String] = []


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_passes = WorldGenerator.pass_names()
	_data_checks()
	_registry_checks()
	_layout_checks()

	var gen := WorldGenerator.new()
	var small := gen.generate(SEED, "small")
	# Hooks inside existing passes count as "passes" for SKIP purposes, so each
	# task switches on exactly its own checks:
	#   biome_heights  p02 heightmap shapes terrain by biome (task 02)
	#   biome_walls    p41 walls follow the surface biome (task 03)
	#   ore_bias       OreConfig reads biomes.json ore_bias (task 16)
	if (small.plans.get("heightmap", {}) as Dictionary).get("biomes", false):
		_passes.append("biome_heights")
	if (load("res://scripts/world/gen/passes/p41_walls.gd") as GDScript).new().has_method("_load_biome_walls"):
		_passes.append("biome_walls")
	if OreConfig.new().has_method("_biased_extras"):
		_passes.append("ore_bias")
	var small_b := WorldGenerator.new().generate(SEED, "small")
	_determinism_checks(small, small_b)
	_surface_checks(small)
	_strata_checks(small)
	_wall_checks(small)
	_sky_checks(small)
	_api_checks(small)
	_underground_checks(small)

	var mgen := WorldGenerator.new()
	mgen.disabled = {"walls": true}
	var medium := mgen.generate(GenRng.seed_from_text("vael"), "medium")
	_budget_and_map(medium)

	print("\nelapsed: %d ms" % (Time.get_ticks_msec() - t0))
	print("SKIP=%d (checks for passes not built yet)" % _skip)
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ===========================================================
#	B1-B4: data and registry
# ===========================================================

func _data_checks() -> void:
	var list := BiomeData.all()
	var nums := {}
	var bad: Array[String] = []
	var reserved: Array = BiomeData.doc().get("reserved_nums", [58, 63])
	for v: Variant in list:
		var e: Dictionary = v
		var n := int(e["num"])
		if nums.has(n):
			bad.append("dup num %d" % n)
		nums[n] = true
		if n >= int(reserved[0]) and n <= int(reserved[1]):
			bad.append("%s uses reserved num %d" % [e["id"], n])
		if e.get("spreads", null) != false or not (e.get("converts", null) is Array) \
				or not (e["converts"] as Array).is_empty() or str(e.get("weakness", "x")) != "":
			bad.append("%s: spreads/converts/weakness not false/[]/\"\"" % e["id"])
	_check("B1", "biome_layout", list.size() == 58 and nums.size() == 58 and bad.is_empty(),
		"biomes.json: 58 biomes, nums unique, 58-63 free, every entry spreads=false converts=[] weakness=\"\" (bad: %s)" % str(bad.slice(0, 4)))

	# Every tile name resolves, every ore id exists, every key points at something real.
	var tiles_bad: Array[String] = []
	_walk_tiles(BiomeData.doc(), tiles_bad)
	var ores := {}
	var ob: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ore_bands.json"))
	for b: Variant in (ob as Dictionary)["bands"]:
		ores[str((b as Dictionary)["ore"])] = true
	var au: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_catalog.json"))
	var refs_bad: Array[String] = []
	for v2: Variant in list:
		var e2: Dictionary = v2
		for o: Variant in (e2.get("ore_bias", {}) as Dictionary).keys():
			if not ores.has(str(o)):
				refs_bad.append("%s ore %s" % [e2["id"], o])
		if not (au["music"] as Dictionary).has(str(e2["music"])):
			refs_bad.append("%s music %s" % [e2["id"], e2["music"]])
		if not (au["ambience"] as Dictionary).has(str(e2["ambience"])):
			refs_bad.append("%s ambience %s" % [e2["id"], e2["ambience"]])
		if not (BiomeData.doc()["cave_styles"] as Dictionary).has(str(e2["cave_style"])):
			refs_bad.append("%s cave_style %s" % [e2["id"], e2["cave_style"]])
	_check("B2", "biome_layout", tiles_bad.is_empty() and refs_bad.is_empty(),
		"every tile name, ore id, music/ambience key and cave style in biomes.json exists (bad: %s %s)" % [
			str(tiles_bad.slice(0, 3)), str(refs_bad.slice(0, 3))])


func _walk_tiles(v: Variant, bad: Array[String]) -> void:
	if v is String:
		var s: String = v
		if s.begins_with("T_") and s != "T_AIR" and Constants.tile_id(s) < 0:
			bad.append(s)
	elif v is Array:
		for x: Variant in (v as Array):
			_walk_tiles(x, bad)
	elif v is Dictionary:
		for k: Variant in (v as Dictionary).keys():
			_walk_tiles((v as Dictionary)[k], bad)


func _registry_checks() -> void:
	var bad: Array[String] = []
	for t: int in Constants.BIOME_TILES:
		if t > Constants.MAX_BLOCK_ID:
			bad.append("%d over the block id ceiling" % t)
		if not Constants.has_palette(t) or Constants.tile_name(t) == "Unknown":
			bad.append("%d palette/name" % t)
		if not TileGenerator.TYPES.has(t) or not TileGenerator.IMAGE_TILES.has(t):
			bad.append("%s not in TileGenerator" % Constants.tile_name(t))
		if ItemRegistry.item_for_tile(t) == "" or ItemRegistry.get_item(ItemRegistry.item_for_tile(t)) == null:
			bad.append("%s has no drop item" % Constants.tile_name(t))
		if SmoothRules.block_id_for_tile(t).begins_with("tile_"):
			bad.append("%s has no smooth block id" % Constants.tile_name(t))
	# The renderer's 7-bit smooth key: no BLOCK id may pass 126.
	for t2: int in TileGenerator.TYPES:
		if not Constants.is_wall(t2) and t2 > Constants.MAX_BLOCK_ID:
			bad.append("block id %d > %d" % [t2, Constants.MAX_BLOCK_ID])
	_check("B3", "biome_layout", bad.is_empty(),
		"10 biome blocks (97-106) registered: palette, name, art, drop item, smooth id; every block id <= 126 (bad: %s)" % str(bad.slice(0, 4)))

	var wbad: Array[String] = []
	var recipes := {}
	for r: Recipe in RecipeRegistry.get_all():
		recipes[r.output_item_id] = true
	for w: int in Constants.WALL_IDS:
		var item := ItemRegistry.item_for_wall(w)
		var def: ItemDef = ItemRegistry.get_item(item)
		if item == "" or def == null:
			wbad.append("%s no item" % Constants.tile_name(w))
			continue
		if int(def.raw.get("places_wall", -1)) != w or ItemRegistry.wall_for_item(item) != w:
			wbad.append("%s places_wall" % item)
		if not recipes.has(item):
			wbad.append("%s no recipe" % item)
		if not TileGenerator.IMAGE_TILES.has(w) or not Constants.has_palette(w) or Constants.is_solid(w):
			wbad.append("%s art/palette/solid" % Constants.tile_name(w))
	_check("B4", "biome_layout", Constants.WALL_IDS.size() == 27 and wbad.is_empty(),
		"27 walls (7 + 20 biome walls 127-146), each with an item that places it, a workbench recipe, art and palette, never solid (bad: %s)" % str(wbad.slice(0, 4)))


# ===========================================================
#	B5-B8: surface layout rules, 40 seeds x 4 sizes (layout pass only)
# ===========================================================

func _layout_checks() -> void:
	var counts_bad: Array[String] = []
	var rules_bad: Array[String] = []
	var widths_bad: Array[String] = []
	var same: int = 0
	var total: int = 0
	for size: String in SIZES:
		for si in SEEDS:
			var g := _layout(SEED + si * 7919, size)
			var spans: Array = g.plans["biome_layout"]["spans"]
			var r := _layout_rules(g, spans)
			if r != "":
				rules_bad.append("%s/%d %s" % [size, si, r])
			var c := _layout_counts(g, spans)
			if c != "":
				counts_bad.append("%s/%d %s" % [size, si, c])
			var w := _layout_widths(g, spans)
			if w != "":
				widths_bad.append("%s/%d %s" % [size, si, w])
			if si < 3:
				total += 1
				var again := _layout(SEED + si * 7919, size)
				if again.plans["biome_layout"]["spans"] == spans and again.biome == g.biome:
					same += 1
	_check("B5", "biome_layout", same == total,
		"same seed + size -> the same spans and column biomes (%d of %d)" % [same, total])
	_check("B6", "biome_layout", counts_bad.is_empty(),
		"biome counts per size exactly as biomes.json, 40 seeds x 4 sizes (bad: %s)" % str(counts_bad.slice(0, 3)))
	_check("B7", "biome_layout", widths_bad.is_empty(),
		"widths inside their scaled ranges, Verdant fillers >= 200 (scaled), oceans 300 at both edges (bad: %s)" % str(widths_bad.slice(0, 3)))
	_check("B8", "biome_layout", rules_bad.is_empty(),
		"spawn Verdant; Frostreach/Mirefen on opposite sides, 2nd or 3rd from spawn; no two Crags/Dunes in a row; Dunes never next to Frostreach (bad: %s)" % str(rules_bad.slice(0, 3)))


func _layout(seed_value: int, size: String) -> WorldGrid:
	var g := WorldGrid.new()
	g.setup(seed_value, size)
	g.biome = PackedByteArray()
	g.biome.resize(g.width)
	var p: GenPass = LAYOUT.new()
	p.prepare(seed_value)
	p.run(g)
	return g


# The special (non-Verdant, non-ocean) spans of one side, nearest spawn first.
func _side(spans: Array, left: bool) -> Array[String]:
	var out: Array[String] = []
	var verdant := BiomeData.num_of("verdant")
	var ocean := BiomeData.num_of("ocean")
	for s: Array in spans:
		var n := int(s[0])
		if n == verdant or n == ocean:
			continue
		if (int(s[2]) < 0) == left:
			out.append(BiomeData.id_of(n))
	if left:
		out.reverse()
	return out


func _layout_rules(g: WorldGrid, spans: Array) -> String:
	if int(g.biome[g.col(0)]) != BiomeData.num_of("verdant") \
			or int(g.biome[g.col(-WorldGenConfig.BIOME_SPAWN_HALF)]) != BiomeData.num_of("verdant") \
			or int(g.biome[g.col(WorldGenConfig.BIOME_SPAWN_HALF - 1)]) != BiomeData.num_of("verdant"):
		return "spawn not Verdant"
	var l := _side(spans, true)
	var r := _side(spans, false)
	var fl := l.has("frostreach")
	var ml := l.has("mirefen")
	if fl == r.has("frostreach") or ml == r.has("mirefen") or fl == ml:
		return "frost/mire not on opposite sides"
	for side: Array[String] in [l, r]:
		for i in side.size():
			if (side[i] == "frostreach" or side[i] == "mirefen") and side.size() >= 2 and (i == 0 or i > 2):
				return "%s is special #%d from spawn" % [side[i], i + 1]
			if i + 1 < side.size():
				var a := side[i]
				var b := side[i + 1]
				if a == b and (a == "crag" or a == "dunes"):
					return "two %s in a row" % a
				if (a == "dunes" and b == "frostreach") or (a == "frostreach" and b == "dunes"):
					return "dunes next to frostreach"
	return ""


func _layout_counts(g: WorldGrid, spans: Array) -> String:
	var got := {}
	for s: Array in spans:
		var id := BiomeData.id_of(int(s[0]))
		got[id] = int(got.get(id, 0)) + 1
	for e: Dictionary in BiomeData.of_kind("surface"):
		var role := str((e["layout"] as Dictionary)["role"])
		if role == "spawn_and_filler":
			continue
		var want := BiomeData.count_for(e, g.size_name)
		if int(got.get(str(e["id"]), 0)) != want:
			return "%s %d (want %d)" % [e["id"], int(got.get(str(e["id"]), 0)), want]
	return ""


func _layout_widths(g: WorldGrid, spans: Array) -> String:
	var scale := BiomeData.width_scale(g.width)
	var fmin := roundi(float(WorldGenConfig.BIOME_FILLER_MIN) * scale)
	var verdant := BiomeData.num_of("verdant")
	var ocean := BiomeData.num_of("ocean")
	if int(spans[0][0]) != ocean or int(spans[-1][0]) != ocean \
			or int(spans[0][2]) - int(spans[0][1]) + 1 != 300 or int(spans[-1][2]) - int(spans[-1][1]) + 1 != 300:
		return "oceans not 300 at both edges"
	for s: Array in spans:
		var w := int(s[2]) - int(s[1]) + 1
		var n := int(s[0])
		if n == ocean:
			continue
		if n == verdant:
			if w < fmin:
				return "verdant filler %d < %d" % [w, fmin]
			continue
		var wr: Array = (BiomeData.by_num(n)["layout"] as Dictionary)["width"]
		if w < roundi(float(wr[0]) * scale) or w > roundi(float(wr[1]) * scale):
			return "%s width %d outside %d..%d" % [BiomeData.id_of(n), w, roundi(float(wr[0]) * scale), roundi(float(wr[1]) * scale)]
	return ""


# ===========================================================
#	B9-B12: one Small world with every pass
# ===========================================================

func _determinism_checks(a: WorldGrid, b: WorldGrid) -> void:
	var ha := _bytes_hash(a.biome_cells)
	var hb := _bytes_hash(b.biome_cells)
	_check("B9", "biome_grid", ha == hb and not a.biome_cells.is_empty() and a.plan_hashes.has("biome_layout"),
		"same seed -> identical biome_grid hash %s... and biome_layout plan hash" % ha.substr(0, 12))


func _surface_checks(g: WorldGrid) -> void:
	# Heights: every Crag/Coast span is a heightmap feature; Frostreach and the
	# other shapes keep within +-25 (W4); Crags stand above +60 somewhere.
	var feats: Array = g.plans["heightmap"]["features"]
	var spans: Array = g.plans["biome_layout"]["spans"]
	var covered := PackedByteArray()
	covered.resize(g.width)
	for f: Array in feats:
		for x in range(int(f[0]) - int(f[1]), int(f[0]) + int(f[1]) + 1):
			if g.in_x(x):
				covered[g.col(x)] = 1
	var outside := 0
	for cx in g.width:
		if absi(g.surface[cx] - WorldGenConfig.SEA_LEVEL) > int(WorldGenConfig.HILL_AMPLITUDE) and covered[cx] == 0:
			outside += 1
	var crag_peak := 0
	for s: Array in spans:
		if str((BiomeData.by_num(int(s[0]))["terrain"] as Dictionary)["shape"]) == "ridged":
			for x in range(int(s[1]), int(s[2]) + 1):
				crag_peak = maxi(crag_peak, g.surface_at(x) - WorldGenConfig.SEA_LEVEL)
	_check("B10", "biome_heights", outside == 0 and crag_peak >= 60,
		"every column beyond +-25 lies in a heightmap feature (%d outside: W4 stays true); Crags rise to +%d (>= 60)" % [outside, crag_peak])

	# The sea: every ocean / low Mirefen column holds still water at SEA_LEVEL.
	var dry := 0
	var wet := 0
	for cx in g.width:
		var e2 := BiomeData.by_num(int(g.biome[cx]))
		if not bool((e2.get("liquids", {}) as Dictionary).get("sea_fill", false)):
			continue
		if g.surface[cx] >= WorldGenConfig.SEA_LEVEL:
			continue
		var t := g.tiles[cx * g.height + WorldGenConfig.SEA_LEVEL] - 1
		if t == Constants.T_WATER:
			wet += 1
		elif t == Constants.T_AIR:
			dry += 1		# a well post standing in a pond is solid, not dry
	_check("B11", "biome_strata", wet > 300 and dry == 0,
		"%d sea columns hold water up to SEA_LEVEL, %d dry (air at SEA_LEVEL)" % [wet, dry])


# The surface tile and each stratum, away from borders.
func _strata_checks(g: WorldGrid) -> void:
	var spans: Array = g.plans["biome_layout"]["spans"]
	var margin := int(WorldGenConfig.BIOME_BORDER_WOBBLE) + WorldGenConfig.BIOME_BLEND
	var top_bad: Array[String] = []
	var band_bad: Array[String] = []
	var ores := {}
	for t: int in OreConfig.never_replace_set():
		ores[t] = true
	for s: Array in spans:
		var e := BiomeData.by_num(int(s[0]))
		var st: Dictionary = e["strata"]
		var tops := _set_of(st["top"])
		if int((e["terrain"] as Dictionary).get("snow_cap", 0)) > 0:
			tops[Constants.T_SNOW] = true
		var soil := _set_of(st["soil"])
		var sub := _set_of(st["subsoil"])
		var stone := _set_of(st["stone"])
		var pockets := _set_of((st.get("pockets", {}) as Dictionary).get("tiles", []))
		var skin := _set_of(st.get("cave_skin", []))
		var cols := 0
		var top_ok := 0
		var samples := 0
		var band_ok := 0
		for x in range(int(s[1]) + margin, int(s[2]) - margin + 1, 3):
			var cx := g.col(x)
			var surf: int = g.surface[cx]
			var base := cx * g.height
			var t0: int = g.tiles[base + surf] - 1
			if t0 != Constants.T_AIR and t0 != Constants.T_WATER and (g.meta[base + surf] & WorldGrid.META_CARVED) == 0:
				cols += 1
				if tops.has(t0):
					top_ok += 1
			var rock: int = g.rock_line[cx]
			var floor_z: int = g.layer_lines[0][cx]
			var sd := int(st["soil_depth"])
			for probe: Array in [[surf - maxi(sd / 2, 1), soil], [(surf - sd + rock) / 2, sub], [(rock + floor_z) / 2, stone]]:
				var z: int = probe[0]
				if z >= surf or z <= floor_z:
					continue
				var t: int = g.tiles[base + z] - 1
				if t == Constants.T_AIR or t == Constants.T_WATER or ores.has(t) or OreConfig.is_ore_gem(t):
					continue
				samples += 1
				var want: Dictionary = probe[1]
				# The rock line has an 8-tile dithered dirt/stone band (14a): the
				# subsoil probe may land in it and see the stone mix.
				if want.has(t) or pockets.has(t) or skin.has(t) or (want == sub and stone.has(t)) \
						or (want == stone and _from_pocket_rocks(t)):
					band_ok += 1
		var share := float(top_ok) / float(maxi(cols, 1))
		if cols > 20 and share < 0.95:
			top_bad.append("%s %.0f%%" % [e["id"], share * 100.0])
		var bshare := float(band_ok) / float(maxi(samples, 1))
		if samples > 30 and bshare < 0.95:
			band_bad.append("%s %.0f%%" % [e["id"], bshare * 100.0])
	_check("B12", "biome_strata", top_bad.is_empty(),
		"the surface tile of >= 95%% of each biome's (open, uncarved) columns is in its top set (low: %s)" % str(top_bad))
	_check("B13", "biome_strata", band_bad.is_empty(),
		"soil / subsoil / stone bands hold their biome's mix in >= 95%% of solid samples (low: %s)" % str(band_bad))


func _from_pocket_rocks(t: int) -> bool:
	return t == Constants.T_LIMESTONE or t == Constants.T_GRANITE or t == Constants.T_SLATE or t == Constants.T_MARBLE


func _set_of(mix: Variant) -> Dictionary:
	var out := {}
	for m: Variant in (mix as Array):
		var t := BiomeData.tile(str((m as Array)[0]))
		if t >= 0:
			out[t] = true
	return out


func _wall_checks(g: WorldGrid) -> void:
	# In the middle of each special span, the soil band carries the biome's soil
	# wall and the stone band its stone wall (where a wall is present at all).
	var bad: Array[String] = []
	var checked := 0
	for s: Array in g.plans["biome_layout"]["spans"]:
		var e := BiomeData.by_num(int(s[0]))
		var w: Dictionary = e.get("walls", {})
		var soil_w := BiomeData.tile(str(w.get("soil", "")))
		var stone_w := BiomeData.tile(str(w.get("stone", "")))
		for x in range(int(s[1]) + 60, int(s[2]) - 60, 37):
			var cx := g.col(x)
			var surf: int = g.surface[cx]
			var rock: int = g.rock_line[cx]
			var floor_z: int = g.layer_lines[0][cx]
			var a := g.get_wall(x, (surf - WorldGenConfig.WALL_TOP_GAP + rock) / 2)
			var b := g.get_wall(x, (rock + floor_z) / 2)
			if a != Constants.WALL_NONE:
				checked += 1
				if a != soil_w:
					bad.append("%s soil %s" % [e["id"], Constants.tile_name(a)])
			if b != Constants.WALL_NONE:
				checked += 1
				if b != stone_w:
					bad.append("%s stone %s" % [e["id"], Constants.tile_name(b)])
	_check("B14", "biome_walls", checked > 50 and bad.is_empty(),
		"%d topsoil walls follow their surface biome (soil wall / stone wall) (bad: %s)" % [checked, str(bad.slice(0, 3))])


func _sky_checks(g: WorldGrid) -> void:
	var e := BiomeData.by_id("sky_islands")
	var sky: Dictionary = e["sky"]
	var plan: Dictionary = g.plans.get("sky_islands", {})
	var isl: Array = plan.get("islands", [])
	var want := BiomeData.count_for(e, g.size_name)
	var bad: Array[String] = []
	var ocean := BiomeData.num_of("ocean")
	for i in isl.size():
		var a: Array = isl[i]
		var x := int(a[0])
		var half := int(a[1])
		var top := int(a[2])
		if top < int(sky["z"][0]) or top > int(sky["z"][1]):
			bad.append("island %d top %d" % [i, top])
		for xx in range(x - half, x + half + 1):
			if int(g.biome[g.col(xx)]) == ocean:
				bad.append("island %d over the ocean" % i)
				break
			if top - int(a[3]) - 3 < g.surface_at(xx) + WorldGenConfig.SKY_ISLAND_CLEARANCE - int(a[3]):
				bad.append("island %d too close to the ground" % i)
				break
		for j in range(i + 1, isl.size()):
			var b: Array = isl[j]
			if absi(int(b[0]) - x) < int(b[1]) + half + int(sky["min_gap"]):
				bad.append("islands %d/%d closer than %d" % [i, j, int(sky["min_gap"])])
		if g.get_tile(x, top) == Constants.T_AIR and g.get_tile(x, top - 1) == Constants.T_AIR:
			bad.append("island %d not stamped" % i)
	_check("B15", "sky_islands", isl.size() == want and bad.is_empty(),
		"%d sky islands (want %d), tops in %s, over land, >= %d apart, clear of the ground (bad: %s)" % [
			isl.size(), want, str(sky["z"]), int(sky["min_gap"]), str(bad.slice(0, 3))])

	var space := BiomeData.by_id("space")
	var z_min := int((space["sky"] as Dictionary)["z_min"])
	var shards := 0
	for sh: Array in plan.get("shards", []):
		if int(sh[1]) >= z_min:
			shards += 1
	var cells_ok := g.biome_at(0, z_min + 20) == int(space["num"]) and g.biome_at(g.min_x + 10, g.height - 2) == int(space["num"])
	_check("B16", "sky_islands", shards == (plan.get("shards", []) as Array).size() and shards > 0 and cells_ok,
		"%d skystone shards, all above Z %d; every cell above it is Space" % [shards, z_min])


func _api_checks(g: WorldGrid) -> void:
	var w := WorldData.new(SEED, "small", g)
	var bad: Array[String] = []
	for s: Array in g.plans["biome_layout"]["spans"]:
		var x := (int(s[1]) + int(s[2])) / 2
		var surf := w.get_surface_z(x, 0)
		if w.biome_at(x, surf) != int(s[0]) or w.biome_at(x, surf + 3) != int(s[0]):
			bad.append("%d at x %d" % [w.biome_at(x, surf), x])
		if w.biome_id_at(x, surf) != BiomeData.id_of(int(s[0])):
			bad.append("id at %d" % x)
	var t0 := Time.get_ticks_usec()
	var sink := 0
	for i in 100000:
		sink += w.biome_at((i * 37) % 9000 - 4500, 3600)
	var us := float(Time.get_ticks_usec() - t0) / 100000.0
	_check("B17", "biome_grid", bad.is_empty() and us < 5.0,
		"WorldData.biome_at / biome_id_at answer each span's biome on its surface, %.2f us a call (bad: %s)" % [us, str(bad.slice(0, 3))])

	# Border wobble: >= 10 distinct border x over 200 z for every surface border.
	var wob: PackedInt32Array = g.plans["biome_layout"]["wobble"]
	var distinct := {}
	for z in range(WorldGenConfig.SEA_LEVEL - 200, WorldGenConfig.SEA_LEVEL):
		distinct[wob[z]] = true
	var cell_borders := _grid_border_xs(g)
	_check("B18", "biome_grid", distinct.size() >= 10 and cell_borders >= 4,
		"borders are never straight: %d distinct x shifts over 200 z (>= 10); in the 4-tile grid the first border sits at %d cell columns (>= 4)" % [distinct.size(), cell_borders])


# Distinct x of the first surface border in the biome grid, across topsoil rows.
func _grid_border_xs(g: WorldGrid) -> int:
	var spans: Array = g.plans["biome_layout"]["spans"]
	var xb := int(spans[1][2])
	var seen := {}
	var cell := WorldGenConfig.BIOME_CELL
	for z in range(WorldGenConfig.SEA_LEVEL - 110, WorldGenConfig.SEA_LEVEL - 10, cell):
		var prev := g.biome_at(xb - 60, z)
		for x in range(xb - 60, xb + 61, cell):
			var n := g.biome_at(x, z)
			if n != prev:
				seen[x] = true
				break
	return seen.size()


# ===========================================================
#	14d: roots, regions, pockets, set pieces, rifts (task 17 adds them)
# ===========================================================

func _underground_checks(g: WorldGrid) -> void:
	_root_checks(g)
	_pocket_checks(g)
	_set_piece_checks(g)
	_rift_checks(g)
	_ore_checks(g)


func _root_checks(g: WorldGrid) -> void:
	var plan: Dictionary = g.plans.get("biome_roots", {})
	var missing: Array[String] = []
	var shallow: Array[String] = []
	var thin: Array[String] = []
	var ores := {}
	for t: int in OreConfig.never_replace_set():
		ores[t] = true
	for s: Array in (g.plans["biome_layout"] as Dictionary)["spans"]:
		var e := BiomeData.by_num(int(s[0]))
		var rid := str(e.get("root", ""))
		if rid.is_empty() or rid == "rootways":
			continue
		var re := BiomeData.by_id(rid)
		var rd: Dictionary = re["root"]
		var num := int(re["num"])
		var mid := (int(s[1]) + int(s[2])) / 2
		if str(rd["shape"]) == "shore":
			mid = (int(s[2]) - (int(s[2]) - int(s[1])) / 4) if int(s[1]) <= g.min_x else (int(s[1]) + (int(s[2]) - int(s[1])) / 4)
		var deepest_z := 1 << 30
		var found := false
		for x in range(mid - 8, mid + 9, 4):
			for z in range(8, g.surface_at(x), 4):
				if g.biome_at(x, z) == num:
					found = true
					deepest_z = mini(deepest_z, z)
		if not found:
			missing.append("%s under %s at %d" % [rid, e["id"], mid])
			continue
		var want := float(rd["bottom"])
		if str(rd["shape"]) == "ellipse":
			want = float(rd["center_depth"]) + float(rd["height"]) * 0.5
		var got := float(WorldGenConfig.SEA_LEVEL - deepest_z)
		if got < want * 0.9:
			shallow.append("%s %d < %d" % [rid, int(got), int(want)])
		# Signature blocks: share of root-mix tiles among the solid, non-ore
		# tiles of root cells above the taper (and under the topsoil floor).
		var mix := _set_of(rd["blocks"])
		var solid := 0
		var sig := 0
		for x2 in range(mid - 40, mid + 41, 3):
			if not g.in_x(x2):
				continue
			var floor_z: int = g.layer_lines[0][g.col(x2)]
			for z2 in range(maxi(WorldGenConfig.SEA_LEVEL - int(rd["bottom"]), 8), floor_z, 3):
				if g.biome_at(x2, z2) != num:
					continue
				var t := g.get_tile(x2, z2)
				if t == Constants.T_AIR or t == Constants.T_WATER or ores.has(t) or OreConfig.is_ore_gem(t):
					continue
				solid += 1
				if mix.has(t):
					sig += 1
		if solid > 50 and float(sig) / float(solid) < 0.60:
			thin.append("%s %.0f%%" % [rid, 100.0 * float(sig) / float(solid)])
	_check("B21", "biome_roots", missing.is_empty() and shallow.is_empty() and thin.is_empty() and not plan.is_empty(),
		"every surface biome but Verdant has its root, reaching its bottom (+-10%%), >= 60%% signature blocks (missing %s, shallow %s, thin %s)" % [
			str(missing.slice(0, 2)), str(shallow.slice(0, 2)), str(thin.slice(0, 2))])
	# Tunnels in root biomes stay walkable (B5 in the design: main passages >= 3 tall).
	var runs := 0
	var tall := 0
	for s2: Array in (g.plans["biome_layout"] as Dictionary)["spans"]:
		var rid2 := str(BiomeData.by_num(int(s2[0])).get("root", ""))
		if rid2.is_empty() or rid2 == "rootways":
			continue
		var num2 := BiomeData.num_of(rid2)
		for x3 in range(int(s2[1]), int(s2[2]) + 1, 5):
			var z3 := 8
			var top := g.surface_at(x3) - WorldGenConfig.CAVE_COVER_MIN
			while z3 < top:
				if g.get_tile(x3, z3) == Constants.T_AIR and g.biome_at(x3, z3) == num2 and (g.meta[g.idx(x3, z3)] & WorldGrid.META_CAVE_MASK) == Constants.CAVE_TUNNEL:
					var z4 := z3
					while z4 < top and g.get_tile(x3, z4) == Constants.T_AIR:
						z4 += 1
					runs += 1
					if z4 - z3 >= WorldGenConfig.CAVE_MIN_TUNNEL_HEIGHT:
						tall += 1
					z3 = z4
				z3 += 1
	_check("B22", "biome_roots", runs > 100 and float(tall) / float(runs) >= 0.97,
		"tunnels inside root biomes stand >= %d tall in %.1f%% of %d column crossings (>= 97%%)" % [
			WorldGenConfig.CAVE_MIN_TUNNEL_HEIGHT, 100.0 * float(tall) / float(maxi(runs, 1)), runs])


func _region_checks(g: WorldGrid) -> void:
	var plan: Dictionary = g.plans.get("underground_regions", {})
	var bands: Array = plan.get("bands", [])
	var bad: Array[String] = []
	var share_bad: Array[String] = []
	var scale := BiomeData.width_scale(g.width)
	for band: Dictionary in bands:
		var spans: Array = band["spans"]
		var layer_name := WorldGenConfig.LAYER_NAMES[int(band["layer"])]
		var kinds := {}
		var default_w := 0
		for i in spans.size():
			var s: Array = spans[i]
			var e := BiomeData.by_num(int(s[0]))
			kinds[int(s[0])] = true
			if i > 0 and int(spans[i - 1][0]) == int(s[0]):
				bad.append("%s twice in a row" % e["id"])
			if int(s[1]) != (g.min_x if i == 0 else int(spans[i - 1][2]) + 1):
				bad.append("gap before %s" % e["id"])
			if bool((e["region"] as Dictionary)["default"]):
				default_w += int(s[2]) - int(s[1]) + 1
			var w := int(s[2]) - int(s[1]) + 1
			var wr: Array = (e["region"] as Dictionary)["width"]
			if i < spans.size() - 1 and (w < roundi(float(wr[0]) * scale) or w > roundi(float(wr[1]) * scale)):
				bad.append("%s width %d" % [e["id"], w])
		var all_kinds := 0
		for e2: Dictionary in BiomeData.of_kind("region"):
			if str((e2["region"] as Dictionary)["layer"]) == layer_name:
				all_kinds += 1
		if kinds.size() != all_kinds:
			bad.append("%s %s has %d of %d kinds" % [layer_name, "lower" if bool(band["lower"]) else "upper", kinds.size(), all_kinds])
		var share := float(default_w) / float(g.width)
		if share < 0.25 or share > 0.60:
			share_bad.append("%s %.0f%%" % [layer_name, share * 100.0])
	# No unpainted cell anywhere under the surface.
	var none_cells := 0
	for ccx in range(0, g.cell_w, 3):
		var cx := mini(ccx * WorldGenConfig.BIOME_CELL, g.width - 1)
		for ccz in range(1, int(g.surface[cx]) / WorldGenConfig.BIOME_CELL):
			if g.biome_cells[ccx * g.cell_h + ccz] == WorldGenConfig.BIOME_NONE:
				none_cells += 1
	_check("B23", "underground_regions", bands.size() == 10 and bad.is_empty() and none_cells == 0,
		"10 bands fully covered (%d unpainted cells), every region kind in every band on Medium, widths in range, no kind twice in a row (bad: %s)" % [
			none_cells, str(bad.slice(0, 3))])
	_check("B24", "underground_regions", share_bad.is_empty(),
		"each band's default region covers 25-60%% of the width (out: %s)" % str(share_bad))


func _pocket_checks(g: WorldGrid) -> void:
	var pockets: Array = (g.plans.get("layer_pockets", {}) as Dictionary).get("pockets", [])
	var bad: Array[String] = []
	var per_kind := {}
	for i in pockets.size():
		var p: Array = pockets[i]
		per_kind[int(p[0])] = int(per_kind.get(int(p[0]), 0)) + 1
		var pk: Dictionary = BiomeData.by_num(int(p[0]))["pocket"]
		for j in range(i + 1, pockets.size()):
			var q: Array = pockets[j]
			var same_layer := str((BiomeData.by_num(int(q[0]))["pocket"] as Dictionary)["layer"]) == str(pk["layer"])
			if same_layer and absi(int(q[1]) - int(p[1])) < int(pk["min_gap"]) + int(p[3]) + int(q[3]) \
					and absi(int(q[2]) - int(p[2])) < int(p[4]) + int(q[4]):
				bad.append("pockets %d/%d too close" % [i, j])
		if g.biome_at(int(p[1]), int(p[2])) != int(p[0]):
			bad.append("pocket %d centre painted over" % i)
		if WorldGenConfig.LAYER_NAMES[g.layer_at(int(p[1]), int(p[2]))] != str(pk["layer"]):
			bad.append("pocket %d outside its layer" % i)
	var kinds_ok := per_kind.size() == BiomeData.of_kind("pocket").size()
	_check("B25", "layer_pockets", kinds_ok and bad.is_empty(),
		"%d pockets, every kind present (%d of 8), apart from each other in their layer, never painted over (bad: %s)" % [
			pockets.size(), per_kind.size(), str(bad.slice(0, 3))])


func _set_piece_checks(g: WorldGrid) -> void:
	var plan: Dictionary = g.plans.get("set_pieces", {})
	var rects: Array = plan.get("rects", [])
	var wells: Array = plan.get("wells", [])
	var bad: Array[String] = []
	var seen := {}
	for i in rects.size():
		var r: Array = rects[i]
		if seen.has(int(r[0])):
			bad.append("%s twice" % BiomeData.id_of(int(r[0])))
		seen[int(r[0])] = true
		var cx := (int(r[1]) + int(r[3])) / 2
		var cz := (int(r[2]) + int(r[4])) / 2
		if g.biome_at(cx, cz) != int(r[0]):
			bad.append("%s centre" % BiomeData.id_of(int(r[0])))
		for j in range(i + 1, rects.size()):
			var q: Array = rects[j]
			if int(r[1]) <= int(q[3]) and int(q[1]) <= int(r[3]) and int(r[2]) <= int(q[4]) and int(q[2]) <= int(r[4]):
				bad.append("%s overlaps %s" % [BiomeData.id_of(int(r[0])), BiomeData.id_of(int(q[0]))])
		# The host region stands right beside it (unless a root or rift does).
		var hosts: Array = (BiomeData.by_num(int(r[0]))["set_piece"] as Dictionary).get("host", [])
		if not hosts.is_empty():
			var beside := g.biome_at(int(r[1]) - 20, cz)
			var kind := str(BiomeData.by_num(beside).get("kind", ""))
			if beside != BiomeData.num_of(str(hosts[0])) and kind == "region":
				bad.append("%s beside %s" % [BiomeData.id_of(int(r[0])), BiomeData.id_of(beside)])
	_check("B26", "set_pieces", rects.size() == 10 and wells.size() == WorldGenConfig.WELL_COUNT and bad.is_empty(),
		"10 boss set pieces + %d Wells, once each, no overlaps, each inside its host region (bad: %s)" % [wells.size(), str(bad.slice(0, 3))])


func _rift_checks(g: WorldGrid) -> void:
	if not _passes.has("hum_rifts"):
		_check("B27", "hum_rifts", false, "Hum Rifts from a Well's bottom down to The Mouth")
		return
	var e := BiomeData.by_id("hum_rifts")
	var rifts: Array = (g.plans.get("hum_rifts", {}) as Dictionary).get("rifts", [])
	var wells: Array = (g.plans.get("cave_plan", {}) as Dictionary).get("wells", [])
	var bad: Array[String] = []
	var rift_script := load("res://scripts/world/gen/passes/p13b_hum_rifts.gd")
	for rf: Array in rifts:
		var w: Array = wells[int(rf[0])]
		if int(rf[1]) != int(w[0]):
			bad.append("rift not under its well")
		var n: FastNoiseLite = rift_script.rift_noise(rf)
		var prev: int = rift_script.rift_x(rf, int(rf[2]), n)
		if absi(prev - int(w[0])) > 2:
			bad.append("rift top off the well")
		for z in range(int(rf[2]) - 1, int(rf[3]) - 1, -1):
			var xz: int = rift_script.rift_x(rf, z, n)
			if absi(xz - prev) > int(rf[4]):
				bad.append("gap at z %d" % z)
				break
			prev = xz
		if g.layer_at(prev, int(rf[3])) < WorldGenConfig.LAYER_ASH:
			bad.append("rift ends above the Mouth")
	_check("B27", "hum_rifts", rifts.size() == BiomeData.count_for(e, g.size_name) and bad.is_empty(),
		"%d Hum Rifts (want %d), each from a Well's bottom down to The Mouth, continuous (bad: %s)" % [
			rifts.size(), BiomeData.count_for(e, g.size_name), str(bad.slice(0, 3))])


func _ore_checks(g: WorldGrid) -> void:
	# Conversion never replaces an ore: every placed ore cell is still that ore,
	# its exposed form, or air/water (a cave carved it later).
	var lay := g.ore_layout
	var converted := 0
	var checked := 0
	var i := 0
	while i + 2 < lay.size():
		var t := g.get_tile(lay[i], lay[i + 1])
		var ore := lay[i + 2]
		checked += 1
		if t != ore and t != Constants.exposed_variant(ore) and t != Constants.T_AIR and t != Constants.T_WATER:
			converted += 1
		i += 3 * 7
	_check("B28", "biome_convert", checked > 500 and converted == 0,
		"biome conversion leaves every ore alone (%d of %d sampled ore cells changed)" % [converted, checked])


# ===========================================================
#	B19-B20: time budget and the debug map
# ===========================================================

func _bias_checks(g: WorldGrid) -> void:
	# Old Mines carry coal + iron x2 against the Stoneworks default.
	var per := {}
	var area := {}
	for ccx in range(0, g.cell_w, 2):
		for ccz in range(0, g.cell_h, 2):
			var n := int(g.biome_cells[ccx * g.cell_h + ccz])
			area[n] = int(area.get(n, 0)) + 1
	var lay := g.ore_layout
	var coal := Constants.T_COAL
	var iron := Constants.T_IRON
	var i := 0
	while i + 2 < lay.size():
		var t := lay[i + 2]
		if t == coal or t == iron:
			var n2 := g.biome_at(lay[i], lay[i + 1])
			per[n2] = int(per.get(n2, 0)) + 1
		i += 3
	var mines := BiomeData.num_of("old_mines")
	var works := BiomeData.num_of("stoneworks")
	var dm := float(per.get(mines, 0)) / float(maxi(int(area.get(mines, 0)), 1))
	var dw := float(per.get(works, 0)) / float(maxi(int(area.get(works, 0)), 1))
	_check("B29", "ore_bias", dw > 0.0 and dm / dw >= 1.4,
		"ore_bias reaches the ore planner: coal + iron per cell in Old Mines is %.2fx Stoneworks (>= 1.4)" % (dm / maxf(dw, 0.0001)))


func _arena_checks() -> void:
	# Biomes never overwrite a boss arena or a Well: the tiles inside every set
	# piece rectangle are the same with biome_convert on and off.
	var on := WorldGenerator.new()
	on.disabled = {"walls": true}
	var g := on.generate(SEED, "test")
	var off := WorldGenerator.new()
	off.disabled = {"walls": true, "biome_convert": true}
	var h := off.generate(SEED, "test")
	var diff := 0
	var cells := 0
	var plan: Dictionary = g.plans.get("set_pieces", {})
	var rects: Array = []
	for r: Array in plan.get("rects", []):
		rects.append([int(r[1]), int(r[2]), int(r[3]), int(r[4])])
	for w: Array in plan.get("wells", []):
		rects.append(w)
	for r2: Array in rects:
		for x in range(int(r2[0]), int(r2[2]) + 1, 2):
			for z in range(int(r2[1]), int(r2[3]) + 1, 2):
				if not g.in_bounds(x, z):
					continue
				# Cells another set piece or rift owns are what this check is about;
				# a halo cell of the host region may convert, the rectangle may not.
				var kind := str(BiomeData.by_num(g.biome_at(x, z)).get("kind", ""))
				if kind != "set_piece" or BiomeData.id_of(g.biome_at(x, z)) == "hum_rifts":
					continue
				cells += 1
				if g.get_tile(x, z) != h.get_tile(x, z):
					diff += 1
	_check("B30", "set_pieces", cells > 1000 and diff == 0,
		"biome_convert leaves every set piece (arenas, Wells) tile for tile alone: %d of %d cells differ" % [diff, cells])


func _budget_and_map(g: WorldGrid) -> void:
	_region_checks(g)
	_bias_checks(g)
	_arena_checks()
	var total := 0
	var parts: Array[String] = []
	for p: String in BIOME_PASSES:
		if g.pass_times_ms.has(p):
			total += int(g.pass_times_ms[p])
			parts.append("%s %d" % [p, int(g.pass_times_ms[p])])
	_check("B19", "biome_layout", total < BUDGET_MS,
		"biome passes on Medium take %d ms (< %d): %s" % [total, BUDGET_MS, ", ".join(parts)])

	var img: Image = BIOME_MAP.render(g)
	var dir := "res://.test_logs"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := dir.path_join("biomes_vael_medium.png")
	var err := img.save_png(path)
	_check("B20", "biome_grid", err == OK and img.get_width() == g.cell_w and img.get_height() == g.cell_h,
		"debug map written: %s (%d x %d, 1 px = one 4 x 4 cell)" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])


func _bytes_hash(b: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if not b.is_empty():
		ctx.update(b)
	return ctx.finish().hex_encode()


func _check(id: String, needs_pass: String, ok: bool, label: String) -> void:
	if not _passes.has(needs_pass):
		_skip += 1
		print("  SKIP %-4s %s (needs pass %s)" % [id, label, needs_pass])
		return
	if ok:
		_pass += 1
		print("  ok   %-4s %s" % [id, label])
	else:
		_fail += 1
		print("  FAIL %-4s %s" % [id, label])
```

## STEP 2 — Register it

`cline_tasks/tools/run_tests.sh` is not in this snapshot. Use `cline_tasks_biomes/run_tests_biomes.sh` (it lists `biome_probe` with minimum 30 for the finished pack; mid-pack, set `BIOME_MIN` to the number in the table above, e.g. `BIOME_MIN=13 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe`). If your machine has `cline_tasks/tools/run_tests.sh`, add `biome_probe` there too.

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
godot --headless -s res://tests/biome_probe.gd
```
After phase 1: `PASS=13 FAIL=0`, `SKIP=17`. B19 prints every biome pass's time on Medium.

## COMMIT

```
Biomes 14c-08: tests/biome_probe.gd (B1-B30, SKIP until each pass lands)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
