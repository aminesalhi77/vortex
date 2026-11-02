class_name WorldGenConfig
extends RefCounted

# ============================================================
#	Every world-generation number lives here (skill doc rule: one config).
#	Tile ids, hardness and pickaxe tiers stay in Constants.
#	Design: cline_tasks/WORLDGEN_PIPELINE.md
# ============================================================

# Bump whenever any pass's output changes on purpose. It is part of a world's
# identity (seed + size + GEN_VERSION), so cached worlds regenerate.
const GEN_VERSION := 14		# rails pack: +1 (world railways)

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
const DEFAULT_SIZE := "small"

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

# --- Background walls (pass p41_walls, task 44c) ---
# Tiles below the surface line where no wall is placed, so sunlight still leaks
# into the topsoil and a freshly dug hole is not instantly dark.
const WALL_TOP_GAP := 1
# An air cell gets a wall only if rock is this close on BOTH sides: a narrow
# carved tunnel reads as "rock was removed here"; a wide cavern stays open.
# Horizontal-only enclosure (a floor-only test would smear every cavern floor).
const WALL_ENCLOSE_RADIUS := 6			# larger radius = more walls underground, darker cave openings from surface
# Nothing below this gets a wall; bedrock is never dug.
const WALL_FLOOR_Z := BEDROCK_TOP + 1


# --- Caves (task 14e) ---
# Every carve keeps this much rock under the surface, except entrances, surface
# tunnels that are allowed to break through, ravines and wells.
const CAVE_COVER_MIN := 8
# The player is 32x48 px = 3 tiles tall, so the main tunnel routes have to be at
# least that tall: a route you can only crawl through is not a route. Side
# passages (branches, small holes) stay narrow on purpose.
const CAVE_MIN_TUNNEL_HEIGHT := 3
# Spawn safe zone: no cave opens within SAFE_ZONE_HALF columns of x = 0 down to
# SAFE_ZONE_DEPTH under the surface (the spawn pass in 14h relies on it).
const SAFE_ZONE_HALF := 60
const SAFE_ZONE_DEPTH := 40
const CARVE_FLOOR_Z := 8			# nothing carves into the bottom 8 rows (bedrock + margin)

# Worms (Terraria's TileRunner): ~1 per WORM_AREA tiles^2 of underground.
const WORM_AREA := 22000.0			# fewer but longer worms than the spec's 7,000 (same open volume, longer tunnels)
const WORM_LENGTH_MIN := 140		# path length in tiles
const WORM_LENGTH_MAX := 460
const WORM_BRANCH_CHANCE := 0.012	# per step: a side tunnel splits off
const CAVE_THREADS := true			# carve worm strips on WorkerThreadPool (same result either way)
# Regional density: a slow 2D field thins worm starts, so some regions are
# riddled with caves and others stay solid (Terraria's underground is uneven).
const CAVE_DENSITY_PERIOD := Vector2(700.0, 320.0)
const CAVE_DENSITY_EDGES := Vector2(-0.45, 0.35)	# smoothstep range on the noise
const CAVE_DENSITY_FLOOR := 0.12	# even the emptiest region keeps some tunnels
const WORM_TURN := 0.28				# how much the heading changes per step
const WORM_VERTICAL_DAMP := 0.5		# < 1: tunnels lean horizontal, like Terraria's
const WORM_STEP_SHARE := 0.75		# step length = radius * this (fewer, overlapping discs)
# Radius range by layer (tiles). Tunnels widen as they go deeper.
const WORM_RADIUS := {
	LAYER_TOPSOIL: Vector2(2.5, 5.0),
	LAYER_STONEBEDS: Vector2(3.0, 7.0),
	LAYER_CRYSTAL: Vector2(4.0, 10.0),
	LAYER_FUNGAL: Vector2(5.0, 12.0),
	LAYER_ASH: Vector2(4.0, 10.0),
	LAYER_MOUTH: Vector2(3.0, 8.0),
}
const TOPSOIL_WORM_SHARE := 1.0		# topsoil worms per WORM_AREA of topsoil

# Small holes: little pockets everywhere below 20 tiles.
const HOLE_AREA := 3200.0
const HOLE_RADIUS := Vector2(1.0, 2.6)
const HOLE_STEPS_MAX := 6
const HOLE_MIN_DEPTH := 20

