extends GenPass

# Pass 13a · Phase 4 · set_pieces  (PLANNER, task 14d)
# Gives the boss arenas and the Nine Wells their own biome, without moving or
# carving anything: the arenas and the wells are built by the existing passes
# (cave_plan plans them; boss_rooms and wells carve them). This pass reads
# their positions from plans["cave_plan"] and
#   - paints each set piece's rectangle (data/biomes.json size, at least the
#     arena plus 20) with the set piece's biome, centred on the arena;
#   - pulls the set piece's HOST region around it: cells of the same layer's
#     regions within SET_PIECE_HALO of the rectangle become the first host
#     listed (Choir Sanctum sits in Singing Hollows, Rotmother's Hive in a Rot
#     Marsh...), roots excepted;
#   - paints each Well's shaft (x +- half_width, from its bottom to the surface)
#     as The Nine Wells.
# biome_convert never converts inside a set piece, so arenas and wells keep
# exactly the rock their passes gave them ("biomes must not overwrite boss
# rooms").
#
# Writes plans["set_pieces"] = {"rects": [[num, x0, z0, x1, z1, boss_room_id]...],
#   "wells": [[x0, z0, x1, z1]...]}. Reads the cave plan + frame, never tiles.


func _init() -> void:
	super("set_pieces", 4)


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty() or not grid.plans.has("cave_plan"):
		return
	var cave: Dictionary = grid.plans["cave_plan"]
	var rooms := {}
	for b: Array in cave.get("boss_rooms", []):
		rooms[str(b[0])] = b
	var region_nums := {}
	for e: Dictionary in BiomeData.of_kind("region"):
		region_nums[int(e["num"])] = str((e["region"] as Dictionary)["layer"])
	var rects: Array = []
	for e: Dictionary in BiomeData.of_kind("set_piece"):
		var sp: Dictionary = e["set_piece"]
		if not sp.has("boss_room"):
			continue
		var room_id := str(sp["boss_room"])
		if not rooms.has(room_id):
			continue
		var b: Array = rooms[room_id]
		var x := int(b[1])
		var half_w := int(b[3])
		var half_h := int(b[4])
		var zc := int(b[2]) + half_h
		var size: Array = sp["size"]
		var hw := maxi(int(size[0]) / 2, half_w + 10)
		var hh := maxi(int(size[1]) / 2, half_h + 10)
		var rect := [int(e["num"]), x - hw, zc - hh, x + hw, zc + hh, room_id]
		rects.append(rect)
		# The host region around it (first host listed), regions only.
		var hosts: Array = sp.get("host", [])
		if not hosts.is_empty() and BiomeData.has(str(hosts[0])):
			var host := BiomeData.num_of(str(hosts[0]))
			var layer := str((BiomeData.by_num(host)["region"] as Dictionary)["layer"])
			_paint(grid, x - hw - WorldGenConfig.SET_PIECE_HALO.x, zc - hh - WorldGenConfig.SET_PIECE_HALO.y,
				x + hw + WorldGenConfig.SET_PIECE_HALO.x, zc + hh + WorldGenConfig.SET_PIECE_HALO.y, host, region_nums, layer)
	for rect: Array in rects:
		_paint(grid, int(rect[1]), int(rect[2]), int(rect[3]), int(rect[4]), int(rect[0]), {}, "")
	var wells: Array = []
	var wh := 8  # well half-width (matches nine_wells set_piece default)
	for w: Array in cave.get("wells", []):
		var wx := int(w[0])
		var top := grid.surface_at(wx) + WorldGenConfig.WELL_PILLAR_HEIGHT + 2
		var r2 := [wx - wh, int(w[1]) - WorldGenConfig.WELL_BOTTOM_ROOM.y, wx + wh, top]
		wells.append(r2)
		# Wells carve stone structure only; do NOT overwrite biome cells with
		# "nine_wells" — the underlying surface biome (e.g. "verdant") must
		# show through, otherwise SkyLayer always shows Topsoil over wells.
	grid.plans["set_pieces"] = {"rects": rects, "wells": wells}


# Paint a tile rectangle into the grid. With `only` non-empty, only cells whose
# current num is a region of layer `layer` are repainted (the host halo).
static func _paint(grid: WorldGrid, x0: int, z0: int, x1: int, z1: int, num: int, only: Dictionary, layer: String) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	for ccx in range(maxi((x0 - grid.min_x) / cell, 0), mini((x1 - grid.min_x) / cell + 1, grid.cell_w)):
		for ccz in range(maxi(z0 / cell, 0), mini(z1 / cell + 1, grid.cell_h)):
			var i := ccx * grid.cell_h + ccz
			if not only.is_empty():
				var cur := int(grid.biome_cells[i])
				if not only.has(cur) or str(only[cur]) != layer:
					continue
			grid.biome_cells[i] = num
