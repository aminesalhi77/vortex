class_name SmoothRules
extends RefCounted

# ============================================================
#	Smooth blocks — which pieces a cell is drawn from (task 13)
# ============================================================
# Pure decision logic, no drawing. Ported 1:1 from
# cline_tasks/smooth_blocks/smooth_ref.py (quarter_state / cell_decisions) and
# checked against every cell in cases.json by tests/smooth_probe.gd.
#
# Works on BLOCK IDS (the catalog's string ids: "dirt", "stone", ...), not on
# Constants.T_* numbers, so it is the same before and after task 09 Part A. The
# renderer turns its tile number into a block id first (block_id_for_tile()).
#
# A cell's neighbourhood is passed as 9 block ids, row-major from the TOP row:
#   [nw, n, ne,
#    w,  c, e,
#    sw, s, se]
# ("n" is z + 1: the world's z grows upward.)

const RULES_PATH := "res://data/smooth_rules.json"
const AIR := "air"

const QUARTERS: Array[String] = ["NW", "NE", "SW", "SE"]
# Per quarter: horizontal side (-1 = W, +1 = E) and vertical side (+1 = N, -1 = S).
const QDX: Array[int] = [-1, 1, -1, 1]
const QDZ: Array[int] = [1, 1, -1, -1]

const STATES: Array[String] = ["FULL", "V", "VF", "H", "HF", "HV", "CUT"]
const S_FULL := 0
const S_V := 1
const S_VF := 2
const S_H := 3
const S_HF := 4
const S_HV := 5
const S_CUT := 6

const SIDES: Array[String] = ["N", "E", "S", "W"]
const CLIPS: Array[String] = ["none", "start", "end", "both"]
const PROFILES := 4

static var _loaded: bool = false
static var _open: Dictionary = {}
static var _no_shape: Dictionary = {}
static var _soft: Dictionary = {}
static var _turf: Dictionary = {}
static var _creep: Dictionary = {}
static var _family: Dictionary = {}
static var _natural: Dictionary = {}
static var _tile_to_block: Dictionary = {}


