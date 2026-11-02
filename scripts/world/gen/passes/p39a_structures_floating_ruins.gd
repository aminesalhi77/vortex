extends StructurePass

# Pass 39a · Phase 7 · structures_floating_ruins
# Floating ruins: broken quarters of Ister drifting on their own islands, three
# chests and a mini-dungeon feel. Rarer than sky shrines.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_floating_ruins", "floating_ruins")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("floating_ruin")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s, "decay": 0.5, "holes": 0.3, "decayable": "#%"})
	var pools: Dictionary = {"C": "floating_ruins", "L": "floating_ruins"}
	L.place_contents(grid, res, pools, "golden_key", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "sky", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
