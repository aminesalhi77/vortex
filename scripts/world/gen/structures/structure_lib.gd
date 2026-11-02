class_name StructureLib
extends RefCounted

# ============================================================
#	Shared helpers for every structure pass (pack: cline_tasks_structures)
# ============================================================
#	Data:      data/structures.json      families, blueprints, palettes, styles
#	           data/structure_loot.json  chest pools (drop_tables.json format)
#	Planning:  p27_structures_plan.gd decides every site from config + frame +
#	           the cave plan. It never reads tiles (determinism rule 5).
#	Stamping:  one pass per family reads its sites from the plan, may read
#	           tiles inside its own claim to fit the site, and writes tiles,
#	           chests (with a chest tag), props and a structure record.
#
#	Coordinates: x right, z UP (grid convention). A blueprint is a list of
#	rows, row 0 = top. It is stamped with its bottom-left cell at (x0, z0),
#	so row r lands on z = z0 + (rows - 1 - r).
#
#	Determinism: no randf()/randi(). Every choice is GenRng.hash3 / hash01 /
#	sub_seed of the pass seed.
# ============================================================

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const DATA_PATH := "res://data/structures.json"

# Tile missing from this build (an optional block a future pack adds).
const MISSING := -2

# Catalog block id -> Constants name, where "T_" + id.to_upper() is wrong.
const ALIASES := {
	"obsidian": "T_OBSIDIAN_BLOCK",
	"amethyst_cluster": "T_AMETHYST",
	"coal_ore": "T_COAL",
	"copper_ore": "T_COPPER",
	"iron_ore": "T_IRON",
	"silver_ore": "T_SILVER",
	"gold_ore": "T_GOLD",
	"meteorite_ore": "T_METEORITE",
	"impossible_geometry": "T_IMPOSSIBLE",
	"fossil_deposit": "T_FOSSIL",
	"leaf": "T_LEAVES",
}

# Blueprint characters that are not palette materials.
const CH_KEEP := " "		# leave the world as it is
const CH_AIR := "."			# force air
const CH_BACK := "^"		# air in front of a backdrop column (struct_backdrop)
const CH_DOOR := "D"		# air; a door: may get a short tunnel to the nearest cave
const CH_CHEST := "C"		# air + a chest standing here
const CH_LOCKED := "L"		# air + a locked chest (the family's lock item)
const CH_RAIL := "r"		# air; reserved for rails once traversal ships

# Prop characters: air + a prop standing on the floor here. Value = prop kind.
const PROP_CHARS := {
	"S": "statue",			# the family/style decides which statue
	"c": "candle",
	"w": "workbench",
	"a": "anvil",
	"f": "firepit",
	"b": "bedroll",
	"k": "bookshelf",
	"e": "emblem",
	"g": "rune_glyph",
}

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _palettes: Dictionary = {}
static var _lock: Mutex = Mutex.new()


# ------------------------------------------------------------
#	Data
# ------------------------------------------------------------

