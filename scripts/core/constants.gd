class_name Constants
extends RefCounted

# ============================================================
#	Vortex — global constants
# ============================================================

# --- World size ---
const MAP_W := 48
const MAP_H := 48
const WORLD_DEPTH := 1024

# --- Surface height range (Z levels near the top of the world) ---
const MIN_SURFACE_Z := 890
const MAX_SURFACE_Z := 940
const BEDROCK_Z := 0

# --- Isometric tile dimensions ---
const TILE_W := 64
const TILE_H := 32
const TILE_ELEV := 14	# screen pixels per Z level

# --- Chunk settings ---
const CHUNK_X := 16	   # columns per chunk in X
const CHUNK_Y := 16	   # columns per chunk in Y
const CHUNK_Z := 32	   # tile rows per chunk in depth
const LOAD_RADIUS_X := 2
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

# --- Sun / lighting ---
const SUN_DIR := Vector2(-0.5524, -0.8336)
const SUN_COLOR := Color(1.0, 0.96, 0.88)
const SUN_INTENSITY := 0.35
const AMBIENT_TINT := Color(0.72, 0.78, 0.92)
const SKY_COLOR := Color(0.16, 0.22, 0.34)
const CAVE_DARKEN := 0.55	# multiply factor for tiles deep underground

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
}

# --- Layer depth ranges (relative to surface Z of a column) ---
# These are OFFSETS from the column's surface Z (which is ~890-940)
const LAYER_DIRT_THICKNESS := 6		 # dirt extends Z-0 to Z-6 below surface
const LAYER_GRAVEL_THICKNESS := 10	 # gravel transition Z-6 to Z-16
# Below that is stone until Z 0

# --- Ore placement (absolute Z ranges) ---
const ORE_COPPER := { "z_min": 860, "z_max": 890, "chance": 0.03 }
const ORE_IRON	 := { "z_min": 780, "z_max": 860, "chance": 0.025 }
const ORE_GOLD	 := { "z_min": 620, "z_max": 780, "chance": 0.012 }
const ORE_CRYSTAL := { "z_min": 300, "z_max": 620, "chance": 0.008 }
const ORE_OBSIDIAN := { "z_min": 100, "z_max": 300, "chance": 0.006 }

# --- Naming ---
const NAME := "Vortex"
const VERSION := "v0.1"


# ============================================================
#	Helpers
# ============================================================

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
	return true


static func is_breakable(tile: int) -> bool:
	if tile == T_AIR: return false
	if tile == T_WATER: return false
	if tile == T_BEDROCK: return false
	return true


# Convert isometric grid coords to screen position
static func iso_to_screen(x: int, y: int, z: int) -> Vector2:
	var sx := float(x - y) * float(TILE_W) * 0.5
	var sy := float(x + y) * float(TILE_H) * 0.5 - float(z) * float(TILE_ELEV)
	return Vector2(sx, sy)


# Approximate reverse — find the (x,y) column under a screen point,
# ignoring Z. The caller resolves Z by finding the top solid tile
# in that column.
static func screen_to_iso(screen: Vector2) -> Vector2:
	var sx := screen.x / (float(TILE_W) * 0.5)
	var sy := screen.y / (float(TILE_H) * 0.5)
	var x := (sy + sx) * 0.5
	var y := (sy - sx) * 0.5
	return Vector2(x, y)


# Multiplier for how dark a tile should be based on its depth.
# Surface is fully lit, bedrock is 45% brightness.
static func depth_darken(z: int) -> float:
	var t: float = clampf(float(z) / float(MAX_SURFACE_Z), 0.0, 1.0)
	return lerpf(CAVE_DARKEN, 1.0, t)


# Shade a tile's top face by how much sun it receives
static func apply_top_sun(color: Color, z: int, neighbor_z_up_left: int) -> Color:
	var diff := float(z - neighbor_z_up_left)
	var depth_mul := depth_darken(z)
	var shade := clampf((1.0 + diff * 0.05) * depth_mul, 0.3, 1.2)
	var tinted := color.lerp(SUN_COLOR, 0.12 * SUN_INTENSITY)
	return Color(tinted.r * shade, tinted.g * shade, tinted.b * shade, color.a)


static func apply_side_sun(color: Color, z: int) -> Color:
	var depth_mul := depth_darken(z)
	var shade := 0.62 * depth_mul
	var tinted := color.lerp(AMBIENT_TINT, 0.30)
	return Color(tinted.r * shade, tinted.g * shade, tinted.b * shade, color.a)