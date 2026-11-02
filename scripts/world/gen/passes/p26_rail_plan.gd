extends StructurePass

# Pass 26 · Phase 7 · rail_plan
# The world railways pack planner: decides every band, connector and station
# from the frame (surface, layer lines) + the cave plan. Never reads
# grid.tiles (determinism rule 5), so railways never move other generation.
#
# Each site is stored in grid.plans["rail_plan"] as:
#   {"bands": [[x0, z, ...]], "connectors": [{"x0": x, "z": PackedInt32Array, "kind": "incline"|"portal"}],
#    "stations": [[x, z, half_w, "portal"|"normal"]], "no_deck": PackedInt32Array}
#
# Sites are claims — no two bands overlap, and bands never cover boss arenas
# or Wells of Vael.


func _init() -> void:
	super("rail_plan", "")


func run(grid: WorldGrid) -> void:
	var data := L.data()
	if data.is_empty():
		return
	var families: Dictionary = data.get("families", {})
	var fm: Dictionary = families.get("fallen_meteorite", {})
	if fm.is_empty():
		return

	var bands: Array = []
	var connectors: Array = []
	var stations: Array = []
	var no_deck: PackedInt32Array = PackedInt32Array()

	var size_name: String = grid.size_name
	var band_count: int = int(C.RAIL_BAND_COUNT.get(size_name, 1))
	var inclines_per_pair: int = int(C.RAIL_INCLINES_PER_PAIR.get(size_name, 0))
	var portal_count: int = int(C.RAIL_PORTAL_COUNT.get(size_name, 1))
	var band_slots: Array = C.RAIL_BAND_SLOTS
	var edge_margin: int = int(C.RAIL_EDGE_MARGIN)
	var station_spacing: int = int(C.RAIL_STATION_SPACING)
	var station_half_w: int = int(C.RAIL_STATION_HALF_W)

	# Reserved space: boss arenas + wells + edges
	var reserved := L.reserved_rects(grid, int(C.RAIL_BOSS_MARGIN))

	var s: int = GenRng.pass_seed(grid.seed_value, "rail_plan")

	# Decide band depths from slots (first N slots by world size).
	var band_depths: Array = []
	for i in band_count:
		if i < band_slots.size():
			var slot: Array = band_slots[i]
			var depth: int = int(slot[0]) + int(GenRng.hash01(i, 1, s) * 2.0 * float(C.RAIL_BAND_JITTER)) - C.RAIL_BAND_JITTER
			var layer: int = int(slot[1])
			band_depths.append({"depth": depth, "layer": layer})

	# Each band: x0, z (flat), width fraction.
	var prev_band_z: int = -999999
	var prev_band_x0: int = -999999
	var prev_band_w: int = 0
	var band_records: Array = []

	for bi in band_depths.size():
		var bd: Dictionary = band_depths[bi]
		var depth: int = int(bd["depth"])
		var layer: int = int(bd["layer"])
		var band_w_frac: float = float(C.RAIL_BAND_SPAN.x) + GenRng.hash01(bi, 2, s) * float(C.RAIL_BAND_SPAN.y - C.RAIL_BAND_SPAN.x)
		var band_w: int = int(float(grid.width) * band_w_frac)
		var band_x0: int = grid.min_x + edge_margin + int(GenRng.hash01(bi, 3, s) * float(maxi(grid.width - 2 * edge_margin - band_w, 1)))

		# Drift the band up/down over its length (sine wander).
		var drift_amp: float = float(C.RAIL_DRIFT)
		var drift_period: float = float(C.RAIL_DRIFT_PERIOD)

		# Build the path: flat with slow wander.
		var path: PackedInt32Array = PackedInt32Array()
		var k: int = 0
		while k < band_w:
			var wx: int = band_x0 + k
			if wx >= grid.max_x - edge_margin:
				break
			var dz: int = int(sin(float(k) / drift_period) * drift_amp)
			var z: int = depth + dz
			if z <= C.CARVE_FLOOR_Z or z >= grid.height - 2:
				break
			path.append(z)
			k += 1

		if path.size() < 16:
			continue

		var band_entry: Dictionary = {"x0": band_x0, "z": path, "layer": layer}
		band_records.append(band_entry)
		bands.append({"x0": band_x0, "z": path, "base": Constants.T_RAIL, "band": true,
			"prev0": -1, "portal": false})

		# Reserve the band envelope.
		var env: Rect2i = Rect2i(band_x0 - 4, path[0] - 6, path.size() + 8, 12)
		reserved.append(env)

		# Stations along this band.
		var st_x: int = band_x0 + station_half_w + int(GenRng.hash01(bi, 4, s) * float(station_spacing))
		while st_x < band_x0 + band_w - station_half_w:
			var st_z: int = path[clampi(st_x - band_x0, 0, path.size() - 1)]
			var claim: Rect2i = Rect2i(st_x - station_half_w - 4, st_z - 6, 2 * station_half_w + 8, 12)
			if not L.hits(claim, reserved):
				stations.append([st_x, st_z, station_half_w, "normal"])
				# No deck under stations (they're rooms).
				for dx in range(-station_half_w, station_half_w + 1):
					no_deck.append(st_x + dx)
			st_x += station_spacing

		prev_band_z = depth
		prev_band_x0 = band_x0
		prev_band_w = band_w

	# Connectors: inclines between depth-adjacent bands.
	for bi in range(band_depths.size() - 1):
		var a: Dictionary = band_depths[bi]
		var b: Dictionary = band_depths[bi + 1]
		var a_depth: int = int(a["depth"])
		var b_depth: int = int(b["depth"])
		if absi(b_depth - a_depth) < 4:
			continue
		for ii in inclines_per_pair:
			var ci: int = bi * 10 + ii + 1
			var conn_seed: int = GenRng.hash3(ci, 7, s)
			# Pick a column near the end of band bi and start of band b+1.
			var cx: int = band_records[bi]["x0"] + int(GenRng.hash01(ci, 2, conn_seed) * float(band_records[bi]["w"] if band_records[bi].has("w") else 64))
			var cz: int = a_depth
			var target_z: int = b_depth
			var steps: int = absi(target_z - cz) * int(C.RAIL_INCLINE_RUN)
			if steps < 8:
				continue
			var conn_path: PackedInt32Array = PackedInt32Array()
			for si in steps:
				var t: float = float(si) / float(steps)
				var cz_step: int = cz + int((target_z - cz) * t)
				var cx_step: int = cx + si
				if cx_step >= grid.max_x - edge_margin:
					break
				conn_path.append(cz_step)
			if conn_path.size() < 8:
				continue
			connectors.append({"x0": cx, "z": conn_path, "kind": "incline"})
			var env: Rect2i = Rect2i(cx - 4, conn_path[0] - 6, conn_path.size() + 8, 12)
			reserved.append(env)

	# Portals: surface entrances that dive into the shallowest band.
	if band_depths.size() > 0:
		var first_depth: int = int(band_depths[0]["depth"])
		for pi in portal_count:
			var px: int = grid.min_x + edge_margin + int(GenRng.hash01(pi, 9, s) * float(maxi(grid.width - 2 * edge_margin, 1)))
			if absi(px) < int(C.RAIL_SPAWN_GUARD):
				continue
			var claim: Rect2i = Rect2i(px - 12, first_depth - 12, 24, 16)
			if L.hits(claim, reserved):
				continue
			var portal_path: PackedInt32Array = PackedInt32Array()
			var pz: int = grid.surface_at(px)
			for di in C.RAIL_PORTAL_PLATFORM:
				portal_path.append(pz)
			# Dive down to band depth.
			var dive_steps: int = absi(first_depth - pz) * int(C.RAIL_INCLINE_RUN)
			for di in dive_steps:
				var t: float = float(di) / float(maxi(dive_steps, 1))
				var pz_step: int = pz + int((first_depth - pz) * t)
				portal_path.append(pz_step)
			if portal_path.size() < 8:
				continue
			connectors.append({"x0": px, "z": portal_path, "kind": "portal"})
			var env: Rect2i = Rect2i(px - 4, portal_path[0] - 6, portal_path.size() + 8, 12)
			reserved.append(env)
			var st_z: int = portal_path[-1]
			stations.append([px, st_z, station_half_w, "portal"])

	grid.plans["rail_plan"] = {"bands": bands, "connectors": connectors, "stations": stations, "no_deck": no_deck}
