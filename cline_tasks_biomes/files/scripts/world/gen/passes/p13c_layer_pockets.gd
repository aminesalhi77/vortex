extends GenPass

# Pass 13c · Phase 4 · layer_pockets  (PLANNER, task 14d)
# Small mini-biomes inside the deep layers (14_biomes_UPDATED.md section 4.3):
# ellipses 80-160 x 44-80 tiles, ~1 per 2,600 tiles of world width per kind,
# >= min_gap from any other pocket of the same layer, never inside a root, a
# set piece or a Hum Rift (checked on the biome grid: centre and 8 rim points).
# Kinds and blocks come from data/biomes.json ("kind": "pocket"); their shell
# and core blocks are stamped by biome_convert; their liquid (water, hot water,
# lava) is recorded for task 14f.
#
# Writes plans["layer_pockets"] = {"pockets": [[num, x, z, half_w, half_h, seed]...]}
# and paints the ellipses into WorldGrid.biome_cells. Runs after set_pieces and
# hum_rifts so it can avoid them. Reads the frame and the grid, never tiles.

const LAYER := preload("res://scripts/world/gen/passes/p08_underground_regions.gd")


func _init() -> void:
	super("layer_pockets", 4)


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty():
		return
	var blocked := {}
	for kind: String in ["root", "set_piece"]:
		for e: Dictionary in BiomeData.of_kind(kind):
			blocked[int(e["num"])] = true
	var placed: Array = []
	var pi := 0
	for e: Dictionary in BiomeData.of_kind("pocket"):
		var pk: Dictionary = e["pocket"]
		var layer := WorldGenConfig.LAYER_NAMES.find(str(pk["layer"]))
		var n := maxi(roundi(float(grid.width) / 2600.0 * float(pk["per_2600"])), 1)
		var size: Array = pk["size"]
		for k in n:
			var r := RandomNumberGenerator.new()
			r.seed = GenRng.sub_seed(GenRng.sub_seed(seed, int(e["num"])), k)
			pi += 1
			for attempt in WorldGenConfig.POCKET_TRIES:
				var hw := r.randi_range(int(size[0][0]), int(size[0][1])) / 2
				var hh := r.randi_range(int(size[1][0]), int(size[1][1])) / 2
				var x := r.randi_range(grid.min_x + hw + 50, grid.max_x - hw - 50)
				var cx := x + grid.half_width
				var ls: Vector2i = LAYER.layer_span(grid, layer, cx)
				var lo := ls.x + hh + WorldGenConfig.POCKET_LAYER_MARGIN
				var hi := ls.y - hh - WorldGenConfig.POCKET_LAYER_MARGIN
				if hi <= lo:
					continue
				var z := r.randi_range(lo, hi)
				if not _clear(grid, x, z, hw, hh, blocked):
					continue
				var far := true
				for p: Array in placed:
					if int(p[6]) == layer and absi(int(p[1]) - x) < int(pk["min_gap"]) + hw + int(p[3]):
						far = false
						break
				if not far:
					continue
				placed.append([int(e["num"]), x, z, hw, hh, GenRng.sub_seed(seed, 9000 + pi), layer])
				_paint(grid, x, z, hw, hh, int(e["num"]), blocked)
				break
	var out: Array = []
	for p2: Array in placed:
		out.append(p2.slice(0, 6))
	grid.plans["layer_pockets"] = {"pockets": out}


static func _clear(grid: WorldGrid, x: int, z: int, hw: int, hh: int, blocked: Dictionary) -> bool:
	for p: Vector2i in [Vector2i(0, 0), Vector2i(hw, 0), Vector2i(-hw, 0), Vector2i(0, hh), Vector2i(0, -hh),
			Vector2i(hw * 7 / 10, hh * 7 / 10), Vector2i(-hw * 7 / 10, hh * 7 / 10),
			Vector2i(hw * 7 / 10, -hh * 7 / 10), Vector2i(-hw * 7 / 10, -hh * 7 / 10)]:
		var n := grid.biome_at(x + p.x, z + p.y)
		if blocked.has(n) or n == BiomeData.num_of("hum_rifts"):
			return false
	return true


# Paints the ellipse over region cells only: a root, set piece or rift the
# rim points missed keeps its cells (and biome_convert only converts cells that
# hold the pocket's num).
static func _paint(grid: WorldGrid, x: int, z: int, hw: int, hh: int, num: int, blocked: Dictionary) -> void:
	var rift := BiomeData.num_of("hum_rifts")
	var cell := WorldGenConfig.BIOME_CELL
	for ccx in range(maxi((x - hw - grid.min_x) / cell, 0), mini((x + hw - grid.min_x) / cell + 1, grid.cell_w)):
		var px := grid.min_x + ccx * cell + cell / 2
		var u := float(px - x) / float(hw)
		for ccz in range(maxi((z - hh) / cell, 0), mini((z + hh) / cell + 1, grid.cell_h)):
			var v := float(ccz * cell + cell / 2 - z) / float(hh)
			var i := ccx * grid.cell_h + ccz
			var cur := int(grid.biome_cells[i])
			if u * u + v * v <= 1.0 and not blocked.has(cur) and cur != rift:
				grid.biome_cells[i] = num
