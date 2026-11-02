extends StructurePass

# Pass 29 · Phase 7 · structures_vault
# Buried vault: a stone brick chamber in Stonebeds, one locked chest (Dungeon Key).
# Sites come from structures_plan; everything else is StructurePass.


func _init() -> void:
	super("structures_vault", "buried_vault")


func build(grid: WorldGrid, site: Array) -> bool:
	var x0: int = int(site[S_X])
	var z0: int = int(site[S_Z])
	var w: int = int(site[S_W])
	var h: int = int(site[S_H])
	var s: int = int(site[S_SEED])
	var pal: Dictionary = L.palette(String(site[S_STYLE]))
	var rows: Array = L.blueprint("vault")
	var res: Dictionary = L.stamp(grid, rows, pal, x0, z0, {"seed": s, "decay": 0.2, "holes": 0.0, "decayable": "#%"})
	var pools: Dictionary = {"C": "buried_vault", "L": "buried_vault"}
	L.place_contents(grid, res, pools, "dungeon_key", {}, false)
	L.record(grid, family_id, String(site[S_STYLE]), Rect2i(x0, z0, w, h), {"layer": "stonebeds", "chests": res["chests"].size(), "enemies": L.roll_enemies(fam().get("enemies", []), x0, w, z0, s)})
	return true