# Canals: long, mostly flat tunnels (D7).
const CANALS_PER_1000 := 2.0
const CANAL_LENGTH := Vector2i(300, 1500)
const CANAL_HALF_HEIGHT := Vector2(2.0, 4.0)	# 4-8 tall
const CANAL_DRIFT := Vector2(6.0, 20.0)		# how far the path wanders up and down
const CANAL_DRIFT_PERIOD := 180.0
const CANAL_RIVER_SHARE := 0.45				# Stonebeds/Crystal canals tagged as rivers (14f fills)
# Which layer a canal runs in, and how likely each is.
const CANAL_LAYERS := {
	LAYER_STONEBEDS: 0.35,
	LAYER_CRYSTAL: 0.30,
	LAYER_FUNGAL: 0.15,
	LAYER_ASH: 0.20,				# Ash canals are lava rivers
}

# Ravines: rare deep cracks from the surface (D7).
const RAVINES_PER_1000 := 0.25
const RAVINE_DEPTH := Vector2i(300, 900)
const RAVINE_HALF_WIDTH := Vector2(5.0, 9.0)	# 11-19 wide at the top; narrows to a slot at the bottom
const RAVINE_SPAWN_GUARD := 300

# Big rooms per layer: [count per 1,000 columns, half width min, max,
# roof height min, max, floor depth share of roof]. Heights are tiles.
const ROOMS := {
	"chamber": {"layer": LAYER_STONEBEDS, "per_1000": 2.0, "half_w": Vector2i(40, 90), "roof": Vector2i(10, 22), "floor": 0.5, "cat": 3},
	"geode": {"layer": LAYER_CRYSTAL, "per_1000": 1.0, "half_w": Vector2i(60, 170), "roof": Vector2i(20, 55), "floor": 0.8, "cat": 3},
	"fungal_cavern": {"layer": LAYER_FUNGAL, "per_1000": 0.6, "half_w": Vector2i(150, 350), "roof": Vector2i(40, 100), "floor": 0.45, "cat": 4},
	"ash_hall": {"layer": LAYER_ASH, "per_1000": 0.3, "half_w": Vector2i(300, 700), "roof": Vector2i(32, 62), "floor": 0.4, "cat": 4},
	"void": {"layer": LAYER_MOUTH, "per_1000": 0.8, "half_w": Vector2i(20, 80), "roof": Vector2i(20, 80), "floor": 1.0, "cat": 4},
}
const ROOM_RIM_NOISE := 0.22		# jagged roof/floor, as a share of the height
const ROOM_LAYER_MARGIN := 25		# rooms keep this far inside their layer

# Cave volume (share of open cells) each layer should land in. worldgen_probe
# W23 checks these; tune the numbers above, then these, never the other way.
const CAVE_VOLUME := {
	LAYER_TOPSOIL: Vector2(0.05, 0.16),
	LAYER_STONEBEDS: Vector2(0.12, 0.30),
	LAYER_CRYSTAL: Vector2(0.15, 0.34),
	LAYER_FUNGAL: Vector2(0.18, 0.40),
	LAYER_ASH: Vector2(0.15, 0.36),
	LAYER_MOUTH: Vector2(0.10, 0.30),
}

# Boss arenas (depth below sea level x 0.4 from the spec): id, depth, half
# width, half height, kind. Later tasks fill them by kind (flooded, hive...).
const BOSS_ROOMS := [
	["iron_congregation", 400, 55, 14, "forge"],
	["buried_king", 540, 45, 15, "throne"],
	["drowned_choir_below", 1040, 60, 20, "flooded"],
	["the_choir", 1200, 70, 25, "choir"],
	["forgotten_king", 1320, 40, 15, "secret"],
	["hive_mother", 1760, 60, 30, "hive"],
	["the_rotmother", 2160, 80, 25, "rot"],
	["singed_one", 2920, 60, 20, "magma"],
	["mouths_keeper", 3080, 160, 20, "bridge"],
	["first_visitor", 3440, 60, 22, "visitor"],
	["the_mouth", 3560, 100, 22, "final"],
]
const BOSS_EDGE_MARGIN := 600
const BOSS_SPAWN_GUARD := 400		# every arena but The Mouth stays this far from x = 0
const BOSS_GAP := 150
const SECRET_SHELL := 4				# solid rock around the Forgotten King's sealed room
const BRIDGE_PIT := Vector2i(40, 25)	# Mouth's Keeper: pit width x depth in the hall floor

# The Wells of Vael (D4): nine on every world.
const WELL_COUNT := 9
const WELL_HALF_WIDTH := 2			# 5 wide
const WELL_EDGE_MARGIN := 400
const WELL_SPAWN_GUARD := 300
const WELL_WOBBLE := 2.0
const WELL_RING_DEPTH := 6			# well_stone lining under the surface
const WELL_PILLAR_HEIGHT := 3		# well_stone posts above the surface
const WELL_BOTTOM_ROOM := Vector2i(20, 8)	# half width, roof
# How far above grid.surface[] a pass may build (well posts today, sky islands
# in 14j). p40_finalize's top_solid scan and WorldData.get_top_solid_z() both
# start this far above the surface line, so anything standing on the ground is
# seen as the column's top solid tile instead of being missed.
const ABOVE_SURFACE_HEADROOM := 16

