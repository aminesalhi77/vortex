extends StructurePass

# Pass 39b · Phase 7 · structures_ister
# Ister, the city that rose: on the night of the Silence the ground under it
# did not hold, it lifted, and the city went up with it. What is left floats
# high over open country: one great island, a marble-and-voidstone quarter
# with a hall (its library chest carries a Golden Key) and a sealed vault with
# the Sigil of Ister. The floating_ruins family is the rest of it, scattered.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_ister", "ister_ascendant")


func build(grid: WorldGrid, site: Array) -> bool:
	var f: Dictionary = fam()
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var decay: float = float(f.get("decay", 0.3))
	# the island: wide and deep, a flat street on top
	var e: Dictionary = (site[S_EXTRA] as Dictionary).duplicate()
	e["island"] = [w + 10, 12]
	var isl: Array = site.duplicate()
	isl[S_EXTRA] = e
	# prepare a sky island: clear a wide area and lay a stone base
	var island_w: int = int(e["island"][0])
	var island_d: int = int(e["island"][1])
	L.clear_above(grid, x0 - 5, island_w, z0 - island_d, island_d + 4)
	for x in range(x0 - 5, x0 - 5 + island_w):
		L.foundation(grid, x, z0 - 1, int(pal.get("~", Constants.T_STONE)), island_d + 4)
	# street: marble paving across the top
	for x in range(x0, x0 + w):
		L.set_cell(grid, x, z0, int(pal.get("u", Constants.T_MARBLE)))
	# light: a few glowing quartz lamps standing on the street
	var lamp: int = int(pal.get("*", Constants.T_GLOWING_QUARTZ))
	for x in range(x0 + 1, x0 + w - 1, 9):
		if L.is_air(grid, x, z0 + 1):
			L.set_cell(grid, x, z0 + 1, lamp)
	# city modules: tower, house, hall, vault, house, tower
	var mods: Array = ["city_tower", "city_house", "city_hall", "city_vault", "city_house", "city_tower"]
	var cursor: int = x0 + 2
	var chests: int = 0
	for i in mods.size():
		var bp: String = mods[i]
		var size: Vector2i = CityBuilder.bp_size(bp)
		if cursor + size.x > x0 + w - 2:
			break
		var pools := {"C": "ister_library" if bp == "city_hall" else "ister_common", "L": "ister_vault"}
		var res: Dictionary = CityBuilder.module(grid, bp, cursor, z0, pal, GenRng.sub_seed(s, i), 0.0 if bp == "city_vault" else decay,
			pools, String(f.get("lock", "golden_key")), {"emblem": "ister", "statue": "singer"}, i % 2 == 1)
		chests += int(res["n_chests"])
		cursor += size.x + 1 + int(GenRng.hash01(i, 2, s) * 2.0)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0 - 12, w, 26), {"layer": "sky", "name": "Ister",
		"chests": chests, "enemies": L.roll_enemies(f.get("enemies", []), x0 + 2, w - 4, z0 + 1, s), "interior_wall": _interior_wall(pal)})
	return true


func _interior_wall(pal: Dictionary) -> int:
	var t: int = int(pal.get("%", Constants.T_VOID_WALL))
	if t == L.MISSING:
		t = Constants.T_VOID_WALL
	return t
