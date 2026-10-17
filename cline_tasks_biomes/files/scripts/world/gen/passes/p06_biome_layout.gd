extends GenPass

# Pass 06 · Phase 2 · biome_layout  (PLANNER, task 14c)
# Splits the world's columns into surface biome spans and writes grid.biome
# (one byte per column = the biome's num in data/biomes.json) and
# grid.plans["biome_layout"]. Runs BEFORE heightmap ("biome first, terrain
# second"), so it reads config + biomes.json only, never the frame or tiles.
#
# Rules (14_biomes_UPDATED.md section 2.3, widths scaled by world width / 13,000):
#   1. Spawn x = 0 sits in an 800-wide Verdant (x -400..399).
#   2. Frostreach on one side of spawn, Mirefen on the other (side from the seed).
#   3. Neither is the first special biome from spawn when its side has two or
#      more, nor past the third: it is the 2nd or 3rd. Verdant fillers keep both
#      off spawn and off the ocean.
#   4. Never two Crags or two Dunes in a row; Dunes never next to Frostreach.
#   5. A Verdant filler (>= 200 Medium tiles) between spawn and the first
#      special biome, between every two special biomes, and between the last
#      one and the ocean.
#   Oceans are 300 wide at both edges. Rules 6-7 (wobbling borders, 120-tile
#   height blends) belong to the passes that use the spans: heightmap and
#   biome_strata.
#
# Each decision group draws from its own sub-seed (GenRng.sub_seed(seed, k)),
# so changing one count never reshuffles another group.
#
# FUTURE — reserved, NOT implemented in this pack:
#   A later pack adds ONE evil biome per world ("Nuclear" or "Rusted"). It is
#   placed by its own pass that runs after this one and before the roots
#   (biome_grid / biome_roots): at a random world edge, inside the outermost
#   land span next to the ocean, width 500-800 tiles (size-keyed), never
#   adjacent to the spawn Verdant and never adjacent to the other evil biome.
#   It will replace that stretch's biome nums in grid.biome and append its span
#   to plans["biome_layout"]["spans"]. biomes.json already carries the fields
#   it needs on every entry: "spreads", "converts", "weakness".

const G_WIDTHS := 1
const G_SIDES := 2
const G_ORDER_LEFT := 3
const G_ORDER_RIGHT := 4
const G_FILLERS_LEFT := 5
const G_FILLERS_RIGHT := 6


func _init() -> void:
	super("biome_layout", 2)


