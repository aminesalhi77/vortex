class_name WorldRenderer
extends Node2D

# ============================================================
#	World renderer — flat 2D side-view, block meshes
# ============================================================
# Every tile is one flat TILE_W x TILE_H square; there is no diamond, no
# elevation offset and no side wall. The tiles are grouped into BLOCK x BLOCK
# blocks, and each block is one ArrayMesh that is built once and kept until a
# tile inside it changes. Walking rebuilds nothing:
#
#   - the light around the player is a shader uniform, not vertex colour;
#   - the tile light grid (torch, lava, glow mushroom, crystal) is a texture
#     the shader samples, one texel per tile;
#   - the underground view band is a shader uniform that discards per pixel;
#   - a block's tiles are read once into a reusable buffer, so the noise world
#     generator runs once per block instead of once per rebuild;
#   - blocks scrolling into view are warmed a few rows per frame inside a time
#     budget, and blocks scrolling away are freed.
#
# A tile edit drops only the block it landed in and the eight neighbours whose
# autotile masks read across the border; they rebuild on the next frame.

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H

# --- Block meshes ---
# Tiles per block edge. A block is the unit of geometry and of tile caching:
# 16 tiles of 16px is a 256px square, so a screen holds a handful of blocks.
const BLOCK := 16
# One tile of ring kept around every block, because a tile's autotile mask
# reads its four neighbours and at a block border those live next door.
const RING := 1
const TILE_STRIDE := BLOCK + 2 * RING
const BLOCK_TILE_COUNT := TILE_STRIDE * TILE_STRIDE
# Blocks around the screen that are pre-built so scrolling never shows a gap.
const PREBUILD_MARGIN := 1
# Time per frame spent preparing off-screen blocks. Filling a block's tile
# buffer the first time costs ~3 ms (noise), so it is spread over frames one row
# at a time; a block whose tiles are already buffered costs well under 1 ms.
const PREBUILD_BUDGET_MS := 3.0
# Blocks further than this (in blocks) outside the screen are freed.
const EVICT_MARGIN := 4
# Tiles of light map kept outside the screen, so a torch just off camera lights
# the visible edge instead of popping in the moment it is stepped on.
# LIGHT_MARGIN is derived from LIGHT_CHUNKS / LIGHT_MIN_INTERVAL and is declared
# with them, under "Amortized light sweep" below.

# Atlas layout: one atlas slot per tile type x 16 merge masks x 3 jitters, each a
# single 16x16 cell. Columns are chosen in _build_atlas() from the width the
# atlas ends up with — the piece sheets can force it far wider than 32 cells,
# and laying terrain out at a fixed 32 wide left three quarters of the image
# transparent while still paying for it in VRAM. A static var rather than a
# const because it is decided at build time; nothing reads it before
# _build_atlas() has run.
static var ATLAS_COLS: int = 32
const VARIANT_COUNT := 3
const MASK_COUNT := TileGenerator.MASK_COUNT
const CELLS_PER_TILE := MASK_COUNT * VARIANT_COUNT
# Derived from TileGenerator so adding a tile type needs no edit here. This is a
# static var rather than a const because Array.size() is a call, and GDScript
# only folds literal arithmetic into a const expression.
static var TILE_COUNT: int = TileGenerator.TYPES.size()

# --- Underground visibility cull ---
# The band is a pair of shader uniforms: everything outside it is discarded per
# pixel in TILE_SHADER_CODE. The top of the band follows the camera (so the sky
# and the landscape above stop being drawn once the player is properly
# underground) and the bottom is a fixed headroom below the player.
#
# CULL_NEAR_DEPTH, CULL_DEEP_DEPTH, CULL_DEEP_HEADROOM and a separate
# surface/mid headroom pair all existed for a three-tier version of this cull
# that was never built: cull_top_for() took maxi(CULL_SURFACE_HEADROOM,
# CULL_MID_HEADROOM) of two constants that were both 60, and the other three
# had no references at all.
const CULL_HEADROOM := 60
const CULL_BELOW := 60

# The column the cull is measured against, set from the player's position.
var player_x: int = 0

var world: WorldData
var chunk_manager: ChunkManager

var view_x_min: int = 0
var view_x_max: int = 64
var view_z_min: int = 0
var view_z_max: int = 64

var last_drawn_version: int = -1
var needs_redraw: bool = false

var _atlas: ImageTexture
var _cell_uv: Dictionary = {}
var _furniture_tex: Dictionary = {}
var _atlas_size: Vector2i = Vector2i.ZERO

# --- Smooth blocks (task 13) ---
# Blocks are drawn from baked pieces so touching blocks read as one shape:
# rounded outside corners, filled steps, ragged borders between materials.
# Drawing only — collision and mining still see full squares. See
# cline_tasks/smooth_blocks/ and SmoothRules.
const SMOOTH_BLOCKS := true
const PIECE_DIR := "res://assets/tiles/smooth/"
const PIECE_SHEET := Vector2i(256, 240)
const PIECE_SHEETS_PER_ROW := 8
# block id -> top-left of its piece sheet inside the atlas
var _piece_origin: Dictionary = {}
# SmoothRules.decide() result per 3x3 tile pattern. A decision depends only on
# the nine tiles (plus the strip profiles, which are rehashed per position), and
# the same patterns repeat everywhere, so this turns most decisions into one
# dictionary hit. Keyed by the nine tile ids packed into a single int.
var _smooth_memo: Dictionary = {}
# The 3x3 read scratch, held here instead of being a local: a fresh
# PackedInt32Array per cell was one heap allocation per tile on every block
# build, and a build covers thousands of cells. Nothing re-enters
# _push_smooth(), so a single shared buffer is safe.
var _smooth_ids: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
# Per-cell interior flag for the block being built right now, 1 = the cell and
# all 8 neighbours are the same tile, 0 = something differs. Rebuilt for every
# _build_block() call, so it can never go stale against an edit.
var _interior: PackedByteArray = PackedByteArray()
# The neighbourhood offsets, as constants so the loops below do not allocate a
# fresh array literal on every call either.
const SMOOTH_DZ: Array[int] = [1, 0, -1]
const SMOOTH_DX: Array[int] = [-1, 0, 1]
# Tile ids in use are 0..31 (29 torch, 30 planks, 31 stone brick) and the block
# catalog tops out at 121 blocks, so seven bits per id covers every id the game
# can produce. Nine of them is 63 bits: the whole neighbourhood packs into one
# signed 64-bit int, which keeps the memo lookup a single unboxed hash instead
# of a Vector3i Variant built on the hottest path in the block build.
const SMOOTH_KEY_BITS: int = 7
const SMOOTH_KEY_MASK: int = 0x7F
const SMOOTH_IDS: int = 9

# Autotile cache stats, filled in by _build_atlas and read by the debug overlay.
var autotile_build_ms: float = 0.0
var autotile_atlas_mb: float = 0.0
var autotile_cells: int = 0

# ============================================================
#	Light map
# ============================================================
# One RGB value per tile of the visible region, reused between rebuilds: the
# buffer is allocated once and refilled in place, never reallocated, because a
# fresh array every rebuild is exactly the per-frame allocation the skill doc
# warns about. Three floats per tile, row-major over the region.
var _light_buf: PackedFloat32Array = PackedFloat32Array()
var _light_region: Rect2i = Rect2i()
var _light_valid: bool = false
var light_rebuild_ms: float = 0.0
var light_sources: int = 0
# One byte per tile: 1 = solid, 0 = air. Drives per-tile falloff in _sweep().
var _solid_mask: PackedByteArray = PackedByteArray()
# top_solid per visible column, filled once per rebuild_light_sync and reused
# for every tile in that column. get_top_solid_z is memoised but a fresh
# column still costs one scan, so one call per column per rebuild.
var _top_solid_col: Dictionary = {}
# Sun level (day = 1.0, night = ~0.15). Static for now; the day/night
# task converts this to a tweening var.
const SUN_LEVEL := 1.0
# Falloff per tile-step, multiplied into each channel during the sweep.
# PART C3 / Terraria: air keeps ~0.91 per step, which puts a torch's useful
# reach at 15-20 tiles (0.91^15 = 0.24, 0.91^20 = 0.15). At 0.88 a torch was
# down to 0.15 by 15 tiles and read as a 10-12 tile light.
const AIR_FALLOFF := 0.91
# Solid keeps 0.40, NOT the ~0.60 of PART C3: PART B2 asks for 0.40 explicitly
# and PART C6's "near-black by 4 rows" needs it — 0.40^4 = 0.026, where
# 0.60^4 = 0.130 is still clearly visible. Do not raise this to 0.60 without
# re-reading both parts of the brief; they disagree with each other.
const SOLID_FALLOFF := 0.4

# The same grid staged for the GPU: RGB8, one texel per tile, nearest filtered.
# A byte buffer rather than per-pixel set_pixel calls, because this is uploaded
# again every time the map moves with the screen. Black until the first upload,
# so a frame drawn before the map exists is lit by the player light alone.
var _light_px: PackedByteArray = PackedByteArray()
var _light_tex: ImageTexture = null
var _light_last_w: int = 0
var _light_last_h: int = 0
# Set when a tile changed: the map has to be recomputed, not just re-uploaded.
var _light_dirty: bool = true
var _redraw_t: float = 0.0	# throttle queue_redraw() to 20 Hz

# --- Amortized light sweep (task 44c) ---
# A full rebuild is spread across LIGHT_CHUNKS frames instead of blocking one
# frame for ~29 ms. There is nothing left to throttle once the work is amortized
# — a throttle would only add a stale window on top of the LIGHT_CHUNKS-frame
# one. The phases get a fixed share of the frames from the table below.
const LIGHT_CHUNKS := 10
const LIGHT_MIN_INTERVAL := 6	# min frames between two rebuilds started by a region move
# Tiles of light map kept outside the screen, so a torch just off camera lights
# the visible edge instead of popping in the moment it is stepped on — and, more
# importantly, so a tile scrolling into view is never outside the PRESENTED
# region. light_origin / light_size only move at _light_finish(), and the
# shader's sampler is repeat_disable (clamp to edge), so a tile past the stale
# region's edge inherits that edge texel's value until the next swap. The
# presented map can lag the camera by LIGHT_CHUNKS + LIGHT_MIN_INTERVAL frames
# (task 44c §1.6), and the player's top speed is about 10 tiles/second, so the
# margin has to cover that much travel plus a tile of slack.
const LIGHT_LAG_FRAMES := LIGHT_CHUNKS + LIGHT_MIN_INTERVAL
const LIGHT_TILES_PER_SEC := 10.0
const LIGHT_MARGIN := int(ceil(LIGHT_TILES_PER_SEC * float(LIGHT_LAG_FRAMES) / 60.0)) + 2
# Frames each phase gets. Must sum to LIGHT_CHUNKS.
#   SCAN solid mask · SEED sky+emitters · FORWARD vertical column-strips ·
#   BACKWARD horizontal row-strips · FORWARD2 · BACKWARD2.
# PART C3: "once each, or twice each for corner coverage". Once each makes a
# cell's value k^(|dx| + |dz|) — the MANHATTAN distance — so a torch is a
# diamond with flat diagonals, and sun that entered a cave mouth and spread
# along the ceiling never descends to the floor because nothing runs after the
# horizontal pass. A second pair converges on the Euclidean shape and lets
# horizontally-spread light fall. The sweeps are order-dependent (each reads the
# previous one's output); the strips WITHIN a sweep are not, so the amortized
# result is still bit-identical to the single-shot one (probe check A3).
const LIGHT_PHASE_FRAMES: Array[int] = [1, 1, 2, 2, 2, 2]	# SCAN, SEED, FORWARD, BACKWARD, FORWARD2, BACKWARD2