# Generation runs on a WorkerThreadPool task (WorldPregen) and in probes on the
# main thread, so the first load is guarded.
static func data() -> Dictionary:
	_lock.lock()
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(DATA_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
			if parsed is Dictionary:
				_data = parsed
		if _data.is_empty():
			push_error("[Structures] %s is missing or invalid" % DATA_PATH)
	_lock.unlock()
	return _data


static func family(id: String) -> Dictionary:
	return (data().get("families", {}) as Dictionary).get(id, {})


static func blueprint(id: String) -> Array:
	var bp: Dictionary = (data().get("blueprints", {}) as Dictionary).get(id, {})
	return bp.get("rows", [])


# ------------------------------------------------------------
#	Tiles and palettes
# ------------------------------------------------------------

# Tile id for a catalog block id ("planks"), a Constants name ("T_PLANKS") or
# "air". MISSING when this build has no such tile.
static func tile_of(block: String) -> int:
	if block == "air":
		return Constants.T_AIR
	var key: String = block if block.begins_with("T_") else String(ALIASES.get(block, "T_" + block.to_upper()))
	if not Constants.TILE_BY_NAME.has(key):
		return MISSING
	return int(Constants.TILE_BY_NAME[key])


# A palette entry is a block name or a list of names: the first one this build
# has wins (so "skystone_brick" can fall back to "marble" without the biomes
# pack). MISSING if none exist.
static func resolve(entry: Variant) -> int:
	if entry is String:
		return tile_of(String(entry))
	if entry is Array:
		for e: Variant in entry:
			var t: int = tile_of(String(e))
			if t != MISSING:
				return t
	return MISSING


# Palette id -> {char: tile id}. A palette may "extend" another one.
static func palette(id: String) -> Dictionary:
	_lock.lock()
	var cached: Variant = _palettes.get(id, null)
	_lock.unlock()
	if cached != null:
		return cached
	var pals: Dictionary = data().get("palettes", {})
	var out: Dictionary = {}
	var chain: Array[String] = []
	var cur: String = id
	while cur != "" and pals.has(cur) and not chain.has(cur):
		chain.push_front(cur)
		cur = String((pals[cur] as Dictionary).get("extends", ""))
	for p: String in chain:
		var def: Dictionary = pals[p]
		for k: Variant in def.keys():
			if String(k) == "extends" or String(k) == "aged":
				continue
			out[String(k)] = resolve(def[k])
		if def.has("aged"):
			var aged: Array[int] = []
			for e: Variant in def["aged"]:
				var t: int = resolve(e)
				if t != MISSING:
					aged.append(t)
			out["aged"] = aged
	_lock.lock()
	_palettes[id] = out
	_lock.unlock()
	return out


# ------------------------------------------------------------
#	Biomes and layers (works with or without the biomes pack)
# ------------------------------------------------------------

# Surface biome name of column x, or "" when no biomes pack is installed.
# The biomes pack is expected to give WorldGrid a biome_at(x, z) that returns
# either a biome id string or an int; an int is turned into a name with
# grid.biome_name(id) when the pack has it.
static func biome_name(grid: WorldGrid, x: int, z: int = -999999) -> String:
	var zz: int = grid.surface_at(x) if z == -999999 else z
	if grid.has_method("biome_at"):
		var b: Variant = grid.call("biome_at", x, zz)
		if b is String:
			return String(b)
		if b is int and grid.has_method("biome_name"):
			return String(grid.call("biome_name", int(b)))
	return ""


# Flat z band of a deep layer (not topsoil), with a margin. Same maths as
# cave_plan's _band().
static func layer_band(layer: int, margin: int) -> Vector2i:
	var i: int = layer - C.LAYER_STONEBEDS
	var top_depth: int = C.LAYER_DEPTHS[i]
	var bottom_depth: int = C.LAYER_DEPTHS[i + 1] if i + 1 < C.LAYER_DEPTHS.size() else C.SEA_LEVEL - C.CARVE_FLOOR_Z
	return Vector2i(C.SEA_LEVEL - bottom_depth + margin, C.SEA_LEVEL - top_depth - margin)


static func layer_id(layer_name: String) -> int:
	return C.LAYER_NAMES.find(layer_name)


# ------------------------------------------------------------
#	Reserved space (set pieces) — structures never overlap these
# ------------------------------------------------------------

# The boss arenas from the cave plan, grown by `margin`. If the biomes pack
# publishes its own reserved list as grid.plans[<pass>]["reserved"] =
# [[x0, z0, w, h], ...] those are added too.
static func reserved_rects(grid: WorldGrid, margin: int) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var cp: Dictionary = grid.plans.get("cave_plan", {})
	for b: Array in cp.get("boss_rooms", []):
		var x: int = b[1]
		var z_floor: int = b[2]
		var half_w: int = b[3]
		var half_h: int = b[4]
		var kind: String = b[5]
		var shell: int = C.SECRET_SHELL if kind == "secret" else 0
		var below: int = 3 + shell + (C.BRIDGE_PIT.y if kind == "bridge" else 0)
		var r := Rect2i(x - half_w - shell - 3, z_floor - below, 2 * half_w + 2 * shell + 7, 2 * half_h + below + shell + 2)
		out.append(r.grow(margin))
	for k: Variant in grid.plans.keys():
		var plan: Variant = grid.plans[k]
		if String(k) == "structures_plan" or not (plan is Dictionary):
			continue
		for r: Variant in (plan as Dictionary).get("reserved", []):
			if r is Array and (r as Array).size() >= 4:
				out.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).grow(margin))
	return out


static func hits(r: Rect2i, list: Array[Rect2i]) -> bool:
	for o: Rect2i in list:
		if r.intersects(o):
			return true
	return false


# ------------------------------------------------------------
#	Stamping
# ------------------------------------------------------------