func _rng(group: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(seed, group)
	return r


func run(grid: WorldGrid) -> void:
	var scale := BiomeData.width_scale(grid.width)
	var size := grid.size_name
	var verdant := BiomeData.num_of("verdant")
	var ocean_e := BiomeData.by_id("ocean")
	var ocean := int(ocean_e["num"])
	var ocean_w: int = int((ocean_e["layout"] as Dictionary)["width"][0])

	# 1. Every special biome this size gets, each with its own width.
	var others: Array = []		# [num, width, id]
	var big: Array = []
	var rw := _rng(G_WIDTHS)
	for e: Dictionary in BiomeData.of_kind("surface"):
		var lay: Dictionary = e["layout"]
		var role := str(lay["role"])
		if role != "special" and role != "big":
			continue
		var wr: Array = lay["width"]
		for i in BiomeData.count_for(e, size):
			var w := rw.randi_range(roundi(float(wr[0]) * scale), roundi(float(wr[1]) * scale))
			var rec: Array = [int(e["num"]), w, str(e["id"])]
			if role == "big":
				big.append(rec)
			else:
				others.append(rec)

	# 2. Sides. Frostreach on a seeded side, Mirefen (and any later "big") on
	# the other. The rest are split between the sides: the first try is
	# widest-first onto the lighter side; later tries are seeded shuffles. The
	# first split whose two orders break no rule wins (a lone Dunes on the
	# Frostreach side, for instance, could only sit next to it).
	var rs := _rng(G_SIDES)
	var frost_side := -1 if rs.randf() < 0.5 else 1
	others.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[1]) != int(b[1]):
			return int(a[1]) > int(b[1])
		return int(a[0]) < int(b[0]))
	var half_land := grid.width / 2 - ocean_w - WorldGenConfig.BIOME_SPAWN_HALF
	var left: Array = []
	var right: Array = []
	var best_bad := 1 << 30
	for attempt in WorldGenConfig.BIOME_LAYOUT_TRIES:
		var l: Array = []
		var r: Array = []
		for b: Array in big:
			var side := frost_side if str(b[2]) == "frostreach" else -frost_side
			(l if side < 0 else r).append(b)
		var pool: Array = others.duplicate()
		if attempt > 0:
			for i in range(pool.size() - 1, 0, -1):
				var j := rs.randi_range(0, i)
				var tmp: Variant = pool[i]
				pool[i] = pool[j]
				pool[j] = tmp
		for o: Array in pool:
			var lw := _sum_width(l)
			var rw2 := _sum_width(r)
			var go_left := lw < rw2 or (lw == rw2 and (attempt + l.size()) % 2 == 0)
			(l if go_left else r).append(o)
		var ol := _order(l, _rng(G_ORDER_LEFT))
		var orr := _order(r, _rng(G_ORDER_RIGHT))
		# A side whose specials cannot fit even at their minimum widths is as
		# bad as a broken rule.
		var bad := _violations(ol) + _violations(orr) \
			+ (1 if not _fits(ol, half_land, scale) else 0) + (1 if not _fits(orr, half_land, scale) else 0)
		if bad < best_bad:
			best_bad = bad
			left = ol
			right = orr
		if bad == 0:
			break

	# 3. Lay the spans out from spawn toward each ocean.
	var half := WorldGenConfig.BIOME_SPAWN_HALF
	var spans: Array = []
	spans.append([ocean, grid.min_x, grid.min_x + ocean_w - 1])
	var left_spans := _lay_side(left, -half - 1, grid.min_x + ocean_w, -1, verdant, scale, _rng(G_FILLERS_LEFT))
	left_spans.reverse()
	spans.append_array(left_spans)
	spans.append([verdant, -half, half - 1])
	spans.append_array(_lay_side(right, half, grid.max_x - ocean_w, 1, verdant, scale, _rng(G_FILLERS_RIGHT)))
	spans.append([ocean, grid.max_x - ocean_w + 1, grid.max_x])
	spans = _merge(spans)

	for s: Array in spans:
		for x in range(int(s[1]), int(s[2]) + 1):
			grid.biome[x + grid.half_width] = int(s[0])
	# Rule 6: borders are never straight. One shift per z, shared by every
	# border (strata and the biome grid both read it): the biome at (x, z) is the
	# column biome at x - wobble[z].
	var wobble := make_noise(1, WorldGenConfig.BIOME_BORDER_PERIOD, 2)
	var wob := PackedInt32Array()
	wob.resize(grid.height)
	for z in grid.height:
		wob[z] = roundi(wobble.get_noise_1d(float(z)) * WorldGenConfig.BIOME_BORDER_WOBBLE)
	grid.plans["biome_layout"] = {"spans": spans, "frost_side": frost_side, "wobble": wob}


# True when a side's specials fit its land at their minimum widths, with a
# minimum Verdant filler before, between and after them.
static func _fits(list: Array, land: int, scale: float) -> bool:
	var need := (list.size() + 1) * roundi(float(WorldGenConfig.BIOME_FILLER_MIN) * scale)
	for s: Array in list:
		var wr: Array = (BiomeData.by_num(int(s[0]))["layout"] as Dictionary)["width"]
		need += roundi(float(wr[0]) * scale)
	return need <= land


static func _sum_width(list: Array) -> int:
	var t := 0
	for s: Array in list:
		t += int(s[1])
	return t


