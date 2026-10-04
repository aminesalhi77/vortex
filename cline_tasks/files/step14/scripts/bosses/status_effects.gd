class_name StatusEffects
extends Node
## Debuffs bosses put on the player. main.gd adds it to the player as "StatusEffects".
## Every effect id from data/bosses.json maps to one DEFS entry built from a few
## reusable pieces (slow, root, dot, stacks...). Player code only asks this node
## questions: move_mult(), jump_mult(), input_sign(), rooted(), can_attack()...

signal applied(id: String)
signal expired(id: String)

## kind keys: slow, jump, root, freeze, stun, invert, dps, heal_mult, no_heal, vuln, defense,
## weak, silence, mute, blind, hud_hide, light, seal, stacks (max, at_max), color, label
const DEFS := {
	"gravebound": {"label": "Gravebound", "dur": 1.2, "root": true, "color": Color(0.75, 0.75, 0.7)},
	"crowns_tithe": {"label": "Crown's Tithe", "dur": 0.0, "coins": 0.02, "color": Color(1.0, 0.85, 0.3)},
	"resonance": {"label": "Resonance", "dur": 8.0, "stacks": 5, "vuln_per": 0.06, "at_max": "shatter", "color": Color(0.5, 0.95, 1.0)},
	"dissonance": {"label": "Dissonance", "dur": 3.0, "invert": true, "color": Color(0.9, 0.5, 1.0)},
	"rot_bloom": {"label": "Rot Bloom", "dur": 6.0, "stacks": 3, "at_max": "bloom", "color": Color(0.6, 0.85, 0.3)},
	"bloomed": {"label": "Bloomed", "dur": 6.0, "dps": 3.0, "heal_mult": 0.75, "color": Color(1.0, 0.6, 0.2)},
	"spore_sleep": {"label": "Spore Sleep", "dur": 4.0, "jump": 0.6, "slow": 0.25, "atk": 0.75, "color": Color(0.7, 0.6, 0.9)},
	"cinderbrand": {"label": "Cinderbrand", "dur": 5.0, "dps": 6.0, "heal_mult": 0.5, "light": 0.6, "color": Color(1.0, 0.45, 0.15)},
	"molten_weight": {"label": "Molten Weight", "dur": 1.0, "slow": 0.35, "dps": 8.0, "color": Color(1.0, 0.55, 0.1)},
	"entangled": {"label": "Entangled", "dur": 2.5, "slow": 0.6, "color": Color(0.45, 0.75, 0.3)},
	"hay_fever": {"label": "Hay Fever", "dur": 6.0, "sneeze": 0.3, "color": Color(1.0, 0.95, 0.5)},
	"magnetized": {"label": "Magnetized", "dur": 3.0, "pull": 24.0, "color": Color(0.4, 0.6, 1.0)},
	"scalded": {"label": "Scalded", "dur": 4.0, "dps": 5.0, "steam": true, "color": Color(0.95, 0.95, 1.0)},
	"corroded": {"label": "Corroded", "dur": 8.0, "stacks": 2, "defense_per": -6, "color": Color(0.7, 0.45, 0.3)},
	"frostbite": {"label": "Frostbite", "dur": 6.0, "stacks": 4, "slow_per": 0.15, "at_max": "frozen", "color": Color(0.6, 0.85, 1.0)},
	"frozen": {"label": "Frozen Solid", "dur": 1.5, "freeze": true, "color": Color(0.7, 0.9, 1.0)},
	"long_night": {"label": "Long Night", "dur": 2.0, "blind": 12.0, "color": Color(0.8, 0.9, 1.0)},
	"pressure": {"label": "Pressure", "dur": 10.0, "stacks": 5, "jump_per": -0.08, "vuln_per": 0.05, "color": Color(0.3, 0.45, 0.8)},
	"waterlogged": {"label": "Waterlogged", "dur": 5.0, "dps": 2.0, "muffle": true, "color": Color(0.35, 0.6, 0.95)},
	"forgotten_slot": {"label": "Forgotten Slot", "dur": 8.0, "seal": true, "color": Color(0.55, 0.35, 0.9)},
	"hollowing": {"label": "Hollowing", "dur": 0.0, "max_hp_drain": 10, "max_hp_cap": 60, "color": Color(0.4, 0.3, 0.6)},
	"mirror_mark": {"label": "Mirror Mark", "dur": 6.0, "vuln": 0.25, "color": Color(1.0, 1.0, 1.0)},
	"unmade": {"label": "Unmade", "dur": 12.0, "doom": true, "color": Color(0.6, 0.3, 1.0)},
	"the_pull": {"label": "The Pull", "dur": 0.5, "color": Color(0.5, 0.3, 0.8)},
	"indebted": {"label": "Indebted", "dur": 999.0, "stacks": 5, "weak_per": 0.04, "color": Color(0.8, 0.7, 0.4)},
	"price_tag": {"label": "Price Tag", "dur": 6.0, "vuln": 0.25, "color": Color(1.0, 0.8, 0.3)},
	"honeyed": {"label": "Honeyed", "dur": 3.0, "jump": 0.5, "slow": 0.3, "color": Color(1.0, 0.7, 0.2)},
	"venom": {"label": "Venom", "dur": 6.0, "stacks": 3, "dps_per": 4.0, "color": Color(0.7, 0.9, 0.2)},
	"ignited": {"label": "Ignited", "dur": 4.0, "dps": 8.0, "light": 0.5, "color": Color(1.0, 0.5, 0.1)},
	"smoke_blind": {"label": "Smoke Blind", "dur": 2.0, "blind": 4.0, "color": Color(0.3, 0.3, 0.3)},
	"silenced": {"label": "Silenced", "dur": 6.0, "silence": true, "mute": true, "color": Color(0.9, 0.9, 0.95)},
	"unremembered": {"label": "Unremembered", "dur": 8.0, "hud_hide": true, "color": Color(0.85, 0.85, 0.9)},
	"erased_step": {"label": "Erased Step", "dur": 6.0, "color": Color(0.95, 0.95, 1.0)},
	"undertow": {"label": "Undertow", "dur": 3.0, "pull": 32.0, "no_jump": true, "color": Color(0.2, 0.4, 0.7)},
	"seasick": {"label": "Seasick", "dur": 2.0, "invert": true, "rock": true, "color": Color(0.5, 0.8, 0.6)},
	"brine_soaked": {"label": "Brine-Soaked", "dur": 6.0, "fall": 1.4, "color": Color(0.3, 0.5, 0.6)},
	"crystallized": {"label": "Crystallized", "dur": 3.0, "stacks": 4, "at_max": "encased", "color": Color(0.7, 0.85, 1.0)},
	"encased": {"label": "Encased", "dur": 2.0, "stun": true, "on_end_dmg": 20, "color": Color(0.8, 0.95, 1.0)},
	"forgotten": {"label": "Forgotten", "dur": 6.0, "no_heal": true, "color": Color(0.5, 0.5, 0.6)},
	"shattered": {"label": "Shattered", "dur": 0.8, "stun": true, "color": Color(1.0, 1.0, 1.0)},
	"sneezing": {"label": "Achoo!", "dur": 0.4, "stun": true, "color": Color(1.0, 1.0, 0.6)},
}

