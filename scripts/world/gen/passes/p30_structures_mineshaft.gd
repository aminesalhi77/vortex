extends StructurePass

# Pass 30 · Phase 7 · structures_mineshaft
# Old mine shaft: a plank-lined tunnel in Stonebeds with alternating ledges,
# coal ore on drift walls, and chests along the shaft.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_mineshaft", "old_mine_shaft")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("mineshaft")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s})
	var pools: Dictionary = {"C": "old_mine_shaft", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "stonebeds", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
