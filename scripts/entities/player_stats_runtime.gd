class_name PlayerStatsRuntime
extends Node

# ============================================================
#	PlayerStatsRuntime — race traits in gameplay (task 15f)
# ============================================================
# 15_character_creation.md §1.3-§1.4 and §5. A child of the player. Every physics
# tick it builds the situational ctx { in_water, underground, crawling, in_lava },
# recomputes player.stats with PlayerStats.compute() (from scratch: nothing is
# ever written permanently) and pushes the numbers to the systems that use them:
#
#   move_speed, jump      -> PlayerMotion.move_mult / jump_mult (already read player.stats)
#   mining_speed, reach   -> MiningController.mining_speed / reach_tiles (15f adds both)
#   light_radius, dark_floor -> WorldRenderer.player_light_radius / player_light_min (the
#                            2-line hook, doc §1.4); without the hook PlayerStats.light_hook
#                            is set false and the light traits use their fallbacks
#   max_life, max_mana, defense, life/mana regen -> task 11A's PlayerCombat / Health if present
#   hazard_dps (Quenched) -> damage through 11A's Health if present
#   knockback_taken, fire/lava/poison_taken, burn_duration, notice_range -> read by the
#                            combat / enemy code through player.stats (and accepts_status())
#
# Buffs (Mendcap) are mod sets in `buffs` with a time left; they join step 7.

const BASE_HP_REGEN := 1.0          # 11A hp_regen per second at 100%
const BASE_MANA_REGEN := 12.0       # 11A mana_regen per second at 100%
const BASE_LIGHT_RADIUS := 0.0      # no free glow: torches and lamps light the way
const EMBER_FLASK_LIGHT := 0.35     # held Ember Flask: +35% light radius, underwater too

# Accessories pack: hazard constants (06_stats_integration.md)
const HAZARDS_ENABLED := true
const LAVA_DPS := 25.0              # x lava_taken; lava_charm gives seconds of immunity
const BREATH_SECONDS := 12.0        # x breath
const BREATH_REFILL := 4.0          # breath seconds regained per second out of water
const DROWN_DPS := 10.0
const SAFE_FALL_TILES := 14.0       # a fall this high or lower is free
const FALL_DAMAGE_PER_TILE := 6.0   # x fall_damage_taken, per tile past the safe height
const LAVA_CHARM_RECHARGE := 1.0    # lava charm seconds regained per second out of lava

var player: Node2D = null
var character: Dictionary = {}
var ctx: Dictionary = {}
var buffs: Array = []               # [{source, add/pct/final, time_left}]
var stats_ready: bool = false
var _hazard_acc: float = 0.0
var _heal_acc: float = 0.0

# Accessories pack: hazard / breath state
var breath_left: float = BREATH_SECONDS
var breath_max: float = BREATH_SECONDS
var lava_charm_left: float = 0.0
var lava_charm_max: float = 0.0
var _lava_acc: float = 0.0
var _drown_acc: float = 0.0
var _fall_top: float = 0.0
var _was_floor: bool = true
var _pushed_once: bool = false
var _was_in_water: bool = false
var _was_in_lava: bool = false


func _init() -> void:
	name = "StatsRuntime"


func _ready() -> void:
	player = get_parent() as Node2D
	if player == null:
		return
	var c: Variant = player.get("character")
	character = c if c is Dictionary and not (c as Dictionary).is_empty() else CharacterData.new_character()
	if player.get("stats") == null:
		push_warning("[PlayerStatsRuntime] the player has no `stats` var (task 15f edit missing)")
	var hooked: bool = _renderer() != null and "player_light_radius" in _renderer()
	PlayerStats.light_hook = hooked if _renderer() != null else PlayerStats.light_hook
	_fall_top = player.position.y
	tick(0.0)
	# Accessories pack: recompute stats immediately when accessories change so
	# that defense / max_life / damage reach Health on the same frame.
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc != null:
		acc.changed.connect(func(): tick(0.0))


func _physics_process(delta: float) -> void:
	tick(delta)