# Entrances: from the grass down, ~1 per ENTRANCE_SPACING columns.
const ENTRANCE_SPACING := 400
const ENTRANCE_JITTER := 150
const ENTRANCE_GUARD := 120			# none this close to spawn
const ENTRANCE_RADIUS := Vector2(2.0, 3.2)
const ENTRANCE_DOWN_BIAS := 0.45	# lower = more winding on the way down
const ENTRANCE_DEPTH := Vector2i(60, 180)

# Surface tunnels: short shallow tunnels and arches.
const SURFACE_TUNNELS_PER_1000 := 3.0
const SURFACE_TUNNEL_DEPTH := Vector2i(5, 14)
const SURFACE_TUNNEL_RADIUS := Vector2(1.5, 2.8)
const SURFACE_TUNNEL_LENGTH := Vector2i(20, 60)
const SURFACE_TUNNEL_BREACH := 0.25	# share allowed to break through (arches)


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


# --- Biomes (tasks 14c/14d) ---
# Per-biome numbers (widths, counts, terrain, strata, roots, regions...) live in
# data/biomes.json, loaded by BiomeData, the same split 14b made for ores
# (D14b-4). These are the global knobs the biome passes share.
const BIOMES_PATH := "res://data/biomes.json"
const BIOME_REF_WIDTH := 13000.0		# biome widths in biomes.json are Medium tiles; scaled by width / this
const BIOME_SPAWN_HALF := 400			# spawn Verdant covers x -400..399 (800 wide)
const BIOME_FILLER_MIN := 200			# Verdant fillers between special biomes, Medium tiles (scaled)
const BIOME_LAYOUT_TRIES := 200			# deterministic shuffles tried per side before taking the best order
const BIOME_HEIGHT_BLEND := 120			# surface heights ease between two biomes over this many columns
const BIOME_BORDER_WOBBLE := 24.0		# strata borders: x = border + noise(z) * this (never a straight line)
const BIOME_BORDER_PERIOD := 70.0		# period (tiles of z) of that wobble
const BIOME_BLEND := 24				# dithered blend zone, centred on the wobbling border
const BIOME_CELL := 4					# biome grid cell edge, tiles (WorldGrid.biome_cells)
const BIOME_NONE := 255				# "no biome here" in the biome grid
# W4 (worldgen_probe) holds every non-feature column within +-HILL_AMPLITUDE, so
# a biome whose shape can leave that band (Crags, the Coast) is recorded as a
# heightmap feature, the way 14a's mountains were.
const BIOME_FEATURE_SHAPES: Array[String] = ["ridged", "coast"]
# Valleys (14a) are kept, but only where they fit wholly inside a Verdant span.
const BIOME_VALLEY_HOST := "verdant"
# The sea: Coast and Mirefen columns whose surface is below SEA_LEVEL are filled
# with still water up to SEA_LEVEL by the strata pass (14f adds flowing water).
# The coast floor stays at or above SURFACE_MIN (sea floor -44, not the design's
# -70: W3 holds every surface inside SURFACE_MIN..SURFACE_MAX).
const SEA_FILL_TILE := Constants.T_WATER
# Underground regions (14d, section 4.1): upper/lower band split and borders.
const REGION_SPLIT_WOBBLE := 45.0		# band split = layer mid-depth +- this
const REGION_SPLIT_PERIOD := 300.0
const REGION_BORDER_WOBBLE := 40.0		# region border x = base + noise(z) * this
const REGION_BORDER_PERIOD := 90.0
# Roots (14d, section 3): edge wobble period (tiles of depth).
const ROOT_WOBBLE_PERIOD := 80.0
# Set pieces (14d, section 4.4): the host region is pulled this far around an
# arena (x, z), so a boss always fights in its own biome.
const SET_PIECE_HALO := Vector2i(120, 40)
# Pockets (14d, section 4.3): tries per pocket before it is dropped, and how far
# a pocket keeps from the edges of its layer.
const POCKET_TRIES := 40
const POCKET_LAYER_MARGIN := 12
# Hum Rifts (14d): they start this far below a Well's bottom and the wobble
# eases in over this many tiles, so a rift leaves the Well straight down.
const RIFT_START_GAP := 6
const RIFT_EASE := 150.0
# Ore bias (14d): extra clusters a biome's ore_bias asks for land within this
# many tiles (x, z) of the cluster that triggered them.
const ORE_BIAS_SPREAD := Vector2i(60, 30)
# Sky islands and space (14c). Z bands come from biomes.json (sky_islands.z,
# space.z_min); this is only the rock the islands may never overlap.
const SKY_ISLAND_CLEARANCE := 40		# island bottom at least this far above the highest ground under it