var active: Dictionary = {}       # id -> {"t": seconds left, "stacks": int, "src": Node}
var force: Vector2 = Vector2.ZERO   # px/s added to the player's motion this frame (pulls, pushes)
var hollow: int = 0               # max HP removed by Hollowing (restored on clear_fight())
var sealed_slot: int = -1
var _forces: Array = []           # [{v: Vector2, t: float}] or {center: Node2D/Vector2, speed, t}
var _sneeze_t: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77


func player() -> Node2D:
	return get_parent() as Node2D


func combat() -> Node:
	return player().get_node_or_null("PlayerCombat") if player() != null else null


# ---------------------------------------------------------------- apply

func apply(id: String, src: Node = null, duration: float = -1.0) -> void:
	if not DEFS.has(id):
		push_warning("StatusEffects: unknown effect " + id)
		return
	var d: Dictionary = DEFS[id]
	if Bosses.player_immune(id):
		return
	var dur: float = float(d.get("dur", 1.0)) if duration < 0.0 else duration
	if d.has("coins"):
		_steal_coins(float(d["coins"]), src)
	if d.has("max_hp_drain"):
		_hollow(int(d["max_hp_drain"]), int(d.get("max_hp_cap", 60)))
	if dur <= 0.0:
		return
	var e: Dictionary = active.get(id, {"t": 0.0, "stacks": 0, "src": src})
	e["t"] = maxf(float(e["t"]), dur)
	e["src"] = src
	if d.has("stacks"):
		e["stacks"] = mini(int(e["stacks"]) + 1, int(d["stacks"]))
	else:
		e["stacks"] = 1
	active[id] = e
	if id == "forgotten_slot":
		_seal_most_used()
	applied.emit(id)
	if d.has("stacks") and int(e["stacks"]) >= int(d["stacks"]) and d.has("at_max"):
		_at_max(id, String(d["at_max"]), src)


