class_name PlayerStats
extends RefCounted

# ============================================================
#	PlayerStats — the stats pipeline (task 15a)
# ============================================================
# 15_character_creation.md §5. Pure: compute(character, ctx) builds every stat
# from scratch, so nothing is ever written permanently and a buff can never
# "stick". Everything that wants a number reads player.stats.values[...].
#
#     value = (base + sum(add)) * (1 + sum(pct)) * prod(final)
#
# All pct mods (race, class, level, gear, buffs, situational) share ONE additive
# pool, which is what makes a Hollin Ranger 150 * (1 - 0.12 + 0.30) = 177 px/s.
# Flags then override numbers (immune_knockback -> knockback 0 even under a +25%
# debuff) and the result is clamped (stats_base.json "clamp").
#
# Order (doc §5.2): 1 base, 2 race, 3 class, 4 level, 5 talents, 6 equipment,
# 7 buffs, 8 situational, 9 final, 10 flags, 11 clamp.
#
# ctx (all optional; a missing key means "not known", so no situational rule fires):
#   in_water, underground, crawling, in_lava : bool     (from player.gd, 15f)
#   level_mods, talents, equipment, buffs    : Array of mod sets
#   final                                    : Dictionary stat -> multiplier
#   light_hook                               : bool, overrides PlayerStats.light_hook
# A mod set is { "source": String, "add": {}, "pct": {}, "final": {}, "flags": [] }.

const BASE_PATH := "res://data/stats_base.json"
const RACES_PATH := "res://data/races.json"
const CLASSES_PATH := "res://data/classes.json"

# Doc §1.4: light_radius / dark_floor only mean something once WorldRenderer
# reads them (the 2-line hook in 15f). With the hook missing, set this false and
# the four light traits use their fallback numbers from races.json.
static var light_hook: bool = true

static var _base: Dictionary = {}
static var _races: Dictionary = {}
static var _classes: Dictionary = {}
static var _order: Array = []
static var _base_values: Dictionary = {}
static var _race_cache: Dictionary = {}

var values: Dictionary = {}
var flags: Array = []
var sources: Dictionary = {}


# ------------------------------------------------------------ instance (player.stats)

func update(character: Dictionary, ctx: Dictionary = {}) -> void:
	var r: Dictionary = compute(character, ctx)
	values = r["values"]
	flags = r["flags"]
	sources = r["sources"]


func value(stat: String, fallback: float = 0.0) -> float:
	return float(values.get(stat, fallback))


func has_flag(flag: String) -> bool:
	return flags.has(flag)


# ------------------------------------------------------------ data

static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[PlayerStats] missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func ensure_loaded() -> void:
	if not _base.is_empty():
		return
	_base = _load_json(BASE_PATH)
	_races = (_load_json(RACES_PATH).get("races", {}) as Dictionary)
	_classes = (_load_json(CLASSES_PATH).get("classes", {}) as Dictionary)
	_order = (_base.get("stat_order", []) as Array)
	var stats: Dictionary = _base.get("stats", {})
	for s: Variant in _order:
		_base_values[s] = float((stats.get(s, {}) as Dictionary).get("base", 0.0))


# Forces a reload (tests edit data in place).
static func reload() -> void:
	_base = {}
	_races = {}
	_classes = {}
	_order = []
	_base_values = {}
	_race_cache = {}
	_compiled = {}
	_base_arr = PackedFloat64Array()
	ensure_loaded()


static func stat_ids() -> Array:
	ensure_loaded()
	return _order.duplicate()


static func base_value(stat: String) -> float:
	ensure_loaded()
	return float(_base_values.get(stat, 0.0))


static func race_data(race_id: String) -> Dictionary:
	ensure_loaded()
	return _races.get(race_id, {})


static func class_data(class_id: String) -> Dictionary:
	ensure_loaded()
	return _classes.get(class_id, {})


