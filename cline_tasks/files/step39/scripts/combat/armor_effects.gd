class_name ArmorEffects
extends RefCounted

# ============================================================
#	ArmorEffects — runs the active armor set's bonus (task 39)
# ============================================================
# One instance per player (PlayerEquipment owns it). It holds no references to
# the world: combat code ASKS it for numbers and TELLS it what happened, and it
# answers with "intents" that combat carries out.
#
#   numbers  stat("melee_mult", ctx) -> 1.15        read wherever damage, speed,
#            has_flag("invulnerable")               defense or mana are computed
#   events   on_event("player_hit", ctx) -> [intent, ...]
#   ability  activate(ctx) -> intent  (F key, "armor_ability" action)
#   time     advance(delta)  every physics frame; drives buffs, stacks, cooldowns
#
# An intent is {"do": "reflect", "params": {"amount": 4}}. The same dictionary is
# emitted on the `intent` signal, so VFX and sound can listen without touching
# combat. The full list of `do` values and who handles each is in
# cline_tasks/tasks/39_set_bonuses.md.
#
# `ctx` describes the moment: hp_ratio, still_time, target_hp_ratio, target_tags,
# target_distance, floor_tile, ... — every key has a safe default, so callers pass
# only what they know. Missing keys never trigger a bonus by accident.

signal intent(action: String, params: Dictionary)
signal ability_used(set_id: String, ability: String, cooldown: float)

const INF_TIME := 1.0e18

var set_id: String = ""
var record: Dictionary = {}
var now: float = 0.0

var _ready_at: Dictionary = {}       # cooldown key -> time it is ready again
var _target_ready: Dictionary = {}   # "t<i>:<target_id>" -> ready time
var _buffs: Array[Dictionary] = []   # {stat?, add?, mul?, flag?, until}
var _stacks: Dictionary = {}         # key -> Array[float] expiry times
var _counters: Dictionary = {}       # "t<i>" -> {n, target, last}
var _damage_log: Array[Vector2] = [] # x = time, y = amount


# ------------------------------------------------------------ set selection

func set_active(id: String) -> void:
	if id == set_id:
		return
	set_id = id
	record = ArmorSets.mechanics(id) if not id.is_empty() else {}
	reset()


func is_active() -> bool:
	return not record.is_empty()


func reset() -> void:
	_ready_at.clear()
	_target_ready.clear()
	_buffs.clear()
	_stacks.clear()
	_counters.clear()
	_damage_log.clear()


func advance(delta: float) -> void:
	now += delta
	var kept: Array[Dictionary] = []
	for b: Dictionary in _buffs:
		if float(b["until"]) > now:
			kept.append(b)
	_buffs = kept
	for key: Variant in _stacks.keys():
		var alive: Array = []
		for t: Variant in _stacks[key]:
			if float(t) > now:
				alive.append(t)
		_stacks[key] = alive
	while not _damage_log.is_empty() and _damage_log[0].x < now - 10.0:
		_damage_log.pop_front()


# ------------------------------------------------------------ numbers

# Multiplier stats end in "_mult" and start at 1.0: (1 + sum of adds) x product
# of muls. Everything else is flat and starts at 0.
func stat(name: String, ctx: Dictionary = {}) -> float:
	var adds: float = 0.0
	var muls: float = 1.0
	for m: Variant in record.get("mods", []):
		var d: Dictionary = m
		if str(d.get("stat", "")) != name or not _when_ok(d.get("when", {}), ctx):
			continue
		adds += float(d.get("add", 0.0))
		if d.has("mul"):
			muls *= float(d["mul"])
		if d.has("add_per"):
			adds += _scaled(d, ctx)
	for b: Dictionary in _buffs:
		if str(b.get("stat", "")) != name:
			continue
		adds += float(b.get("add", 0.0))
		if b.has("mul"):
			muls *= float(b["mul"])
	if name.ends_with("_mult"):
		return (1.0 + adds) * muls
	return adds


func has_flag(flag: String) -> bool:
	if (record.get("flags", []) as Array).has(flag):
		return true
	for b: Dictionary in _buffs:
		if str(b.get("flag", "")) == flag:
			return true
	return false


func stacks(key: String) -> int:
	return (_stacks.get(key, []) as Array).size()


# Visible-effect sets (category 3) and the NG+ persistent cosmetics: the rig
# asks this every frame and shows or hides the effect node.
func visual_id() -> String:
	var v: Variant = record.get("visual", null)
	return str((v as Dictionary).get("id", "")) if v is Dictionary else ""


