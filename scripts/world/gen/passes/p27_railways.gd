extends StructurePass

# Pass 27 · Phase 7 · railways  (STAMPER, rails pack)
# Builds what rail_plan decided, in a fixed order so no step undoes another:
#   1. carve every line's tunnel and every station room, and reserve the
#      rider's envelope (rail row + RAIL_CLEARANCE - 1 rows) per column
#   2. lay the rails — standard track on bands, rusted on connectors, bumpers
#      at band ends, brakes at stations, uphill boosters on connectors
#   3. bridge decks under rails that hang over air, and trestle pillars
#   4. plank roof beams in rock tunnels
#   5. station dressing: brick floor, torch sconces, a chest with loot
# Nothing it places ever lands inside a reserved envelope, so a deck or beam
# can never block a line that runs below or above another.
# Reads tiles (decks need to know what is air), never the RNG state of any
# other pass. All randomness comes from `rng` / GenRng sub-seeds of this pass.


var _reserved: Dictionary = {}
var _no_deck: Dictionary = {}


func _init() -> void:
	super("railways", "")


func run(grid: WorldGrid) -> void:
	var plan: Dictionary = grid.plans.get("rail_plan", {})
	if plan.is_empty():
		return
	_reserved.clear()
	_no_deck.clear()
	for wx: int in plan.get("no_deck", PackedInt32Array()):
		for dx in range(-C.WELL_HALF_WIDTH - 1, C.WELL_HALF_WIDTH + 2):
			_no_deck[wx + dx] = true
	var lines: Array = []
	for b: Dictionary in plan.get("bands", []):
		lines.append({"x0": int(b["x0"]), "z": b["z"], "base": Constants.T_RAIL, "band": true,
			"prev0": -1, "portal": false})
	for c: Dictionary in plan.get("connectors", []):
		var path: PackedInt32Array = c["z"]
		var portal: bool = str(c["kind"]) == "portal"
		lines.append({"x0": int(c["x0"]), "z": path, "base": Constants.T_RAIL_RUSTED, "band": false,
			"prev0": path[0] if portal else path[0] + 1, "portal": portal})
	# 1. Tunnels and rooms.
	for line: Dictionary in lines:
		_carve_line(grid, line)
	for s: Array in plan.get("stations", []):
		_carve_station(grid, s)
	# 2. Rails.
	var cells := PackedInt32Array()
	for line: Dictionary in lines:
		_lay_line(grid, line, cells)
	for s: Array in plan.get("stations", []):
		_station_track(grid, s)
	grid.rail_cells = cells
	# 3. Decks and pillars, 4. beams.
	for line: Dictionary in lines:
		_bridge_line(grid, line)
		_beam_line(grid, line)
	# 5. Station dressing.
	for i in (plan.get("stations", []) as Array).size():
		_dress_station(grid, plan["stations"][i], i)


# ------------------------------------------------------------
#	Reservation
# ------------------------------------------------------------

func _reserve(x: int, z0: int, z1: int) -> void:
	var held: Variant = _reserved.get(x)
	var arr: PackedInt32Array = held if held != null else PackedInt32Array()
	arr.append(z0)
	arr.append(z1)
	_reserved[x] = arr


func _is_reserved(x: int, z: int) -> bool:
	var held: Variant = _reserved.get(x)
	if held == null:
		return false
	var arr: PackedInt32Array = held
	for i in range(0, arr.size(), 2):
		if z >= arr[i] and z <= arr[i + 1]:
			return true
	return false


# ------------------------------------------------------------
#	1. Carving
# ------------------------------------------------------------

func _z_at(path: PackedInt32Array, k: int) -> int:
	return path[clampi(k, 0, path.size() - 1)]


func _carve_line(grid: WorldGrid, line: Dictionary) -> void:
	var x0: int = line["x0"]
	var path: PackedInt32Array = line["z"]
	for k in path.size():
		var x: int = x0 + k
		var z: int = path[k]
		# A ramp's rider rises a full tile inside the cell, so headroom follows
		# the higher neighbour.
		var hi: int = maxi(z, maxi(_z_at(path, k - 1), _z_at(path, k + 1)))
		CaveCarver.span(grid, x, z, hi + C.RAIL_CLEARANCE, Constants.CAVE_TUNNEL, 0)
		_reserve(x, z, hi + C.RAIL_CLEARANCE - 1)


func _carve_station(grid: WorldGrid, s: Array) -> void:
	var xs: int = s[0]
	var z: int = s[1]
	var hw: int = C.RAIL_STATION_HALF_W
	if str(s[3]) == "portal":
		return
	for x in range(xs - hw, xs + hw + 1):
		CaveCarver.span(grid, x, z, z + C.RAIL_STATION_ROOF, Constants.CAVE_CHAMBER, 0)
		_reserve(x, z, z + C.RAIL_CLEARANCE - 1)


# ------------------------------------------------------------
#	2. Rails
# ------------------------------------------------------------