# ------------------------------------------------------------ the tick
func tick(delta: float) -> void:
	if player == null:
		return
	ctx = situational_ctx()
	var live: Array = []
	for b: Variant in buffs:
		var bd: Dictionary = b
		bd["time_left"] = float(bd.get("time_left", 0.0)) - delta
		if float(bd["time_left"]) > 0.0:
			live.append(bd)
	buffs = live
	var c2: Dictionary = ctx.duplicate()
	c2["buffs"] = buffs
	c2["equipment"] = equipment_modsets(ctx)
	c2["level_mods"] = [renown_modset()]
	if _holding("ember_flask"):
		c2["final"] = {"light_radius": 1.0 + EMBER_FLASK_LIGHT}
	var st: Variant = player.get("stats")
	if st is PlayerStats:
		(st as PlayerStats).update(character, c2)
		stats_ready = true
		_push((st as PlayerStats).values, delta)

	# Liquid entry splash detection.
	_splash_on_liquid_entry(ctx)
	_update_liquid_state(ctx)


func situational_ctx() -> Dictionary:
	var world: Variant = player.get("world")
	var c := {"in_water": false, "in_lava": false, "crawling": bool(player.get("crawling")),
		"underground": bool(player.call("is_underground")) if player.has_method("is_underground") else false}
	if world != null:
		var pos: Vector2 = player.position
		var h: float = float(player.get("body_h")) if player.get("body_h") != null else 44.0
		for frac: float in [0.15, 0.6]:
			var p := Vector2(pos.x, pos.y - h * frac)
			var cell: Vector2i = Constants.screen_to_tile(p)
			var t: int = (world as Object).call("get_tile", cell.x, 0, cell.y)
			if t == Constants.T_WATER:
				c["in_water"] = true
			elif t == Constants.T_LAVA:
				c["in_lava"] = true
	return c


# Splash when the player enters water or lava (transition from not-in-liquid to
# in-liquid). Called by tick() after situational_ctx().
func _splash_on_liquid_entry(c: Dictionary) -> void:
	var now_water: bool = c.get("in_water") == true
	var now_lava: bool = c.get("in_lava") == true
	var entered_water: bool = now_water and not _was_in_water
	var entered_lava: bool = now_lava and not _was_in_lava
	if not entered_water and not entered_lava:
		return
	var ls: Node = get_node_or_null("/root/LiquidSystem")
	if ls == null:
		return
	var pos: Vector2 = player.position
	if entered_water:
		ls.call("splash", pos, "water")
	elif entered_lava:
		ls.call("splash", pos, "lava")


# Called by tick() to update hysteresis state for splash detection.
func _update_liquid_state(c: Dictionary) -> void:
	_was_in_water = c.get("in_water") == true
	_was_in_lava = c.get("in_lava") == true


func _holding(item_id: String) -> bool:
	return str(player.get("_held_id")) == item_id if player.get("_held_id") != null else false


func _main() -> Node:
	var n: Node = player.get_parent()
	while n != null and n.get("mining") == null and n.get("world_renderer") == null:
		n = n.get_parent()
	return n


func _renderer() -> Object:
	var m: Node = _main()
	return m.get("world_renderer") if m != null else null


# Accessories pack: find PlayerCombat by node name (the old player.get("combat")
# lookup never matched anything).
func _combat() -> Node:
	return player.get_node_or_null("PlayerCombat") if player != null else null


# Armor (PlayerEquipment.total_defense) + worn accessories, for ctx["equipment"].
func equipment_modsets(c: Dictionary) -> Array:
	var out: Array = []
	var eq: Node = player.get_node_or_null("PlayerEquipment")
	if eq != null and eq.has_method("total_defense"):
		var d: int = int(eq.call("total_defense"))
		if d != 0:
			out.append({"source": "armor", "add": {"defense": float(d)}})
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc != null:
		out.append_array(acc.call("modsets", c))
	return out


