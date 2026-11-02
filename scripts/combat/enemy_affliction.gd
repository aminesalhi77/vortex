class_name EnemyAffliction
extends Node

# ============================================================
#	EnemyAffliction — accessory debuffs on an enemy
# ============================================================
# Added on demand as a child named "EnemyAffliction" of any Combat target that
# is not the player (Enemy, Boss, boss minions). AccessoryTriggers calls
# afflict(); the node frees itself when nothing is left.
#
#   burn / poison / bleed   damage over time: Combat.hit(dot = true), once a
#                           second per effect; bleed stacks (up to "stacks")
#   frost                   slow: each physics frame takes back `slow` of the
#                           horizontal distance the host moved (works for any
#                           host, whatever its AI writes into its velocity)
#   armor_break             lowers Health.defense by n while it lasts
#
# Runs after its host each physics frame (children process after parents).
# Damage is tagged weapon_id "acc:<kind>" so it never procs accessories again.

const TICK := 1.0
const COLORS := {"burn": Color(1.0, 0.5, 0.15), "poison": Color(0.5, 0.9, 0.3),
	"bleed": Color(0.8, 0.1, 0.15), "frost": Color(0.6, 0.85, 1.0), "armor_break": Color(0.7, 0.7, 0.75)}

var host: Node2D = null
var effects: Dictionary = {}      # kind -> {"dps", "t", "stacks", "acc", "slow", "defense"}
var _last_x: float = 0.0
var _broken: int = 0


func _init() -> void:
	name = "EnemyAffliction"


func _ready() -> void:
	host = get_parent() as Node2D
	if host != null:
		_last_x = host.global_position.x


static func on(target: Node2D) -> EnemyAffliction:
	var a: Node = target.get_node_or_null("EnemyAffliction")
	if a is EnemyAffliction:
		return a
	var n := EnemyAffliction.new()
	target.add_child(n)
	return n


# kind: burn | poison | bleed | frost | armor_break. p: the trigger's params.
func afflict(kind: String, p: Dictionary) -> void:
	var t: float = float(p.get("time", 3.0))
	var e: Dictionary = effects.get(kind, {"t": 0.0, "stacks": 0, "acc": 0.0})
	e["t"] = maxf(float(e["t"]), t)
	match kind:
		"burn", "poison":
			e["dps"] = maxf(float(e.get("dps", 0.0)), float(p.get("dps", 1.0)))
			e["stacks"] = 1
		"bleed":
			e["dps"] = float(p.get("dps", 1.0))
			e["stacks"] = mini(int(e["stacks"]) + 1, maxi(int(p.get("stacks", 1)), 1))
		"frost":
			e["slow"] = clampf(maxf(float(e.get("slow", 0.0)), float(p.get("slow", 0.3))), 0.0, 0.9)
		"armor_break":
			var want: int = int(p.get("defense", 0))
			e["defense"] = maxi(int(e.get("defense", 0)), want)
			_apply_break()
	effects[kind] = e


func has(kind: String) -> bool:
	return effects.has(kind)


func _health() -> Health:
	var h: Variant = host.get("health") if host != null else null
	return h as Health if h is Health else null


func _apply_break() -> void:
	var h: Health = _health()
	if h == null:
		return
	var want: int = int((effects.get("armor_break", {}) as Dictionary).get("defense", 0))
	h.defense += _broken - want
	_broken = want


func _physics_process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		queue_free()
		return
	var h: Health = _health()
	if h == null or h.dead:
		return
	# frost: take back part of this frame's horizontal travel
	var x: float = host.global_position.x
	if effects.has("frost"):
		var dx: float = x - _last_x
		host.global_position.x = x - dx * float((effects["frost"] as Dictionary).get("slow", 0.0))
	_last_x = host.global_position.x
	for kind: String in effects.keys():
		var e: Dictionary = effects[kind]
		e["t"] = float(e["t"]) - delta
		if e.has("dps"):
			e["acc"] = float(e["acc"]) + delta
			if float(e["acc"]) >= TICK:
				e["acc"] = float(e["acc"]) - TICK
				_tick_damage(kind, int(round(float(e["dps"]) * float(e["stacks"]) * TICK)))
				if not is_instance_valid(host) or h.dead:
					return
		if float(e["t"]) <= 0.0:
			effects.erase(kind)
			if kind == "armor_break":
				h.defense += _broken
				_broken = 0
	if effects.is_empty():
		queue_free()


func _tick_damage(kind: String, amount: int) -> void:
	if amount <= 0:
		return
	var info := DamageInfo.make(amount, DamageInfo.Team.PLAYER, Vector2.ZERO, self)
	info.dot = true
	info.element = "fire" if kind == "burn" else ("spore" if kind == "poison" else "blood")
	info.weapon_id = "acc:" + kind
	var combat: Node = get_node_or_null("/root/Combat")
	if combat != null:
		combat.call("hit", host, info)
		var col: Color = COLORS.get(kind, Color.WHITE)
		combat.call("spawn_burst", host.global_position + Vector2(0.0, -8.0), col, 4, 40.0)


# For the probes: what the host's Health.defense would be without the break.
func broken_by() -> int:
	return _broken