func add_stacks(id: String, n: int, src: Node = null) -> void:
	for i in n:
		apply(id, src)


func clear(id: String) -> void:
	if active.erase(id):
		expired.emit(id)
		if id == "forgotten_slot":
			sealed_slot = -1


func clear_all() -> void:
	for id: String in active.keys():
		clear(id)
	_forces.clear()


## The fight ended: lift fight-long effects (Hollowing, Debt) too.
func clear_fight() -> void:
	clear_all()
	if hollow > 0:
		var pc: Node = combat()
		if pc != null:
			var h: Health = pc.get("health")
			h.max_hp += hollow
		hollow = 0


func has(id: String) -> bool:
	return active.has(id)


func stacks(id: String) -> int:
	return int((active.get(id, {"stacks": 0}) as Dictionary)["stacks"])


func time_left(id: String) -> float:
	return float((active.get(id, {"t": 0.0}) as Dictionary)["t"])


## A push/pull for `t` seconds. center: Vector2 or Node2D. speed px/s (+ = toward center).
func add_pull(center: Variant, speed: float, t: float) -> void:
	_forces.append({"center": center, "speed": speed, "t": t})


func add_push(v: Vector2, t: float) -> void:
	_forces.append({"v": v, "t": t})


# ---------------------------------------------------------------- queries (player.gd / main.gd)

func _sum(key: String, base: float = 0.0) -> float:
	var s: float = base
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has(key):
			s += float(d[key])
		if d.has(key + "_per"):
			s += float(d[key + "_per"]) * stacks(id)
	return s


func _any(key: String) -> bool:
	for id: String in active.keys():
		if (DEFS[id] as Dictionary).get(key, false):
			return true
	return false


func move_mult() -> float:
	if rooted():
		return 0.0
	return clampf(1.0 - _sum("slow"), 0.1, 1.0)


func jump_mult() -> float:
	if rooted() or _any("no_jump"):
		return 0.0
	var m: float = 1.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("jump"):
			m *= float(d["jump"])
	m += _sum("jump")
	return clampf(m, 0.0, 1.0)


func fall_mult() -> float:
	var m: float = 1.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("fall"):
			m *= float(d["fall"])
	return m


func rooted() -> bool:
	return _any("root") or _any("freeze") or _any("stun")


func can_attack() -> bool:
	return not _any("stun")


func can_cast() -> bool:
	return not _any("silence") and not _any("stun")


func input_sign() -> float:
	return -1.0 if _any("invert") else 1.0


func incoming_mult() -> float:
	return 1.0 + _sum("vuln")


func defense_bonus() -> int:
	return int(_sum("defense"))


func outgoing_mult() -> float:
	return clampf(1.0 - _sum("weak"), 0.2, 1.0)


