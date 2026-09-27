class_name WorldRenderer
extends Node2D

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H
const ELEV := Constants.TILE_ELEV

const VIEW_DEPTH_BELOW := 40
const VIEW_DEPTH_ABOVE := 25

const KENNEY_W := 132
const KENNEY_SCALE := 64.0 / 132.0

# Anchor: the diamond center inside the Kenney sprite.
# Flat tiles are 83px tall with the diamond occupying the top 66px.
const ANCHOR := Vector2(66.0, 33.0) * KENNEY_SCALE

# ============================================================
#	TILE MAPPING — edit these numbers to change appearance
# ============================================================
# Try different numbers to find the grass/stone/dirt/snow tiles.
# Flat tiles are 83px tall, wall tiles are 99 or 131px.
const MAP_GRASS_FLAT := 0
const MAP_GRASS_WALL_N := 1
const MAP_GRASS_WALL_S := 2
const MAP_GRASS_WALL_E := 3
const MAP_GRASS_WALL_W := 4

const MAP_DIRT_FLAT := 16
const MAP_STONE_FLAT := 32
const MAP_SNOW_FLAT := 48
const MAP_SAND_FLAT := 64

# ============================================================

var world: WorldData
var chunk_manager: ChunkManager
var tileset: KenneyTileset

var view_z_min: int = 0
var view_z_max: int = 1024

var draw_list: Array = []
var last_drawn_version: int = -1
var needs_redraw: bool = false

func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	tileset = KenneyTileset.new()
	request_redraw()

func request_redraw() -> void: needs_redraw = true
func redraw_all() -> void: needs_redraw = true

func set_view_z(player_z: int) -> void:
	var new_min := clampi(player_z - VIEW_DEPTH_BELOW, 0, world.depth - 1)
	var new_max := clampi(player_z + VIEW_DEPTH_ABOVE, 0, world.depth - 1)
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		needs_redraw = true

func _process(_delta: float) -> void:
	if chunk_manager == null or world == null: return
	if chunk_manager.get_version() != last_drawn_version:
		needs_redraw = true
	if needs_redraw:
		_build_draw_list()
		last_drawn_version = chunk_manager.get_version()
		needs_redraw = false
		queue_redraw()

func _build_draw_list() -> void:
	draw_list.clear()
	var chunk_coords: Array = chunk_manager.get_loaded_chunks()
	for coord in chunk_coords:
		var c: Vector2i = coord
		var x0: int = c.x * Constants.CHUNK_X
		var y0: int = c.y * Constants.CHUNK_Y
		for ly in Constants.CHUNK_Y:
			for lx in Constants.CHUNK_X:
				var wx := x0 + lx
				var wy := y0 + ly
				var top_z := -1
				var top_tile := Constants.T_AIR
				for z in range(view_z_max, view_z_min - 1, -1):
					var t := world.get_tile(wx, wy, z)
					if t == Constants.T_AIR: continue
					top_z = z
					top_tile = t
					break
				if top_z < 0: continue
				draw_list.append({"x": wx, "y": wy, "z": top_z, "tile": top_tile})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["x"]) + int(a["y"])
		var sb: int = int(b["x"]) + int(b["y"])
		if sa != sb: return sa < sb
		return int(a["z"]) < int(b["z"]))

func _draw() -> void:
	if world == null or tileset == null: return
	for entry in draw_list:
		_draw_column(entry["x"], entry["y"], entry["z"], entry["tile"])

func _draw_column(x: int, y: int, z: int, tile: int) -> void:
	var idx := _tile_index_for(tile)
	var tex := tileset.get_tile(idx)
	if tex == null: return

	var center := Constants.iso_to_screen(x, y, z)
	var sprite_pos := center - ANCHOR
	var sprite_size := Vector2(float(tex.get_width()) * KENNEY_SCALE, float(tex.get_height()) * KENNEY_SCALE)

	draw_texture_rect(tex, Rect2(sprite_pos, sprite_size), false)

func _tile_index_for(tile: int) -> int:
	match tile:
		Constants.T_GRASS: return MAP_GRASS_FLAT
		Constants.T_DIRT: return MAP_DIRT_FLAT
		Constants.T_STONE: return MAP_STONE_FLAT
		Constants.T_SAND: return MAP_SAND_FLAT
		Constants.T_SNOW: return MAP_SNOW_FLAT
		Constants.T_WOOD: return MAP_DIRT_FLAT
		Constants.T_LEAVES: return MAP_GRASS_FLAT
		Constants.T_GRAVEL: return MAP_STONE_FLAT
		Constants.T_ROCK: return MAP_STONE_FLAT
		Constants.T_COPPER: return MAP_STONE_FLAT
		Constants.T_IRON: return MAP_STONE_FLAT
		Constants.T_GOLD: return MAP_STONE_FLAT
		Constants.T_CRYSTAL: return MAP_STONE_FLAT
		Constants.T_OBSIDIAN: return MAP_STONE_FLAT
		Constants.T_BEDROCK: return MAP_STONE_FLAT
		Constants.T_ROAD: return MAP_DIRT_FLAT
		Constants.T_AIR: return -1
	return -1

func pick_cell(screen_pos: Vector2) -> Vector3i:
	if chunk_manager == null or world == null: return Vector3i(-1, -1, -1)
	var mid_z := (view_z_min + view_z_max) / 2
	var iso := Constants.screen_to_iso(screen_pos + Vector2(0, float(mid_z) * ELEV))
	var base_x := int(floor(iso.x))
	var base_y := int(floor(iso.y))
	var best := Vector3i(-1, -1, -1)
	var best_dist := 999999.0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var tx := base_x + dx
			var ty := base_y + dy
			var tz := -1
			for z in range(view_z_max, view_z_min - 1, -1):
				if world.get_tile(tx, ty, z) != Constants.T_AIR:
					tz = z
					break
			if tz < 0: continue
			var c := Constants.iso_to_screen(tx, ty, tz)
			var ddx := absf(c.x - screen_pos.x)
			var ddy := absf(c.y - screen_pos.y)
			var nx := ddx / (float(TILE_W) * 0.5)
			var ny := ddy / (float(TILE_H) * 0.5)
			if nx + ny <= 1.0:
				var dist := ddx + ddy
				if dist < best_dist:
					best_dist = dist
					best = Vector3i(tx, ty, tz)
	return best