class_name RailShapes
extends RefCounted

# ============================================================
#	Rail geometry (rails pack) — the one place that knows what a rail tile IS.
# ============================================================
#	A rail lives in a tile cell like any block, but it is a prop: non-solid,
#	never drawn by the terrain mesh (WorldRenderer aliases it to air) and drawn
#	in HD by RailLayer. Its SHAPE is part of its id (Constants.T_RAIL*), so the
#	cart physics, the art and world generation all read one table and nobody
#	ever infers a slope from the neighbours at ride time.
#
#	Heights are pixels above the BOTTOM edge of the rail's own cell, measured
#	at the top of the rail head, which is where a wheel touches:
#	  FLAT    left RAIL_TOP          right RAIL_TOP
#	  RAMP_E  left RAIL_TOP          right RAIL_TOP + TILE_H   (rises east)
#	  RAMP_W  left RAIL_TOP + TILE_H right RAIL_TOP            (rises west)
#	Two cells connect when one's exit edge and the other's entry edge sit at the
#	same ABSOLUTE height (z * TILE_H + edge). That one rule gives slopes, peaks
#	and forks (two successors sharing one exit) without any extra state.
# ============================================================

enum Shape { FLAT, RAMP_E, RAMP_W }

# Kind groups. At a fork the cart prefers the branch of its own group, so a
# world railway (standard) runs straight past the rusted inclines that hang off
# it, and holding up/down picks the other branch.
enum Group { STANDARD, RUSTED }

const RAIL_TOP := 4.0
const TILE := 16.0

# tile -> [shape, group, special]
#   special: "" | "boost_e" | "boost_w" | "brake" | "bumper"
const INFO := {
	Constants.T_RAIL: [Shape.FLAT, Group.STANDARD, ""],
	Constants.T_RAIL_RAMP_E: [Shape.RAMP_E, Group.STANDARD, ""],
	Constants.T_RAIL_RAMP_W: [Shape.RAMP_W, Group.STANDARD, ""],
	Constants.T_RAIL_RUSTED: [Shape.FLAT, Group.RUSTED, ""],
	Constants.T_RAIL_RUSTED_RAMP_E: [Shape.RAMP_E, Group.RUSTED, ""],
	Constants.T_RAIL_RUSTED_RAMP_W: [Shape.RAMP_W, Group.RUSTED, ""],
	Constants.T_RAIL_BOOST_E: [Shape.FLAT, Group.STANDARD, "boost_e"],
	Constants.T_RAIL_BOOST_W: [Shape.FLAT, Group.STANDARD, "boost_w"],
	Constants.T_RAIL_BRAKE: [Shape.FLAT, Group.STANDARD, "brake"],
	Constants.T_RAIL_BUMPER: [Shape.FLAT, Group.STANDARD, "bumper"],
}

# Shaped families: [FLAT, RAMP_E, RAMP_W]. Only these re-shape on placement.
const TRACK_FAMILY: Array[int] = [Constants.T_RAIL, Constants.T_RAIL_RAMP_E, Constants.T_RAIL_RAMP_W]
const RUSTED_FAMILY: Array[int] = [Constants.T_RAIL_RUSTED, Constants.T_RAIL_RUSTED_RAMP_E, Constants.T_RAIL_RUSTED_RAMP_W]


static func is_rail(tile: int) -> bool:
	return Constants.is_rail(tile)


static func shape(tile: int) -> int:
	var e: Variant = INFO.get(tile, null)
	if e == null:
		return Shape.FLAT
	return int((e as Array)[0])


static func group(tile: int) -> int:
	var e: Variant = INFO.get(tile, null)
	if e == null:
		return Group.STANDARD
	return int((e as Array)[1])


static func special(tile: int) -> String:
	var e: Variant = INFO.get(tile, null)
	if e == null:
		return ""
	return str((e as Array)[2])


# -1 = rises west, 0 = flat, +1 = rises east (height per horizontal pixel).
static func slope(tile: int) -> int:
	match shape(tile):
		Shape.RAMP_E:
			return 1
		Shape.RAMP_W:
			return -1
	return 0


static func left_edge(tile: int) -> float:
	return RAIL_TOP + (TILE if shape(tile) == Shape.RAMP_W else 0.0)


static func right_edge(tile: int) -> float:
	return RAIL_TOP + (TILE if shape(tile) == Shape.RAMP_E else 0.0)


# Rail-head height above the cell bottom at u in [0, 1] across the cell.
static func height_at(tile: int, u: float) -> float:
	return lerpf(left_edge(tile), right_edge(tile), clampf(u, 0.0, 1.0))


# Screen Y of the rail head at world pixel x inside cell (cell_x, cell_z). The
# cell's bottom edge is at -(cell_z - 1) * TILE_H in screen space.
static func surface_y(tile: int, cell_x: int, cell_z: int, px: float) -> float:
	var u: float = (px - float(cell_x) * TILE) / TILE
	var bottom: float = -float(cell_z - 1) * TILE
	return bottom - height_at(tile, u)


# Which member of a shaped family a cell should be. Flat-only rails ignore it.
static func shaped(tile: int, s: int) -> int:
	var fam: Array[int] = family_of(tile)
	if fam.is_empty():
		return tile
	return fam[s]


static func family_of(tile: int) -> Array[int]:
	if TRACK_FAMILY.has(tile):
		return TRACK_FAMILY
	if RUSTED_FAMILY.has(tile):
		return RUSTED_FAMILY
	var none: Array[int] = []
	return none