func _lay_line(grid: WorldGrid, line: Dictionary, cells: PackedInt32Array) -> void:
	var x0: int = line["x0"]
	var path: PackedInt32Array = line["z"]
	var base: int = line["base"]
	var n: int = path.size()
	var band: bool = line["band"]
	var portal: bool = line["portal"]
	for k in n:
		var x: int = x0 + k
		var z: int = path[k]
		var prev: int = int(line["prev0"]) if k == 0 else path[k - 1]
		var next: int = path[k + 1] if k + 1 < n else z
		var tile: int = RailShapes.tile_for_path(base, prev, z, next)
		if band and (k == 0 or k == n - 1):
			tile = Constants.T_RAIL_BUMPER
		elif portal and k == 0:
			tile = Constants.T_RAIL_BUMPER
		elif not band and RailShapes.shape(tile) == RailShapes.Shape.FLAT \
				and k > 8 and k < n - 8 and k % C.RAIL_INCLINE_BOOST_SPACING == 0 \
				and (not portal or k > C.RAIL_PORTAL_PLATFORM + 8):
			# Connectors all descend east, so uphill is west.
			tile = Constants.T_RAIL_BOOST_W
		grid.set_tile(x, z, tile)
		cells.append(x)
		cells.append(z)


func _station_track(grid: WorldGrid, s: Array) -> void:
	if str(s[3]) == "portal":
		return
	var xs: int = s[0]
	var z: int = s[1]
	for dx in range(-C.RAIL_STATION_BRAKES, C.RAIL_STATION_BRAKES + 1):
		if Constants.is_rail(grid.get_tile(xs + dx, z)):
			grid.set_tile(xs + dx, z, Constants.T_RAIL_BRAKE)


# ------------------------------------------------------------
#	3. Bridges, 4. beams
# ------------------------------------------------------------

func _bridge_line(grid: WorldGrid, line: Dictionary) -> void:
	var x0: int = line["x0"]
	var path: PackedInt32Array = line["z"]
	for k in path.size():
		var x: int = x0 + k
		var z: int = path[k]
		if _no_deck.has(x):
			continue
		var below: int = z - 1
		if grid.get_tile(x, below) != Constants.T_AIR or _is_reserved(x, below):
			continue
		CaveCarver.fill(grid, x, below, below, Constants.T_PLANKS)
		if x % C.RAIL_PILLAR_SPACING != 0:
			continue
		var zz: int = below - 1
		var depth: int = 0
		while depth < C.RAIL_PILLAR_MAX and zz > C.CARVE_FLOOR_Z:
			var t: int = grid.get_tile(x, zz)
			if t != Constants.T_AIR or _is_reserved(x, zz):
				break
			CaveCarver.fill(grid, x, zz, zz, Constants.T_PLANKS)
			zz -= 1
			depth += 1


func _beam_line(grid: WorldGrid, line: Dictionary) -> void:
	var x0: int = line["x0"]
	var path: PackedInt32Array = line["z"]
	for k in range(2, path.size() - 2):
		var x: int = x0 + k
		if x % C.RAIL_SUPPORT_SPACING != 0:
			continue
		var z: int = path[k]
		var flat: bool = true
		for j in range(k - 2, k + 3):
			if path[j] != z:
				flat = false
		if not flat:
			continue
		var row: int = z + C.RAIL_CLEARANCE
		for bx in range(x - 1, x + 2):
			if grid.get_tile(bx, row) != Constants.T_AIR or _is_reserved(bx, row):
				continue
			if not Constants.is_solid(grid.get_tile(bx, row + 1)):
				continue
			CaveCarver.fill(grid, bx, row, row, Constants.T_PLANKS)


# ------------------------------------------------------------
#	5. Stations
# ------------------------------------------------------------

func _dress_station(grid: WorldGrid, s: Array, i: int) -> void:
	var xs: int = s[0]
	var z: int = s[1]
	var portal: bool = str(s[3]) == "portal"
	if not portal:
		var hw: int = C.RAIL_STATION_HALF_W
		for x in range(xs - hw, xs + hw + 1):
			if not _is_reserved(x, z - 1) and not _no_deck.has(x):
				CaveCarver.fill(grid, x, z - 1, z - 1, Constants.T_STONE_BRICK)
		for side: int in [-1, 1]:
			var lx: int = xs + side * (hw - 2)
			var sconce: int = z + C.RAIL_CLEARANCE
			if not _is_reserved(lx, sconce) and grid.get_tile(lx, sconce) == Constants.T_AIR:
				CaveCarver.fill(grid, lx, sconce, sconce, Constants.T_STONE_BRICK)
				if grid.get_tile(lx, sconce + 1) == Constants.T_AIR:
					grid.set_tile(lx, sconce + 1, Constants.T_TORCH)
	var chest := Vector3i(xs + (0 if portal else 3), 0, z)
	if not grid.chests.has(chest):
		grid.chests.append(chest)
	var loot: Array = []
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(self.seed, 500 + i)
	for row: Array in C.RAIL_STATION_LOOT:
		loot.append([str(row[0]), r.randi_range(int(row[1]), int(row[2]))])
	if portal or r.randf() < C.RAIL_STATION_CART_CHANCE:
		loot.append(["rusty_minecart", 1])
	grid.chest_loot[chest] = loot
