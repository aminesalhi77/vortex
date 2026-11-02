class_name CityBuilder
extends RefCounted

# CityBuilder: modular city block construction for Durn outskirts and Ister.
# Provides blueprint sizing, lot preparation, and module stamping for city
# ruin families (city_ruin, durn_outskirts, ister_ascendant).

const L := preload("res://scripts/world/gen/structures/structure_lib.gd")
const C := preload("res://scripts/world/gen/worldgen_config.gd")

# City module blueprints (row 0 = top, stamped bottom-left at module origin).
static var MODULES: Dictionary = {
	"city_tower": [
		"#########",
		"#......#",
		"#...C..#",
		"#......#",
		"#......#",
		"##########",
		"#......#",
		"#......#",
		"#########",
	],
	"city_house": [
		"########",
		"#......#",
		"#..C...#",
		"#......#",
		"#......#",
		"##########",
		"#......#",
		"########",
	],
	"city_hall": [
		"##############",
		"#..........#",
		"#..........#",
		"#....C....#",
		"#..........#",
		"##############",
		"#..........#",
		"#..........#",
		"#..........#",
		"##############",
	],
	"city_vault": [
		"#########",
		"#......#",
		"#...L..#",
		"#......#",
		"#......#",
		"##########",
		"#......#",
		"#......#",
		"#########",
	],
}


# Size of a city module blueprint: (width, height).
static func bp_size(bp_id: String) -> Vector2i:
	var rows: Array = MODULES.get(bp_id, [])
	if rows.is_empty():
		return Vector2i(0, 0)
	var w: int = String(rows[0]).length()
	var h: int = rows.size()
	return Vector2i(w, h)


# Level a lot: clear air above the footprint, lay foundation below.
static func prepare_lot(grid: WorldGrid, x0: int, z0: int, w: int, h: int, tile: int) -> void:
	L.clear_above(grid, x0, w, z0 + 1, h + 4)
	for x in range(x0, x0 + w):
		L.foundation(grid, x, z0 - 1, tile, h + 4)


# Stamp a city module at (x, z) with the given palette and options.
# opts: seed, decay, holes, decayable, flip, pools, lock, emblem, statue
# Returns {"n_chests": int, "props": int}
static func module(grid: WorldGrid, bp_id: String, x: int, z: int, pal: Dictionary, seed: int, decay: float,
	pools: Dictionary, lock: String, extras: Dictionary = {}, flip: bool = false) -> Dictionary:
	var rows: Array = MODULES.get(bp_id, [])
	if rows.is_empty():
		return {"n_chests": 0, "props": 0}
	var res: Dictionary = L.stamp(grid, rows, pal, x, z, {"seed": seed, "decay": decay, "holes": 0.2, "decayable": "#%", "flip": flip})
	L.place_contents(grid, res, pools, lock, {}, flip)
	var n_chests: int = res["chests"].size()
	var n_props: int = res["props"].size()
	# Add emblem and statue props if requested.
	var emblem: String = String(extras.get("emblem", ""))
	var statue: String = String(extras.get("statue", ""))
	if not emblem.is_empty():
		L.add_prop(grid, "emblem", x + 2, z + 2, emblem, flip)
		n_props += 1
	if not statue.is_empty():
		L.add_prop(grid, "statue", x + 6, z + 1, statue, flip)
		n_props += 1
	return {"n_chests": n_chests, "props": n_props}


# Place a street segment: a row of paving tiles.
static func street(grid: WorldGrid, x0: int, x1: int, z: int, tile: int) -> void:
	for x in range(x0, x1 + 1):
		L.set_cell(grid, x, z, tile)


# Plan a wing: place modules side by side with small gaps.
# Returns list of (module_id, x, z) placements.
static func plan_wing(x0: int, z: int, module_ids: Array, w_total: int, seed: int) -> Array:
	var out: Array = []
	var cursor: int = x0
	var i: int = 0
	for bp_id in module_ids:
		var size: Vector2i = bp_size(bp_id)
		if cursor + size.x > x0 + w_total - 2:
			break
		out.append([bp_id, cursor, z])
		cursor += size.x + 1 + int(GenRng.hash01(i, 2, seed) * 2.0)
		i += 1
	return out