static func load_rules(path: String = RULES_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SmoothRules: cannot read %s" % path)
		return false
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("SmoothRules: %s is not a JSON object" % path)
		return false
	var d: Dictionary = data
	_open = _as_set(d["open"])
	_no_shape = _as_set(d["no_shape"])
	_soft = _as_set(d["soft"])
	_turf = _as_set(d["turf"])
	_natural = _as_set(d["natural"])
	_creep = d["creep_rank"]
	_family = d["family"]
	_tile_to_block = {}
	var ids: Dictionary = d["constants_tile_ids"]
	for k: Variant in ids.keys():
		_tile_to_block[int(str(k))] = str(ids[k])
	_loaded = true
	return true


static func _as_set(arr: Variant) -> Dictionary:
	var out: Dictionary = {}
	for v: Variant in arr:
		out[str(v)] = true
	return out


static func _ensure() -> void:
	if not _loaded:
		load_rules()


# Constants.T_* number -> block id, for the 32 tile types the game has before
# task 09 Part A. AFTER 09A: look the id up in the block registry here instead
# (tile number -> catalog block id) and keep the "tile_%d" fallback.
# A tile this table doesn't know becomes "tile_<n>": a solid block with no piece
# sheet, so it is drawn exactly as before and never mistaken for open space.
static func block_id_for_tile(tile: int) -> String:
	_ensure()
	if _tile_to_block.has(tile):
		return str(_tile_to_block[tile])
	return "tile_%d" % tile


# ------------------------------------------------------------ the rules
static func family(t: String) -> String:
	return str(_family.get(t, t))


static func is_open(t: String) -> bool:
	return _open.has(t)


static func solid_shape(t: String) -> bool:
	return not _open.has(t) and not _no_shape.has(t)


static func is_soft(t: String) -> bool:
	return _soft.has(t)


static func is_no_shape(t: String) -> bool:
	return _no_shape.has(t)


# Is neighbour n open space, seen from block t?
static func is_open_for(t: String, n: String) -> bool:
	if _open.has(n):
		return true
	return _soft.has(n) != _soft.has(t)


static func joins(a: String, b: String) -> bool:
	if _open.has(a) or _open.has(b):
		return false
	return a == b or family(a) == family(b)


static func creep_rank(t: String) -> int:
	return int(_creep.get(t, 2))


# Rule 4: does block a reach into block b? Ties go to the alphabetically
# smaller id (plain string comparison, as in the Python reference).
static func wins(a: String, b: String) -> bool:
	var ra: int = creep_rank(a)
	var rb: int = creep_rank(b)
	return ra > rb or (ra == rb and a < b)


# Rule 4 applies between a and b: different natural blocks, except a grass cap
# and the soil it grows on.
static func mixes(a: String, b: String) -> bool:
	if a == b or not (_natural.has(a) and _natural.has(b)):
		return false
	if _soft.has(a) or _soft.has(b) or not solid_shape(a) or not solid_shape(b):
		return false
	if (_turf.has(a) or _turf.has(b)) and joins(a, b):
		return false
	return true


# State of one quarter of block t, given its horizontal neighbour h, vertical
# neighbour v and the diagonal d between them (all as seen from that quarter).
static func quarter_state(t: String, h: String, v: String, d: String) -> int:
	var ho: bool = is_open_for(t, h)
	var vo: bool = is_open_for(t, v)
	var fillet_next: bool = not _soft.has(t) and solid_shape(d) and not _soft.has(d)
	if ho and vo:
		return S_HV
	if vo:
		return S_VF if (_open.has(v) and fillet_next) else S_V
	if ho:
		return S_HF if (_open.has(h) and fillet_next) else S_H
	if mixes(t, h) and mixes(t, v) and wins(h, t) and wins(v, t):
		return S_CUT
	return S_FULL


# Rule 3: does an open cell get a fillet in this quarter (and of which block)?
# Returns "" when it doesn't.
static func fillet_block(h: String, v: String) -> String:
	if solid_shape(h) and solid_shape(v) and not _soft.has(h) and not _soft.has(v):
		return v
	return ""


# Same 32-bit hash as smooth_ref.h32().
static func h32(a: int, b: int, c: int) -> int:
	var h: int = 2166136261
	for v: int in [a, b, c]:
		h = ((h ^ (v & 0xffffffff)) * 16777619) & 0xffffffff
	h = h ^ (h >> 15)
	return h


# Ragged profile of the edge between two cells. A vertical edge (cells side by
# side) is keyed by the LEFT cell, a horizontal edge by the LOWER cell.
static func profile_for(edge_x: int, edge_z: int, vertical_edge: bool) -> int:
	return h32(edge_x, edge_z, 1 if vertical_edge else 2) % PROFILES


# ------------------------------------------------------------ one cell
static func _q(nb: Array, dx: int, dz: int) -> String:
	# dz +1 is up = the top row of the 3x3
	return str(nb[(1 - dz) * 3 + (1 + dx)])


# Everything the renderer needs for the cell at world (x, z). Keys:
#   "fillets": Array of {quarter:int, block:String}            (open cells)
#   "plain": true                                               (liquids, cactus)
#   "quarters": PackedInt32Array of 4 states (NW, NE, SW, SE)   (blocks)
#   "cut_fills": Dictionary quarter:int -> winner block          (blocks)
#   "strips": Array of {side:int, block:String, profile:int, clip:int}  (blocks)
static func decide(nb: Array, x: int, z: int) -> Dictionary:
	_ensure()
	var t: String = str(nb[4])
	var out: Dictionary = {}
	if _open.has(t):
		var fil: Array = []
		for qi in 4:
			var b: String = fillet_block(_q(nb, QDX[qi], 0), _q(nb, 0, QDZ[qi]))
			if b != "":
				fil.append({"quarter": qi, "block": b})
		out["fillets"] = fil
		return out
	if _no_shape.has(t):
		out["plain"] = true
		return out
	var st := PackedInt32Array([0, 0, 0, 0])
	var cut: Dictionary = {}
	for qi in 4:
		var h: String = _q(nb, QDX[qi], 0)
		var v: String = _q(nb, 0, QDZ[qi])
		var dg: String = _q(nb, QDX[qi], QDZ[qi])
		st[qi] = quarter_state(t, h, v, dg)
		if st[qi] == S_CUT:
			cut[qi] = v
	out["quarters"] = st
	out["cut_fills"] = cut
	var strips: Array = []
	# side: N E S W. The two quarters at the ends of each side (start, end).
	var side_dx: Array[int] = [0, 1, 0, -1]
	var side_dz: Array[int] = [1, 0, -1, 0]
	var ends: Array = [[0, 1], [1, 3], [2, 3], [0, 2]]
	for si in 4:
		var b: String = _q(nb, side_dx[si], side_dz[si])
		if not (mixes(t, b) and wins(b, t)):
			continue
		var prof: int
		if side_dx[si] != 0:
			prof = profile_for(mini(x, x + side_dx[si]), z, true)
		else:
			prof = profile_for(x, mini(z, z + side_dz[si]), false)
		var e: Array = ends[si]
		var cs: bool = st[int(e[0])] != S_FULL and st[int(e[0])] != S_CUT
		var ce: bool = st[int(e[1])] != S_FULL and st[int(e[1])] != S_CUT
		var clip: int = 3 if (cs and ce) else (1 if cs else (2 if ce else 0))
		strips.append({"side": si, "block": b, "profile": prof, "clip": clip})
	out["strips"] = strips
	return out


# The ragged profile for a strip on `side` (0..3 = N E S W) of the cell (x, z).
# decide() already fills this in; the renderer uses it when it reuses a cached
# decision for a cell at another position.
static func strip_profile(side: int, x: int, z: int) -> int:
	if side == 1:
		return profile_for(x, z, true)
	if side == 3:
		return profile_for(x - 1, z, true)
	if side == 0:
		return profile_for(x, z, false)
	return profile_for(x, z - 1, false)


# True when a block cell can use the one-quad fast path: all four quarters FULL
# and nothing drawn into it from outside (no strips).
static func is_plain_block(d: Dictionary) -> bool:
	if not d.has("quarters"):
		return false
	var st: PackedInt32Array = d["quarters"]
	for s: int in st:
		if s != S_FULL:
			return false
	return (d["strips"] as Array).is_empty()


# ------------------------------------------------------------ piece sheet layout
# Rects inside one block's <block>_pieces.png (see pieces/layout.json).
static func quarter_rect(variant: int, quarter: int, state: int) -> Rect2i:
	return Rect2i((quarter * 7 + state) * 8, variant * 8, 8, 8)


static func fill_rect(variant: int, quarter: int, fillet: bool) -> Rect2i:
	return Rect2i((quarter * 2 + (1 if fillet else 0)) * 8, 24 + variant * 8, 8, 8)


static func strip_rect(variant: int, side: int, profile: int, clip: int) -> Rect2i:
	return Rect2i((profile * 4 + clip) * 16, 48 + (side * 3 + variant) * 16, 16, 16)


# Pixel offset of a quarter inside its 16x16 cell (x right, y DOWN in the image).
static func quarter_offset(quarter: int) -> Vector2i:
	return Vector2i(8 if (quarter == 1 or quarter == 3) else 0, 8 if quarter >= 2 else 0)