enum LightPhase { IDLE, SCAN, SEED, FORWARD, BACKWARD, FORWARD2, BACKWARD2 }

var _light_phase: int = LightPhase.IDLE
var _light_step: int = 0			# strips of the current phase already done
# Cache for _light_rect(): recompute only when the camera's tile rect changes.
var _light_rect_last_cam: Vector2 = Vector2(-1e9, -1e9)
var _light_rect_last: Rect2i = Rect2i()
# The in-flight rebuild builds here; _light_buf keeps the last COMPLETE map.
var _light_work: PackedFloat32Array = PackedFloat32Array()
# The rect the in-flight rebuild is for. _light_region stays the rect the
# PRESENTED map is for until the swap.
var _light_work_region: Rect2i = Rect2i()
var _light_frames_since_start: int = 0	# for LIGHT_MIN_INTERVAL
# An edit that arrived mid-rebuild and could not be folded into the in-flight
# work. The rebuild runs to completion and this restarts it on the next frame,
# so a stream of edits can delay the presented map by at most one extra rebuild
# instead of starving it forever (bug B4, defect 1).
var _light_redo: bool = false
# Frames since the last rebuild started BY A REGION MOVE. Separate from
# _light_frames_since_start, which every _light_begin() resets: an edit must not
# push the camera-follow rebuild back by LIGHT_MIN_INTERVAL frames on top of its
# own cost (bug B4, defect 2).
var _light_frames_since_move: int = 0
var _light_work_usec: int = 0			# accumulated across the in-flight frames
# Stats for the debug overlay and the probe.
var light_frame_ms: float = 0.0
var light_rebuilds: int = 0

# Size of the region the light map was last built for. The tiles themselves are
# no longer copied here: a block's tile buffer already holds them, and
# _scan_region() reads those buffers straight into the light buffer.
var _region_size: Vector2i = Vector2i.ZERO

# Extra atlas cells beyond TYPES: props drawn on their own, not terrain. The
# torch is here rather than in TileGenerator.TYPES because it is a prop standing
# in a tile square, not a block of terrain: it must never autotile with the wall
# behind it, it is not solid, and it gets a single atlas cell instead of 16
# masks x 3 variants.
# Furniture tile IDs — drawn as PNG overlays on top of their base tile.
# Checked first in _draw_furniture_overlay() so we skip the item-registry
# lookup for the overwhelming majority of non-furniture tiles.
const FURNITURE_TILES: Array = [
	Constants.T_DOOR, Constants.T_IRON_DOOR, Constants.T_DOOR_OPEN,
	Constants.T_CHAIR, Constants.T_TABLE, Constants.T_CAMPFIRE,
	Constants.T_CANDLE, Constants.T_LANTERN, Constants.T_BED,
	Constants.T_CHEST, Constants.T_FURNACE, Constants.T_ANVIL,
	Constants.T_ALCHEMY_TABLE, Constants.T_LOOM, Constants.T_SAWMILL,
	Constants.T_WORKBENCH,
	Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
	Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
	Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL,
]

const EXTRA_TILES: Array = [
	Constants.T_TORCH,
	Constants.T_DOOR, Constants.T_IRON_DOOR, Constants.T_DOOR_OPEN,
	Constants.T_CHAIR, Constants.T_TABLE, Constants.T_CAMPFIRE,
	Constants.T_CANDLE, Constants.T_LANTERN, Constants.T_BED,
	Constants.T_CHEST, Constants.T_FURNACE, Constants.T_ANVIL,
	Constants.T_ALCHEMY_TABLE, Constants.T_LOOM, Constants.T_SAWMILL,
	Constants.T_WORKBENCH,
	Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
	Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
	Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL,
]

var _material: ShaderMaterial = null

# Vector2i(block_x, block_z) -> ArrayMesh, or null for a block with no tiles.
# A null entry still counts as built: the block has nothing to draw until one of
# its tiles changes, and _on_edit() drops it then.
var _blocks: Dictionary = {}
# The tiles a block covers plus its one-tile ring, so a tile and its four
# autotile neighbours are always answered from the same buffer. This is where
# the world generator runs: once per block, instead of once per mesh rebuild.
var _tile_blocks: Dictionary = {}
# Blocks part way through filling their tile buffer, spread over frames:
# Vector2i -> next row to fill, and Vector2i -> the buffer so far.
var _warming: Dictionary = {}
var _warming_buf: Dictionary = {}
# How much of WorldData's edit overlay has already been turned into block
# invalidations. WorldData only ever adds keys, so a count is enough.
var _edits_seen: int = 0
# Background-wall meshes (task 44c): Vector2i(block_x, block_z) -> wall ArrayMesh,
# or null for a block with no walls. Same BLOCK x BLOCK tiling and the same keys
# as _blocks; walls draw in their own pass BEHIND the blocks.
var _wall_blocks: Dictionary = {}
# How much of WorldData.wall_edits has already been turned into invalidations.
var _wall_edits_seen: int = 0
# Block streaming stats for the debug overlay.
var blocks_built_total: int = 0
var last_build_ms: float = 0.0

# Position of the light source in tile space; tiles far from it are dimmed on
# top of the depth shade.
var light_tile: Vector2 = Vector2.ZERO
const LIGHT_RADIUS := 8.0
# Floor for tiles outside the radius. 0.0 so the player's light fades cleanly
# to zero at the radius edge and hands over smoothly to the grid light.
const LIGHT_MIN := 0.0
# Highest value player_light_min may take. light_min is ADDITIVE across the
# whole radial term in TILE_SHADER_CODE (mul = light_min + (1 - light_min) * t * t),
# so it is a floor on EVERY pixel on screen, not just the ones outside the
# radius — and `light = max(vec3(mul), lamp)` then throws away every grid value
# below it. At 0.5 the propagated map is invisible and the underground never
# goes dark; that was bug B2. A race trait is allowed a modest nightsight, so
# the setter clamps here rather than refusing.
const PLAYER_LIGHT_MIN_MAX := 0.35
# Task 15f light hook (doc §1.4): the player's own light radius and dark floor
# (Vessari Inner Light, Hushed Nightsight...). Read-only; the light grid is unchanged.
var _player_light_radius: float = LIGHT_RADIUS
var player_light_radius: float:
	get:
		return _player_light_radius
	set(value):
		_player_light_radius = clampf(value, 0.0, 64.0)
var _player_light_min: float = LIGHT_MIN
var player_light_min: float:
	get:
		return _player_light_min
	set(value):
		_player_light_min = clampf(value, 0.0, PLAYER_LIGHT_MIN_MAX)

# Per-pixel lighting. The two light terms the CPU used to bake into vertex
# colours (the player's falloff and the tile light grid) are done here instead,
# which is what lets a block's mesh stay valid while the player walks past it.
# The math is deliberately the same as the CPU path it replaces — see
# _shade_for() — so nothing about the look changes, only when the work happens.
#
# %d is filled in with TILE_W and TILE_H, so the tile size is never a literal.
const TILE_SHADER_CODE := """
shader_type canvas_item;

uniform vec2 light_pos;
uniform float light_radius;
uniform float light_min;
uniform float band_top;
uniform float band_bottom;
uniform sampler2D light_tex : repeat_disable;
uniform vec2 light_origin;
uniform vec2 light_size;
// Dynamic lights (bosses, their lanterns and eyes): xy = tile pos, z = radius
// in tiles, w = strength; colour in dyn_c. w = 0 = unused slot.
uniform vec4 dyn_a[8];
uniform vec4 dyn_c[8];

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

void fragment() {
	if (world_pos.y < band_top || world_pos.y > band_bottom) {
		discard;
	}
	vec2 tile = vec2(floor(world_pos.x / %d.0), ceil(-world_pos.y / %d.0));
	// Player light: bright at the centre, fades smoothly to zero at the radius.
	float t = smoothstep(0.0, 1.0, 1.0 - distance(tile, light_pos) / light_radius);
	float mul = light_min + (1.0 - light_min) * t * t;
	// Propagated grid light: sky, torches, lava, glow mushrooms.
	vec2 uv = (tile - light_origin + vec2(0.5)) / light_size;
	vec3 lamp = texture(light_tex, uv).rgb;
	// Dynamic lights (bosses) still add on top.
	for (int i = 0; i < 8; i++) {
		vec4 L = dyn_a[i];
		if (L.w > 0.0) {
			float f = clamp(1.0 - distance(tile, L.xy) / L.z, 0.0, 1.0);
			lamp = max(lamp, dyn_c[i].rgb * f * L.w);
		}
	}
	vec3 calculated_light = max(vec3(mul), lamp);
	// Ambient floor so caves are never pitch black.
	vec3 ambient = vec3(0.02, 0.02, 0.05);
	vec3 light = max(ambient, calculated_light);
	COLOR = vec4(COLOR.rgb * light, COLOR.a);
}
"""


func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	TileGenerator.build()
	_build_atlas()

	var shader := Shader.new()
	shader.code = TILE_SHADER_CODE % [TILE_W, TILE_H]
	_material = ShaderMaterial.new()
	_material.shader = shader
	material = _material
	_update_uniforms()


# Kept for callers from before block meshes: there is no full rebuild to ask
# for any more, so this only marks the light map stale and repaints.
func request_redraw() -> void:
	needs_redraw = true
	_light_dirty = true
	queue_redraw()


# Throws every block away. Only needed if the tile art or the atlas changes.
func redraw_all() -> void:
	_blocks.clear()
	_tile_blocks.clear()
	_warming.clear()
	_warming_buf.clear()
	_wall_blocks.clear()
	# Every mesh is gone, so every edit has to be re-applied to the caches that
	# replace them. Leaving the watermarks ahead of a replaced (shrunken)
	# overlay would skip exactly the edits the rebuild needs.
	_edits_seen = 0
	_wall_edits_seen = 0
	_light_dirty = true
	queue_redraw()