# Stamps `rows` with its bottom-left at (x0, z0) using palette `pal`.
# opts:
#   flip     bool   mirror the blueprint left-right
#   decay    float  share of decayable cells that age (mossy / cracked)
#   holes    float  share of the decayed cells that fall out to air (default 0:
#                   buildings keep every wall; only open ruins use it)
#   decayable String chars that may decay (default "#%")
#   seed     int    decay / prop hash seed
#   meta     int    meta written on every touched cell
# Returns {"chests": [[x, z, char]], "props": [[kind, x, z]], "doors": [[x, z]],
#          "back": [[x, z]], "rails": [[x, z]], "cells": n}
static func stamp(grid: WorldGrid, rows: Array, pal: Dictionary, x0: int, z0: int, opts: Dictionary = {}) -> Dictionary:
	var flip: bool = bool(opts.get("flip", false))
	var decay: float = float(opts.get("decay", 0.0))
	var holes: float = float(opts.get("holes", 0.0))
	var decayable: String = String(opts.get("decayable", "#%"))
	var s: int = int(opts.get("seed", 0))
	var meta: int = int(opts.get("meta", WorldGrid.META_STRUCTURE))
	var aged: Array = pal.get("aged", [])
	var out := {"chests": [], "props": [], "doors": [], "back": [], "rails": [], "cells": 0}
	var h: int = rows.size()
	if h == 0:
		return out
	var w: int = String(rows[0]).length()
	for r in h:
		var line: String = rows[r]
		var z: int = z0 + (h - 1 - r)
		if line.length() != w:
			push_error("[Structures] blueprint row %d is %d wide, want %d" % [r, line.length(), w])
			continue
		for i in w:
			var ch: String = line[w - 1 - i] if flip else line[i]
			if ch == CH_KEEP:
				continue
			var x: int = x0 + i
			if not grid.in_bounds(x, z) or x <= grid.min_x + 1 or x >= grid.max_x - 1 or z <= C.CARVE_FLOOR_Z:
				continue
			var idx: int = (x + grid.half_width) * grid.height + z
			var tile: int = Constants.T_AIR
			if pal.has(ch):
				tile = int(pal[ch])
				if tile == MISSING:
					tile = Constants.T_AIR
				elif decay > 0.0 and decayable.contains(ch) and r < h - 1:
					var roll: float = GenRng.hash01(x, z, s)
					if roll < decay * holes:
						tile = Constants.T_AIR
					elif roll < decay and not aged.is_empty():
						tile = int(aged[GenRng.hash3(z, x, s) % aged.size()])
			else:
				match ch:
					CH_CHEST, CH_LOCKED:
						(out["chests"] as Array).append([x, z, ch])
					CH_DOOR:
						(out["doors"] as Array).append([x, z])
					CH_BACK:
						(out["back"] as Array).append([x, z])
					CH_RAIL:
						(out["rails"] as Array).append([x, z])
					_:
						if PROP_CHARS.has(ch):
							(out["props"] as Array).append([String(PROP_CHARS[ch]), x, z])
			grid.tiles[idx] = tile + 1
			grid.meta[idx] = meta | (Constants.CAVE_POCKET | WorldGrid.META_CARVED if tile == Constants.T_AIR else 0)
			out["cells"] = int(out["cells"]) + 1
	return out


static func set_cell(grid: WorldGrid, x: int, z: int, tile: int) -> void:
	if not grid.in_bounds(x, z) or z <= C.CARVE_FLOOR_Z or x <= grid.min_x + 1 or x >= grid.max_x - 1:
		return
	var idx: int = (x + grid.half_width) * grid.height + z
	grid.tiles[idx] = tile + 1
	grid.meta[idx] = WorldGrid.META_STRUCTURE | (Constants.CAVE_POCKET | WorldGrid.META_CARVED if tile == Constants.T_AIR else 0)


static func is_air(grid: WorldGrid, x: int, z: int) -> bool:
	if not grid.in_bounds(x, z):
		return true
	var t: int = grid.tiles[(x + grid.half_width) * grid.height + z] - 1
	return not Constants.is_solid(t)


# Solid support under a floor: fills down from z_top while the cell is air,
# at most max_rows. Returns rows filled.
static func foundation(grid: WorldGrid, x: int, z_top: int, tile: int, max_rows: int) -> int:
	var n: int = 0
	var z: int = z_top
	while n < max_rows and z > C.CARVE_FLOOR_Z and is_air(grid, x, z):
		set_cell(grid, x, z, tile)
		z -= 1
		n += 1
	return n


