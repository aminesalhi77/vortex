extends StructurePass

# Pass 32 · Phase 7 · structures_chapel
# Resonance chapel: a marble chapel in Crystal Caverns, one chest.
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_chapel", "resonance_chapel")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("chapel")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s, "decay": 0.25, "holes": 0.1, "decayable": "#%"})
	var pools: Dictionary = {"C": "resonance_chapel", "L": ""}
	L.place_contents(grid, res, pools, "", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": layer_name(site), "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
