extends GenPass

# Pass 17 · Phase 4 · big_rooms
# One room type per layer: Stonebeds chambers, Crystal geodes, Fungal caverns,
# long Ash halls, and the Mouth's voids (clusters of round hollows).
# Chambers and geodes report CAVE_CHAMBER; caverns, halls and voids
# CAVE_CAVERN. Every room is recorded in grid.rooms for later passes.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("big_rooms", 4)


func run(grid: WorldGrid) -> void:
	for rm: Array in grid.plans["cave_plan"]["rooms"]:
		var kind: String = rm[0]
		var x: int = rm[1]
		var z: int = rm[2]
		var half_w: int = rm[3]
		var roof: int = rm[4]
		var floor: int = rm[5]
		var cat: int = rm[6]
		var rim := FastNoiseLite.new()
		rim.seed = GenRng.noise_seed(int(rm[7]), 1)
		# Fungal caverns get a slower, lumpier rim; the others a finer one.
		rim.frequency = 1.0 / (40.0 if kind == "fungal_cavern" else 24.0)
		rim.fractal_octaves = 2
		if kind == "void":
			_void(grid, x, z, half_w, int(rm[7]), cat)
		else:
			var superness := 4.0 if kind == "ash_hall" else 2.0
			var rim_share := C.ROOM_RIM_NOISE * (1.3 if kind == "fungal_cavern" else 1.0)
			CaveCarver.room(grid, x, z, half_w, roof, floor, cat, rim, rim_share, superness)
		grid.rooms.append({"kind": kind, "x": x, "z": z, "half_w": half_w, "roof": roof, "floor": floor})


# The Mouth: 3-6 overlapping round hollows of different sizes.
func _void(grid: WorldGrid, x: int, z: int, size: int, s: int, cat: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var n := r.randi_range(3, 6)
	for i in n:
		var rad := float(size) * r.randf_range(0.35, 0.9)
		CaveCarver.disc(grid, float(x) + r.randf_range(-1.2, 1.2) * float(size),
			float(z) + r.randf_range(-0.5, 0.5) * float(size), rad, cat)
