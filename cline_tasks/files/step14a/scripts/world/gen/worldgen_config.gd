class_name WorldGenConfig
extends RefCounted

# ============================================================
#	Every world-generation number lives here (skill doc rule: one config).
#	Tile ids, hardness and pickaxe tiers stay in Constants.
#	Design: cline_tasks/WORLDGEN_PIPELINE.md
# ============================================================

# Bump whenever any pass's output changes on purpose. It is part of a world's
# identity (seed + size + GEN_VERSION), so cached worlds regenerate.
const GEN_VERSION := 1

# --- Frame ---
const HEIGHT := 4000
const SEA_LEVEL := 3600			# average surface Z
const BEDROCK_TOP := 3			# Z 0..3 is bedrock

# World widths in tiles. x runs -W/2 .. W/2 - 1 with spawn at x = 0.
# "test" exists only so probes can generate a whole world in seconds.
const SIZES := {
	"test": 2400,
	"small": 9000,
	"medium": 13000,
	"large": 17000,
	"massive": 24000,
}
const SIZE_ORDER: Array[String] = ["small", "medium", "large", "massive"]
const DEFAULT_SIZE := "medium"

# --- Surface shape (pass heightmap) ---
# Shape is not depth, so these keep the spec's tile values.
const HILL_AMPLITUDE := 25.0		# +-25 rolling hills
const HILL_PERIOD := 320.0			# main hill wavelength, tiles
const HILL_DETAIL_PERIOD := 60.0	# small bumps on top
const HILL_DETAIL_SHARE := 0.25		# how much of the amplitude the bumps get
const MOUNTAIN_HEIGHT_MIN := 90
const MOUNTAIN_HEIGHT_MAX := 170
const MOUNTAIN_WIDTH_MIN := 160
const MOUNTAIN_WIDTH_MAX := 420
const MOUNTAINS_PER_1000 := 0.35	# rare
const VALLEY_DEPTH_MIN := 25
const VALLEY_DEPTH_MAX := 45
const VALLEY_WIDTH_MIN := 90
const VALLEY_WIDTH_MAX := 260
const VALLEYS_PER_1000 := 0.45
const SPAWN_FLAT_HALF := 6			# x -6..+6 flat = 13 tiles
const SPAWN_BLEND := 40				# tiles over which the flat eases into the hills
const SPAWN_FEATURE_GUARD := 400	# no mountain or valley this close to spawn
const SURFACE_MIN := SEA_LEVEL - 45		# 3555
const SURFACE_MAX := SEA_LEVEL + 170	# 3770

# --- Topsoil (pass fill_columns) ---
# Measured from the LOCAL surface. Terraria-style thick dirt (decision D5).
const TOPSOIL_DEPTH := 120
const ROCK_LINE_MIN := 55			# solid dirt reaches this deep at least
const ROCK_LINE_MAX := 85
const ROCK_LINE_PERIOD := 140.0
const ROCK_LINE_DETAIL_PERIOD := 28.0
const ROCK_LINE_TRANSITION := 8		# dithered dirt -> stone band under the rock line
# Mountains carry less dirt: above this height the rock line rises toward the
# surface, so peaks show stone under a thin cover.
const MOUNTAIN_DIRT_START := 40		# tiles above sea level where thinning begins
const MOUNTAIN_DIRT_FULL := 140		# by here the cover is MOUNTAIN_DIRT_MIN thick
const MOUNTAIN_DIRT_MIN := 8

# --- Deep layers (pass layer_lines) ---
# Depth below SEA_LEVEL where each layer starts. Flat lines, wiggled.
const LAYER_NAMES: Array[String] = ["sky", "topsoil", "stonebeds", "crystal", "fungal", "ash", "mouth"]
const LAYER_SKY := 0
const LAYER_TOPSOIL := 1
const LAYER_STONEBEDS := 2
const LAYER_CRYSTAL := 3
const LAYER_FUNGAL := 4
const LAYER_ASH := 5
const LAYER_MOUTH := 6
# Boundary i separates LAYER_TOPSOIL + i from the layer below it.
const LAYER_DEPTHS: Array[int] = [120, 600, 1400, 2400, 3200]
const LINE_WIGGLE := 12.0
const LINE_PERIOD_LONG := 260.0
const LINE_PERIOD_SHORT := 60.0
const LINE_SHORT_SHARE := 0.35
const LINE_BLEND := 20				# dithered band, centred on the line
const STONEBEDS_SPLIT_DEPTH := 360	# upper stone / lower dark stone
const STONEBEDS_SPLIT_BLEND := 30


# Host rock of each layer, top to bottom. Pocket rocks (14b) and biome roots
# (14d) replace these; nothing else does.
static func host_rock(layer: int, depth: int) -> int:
	match layer:
		LAYER_TOPSOIL: return Constants.T_STONE
		LAYER_STONEBEDS:
			return Constants.T_STONE if depth < STONEBEDS_SPLIT_DEPTH else Constants.T_DARK_STONE
		LAYER_CRYSTAL: return Constants.T_CRYSTAL_ROCK
		LAYER_FUNGAL: return Constants.T_FUNGAL_ROCK
		LAYER_ASH: return Constants.T_ASH_STONE
		LAYER_MOUTH: return Constants.T_VOIDSTONE
	return Constants.T_STONE


static func width_for(size_name: String) -> int:
	return int(SIZES.get(size_name, SIZES[DEFAULT_SIZE]))


static func is_valid_size(size_name: String) -> bool:
	return SIZES.has(size_name)