# The tile a cell holds for a planned path: p_prev / p / p_next are the rail Z
# of columns x-1, x, x+1 (any can be the same as p). A path where two opposite
# steps touch (a one-column valley or peak) is never planned — see
# RailPlanner — so at most one of the two tests can be true.
static func tile_for_path(base: int, p_prev: int, p: int, p_next: int) -> int:
	if p_next == p + 1:
		return shaped(base, Shape.RAMP_E)
	if p_prev == p + 1:
		return shaped(base, Shape.RAMP_W)
	return shaped(base, Shape.FLAT)


# ------------------------------------------------------------
#	Connectivity
# ------------------------------------------------------------

# Absolute height (pixels above z = 0's bottom) of a cell's edge.
static func abs_edge(tile: int, z: int, east: bool) -> float:
	return float(z - 1) * TILE + (right_edge(tile) if east else left_edge(tile))


# Rail cells in column x + dir that accept the exit of (x, z, tile) going dir.
# Returns Vector3i(z, tile, 0) rows, highest first. `get_tile` is
# Callable(x: int, z: int) -> int, so this runs against a WorldData, a
# WorldGrid or a test fixture alike.
static func successors(get_tile: Callable, x: int, z: int, tile: int, dir: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var exit_h: float = abs_edge(tile, z, dir > 0)
	var nx: int = x + dir
	for dz: int in [1, 0, -1]:
		var nz: int = z + dz
		var t: int = int(get_tile.call(nx, nz))
		if not is_rail(t):
			continue
		var entry_h: float = abs_edge(t, nz, dir < 0)
		if absf(entry_h - exit_h) < 0.5:
			out.append(Vector3i(nz, t, 0))
	return out


# Picks one successor. `steer` > 0 (up held) takes the highest branch, < 0
# (down held) the lowest; with no steer the cart stays in its own group, then
# keeps its slope, then takes the highest. Returns Vector3i(z, tile, 1) or
# Vector3i(0, -1, 0) when the track ends.
static func pick_successor(cands: Array[Vector3i], cur_tile: int, steer: int) -> Vector3i:
	if cands.is_empty():
		return Vector3i(0, Constants.T_AIR, 0)
	if cands.size() == 1:
		var only: Vector3i = cands[0]
		return Vector3i(only.x, only.y, 1)
	if steer > 0:
		var hi: Vector3i = cands[0]
		return Vector3i(hi.x, hi.y, 1)
	if steer < 0:
		var lo: Vector3i = cands[cands.size() - 1]
		return Vector3i(lo.x, lo.y, 1)
	var g: int = group(cur_tile)
	var s: int = slope(cur_tile)
	var best: Vector3i = cands[0]
	var best_score: int = 1 << 20
	for c: Vector3i in cands:
		var score: int = 0
		if group(c.y) != g:
			score += 100
		score += absi(slope(c.y) - s) * 10
		if score < best_score:
			best_score = score
			best = c
	return Vector3i(best.x, best.y, 1)


# ------------------------------------------------------------
#	Placement auto-shape (player-built track)
# ------------------------------------------------------------

# Height (RAIL_TOP or RAIL_TOP + TILE) the cell (x, z) must present on one side
# to join an existing neighbour, or -1.0 when nothing is there to join. Joining
# a neighbour at the same level wins over climbing up to one.
static func _side_need(get_tile: Callable, x: int, z: int, east: bool) -> float:
	var nx: int = x + (1 if east else -1)
	var low: float = float(z - 1) * TILE + RAIL_TOP
	var high: float = low + TILE
	var found_high: bool = false
	for dz: int in [0, -1, 1]:
		var nz: int = z + dz
		var t: int = int(get_tile.call(nx, nz))
		if not is_rail(t):
			continue
		var h: float = abs_edge(t, nz, not east)
		if absf(h - low) < 0.5:
			return RAIL_TOP
		if absf(h - high) < 0.5:
			found_high = true
	return RAIL_TOP + TILE if found_high else -1.0


# The family member a shaped rail at (x, z) should be, given its neighbours.
static func auto_shape(get_tile: Callable, x: int, z: int, tile: int) -> int:
	if family_of(tile).is_empty():
		return tile
	var w: float = _side_need(get_tile, x, z, false)
	var e: float = _side_need(get_tile, x, z, true)
	var high: float = RAIL_TOP + TILE
	if is_equal_approx(e, high) and not is_equal_approx(w, high):
		return shaped(tile, Shape.RAMP_E)
	if is_equal_approx(w, high) and not is_equal_approx(e, high):
		return shaped(tile, Shape.RAMP_W)
	return shaped(tile, Shape.FLAT)


# Cells whose shape may change when (x, z) gains or loses a rail.
static func neighbours(x: int, z: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx: int in [-1, 1]:
		for dz: int in [-1, 0, 1]:
			out.append(Vector2i(x + dx, z + dz))
	return out


# True when a rail at (x, z) has something to join on that side (drives the
# end-plate art and nothing else).
static func connected(get_tile: Callable, x: int, z: int, tile: int, east: bool) -> bool:
	return not successors(get_tile, x, z, tile, 1 if east else -1).is_empty()


# The item a rail drops and the booster direction a placement should use.
static func boost_for_facing(facing_x: float) -> int:
	return Constants.T_RAIL_BOOST_W if facing_x < 0.0 else Constants.T_RAIL_BOOST_E