# --- Ores, gems and pocket rocks (task 14b) ---
# Every placement number lives in data/ore_bands.json; these are the global
# knobs the passes read, plus the paths to the three JSON tables.
const ORE_DEFINITIONS_PATH := "res://data/ore_definitions.json"
const ORE_BANDS_PATH := "res://data/ore_bands.json"
const GEM_DEFINITIONS_PATH := "res://data/gem_definitions.json"
const ORE_PLACE_ATTEMPTS := 12		# tries per planned cluster before it is dropped
const ORE_COUNT_TOLERANCE := 0.40	# OR03: placed tiles within +-40% of target
const ORE_PASS_BUDGET_MS := 1600	# OR29: all four passes together on a Small world
const OCEAN_EDGE_COLUMNS := 350		# D14b-9: salt spawns within this of a world edge


# --- World railways (rails pack) ---
# Every count is keyed by world size; every length and spacing is in columns or
# tiles, so a wider world gets more of each automatically. Depth is fixed
# (HEIGHT is the same for every size), so depth numbers are plain tiles.
const RAILWAYS_GEN_VERSION := 14	# first GEN_VERSION that carves world railways
const RAIL_BAND_COUNT := {
	"test": 1, "small": 3, "medium": 4, "large": 5, "massive": 7,
}
# Inclines per pair of depth-adjacent bands (rusted connector lines).
const RAIL_INCLINES_PER_PAIR := {
	"test": 0, "small": 1, "medium": 1, "large": 2, "massive": 2,
}
# Mine portals: surface entrances that ride down into the shallowest band.
const RAIL_PORTAL_COUNT := {
	"test": 1, "small": 2, "medium": 2, "large": 3, "massive": 4,
}
# Band slots in priority order: [centre depth below SEA_LEVEL, layer]. A world
# with N bands takes the first N, so a small world keeps the iconic shallow
# line and a massive one reaches the Ash. The Mouth never gets a railway.
const RAIL_BAND_SLOTS: Array = [
	[210, LAYER_STONEBEDS],
	[880, LAYER_CRYSTAL],
	[470, LAYER_STONEBEDS],
	[1760, LAYER_FUNGAL],
	[2720, LAYER_ASH],
	[1220, LAYER_CRYSTAL],
	[2080, LAYER_FUNGAL],
]
const RAIL_BAND_JITTER := 24			# +- tiles on a slot's centre depth, per world
const RAIL_BAND_SPAN := Vector2(0.55, 0.85)	# share of the world width one band covers
const RAIL_EDGE_MARGIN := 160			# no rail this close to a world edge
const RAIL_DRIFT := 18.0				# how far a band wanders up and down, tiles
const RAIL_DRIFT_PERIOD := 640.0		# wavelength of that wander, columns
const RAIL_STEP_GAP := 6				# a main line climbs/dips at most 1 tile per this many columns
const RAIL_CLEARANCE := 5				# air rows from the rail cell up (rider is 3.4 tiles)
const RAIL_INCLINE_RUN := 2				# connector grade: 1 tile per this many columns
const RAIL_INCLINE_BOOST_SPACING := 24	# an uphill booster every N cells of a connector
const RAIL_STATION_SPACING := 720		# columns between stations along a band
const RAIL_STATION_HALF_W := 10
const RAIL_STATION_ROOF := 7
const RAIL_STATION_BRAKES := 4			# brake cells each side of a station's centre (9 stop a 830 px/s cart)
const RAIL_SUPPORT_SPACING := 14		# plank roof beam every N tunnel columns
const RAIL_PILLAR_SPACING := 6			# trestle pillar under a bridge deck every N columns
const RAIL_PILLAR_MAX := 48				# deepest a pillar reaches before it gives up
const RAIL_PORTAL_PLATFORM := 8			# flat surface run before a portal dives
const RAIL_SPAWN_GUARD := 300			# no portal or station this close to x = 0
const RAIL_WELL_GUARD := 40				# columns kept clear around a Well of Vael
const RAIL_BOSS_MARGIN := 40			# columns either side of an arena a band dives under it
const RAIL_BOSS_DIVE := 8				# rows of rock kept between a dive and the arena floor
const RAIL_PLAN_ATTEMPTS := 48			# tries for a portal / incline position
# Station chest loot: [item id, min count, max count]; the cart rolls separately.
const RAIL_STATION_LOOT: Array = [
	["minecart_track", 20, 40], ["torch", 3, 6], ["iron_bar", 1, 3],
]
const RAIL_STATION_CART_CHANCE := 0.35	# a band station also holds a Rusty Minecart
