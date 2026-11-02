extends StructurePass

# Pass 38 · Phase 7 · structures_watchtower
# Ruined watchtower: a broken two-storey tower on the surface, one chest upstairs.
# Material follows the surface biome.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_watchtower", "ruined_watchtower")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("watchtower")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s, "decay": 0.4, "holes": 0.25, "decayable": "#%"})
	var pools: Dictionary = {"C": "ruined_watchtower", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "surface", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