func visual_on(ctx: Dictionary = {}) -> bool:
	var v: Variant = record.get("visual", null)
	if not (v is Dictionary):
		return false
	return _when_ok((v as Dictionary).get("when", {}), ctx)


# Buffs this set grants to allies standing near the player.
func auras() -> Array:
	return record.get("auras", [])


# ------------------------------------------------------------ events

# Returns every intent the event produced (usually 0 or 1).
func on_event(event: String, ctx: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var triggers: Array = record.get("triggers", [])
	for i in triggers.size():
		var t: Dictionary = triggers[i]
		if str(t.get("on", "")) != event:
			continue
		if not _when_ok(t.get("when", {}), ctx):
			continue
		var key: String = "t%d" % i
		var params: Dictionary = t.get("params", {})
		if t.has("cooldown") and now < float(_ready_at.get(key, -INF_TIME)):
			continue
		var tkey: String = "%s:%s" % [key, str(ctx.get("target_id", ""))]
		if params.has("per_target_cooldown") and now < float(_target_ready.get(tkey, -INF_TIME)):
			continue
		if t.has("every"):
			var c: Dictionary = _counters.get(key, {"n": 0, "target": null, "last": -INF_TIME})
			if bool(params.get("same_target", false)) and c["target"] != ctx.get("target_id", null):
				c["n"] = 0
			if params.has("reset_after") and now - float(c["last"]) > float(params["reset_after"]):
				c["n"] = 0
			c["n"] = int(c["n"]) + 1
			c["target"] = ctx.get("target_id", null)
			c["last"] = now
			_counters[key] = c
			if int(c["n"]) < int(t["every"]):
				continue
			c["n"] = 0
		if t.has("chance"):
			var roll: float = float(ctx.get("roll", randf()))
			if roll >= float(t["chance"]):
				continue
		if t.has("cooldown"):
			_ready_at[key] = now + float(t["cooldown"])
		if params.has("per_target_cooldown"):
			_target_ready[tkey] = now + float(params["per_target_cooldown"])
		var action: String = str(t.get("do", ""))
		_apply(action, params, ctx)
		var it: Dictionary = {"do": action, "params": params.duplicate(true)}
		out.append(it)
		intent.emit(action, it["params"])
	return out


# Combat calls this for every hit the player takes, so the rewind ability knows
# what to give back.
func record_damage(amount: float) -> void:
	_damage_log.append(Vector2(now, amount))


# ------------------------------------------------------------ the F key

func has_ability() -> bool:
	return record.get("active", null) is Dictionary


func cooldown_left() -> float:
	return maxf(0.0, float(_ready_at.get("active", -INF_TIME)) - now)


# Returns the intent, or {} when there is no ability or it is cooling down.
func activate(ctx: Dictionary = {}) -> Dictionary:
	var a: Variant = record.get("active", null)
	if not (a is Dictionary):
		return {}
	var ab: Dictionary = a
	if now < float(_ready_at.get("active", -INF_TIME)):
		return {}
	_ready_at["active"] = now + float(ab.get("cooldown", 0.0))
	for b: Variant in ab.get("buffs", []):
		_apply("buff", {"buff": b}, ctx)
	var params: Dictionary = (ab.get("params", {}) as Dictionary).duplicate(true)
	var action: String = str(ab.get("do", ""))
	if action == "rewind_damage":
		var total: float = 0.0
		var window: float = float(params.get("window", 3.0))
		for e: Vector2 in _damage_log:
			if e.x >= now - window - 0.0001:
				total += e.y
		params["amount"] = total
		_damage_log.clear()
	var it: Dictionary = {"do": action, "params": params, "ability": str(ab.get("ability", ""))}
	intent.emit(action, params)
	ability_used.emit(set_id, str(ab.get("ability", "")), float(ab.get("cooldown", 0.0)))
	return it


# ------------------------------------------------------------ internals

func _apply(action: String, params: Dictionary, ctx: Dictionary) -> void:
	match action:
		"buff":
			var b: Dictionary = (params.get("buff", {}) as Dictionary).duplicate()
			var dur: float = float(b.get("duration", 0.0))
			b["until"] = now + dur if dur > 0.0 else INF_TIME
			_buffs.append(b)
		"stack":
			var key: String = str(params.get("key", ""))
			var list: Array = _stacks.get(key, [])
			var dur2: float = float(params.get("duration", 0.0))
			list.append(now + dur2 if dur2 > 0.0 else INF_TIME)
			while list.size() > int(params.get("max", 1)):
				list.pop_front()
			_stacks[key] = list
		"stack_set":
			var n: int = int(floor(float(ctx.get(str(params.get("by", "")), 0.0)) / float(params.get("step", 1.0)) + 0.0001))
			n = mini(n, int(params.get("max", n)))
			var filled: Array = []
			for _i in n:
				filled.append(INF_TIME)
			_stacks[str(params.get("key", ""))] = filled
		"clear_stack":
			_stacks[str(params.get("key", ""))] = []


func _scaled(m: Dictionary, ctx: Dictionary) -> float:
	var by: String = str(m.get("by", ""))
	var units: float
	if by.begins_with("stack:"):
		units = float(stacks(by.substr(6)))
	else:
		units = maxf(0.0, float(ctx.get(by, 0.0)) - float(m.get("offset", 0.0)))
		if m.has("step"):
			units = floor(units / float(m["step"]) + 0.0001)
	if m.has("cap"):
		units = minf(units, float(m["cap"]))
	var v: float = float(m.get("add_per", 0.0)) * units
	if m.has("max"):
		v = minf(v, float(m["max"]))
	return v


func _when_ok(when_v: Variant, ctx: Dictionary) -> bool:
	if not (when_v is Dictionary):
		return true
	var when: Dictionary = when_v
	for k: Variant in when.keys():
		var v: Variant = when[k]
		match str(k):
			"still":
				if not (float(ctx.get("still_time", 0.0)) > 0.0): return false
			"still_for":
				if not (float(ctx.get("still_time", 0.0)) >= float(v)): return false
			"grounded":
				if bool(ctx.get("grounded", true)) != bool(v): return false
			"hp_below":
				if not (float(ctx.get("hp_ratio", 1.0)) < float(v)): return false
			"hp_above":
				if not (float(ctx.get("hp_ratio", 1.0)) > float(v)): return false
			"hp_full":
				if not (float(ctx.get("hp_ratio", 1.0)) >= 1.0): return false
			"mana_above":
				if not (float(ctx.get("mana_ratio", 1.0)) > float(v)): return false
			"mana_below":
				if not (float(ctx.get("mana_ratio", 1.0)) < float(v)): return false
			"target_hp_above":
				if not (float(ctx.get("target_hp_ratio", 1.0)) > float(v)): return false
			"target_hp_below":
				if not (float(ctx.get("target_hp_ratio", 1.0)) < float(v)): return false
			"target_full_hp":
				if not (float(ctx.get("target_hp_ratio", 1.0)) >= 1.0): return false
			"target_boss":
				if bool(ctx.get("target_boss", false)) != bool(v): return false
			"target_tag_any":
				var tags: Array = ctx.get("target_tags", [])
				var hit: bool = false
				for t: Variant in v:
					if tags.has(t):
						hit = true
				if not hit: return false
			"target_not_on_player":
				if bool(ctx.get("target_aggro_on_player", true)): return false
			"target_airborne":
				if not bool(ctx.get("target_airborne", false)): return false
			"distance_le":
				if not (float(ctx.get("target_distance", 0.0)) <= float(v)): return false
			"distance_gt":
				if not (float(ctx.get("target_distance", 0.0)) > float(v)): return false
			"floor_in":
				if not (v as Array).has(str(ctx.get("floor_tile", ""))): return false
			"near_tile_in":
				var near: Array = ctx.get("near_tiles", [])
				var found: bool = false
				for t2: Variant in v:
					if near.has(t2):
						found = true
				if not found: return false
			"hit_from_front":
				if bool(ctx.get("hit_from_front", true)) != bool(v): return false
			"minions_alive_ge":
				if not (int(ctx.get("minions_alive", 0)) >= int(v)): return false
			"minion_has_company":
				if not bool(ctx.get("minion_has_company", false)): return false
			"minion_distance_le":
				if not (float(ctx.get("minion_distance", 99.0)) <= float(v)): return false
			"summon_distance_le":
				if not (float(ctx.get("summon_distance", 99.0)) <= float(v)): return false
			"flag":
				if not has_flag(str(v)): return false
			"stack_ge":
				for sk: Variant in (v as Dictionary).keys():
					if stacks(str(sk)) < int((v as Dictionary)[sk]): return false
			_:
				push_warning("[Vortex] armor bonus uses unknown condition '%s'" % str(k))
				return false
	return true