# The race's innate mod set, with the light traits swapped for their fallback
# when the renderer hook is missing (doc §1.4). Cached per race x hook.
static func race_modset(race_id: String, hook: bool) -> Dictionary:
	ensure_loaded()
	var key: String = "%s/%s" % [race_id, hook]
	if _race_cache.has(key):
		return _race_cache[key]
	var r: Dictionary = _races.get(race_id, {})
	var ms: Dictionary = {"source": "race:" + race_id, "add": {}, "pct": {}, "final": {}, "flags": [], "situational": []}
	for t: Variant in r.get("traits", []):
		var tr: Dictionary = t
		var mods: Dictionary = tr.get("mods", {})
		if not hook and tr.get("needs_hook", null) == "light" and tr.get("fallback", null) is Dictionary:
			mods = (tr["fallback"] as Dictionary).get("mods", {})
		for kind: String in ["add", "pct"]:
			for s: Variant in (mods.get(kind, {}) as Dictionary):
				ms[kind][s] = float(ms[kind].get(s, 0.0)) + float(mods[kind][s])
		for s: Variant in (mods.get("final", {}) as Dictionary):
			ms["final"][s] = float(ms["final"].get(s, 1.0)) * float(mods["final"][s])
		for f: Variant in tr.get("flags", []):
			if not (ms["flags"] as Array).has(f):
				(ms["flags"] as Array).append(f)
		for sit: Variant in tr.get("situational", []):
			var s2: Dictionary = (sit as Dictionary).duplicate(true)
			s2["source"] = "trait:" + str(tr.get("id", ""))
			(ms["situational"] as Array).append(s2)
	_race_cache[key] = ms
	return ms


static func class_modset(class_id: String) -> Dictionary:
	ensure_loaded()
	var c: Dictionary = _classes.get(class_id, {})
	var mods: Dictionary = c.get("mods", {})
	return {"source": "class:" + class_id, "add": mods.get("add", {}), "pct": mods.get("pct", {}),
		"final": mods.get("final", {}), "flags": mods.get("flags", [])}


# ------------------------------------------------------------ the pipeline
# Stats live in packed arrays indexed by stat number while computing (this runs
# every physics tick, budget < 0.1 ms); mod sets are compiled once to
# [index, value] pairs. `sources` lists only the stats something modified,
# each starting with its base entry.

static var _idx: Dictionary = {}
static var _base_arr: PackedFloat64Array = PackedFloat64Array()
static var _compiled: Dictionary = {}      # mod set id -> compiled (race/class only)


static func _ensure_index() -> void:
	if _base_arr.size() == _order.size() and not _order.is_empty():
		return
	_idx = {}
	_base_arr = PackedFloat64Array()
	for i: int in _order.size():
		_idx[_order[i]] = i
		_base_arr.append(float(_base_values[_order[i]]))


static func _compile(ms: Dictionary) -> Dictionary:
	var out: Dictionary = {"source": str(ms.get("source", "?")), "add": [], "pct": [], "final": [],
		"flags": ms.get("flags", [])}
	for kind: String in ["add", "pct", "final"]:
		var d: Variant = ms.get(kind, {})
		if d is Dictionary:
			for st: Variant in d:
				if _idx.has(st):
					(out[kind] as Array).append([int(_idx[st]), float(d[st])])
	return out


