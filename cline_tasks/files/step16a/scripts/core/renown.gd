extends Node

# Renown: the character's rank. Earned by everything the player does (mining,
# chopping, building, treasure, crafting, exploring, combat, bosses), shown as 15
# ranks x 3 stars = 45 levels. Boss gates cap the level so it can't outrun the
# story. All numbers live in data/renown.json.
# Autoload (no class_name: it would hide the singleton). Other scripts reach it
# with get_node_or_null("/root/Renown"), so nothing breaks if it is missing.

signal rp_gained(amount: float, source: String, detail: String)
signal level_up(new_level: int)
signal rank_up(new_rank: int)
signal capped(level: int, boss_name: String)
signal changed

const DATA_PATH := "res://data/renown.json"
const STATE_VERSION := 1

var data: Dictionary = {}
var level: int = 1
var rp_in_level: float = 0.0
var total_rp: float = 0.0
var talent_points: int = 0
var sources: Dictionary = {}
var bosses: Dictionary = {}
var crafted: Dictionary = {}
var discovered: Dictionary = {}
var depth_best: int = 0
var placed_alive: int = 0
var placed_best: int = 0
var _cap_notified: bool = false


func _ready() -> void:
	_load_data()


func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("[Renown] missing %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		data = parsed
	else:
		push_error("[Renown] %s is not a JSON object" % DATA_PATH)


# ============================================================
#	State
# ============================================================

func start(state: Dictionary = {}) -> void:
	if data.is_empty():
		_load_data()
	level = 1
	rp_in_level = 0.0
	total_rp = 0.0
	talent_points = 0
	sources = {}
	bosses = {}
	crafted = {}
	discovered = {}
	depth_best = 0
	placed_alive = 0
	placed_best = 0
	_cap_notified = false
	if not state.is_empty():
		from_dict(state)
	changed.emit()


func to_dict() -> Dictionary:
	return {
		"version": STATE_VERSION,
		"level": level,
		"rp_in_level": rp_in_level,
		"total_rp": total_rp,
		"talent_points": talent_points,
		"sources": sources.duplicate(),
		"bosses": bosses.duplicate(),
		"crafted": crafted.keys(),
		"discovered": discovered.keys(),
		"depth_best": depth_best,
		"placed_alive": placed_alive,
		"placed_best": placed_best,
	}


func from_dict(d: Dictionary) -> void:
	if int(d.get("version", 1)) > STATE_VERSION:
		push_error("[Renown] save is from a newer version (%s); ignored" % str(d.get("version")))
		return
	level = clampi(int(d.get("level", 1)), 1, max_level())
	rp_in_level = maxf(0.0, float(d.get("rp_in_level", 0.0)))
	total_rp = maxf(0.0, float(d.get("total_rp", 0.0)))
	talent_points = maxi(0, int(d.get("talent_points", level - 1)))
	var s: Variant = d.get("sources", {})
	sources = (s as Dictionary).duplicate() if s is Dictionary else {}
	var b: Variant = d.get("bosses", {})
	bosses = (b as Dictionary).duplicate() if b is Dictionary else {}
	crafted = {}
	var c: Variant = d.get("crafted", [])
	if c is Array:
		for id: Variant in c:
			crafted[str(id)] = true
	discovered = {}
	var ds: Variant = d.get("discovered", [])
	if ds is Array:
		for id: Variant in ds:
			discovered[str(id)] = true
	depth_best = maxi(0, int(d.get("depth_best", 0)))
	placed_alive = maxi(0, int(d.get("placed_alive", 0)))
	placed_best = maxi(placed_alive, int(d.get("placed_best", 0)))
	_try_level()


# ============================================================
#	Levels, ranks, caps
# ============================================================

func max_level() -> int:
	return int(data.get("max_level", 45))


func levels_per_rank() -> int:
	return int(data.get("levels_per_rank", 3))


func rp_needed(for_level: int) -> float:
	var curve: Dictionary = data.get("curve", {})
	return float(roundi(float(curve.get("base", 30)) * pow(float(for_level), float(curve.get("exponent", 1.6)))))


func rank_index() -> int:
	return clampi((level - 1) / levels_per_rank(), 0, ranks().size() - 1)


func stars() -> int:
	return (level - 1) % levels_per_rank() + 1


func ranks() -> Array:
	return data.get("ranks", [])


func rank(index: int = -1) -> Dictionary:
	var all: Array = ranks()
	if all.is_empty():
		return {}
	var i: int = rank_index() if index < 0 else clampi(index, 0, all.size() - 1)
	return all[i]


func title() -> String:
	return str(rank().get("name", "Wanderer"))


func badge_path(px: int = 32, index: int = -1) -> String:
	return str(rank(index).get("badge", "")) % px


# The highest level reachable with the bosses defeated so far.
func level_cap() -> int:
	for gate: Variant in data.get("caps", []):
		var g: Dictionary = gate
		if not bosses.has(str(g["boss"])):
			return int(g["level"])
	return max_level()


# The gate holding the player back right now, or {} when not capped.
func current_gate() -> Dictionary:
	if level < level_cap() or level >= max_level():
		return {}
	for gate: Variant in data.get("caps", []):
		var g: Dictionary = gate
		if not bosses.has(str(g["boss"])):
			return g
	return {}


func is_capped() -> bool:
	return not current_gate().is_empty() and rp_in_level >= rp_needed(level)


func progress_ratio() -> float:
	if level >= max_level():
		return 1.0
	return clampf(rp_in_level / maxf(1.0, rp_needed(level)), 0.0, 1.0)


func _try_level() -> void:
	var cap: int = level_cap()
	var before_rank: int = rank_index()
	while level < max_level() and level < cap and rp_in_level >= rp_needed(level):
		rp_in_level -= rp_needed(level)
		level += 1
		talent_points += int(data.get("talent_points_per_level", 1))
		_cap_notified = false
		level_up.emit(level)
		if rank_index() != before_rank:
			before_rank = rank_index()
			rank_up.emit(before_rank)
	if level >= max_level():
		rp_in_level = 0.0
	if is_capped() and not _cap_notified:
		_cap_notified = true
		capped.emit(level, str(current_gate().get("boss_name", "")))


# ============================================================
#	Earning
# ============================================================

# The one entry point that adds Renown. Every hook below goes through here.
func award(source: String, amount: float, detail: String = "") -> float:
	if amount <= 0.0 or data.is_empty():
		return 0.0
	total_rp += amount
	sources[source] = float(sources.get(source, 0.0)) + amount
	if level < max_level():
		rp_in_level += amount
	rp_gained.emit(amount, source, detail)
	_try_level()
	changed.emit()
	return amount


func depth_multiplier(depth: int) -> float:
	var dm: Dictionary = data.get("depth_multiplier", {})
	var per: float = maxf(1.0, float(dm.get("per_tiles", 600)))
	return minf(1.0 + maxf(0.0, float(depth)) / per, float(dm.get("max", 4.0)))


func _src(id: String) -> Dictionary:
	var all: Dictionary = data.get("sources", {})
	return all.get(id, {})


# A natural tile was mined. `tile_name` is Constants.tile_name(tile); `depth` is
# tiles below the local surface. Tiles the player placed give nothing (and free
# a building slot), so place-and-break loops earn zero.
func on_tile_mined(tile_name: String, depth: int, was_placed: bool) -> float:
	if was_placed:
		placed_alive = maxi(0, placed_alive - 1)
		return 0.0
	var s: Dictionary = _src("mine")
	var rp: float = float(s.get("per_tile", 1.0))
	var lname: String = tile_name.to_lower()
	var bonus: Dictionary = s.get("ore_bonus", {})
	for key: Variant in bonus.keys():
		if lname.contains(str(key)):
			rp += float(bonus[key])
			break
	return award("mine", rp * depth_multiplier(depth), tile_name)


# Building pays only for new blocks above the most you have ever had standing.
func on_tile_placed() -> float:
	placed_alive += 1
	if placed_alive <= placed_best:
		return 0.0
	placed_best = placed_alive
	return award("build", float(_src("build").get("per_new_block", 0.5)))


func on_tree_felled() -> float:
	return award("chop", float(_src("chop").get("per_tree", 6.0)))


func on_chest_opened(depth: int) -> float:
	return award("chest", float(_src("chest").get("per_chest", 30.0)) * depth_multiplier(depth))


func on_crafted(recipe_id: String) -> float:
	if crafted.has(recipe_id):
		return 0.0
	crafted[recipe_id] = true
	return award("craft", float(_src("craft").get("per_new_recipe", 15.0)), recipe_id)


# Called a few times a second with the player's depth below the surface.
func on_depth(depth: int) -> float:
	var s: Dictionary = _src("depth")
	var step: int = maxi(1, int(s.get("every_tiles", 25)))
	var got: float = 0.0
	while depth >= depth_best + step:
		depth_best += step
		got += award("depth", float(s.get("per_record", 10.0)) * depth_multiplier(depth_best), "%d tiles deep" % depth_best)
	return got


# kind: "biome", "well", "sky_island", "structure". Each id pays once.
func discover(kind: String, id: String) -> float:
	var key: String = "%s:%s" % [kind, id]
	if discovered.has(key):
		return 0.0
	discovered[key] = true
	return award("discover", float(_src("discover").get(kind, 0.0)), id)


func on_enemy_killed(max_hp: int, depth: int) -> float:
	var s: Dictionary = _src("combat")
	var rp: float = maxf(float(s.get("min", 1.0)), float(max_hp) * float(s.get("per_max_hp", 0.25)))
	return award("combat", rp * depth_multiplier(depth))


func boss_defeated(boss_id: String) -> float:
	var s: Dictionary = _src("boss")
	var firsts: Dictionary = s.get("first_kill", {})
	var full: float = float(firsts.get(boss_id, s.get("optional_first_kill", 3000)))
	var kills: int = int(bosses.get(boss_id, 0))
	bosses[boss_id] = kills + 1
	var rp: float = full if kills == 0 else full * float(s.get("repeat_fraction", 0.1))
	var got: float = award("boss", rp, boss_id)
	_try_level()
	changed.emit()
	return got


# ============================================================
#	Perks (read by gameplay; the 15a stats pipeline reads these as source "renown")
# ============================================================

func stat_bonus(stat: String) -> float:
	var total: float = 0.0
	var reached: int = rank_index()
	var all: Array = ranks()
	for i in range(mini(reached + 1, all.size())):
		var r: Dictionary = all[i]
		var perks: Dictionary = r.get("perks", {})
		total += float(perks.get(stat, 0.0))
	return total


# Sources merged by their display label ("depth" and "discover" are both Exploration).
func source_breakdown() -> Dictionary:
	var out: Dictionary = {}
	var all: Dictionary = data.get("sources", {})
	for id: Variant in all.keys():
		var label: String = str((all[id] as Dictionary).get("label", id))
		out[label] = float(out.get(label, 0.0)) + float(sources.get(id, 0.0))
	return out
