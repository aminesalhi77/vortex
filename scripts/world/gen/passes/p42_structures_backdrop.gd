extends StructurePass

# Pass 42 · Phase 11 · structures_backdrop
# Backdrop walls for ruins: backdrop columns behind ^ cells, and a back wall
# behind every room of a surface or sky building ("a house must have walls").
# Runs after p41_walls, which rebuilds grid.walls from scratch.

const ROOF_REACH := 10		# an air cell with a solid tile within this many rows above is a room


func _init() -> void:
	super("structures_backdrop", "")


func run(grid: WorldGrid) -> void:
	var data := L.data()
	if data.is_empty():
		return
	var families: Dictionary = data.get("families", {})
	if families.is_empty():
		return

	var h: int = grid.height
	var w: int = grid.width
	var half_w: int = grid.half_width

	# For each structure record, add backdrop walls behind its rooms.
	for rec: Variant in grid.structures:
		if not (rec is Dictionary):
			continue
		var id: String = String(rec.get("id", ""))
		var style: String = String(rec.get("style", ""))
		var fam: Dictionary = L.family(id)
		if fam.is_empty():
			continue

		var pal: Dictionary = L.palette(style)
		var back_tile: int = int(pal.get("#", Constants.T_STONE_WALL))
		if back_tile == L.MISSING:
			back_tile = Constants.T_STONE_WALL

		var x0: int = int(rec["x0"])
		var z0: int = int(rec["z0"])
		var sw: int = int(rec["w"])
		var sh: int = int(rec["h"])
		var layer: int = int(rec.get("layer", 0))

		# Only surface/sky structures get back walls (underground ruins are
		# surrounded by rock already).
		var layer_name: String = C.LAYER_NAMES[layer] if layer < C.LAYER_NAMES.size() else ""
		if layer_name not in ["surface", "sky"]:
			continue

		# Stamp the blueprint again just to know which cells are air (rooms)
		# vs walls. We need the actual blueprint rows.
		var rows: Array = L.blueprint(fam.get("blueprint", ""))
		if rows.is_empty():
			continue

		# Decide flip from site seed.
		var site_seed: int = int(rec.get("seed", 0))
		var flip: bool = GenRng.hash01(0, 6, site_seed) < 0.5

		var h_rows: int = rows.size()
		var w_rows: int = String(rows[0]).length()

		for r in h_rows:
			var line: String = rows[r]
			var z: int = z0 + (h_rows - 1 - r)
			if line.length() != w_rows:
				continue
			for i in w_rows:
				var ch: String = line[w_rows - 1 - i] if flip else line[i]
				if ch == L.CH_KEEP or ch == L.CH_AIR:
					continue
				var x: int = x0 + i
				if not grid.in_bounds(x, z) or z <= C.CARVE_FLOOR_Z:
					continue
				var idx: int = (x + half_w) * h + z

				# If this is an air cell (room), check if it has a solid tile
				# within ROOF_REACH above — if so it's a room, add back wall.
				var pal_has: bool = pal.has(ch)
				if not pal_has:
					continue
				var tile: int = int(pal[ch])
				if tile == L.MISSING or tile == Constants.T_AIR:
					# Air cell: check for room above
					var is_room: bool = false
					for dz in range(1, ROOF_REACH + 1):
						var za: int = z + dz
						if za >= h - 1:
							break
						var t2: int = grid.tiles[(x + half_w) * h + za] - 1
						if Constants.is_solid(t2):
							is_room = true
							break
					if is_room:
						grid.walls[idx] = back_tile