func attack_speed_mult() -> float:
	var m: float = 1.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("atk"):
			m *= float(d["atk"])
	return m


func heal_mult() -> float:
	if _any("no_heal"):
		return 0.0
	var m: float = 1.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("heal_mult"):
			m *= float(d["heal_mult"])
	return m


func light_mult() -> float:
	var m: float = 1.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("light"):
			m = minf(m, float(d["light"]))
	return m


## Visible radius in tiles while blinded (0 = not blind).
func blind_radius() -> float:
	var r: float = 0.0
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if d.has("blind"):
			r = float(d["blind"]) if r == 0.0 else minf(r, float(d["blind"]))
	return r


func muted() -> bool:
	return _any("mute")


func muffled() -> bool:
	return _any("muffle")


func hud_hidden() -> bool:
	return _any("hud_hide")


func steaming() -> bool:
	return _any("steam")


func rocking() -> bool:
	return _any("rock")


func tint() -> Color:
	var c := Color(1, 1, 1, 0)
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		if id in ["the_pull", "hollowing", "crowns_tithe"]:
			continue
		var k: Color = d.get("color", Color.WHITE)
		c = c.lerp(Color(k.r, k.g, k.b, 1.0), 0.5) if c.a > 0.0 else Color(k.r, k.g, k.b, 1.0)
	return c


# ---------------------------------------------------------------- tick

func _physics_process(delta: float) -> void:
	var pc: Node = combat()
	var dead: bool = pc != null and bool(pc.get("dead"))
	if dead:
		if not active.is_empty():
			clear_all()
		force = Vector2.ZERO
		return
	for id: String in active.keys():
		var e: Dictionary = active[id]
		var d: Dictionary = DEFS[id]
		e["t"] = float(e["t"]) - delta
		var dps: float = float(d.get("dps", 0.0)) + float(d.get("dps_per", 0.0)) * int(e["stacks"])
		if dps > 0.0:
			e["acc"] = float(e.get("acc", 0.0)) + dps * delta
			if float(e["acc"]) >= 1.0:
				var n: int = int(e["acc"])
				e["acc"] = float(e["acc"]) - n
				_dot(n, e.get("src", null))
		if d.get("doom", false) and float(e["t"]) <= 0.0:
			_dot(99999, e.get("src", null))
		if float(e["t"]) <= 0.0:
			if d.has("on_end_dmg"):
				_dot(int(d["on_end_dmg"]), e.get("src", null))
			clear(id)
	# Hay Fever: every 2 s, a chance to sneeze (0.4 s stun + a hop back)
	if has("hay_fever"):
		_sneeze_t -= delta
		if _sneeze_t <= 0.0:
			_sneeze_t = 2.0
			if _rng.randf() < float((DEFS["hay_fever"] as Dictionary)["sneeze"]):
				apply("sneezing")
				add_push(Vector2(-float(_facing()) * 120.0, 0.0), 0.15)
	# Unmade is cured by healing 30% of max life
	if has("unmade") and pc != null:
		var h: Health = pc.get("health")
		var e2: Dictionary = active["unmade"]
		if not e2.has("hp0"):
			e2["hp0"] = h.hp
		if h.hp - int(e2["hp0"]) >= int(h.max_hp * 0.3):
			clear("unmade")
	_update_force(delta)
	_enforce_seal()


func _update_force(delta: float) -> void:
	force = Vector2.ZERO
	var p: Node2D = player()
	if p == null:
		return
	for i in range(_forces.size() - 1, -1, -1):
		var f: Dictionary = _forces[i]
		f["t"] = float(f["t"]) - delta
		if float(f["t"]) <= 0.0:
			_forces.remove_at(i)
			continue
		if f.has("v"):
			force += f["v"]
		else:
			var c: Variant = f["center"]
			var cp: Vector2 = Vector2.ZERO
			if c is Node2D:
				if not is_instance_valid(c):
					_forces.remove_at(i)
					continue
				cp = (c as Node2D).global_position
			else:
				cp = c
			var to: Vector2 = cp - (p.global_position + Vector2(0.0, -13.0))
			if to.length() > 4.0:
				force += to.normalized() * float(f["speed"])
	for id: String in ["magnetized", "undertow"]:
		if has(id):
			var src: Variant = (active[id] as Dictionary).get("src", null)
			if src is Node2D and is_instance_valid(src):
				var to2: Vector2 = (src as Node2D).global_position - p.global_position
				if to2.length() > 8.0:
					force += to2.normalized() * float((DEFS[id] as Dictionary)["pull"])


