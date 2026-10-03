extends GenPass

# Pass 16a · Phase 4 · canals  (decision D7)
# Long, mostly flat tunnels, 300-1,500 wide and 4-8 tall, for travelling
# sideways underground. The planner computed each path column by column; this
# pass opens one span per column. Canals tagged `river` (Stonebeds/Crystal) and
# `lava` (Ash Halls) are filled by task 14f.

func _init() -> void:
	super("canals", 4)


func run(grid: WorldGrid) -> void:
	for c: Dictionary in grid.plans["cave_plan"]["canals"]:
		var x0: int = c["x0"]
		var center: PackedInt32Array = c["center"]
		var half: PackedInt32Array = c["half"]
		for k in center.size():
			# Flat floor, a little more headroom than floor depth.
			CaveCarver.span(grid, x0 + k, center[k] - half[k], center[k] + half[k] + 1, Constants.CAVE_TUNNEL)
