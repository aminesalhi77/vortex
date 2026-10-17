# Task 14c-02 — Heights by biome (extends `p02_heightmap`)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 2 of 14c.** **Needs:** tasks 09, 04, 01 (pass `biome_layout` registered before `heightmap`), 06, 07, 08.
**One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §2.1 (terrain shapes) and §2.3 rule 7 (120-tile height blends). This task **extends** the existing pass `heightmap` (`scripts/world/gen/passes/p02_heightmap.gd`). The pass name stays `heightmap` (it is the pass's seed; renaming it would reshuffle every world).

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

### What changes
- When `grid.plans["biome_layout"]` exists, each column's height comes from its surface biome's `terrain` in `data/biomes.json`:

| Biome | shape | base | amp | period | Result |
|---|---|---|---|---|---|
| verdant | hills | 0 | 18 | 320 | rolling hills |
| wildwood | hills | 0 | 22 | 220 | steeper hills |
| dunes | dunes | 0 | 14 | 160 | long low dunes (|noise| profile) |
| frostreach | hills | +8 | 17 | 140 | sharp hills, **kept within ±25** |
| mirefen | flat | −2 | 4 | 90 | flat, half the columns just under sea level (ponds, task 03) |
| crag | ridged | +60 | 110 | 180 | massifs with 2–3 broad ridges, up to +170 (`SURFACE_MAX`) |
| ocean | coast | −44 | 0 | — | slopes from the beach to a −44 sea floor |

- Two neighbouring biomes blend over `BIOME_HEIGHT_BLEND` (120) columns (smoothstep), so a Crag rises out of the hills.
- 14a's random **mountains are replaced by the Crags**; 14a's **valleys stay, but only where they fit wholly inside a Verdant span** (`BIOME_VALLEY_HOST`).
- The spawn flat (x −6..+6, 40-tile ease) is unchanged.
- With `biome_layout` switched off (e.g. a test disabling it) the pass is exactly the 14a heightmap.

### Why the numbers differ from the design (the real tree wins)
| Design | Here | Reason |
|---|---|---|
| Frostreach base +25, amp 30 | base +8, amp 17 | `worldgen_probe` **W4** holds every column that is not a recorded "feature" within ±`HILL_AMPLITUDE` (25), and the feature share ≤ 20%. Frostreach would push the share past 20%. |
| Ocean floor −70 | −44 | **W3** holds every surface inside `SURFACE_MIN` (3555 = −45). Lowering `SURFACE_MIN` would also move `Constants.BG_FADE_TOP_Z` (the cave backdrop fade). |
| — | Crag and Coast spans are recorded in `plans["heightmap"]["features"]` | W4 counts only non-feature columns as hills. Each feature covers exactly the columns (blend included) whose height leaves ±25, so the share stays small: 14.6–16.4% on Small over 4 seeds (limit 20%). |

Measured (Small): mean surface 3600.3–3601.0 (W3 limit 3600 ± 10); every non-feature column inside ±25 (W4 needs ≥ 99%); Crags rise to +131…+158.

### A latent probe bug this exposes (W29c)
Since fix "task 44c review B1", each Well post stands on **its own** column's surface (`p19_wells.gd`), but `worldgen_probe` W29c still reads the post at the **well centre's** surface. On 14a's gentle hills the two were equal. A Well on a Crag slope (seed 20260227 Small puts one at x −3470) makes them differ by several tiles and W29c reports 8 of 9. STEP 3 makes W29c read the post where p19 put it. No threshold changes.

---

## STEP 0 — INVESTIGATE

```bash
sed -n 1,40p scripts/world/gen/passes/p02_heightmap.gd
grep -n "W3\|W4\|W29c" tests/worldgen_probe.gd | head
grep -n "var posts" tests/worldgen_probe.gd
grep -n "BIOME_HEIGHT_BLEND\|BIOME_FEATURE_SHAPES\|BIOME_VALLEY_HOST" scripts/world/gen/worldgen_config.gd
grep -n "p06_biome_layout\|p02_heightmap" scripts/world/gen/world_generator.gd
```
Expected: the 14a heightmap (hills, `_add_features` for mountains and valleys, spawn flat); W29c's post line reads `surf + 1` of the well centre; the three config knobs exist (task 09); `p06_biome_layout` is listed before `p02_heightmap`.

---

## STEP 1 — Extend `p02_heightmap.gd`

Apply this diff (tested). It: adds the biome path to `run()`, a `only_biome` filter to `_add_features` (valleys inside Verdant only), `_all_biome()`, `_biome_heights()` and `_shape()`, and marks the plan `"biomes": true` (biome_probe uses it to switch on its height checks).

```diff
--- a/scripts/world/gen/passes/p02_heightmap.gd
+++ b/scripts/world/gen/passes/p02_heightmap.gd
@@ -4,6 +4,16 @@
 # Surface Z per column: rolling hills (+-25), rare mountains (up to +170) and
 # valleys (down to -45), and a flat 13-tile spawn at x = 0 that eases into the
 # hills. 1D noise, sampled once per column.
+#
+# Task 14c: when biome_layout has run, each column's height comes from its
+# surface biome's terrain shape in data/biomes.json ("hills", "flat", "dunes",
+# "ridged" = Greyspire Crags, "coast" = the sea floor), and two neighbouring
+# biomes blend over BIOME_HEIGHT_BLEND columns, so a Crag rises out of the hills
+# instead of standing like a wall. The Crags replace 14a's random mountains;
+# valleys stay, but only wholly inside a Verdant span. Crag and Coast spans are
+# recorded in plan.features exactly like 14a's mountains, because W4 holds every
+# other column within +-HILL_AMPLITUDE. With biome_layout switched off this pass
+# is exactly the 14a heightmap.
 
 
 
@@ -25,8 +35,13 @@
 		height[cx] = h * WorldGenConfig.HILL_AMPLITUDE
 
 	var features: Array = []
-	_add_features(grid, height, crags, true, features)
-	_add_features(grid, height, crags, false, features)
+	var layout: Dictionary = grid.plans.get("biome_layout", {})
+	if layout.is_empty():
+		_add_features(grid, height, crags, true, features)
+		_add_features(grid, height, crags, false, features)
+	else:
+		_biome_heights(grid, height, hills, bumps, crags, layout["spans"], features)
+		_add_features(grid, height, crags, false, features, BiomeData.num_of(WorldGenConfig.BIOME_VALLEY_HOST))
 
 	# Flat spawn: x -6..+6 share the height at x = 0, then ease back into the
 	# hills over SPAWN_BLEND tiles on each side.
@@ -44,12 +59,13 @@
 		grid.surface[cx] = clampi(WorldGenConfig.SEA_LEVEL + roundi(height[cx]), WorldGenConfig.SURFACE_MIN, WorldGenConfig.SURFACE_MAX)
 
 	# features: [centre x, half width, height (+ mountain / - valley)]
-	grid.plans["heightmap"] = {"flat_z": WorldGenConfig.SEA_LEVEL + int(flat), "features": features}
+	# "biomes": true marks a heightmap shaped by surface biome (task 14c).
+	grid.plans["heightmap"] = {"flat_z": WorldGenConfig.SEA_LEVEL + int(flat), "features": features, "biomes": not layout.is_empty()}
 
 
 # Mountains (up) or valleys (down). Feature i uses its own sub-seed, so the
 # count can change without moving the others. Kept away from spawn.
-func _add_features(grid: WorldGrid, height: PackedFloat32Array, crags: FastNoiseLite, mountains: bool, features: Array) -> void:
+func _add_features(grid: WorldGrid, height: PackedFloat32Array, crags: FastNoiseLite, mountains: bool, features: Array, only_biome: int = -1) -> void:
 	var per_1000: float = WorldGenConfig.MOUNTAINS_PER_1000 if mountains else WorldGenConfig.VALLEYS_PER_1000
 	var count := roundi(float(grid.width) / 1000.0 * per_1000)
 	var salt := 100 if mountains else 200
@@ -71,7 +87,8 @@
 		var placed := false
 		for attempt in 8:
 			cx_feat = r.randi_range(lo, hi)
-			if absi(cx_feat) - half > WorldGenConfig.SPAWN_FEATURE_GUARD:
+			if absi(cx_feat) - half > WorldGenConfig.SPAWN_FEATURE_GUARD \
+					and (only_biome < 0 or _all_biome(grid, cx_feat - half, cx_feat + half, only_biome)):
 				placed = true
 				break
 		if not placed:
@@ -86,3 +103,91 @@
 				# Crags only near the top, so slopes stay walkable.
 				shape += crags.get_noise_1d(float(x)) * 10.0 * bump * bump
 			height[x + grid.half_width] += shape
+
+
+# True when every column in [x0, x1] has surface biome `num` (task 14c: valleys
+# only inside Verdant).
+static func _all_biome(grid: WorldGrid, x0: int, x1: int, num: int) -> bool:
+	for x in range(x0, x1 + 1):
+		if not grid.in_x(x) or int(grid.biome[x + grid.half_width]) != num:
+			return false
+	return true
+
+
+# ============================================================
+#	Task 14c: heights from the surface biome
+# ============================================================
+
+func _biome_heights(grid: WorldGrid, height: PackedFloat32Array, hills: FastNoiseLite, bumps: FastNoiseLite,
+		crags: FastNoiseLite, spans: Array, features: Array) -> void:
+	var hb := WorldGenConfig.BIOME_HEIGHT_BLEND / 2
+	for i in spans.size():
+		var s: Array = spans[i]
+		var e := BiomeData.by_num(int(s[0]))
+		for x in range(int(s[1]), int(s[2]) + 1):
+			height[x + grid.half_width] = _shape(e, x, int(s[1]), int(s[2]), grid, hills, bumps, crags)
+	# Blend across every border: left biome's shape eases into the right one's.
+	for i in range(spans.size() - 1):
+		var a: Array = spans[i]
+		var b: Array = spans[i + 1]
+		var ea := BiomeData.by_num(int(a[0]))
+		var eb := BiomeData.by_num(int(b[0]))
+		var xb := int(b[1])
+		for x in range(maxi(xb - hb, grid.min_x), mini(xb + hb, grid.max_x + 1)):
+			var t := smoothstep(float(xb - hb), float(xb + hb), float(x))
+			var ha := _shape(ea, x, int(a[1]), int(a[2]), grid, hills, bumps, crags)
+			var hbv := _shape(eb, x, int(b[1]), int(b[2]), grid, hills, bumps, crags)
+			height[x + grid.half_width] = lerpf(ha, hbv, t)
+	# A Crag or Coast span is recorded as a 14a-style feature [centre x, half
+	# width, height], covering exactly the columns (blend included) whose height
+	# leaves +-HILL_AMPLITUDE. W4 then counts the rest as hills, and the feature
+	# share stays as small as the terrain allows.
+	for s2: Array in spans:
+		var e2 := BiomeData.by_num(int(s2[0]))
+		var ter: Dictionary = e2["terrain"]
+		if not WorldGenConfig.BIOME_FEATURE_SHAPES.has(str(ter["shape"])):
+			continue
+		var lo := 1 << 30
+		var hi := -(1 << 30)
+		for x in range(maxi(int(s2[1]) - hb, grid.min_x), mini(int(s2[2]) + hb, grid.max_x) + 1):
+			if absf(height[x + grid.half_width]) > WorldGenConfig.HILL_AMPLITUDE:
+				lo = mini(lo, x)
+				hi = maxi(hi, x)
+		if hi >= lo:
+			features.append([(lo + hi) / 2, (hi - lo + 1) / 2 + 1, roundi(float(ter["base"]))])
+
+
+# One biome's surface height (tiles above SEA_LEVEL) at column x, for a span
+# x0..x1. Evaluated outside the span too (for the blend); envelope shapes
+# fall to zero at their span's edges.
+func _shape(e: Dictionary, x: int, x0: int, x1: int, grid: WorldGrid,
+		hills: FastNoiseLite, bumps: FastNoiseLite, crags: FastNoiseLite) -> float:
+	var ter: Dictionary = e["terrain"]
+	var shape := str(ter["shape"])
+	var base := float(ter["base"])
+	var amp := float(ter["amp"])
+	var period := maxf(float(ter.get("period", WorldGenConfig.HILL_PERIOD)), 1.0)
+	var k := WorldGenConfig.HILL_PERIOD / period
+	var fx := float(x) * k
+	var n := hills.get_noise_1d(fx) * (1.0 - WorldGenConfig.HILL_DETAIL_SHARE) \
+		+ bumps.get_noise_1d(fx) * WorldGenConfig.HILL_DETAIL_SHARE
+	var amp_cap := WorldGenConfig.HILL_AMPLITUDE
+	match shape:
+		"flat", "hills":
+			return clampf(base + amp * n, -amp_cap, amp_cap)
+		"dunes":
+			return clampf(base + amp * (0.6 - absf(n) * 1.2), -amp_cap, amp_cap)
+		"ridged":
+			var t := clampf(float(x - x0) / float(maxi(x1 - x0, 1)), 0.0, 1.0)
+			var env := pow(sin(PI * t), 0.6)
+			# Two or three broad ridges per massif, not a field of needles.
+			var r := 1.0 - absf(hills.get_noise_1d(fx * 0.55 + 7919.0))
+			r *= r
+			return (base + amp * r) * env + crags.get_noise_1d(float(x)) * 10.0 * env * env
+		"coast":
+			# 0 at the land edge of the span, 1 at the world edge.
+			var w := float(maxi(x1 - x0, 1))
+			var t2 := float(x1 - x) / w if x0 <= grid.min_x else float(x - x0) / w
+			t2 = clampf(t2, 0.0, 1.0)
+			return base * smoothstep(0.0, 0.6, t2) + bumps.get_noise_1d(float(x)) * 2.0
+	return base + amp * n
```

The whole file after the change, for reference:

```gdscript
extends GenPass

# Pass 02 · Phase 1 · heightmap
# Surface Z per column: rolling hills (+-25), rare mountains (up to +170) and
# valleys (down to -45), and a flat 13-tile spawn at x = 0 that eases into the
# hills. 1D noise, sampled once per column.
#
# Task 14c: when biome_layout has run, each column's height comes from its
# surface biome's terrain shape in data/biomes.json ("hills", "flat", "dunes",
# "ridged" = Greyspire Crags, "coast" = the sea floor), and two neighbouring
# biomes blend over BIOME_HEIGHT_BLEND columns, so a Crag rises out of the hills
# instead of standing like a wall. The Crags replace 14a's random mountains;
# valleys stay, but only wholly inside a Verdant span. Crag and Coast spans are
# recorded in plan.features exactly like 14a's mountains, because W4 holds every
# other column within +-HILL_AMPLITUDE. With biome_layout switched off this pass
# is exactly the 14a heightmap.



func _init() -> void:
	super("heightmap", 1)


func run(grid: WorldGrid) -> void:
	var hills := make_noise(1, WorldGenConfig.HILL_PERIOD, 3)
	var bumps := make_noise(2, WorldGenConfig.HILL_DETAIL_PERIOD, 2)
	var crags := make_noise(3, 24.0, 2)

	var height := PackedFloat32Array()
	height.resize(grid.width)
	for cx in grid.width:
		var x := cx - grid.half_width
		var h := hills.get_noise_1d(float(x)) * (1.0 - WorldGenConfig.HILL_DETAIL_SHARE) \
			+ bumps.get_noise_1d(float(x)) * WorldGenConfig.HILL_DETAIL_SHARE
		height[cx] = h * WorldGenConfig.HILL_AMPLITUDE

	var features: Array = []
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty():
		_add_features(grid, height, crags, true, features)
		_add_features(grid, height, crags, false, features)
	else:
		_biome_heights(grid, height, hills, bumps, crags, layout["spans"], features)
		_add_features(grid, height, crags, false, features, BiomeData.num_of(WorldGenConfig.BIOME_VALLEY_HOST))

	# Flat spawn: x -6..+6 share the height at x = 0, then ease back into the
	# hills over SPAWN_BLEND tiles on each side.
	var flat: float = roundf(height[grid.half_width])
	for cx in grid.width:
		var ax := absi(cx - grid.half_width)
		if ax <= WorldGenConfig.SPAWN_FLAT_HALF:
			height[cx] = flat
		elif ax < WorldGenConfig.SPAWN_FLAT_HALF + WorldGenConfig.SPAWN_BLEND:
			var t := float(ax - WorldGenConfig.SPAWN_FLAT_HALF) / float(WorldGenConfig.SPAWN_BLEND)
			t = t * t * (3.0 - 2.0 * t)
			height[cx] = lerpf(flat, height[cx], t)

	for cx in grid.width:
		grid.surface[cx] = clampi(WorldGenConfig.SEA_LEVEL + roundi(height[cx]), WorldGenConfig.SURFACE_MIN, WorldGenConfig.SURFACE_MAX)

	# features: [centre x, half width, height (+ mountain / - valley)]
	# "biomes": true marks a heightmap shaped by surface biome (task 14c).
	grid.plans["heightmap"] = {"flat_z": WorldGenConfig.SEA_LEVEL + int(flat), "features": features, "biomes": not layout.is_empty()}


# Mountains (up) or valleys (down). Feature i uses its own sub-seed, so the
# count can change without moving the others. Kept away from spawn.
func _add_features(grid: WorldGrid, height: PackedFloat32Array, crags: FastNoiseLite, mountains: bool, features: Array, only_biome: int = -1) -> void:
	var per_1000: float = WorldGenConfig.MOUNTAINS_PER_1000 if mountains else WorldGenConfig.VALLEYS_PER_1000
	var count := roundi(float(grid.width) / 1000.0 * per_1000)
	var salt := 100 if mountains else 200
	for i in count:
		var r := RandomNumberGenerator.new()
		r.seed = GenRng.sub_seed(seed, salt + i)
		var w: int
		var amount: float
		if mountains:
			w = r.randi_range(WorldGenConfig.MOUNTAIN_WIDTH_MIN, WorldGenConfig.MOUNTAIN_WIDTH_MAX)
			amount = float(r.randi_range(WorldGenConfig.MOUNTAIN_HEIGHT_MIN, WorldGenConfig.MOUNTAIN_HEIGHT_MAX))
		else:
			w = r.randi_range(WorldGenConfig.VALLEY_WIDTH_MIN, WorldGenConfig.VALLEY_WIDTH_MAX)
			amount = -float(r.randi_range(WorldGenConfig.VALLEY_DEPTH_MIN, WorldGenConfig.VALLEY_DEPTH_MAX))
		var half := w / 2
		var lo := grid.min_x + half + 1
		var hi := grid.max_x - half - 1
		var cx_feat := 0
		var placed := false
		for attempt in 8:
			cx_feat = r.randi_range(lo, hi)
			if absi(cx_feat) - half > WorldGenConfig.SPAWN_FEATURE_GUARD \
					and (only_biome < 0 or _all_biome(grid, cx_feat - half, cx_feat + half, only_biome)):
				placed = true
				break
		if not placed:
			continue
		features.append([cx_feat, half, int(amount)])
		for x in range(cx_feat - half, cx_feat + half + 1):
			var t := float(x - cx_feat) / float(half)
			var bump := (1.0 - t * t)
			bump *= bump
			var shape := amount * bump
			if mountains:
				# Crags only near the top, so slopes stay walkable.
				shape += crags.get_noise_1d(float(x)) * 10.0 * bump * bump
			height[x + grid.half_width] += shape


# True when every column in [x0, x1] has surface biome `num` (task 14c: valleys
# only inside Verdant).
static func _all_biome(grid: WorldGrid, x0: int, x1: int, num: int) -> bool:
	for x in range(x0, x1 + 1):
		if not grid.in_x(x) or int(grid.biome[x + grid.half_width]) != num:
			return false
	return true


# ============================================================
#	Task 14c: heights from the surface biome
# ============================================================

func _biome_heights(grid: WorldGrid, height: PackedFloat32Array, hills: FastNoiseLite, bumps: FastNoiseLite,
		crags: FastNoiseLite, spans: Array, features: Array) -> void:
	var hb := WorldGenConfig.BIOME_HEIGHT_BLEND / 2
	for i in spans.size():
		var s: Array = spans[i]
		var e := BiomeData.by_num(int(s[0]))
		for x in range(int(s[1]), int(s[2]) + 1):
			height[x + grid.half_width] = _shape(e, x, int(s[1]), int(s[2]), grid, hills, bumps, crags)
	# Blend across every border: left biome's shape eases into the right one's.
	for i in range(spans.size() - 1):
		var a: Array = spans[i]
		var b: Array = spans[i + 1]
		var ea := BiomeData.by_num(int(a[0]))
		var eb := BiomeData.by_num(int(b[0]))
		var xb := int(b[1])
		for x in range(maxi(xb - hb, grid.min_x), mini(xb + hb, grid.max_x + 1)):
			var t := smoothstep(float(xb - hb), float(xb + hb), float(x))
			var ha := _shape(ea, x, int(a[1]), int(a[2]), grid, hills, bumps, crags)
			var hbv := _shape(eb, x, int(b[1]), int(b[2]), grid, hills, bumps, crags)
			height[x + grid.half_width] = lerpf(ha, hbv, t)
	# A Crag or Coast span is recorded as a 14a-style feature [centre x, half
	# width, height], covering exactly the columns (blend included) whose height
	# leaves +-HILL_AMPLITUDE. W4 then counts the rest as hills, and the feature
	# share stays as small as the terrain allows.
	for s2: Array in spans:
		var e2 := BiomeData.by_num(int(s2[0]))
		var ter: Dictionary = e2["terrain"]
		if not WorldGenConfig.BIOME_FEATURE_SHAPES.has(str(ter["shape"])):
			continue
		var lo := 1 << 30
		var hi := -(1 << 30)
		for x in range(maxi(int(s2[1]) - hb, grid.min_x), mini(int(s2[2]) + hb, grid.max_x) + 1):
			if absf(height[x + grid.half_width]) > WorldGenConfig.HILL_AMPLITUDE:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= lo:
			features.append([(lo + hi) / 2, (hi - lo + 1) / 2 + 1, roundi(float(ter["base"]))])


# One biome's surface height (tiles above SEA_LEVEL) at column x, for a span
# x0..x1. Evaluated outside the span too (for the blend); envelope shapes
# fall to zero at their span's edges.
func _shape(e: Dictionary, x: int, x0: int, x1: int, grid: WorldGrid,
		hills: FastNoiseLite, bumps: FastNoiseLite, crags: FastNoiseLite) -> float:
	var ter: Dictionary = e["terrain"]
	var shape := str(ter["shape"])
	var base := float(ter["base"])
	var amp := float(ter["amp"])
	var period := maxf(float(ter.get("period", WorldGenConfig.HILL_PERIOD)), 1.0)
	var k := WorldGenConfig.HILL_PERIOD / period
	var fx := float(x) * k
	var n := hills.get_noise_1d(fx) * (1.0 - WorldGenConfig.HILL_DETAIL_SHARE) \
		+ bumps.get_noise_1d(fx) * WorldGenConfig.HILL_DETAIL_SHARE
	var amp_cap := WorldGenConfig.HILL_AMPLITUDE
	match shape:
		"flat", "hills":
			return clampf(base + amp * n, -amp_cap, amp_cap)
		"dunes":
			return clampf(base + amp * (0.6 - absf(n) * 1.2), -amp_cap, amp_cap)
		"ridged":
			var t := clampf(float(x - x0) / float(maxi(x1 - x0, 1)), 0.0, 1.0)
			var env := pow(sin(PI * t), 0.6)
			# Two or three broad ridges per massif, not a field of needles.
			var r := 1.0 - absf(hills.get_noise_1d(fx * 0.55 + 7919.0))
			r *= r
			return (base + amp * r) * env + crags.get_noise_1d(float(x)) * 10.0 * env * env
		"coast":
			# 0 at the land edge of the span, 1 at the world edge.
			var w := float(maxi(x1 - x0, 1))
			var t2 := float(x1 - x) / w if x0 <= grid.min_x else float(x - x0) / w
			t2 = clampf(t2, 0.0, 1.0)
			return base * smoothstep(0.0, 0.6, t2) + bumps.get_noise_1d(float(x)) * 2.0
	return base + amp * n
```

## STEP 2 — Nothing else reads the mountains

`plans["heightmap"]["features"]` is read only by `worldgen_probe` W4 (verified: `grep -rn '"heightmap"' scripts tests`). `p03_layer_lines` thins the dirt on anything above +40 by height, so Crags get thin dirt and stone faces with no change there.

## STEP 3 — Fix W29c's post check (`tests/worldgen_probe.gd`)

Replace

```gdscript
		var posts := g.get_tile(wx - WorldGenConfig.WELL_HALF_WIDTH - 1, surf + 1) == Constants.T_WELL_STONE
```
with
```gdscript
		# Each post stands on ITS OWN column's surface (p19, task 44c review B1);
		# on a Greyspire Crag's slope (task 14c) that is not the centre's surface.
		var post_x := wx - WorldGenConfig.WELL_HALF_WIDTH - 1
		var posts := g.get_tile(post_x, g.surface_at(post_x) + 1) == Constants.T_WELL_STONE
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
BIOME_MIN=14 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh worldgen_probe biome_probe cave_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
```
- `worldgen_probe` **34 / 0**: W3 mean ≈ 3600.6, W4 features ≈ 16% (≤ 20%), W29c 9 of 9.
- `biome_probe`: **B10 ok** ("every column beyond ±25 lies in a heightmap feature; Crags rise to +1xx").
- `.test_logs/tiles_vael_medium_top.png`: Crags are massifs with a few peaks, not needles; borders ease over ~120 columns.

## COMMIT

```
Biomes 14c-02: heights by surface biome; Crags replace random mountains; W29c reads each post where p19 puts it
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