func _facing() -> int:
	var p: Node2D = player()
	if p != null and "facing" in p:
		var f: Variant = p.get("facing")
		if f is Vector2:
			return -1 if (f as Vector2).x < 0.0 else 1
	return 1


func _dot(amount: int, src: Variant) -> void:
	var pc: Node = combat()
	if pc == null:
		return
	var info := DamageInfo.make(amount, DamageInfo.Team.ENEMY, Vector2.ZERO, src if src is Node and is_instance_valid(src) else null)
	info.dot = true
	Combat.hit(pc as Node2D, info)


func _at_max(id: String, what: String, src: Node) -> void:
	match what:
		"shatter":
			clear(id)
			apply("shattered", src)
			_dot(30, src)
			Bosses.fx_flash(Color(0.8, 1.0, 1.0), 0.12)
		"bloom":
			clear(id)
			apply("bloomed", src)
		"frozen":
			clear(id)
			apply("frozen", src)
			Bosses.fx_flash(Color(0.7, 0.9, 1.0), 0.1)
		"encased":
			clear(id)
			apply("encased", src)


func _steal_coins(pct: float, src: Node) -> void:
	var p: Node = player()
	if p == null or not ("inventory" in p):
		return
	var inv: Variant = p.get("inventory")
	if inv == null:
		return
	var total: int = int(inv.call("count_item", "copper_coin")) + 100 * int(inv.call("count_item", "silver_coin")) + 10000 * int(inv.call("count_item", "gold_coin"))
	if total <= 0:
		return
	var take: int = maxi(1, int(total * pct))
	var from_copper: int = mini(take, int(inv.call("count_item", "copper_coin")))
	inv.call("remove_item", "copper_coin", from_copper)
	var left: int = take - from_copper
	if left > 0 and int(inv.call("count_item", "silver_coin")) > 0:
		var silver: int = ceili(left / 100.0)
		inv.call("remove_item", "silver_coin", silver)
		inv.call("add_item", "copper_coin", silver * 100 - left)
	if src != null and is_instance_valid(src) and src.has_method("pocket_coins"):
		src.call("pocket_coins", take)


func _hollow(per: int, cap: int) -> void:
	var pc: Node = combat()
	if pc == null:
		return
	var n: int = mini(per, cap - hollow)
	if n <= 0:
		return
	hollow += n
	var h: Health = pc.get("health")
	h.max_hp = maxi(h.max_hp - n, 20)
	h.hp = mini(h.hp, h.max_hp)


func _seal_most_used() -> void:
	var p: Node = player()
	if p == null or not ("inventory" in p):
		return
	var inv: Variant = p.get("inventory")
	sealed_slot = int(inv.get("selected"))


func _enforce_seal() -> void:
	if sealed_slot < 0 or not has("forgotten_slot"):
		return
	var p: Node = player()
	if p == null or not ("inventory" in p):
		return
	var inv: Variant = p.get("inventory")
	if int(inv.get("selected")) == sealed_slot:
		inv.call("select_hotbar", (sealed_slot + 1) % 10)


## Icons for the HUD: [{id, label, t, stacks, color}]
func hud_list() -> Array:
	var out: Array = []
	for id: String in active.keys():
		var d: Dictionary = DEFS[id]
		out.append({"id": id, "label": String(d.get("label", id)), "t": time_left(id), "stacks": stacks(id), "color": d.get("color", Color.WHITE), "max": int(d.get("stacks", 1))})
	return out
