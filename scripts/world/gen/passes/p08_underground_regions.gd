extends GenPass

# Pass 08 · Phase 2 · underground_regions  (PLANNER, task 11)
# STUB for task 14d-10: p22_biome_convert preloads this for TYPE_COLUMNS /
# TYPE_GEODES and layer_span. Unregistered it does nothing; task 11 replaces it
# with the real region planner.

const TYPE_BLOBS := 0
const TYPE_COLUMNS := 1
const TYPE_GEODES := 2


func _init() -> void:
	super("underground_regions", 2)


func run(_grid: WorldGrid) -> void:
	pass


static func layer_span(_grid: WorldGrid, _layer: int, _cx: int) -> Vector2i:
	return Vector2i(0, 0)