# Renown rank perks as a mod set (task 16D perks: max_life, max_mana, defense).
# move_speed and damage perks stay where 16D applies them (player.move_speed(),
# Combat.hit) so they are not counted twice.
func renown_modset() -> Dictionary:
	var renown: Node = player.get_node_or_null("/root/Renown") if player != null else null
	if renown == null:
		return {"source": "renown"}
	var add: Dictionary = {}
	for s: String in ["max_life", "max_mana", "defense"]:
		var b: float = float(renown.call("stat_bonus", s))
		if b != 0.0:
			add[s] = b
	return {"source": "renown", "add": add}


# Tiles below the local surface (negative above it).
func depth_tiles() -> int:
	var world: Variant = player.get("world")
	if world == null:
		return 0
	var tp: Variant = player.get("tile_pos")
	var x: int = int(floor((tp as Vector2).x)) if tp is Vector2 else 0
	return int((world as Object).call("get_surface_z", x, 0)) - int(player.get("current_z"))


func _push(v: Dictionary, delta: float) -> void:
	var m: Node = _main()
	if m != null:
		var mining: Variant = m.get("mining")
		if mining is Object:
			if "mining_speed" in (mining as Object):
				(mining as Object).set("mining_speed", float(v.get("mining_speed", 1.0)))
			if "reach_tiles" in (mining as Object):
				(mining as Object).set("reach_tiles", float(v.get("reach", 5.0)))
		var r: Variant = m.get("world_renderer")
		if r is Object and "player_light_radius" in (r as Object):
			(r as Object).set("player_light_radius", BASE_LIGHT_RADIUS + float(v.get("light_radius", 0.0)))
			(r as Object).set("player_light_min", float(v.get("dark_floor", 0.5)))
	# task 11A, when present: PlayerCombat (max_hp, max_mana, hp_regen, mana_regen) and Health.defense
	var combat: Variant = player.get("combat")
	if combat is Object:
		var co: Object = combat
		if "max_hp" in co:
			co.set("max_hp", int(round(float(v.get("max_life", 100.0)))))
		if "max_mana" in co:
			co.set("max_mana", int(round(float(v.get("max_mana", 100.0)))))
		if "hp_regen" in co:
			co.set("hp_regen", BASE_HP_REGEN * float(v.get("life_regen", 1.0)))
		if "mana_regen" in co:
			co.set("mana_regen", BASE_MANA_REGEN * float(v.get("mana_regen", 1.0)))
	# Accessories pack: PlayerCombat by node name (the old player.get("combat")
	# lookup never matched anything). Write max_hp / max_mana / regen here too.
	var pc: Node = _combat()
	if pc != null:
		if pc.has_method("set_max_hp"):
			pc.call("set_max_hp", int(round(float(v.get("max_life", 100.0)))))
		pc.set("max_hp", int(round(float(v.get("max_life", 100.0)))))
		if pc.has_method("set_max_mana"):
			pc.call("set_max_mana", int(round(float(v.get("max_mana", 100.0)))))
		if pc.has_method("set_hp_regen"):
			pc.call("set_hp_regen", BASE_HP_REGEN * float(v.get("life_regen", 1.0)))
		if pc.has_method("set_mana_regen"):
			pc.call("set_mana_regen", BASE_MANA_REGEN * float(v.get("mana_regen", 1.0)))
	var health: Variant = player.get("health")
	if health is Object:
		if "defense" in (health as Object):
			(health as Object).set("defense", int(round(float(v.get("defense", 0.0)))))
		# Accessories pack: max_hp from stats (armor + accessories + renown).
		if "max_hp" in (health as Object):
			var new_max: int = int(round(float(v.get("max_life", 100.0))))
			(health as Object).set("max_hp", new_max)
			var hp: int = int((health as Object).get("hp"))
			(health as Object).set("hp", clampi(hp, 0, new_max))
		var dps: float = float(v.get("hazard_dps", 0.0))
		if dps > 0.0 and (health as Object).has_method("damage"):
			_hazard_acc += dps * delta
			if _hazard_acc >= 1.0:
				var n: int = int(_hazard_acc)
				_hazard_acc -= float(n)
				(health as Object).call("damage", n)
		else:
			_hazard_acc = 0.0
		# healing over time (Mendcap): buffs carrying heal_per_sec
		var hps: float = 0.0
		for b: Variant in buffs:
			hps += float((b as Dictionary).get("heal_per_sec", 0.0))
		if hps > 0.0 and (health as Object).has_method("heal"):
			_heal_acc += hps * delta
			if _heal_acc >= 1.0:
				var h2: int = int(_heal_acc)
				_heal_acc -= float(h2)
				(health as Object).call("heal", h2)
	# Accessories pack: hazards (lava, breath, fall). StatsRuntime applies
	# damage through Health; nothing else touches these hazards during play.
	if HAZARDS_ENABLED:
		_lava_health(health as Object, delta, ctx)
		_breath_health(health as Object, delta, ctx)
		_fall_health(health as Object, delta)


