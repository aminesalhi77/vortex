extends StructurePass

# Pass 38b · Phase 7 · structures_bandit_camp
# Bandit camp: a tarp on posts, a cold firepit, one chest and the bandits
# who still use it (StructureGuards spawns them).
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_bandit_camp", "bandit_camp")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("bandit_camp")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s})
	var pools: Dictionary = {"C": "bandit_camp", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "surface", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
