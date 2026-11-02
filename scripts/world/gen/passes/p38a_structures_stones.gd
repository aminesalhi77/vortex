extends StructurePass

# Pass 38a · Phase 7 · structures_stones
# Standing stones: a ring of 5-7 tall pillars on trodden gravel, middle ones tallest,
# sometimes a lintel across two of them, a low altar slab in the centre, faint rune
# glyphs on some faces. No loot: atmosphere and lore.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_stones", "standing_stones")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var stone: int = int(pal.get("#", Constants.T_GRANITE))
	var cap: int = int(pal.get("%", Constants.T_SLATE))
	var pave: int = int(pal.get("u", Constants.T_GRAVEL))
	L.clear_above(grid, x0, w, z0 + 1, 10)
	for x in range(x0, x0 + w):
		L.set_cell(grid, x, z0, pave if GenRng.hash01(x, 1, s) < 0.7 else int(pal.get("~", Constants.T_DIRT)))
		L.foundation(grid, x, z0 - 1, int(pal.get("~", Constants.T_DIRT)), 10)
	var n: int = 5 + int(GenRng.hash01(2, 2, s) * 3.0)
	var tops: Array = []
	var glyphs: int = 0
	for i in n:
		var t: float = (float(i) + 0.5) / float(n)
		var x: int = x0 + 1 + int(t * float(w - 3)) + int((GenRng.hash01(i, 3, s) - 0.5) * 2.0)
		var mid: float = 1.0 - absf(t - 0.5) * 2.0
		var hgt: int = 3 + int(mid * 3.0 + GenRng.hash01(i, 4, s) * 1.5)
		var thick: int = 2 if GenRng.hash01(i, 5, s) < 0.4 else 1
		for dx in thick:
			for k in hgt:
				L.set_cell(grid, x + dx, z0 + 1 + k, stone)
		tops.append([x, thick, z0 + hgt])
		if GenRng.hash01(i, 6, s) < 0.55:
			L.add_prop(grid, "rune_glyph", x, z0 + 1 + hgt / 2, "%d" % (GenRng.hash3(i, 7, s) % 4), false)
			glyphs += 1
	# a trilithon: a lintel across the tallest neighbouring pair
	if GenRng.hash01(9, 9, s) < 0.45 and tops.size() >= 2:
		var best: int = 0
		for i in range(tops.size() - 1):
			if int(tops[i][2]) + int(tops[i + 1][2]) > int(tops[best][2]) + int(tops[best + 1][2]):
				best = i
		var za: int = mini(int(tops[best][2]), int(tops[best + 1][2]))
		for x in range(int(tops[best][0]), int(tops[best + 1][0]) + int(tops[best + 1][1])):
			L.set_cell(grid, x, za + 1, cap)
	# the altar slab in the middle
	var c: int = x0 + w / 2
	for x in range(c - 1, c + 2):
		L.set_cell(grid, x, z0 + 1, cap)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, 9), {"layer": "surface", "chests": 0, "pillars": n, "glyphs": glyphs, "enemies": []})
	return true