# ------------------------------------------------------------ for the combat code
# Flags beat numbers (doc §5.3): an immunity rejects the status when it is applied.
func accepts_status(kind: String) -> bool:
	var st: Variant = player.get("stats")
	if not (st is PlayerStats):
		return true
	match kind:
		"poison":
			return not (st as PlayerStats).has_flag("immune_poison")
		"burn", "fire":
			return not (st as PlayerStats).has_flag("immune_burn")
		"knockback":
			return not (st as PlayerStats).has_flag("immune_knockback")
	return true


# Scales an incoming knockback vector by knockback_taken (0 for Rooted).
func scale_knockback(kb: Vector2) -> Vector2:
	var st: Variant = player.get("stats")
	return kb * ((st as PlayerStats).value("knockback_taken", 1.0) if st is PlayerStats else 1.0)


func add_buff(source: String, mods: Dictionary, seconds: float) -> void:
	var b: Dictionary = mods.duplicate(true)
	b["source"] = source
	b["time_left"] = seconds
	buffs.append(b)


# Accessories pack: hazard damage through Health.
func _lava_health(h: Object, delta: float, c: Dictionary) -> void:
	if h == null or not HAZARDS_ENABLED:
		return
	if c.get("in_lava") != true:
		_lava_acc = 0.0
		return
	if lava_charm_left > 0.0:
		lava_charm_left = maxf(lava_charm_left - delta, 0.0)
		_lava_acc = 0.0
		return
	_lava_acc += LAVA_DPS * delta
	if _lava_acc >= 1.0:
		var n: int = int(_lava_acc)
		_lava_acc -= float(n)
		if h.has_method("damage"):
			h.call("damage", n)


func _breath_health(h: Object, delta: float, c: Dictionary) -> void:
	if h == null or not HAZARDS_ENABLED:
		return
	var in_water: bool = c.get("in_water") == true
	if in_water:
		breath_left = maxf(breath_left - delta, 0.0)
		if breath_left <= 0.0:
			_drown_acc += DROWN_DPS * delta
			if _drown_acc >= 1.0:
				var n: int = int(_drown_acc)
				_drown_acc -= float(n)
				if h.has_method("damage"):
					h.call("damage", n)
	else:
		breath_left = minf(breath_left + BREATH_REFILL * delta, breath_max)
		_drown_acc = 0.0


func _fall_health(h: Object, delta: float) -> void:
	if h == null or not HAZARDS_ENABLED:
		return
	var on_floor: bool = bool(player.call("is_on_floor")) if player.has_method("is_on_floor") else bool(player.get("_on_floor"))
	if on_floor and not _was_floor:
		var fell: float = _fall_top - player.position.y
		if fell > SAFE_FALL_TILES * float(Constants.TILE_W):
			var dmg: float = (fell - SAFE_FALL_TILES * float(Constants.TILE_W)) * FALL_DAMAGE_PER_TILE / float(Constants.TILE_W)
			var ft: float = float(player.stats.value("fall_damage_taken", 1.0)) if player.get("stats") != null else 1.0
			dmg *= ft
			var flag: bool = bool(player.stats.has_flag("no_fall_damage")) if player.get("stats") != null else false
			if not flag and dmg > 0.0:
				var n: int = int(round(dmg))
				if h.has_method("damage"):
					h.call("damage", n)
		_fall_top = player.position.y
	_was_floor = on_floor
