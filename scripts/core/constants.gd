class_name Constants
extends RefCounted

# ============================================================
#	Vortex — global constants
# ============================================================

# --- World size ---
const MAP_W := 48
const MAP_H := 48
# Total Z extent. Sized so the sky above the surface is generous rather than
# cramped: the surface sits near Z 916, so this leaves ~620 open-air tiles
# above it. Raising this must go through here only — WorldData.DEPTH derives
# from it.
const WORLD_DEPTH := 1536

# --- Surface height range (Z levels near the top of the world) ---
const MIN_SURFACE_Z := 890
const MAX_SURFACE_Z := 940
const BEDROCK_Z := 0

# --- Tile dimensions (flat 2D side-view: squares, no isometric math) ---
# 16px to match the hand-made tiles in assets/tiles/custom/.
const TILE_W := 16
const TILE_H := 16

# DEPRECATED: screen pixels per Z level under the old isometric projection. In
# 2D a Z step is a full TILE_H, so no code multiplies by this any more. Kept so
# stale references still resolve instead of failing to parse.
const TILE_ELEV := 14

# --- Chunk settings ---
# Chunks double in tile count because each tile is now half the width, so a
# chunk still covers the same distance in world space.
const CHUNK_X := 64	   # columns per chunk in X
const CHUNK_Y := 64	   # columns per chunk in Y
const CHUNK_Z := 32	   # tile rows per chunk in depth
const LOAD_RADIUS_X := 3
const LOAD_RADIUS_Y := 2
const VIEW_MARGIN := 3	# extra tiles around the screen edges

# --- Tile type IDs ---
const T_AIR := -1
const T_GRASS := 0
const T_DIRT := 1
const T_STONE := 2
const T_SAND := 3
const T_WOOD := 4
const T_LEAVES := 5
const T_WATER := 6
const T_COPPER := 7
const T_IRON := 8
const T_ROCK := 9
const T_SNOW := 10
const T_ROAD := 11
const T_GRAVEL := 12
const T_GOLD := 13
const T_CRYSTAL := 14
const T_OBSIDIAN := 15
const T_BEDROCK := 16
const T_MOSS_STONE := 17
const T_DARK_STONE := 18
const T_DEEP_STONE := 19
const T_CAVE_GRAVEL := 20
const T_GLOW_MUSHROOM := 21
const T_CRYSTAL_FORMATION := 22
const T_LAVA := 23
const T_COPPER_EXPOSED := 24
const T_IRON_EXPOSED := 25
const T_GOLD_EXPOSED := 26
const T_CRYSTAL_EXPOSED := 27
const T_OBSIDIAN_EXPOSED := 28

# A placeable light source. Deliberately NOT in TileGenerator.TYPES: cave_probe
# asserts that list holds exactly 29 types, and a torch is a prop drawn on top
# of the world mesh rather than a block of terrain, so it gets its own atlas
# cell instead (see WorldRenderer).
const T_TORCH := 29

# --- Sun / lighting ---
const SUN_DIR := Vector2(-0.5524, -0.8336)
const SUN_COLOR := Color(1.0, 0.96, 0.88)
const SUN_INTENSITY := 0.35
const AMBIENT_TINT := Color(0.72, 0.78, 0.92)
const SKY_COLOR := Color(0.16, 0.22, 0.34)
const CAVE_DARKEN := 0.55	# multiply factor for tiles deep underground

# Underground backdrop. Blended by view Z between BG_FADE_TOP_Z and
# BG_FADE_BOTTOM_Z so a cave shows a void instead of sky-blue clear color.
const BG_FADE_TOP_Z := 890
const BG_FADE_BOTTOM_Z := 700
const CAVE_BG_MID := Color(0.043, 0.071, 0.149)
const CAVE_BG_DEEP := Color(0.020, 0.020, 0.063)

# Depth-darkening curve. Fits surface 1.00, z=700 ~0.35, z=400 ~0.21, floor 0.15.
const DARKNESS_SPAN := 740.0
const DARKNESS_FLOOR := 0.15
const DARKNESS_CURVE := 0.238

