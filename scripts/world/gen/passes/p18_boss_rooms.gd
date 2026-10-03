extends GenPass

# Pass 18 · Phase 4 · boss_rooms
# The 11 underground arenas at their spec depths: a flat floor under a dome.
# Each is marked META_ROOM and recorded in grid.rooms with its kind, so later
# tasks fill it (flooded, hive, magma...). Special cases:
#   secret  the Forgotten King's room is sealed in a solid crystal_rock shell
#           so no tunnel finds it by accident
#   bridge  the Mouth's Keeper's hall has a pit in the middle of its floor
#   final   The Mouth: well_stone floor and pillars at both ends
# Every arena gets FLOOR_ROWS of solid host rock under it first.

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const FLOOR_ROWS := 3


func _init() -> void:
	super("boss_rooms", 4)


func run(grid: WorldGrid) -> void:
	for b: Array in grid.plans["cave_plan"]["boss_rooms"]:
		var id: String = b[0]
		var x: int = b[1]
		var z_floor: int = b[2]
		var half_w: int = b[3]
		var half_h: int = b[4]
		var kind: String = b[5]
		if kind == "secret":
			_shell(grid, x, z_floor, half_w, half_h)
		# A fight needs a floor: tunnels that ran under the arena are closed
		# with a few rows of the layer's own rock.
		var host := WorldGenConfig.host_rock(grid.layer_at(x, z_floor - 2), WorldGenConfig.SEA_LEVEL - z_floor)
		for cx in range(x - half_w, x + half_w + 1):
			CaveCarver.fill(grid, cx, z_floor - FLOOR_ROWS, z_floor - 1, host)
		for cx in range(x - half_w, x + half_w + 1):
			var t := absf(float(cx - x)) / float(half_w)
			var height := int(float(2 * half_h) * (0.55 + 0.45 * sqrt(maxf(1.0 - t * t, 0.0))))
			CaveCarver.span(grid, cx, z_floor, z_floor + height, Constants.CAVE_CHAMBER)
			_mark_room(grid, cx, z_floor, z_floor + height)
		if kind == "bridge":
			var pw: int = C.BRIDGE_PIT.x / 2
			for cx in range(x - pw, x + pw + 1):
				CaveCarver.span(grid, cx, z_floor - C.BRIDGE_PIT.y, z_floor - 1, Constants.CAVE_CHAMBER)
				_mark_room(grid, cx, z_floor - C.BRIDGE_PIT.y, z_floor - 1)
		if kind == "final":
			for cx in range(x - half_w - 2, x + half_w + 3):
				CaveCarver.fill(grid, cx, z_floor - 2, z_floor - 1, Constants.T_WELL_STONE)
			for side: int in [-1, 1]:
				for k in 3:
					CaveCarver.fill(grid, x + side * (half_w - 4 - k), z_floor, z_floor + half_h, Constants.T_WELL_STONE)
		grid.rooms.append({"kind": "boss", "id": id, "boss_kind": kind, "x": x, "z": z_floor,
			"half_w": half_w, "half_h": half_h})


# Solid rock around a sealed room, laid before the room is carved, so tunnels
# that ran through this spot are closed off again.
func _shell(grid: WorldGrid, x: int, z_floor: int, half_w: int, half_h: int) -> void:
	var s: int = C.SECRET_SHELL
	for cx in range(x - half_w - s, x + half_w + s + 1):
		CaveCarver.fill(grid, cx, z_floor - s, z_floor + 2 * half_h + s, Constants.T_CRYSTAL_ROCK)


func _mark_room(grid: WorldGrid, x: int, z0: int, z1: int) -> void:
	if not grid.in_x(x):
		return
	var base := (x + grid.half_width) * grid.height
	for z in range(maxi(z0, 0), mini(z1, grid.height - 1) + 1):
		if grid.tiles[base + z] == 0:
			grid.meta[base + z] = grid.meta[base + z] | WorldGrid.META_ROOM
