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

var player: Node2D = null
var character: Dictionary = {}
var ctx: Dictionary = {}
var buffs: Array = []               # [{source, add/pct/final, time_left}]
var stats_ready: bool = false
var _hazard_acc: float = 0.0
var _heal_acc: float = 0.0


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
	tick(0.0)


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
	if _holding("ember_flask"):
		c2["final"] = {"light_radius": 1.0 + EMBER_FLASK_LIGHT}
	var st: Variant = player.get("stats")
	if st is PlayerStats:
		(st as PlayerStats).update(character, c2)
		stats_ready = true
		_push((st as PlayerStats).values, delta)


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
	var health: Variant = player.get("health")
	if health is Object:
		if "defense" in (health as Object):
			(health as Object).set("defense", int(round(float(v.get("defense", 0.0)))))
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