# Air above a footprint so a surface building is not buried in a slope.
static func clear_above(grid: WorldGrid, x0: int, w: int, z_from: int, rows: int) -> void:
	for x in range(x0, x0 + w):
		for z in range(z_from, z_from + rows):
			if not is_air(grid, x, z):
				set_cell(grid, x, z, Constants.T_AIR)


# A 3-tall tunnel from a door outward (dir -1 / +1) until it meets air, at most
# max_len cells. Only digs when air is that close, so sealed rooms stay sealed.
static func door_tunnel(grid: WorldGrid, x: int, z_floor: int, dir: int, max_len: int) -> int:
	var found: int = -1
	for k in range(1, max_len + 1):
		var cx: int = x + dir * k
		if is_air(grid, cx, z_floor) and is_air(grid, cx, z_floor + 1) and is_air(grid, cx, z_floor + 2):
			found = k
			break
	if found < 0:
		return 0
	for k in range(1, found):
		for dz in 3:
			set_cell(grid, x + dir * k, z_floor + dz, Constants.T_AIR)
	return found - 1


# ------------------------------------------------------------
#	Records: chests, props, the structure itself
# ------------------------------------------------------------

static func add_chest(grid: WorldGrid, x: int, z: int, pool: String, lock: String = "") -> Vector3i:
	var cell := Vector3i(x, 0, z)
	if not grid.chest_tags.has(cell):
		grid.chests.append(cell)
	grid.chest_tags[cell] = {"pool": pool, "lock": lock}
	return cell


static func add_prop(grid: WorldGrid, kind: String, x: int, z: int, variant: String = "", flip: bool = false) -> void:
	grid.props.append({"kind": kind, "variant": variant, "x": x, "z": z, "flip": flip})


# Chests and props from a stamp() result. `pools` maps "C" / "L" to a loot pool.
static func place_contents(grid: WorldGrid, res: Dictionary, pools: Dictionary, lock: String, variants: Dictionary, flip: bool) -> int:
	var n: int = 0
	for c: Array in res["chests"]:
		var ch: String = c[2]
		add_chest(grid, int(c[0]), int(c[1]), String(pools.get(ch, pools.get("C", ""))), lock if ch == CH_LOCKED else "")
		n += 1
	for p: Array in res["props"]:
		var kind: String = p[0]
		add_prop(grid, kind, int(p[1]), int(p[2]), String(variants.get(kind, "")), flip)
	return n


static func record(grid: WorldGrid, id: String, style: String, rect: Rect2i, extra: Dictionary = {}) -> Dictionary:
	var rec := {"id": id, "style": style, "x0": rect.position.x, "z0": rect.position.y, "w": rect.size.x, "h": rect.size.y,
		"enemies": [], "name": ""}
	rec.merge(extra, true)
	grid.structures.append(rec)
	return rec


# Enemy spawn hints for StructureGuards: [[enemy_id, x, z]], rolled from the
# family's "enemies" list ({id, chance, min, max}) with hashes.
static func roll_enemies(defs: Array, x0: int, w: int, z: int, s: int) -> Array:
	var out: Array = []
	for i in defs.size():
		var d: Dictionary = defs[i]
		if GenRng.hash01(i, 1, s) > float(d.get("chance", 1.0)):
			continue
		var lo: int = int(d.get("min", 1))
		var hi: int = int(d.get("max", lo))
		var n: int = lo + int(GenRng.hash01(i, 2, s) * float(hi - lo + 1))
		for k in n:
			var ex: int = x0 + int(GenRng.hash01(i, 10 + k, s) * float(maxi(w, 1)))
			out.append([String(d["id"]), ex, z])
	return out


# ------------------------------------------------------------
#	Small deterministic helpers
# ------------------------------------------------------------

static func pick(list: Array, s: int, salt: int) -> Variant:
	if list.is_empty():
		return null
	return list[GenRng.hash3(salt, 77, s) % list.size()]


static func range_i(v: Variant, s: int, salt: int) -> int:
	if v is Array and (v as Array).size() >= 2:
		var lo: int = int(v[0])
		var hi: int = int(v[1])
		return lo + int(GenRng.hash01(salt, 91, s) * float(hi - lo + 1))
	return int(v)