# --- Cave carving ---
const CAVE_TUNNEL_THRESHOLD := 0.048		# |noise| below this becomes air
const CAVE_WARP_AMPLITUDE := 8.0
const CAVE_VERTICAL_COMPRESS := 0.8	# <1 flattens chambers into wide rooms
const CAVE_SURFACE_CAP := 3			# never carve the top N tiles of a column
const CAVE_ENTRANCE_CHANCE := 0.10
const CAVE_ENTRANCE_ORIGIN_GUARD := 8	# no entrance this close to spawn
const CAVE_ENTRANCE_DEPTH := 3		# entrance shaft depth
const CAVE_CEILING_MOSS := true
const CAVE_CEILING_MOSS_CHANCE := 0.35

# --- Cave systems (Phase 7.8) ---
# Four overlapping fields replace the single carve noise. Frequency sets the
# feature size and the threshold sets how much of the field opens up, so one
# coarse high-threshold field gives caverns and a fine low one gives tunnels.
# cave_size_at() reports which system owns a cell, so consumers never have to
# guess the system from a tile id.
const CAVE_NONE := 0
const CAVE_POCKET := 1
const CAVE_TUNNEL := 2
const CAVE_CHAMBER := 3
const CAVE_CAVERN := 4

const CAVE_POCKET_FREQ := 0.12
const CAVE_POCKET_THRESHOLD := 0.007
const CAVE_TUNNEL_FREQ := 0.06
const CAVE_CHAMBER_FREQ := 0.03
const CAVE_CHAMBER_THRESHOLD := 0.020
const CAVE_CHAMBER_MIN_DEPTH := 50
const CAVE_CAVERN_FREQ := 0.012
const CAVE_CAVERN_THRESHOLD := 0.007
const CAVE_CAVERN_MIN_DEPTH := 200

# Chamber features key off a coarse cell, so one room gets one cluster, one lake
# and one chest roll however many tiles it spans.
const CAVE_CELL := 32
const CAVE_CLUSTER_CHANCE := 0.15
const CAVE_CLUSTER_ORE_RATIO := 0.70
const CAVE_CLUSTER_PLATE_SHARE := 0.6
const CAVE_LAKE_CHANCE := 0.10
const CAVE_LAKE_DEPTH_MIN := 300
const CAVE_LAKE_DEPTH_MAX := 500
const CAVE_LAKE_DEEP_CHANCE := 0.5
const CAVE_CHEST_CHANCE := 0.005
const CAVE_CHEST_OPENED := 1

# --- Cave biome bands (depth below the local surface, not absolute Z) ---
const CAVE_STONE_START_DEPTH := 20
const CAVE_CRYSTAL_DEPTH_MIN := 250
const CAVE_CRYSTAL_DEPTH_MAX := 500
const CAVE_CRYSTAL_CHANCE := 0.05
const CAVE_MUSHROOM_DEPTH_MIN := 500
const CAVE_MUSHROOM_DEPTH_MAX := 700
const CAVE_MUSHROOM_CHANCE := 0.03
const CAVE_DEEP_DEPTH := 500
const CAVE_LAVA_DEPTH_MIN := 700
const CAVE_LAVA_DEPTH_MAX := 900
const CAVE_LAVA_CHANCE := 0.04

