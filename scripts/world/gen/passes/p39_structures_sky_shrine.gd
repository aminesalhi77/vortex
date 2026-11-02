extends StructurePass

# Pass 39 · Phase 7 · structures_sky_shrine
# Sky shrines: a small shrine with a lamp on a floating island.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_sky_shrine", "sky_shrine")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("sky_shrine")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s})
	var pools: Dictionary = {"C": "sky_shrine", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "sky", "chests": res["chests"].size(), "enemies": []})
	return true
