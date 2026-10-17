extends GenPass

# Pass 07 · Phase 2 · biome_grid  (PLANNER, task 14c)
# Allocates WorldGrid.biome_cells (one byte per 4 x 4 tiles, value = biome
# num, BIOME_NONE = unpainted) and paints what 14c knows:
#   - every cell from the topsoil floor up to the sky is its column's surface
#     biome (the topsoil strata and the air above the ground: what the player
#     stands in on the surface);
#   - every cell at or above Space's z_min is Space.
# Sky islands paint their own cells when pass sky_islands stamps them; 14d's
# passes paint the deep layers (roots, regions, pockets, set pieces, rifts).
# Below the topsoil floor stays BIOME_NONE until 14d, and WorldData.biome_at()
# then falls back to the layer (the 14a behaviour).
#
# Reads only the frame (surface, layer lines, grid.biome), never tiles. Built
# from runs per cell column (C++ appends), so it costs a few milliseconds.

var _runs: Dictionary = {}		# num -> PackedByteArray of cell_h copies


func _init() -> void:
	super("biome_grid", 2)


func run(grid: WorldGrid) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	grid.cell_w = (grid.width + cell - 1) / cell
	grid.cell_h = (grid.height + cell - 1) / cell
	var space_e := BiomeData.by_id("space")
	var space_num := int(space_e.get("num", WorldGenConfig.BIOME_NONE))
	var space_z := int((space_e.get("sky", {}) as Dictionary).get("z_min", grid.height))
	var space_cz := space_z / cell
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	var wob: PackedInt32Array = layout.get("wobble", PackedInt32Array())
	var reach := int(WorldGenConfig.BIOME_BORDER_WOBBLE) + cell
	var out := PackedByteArray()
	for ccx in grid.cell_w:
		var cx := mini(ccx * cell + cell / 2, grid.width - 1)
		var floor_cz := int(grid.layer_lines[0][cx]) / cell
		var own := int(grid.biome[cx])
		var col := PackedByteArray()
		var cz := 0
		cz = _run(col, cz, floor_cz + 1, WorldGenConfig.BIOME_NONE, grid.cell_h)
		var near := not wob.is_empty() and (int(grid.biome[maxi(cx - reach, 0)]) != own \
			or int(grid.biome[mini(cx + reach, grid.width - 1)]) != own)
		if near:
			# Near a border the cells follow the same z-wobble as the strata.
			while cz < space_cz:
				var z := mini(cz * cell + cell / 2, grid.height - 1)
				col.append(int(grid.biome[clampi(cx - wob[z], 0, grid.width - 1)]))
				cz += 1
		else:
			cz = _run(col, cz, space_cz, own, grid.cell_h)
		_run(col, cz, grid.cell_h, space_num, grid.cell_h)
		out.append_array(col)
	grid.biome_cells = out


func _run(col: PackedByteArray, cz: int, until: int, num: int, h: int) -> int:
	until = mini(until, h)
	if until <= cz:
		return cz
	if not _runs.has(num):
		var src := PackedByteArray()
		src.resize(h)
		src.fill(num)
		_runs[num] = src
	var src2: PackedByteArray = _runs[num]
	col.append_array(src2.slice(0, until - cz))
	return until
