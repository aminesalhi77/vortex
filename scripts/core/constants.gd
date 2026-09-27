class_name Constants
extends RefCounted

# ============================================================
#	Vortex — global constants
# ============================================================
#	Everything the world uses: dimensions, tile sizes, colors,
#	and sun direction. Change values here to tune the game.
# ============================================================

# --- World size ---
const MAP_W := 64
const MAP_H := 64

# --- Isometric tile dimensions ---
const TILE_W := 64		# diamond width in pixels
const TILE_H := 32		# diamond height in pixels
const TILE_ELEV := 10	# screen pixels per 1 unit of height

# --- Height range ---
const MIN_HEIGHT := 0
const MAX_HEIGHT := 14	 # highest peak sits 14 * TILE_ELEV = 140 px above base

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

# --- Sun / lighting ---
# Sun comes from top-left, a bit high. Shadows fall to bottom-right.
# Pre-computed: Vector2(-0.55, -0.83).normalized()
const SUN_DIR := Vector2(-0.5524, -0.8336)
const SUN_COLOR := Color(1.0, 0.96, 0.88)
const SUN_INTENSITY := 0.35
const AMBIENT_TINT := Color(0.72, 0.78, 0.92)
const SKY_COLOR := Color(0.16, 0.22, 0.34)

# --- Tile palettes ---
# top  = the diamond face you see from above
# side = the "cliff" face when a taller tile is next to a shorter one
# When null, that tile type has no side rendering (like air or water)
const PALETTES := {
	T_GRASS:  { "top": Color(0.34, 0.60, 0.26), "side": Color(0.22, 0.38, 0.17) },
	T_DIRT:	  { "top": Color(0.52, 0.36, 0.22), "side": Color(0.34, 0.22, 0.13) },
	T_STONE:  { "top": Color(0.50, 0.52, 0.56), "side": Color(0.32, 0.34, 0.38) },
	T_SAND:	  { "top": Color(0.86, 0.78, 0.55), "side": Color(0.62, 0.56, 0.38) },
	T_WOOD:	  { "top": Color(0.46, 0.30, 0.18), "side": Color(0.30, 0.20, 0.12) },
	T_LEAVES: { "top": Color(0.26, 0.50, 0.22), "side": Color(0.16, 0.34, 0.14) },
	T_WATER:  { "top": Color(0.22, 0.46, 0.80), "side": Color(0.14, 0.30, 0.60) },
	T_COPPER: { "top": Color(0.74, 0.50, 0.34), "side": Color(0.50, 0.32, 0.20) },
	T_IRON:	  { "top": Color(0.72, 0.72, 0.76), "side": Color(0.48, 0.48, 0.52) },
	T_ROCK:	  { "top": Color(0.58, 0.55, 0.50), "side": Color(0.36, 0.34, 0.30) },
	T_SNOW:	  { "top": Color(0.94, 0.96, 1.00), "side": Color(0.72, 0.78, 0.88) },
	T_ROAD:	  { "top": Color(0.35, 0.33, 0.32), "side": Color(0.22, 0.20, 0.20) },
}

# --- Naming ---
const NAME := "Vortex"
const VERSION := "v0.1"
const WINDOW_TITLE := "Vortex"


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


# Returns true if the tile type blocks sight/movement
static func is_solid(tile: int) -> bool:
	if tile == T_AIR or tile == T_LEAVES or tile == T_WATER:
		return false
	return true


# Returns true if the tile can be dug
static func is_breakable(tile: int) -> bool:
	if tile == T_AIR:
		return false
	if tile == T_WATER:
		return false
	if tile == T_ROAD:
		return true
	return true


# Convert isometric grid coords to screen position
# (x, y, h) → screen pixel position of the tile's TOP FACE CENTER
static func iso_to_screen(x: int, y: int, h: int) -> Vector2:
	var sx := float(x - y) * float(TILE_W) * 0.5
	var sy := float(x + y) * float(TILE_H) * 0.5 - float(h) * float(TILE_ELEV)
	return Vector2(sx, sy)


# Convert screen position back to approximate grid (ignoring height)
# Used for mouse picking. Height is resolved by the caller.
static func screen_to_iso(screen: Vector2) -> Vector2:
	var sx := screen.x / (float(TILE_W) * 0.5)
	var sy := screen.y / (float(TILE_H) * 0.5)
	var x := (sy + sx) * 0.5
	var y := (sy - sx) * 0.5
	return Vector2(x, y)


# Warmer / cooler tint based on tile height — makes peaks feel sunlit
static func height_tint(h: int) -> Color:
	var t := float(h) / float(MAX_HEIGHT)
	# Higher tiles are warmer (catching more sun), lower are cooler
	var warm := Color(1.05, 1.00, 0.92)
	var cool := Color(0.82, 0.88, 1.00)
	return cool.lerp(warm, t)


# Shade a tile's top face by how much sun it receives
# Slope-aware — a tile higher than its top-left neighbor catches more sun
static func apply_top_sun(color: Color, h: int, neighbor_h_up_left: int) -> Color:
	var diff := float(h - neighbor_h_up_left)
	var shade := clampf(1.0 + diff * 0.06 + SUN_INTENSITY * 0.4, 0.6, 1.35)
	var tinted := color.lerp(SUN_COLOR, 0.15 * SUN_INTENSITY)
	return Color(tinted.r * shade, tinted.g * shade, tinted.b * shade, color.a)


# Shade a tile's side face — always darker than the top
static func apply_side_sun(color: Color, h: int) -> Color:
	var shade := 0.62 + float(h) / float(MAX_HEIGHT) * 0.15
	var tinted := color.lerp(AMBIENT_TINT, 0.35)
	return Color(tinted.r * shade, tinted.g * shade, tinted.b * shade, color.a)