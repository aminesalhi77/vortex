extends GenPass

# Pass 13b · Phase 4 · hum_rifts  (PLANNER, task 14d)
# The Vortex leaking upward (14_biomes_UPDATED.md section 4.4): 2/3/4/5 glowing
# violet cracks (by world size, data/biomes.json "hum_rifts") that leave the
# bottom of a Well (the Wells end at the Stonebeds floor in this tree) and run
# straight down through every region to the top of The Mouth, 20-30 wide,
# wobbling +-90. Which Wells get one is drawn from the seed.
#
# Writes plans["hum_rifts"] = {"rifts": [[well_index, x_well, z_top, z_bottom,
# half_width, seed]...]} and paints the rift cells (over regions and roots,
# never over a set piece). biome_convert threads voidstone / void_crystal veins
# through the rock inside them. rift_x() is the one definition of the path, so
# the planner, the stamper and the probe agree on every z.


func _init() -> void:
	super("hum_rifts", 4)


static func rift_noise(rift: Array) -> FastNoiseLite:
	var e := BiomeData.by_id("hum_rifts")
	var n := FastNoiseLite.new()
	n.seed = GenRng.noise_seed(int(rift[5]), 1)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / float((e["set_piece"] as Dictionary)["wobble_period"])
	n.fractal_octaves = 2
	return n


# Centre x of a rift at z (z_bottom <= z <= z_top).
static func rift_x(rift: Array, z: int, n: FastNoiseLite) -> int:
	var e := BiomeData.by_id("hum_rifts")
	var wobble := float((e["set_piece"] as Dictionary)["wobble"])
	var ease := clampf(float(int(rift[2]) - z) / WorldGenConfig.RIFT_EASE, 0.0, 1.0)
	return int(rift[1]) + roundi(n.get_noise_1d(float(z)) * wobble * ease)


func run(grid: WorldGrid) -> void:
	var e := BiomeData.by_id("hum_rifts")
	if e.is_empty() or grid.biome_cells.is_empty() or not grid.plans.has("cave_plan"):
		return
	var sp: Dictionary = e["set_piece"]
	var wells: Array = grid.plans["cave_plan"].get("wells", [])
	var count := mini(BiomeData.count_for(e, grid.size_name), wells.size())
	var order: Array[int] = []
	for i in wells.size():
		order.append(i)
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(seed, 1)
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t := order[i]
		order[i] = order[j]
		order[j] = t
	var wr: Array = sp["width"]
	var rifts: Array = []
	var protect := {}
	for se: Dictionary in BiomeData.of_kind("set_piece"):
		if (se["set_piece"] as Dictionary).has("boss_room"):
			protect[int(se["num"])] = true
	for k in count:
		var wi := order[k]
		var w: Array = wells[wi]
		var x := int(w[0])
		var top := int(w[1]) - WorldGenConfig.WELL_BOTTOM_ROOM.y - WorldGenConfig.RIFT_START_GAP
		var bottom: int = grid.layer_lines[grid.layer_lines.size() - 1][x + grid.half_width]
		var half := r.randi_range(int(wr[0]), int(wr[1])) / 2
		var rift := [wi, x, top, bottom, half, GenRng.sub_seed(seed, 100 + wi)]
		rifts.append(rift)
		_paint(grid, rift, int(e["num"]), protect)
	grid.plans["hum_rifts"] = {"rifts": rifts}


static func _paint(grid: WorldGrid, rift: Array, num: int, protect: Dictionary) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	var n := rift_noise(rift)
	var half := int(rift[4])
	for ccz in range(maxi(int(rift[3]) / cell, 0), mini(int(rift[2]) / cell + 1, grid.cell_h)):
		var z := ccz * cell + cell / 2
		var xc := rift_x(rift, z, n)
		for ccx in range(maxi((xc - half - grid.min_x) / cell, 0), mini((xc + half - grid.min_x) / cell + 1, grid.cell_w)):
			var i := ccx * grid.cell_h + ccz
			if protect.has(int(grid.biome_cells[i])):
				continue
			grid.biome_cells[i] = num