static func compute(character: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	ensure_loaded()
	_ensure_index()
	var n: int = _order.size()
	var add: PackedFloat64Array = _base_arr.duplicate()
	var pct: PackedFloat64Array = PackedFloat64Array()
	pct.resize(n)
	pct.fill(0.0)
	var fin: PackedFloat64Array = PackedFloat64Array()
	fin.resize(n)
	fin.fill(1.0)
	var contrib: Array = []
	var flag_set: Dictionary = {}
	# 2 race (innate, not dispellable)
	var race_id: String = str(character.get("race", "human"))
	if not _races.has(race_id):
		race_id = "human"
	var hook: bool = bool(ctx.get("light_hook", light_hook))
	var rkey: String = "race:%s/%s" % [race_id, hook]
	if not _compiled.has(rkey):
		var rms: Dictionary = race_modset(race_id, hook)
		var comp: Dictionary = _compile(rms)
		var sits: Array = []
		for rule: Variant in _base.get("situational", []):
			sits.append(_compile_rule(rule))
		for rule: Variant in rms.get("situational", []):
			sits.append(_compile_rule(rule))
		comp["situational"] = sits
		_compiled[rkey] = comp
	var rc: Dictionary = _compiled[rkey]
	_apply_c(rc, add, pct, fin, contrib, flag_set)
	# 3 class
	var class_id: String = str(character.get("class", ""))
	if _classes.has(class_id):
		var ckey: String = "class:" + class_id
		if not _compiled.has(ckey):
			_compiled[ckey] = _compile(class_modset(class_id))
		_apply_c(_compiled[ckey], add, pct, fin, contrib, flag_set)
	# 4 level, 5 talents, 6 equipment, 7 buffs: supplied by their systems as mod sets
	for key: String in ["level_mods", "talents", "equipment", "buffs"]:
		var v: Variant = ctx.get(key, null)
		if v is Dictionary:
			_apply_c(_compile(v), add, pct, fin, contrib, flag_set)
		elif v is Array:
			for ms: Variant in v:
				if ms is Dictionary:
					_apply_c(_compile(ms), add, pct, fin, contrib, flag_set)
	# 8 situational: the base rules (crawl) then the race's own
	if not ctx.is_empty():
		for rule: Variant in rc["situational"]:
			if condition(str((rule as Dictionary)["when"]), ctx):
				_apply_c(rule, add, pct, fin, contrib, flag_set)
	# 9 final multipliers
	var finals: Variant = ctx.get("final", null)
	if finals is Dictionary:
		_apply_c(_compile({"source": "final", "final": finals}), add, pct, fin, contrib, flag_set)
	# compute
	var values: Dictionary = {}
	for i: int in n:
		values[_order[i]] = add[i] * (1.0 + pct[i]) * fin[i]
	# 10 flags beat numbers
	if not flag_set.is_empty():
		var overrides: Dictionary = _base.get("flag_overrides", {})
		for f: Variant in flag_set:
			if overrides.has(f):
				var o: Dictionary = overrides[f]
				for st: Variant in o:
					values[st] = float(o[st])
					contrib.append([int(_idx.get(st, -1)), "flag:" + str(f), float(o[st]), "flag"])
	# 11 clamp
	var clamps: Dictionary = _base.get("clamp", {})
	for st: Variant in clamps:
		var c: Array = clamps[st]
		var x: float = values.get(st, 0.0)
		if c[0] != null and x < float(c[0]):
			values[st] = float(c[0])
		elif c[1] != null and x > float(c[1]):
			values[st] = float(c[1])
	# sources: only the stats something touched
	var src: Dictionary = {}
	for e: Variant in contrib:
		var ea: Array = e
		var i2: int = ea[0]
		if i2 < 0:
			continue
		var st2: String = _order[i2]
		if not src.has(st2):
			src[st2] = [["base", _base_arr[i2], "base"]]
		(src[st2] as Array).append([ea[1], ea[2], ea[3]])
	var flags_out: Array = flag_set.keys()
	flags_out.sort()
	return {"values": values, "flags": flags_out, "sources": src}


static func _compile_rule(rule: Dictionary) -> Dictionary:
	var ms: Dictionary = rule.duplicate()
	ms["source"] = "%s@%s" % [str(rule.get("source", "situational")), str(rule.get("when", ""))]
	ms["flags"] = []
	var c: Dictionary = _compile(ms)
	c["when"] = str(rule.get("when", ""))
	return c


static func _apply_c(c: Dictionary, add: PackedFloat64Array, pct: PackedFloat64Array, fin: PackedFloat64Array,
		contrib: Array, flag_set: Dictionary) -> void:
	var source: String = c["source"]
	for e: Variant in c["add"]:
		var i: int = e[0]
		add[i] += float(e[1])
		contrib.append([i, source, e[1], "add"])
	for e: Variant in c["pct"]:
		var i: int = e[0]
		pct[i] += float(e[1])
		contrib.append([i, source, e[1], "pct"])
	for e: Variant in c["final"]:
		var i: int = e[0]
		fin[i] *= float(e[1])
		contrib.append([i, source, e[1], "final"])
	for fl: Variant in c["flags"]:
		flag_set[fl] = true


# Rules fire only when ctx states the condition; an empty ctx (creation screen,
# a save's display cache) is neutral.
static func condition(when: String, ctx: Dictionary) -> bool:
	match when:
		"surface":
			return ctx.has("underground") and not bool(ctx["underground"])
		"underground", "in_water", "crawling", "in_lava":
			return bool(ctx.get(when, false))
	return false


# ------------------------------------------------------------ helpers for the game

# Damage multiplier for one category: the shared `damage` plus the category's
# own add (doc §1.2: melee/ranged/magic/summon_damage add to damage).
static func damage_mult(values: Dictionary, category: String = "") -> float:
	var d: float = float(values.get("damage", 1.0))
	if not category.is_empty():
		d += float(values.get(category + "_damage", 0.0))
	return maxf(d, 0.0)


# Sum of a stat's contributions from one source prefix ("race:", "class:" ...).
static func source_total(sources: Dictionary, stat: String, prefix: String) -> float:
	var t: float = 0.0
	for e: Variant in sources.get(stat, []):
		if str((e as Array)[0]).begins_with(prefix):
			t += float((e as Array)[1])
	return t