# --- Tile palettes ---
const PALETTES := {
	T_GRASS:	{ "top": Color(0.34, 0.60, 0.26), "side": Color(0.22, 0.38, 0.17) },
	T_DIRT:		{ "top": Color(0.52, 0.36, 0.22), "side": Color(0.34, 0.22, 0.13) },
	T_STONE:	{ "top": Color(0.50, 0.52, 0.56), "side": Color(0.32, 0.34, 0.38) },
	T_SAND:		{ "top": Color(0.86, 0.78, 0.55), "side": Color(0.62, 0.56, 0.38) },
	T_WOOD:		{ "top": Color(0.46, 0.30, 0.18), "side": Color(0.30, 0.20, 0.12) },
	T_LEAVES:	{ "top": Color(0.26, 0.50, 0.22), "side": Color(0.16, 0.34, 0.14) },
	T_WATER:	{ "top": Color(0.22, 0.46, 0.80), "side": Color(0.14, 0.30, 0.60) },
	T_COPPER:	{ "top": Color(0.74, 0.50, 0.34), "side": Color(0.50, 0.32, 0.20) },
	T_IRON:		{ "top": Color(0.72, 0.72, 0.76), "side": Color(0.48, 0.48, 0.52) },
	T_ROCK:		{ "top": Color(0.58, 0.55, 0.50), "side": Color(0.36, 0.34, 0.30) },
	T_SNOW:		{ "top": Color(0.94, 0.96, 1.00), "side": Color(0.72, 0.78, 0.88) },
	T_ROAD:		{ "top": Color(0.35, 0.33, 0.32), "side": Color(0.22, 0.20, 0.20) },
	T_GRAVEL:	{ "top": Color(0.44, 0.42, 0.40), "side": Color(0.28, 0.26, 0.25) },
	T_GOLD:		{ "top": Color(0.92, 0.76, 0.32), "side": Color(0.62, 0.50, 0.20) },
	T_CRYSTAL:	{ "top": Color(0.62, 0.82, 0.92), "side": Color(0.42, 0.60, 0.72) },
	T_OBSIDIAN: { "top": Color(0.20, 0.16, 0.30), "side": Color(0.12, 0.10, 0.20) },
	T_BEDROCK:	{ "top": Color(0.12, 0.10, 0.14), "side": Color(0.06, 0.05, 0.08) },
	T_MOSS_STONE:	{ "top": Color(0.353, 0.478, 0.227), "side": Color(0.227, 0.290, 0.165) },
	T_DARK_STONE:	{ "top": Color(0.290, 0.290, 0.322), "side": Color(0.165, 0.165, 0.196) },
	T_DEEP_STONE:	{ "top": Color(0.165, 0.165, 0.227), "side": Color(0.082, 0.082, 0.125) },
	T_CAVE_GRAVEL:	{ "top": Color(0.353, 0.333, 0.282), "side": Color(0.227, 0.208, 0.157) },
	T_GLOW_MUSHROOM:	{ "top": Color(0.910, 0.659, 0.439), "side": Color(0.541, 0.353, 0.227) },
	T_CRYSTAL_FORMATION: { "top": Color(0.494, 0.784, 0.910), "side": Color(0.290, 0.541, 0.690) },
	T_LAVA:		{ "top": Color(1.0, 0.353, 0.165), "side": Color(0.541, 0.125, 0.063) },
	# Exposed ore: the stone body with the vein showing through, tinted to the
	# metal so the two read apart at a glance in a dark tunnel.
	T_COPPER_EXPOSED:	{ "top": Color(0.404, 0.361, 0.353), "side": Color(0.243, 0.216, 0.212) },
	T_IRON_EXPOSED:		{ "top": Color(0.396, 0.404, 0.412), "side": Color(0.238, 0.243, 0.247) },
	T_GOLD_EXPOSED:		{ "top": Color(0.451, 0.416, 0.322), "side": Color(0.271, 0.250, 0.192) },
	T_CRYSTAL_EXPOSED:	{ "top": Color(0.373, 0.435, 0.475), "side": Color(0.224, 0.263, 0.286) },
	T_TORCH:		{ "top": Color(0.980, 0.650, 0.340), "side": Color(0.420, 0.280, 0.160) },
	T_OBSIDIAN_EXPOSED:	{ "top": Color(0.318, 0.294, 0.361), "side": Color(0.190, 0.176, 0.216) },
}

# --- Layer depth ranges (relative to surface Z of a column) ---
# These are OFFSETS from the column's surface Z (which is ~890-940)
const LAYER_DIRT_THICKNESS := 6		 # dirt extends Z-0 to Z-6 below surface
const LAYER_GRAVEL_THICKNESS := 10	 # gravel transition Z-6 to Z-16
# Below that is stone until Z 0

