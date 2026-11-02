extends StructurePass

# Pass 37 · Phase 7 · structures_city
# City ruin: one of 7 surface cities (Aldren, Brisk, Corvel, Esmer, Fenn, Galt, Hesk).
# Uses CityBuilder for modular city blocks.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_city", "city_ruin")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("city_hall")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s, "decay": 0.35, "holes": 0.2, "decayable": "#%"})
	var pools: Dictionary = {"C": "city_ruin", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "surface", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
