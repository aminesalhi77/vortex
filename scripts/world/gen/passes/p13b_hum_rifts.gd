extends GenPass

# Pass 13b · Phase 4 · hum_rifts  (PLANNER, task 14)
# STUB for task 14d-10: p22_biome_convert preloads this for rift_noise /
# rift_x. Unregistered it does nothing; task 14 replaces it with the real rift
# planner.

func _init() -> void:
	super("hum_rifts", 4)


func run(_grid: WorldGrid) -> void:
	pass


static func rift_noise(_rf: Array) -> float:
	return 0.0


static func rift_x(_rf: Array, _z: int, _n2: float) -> int:
	return 0