# --- Ore veins (depth-relative: offset below the column's surface Z) ---
# The surface varies MIN_SURFACE_Z..MAX_SURFACE_Z, so absolute Z bands would
# bias every ore toward one part of the world.
const ORE_REGION_SIZE := 32	# every ore seeds its veins inside a region this wide
const ORE_VEIN_MIN_SIZE := 1	# tiles in the smallest vein of any band
const ORE_VEIN_MAX_SIZE := 9	# tiles in the largest vein of any band
const ORE_VEIN_REACH := 2	# max offset from a vein anchor, in tiles
const ORE_BANDS := {
	# veins = veins per ORE_REGION_SIZE x ORE_REGION_SIZE column region. Deeper
	# bands get fewer and smaller veins, so rare ore stays a hunt while common
	# ore clusters thickly near the surface where the player can find it.
	# Veins are flat (one per x slot on a 2D slice). At most ORE_REGION_SIZE /
	# (2 * ORE_VEIN_REACH + 1) = 6 veins fit in a region.
	Constants.T_COPPER:	{ "depth_min": 5,	"depth_max": 50,	"veins": 3, "size_min": 5, "size_max": 9, "salt": 100 },
	Constants.T_IRON:	{ "depth_min": 30,	"depth_max": 120,	"veins": 3, "size_min": 4, "size_max": 8, "salt": 200 },
	Constants.T_GOLD:	{ "depth_min": 100,	"depth_max": 280,	"veins": 2, "size_min": 3, "size_max": 6, "salt": 300 },
	Constants.T_CRYSTAL:	{ "depth_min": 250,	"depth_max": 550,	"veins": 2, "size_min": 3, "size_max": 5, "salt": 400 },
	Constants.T_OBSIDIAN:	{ "depth_min": 500,	"depth_max": 950,	"veins": 1, "size_min": 2, "size_max": 4, "salt": 500 },
}

# --- Naming ---
const NAME := "Vortex"
const VERSION := "v0.1"


# ============================================================
#	Helpers
# ============================================================

# Exposed variants are the same rock with the vein breaking the surface. Mining
# one still yields the ore, so the tile -> item map points at the buried item.
const EXPOSED_FOR_ORE := {
	T_COPPER: T_COPPER_EXPOSED,
	T_IRON: T_IRON_EXPOSED,
	T_GOLD: T_GOLD_EXPOSED,
	T_CRYSTAL: T_CRYSTAL_EXPOSED,
	T_OBSIDIAN: T_OBSIDIAN_EXPOSED,
}


static func exposed_variant(ore: int) -> int:
	return int(EXPOSED_FOR_ORE.get(ore, T_AIR))


# ============================================================
#	Mining hardness (seconds)
# ============================================================
# How long a tile takes to break when the mouse is held on it. Softer surface
# blocks fall away quickly so digging up and down feels responsive; the deep
# stone and obsidian are slow enough to make ore worth prospecting for.
# INF marks a tile that never breaks.
const INF := -1.0

const HARDNESS := {
	T_GRASS: 0.30,
	T_DIRT: 0.35,
	T_SAND: 0.30,
	T_SNOW: 0.30,
	T_ROAD: 0.30,
	T_GRAVEL: 0.40,
	T_WOOD: 0.60,
	T_LEAVES: 0.15,
	T_CAVE_GRAVEL: 0.50,
	T_MOSS_STONE: 0.90,
	T_ROCK: 0.80,
	T_STONE: 0.80,
	T_DARK_STONE: 1.00,
	T_DEEP_STONE: 1.00,
	T_COPPER: 1.20, T_COPPER_EXPOSED: 1.20,
	T_IRON: 1.20, T_IRON_EXPOSED: 1.20,
	T_GOLD: 1.20, T_GOLD_EXPOSED: 1.20,
	T_CRYSTAL: 1.50, T_CRYSTAL_EXPOSED: 1.50,
	T_CRYSTAL_FORMATION: 1.50,
	T_OBSIDIAN: 2.00, T_OBSIDIAN_EXPOSED: 2.00,
	T_GLOW_MUSHROOM: 0.20,
	T_TORCH: 0.10,
	# Unbreakable. is_breakable() already reports these as false; the entry
	# here keeps the mining code from needing a second special case.
	T_BEDROCK: INF,
	T_LAVA: INF,
	T_WATER: INF,
}


