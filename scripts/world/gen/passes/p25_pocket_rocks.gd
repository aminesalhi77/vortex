extends GenPass

# Pass 25 · Phase 6 · pocket_rocks
# Decorative rock blobs using CaveCarver.worm in sink mode.
# Runs after caves so it never refills a tunnel.

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const ORE_CONFIG := preload("res://scripts/world/ore_config.gd")
const GEN_RNG := preload("res://scripts/world/gen/gen_rng.gd")


func _init() -> void:
	super("pocket_rocks", 6)


func run(grid: WorldGrid) -> void:
	var rocks := ORE_CONFIG.pocket_rocks()
	var plan := {"blobs": [], "rock_ids": []}
	for ri in range(rocks.size()):
		var rock: Dictionary = rocks[ri]
		var rock_id: String = rock.get("id", "")
		var blobs_per_1000 := float(rock.get("blobs_per_1000_columns", 0))
		var n_blobs := maxi(roundi(float(grid.width) / 1000.0 * blobs_per_1000), 1)

		plan["rock_ids"].append(rock_id)

		var rock_seed := GEN_RNG.sub_seed(seed, GEN_RNG.hash_text(rock_id) & 0x7FFFFFFF)
		for bi in range(n_blobs):
			var blob_seed := GEN_RNG.sub_seed(rock_seed, bi)
			# Plan row is tile-independent: rock index, blob index, seed. The
			# stamp result (placed count) is deliberately not part of the plan so
			# the plan hash is stable with fill_columns / bedrock toggled (OR13).
			plan["blobs"].append([ri, bi, blob_seed])
			var rng := RandomNumberGenerator.new()
			rng.seed = blob_seed
			ORE_CONFIG.stamp_pocket_blob(grid, rock, rng)
	grid.plans["pocket_rocks"] = plan

	grid.plans["pocket_rocks"] = plan