func set_view_z(player_z: int, _underground: bool = false) -> void:
	# The band is a property of the player's own depth and the camera, not of
	# the world: the camera lags, and a band derived from it alone would leave
	# the screen empty mid-fall.
	var new_max: int = cull_top_for(player_z)
	var new_min: int = cull_bottom_for(player_z)
	new_max = mini(new_max, world.depth - 1)
	new_min = maxi(new_min, 0)
	if new_min > new_max:
		new_min = new_max
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		# The band is only two shader uniforms now, so moving it costs nothing:
		# no block is invalidated and nothing is rebuilt.


# Topmost level drawn for a player standing at player_z: a fixed headroom above
# them, or the top of the camera's own view, whichever is higher. The local
# surface is deliberately NOT consulted — the previous signature took a
# surface_z and never read it, and WorldData.get_surface_z() was being called
# every frame to feed a dead parameter.
func cull_top_for(player_z: int) -> int:
	var result: int = player_z + CULL_HEADROOM
	var cam := _camera()
	if cam != null:
		var half: float = get_viewport_rect().size.y * 0.5 / cam.zoom.y
		var top_y: float = cam.get_screen_center_position().y - half
		var camera_top_tile: int = int(floor(-top_y / float(TILE_H)))
		result = maxi(result, camera_top_tile + 2)
	return result


# Bottommost level drawn.
func cull_bottom_for(player_z: int) -> int:
	return player_z - CULL_BELOW


func _process(_delta: float) -> void:
	if chunk_manager == null or world == null:
		return
	last_drawn_version = chunk_manager.get_version()
	_poll_edits()
	_poll_wall_edits()
	_stream_blocks()
	_update_light()
	_update_uniforms()
	# Repainting is cheap now — one draw call per visible block — but throttle
	# it to 20 Hz so it doesn't burn the GPU every frame (helps Vulkan/GL
	# stability on older cards).
	_redraw_t += _delta
	if _redraw_t >= 0.05:
		_redraw_t = 0.0
		queue_redraw()


# The player's light and the view band are uniforms, so following the player
# costs two set_shader_parameter() calls and no geometry work at all. This is
# the whole point of the block renderer: walking used to dirty every visible
# tile's vertex colour, which meant rebuilding the entire visible mesh.
func _update_uniforms() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("light_pos", light_tile)
	_material.set_shader_parameter("light_radius", player_light_radius)
	_material.set_shader_parameter("light_min", player_light_min)
	# Tile z covers screen y from -z*TILE_H down to -(z-1)*TILE_H.
	_material.set_shader_parameter("band_top", -float(view_z_max) * float(TILE_H))
	_material.set_shader_parameter("band_bottom", -float(view_z_min - 1) * float(TILE_H))
	_push_dynamic_lights()


# ============================================================
#	Dynamic lights (task 14: bosses)
# ============================================================

# Up to MAX_DYN_LIGHTS moving lights. A light that is not refreshed for
# DYN_TTL seconds goes out by itself, so a freed boss never leaves one behind.
const MAX_DYN_LIGHTS := 8
const DYN_TTL := 0.3
var _dyn: Dictionary = {}
# Reused each frame so _push_dynamic_lights() does not allocate on the hot path.
var _dyn_a: PackedVector4Array = PackedVector4Array()
var _dyn_c: PackedVector4Array = PackedVector4Array()


func set_dynamic_light(key: String, tile_pos: Vector2, color: Color, radius: float, strength: float) -> void:
	_dyn[key] = [Vector4(tile_pos.x, tile_pos.y, maxf(radius, 0.5), strength), color, DYN_TTL]


func clear_dynamic_light(key: String) -> void:
	_dyn.erase(key)


func dynamic_light_count() -> int:
	return _dyn.size()


func _push_dynamic_lights() -> void:
	if _dyn_a.size() != MAX_DYN_LIGHTS:
		_dyn_a.resize(MAX_DYN_LIGHTS)
	if _dyn_c.size() != MAX_DYN_LIGHTS:
		_dyn_c.resize(MAX_DYN_LIGHTS)
	var dt: float = get_process_delta_time()
	var i: int = 0
	for key: Variant in _dyn.keys():
		var e: Array = _dyn[key]
		e[2] = float(e[2]) - dt
		if float(e[2]) <= 0.0:
			_dyn.erase(key)
			continue
		if i < MAX_DYN_LIGHTS:
			_dyn_a[i] = e[0]
			var col: Color = e[1]
			_dyn_c[i] = Vector4(col.r, col.g, col.b, 1.0)
			i += 1
	_material.set_shader_parameter("dyn_a", _dyn_a)
	_material.set_shader_parameter("dyn_c", _dyn_c)



# ============================================================
#	Atlas
# ============================================================

