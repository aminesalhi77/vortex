extends GenPass

# Pass 09 · Phase 2 · surface_tunnels
# Short shallow tunnels 5-14 under the grass. A quarter may break through,
# which leaves natural arches and overhangs. Never in the spawn safe zone.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("surface_tunnels", 2)


func run(grid: WorldGrid) -> void:
	for t: Array in grid.plans["cave_plan"]["surface_tunnels"]:
		var cover := 0 if int(t[3]) == 1 else 2
		CaveCarver.worm(grid, float(t[0]), float(t[1]), float(t[2]), int(t[4]), Constants.CAVE_TUNNEL,
			cover, 0.2, 0.0, C.SURFACE_TUNNEL_RADIUS)