# Lowest pickaxe tier that can mine a tile. Anything not listed is tier 0, so
# the bare hand can still dig dirt, stone and wood (slowly) and the game can
# always be started. Tiers: 0 hand, 1 wood, 2 copper, 3 iron, 4 gold.
const MIN_TIER := {
	T_COPPER: 1, T_COPPER_EXPOSED: 1,
	T_IRON: 1, T_IRON_EXPOSED: 1,
	T_GOLD: 2, T_GOLD_EXPOSED: 2,
	T_CRYSTAL: 3, T_CRYSTAL_EXPOSED: 3, T_CRYSTAL_FORMATION: 3,
	T_OBSIDIAN: 4, T_OBSIDIAN_EXPOSED: 4,
}
const TIER_NAMES := ["Hand", "Wooden", "Copper", "Iron", "Gold"]


static func min_tier(tile: int) -> int:
	return int(MIN_TIER.get(tile, 0))


# Which tool kind speeds up breaking this tile.
static func tool_kind_for(tile: int) -> String:
	if tile == T_WOOD or tile == T_LEAVES:
		return "axe"
	return "pickaxe"


# Seconds to break this tile, or INF when it never breaks. An unknown tile
# falls back to a middling value rather than being unbreakable by accident.
static func hardness(tile: int) -> float:
	if HARDNESS.has(tile):
		return float(HARDNESS[tile])
	return 0.80


static func has_palette(tile: int) -> bool:
	return PALETTES.has(tile)


static func top_color(tile: int) -> Color:
	var p = PALETTES.get(tile, null)
	if p == null:
		return Color.MAGENTA
	return p["top"] as Color


static func side_color(tile: int) -> Color:
	var p = PALETTES.get(tile, null)
	if p == null:
		return Color.MAGENTA
	return p["side"] as Color


static func is_solid(tile: int) -> bool:
	if tile == T_AIR or tile == T_LEAVES or tile == T_WATER:
		return false
	# A torch is a prop standing in the world, not a block: the player walks
	# through it and it never becomes load-bearing terrain.
	if tile == T_TORCH:
		return false
	return true


static func is_breakable(tile: int) -> bool:
	if tile == T_AIR: return false
	if tile == T_WATER: return false
	if tile == T_BEDROCK: return false
	if tile == T_LAVA: return false
	return true


static func tile_name(tile: int) -> String:
	match tile:
		T_AIR: return "Air"
		T_GRASS: return "Grass"
		T_DIRT: return "Dirt"
		T_STONE: return "Stone"
		T_SAND: return "Sand"
		T_WOOD: return "Wood"
		T_LEAVES: return "Leaves"
		T_WATER: return "Water"
		T_COPPER: return "Copper"
		T_IRON: return "Iron"
		T_ROCK: return "Rock"
		T_SNOW: return "Snow"
		T_ROAD: return "Road"
		T_GRAVEL: return "Gravel"
		T_GOLD: return "Gold"
		T_CRYSTAL: return "Crystal"
		T_OBSIDIAN: return "Obsidian"
		T_BEDROCK: return "Bedrock"
		T_MOSS_STONE: return "Moss Stone"
		T_DARK_STONE: return "Dark Stone"
		T_DEEP_STONE: return "Deep Stone"
		T_CAVE_GRAVEL: return "Cave Gravel"
		T_GLOW_MUSHROOM: return "Glow Mushroom"
		T_CRYSTAL_FORMATION: return "Crystal Formation"
		T_LAVA: return "Lava"
		T_COPPER_EXPOSED: return "Copper in Stone"
		T_IRON_EXPOSED: return "Iron in Stone"
		T_GOLD_EXPOSED: return "Gold in Stone"
		T_CRYSTAL_EXPOSED: return "Crystal in Stone"
		T_TORCH: return "Torch"
		T_OBSIDIAN_EXPOSED: return "Obsidian in Stone"
	return "Unknown"


