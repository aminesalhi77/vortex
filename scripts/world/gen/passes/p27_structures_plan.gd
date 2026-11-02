extends StructurePass

# Pass 27 · Phase 7 · structures_plan
# The structures pack planner: decides every site of every family from
# data/structures.json + the frame (surface, layer lines) + the cave plan.
# Never reads grid.tiles (determinism rule 5), so installing a family later
# never moves another one's sites.
#
# Each site is stored in grid.plans["structures_plan"]["sites"] as:
#   [family, variant, style, layer, x, z, w, h, seed, flip, extra]
# where extra is a Dictionary the family's stamper can use (e.g. island size).
#
# Sites are given claims (rect grown by fit_window); claims never overlap each
# other or boss arenas / other reserved space.

# No sites per family are decided here from code: counts come from data/
# structures.json families[].count (small/medium/large) or from the family's
# own "frequency" when count is absent.


func _init() -> void:
	super("structures_plan", "")


func run(grid: WorldGrid) -> void:
	var data := L.data()
	if data.is_empty():
		return
	var families: Dictionary = data.get("families", {})
	if families.is_empty():
		return

	# Reserved space that no structure may overlap: boss arenas, plus anything
	# other passes published (biomes pack reserved rects, etc.).
	var reserved := L.reserved_rects(grid, 8)

	# World edge guard: no site this close to a world edge.
	var edge := 140

	# Surface height for surface families.
	var sites: Array = []

	for fam_id in families.keys():
		var fam: Dictionary = families[fam_id]
		var where: String = String(fam.get("where", "surface"))
		var freq: float = float(fam.get("frequency", 0.5))
		var count_entry: Variant = fam.get("count", null)
		var n_want: int
		if count_entry is Dictionary:
			# count = {small: n, medium: n, large: n}
			var size_name: String = grid.size_name
			n_want = int(count_entry.get(size_name, 0))
		elif count_entry is int:
			n_want = count_entry
		elif count_entry is float:
			n_want = int(count_entry)
		else:
			# frequency per 1000 columns
			n_want = int(freq * float(grid.width) / 1000.0)
		if n_want <= 0:
			continue

		var style_list: Array = fam.get("styles", [])
		if style_list.is_empty():
			style_list = ["default"]

		var layer_name: String = String(fam.get("layer", "surface"))
		var layer: int = C.LAYER_NAMES.find(layer_name)
		if layer < 0:
			continue

		var min_w: int = int(fam.get("min_w", 6))
		var max_w: int = int(fam.get("max_w", 24))
		var min_h: int = int(fam.get("min_h", 4))
		var max_h: int = int(fam.get("max_h", 12))
		var fit_window: int = int(fam.get("fit_window", 4))

		var placed: int = 0
		var attempts: int = 0
		var max_attempts: int = n_want * 20

		while placed < n_want and attempts < max_attempts:
			attempts += 1
			var s: int = GenRng.pass_seed(grid.seed_value, fam_id) ^ (attempts * 7919)
			var w: int = min_w + int(GenRng.hash01(placed, 1, s) * float(maxi(max_w - min_w + 1, 1)))
			var h: int = min_h + int(GenRng.hash01(placed, 2, s) * float(maxi(max_h - min_h + 1, 1)))

			# Choose x,z based on where.
			var x: int = 0
			var z: int = 0
			if where == "surface":
				x = grid.min_x + edge + int(GenRng.hash01(placed, 3, s) * float(maxi(grid.width - 2 * edge - w, 1)))
				z = grid.surface_at(x) + 1
			elif where == "sky":
				var sky_min: int = int(fam.get("sky_min", 55))
				var sky_max: int = int(fam.get("sky_max", 110))
				x = grid.min_x + edge + int(GenRng.hash01(placed, 3, s) * float(maxi(grid.width - 2 * edge - w, 1)))
				z = sky_min + int(GenRng.hash01(placed, 4, s) * float(maxi(sky_max - sky_min - h, 1)))
			else:
				# underground: pick a column in the family's layer band
				var band: Vector2i = L.layer_band(layer, 4)
				x = grid.min_x + edge + int(GenRng.hash01(placed, 3, s) * float(maxi(grid.width - 2 * edge - w, 1)))
				z = band.x + int(GenRng.hash01(placed, 4, s) * float(maxi(band.y - band.x - h, 1)))

			if x <= grid.min_x + 1 or x + w >= grid.max_x - 1:
				continue
			if z <= C.CARVE_FLOOR_Z or z + h >= grid.height - 1:
				continue

			var style: String = style_list[int(GenRng.hash3(placed, 5, s) % style_list.size())]
			var flip: bool = GenRng.hash01(placed, 6, s) < 0.5
			var site_seed: int = GenRng.hash3(placed, 7, s)

			var claim: Rect2i = Rect2i(x - fit_window, z - fit_window, w + 2 * fit_window, h + 2 * fit_window)
			if L.hits(claim, reserved):
				continue
			if L.hits(claim, _sites_claims(sites)):
				continue

			var extra: Dictionary = {}
			sites.append([fam_id, 0, style, layer, x, z, w, h, site_seed, flip, extra])
			placed += 1

	# Sort sites deterministically (by family, then x, then z).
	sites.sort_custom(Callable(self, "_site_sort_callable"))

	grid.plans["structures_plan"] = {"sites": sites, "reserved": []}


func _sites_claims(sites: Array) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for s in sites:
		var fw: int = 4
		out.append(Rect2i(int(s[S_X]) - fw, int(s[S_Z]) - fw, int(s[S_W]) + 2 * fw, int(s[S_H]) + 2 * fw))
	return out


func _site_sort_callable(a: Array, b: Array) -> int:
	if a[S_FAMILY] < b[S_FAMILY]:
		return -1
	if a[S_FAMILY] > b[S_FAMILY]:
		return 1
	if a[S_X] < b[S_X]:
		return -1
	if a[S_X] > b[S_X]:
		return 1
	if a[S_Z] < b[S_Z]:
		return -1
	if a[S_Z] > b[S_Z]:
		return 1
	return 0