# Order one side's specials (index 0 = next to spawn) so the rules hold. Tries
# deterministic shuffles; if none is clean (tiny worlds), keeps the order with
# the fewest broken rules.
func _order(list: Array, r: RandomNumberGenerator) -> Array:
	if list.size() <= 1:
		return list
	var best: Array = list.duplicate()
	var best_bad := _violations(best)
	var cur: Array = list.duplicate()
	for t in WorldGenConfig.BIOME_LAYOUT_TRIES:
		if best_bad == 0:
			break
		for i in range(cur.size() - 1, 0, -1):
			var j := r.randi_range(0, i)
			var tmp: Variant = cur[i]
			cur[i] = cur[j]
			cur[j] = tmp
		var bad := _violations(cur)
		if bad < best_bad:
			best_bad = bad
			best = cur.duplicate()
	return best


static func _violations(list: Array) -> int:
	var bad := 0
	var n := list.size()
	for i in n:
		var id := str(list[i][2])
		if (id == "frostreach" or id == "mirefen") and n >= 2 and (i == 0 or i > 2):
			bad += 1
		if i + 1 < n:
			var nx := str(list[i + 1][2])
			if id == nx and (id == "crag" or id == "dunes"):
				bad += 1
			if (id == "dunes" and nx == "frostreach") or (id == "frostreach" and nx == "dunes"):
				bad += 1
	return bad


# Spans for one side, from `from_x` (next to spawn) to `to_x` (next to the
# ocean), both inclusive, walking in `dir`. Fillers are Verdant.
func _lay_side(list: Array, from_x: int, to_x: int, dir: int, verdant: int, scale: float, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	var land := absi(to_x - from_x) + 1
	var n := list.size()
	var fmin := roundi(float(WorldGenConfig.BIOME_FILLER_MIN) * scale)
	var widths: Array[int] = []
	var mins: Array[int] = []
	var total := 0
	var total_min := 0
	for s: Array in list:
		widths.append(int(s[1]))
		total += int(s[1])
		var wr: Array = (BiomeData.by_num(int(s[0]))["layout"] as Dictionary)["width"]
		mins.append(roundi(float(wr[0]) * scale))
		total_min += mins[-1]
	var room := land - (n + 1) * fmin
	if total > room and total > 0:
		# Too wide for this side: pull every width toward its minimum by the same
		# share, so none drops under its range (the big worlds hit this).
		var f := clampf(float(room - total_min) / float(maxi(total - total_min, 1)), 0.0, 1.0)
		total = 0
		for i in n:
			widths[i] = mins[i] + int(float(widths[i] - mins[i]) * f)
			total += widths[i]
	var slack := maxi(land - total - (n + 1) * fmin, 0)
	var weights: Array[float] = []
	var wsum := 0.0
	for i in n + 1:
		var wv := 0.5 + r.randf()
		weights.append(wv)
		wsum += wv
	var fillers: Array[int] = []
	var used := 0
	for i in n + 1:
		var extra := int(float(slack) * weights[i] / wsum) if i < n else slack - used
		used += extra
		fillers.append(fmin + extra)
	var x := from_x
	for i in n + 1:
		var fw := fillers[i]
		if i == n:
			fw = absi(to_x - x) + 1		# the last filler meets the ocean exactly
		if fw > 0:
			out.append(_span(verdant, x, fw, dir))
			x += fw * dir
		if i < n:
			out.append(_span(int(list[i][0]), x, widths[i], dir))
			x += widths[i] * dir
	return out


static func _span(num: int, start: int, w: int, dir: int) -> Array:
	var a := start
	var b := start + (w - 1) * dir
	return [num, mini(a, b), maxi(a, b)]


static func _merge(spans: Array) -> Array:
	var out: Array = []
	for s: Array in spans:
		if int(s[2]) < int(s[1]):
			continue
		if not out.is_empty() and int(out[-1][0]) == int(s[0]) and int(out[-1][2]) + 1 == int(s[1]):
			out[-1][2] = s[2]
		else:
			out.append([int(s[0]), int(s[1]), int(s[2])])
	return out