# ============================================================
#	2D side-view coordinate mapping
# ============================================================
# X runs left/right across the screen, Z runs bottom to top. Screen Y is
# inverted so higher Z is further up the screen, and one Z level is exactly
# one TILE_H tall — there is no elevation compression and no second grid axis.

# Top-left corner of tile (x, z) in screen space.
static func tile_to_screen(x: int, z: int) -> Vector2:
	return Vector2(float(x) * float(TILE_W), -float(z) * float(TILE_H))


# Tile containing a screen point. The inverse of tile_to_screen() for the tile's
# top-left corner. A tile spans y from -z*TILE_H down to -(z-1)*TILE_H, so the
# Z lookup ceils: the shared edge between two tiles belongs to the lower one.
static func screen_to_tile(screen: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(screen.x / float(TILE_W))),
		int(ceil(-screen.y / float(TILE_H))),
	)


# Screen rect covered by tile (x, z) — a plain square, no diamond.
static func tile_rect(x: int, z: int) -> Rect2:
	return Rect2(tile_to_screen(x, z), Vector2(float(TILE_W), float(TILE_H)))


# DEPRECATED — kept so leftover isometric call sites still compile. Returns
# Vector2.ZERO rather than a projection; nothing in the 2D path calls it.
static func iso_to_screen(_x: int, _y: int, _z: int) -> Vector2:
	return Vector2.ZERO


# DEPRECATED — see iso_to_screen(). Kept as a stub for the same reason.
static func screen_to_iso(_screen: Vector2) -> Vector2:
	return Vector2.ZERO


# Multiplier for how dark a tile should be based on its depth.
# Surface is fully lit, bedrock is 15% brightness. The curve is a power law so
# the first few hundred tiles below the surface darken fast, then it flattens
# instead of fading forever.
static func depth_darken(z: int) -> float:
	var d: float = clampf(
		(float(MAX_SURFACE_Z) - float(z)) / DARKNESS_SPAN, 0.0, 1.0
	)
	var factor: float = 1.0 - (1.0 - DARKNESS_FLOOR) * pow(d, DARKNESS_CURVE)
	return clampf(factor, DARKNESS_FLOOR, 1.0)


# Backdrop behind the tile mesh. Sits under everything, so an open cave shows a
# void instead of the sky-blue clear color. Blended on the view Z the player
# is actually looking at, not per tile.
static func background_color_for_z(z: int) -> Color:
	if z >= BG_FADE_TOP_Z:
		return SKY_COLOR
	if z <= BG_FADE_BOTTOM_Z:
		return CAVE_BG_DEEP
	var t: float = float(z - BG_FADE_BOTTOM_Z) / float(BG_FADE_TOP_Z - BG_FADE_BOTTOM_Z)
	# Two stops so the void darkens fast and the last stretch eases into sky.
	return CAVE_BG_DEEP.lerp(CAVE_BG_MID, minf(t * 2.0, 1.0)).lerp(SKY_COLOR, maxf((t - 0.5) * 2.0, 0.0))


# DEPRECATED — the isometric top-face sun term. In a flat 2D side-view there is
# no top face to catch light, so this passes the colour through untouched. Kept
# as a stub so leftover call sites still compile; use tile_shade() instead.
static func apply_top_sun(color: Color, _z: int, _neighbor_z_up_left: int) -> Color:
	return color


# Modulate for one flat tile face. Depth darkening is the only light term: a
# 2D tile has a single visible face, so there is no neighbour-relative sun
# difference to compute.
static func tile_shade(z: int) -> Color:
	var depth := depth_darken(z)
	return Color(depth, depth, depth)


static func apply_side_sun(color: Color, z: int) -> Color:
	var depth_mul := depth_darken(z)
	var shade := 0.62 * depth_mul
	var tinted := color.lerp(AMBIENT_TINT, 0.30)
	return Color(tinted.r * shade, tinted.g * shade, tinted.b * shade, color.a)