class_name GenPass
extends RefCounted

# One named step of world generation. A pass does ONE job on the shared grid.
#
# Determinism contract (WORLDGEN_PIPELINE.md section 5):
#   - `pass_name` is frozen once shipped: it is the pass's seed.
#   - Use `rng` (seeded from the world seed + pass_name) or GenRng.hash3(x, z,
#     seed) — never randf()/randi().
#   - A planner reads only config + frame (surface, biome, layer lines), never
#     grid.tiles, so its plan does not depend on which passes ran before it.

var pass_name: String = ""
var phase: int = 0
var seed: int = 0						# GenRng.pass_seed(world_seed, pass_name)
var rng: RandomNumberGenerator = null	# seeded with `seed`, owned by this pass


func _init(name_: String, phase_: int) -> void:
	pass_name = name_
	phase = phase_


func prepare(world_seed: int) -> void:
	seed = GenRng.pass_seed(world_seed, pass_name)
	rng = RandomNumberGenerator.new()
	rng.seed = seed


# A 1D/2D noise field owned by this pass. `salt` separates several fields
# inside one pass. Sample it per column or on a coarse lattice, never per tile.
func make_noise(salt: int, period: float, octaves: int = 1) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = GenRng.noise_seed(seed, salt)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / maxf(period, 1.0)
	n.fractal_octaves = octaves
	n.fractal_gain = 0.5
	return n


func run(_grid: WorldGrid) -> void:
	push_error("GenPass %s has no run()" % pass_name)