func _build_atlas() -> void:
	if _atlas != null:
		return
	var started: int = Time.get_ticks_usec()
	var cell := TILE_W
	var slots: int = TILE_COUNT + EXTRA_TILES.size()
	var total: int = slots * CELLS_PER_TILE
	var sheets: Dictionary = _load_piece_sheets() if SMOOTH_BLOCKS else {}
	var sheet_rows: int = int(ceil(float(sheets.size()) / float(PIECE_SHEETS_PER_ROW)))
	var atlas_w: int = maxi(cell * 32, PIECE_SHEET.x * mini(sheets.size(), PIECE_SHEETS_PER_ROW))
	# Terrain cells fill the whole width the piece sheets already forced on us.
	ATLAS_COLS = atlas_w / cell
	var rows: int = int(ceil(float(total) / float(ATLAS_COLS)))
	var img := Image.create(atlas_w, cell * rows + PIECE_SHEET.y * sheet_rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_atlas_size = img.get_size()
	_piece_origin.clear()
	var si: int = 0
	for bid: Variant in sheets.keys():
		var at := Vector2i((si % PIECE_SHEETS_PER_ROW) * PIECE_SHEET.x, cell * rows + (si / PIECE_SHEETS_PER_ROW) * PIECE_SHEET.y)
		var sheet: Image = sheets[bid]
		img.blit_rect(sheet, Rect2i(Vector2i.ZERO, PIECE_SHEET), at)
		_piece_origin[str(bid)] = at
		si += 1
	for t in TileGenerator.TYPES:
		var tile: int = t
		for v in VARIANT_COUNT:
			# Fit the source art to a full cell once, then derive all 16 merge
			# variants from that one fitted image. Fitting first matters: the
			# merge copies interior pixels out to the border, so running it on
			# the raw file would extrude transparent margin instead of material.
			var fitted: Image = _fit_to_cell(TileGenerator.base_image(tile, v))
			for m in MASK_COUNT:
				var mask: int = m
				var variant_img: Image = fitted.duplicate() as Image
				if not TileGenerator.is_image_tile(tile):
					TileGenerator.merge_edges(variant_img, mask)
				img.blit_rect(variant_img, Rect2i(0, 0, cell, cell), _cell_origin(tile, mask, v))
	# Props: already full-cell and transparent where empty, so they are blitted
	# as drawn rather than cropped, scaled and border-bled like terrain.
	for e in EXTRA_TILES:
		var prop: int = e
		var art: Image
		if prop == Constants.T_TORCH:
			art = TileGenerator.torch_image()
		else:
			# Furniture: draw a solid-coloured quad so it is visible in-world.
			art = Image.create(cell, cell, false, Image.FORMAT_RGBA8)
			var color: Color = Constants.PALETTES.get(prop, {}).get("top", Color(1, 1, 1))
			TileGenerator._fill_rect(art, 0, 0, cell - 1, cell - 1, color)
		img.blit_rect(art, Rect2i(0, 0, cell, cell), _cell_origin(prop, 0, 0))
	for t2 in TileGenerator.TYPES:
		var tile2: int = t2
		for v2 in VARIANT_COUNT:
			for m2 in MASK_COUNT:
				_cell_uv[_cell_key(tile2, m2, v2)] = _uv_of(tile2, m2, v2)
	for e2 in EXTRA_TILES:
		var prop2: int = e2
		_cell_uv[_cell_key(prop2, 0, 0)] = _uv_of(prop2, 0, 0)
	_atlas = ImageTexture.create_from_image(img)
	var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	# The atlas is the whole autotile cache plus the smooth-block piece sheets,
	# so its byte size is the number worth reporting: width * height * 4 for
	# RGBA8. Terrain cells are ATLAS_COLS wide, derived from the width above.
	var mb: float = float(_atlas_size.x * _atlas_size.y * 4) / (1024.0 * 1024.0)
	autotile_build_ms = ms
	autotile_atlas_mb = mb
	autotile_cells = total
	print("[Vortex] autotile atlas: %d cells in %d cols (%dx%d) %.1f MB in %.1f ms" % [
		total, ATLAS_COLS, _atlas_size.x, _atlas_size.y, mb, ms,
	])


# Pads a source tile out to a full TILE_W x TILE_H cell.
#
# The hand-made PNGs are 16x16 canvases whose art does not always reach the
# edges: dirt draws a 10x10 square inside its 16x16 file, so 157 of the 256
# pixels are transparent. Blitting that canvas verbatim drops the art into the
# cell at 1:1 and leaves the padding showing as a gap, which reads as a tile
# floating in the middle of its own square. Cropping to the used rect and
# blitting that into a fresh cell scales the art up to fill the tile instead.
#
# Nearest sampling keeps the pixel art crisp — bilinear would soften it, which
# defeats the point of drawing at 16px. A source that already fills its canvas
# is returned untouched, so an unpadded tile costs nothing.
func _fit_to_cell(src: Image) -> Image:
	var cell: Image = _crop_and_scale(src)
	return _bleed_border_alpha(cell)


# Trims a source tile to the art it actually contains and scales that art to
# fill a full TILE_W x TILE_H cell.
#
# The hand-made PNGs are 16x16 canvases whose art does not always reach the
# edges: dirt draws a 10x10 square inside its 16x16 file, so 157 of the 256
# pixels are transparent. Blitting that canvas verbatim drops the art into the
# cell at 1:1 and leaves the padding showing as a gap, which reads as a tile
# floating in the middle of its own square. Cropping to the used rect and
# blitting that into a fresh cell scales the art up to fill the tile instead.
#
# Nearest sampling keeps the pixel art crisp — bilinear would soften it, which
# defeats the point of drawing at 16px. A source that already fills its canvas
# is returned untouched, so an unpadded tile costs nothing.
func _crop_and_scale(src: Image) -> Image:
	if src.get_width() != TILE_W or src.get_height() != TILE_H:
		var scaled := Image.create(TILE_W, TILE_H, false, Image.FORMAT_RGBA8)
		scaled.fill(Color(0, 0, 0, 0))
		var fit := Rect2i(0, 0, mini(src.get_width(), TILE_W), mini(src.get_height(), TILE_H))
		scaled.blit_rect(src, fit, Vector2i.ZERO)
		return scaled
	var used: Rect2i = src.get_used_rect()
	if used.size.x >= TILE_W and used.size.y >= TILE_H:
		return src
	var crop := src.get_region(used)
	if crop.get_width() == TILE_W and crop.get_height() == TILE_H:
		return crop
	crop.resize(TILE_W, TILE_H, Image.INTERPOLATE_NEAREST)
	return crop


# Closes the transparent margin left around a tile's art so neighbours butt
# together instead of showing the background through the gap.
#
# The hand-made tiles are rounded blobs on a clear canvas, and cropping scales
# the rounding along with the art — dirt's corners come back still rounded and
# still transparent. Those clear corners read on screen as a dark seam around
# every tile, which is the grid VISION.md section 1 rules out.
#
# The fill starts from clear pixels touching the border and spreads only
# through connected clear regions, so it squares off the outer margin and stops
# there. Anything clear but enclosed by art stays clear: the gaps between the
# blades of a grass tile are interior, not margin, and filling them would turn
# the blades into a solid block.
func _bleed_border_alpha(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return img
	var out := img.duplicate() as Image
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	# visited marks a pixel already queued or filled, so the spread cannot loop.
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var queue: Array[Vector2i] = []
	for x in w:
		_seed_border(out, visited, queue, x, 0)
		_seed_border(out, visited, queue, x, h - 1)
	for y in h:
		_seed_border(out, visited, queue, 0, y)
		_seed_border(out, visited, queue, w - 1, y)
	# Neighbour order is fixed so a fill is deterministic across sessions.
	const STEPS: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		var donor: Color = _nearest_opaque(out, at)
		out.set_pixel(at.x, at.y, Color(donor.r, donor.g, donor.b, 1.0))
		for step in STEPS:
			var nx: int = at.x + step.x
			var ny: int = at.y + step.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var idx: int = ny * w + nx
			if visited[idx] == 1:
				continue
			if out.get_pixel(nx, ny).a >= 1.0:
				continue
			visited[idx] = 1
			queue.append(Vector2i(nx, ny))
	return out


# Queues a clear border pixel for filling, unless something already claimed it.
func _seed_border(img: Image, visited: PackedByteArray, queue: Array[Vector2i], x: int, y: int) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var idx: int = y * img.get_width() + x
	if visited[idx] == 1:
		return
	if img.get_pixel(x, y).a >= 1.0:
		return
	visited[idx] = 1
	queue.append(Vector2i(x, y))


# Closest fully opaque pixel to a position, found by expanding rings. Used as
# the colour donor for a filled pixel so the margin keeps the tile's own hue
# rather than turning into a neutral smear.
func _nearest_opaque(img: Image, at: Vector2i) -> Color:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for r in range(1, maxi(w, h) + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				# Only the ring at this radius, not the filled square.
				if absi(dx) != r and absi(dy) != r:
					continue
				var nx: int = at.x + dx
				var ny: int = at.y + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var c: Color = img.get_pixel(nx, ny)
				if c.a >= 1.0:
					return c
	return img.get_pixel(at.x, at.y)




# Piece sheets for every block the game can draw, keyed by block id.
func _load_piece_sheets() -> Dictionary:
	var out: Dictionary = {}
	if not SmoothRules.load_rules():
		return out
	for t in TileGenerator.TYPES:
		var bid: String = SmoothRules.block_id_for_tile(t)
		var path: String = PIECE_DIR + bid + "_pieces.png"
		if out.has(bid) or not ResourceLoader.exists(path):
			continue
		var img: Image = (load(path) as Texture2D).get_image()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if img.get_size() == PIECE_SHEET:
			out[bid] = img
	return out


# Texels pulled in on every side of an atlas cell's UV rect. Nearest sampling at
# a fractional camera zoom (the game ships around 1.3) puts a quad's outermost
# sample within half a texel of the cell boundary, where it rounds into the
# NEXT cell — a different merge mask, a different jitter, or at every
# ATLAS_COLS'th cell a different tile type entirely. That reads as a one-pixel
# fringe of foreign art along every tile edge. _piece_uv() has always done this;
# the terrain path did not.
const UV_INSET := 0.02
func _piece_uv(bid: String, r: Rect2i) -> Rect2:
	var o: Vector2i = _piece_origin[bid]
	return Rect2(
		(float(o.x + r.position.x) + UV_INSET) / float(_atlas_size.x),
		(float(o.y + r.position.y) + UV_INSET) / float(_atlas_size.y),
		(float(r.size.x) - 2.0 * UV_INSET) / float(_atlas_size.x),
		(float(r.size.y) - 2.0 * UV_INSET) / float(_atlas_size.y),
	)


func _cell_key(tile: int, mask: int, variant: int) -> Vector2i:
	# Mask and variant share one int: 16 masks x 3 jitters fits in 6 bits, and
	# packing them keeps the per-tile lookup a single dict hit in the draw loop.
	return Vector2i(tile, mask * VARIANT_COUNT + variant)


func _cell_index(tile: int, mask: int, variant: int) -> int:
	var ti: int = _atlas_tile_index(tile)
	if ti < 0:
		return -1
	return ti * CELLS_PER_TILE + mask * VARIANT_COUNT + variant


# Position of a tile id in the atlas, counting TYPES first then the extras.
func _atlas_tile_index(tile: int) -> int:
	var ti: int = TileGenerator.TYPES.find(tile)
	if ti >= 0:
		return ti
	var ei: int = EXTRA_TILES.find(tile)
	if ei >= 0:
		return TILE_COUNT + ei
	return -1


func _cell_origin(tile: int, mask: int, variant: int) -> Vector2i:
	var idx: int = _cell_index(tile, mask, variant)
	if idx < 0:
		return Vector2i.ZERO
	return Vector2i((idx % ATLAS_COLS) * TILE_W, (idx / ATLAS_COLS) * TILE_H)


func _uv_of(tile: int, mask: int, variant: int) -> Rect2:
	var origin: Vector2i = _cell_origin(tile, mask, variant)
	return Rect2(
		(float(origin.x) + UV_INSET) / float(_atlas_size.x),
		(float(origin.y) + UV_INSET) / float(_atlas_size.y),
		(float(TILE_W) - 2.0 * UV_INSET) / float(_atlas_size.x),
		(float(TILE_H) - 2.0 * UV_INSET) / float(_atlas_size.y),
	)


# ============================================================
#	Block streaming
# ============================================================

func _camera() -> Camera2D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_2d()


# Tile-space rectangle on screen, intersected with the view band. x/y of the
# Rect2i are column/Z; size is inclusive-exclusive like any Rect2i.
#
# The vertical range is the band from set_view_z(), not the camera: the camera
# is smoothed and can lag far behind mid-fall, so intersecting the two would
# collapse the rect to a single row and leave the screen empty.
func _screen_tiles() -> Rect2i:
	var x0: int = -32
	var x1: int = 32
	var cam := _camera()
	if cam != null:
		var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom
		var center: Vector2 = cam.get_screen_center_position()
		var a: Vector2i = Constants.screen_to_tile(center - half)
		var b: Vector2i = Constants.screen_to_tile(center + half)
		x0 = mini(a.x, b.x)
		x1 = maxi(a.x, b.x)
	view_x_min = x0
	view_x_max = x1
	return Rect2i(x0, view_z_min, x1 - x0 + 1, maxi(view_z_max - view_z_min + 1, 1))


func _block_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(float(x) / float(BLOCK)), floori(float(z) / float(BLOCK)))


# Inclusive block-index range covering a tile rect, grown by `margin` blocks.
# The size is hi - lo + 1 so the returned Rect2i follows the usual convention:
# `end` is one past the last block and every loop over it is half-open. Getting
# this wrong by one drops the edge blocks, which shows up as a missing strip of
# ground under the player's feet.
func _block_range(tiles: Rect2i, margin: int) -> Rect2i:
	var lo: Vector2i = _block_of(tiles.position.x, tiles.position.y)
	var hi: Vector2i = _block_of(tiles.end.x - 1, tiles.end.y - 1)
	lo -= Vector2i(margin, margin)
	hi += Vector2i(margin, margin)
	var max_bz: int = floori(float(world.depth - 1) / float(BLOCK))
	lo.y = maxi(lo.y, 0)
	hi.y = mini(hi.y, max_bz)
	if hi.x < lo.x or hi.y < lo.y:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE)


func _stream_blocks() -> void:
	var t0: int = Time.get_ticks_usec()
	var built: int = 0
	var screen: Rect2i = _block_range(_screen_tiles(), 0)
	# On screen: build now, but within a per-frame budget so a burst of new
	# blocks scrolling into view doesn't freeze the frame. Remaining blocks
	# finish next frame; the player might see a one-frame hole but never a hitch.
	var deadline: int = t0 + int(PREBUILD_BUDGET_MS * 1000.0)
	for bz in range(screen.position.y, screen.end.y):
		for bx in range(screen.position.x, screen.end.x):
			if Time.get_ticks_usec() >= deadline:
				break
			var key := Vector2i(bx, bz)
			if not _blocks.has(key):
				_fill_block_tiles(key)
				_blocks[key] = _build_block(key)
				_wall_blocks[key] = _build_wall_block(key)
				built += 1
			elif not _wall_blocks.has(key):
				# The wall cache can be dropped on its own — _poll_wall_edits()
				# clears it wholesale when the wall overlay shrinks. Gating only
				# on _blocks meant those wall meshes were never rebuilt and the
				# backdrop vanished for good.
				_wall_blocks[key] = _build_wall_block(key)
				built += 1
		if Time.get_ticks_usec() >= deadline:
			break
	# Just off screen: fill the tile buffers a row at a time within a time
	# budget, then build, so a block is ready before it scrolls into view.
	var around: Rect2i = screen.grow(PREBUILD_MARGIN)
	for bz2 in range(around.position.y, around.end.y):
		for bx2 in range(around.position.x, around.end.x):
			if Time.get_ticks_usec() >= deadline:
				break
			var key2 := Vector2i(bx2, bz2)
			if _blocks.has(key2):
				if not _wall_blocks.has(key2):
					_wall_blocks[key2] = _build_wall_block(key2)
					built += 1
				continue
			if _warm_block(key2, deadline):
				_blocks[key2] = _build_block(key2)
				_wall_blocks[key2] = _build_wall_block(key2)
				built += 1
	if built > 0:
		blocks_built_total += built
		last_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_evict_far_blocks(screen)


# Fills a block's tile buffer in one go. This is the only place a block pays for
# the world generator, and it happens once per block rather than once per
# rebuild — which is where nearly all of the frame time used to go.
func _fill_block_tiles(key: Vector2i) -> void:
	var buf := PackedInt32Array()
	buf.resize(BLOCK_TILE_COUNT)
	buf.fill(0)
	var x0: int = key.x * BLOCK - RING
	var z0: int = key.y * BLOCK - RING
	for dz in TILE_STRIDE:
		var wz: int = z0 + dz
		if wz < 0 or wz >= world.depth:
			continue
		for dx in TILE_STRIDE:
			var t: int = world.get_tile(x0 + dx, 0, wz)
			# Rails pack: a rail is drawn by RailLayer, never by the terrain mesh,
			# so the mesh, the smooth-block memo and the light scan all see air.
			if t >= Constants.RAIL_FIRST and t <= Constants.RAIL_LAST:
				t = Constants.T_AIR
			buf[dz * TILE_STRIDE + dx] = t
	_tile_blocks[key] = buf


# Same work as _fill_block_tiles(), spread over frames until `deadline`.
# Returns true once every row is filled, in which case the buffer is cached and
# the block can be built.
func _warm_block(key: Vector2i, deadline: int) -> bool:
	var row: int = int(_warming.get(key, 0))
	var held: Variant = _warming_buf.get(key)
	var buf: PackedInt32Array
	if held == null:
		buf = PackedInt32Array()
		buf.resize(BLOCK_TILE_COUNT)
		buf.fill(0)
	else:
		buf = held
	var x0: int = key.x * BLOCK - RING
	var z0: int = key.y * BLOCK - RING
	while row < TILE_STRIDE:
		if Time.get_ticks_usec() >= deadline:
			_warming[key] = row
			_warming_buf[key] = buf
			return false
		var wz: int = z0 + row
		if wz >= 0 and wz < world.depth:
			for dx in TILE_STRIDE:
				var t: int = world.get_tile(x0 + dx, 0, wz)
				if t >= Constants.RAIL_FIRST and t <= Constants.RAIL_LAST:
					t = Constants.T_AIR
				buf[row * TILE_STRIDE + dx] = t
		row += 1
	_warming.erase(key)
	_warming_buf.erase(key)
	_tile_blocks[key] = buf
	return true



# ============================================================
#	Mesh
# ============================================================

func _evict_far_blocks(screen: Rect2i) -> void:
	var keep: Rect2i = screen.grow(EVICT_MARGIN)
	# Keys are copied first: erasing from a Dictionary while iterating its own
	# keys is what turns a cleanup pass into a crash.
	for key_v: Variant in _blocks.keys():
		var key: Vector2i = key_v
		if not keep.has_point(key):
			_blocks.erase(key)
	for key_v2: Variant in _tile_blocks.keys():
		var key2: Vector2i = key_v2
		if not keep.has_point(key2):
			_tile_blocks.erase(key2)
	for key_v3: Variant in _warming.keys():
		var key3: Vector2i = key_v3
		if not keep.has_point(key3):
			_warming.erase(key3)
			_warming_buf.erase(key3)
	# Wall meshes live and die with the block meshes behind them.
	for key_v4: Variant in _wall_blocks.keys():
		var key4: Vector2i = key_v4
		if not keep.has_point(key4):
			_wall_blocks.erase(key4)


# A tile changed at a known cell: only the block holding the cell is touched.
# The edited cell is written into the block's tile buffer in place, then that
# block and its eight neighbours are rebuilt synchronously so neighbours' masks
# pick up the edited tile. Dictionary assignment is atomic, so _draw() never
# sees a missing block — the old mesh stays on screen until the new one lands.
# Only the broken cell disappears; nothing else vanishes from screen.
func notify_tile_edited(cell: Vector3i) -> void:
	if cell.y != 0:
		return
	var b: Vector2i = _block_of(cell.x, cell.z)
	_apply_edit_to_buffer(cell)
	# Rebuild this block and its neighbours synchronously. Neighbours need new
	# meshes because their autotile masks read the edited tile across the border.
	_rebuild_around(cell.x, cell.z)
	_light_dirty = true
	# Force an immediate redraw so the edit lands on screen on the next frame
	# instead of waiting up to 50 ms for the throttled _draw() in _process().
	queue_redraw()
	# This edit is already accounted for, so _poll_edits() must not raise
	# _light_dirty a second time for it on the next frame (bug B4, defect 1).
	# world.edits only ever grows, so advancing the watermark past this one key
	# is safe; an edit that overwrote an existing key leaves the size unchanged
	# and the clamp below handles it.
	_edits_seen = mini(world.edits.size(), _edits_seen + 1)


# Writes the current tile for `cell` into its block's tile buffer in place.
# No full regeneration, no new array allocation. No-op when the block isn't
# cached yet — it will build fresh from world data (which already reflects the
# edit) when it scrolls into view.
func _apply_edit_to_buffer(cell: Vector3i) -> void:
	var b: Vector2i = _block_of(cell.x, cell.z)
	if not _tile_blocks.has(b):
		return
	var buf: PackedInt32Array = _tile_blocks[b]
	var dx: int = cell.x - (b.x * BLOCK - RING)
	var dz: int = cell.z - (b.y * BLOCK - RING)
	if dx >= 0 and dx < TILE_STRIDE and dz >= 0 and dz < TILE_STRIDE:
		buf[dz * TILE_STRIDE + dx] = world.get_tile(cell.x, 0, cell.z)
		# Rails pack: a rail is drawn by RailLayer, never by the terrain mesh,
		# so the mesh, the smooth-block memo and the light scan all see air.
		var t: int = world.get_tile(cell.x, 0, cell.z)
		if t >= Constants.RAIL_FIRST and t <= Constants.RAIL_LAST:
			t = Constants.T_AIR
		buf[dz * TILE_STRIDE + dx] = t


# WorldData keeps every player edit in one dictionary and only ever adds to it,
# so this poll only has to catch edits made without notify_tile_edited() — a
# script reaching into the world directly, or the overlay being replaced whole.
# It reads the world's public state rather than adding a signal to it, which
# keeps invalidation out of the world's half of the system.
func _poll_edits() -> void:
	var n: int = world.edits.size()
	if n == _edits_seen:
		return
	# An overlay that shrank was replaced wholesale (a save load), so nothing
	# cached about it can be trusted any more.
	if n < _edits_seen:
		_blocks.clear()
		_tile_blocks.clear()
		_warming.clear()
		_warming_buf.clear()
		# A block mesh and its wall mesh are always dropped together
		# elsewhere (_rebuild_block, _evict_far_blocks, redraw_all);
		# leaving the wall half of the cache behind here was the one
		# exception.
		_wall_blocks.clear()
	var keys: Array = world.edits.keys()
	var i: int = mini(_edits_seen, keys.size())
	var found: int = 0
	while i < n:
		var key: Vector3i = keys[i]
		# Refresh the block's tile buffer before rebuilding so neighbours'
		# masks read the current tile data, not a stale buffer.
		_apply_edit_to_buffer(key)
		_rebuild_around(key.x, key.z)
		i += 1
		found += 1
	_edits_seen = n
	# Only an edit this poll actually discovered dirties the light map;
	# notify_tile_edited() already did it for the ones it handled.
	if found > 0:
		_light_dirty = true


# Wall edits (task 44c): same shape as _poll_edits() over wall_edits. Clears
# _wall_blocks wholesale when the overlay shrank, invalidates per new key, and
# sets _light_dirty — a wall edit changes the sun seed.
func _poll_wall_edits() -> void:
	var n: int = world.wall_edits.size()
	if n == _wall_edits_seen:
		return
	if n < _wall_edits_seen:
		_wall_blocks.clear()
	var keys: Array = world.wall_edits.keys()
	var i: int = mini(_wall_edits_seen, keys.size())
	while i < n:
		var key: Vector3i = keys[i]
		_rebuild_around(key.x, key.z)
		i += 1
	_wall_edits_seen = n
	_light_dirty = true


# Rebuild one cached block's mesh and wall mesh atomically. Dictionary
# assignment replaces the reference in one step, so _draw() never observes a
# missing block — the old mesh stays until the new one is assigned. Skips
# blocks that were never cached (off-screen): they build fresh from world data
# when they scroll into view.
func _rebuild_block(key: Vector2i) -> void:
	# Drop any in-flight warming so a partially-filled buffer can't hold stale
	# data for the edited cell; warming restarts from world data (which already
	# reflects the edit) when the block next comes into range.
	_warming.erase(key)
	_warming_buf.erase(key)
	# Only rebuild blocks that are already cached; off-screen blocks build
	# fresh from world data when they scroll into view.
	if not _blocks.has(key) and not _tile_blocks.has(key):
		return
	# Dictionary assignment is atomic, so _draw() never observes a missing
	# block — the old mesh stays until the new one is assigned.
	_blocks[key] = _build_block(key)
	_wall_blocks[key] = _build_wall_block(key)


# Rebuild the block holding (x, z) plus its eight neighbours synchronously.
# Neighbours need new meshes because their autotile masks read the edited tile
# across the block border. Only cached blocks are touched.
func _rebuild_around(x: int, z: int) -> void:
	var b: Vector2i = _block_of(x, z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			_rebuild_block(Vector2i(b.x + dx, b.y + dz))


# ============================================================
#	Light map placement
# ============================================================

# Tile rect the light map covers: the visible camera rect plus a small
# margin, so a torch just off camera still lights the visible edge.
# Deliberately NOT _screen_tiles() (the cull band, ~120 tiles tall):
# tiles outside the viewport are discarded by the shader anyway.
func _light_rect() -> Rect2i:
	var cam := _camera()
	if cam != null:
		var cpos: Vector2 = cam.get_screen_center_position()
		var tile_cx: int = int(floor(cpos.x / 16.0))
		var tile_cz: int = int(floor(-cpos.y / 16.0))
		var last_cx: int = int(floor(_light_rect_last_cam.x / 16.0))
		var last_cz: int = int(floor(-_light_rect_last_cam.y / 16.0))
		if tile_cx == last_cx and tile_cz == last_cz:
			return _light_rect_last
		_light_rect_last_cam = cpos
		var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom
		var center: Vector2 = cam.get_screen_center_position()
		var a: Vector2i = Constants.screen_to_tile(center - half)
		var b: Vector2i = Constants.screen_to_tile(center + half)
		var x0: int = mini(a.x, b.x) - LIGHT_MARGIN
		var x1: int = maxi(a.x, b.x) + LIGHT_MARGIN
		var z0: int = mini(a.y, b.y) - LIGHT_MARGIN
		var z1: int = maxi(a.y, b.y) + LIGHT_MARGIN
		z0 = maxi(z0, 0)
		z1 = mini(z1, world.depth - 1)
		if z1 < z0:
			z1 = z0
		_light_rect_last = Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)
		return _light_rect_last
	return _light_rect_last


# Drives the amortized sweep (task 44c). A rebuild started by an edit or the
# first frame of a session is honored immediately; one started by a region move
# waits LIGHT_MIN_INTERVAL frames. Each frame advances one strip. The buffer and
# the texture are only swapped/uploads at BACKWARD -> IDLE (see _light_finish),
# so light_at() and the shader always see a complete map — never half-swept.
func _update_light() -> void:
	_light_frames_since_start += 1
	_light_frames_since_move += 1
	var rect: Rect2i = _light_rect()

	# First frame of a session: lit immediately rather than black for a few frames.
	if not _light_valid:
		_light_begin(rect)
		rebuild_light_sync(rect)
		return

	if _light_phase != LightPhase.IDLE:
		if _light_dirty:
			_light_dirty = false
			# An edit landed mid-flight. Before SEED has run, the in-flight work
			# is only the solid mask, so restarting is nearly free and keeps the
			# result fresh. At or past SEED, restarting throws away up to five
			# frames of sweeping — and a steady stream of edits then never lets
			# the machine reach _light_finish() at all (bug B4). So the edit is
			# remembered and applied as the NEXT rebuild instead.
			if _light_phase <= LightPhase.SEED:
				_light_begin(rect)
			else:
				_light_redo = true
		_light_advance()
		return

	if _light_dirty or _light_redo:
		# Edit: start immediately, no interval.
		_light_dirty = false
		_light_redo = false
		_light_begin(rect)
		_light_advance()
		return

	if rect != _light_region and _light_frames_since_move >= LIGHT_MIN_INTERVAL:
		_light_frames_since_move = 0
		_light_begin(rect)
		_light_advance()


# Starts a new in-flight rebuild. Only touches the work buffer and the in-flight
# state; never _light_buf, _light_region, _light_tex or any shader uniform.
func _light_begin(region: Rect2i) -> void:
	var need: int = region.size.x * region.size.y * 3
	if _light_work.size() != need:
		_light_work.resize(need)
	_light_work.fill(0.0)
	_light_work_region = region
	_light_phase = LightPhase.SCAN
	_light_step = 0
	_light_frames_since_start = 0
	_light_work_usec = 0


# Executes exactly one strip of the current phase, folds its cost into the
# per-frame stat, and advances the phase when its frame share is spent. The last
# BACKWARD strip calls _light_finish(), which is the only swap/upload point.
func _light_advance() -> void:
	# IDLE has no entry in LIGHT_PHASE_FRAMES, and GDScript resolves the
	# resulting index -1 from the END of the array instead of erroring — which
	# would silently run two no-op frames and then enter SCAN with _light_work
	# never resized for the current region. Only _light_begin() may start a
	# rebuild.
	if _light_phase == LightPhase.IDLE:
		return
	var t0: int = Time.get_ticks_usec()
	var w: int = _region_size.x
	var h: int = _region_size.y
	var frames: int = LIGHT_PHASE_FRAMES[_light_phase - LightPhase.SCAN]
	match _light_phase:
		LightPhase.SCAN:
			_scan_region(_light_work_region)
			w = _region_size.x
			h = _region_size.y
		LightPhase.SEED:
			_seed_region()
		LightPhase.FORWARD:
			var s: Vector2i = _light_strip(w, frames, _light_step)
			_sweep_forward(s.x, s.y)
		LightPhase.BACKWARD:
			var s2: Vector2i = _light_strip(h, frames, _light_step)
			_sweep_backward(s2.x, s2.y)
		LightPhase.FORWARD2:
			var s3: Vector2i = _light_strip(w, frames, _light_step)
			_sweep_forward(s3.x, s3.y)
		LightPhase.BACKWARD2:
			var s4: Vector2i = _light_strip(h, frames, _light_step)
			_sweep_backward(s4.x, s4.y)
	light_frame_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_light_work_usec += Time.get_ticks_usec() - t0
	_light_step += 1
	if _light_step >= frames:
		_light_step = 0
		if _light_phase >= LightPhase.BACKWARD2:
			_light_finish()
		else:
			_light_phase += 1


# The only place the presented map changes: swap the completed work buffer into
# _light_buf, publish the region, mark valid, record the rebuild cost, and upload.
func _light_finish() -> void:
	var tmp: PackedFloat32Array = _light_buf
	_light_buf = _light_work
	_light_work = tmp
	_light_region = _light_work_region
	_light_valid = true
	light_rebuild_ms = float(_light_work_usec) / 1000.0
	light_rebuilds += 1
	_light_phase = LightPhase.IDLE
	_upload_light()


# Half-open [lo, hi) range this strip covers; the last strip absorbs the
# remainder so no row or column is skipped or done twice.
func _light_strip(total: int, frames: int, step: int) -> Vector2i:
	var base: int = total / frames
	var lo: int = base * step
	var hi: int = base * (step + 1)
	if step == frames - 1:
		hi = total
	return Vector2i(lo, hi)


func light_in_flight() -> bool:
	return _light_phase != LightPhase.IDLE


func _build_block(key: Vector2i) -> ArrayMesh:
	_mark_interior(key)
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var x0: int = key.x * BLOCK
	var z0: int = key.y * BLOCK
	for z in range(z0, z0 + BLOCK):
		if z < 0 or z >= world.depth:
			continue
		var row: int = (z - z0) * BLOCK
		for x in range(x0, x0 + BLOCK):
			_push_tile(x, z, _interior[row + (x - x0)] != 0, verts, uvs, colors, indices)
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Wall mesh for one block (task 44c). Same BLOCK x BLOCK loop and _push_quad() as
# _build_block, but plain quads only: the smooth-block path rounds a foreground
# silhouette and at wall brightness behind the blocks it buys nothing and doubles
# the mesh cost, so it is deliberately not run here. Returns null when empty.
func _build_wall_block(key: Vector2i) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var x0: int = key.x * BLOCK
	var z0: int = key.y * BLOCK
	for z in range(z0, z0 + BLOCK):
		if z < 0 or z >= world.depth:
			continue
		for x in range(x0, x0 + BLOCK):
			_push_wall(x, z, verts, uvs, colors, indices)
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Pushes the wall quad for one cell. The id comes from WorldData.get_wall and is
# already a T_*_WALL id with its own atlas cells, so the UV lookup is the ordinary
# _cell_uv path — no remapping. Colour is the depth shade via _wall_color.
func _push_wall(
	x: int, z: int,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var wall: int = world.get_wall(x, 0, z)
	if wall == Constants.WALL_NONE:
		return
	# Task 44c B1/§4.3: walls exist ONLY below surface - WALL_TOP_GAP. The
	# generator already guarantees this, so a wall arriving here above that line
	# means the wall layer was corrupted (a bad save, a future wall-edit feature,
	# a mis-ordered pass). Drop it rather than paint backdrop into the sky.
	if z >= world.get_surface_z(x, 0) - WorldGenConfig.WALL_TOP_GAP and not world.is_structure_cell(x, z):
		return
	var variant: int = _variant_for(wall, x, z)
	var mask: int = _wall_mask_for(x, z, wall)
	var uv: Variant = _cell_uv.get(_cell_key(wall, mask, variant))
	if uv == null:
		return
	var uv_rect: Rect2 = uv
	_push_quad(Constants.tile_rect(x, z), uv_rect, _wall_color(x, z), verts, uvs, colors, indices)


# The 4-bit cardinal merge mask against the WALL grid, not the block grid: a wall
# merges with its neighbouring walls, never with the blocks in front of it.
func _wall_mask_for(x: int, z: int, wall: int) -> int:
	var m: int = 0
	if TileGenerator.connects(wall, world.get_wall(x, 0, z + 1)):
		m |= TileGenerator.MASK_N
	if TileGenerator.connects(wall, world.get_wall(x + 1, 0, z)):
		m |= TileGenerator.MASK_E
	if TileGenerator.connects(wall, world.get_wall(x, 0, z - 1)):
		m |= TileGenerator.MASK_S
	if TileGenerator.connects(wall, world.get_wall(x - 1, 0, z)):
		m |= TileGenerator.MASK_W
	return m


# Wall vertex colour. With the shader: the plain wall depth shade (the light grid
# and player falloff are the shader's job, same as blocks). Headless / no-shader
# fallback: the CPU shade multiplied by WALL_SHADE (a real multiply, so the knob
# stays live even at its default 1.0).
func _wall_color(x: int, z: int) -> Color:
	if _material != null:
		var shade: Color = Constants.wall_shade(z)
		shade.a = 1.0
		return shade
	var f: Color = _shade_for(x, z)
	return Color(f.r * Constants.WALL_SHADE, f.g * Constants.WALL_SHADE, f.b * Constants.WALL_SHADE, 1.0)


# Marks which of a block's 256 cells are INTERIOR: the cell and all 8 neighbours
# carry the same tile id, so nothing about its look can change and the smooth
# path has nothing to decide. Most of a block is interior, and this one pass
# replaces the 8 neighbour reads plus the memo lookup that _push_smooth() would
# otherwise do per cell. The ring is already in the buffer, so no world query
# and no dictionary lookup happens here either — just array reads.
func _mark_interior(key: Vector2i) -> void:
	_interior.resize(BLOCK * BLOCK)
	var held: Variant = _tile_blocks.get(key)
	var buf: PackedInt32Array = held if held != null else PackedInt32Array()
	if buf.size() < BLOCK_TILE_COUNT:
		# No buffer yet: treat every cell as an edge, which is what the smooth
		# path decided for itself before this flag existed.
		_interior.fill(0)
		return
	for dz in BLOCK:
		var br: int = dz + RING
		var row: int = dz * BLOCK
		for dx in BLOCK:
			var bc: int = dx + RING
			var here: int = buf[br * TILE_STRIDE + bc]
			var edge: bool = false
			for oz in range(-1, 2):
				if edge:
					break
				var br2: int = br + oz
				for ox in range(-1, 2):
					if ox == 0 and oz == 0:
						continue
					if buf[br2 * TILE_STRIDE + (bc + ox)] != here:
						edge = true
						break
			_interior[row + dx] = 0 if edge else 1


func _push_tile(
	x: int, z: int, interior: bool,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	# Only the y = 0 slice is drawn: the 2D side-view has no second grid axis,
	# so the world is read as a single vertical sheet. The tile id comes from
	# this block's own tile buffer, so the pass costs no world queries.
	var tile: int = _tile_cached(x, z)
	# An interior cell is drawn exactly as it always was: one plain quad, and
	# nothing at all for air. That is the identical outcome _push_smooth()
	# produced through its uniform early-out, so skipping it here changes no
	# pixel — it just skips the decision that could not have gone either way.
	if interior:
		if tile == Constants.T_AIR:
			return
		_push_plain(x, z, tile, verts, uvs, colors, indices)
		return
	if SMOOTH_BLOCKS and not _piece_origin.is_empty():
		if _push_smooth(x, z, tile, verts, uvs, colors, indices):
			return
	if tile == Constants.T_AIR:
		return
	_push_plain(x, z, tile, verts, uvs, colors, indices)


func _push_plain(
	x: int, z: int, tile: int,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var variant: int = _variant_for(tile, x, z)
	var mask: int = _mask_for(x, z, tile)
	# A block with a piece sheet brings its own edges, so it never takes the
	# framed (task 09 Part B) cell: mask 15 is the unframed art.
	if SMOOTH_BLOCKS and _piece_origin.has(SmoothRules.block_id_for_tile(tile)):
		mask = MASK_COUNT - 1
	var uv: Variant = _cell_uv.get(_cell_key(tile, mask, variant))
	if uv == null:
		return
	var uv_rect: Rect2 = uv
	_push_quad(Constants.tile_rect(x, z), uv_rect, _tile_color(x, z), verts, uvs, colors, indices)


# Draws the cell from smooth pieces. Returns true when the cell is fully drawn,
# false when the plain path should draw it (a plain block, or a block without
# a piece sheet). Open cells (air, water, lava, a torch) draw their own content
# through the plain path first, then any fillets on top.
func _push_smooth(
	x: int, z: int, tile: int,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> bool:
	# Fast exit for the common case: the cell and all 8 neighbours are the same
	# tile. Nothing can change its look (no open side, no other material), so
	# skip the decision entirely. Most of the world is like this.
	var uniform: bool = true
	var k: int = 0
	for dz: int in SMOOTH_DZ:
		for dx: int in SMOOTH_DX:
			var n: int = tile if (dx == 0 and dz == 0) else _tile_cached(x + dx, z + dz)
			_smooth_ids[k] = n
			if n != tile:
				uniform = false
			k += 1
	if uniform:
		return tile == Constants.T_AIR
	var key: int = 0
	for i in SMOOTH_IDS:
		key = (key << SMOOTH_KEY_BITS) | (_smooth_ids[i] & SMOOTH_KEY_MASK)
	var d: Dictionary
	if _smooth_memo.has(key):
		d = _smooth_memo[key]
	else:
		var nb: Array = []
		for n2: int in _smooth_ids:
			nb.append(SmoothRules.block_id_for_tile(n2))
		d = SmoothRules.decide(nb, 0, 0)
		d["block"] = nb[4]
		_smooth_memo[key] = d
	var bid: String = d["block"]
	var rect: Rect2 = Constants.tile_rect(x, z)
	var color: Color = _tile_color(x, z)
	if d.has("fillets"):
		if tile != Constants.T_AIR:
			_push_plain(x, z, tile, verts, uvs, colors, indices)
		for f_v: Variant in d["fillets"]:
			var f: Dictionary = f_v
			var fb: String = f["block"]
			var q: int = f["quarter"]
			if not _piece_origin.has(fb):
				continue
			var vz: int = z + SmoothRules.QDZ[q]
			var r: Rect2i = SmoothRules.fill_rect(TileGenerator.variant_for(x, vz), q, true)
			_push_quad(_quarter_rect(rect, q), _piece_uv(fb, r), color, verts, uvs, colors, indices)
		return true
	if d.has("plain") or not _piece_origin.has(bid) or SmoothRules.is_plain_block(d):
		return false
	var v: int = _variant_for(tile, x, z)
	var st: PackedInt32Array = d["quarters"]
	for q in 4:
		var r: Rect2i = SmoothRules.quarter_rect(v, q, st[q])
		_push_quad(_quarter_rect(rect, q), _piece_uv(bid, r), color, verts, uvs, colors, indices)
	var cut: Dictionary = d["cut_fills"]
	for q_v: Variant in cut.keys():
		var q: int = q_v
		var wb: String = cut[q_v]
		if not _piece_origin.has(wb):
			continue
		var vz: int = z + SmoothRules.QDZ[q]
		var r: Rect2i = SmoothRules.fill_rect(TileGenerator.variant_for(x, vz), q, false)
		_push_quad(_quarter_rect(rect, q), _piece_uv(wb, r), color, verts, uvs, colors, indices)
	var side_dx: Array[int] = [0, 1, 0, -1]
	var side_dz: Array[int] = [1, 0, -1, 0]
	for s_v: Variant in d["strips"]:
		var s: Dictionary = s_v
		var wb2: String = s["block"]
		if not _piece_origin.has(wb2):
			continue
		var si: int = s["side"]
		var wv: int = TileGenerator.variant_for(x + side_dx[si], z + side_dz[si])
		var prof: int = SmoothRules.strip_profile(si, x, z)
		var r2: Rect2i = SmoothRules.strip_rect(wv, si, prof, int(s["clip"]))
		_push_quad(rect, _piece_uv(wb2, r2), color, verts, uvs, colors, indices)
	return true


# One 8x8 quarter of a cell's screen rect (quarter 0..3 = NW, NE, SW, SE).
func _quarter_rect(cell: Rect2, q: int) -> Rect2:
	var off: Vector2i = SmoothRules.quarter_offset(q)
	var half := cell.size * 0.5
	return Rect2(cell.position + Vector2(float(off.x) / 16.0 * cell.size.x, float(off.y) / 16.0 * cell.size.y), half)


# A prop is drawn exactly as authored, with no jitter: its atlas cell only
# exists at variant 0, so asking for a jitter finds nothing and the tile is
# silently left out of the mesh.
func _variant_for(tile: int, x: int, z: int) -> int:
	if EXTRA_TILES.has(tile):
		return 0
	return TileGenerator.variant_for(x, z)


# Vertex colour is the depth shade alone; the light grid and the player's falloff
# are the shader's job. Without a shader — headless, or a driver that refused to
# compile it — the CPU path below is used instead, so the world is still lit.
func _tile_color(x: int, z: int) -> Color:
	if _material != null:
		var shade: Color = Constants.tile_shade(z)
		shade.a = 1.0
		return shade
	return _shade_for(x, z)


# The 4-bit cardinal merge mask for a tile, read straight from its four
# neighbours. Z increases upward here, so z+1 is north and z-1 is south, which
# matches the edges the generator fills for those two bits.
#
# Recomputed for every tile when its block is built rather than cached per tile:
# the block tile buffer holds a one-tile ring, so the four neighbours are always
# in the same buffer, and _rebuild_around() drops every block whose ring read
# an edited tile — which is what keeps this always current.
func _mask_for(x: int, z: int, tile: int) -> int:
	# A torch is a prop: it must never fuse with the wall it stands against, or
	# with another torch, so it always draws its bare art.
	if tile == Constants.T_TORCH:
		return 0
	# Furniture is also a prop: draw bare art, never merge with neighbours.
	if tile in [Constants.T_DOOR, Constants.T_IRON_DOOR, Constants.T_DOOR_OPEN,
			Constants.T_CHAIR, Constants.T_TABLE, Constants.T_CAMPFIRE,
			Constants.T_CANDLE, Constants.T_LANTERN, Constants.T_BED,
			Constants.T_CHEST, Constants.T_FURNACE, Constants.T_ANVIL,
			Constants.T_ALCHEMY_TABLE, Constants.T_LOOM, Constants.T_SAWMILL,
			Constants.T_WORKBENCH,
			Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
			Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
			Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL]:
		return 0
	var m: int = 0
	if TileGenerator.connects(tile, _tile_cached(x, z + 1)):
		m |= TileGenerator.MASK_N
	if TileGenerator.connects(tile, _tile_cached(x + 1, z)):
		m |= TileGenerator.MASK_E
	if TileGenerator.connects(tile, _tile_cached(x, z - 1)):
		m |= TileGenerator.MASK_S
	if TileGenerator.connects(tile, _tile_cached(x - 1, z)):
		m |= TileGenerator.MASK_W
	return m

# Depth shade, then a falloff around the light source so a lit pocket reads
# against the dark around it without a second pass, then any torch or emissive
# tile from the light map, taken as a max so a torch in a dark cave lifts the
# whole pocket toward full brightness instead of only tinting it.
func _shade_for(x: int, z: int) -> Color:
	var base: Color = Constants.tile_shade(z)
	var d: float = Vector2(float(x), float(z)).distance_to(light_tile)
	var t: float = 1.0 - d / LIGHT_RADIUS
	t = clampf(t, 0.0, 1.0)
	# Smooth falloff instead of a hard cutoff at LIGHT_RADIUS, so darkness
	# transitions smoothly rather than as a squared step at the radius edge.
	var smooth: float = smoothstep(0.0, 1.0, t)
	var mul: float = LIGHT_MIN + (1.0 - LIGHT_MIN) * smooth * smooth
	return _max_with_light(Color(base.r * mul, base.g * mul, base.b * mul, 1.0), x, z)


func _max_with_light(shaded: Color, x: int, z: int) -> Color:
	var l: Color = light_at(x, z)
	if l.r == 0.0 and l.g == 0.0 and l.b == 0.0:
		return shaded
	return Color(maxf(shaded.r, l.r), maxf(shaded.g, l.g), maxf(shaded.b, l.b), 1.0)


# Light contribution for one tile, or black outside the computed region.
func light_at(x: int, z: int) -> Color:
	if not _light_valid:
		return Color(0, 0, 0, 1)
	var lx: int = x - _light_region.position.x
	var lz: int = z - _light_region.position.y
	if lx < 0 or lz < 0 or lx >= _light_region.size.x or lz >= _light_region.size.y:
		return Color(0, 0, 0, 1)
	var i: int = (lz * _light_region.size.x + lx) * 3
	return Color(_light_buf[i], _light_buf[i + 1], _light_buf[i + 2], 1.0)


# Reads every tile in the region once and notes which of them are light sources.
#
# It walks the region block by block rather than tile by tile: a block's tiles
# live in one contiguous buffer, so resolving that buffer once per block span
# replaces a dictionary lookup and a Vector2i key per tile. Only tiles no block
# has answered for yet reach the world generator.
func _scan_region(region: Rect2i) -> void:
	var w: int = maxi(region.size.x, 1)
	var h: int = maxi(region.size.y, 1)
	_region_size = Vector2i(w, h)
	var n: int = w * h
	if _solid_mask.size() != n:
		_solid_mask.resize(n)
	_solid_mask.fill(0)
	_top_solid_col.clear()
	for z in h:
		var wz: int = region.position.y + z
		for x in w:
			var wx: int = region.position.x + x
			var tile: int = _tile_cached(wx, wz)
			_solid_mask[z * w + x] = 1 if Constants.is_solid(tile) else 0
			if not _top_solid_col.has(wx):
				_top_solid_col[wx] = world.get_top_solid_z(wx, 0)


# Sky seed + every emitter splat into _light_work (the in-flight buffer). The
# solid mask and top_solid cache were filled by the SCAN phase just before this.
func _seed_region() -> void:
	var w: int = _region_size.x
	var h: int = _region_size.y
	var reg: Rect2i = _light_work_region
	light_sources = 0
	for z in h:
		var wz: int = reg.position.y + z
		for x in w:
			var wx: int = reg.position.x + x
			var i: int = z * w + x
			var tile: int = _tile_cached(wx, wz)
			var r: float = 0.0
			var g: float = 0.0
			var b: float = 0.0
			# Sky: the rock surface and the open air above it get sunlight. A
			# backdrop wall behind an air cell stops the sun (task 44c B5), so a
			# freshly dug niche never leaks daylight through the wall that was
			# already behind it. Uses get_top_solid_z (memoised), which tracks
			# player digs so a shaft leaks sky — but only where there is no wall.
			if wz >= int(_top_solid_col[wx]):
				if _solid_mask[i] == 1 or world.get_wall(wx, 0, wz) == Constants.WALL_NONE:
					r = SUN_LEVEL
					g = SUN_LEVEL
					b = SUN_LEVEL
			# Emitters stack on top of sky, taking the brighter.
			if TileGenerator.emits(tile):
				var c: Color = TileGenerator.emission_color(tile)
				var s: float = TileGenerator.emission_strength(tile)
				r = maxf(r, c.r * s)
				g = maxf(g, c.g * s)
				b = maxf(b, c.b * s)
				light_sources += 1
			var base: int = i * 3
			_light_work[base] = r
			_light_work[base + 1] = g
			_light_work[base + 2] = b


# Vertical propagation for the columns in [x0, x1): each column drains downward
# then upward. Columns are independent, so the state machine can split them
# across frames without changing the result.
func _sweep_forward(x0: int, x1: int) -> void:
	var w: int = _region_size.x
	var h: int = _region_size.y
	for x in range(x0, x1):
		for z in range(1, h):
			_pull_into(_light_work, z * w + x, (z - 1) * w + x)
		for z in range(h - 2, -1, -1):
			_pull_into(_light_work, z * w + x, (z + 1) * w + x)


# Horizontal propagation for the rows in [z0, z1): each row drains left then
# right, reading what _sweep_forward wrote. Runs only after FORWARD completes.
func _sweep_backward(z0: int, z1: int) -> void:
	var w: int = _region_size.x
	for z in range(z0, z1):
		var row: int = z * w
		for x in range(1, w):
			_pull_into(_light_work, row + x, row + x - 1)
		for x in range(w - 2, -1, -1):
			_pull_into(_light_work, row + x, row + x + 1)


# One propagation step in `buf`: pull light from `from` into `i` with the cell's
# falloff. Full-bright cells short-circuit (sky dominates, so this skips most of
# the sweep in the common case).
func _pull_into(buf: PackedFloat32Array, i: int, from: int) -> void:
	var bi: int = i * 3
	if buf[bi] >= 0.99 and buf[bi + 1] >= 0.99 and buf[bi + 2] >= 0.99:
		return
	var k: float = SOLID_FALLOFF if _solid_mask[i] == 1 else AIR_FALLOFF
	var bf: int = from * 3
	var r: float = buf[bf] * k
	var g: float = buf[bf + 1] * k
	var b: float = buf[bf + 2] * k
	if r > buf[bi]:
		buf[bi] = r
	if g > buf[bi + 1]:
		buf[bi + 1] = g
	if b > buf[bi + 2]:
		buf[bi + 2] = b


# A tile's id, from the block tile buffer that owns it — every block keeps a
# one-tile ring, so a tile's four autotile neighbours are answered by the same
# buffer — and from the world only for tiles no block has covered yet.
func _tile_cached(x: int, z: int) -> int:
	var key: Vector2i = _block_of(x, z)
	if _tile_blocks.has(key):
		var buf: PackedInt32Array = _tile_blocks[key]
		var dx: int = x - (key.x * BLOCK - RING)
		var dz: int = z - (key.y * BLOCK - RING)
		return buf[dz * TILE_STRIDE + dx]
	var t: int = world.get_tile(x, 0, z)
	if t >= Constants.RAIL_FIRST and t <= Constants.RAIL_LAST:
		return Constants.T_AIR
	return t


# Uploads the light map for the shader: one RGB8 texel per tile, nearest
# filtered, so the fragment shader gets the same values _light_buf holds and
# blends them exactly as _max_with_light() did on the CPU.
func _upload_light() -> void:
	var w: int = _light_region.size.x
	var h: int = _light_region.size.y
	if w <= 0 or h <= 0:
		return
	var n: int = w * h
	if _light_px.size() != n * 3:
		_light_px.resize(n * 3)
		_light_px.fill(0)
	for i in n:
		var b: int = i * 3
		_light_px[b] = int(clampf(_light_buf[b], 0.0, 1.0) * 255.0)
		_light_px[b + 1] = int(clampf(_light_buf[b + 1], 0.0, 1.0) * 255.0)
		_light_px[b + 2] = int(clampf(_light_buf[b + 2], 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, _light_px)
	# ImageTexture.update() requires matching dimensions: a same-area resize
	# (w/h swapped, n unchanged) must recreate, not update.
	if _light_tex == null or _light_last_w != w or _light_last_h != h:
		_light_tex = ImageTexture.create_from_image(img)
		_light_last_w = w
		_light_last_h = h
	else:
		_light_tex.update(img)
	if _material == null:
		return
	_material.set_shader_parameter("light_tex", _light_tex)
	_material.set_shader_parameter("light_origin", Vector2(_light_region.position))
	_material.set_shader_parameter("light_size", Vector2(w, h))


# Thin one-shot entry point over rebuild_light_sync, kept for external callers
# (tests/lighting_probe.gd calls it by name). Internal code uses
# rebuild_light_sync directly.
func rebuild_light(region: Rect2i) -> void:
	rebuild_light_sync(region)


# Runs all four phases back to back into _light_work and finishes. This is the
# single-shot reference the amortized state machine is compared against (probe
# check A3), and the edge-case path (first frame, wall edit before a region).
func rebuild_light_sync(region: Rect2i) -> void:
	_light_begin(region)
	# LIGHT_CHUNKS advances is the expected cost; the guard is a belt-and-braces
	# bound so a future phase table cannot hang a headless probe.
	var guard: int = 0
	while _light_phase != LightPhase.IDLE:
		_light_advance()
		guard += 1
		if guard > 4096:
			push_error("[WorldRenderer] light sweep did not reach IDLE in %d advances" % guard)
			_light_finish()
			break


func _push_quad(
	rect: Rect2, uv_rect: Rect2, color: Color,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var base: int = verts.size()
	verts.append(rect.position)
	verts.append(rect.position + Vector2(rect.size.x, 0.0))
	verts.append(rect.position + rect.size)
	verts.append(rect.position + Vector2(0.0, rect.size.y))
	uvs.append(uv_rect.position)
	uvs.append(uv_rect.position + Vector2(uv_rect.size.x, 0.0))
	uvs.append(uv_rect.position + uv_rect.size)
	uvs.append(uv_rect.position + Vector2(0.0, uv_rect.size.y))
	for i in 4:
		colors.append(color)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base)
	indices.append(base + 3)
	indices.append(base + 2)



# ============================================================
#	Draw
# ============================================================
# No backdrop is painted here. It used to fill the underground canvas with
# Constants.CAVE_BG_DEEP, and because that happened in the default canvas layer
# at z_index -10 while SkyLayer's plates sit on CanvasLayer -50, it painted OVER
# every painterly background: cave air showed a flat dark blue box instead of
# the biome plate. SkyLayer owns the backdrop now — its BackgroundLayer carries
# an opaque UNDERGROUND_VOID ColorRect under the plates. Do not reintroduce a
# backdrop fill here.

func _draw() -> void:
	if _atlas == null:
		return
	var screen: Rect2i = _block_range(_screen_tiles(), 0)
	# Walls first, over the same block range: they are the backdrop behind the
	# blocks. Two separate loops, not one loop per block — within a single
	# _draw() the painter's order is call order, so interleaving would let block
	# (0,0) be overpainted by wall (1,0). No z_index: these are draw calls inside
	# one CanvasItem.
	for bz in range(screen.position.y, screen.end.y):
		for bx in range(screen.position.x, screen.end.x):
			var wall: Variant = _wall_blocks.get(Vector2i(bx, bz))
			if wall != null:
				draw_mesh(wall as ArrayMesh, _atlas)
	for bz2 in range(screen.position.y, screen.end.y):
		for bx2 in range(screen.position.x, screen.end.x):
			var mesh: Variant = _blocks.get(Vector2i(bx2, bz2))
			if mesh != null:
				draw_mesh(mesh as ArrayMesh, _atlas)

	# Furniture overlay: draw item PNGs on top of furniture tiles.
	_draw_furniture_overlay(screen)


# Draw item PNGs for furniture tiles (doors, chairs, chests, etc.) on top of
# their colored base tiles. PNGs are loaded once and cached.
func _draw_furniture_overlay(screen: Rect2i) -> void:
	if world == null:
		return
	var tile_w: float = float(Constants.TILE_W)
	var tile_h: float = float(Constants.TILE_H)
	# Draw furniture as 32x32 sprites anchored at the tile's bottom-left, so
	# tall furniture overflows upward naturally (like Terraria).
	var sprite_w: float = 32.0
	var sprite_h: float = 32.0
	var offset_x: float = (tile_w - sprite_w) / 2.0
	var offset_y: float = tile_h - sprite_h
	# `screen` is in block coordinates; expand to tile range for _tile_cached().
	var tile_x0: int = screen.position.x * BLOCK - RING
	var tile_x1: int = screen.end.x * BLOCK + RING
	var tile_z0: int = screen.position.y * BLOCK - RING
	var tile_z1: int = screen.end.y * BLOCK + RING
	for bz in range(tile_z0, tile_z1):
		for bx in range(tile_x0, tile_x1):
			var tile: int = _tile_cached(bx, bz)
			# Air tiles have no furniture; skip before the item lookup.
			if tile < 0:
				continue
			# Most tiles are not furniture: bail out before the item-registry
			# lookup, which is a Dictionary hit per tile every frame.
			if not FURNITURE_TILES.has(tile):
				continue
			var item_id: String = ItemRegistry.tile_to_item(tile)
			# door_open (162) isn't in PLACEABLE — map it manually.
			if item_id.is_empty() and tile == Constants.T_DOOR_OPEN:
				item_id = "door"
			if item_id.is_empty():
				continue
			var tex: Texture2D = _furniture_tex.get(item_id, null)
			if tex == null:
				var path: String = "res://assets/items/%s.png" % item_id
				if not ResourceLoader.exists(path):
					continue
				tex = load(path) as Texture2D
				if tex == null:
					continue
				_furniture_tex[item_id] = tex
			var rect: Rect2 = Rect2(
				float(bx) * tile_w + offset_x,
				-float(bz) * tile_h + offset_y,
				sprite_w, sprite_h
			)
			draw_texture_rect(tex, rect, false)

# ============================================================
#	Picking
# ============================================================

# Tile under a screen point. The 2D grid maps straight through, so this is a
# single cell lookup with no search over neighbours.
func pick_cell(screen_pos: Vector2) -> Vector3i:
	if world == null:
		return Vector3i(-1, 0, -1)
	var t: Vector2i = Constants.screen_to_tile(screen_pos)
	if t.y < 0 or t.y >= world.depth:
		return Vector3i(-1, 0, -1)
	return Vector3i(t.x, 0, t.y)
