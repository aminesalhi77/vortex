class_name AccessoryTriggers
extends Node

# ============================================================
#	AccessoryTriggers — what worn accessories do in a fight
# ============================================================
# A child of the player named "AccessoryTriggers" (main.gd adds it next to
# PlayerCombat). Three hooks into Combat, the one damage path:
#
#   Combat.hit_filters  -> filter(target, info), before Health.take_damage:
#       outgoing player hits: damage / class damage / element damage stats,
#           extra crit chance (crit stat above its base), knockback_dealt
#       hits on the player:  dodge_chance, block_chance, reflect (projectiles),
#           second_wind, damage_taken, fire_taken, knockback_taken
#   Combat.hit_landed   -> on_hit triggers + life_steal (player hits), on_hurt
#                          triggers + thorns (hits on the player)
#   Combat.enemy_killed -> on_kill triggers
#
# Every random roll is Combat.roll() (the brief: runtime procs only through it).
# Damage this node deals is tagged weapon_id "acc:<action>" and is never scaled
# or allowed to proc again, so procs cannot chain into each other.
#
# Trigger entry (data/accessories.json effects.on_hit / on_kill / on_hurt):
#   {"do": action, "chance": 0..1, "cooldown": s, "class": [melee...],
#    "crit_only": bool, "hp_below": frac, ...action params}
# Actions: burn poison bleed frost armor_break shock explode summon heal mana
#          buff iframes nova slow_time star_fall teleport echo

const CLASS_OF := {"warrior": "melee", "ranger": "ranged", "mage": "magic", "summoner": "summon",
	"melee": "melee", "ranged": "ranged", "magic": "magic", "summon": "summon"}
const ELEMENT_STATS := ["fire", "frost", "storm", "void", "spore", "light"]
const BASE_CRIT := 0.04
const LIFE_STEAL_CAP := 10.0        # life per second at most (a fast multi-hit weapon cannot outheal everything)
const HAZARD_ELEMENTS := ["lava", "drown", "fall"]
const POISON_ELEMENTS := ["poison", "venom", "spore"]
const DODGE_IFRAMES := 0.3
const STAR_HEIGHT := 260.0

var player: Node2D = null
var _cooldowns: Dictionary = {}     # "id#kind#index" -> seconds left
var _second_wind_cd: float = 0.0
var _steal_acc: float = 0.0
var _steal_budget: float = LIFE_STEAL_CAP
var _last_blow: Dictionary = {}     # enemy instance id -> last damage dealt by the player
var _respawn_restore: Variant = null
var events: Array = []              # recent proc events [{"do", "id"}] (probes and the DPS meter)


func _init() -> void:
	name = "AccessoryTriggers"


func _ready() -> void:
	player = get_parent() as Node2D
	Combat.hit_filters.append(filter)
	Combat.hit_landed.connect(_on_hit_landed)
	Combat.enemy_killed.connect(_on_enemy_killed)
	Combat.player_died.connect(_on_player_died)
	Combat.player_respawned.connect(_on_player_respawned)


func _exit_tree() -> void:
	Combat.hit_filters.erase(filter)
	if Combat.hit_landed.is_connected(_on_hit_landed):
		Combat.hit_landed.disconnect(_on_hit_landed)
	if Combat.enemy_killed.is_connected(_on_enemy_killed):
		Combat.enemy_killed.disconnect(_on_enemy_killed)
	if Combat.player_died.is_connected(_on_player_died):
		Combat.player_died.disconnect(_on_player_died)
	if Combat.player_respawned.is_connected(_on_player_respawned):
		Combat.player_respawned.disconnect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	for k: Variant in _cooldowns.keys():
		_cooldowns[k] = float(_cooldowns[k]) - delta
		if float(_cooldowns[k]) <= 0.0:
			_cooldowns.erase(k)
	_second_wind_cd = maxf(_second_wind_cd - delta, 0.0)
	_steal_budget = minf(_steal_budget + LIFE_STEAL_CAP * delta, LIFE_STEAL_CAP)
	if events.size() > 32:
		events = events.slice(events.size() - 32)


# ------------------------------------------------------------ lookups

func _acc() -> PlayerAccessories:
	return player.get_node_or_null("PlayerAccessories") as PlayerAccessories if player != null else null


func _pc() -> Node2D:
	return player.get_node_or_null("PlayerCombat") as Node2D if player != null else null


func _values() -> Dictionary:
	var st: Variant = player.get("stats") if player != null else null
	return (st as PlayerStats).values if st is PlayerStats else {}


func _v(stat: String, fallback: float) -> float:
	return float(_values().get(stat, fallback))


func _ctx() -> Dictionary:
	var rt: Node = player.get_node_or_null("StatsRuntime") if player != null else null
	var c: Variant = rt.get("ctx") if rt != null else null
	return c if c is Dictionary else {}


static func is_proc(info: DamageInfo) -> bool:
	return info.weapon_id.begins_with("acc:")


# The damage class of a player hit: from the weapon, "summon" for minions.
static func damage_class(info: DamageInfo) -> String:
	if info.source is Minion and not (info.source is AccessorySpirit):
		return "summon"
	if info.weapon_id.is_empty() or info.weapon_id.begins_with("acc:"):
		return ""
	var w: Dictionary = WeaponCatalog.get_weapon(info.weapon_id)
	return str(CLASS_OF.get(str(w.get("class", "")), ""))


func _is_player(t: Node) -> bool:
	return t != null and t == _pc()


# ------------------------------------------------------------ before the hit

# Combat.hit_filters entry. false cancels the hit.
func filter(target: Node2D, info: DamageInfo) -> bool:
	if player == null or not is_instance_valid(player):
		return true
	if _is_player(target):
		return _incoming(info)
	if info.team == DamageInfo.Team.PLAYER and not is_proc(info):
		_outgoing(info)
	return true


func _outgoing(info: DamageInfo) -> void:
	var v: Dictionary = _values()
	if v.is_empty():
		return
	var cls: String = damage_class(info)
	var mult: float = PlayerStats.damage_mult(v, cls)
	if ELEMENT_STATS.has(info.element):
		mult += float(v.get(info.element + "_damage", 0.0))
	info.amount = maxi(int(round(float(info.amount) * mult)), 1) if info.amount > 0 else 0
	var extra: float = float(v.get("crit", BASE_CRIT)) - BASE_CRIT
	if not info.crit and extra > 0.0 and not info.dot:
		info.crit = Combat.roll(extra)
	info.knockback *= float(v.get("knockback_dealt", 1.0))


func _incoming(info: DamageInfo) -> bool:
	var acc: PlayerAccessories = _acc()
	var v: Dictionary = _values()
	var pc: Node2D = _pc()
	var h: Health = pc.get("health") as Health if pc != null else null
	if h == null or h.dead:
		return true
	var hazard: bool = HAZARD_ELEMENTS.has(info.element)
	if not info.dot and not h.is_invulnerable():
		# reflect: an enemy projectile turns around and becomes the player's
		var refl: Dictionary = acc.abilities(_ctx()).get("reflect", {}) if acc != null else {}
		if not refl.is_empty() and info.source is Projectile and Combat.roll(float(refl.get("chance", 0.0))):
			var pr: Projectile = info.source
			pr.velocity = -pr.velocity
			pr.team = DamageInfo.Team.PLAYER
			pr.set("_hit_ids", [] as Array[int])
			_text(pc, "Reflect", Color(0.7, 0.9, 1.0))
			_note("reflect", "")
			return false
		if Combat.roll(float(v.get("dodge_chance", 0.0))):
			h.grant_iframes(DODGE_IFRAMES)
			_text(pc, "Dodge", Color(0.8, 1.0, 0.8))
			_note("dodge", "")
			return false
		if Combat.roll(float(v.get("block_chance", 0.0))):
			_text(pc, "Block", Color(0.85, 0.85, 1.0))
			Combat.spawn_burst(pc.global_position + Vector2(0.0, -20.0), Color(0.8, 0.85, 1.0), 6, 70.0)
			_note("block", "")
			return false
	# the numbers
	var mult: float = 1.0
	if not hazard:
		mult *= float(v.get("damage_taken", 1.0))
	if info.element == "fire":
		mult *= float(v.get("fire_taken", 1.0))
	elif POISON_ELEMENTS.has(info.element):
		mult *= float(v.get("poison_taken", 1.0))
	if mult != 1.0 and info.amount > 0:
		info.amount = maxi(int(round(float(info.amount) * mult)), 0)
	info.knockback *= float(v.get("knockback_taken", 1.0))
	# second wind: a killing blow leaves 1 life and heals
	var sw: Dictionary = acc.abilities(_ctx()).get("second_wind", {}) if acc != null else {}
	if not sw.is_empty() and _second_wind_cd <= 0.0 and _would_kill(h, info):
		_second_wind_cd = float(sw.get("cooldown", 300.0))
		h.hp = maxi(1, int(round(float(h.max_hp) * float(sw.get("heal", 0.3)))))
		h.grant_iframes(1.0)
		_text(pc, "Second wind", Color(1.0, 0.85, 0.4))
		Combat.spawn_ring(pc.global_position + Vector2(0.0, -20.0), 48.0, Color(1.0, 0.85, 0.4), 0.4)
		_note("second_wind", "")
		return false
	return true


func _would_kill(h: Health, info: DamageInfo) -> bool:
	if h.is_invulnerable() and not info.dot:
		return false
	var amount: int = int(roundf(info.amount * h.incoming_mult))
	var dmg: int = maxi(amount - int(maxi(h.defense + h.defense_bonus, 0) * 0.5), 1)
	if info.crit:
		dmg *= 2
	return dmg >= h.hp


# ------------------------------------------------------------ after the hit

func _on_hit_landed(target: Node2D, info: DamageInfo, dealt: int) -> void:
	if player == null or dealt <= 0 or is_proc(info):
		return
	var acc: PlayerAccessories = _acc()
	if acc == null:
		return
	if _is_player(target):
		_after_hurt(info, dealt, acc)
		return
	if info.team != DamageInfo.Team.PLAYER:
		return
	if is_instance_valid(target):
		_last_blow[target.get_instance_id()] = dealt
	# life steal, capped per second
	var ls: float = _v("life_steal", 0.0)
	if ls > 0.0 and not info.dot:
		_steal_acc += float(dealt) * ls
		var n: int = int(minf(_steal_acc, _steal_budget))
		if n >= 1:
			_steal_acc -= float(n)
			_steal_budget -= float(n)
			(_pc().get("health") as Health).heal(n)
		_steal_acc = minf(_steal_acc, 1.0)
	if info.dot:
		return
	var cls: String = damage_class(info)
	for e: Variant in acc.triggers("on_hit"):
		var ed: Dictionary = e
		var t: Dictionary = ed["t"]
		if t.has("class") and not (t["class"] as Array).has(cls):
			continue
		if bool(t.get("crit_only", false)) and not info.crit:
			continue
		if _ready_to_fire(str(ed["id"]), "on_hit", t):
			_do(t, str(ed["id"]), target, info, dealt)


func _after_hurt(info: DamageInfo, dealt: int, acc: PlayerAccessories) -> void:
	var src: Node = info.source
	# thorns: part of a melee-range hit goes back to the attacker
	var th: float = _v("thorns", 0.0)
	if th > 0.0 and not info.dot and src is Node2D and not (src is Projectile) and is_instance_valid(src) \
			and (src as Node).get("health") is Health:
		var back := DamageInfo.make(maxi(int(round(float(dealt) * th)), 1), DamageInfo.Team.PLAYER, Vector2.ZERO, self)
		back.weapon_id = "acc:thorns"
		Combat.hit(src as Node2D, back)
	if info.dot:
		return
	var hp_frac: float = float(_ctx().get("hp_frac", 1.0))
	for e: Variant in acc.triggers("on_hurt"):
		var ed: Dictionary = e
		var t: Dictionary = ed["t"]
		if t.has("hp_below") and hp_frac >= float(t["hp_below"]):
			continue
		if _ready_to_fire(str(ed["id"]), "on_hurt", t):
			var foe: Node2D = src as Node2D if src is Node2D and is_instance_valid(src) and not (src is Projectile) else null
			_do(t, str(ed["id"]), foe, info, dealt)


func _on_enemy_killed(enemy: Node2D, _drops: Array) -> void:
	var acc: PlayerAccessories = _acc()
	if acc == null or enemy == null:
		return
	var blow: int = int(_last_blow.get(enemy.get_instance_id(), 0))
	_last_blow.erase(enemy.get_instance_id())
	var info := DamageInfo.make(blow, DamageInfo.Team.PLAYER)
	for e: Variant in acc.triggers("on_kill"):
		var ed: Dictionary = e
		var t: Dictionary = ed["t"]
		if _ready_to_fire(str(ed["id"]), "on_kill", t):
			_do(t, str(ed["id"]), enemy, info, blow, enemy.global_position)


# chance + cooldown gate. Cooldowns are per accessory and per trigger.
func _ready_to_fire(id: String, kind: String, t: Dictionary) -> bool:
	var key: String = "%s#%s#%s" % [id, kind, str(t.get("do", ""))]
	if _cooldowns.has(key):
		return false
	if t.has("chance") and not Combat.roll(float(t["chance"])):
		return false
	if float(t.get("cooldown", 0.0)) > 0.0:
		_cooldowns[key] = float(t["cooldown"])
	return true


func _note(what: String, id: String) -> void:
	events.append({"do": what, "id": id})


# ------------------------------------------------------------ actions

func _do(t: Dictionary, id: String, target: Node2D, info: DamageInfo, dealt: int, at: Variant = null) -> void:
	var what: String = str(t.get("do", ""))
	_note(what, id)
	var pc: Node2D = _pc()
	var center: Vector2 = at if at is Vector2 else (target.global_position if target != null and is_instance_valid(target) else pc.global_position)
	match what:
		"burn", "poison", "bleed", "frost", "armor_break":
			var victims: Array = []
			if t.has("radius"):
				victims = Combat.query_circle(center, float(t["radius"]) * Combat.TILE, DamageInfo.Team.PLAYER)
			elif target != null and is_instance_valid(target) and not _is_player(target):
				victims = [target]
			for vt: Variant in victims:
				if is_instance_valid(vt) and not _is_player(vt):
					EnemyAffliction.on(vt as Node2D).afflict(what, t)
		"shock":
			var amount: int = int(round(float(dealt) * float(t["pct"]))) if t.has("pct") else int(t.get("damage", 10))
			var hit_ids: Array[int] = []
			if target != null and is_instance_valid(target):
				hit_ids.append(target.get_instance_id())
			var from: Vector2 = center
			for i: int in maxi(int(t.get("jumps", 1)), 1):
				var next: Node2D = _nearest_except(from, float(t.get("radius", 5)) * Combat.TILE, hit_ids)
				if next == null:
					break
				hit_ids.append(next.get_instance_id())
				_line(from, next.global_position + Vector2(0.0, -8.0), Color(0.7, 0.85, 1.0))
				_deal(next, maxi(amount, 1), "storm", "shock")
				from = next.global_position
		"explode":
			var dmg: int = int(round(float(dealt) * float(t["pct"]))) if t.has("pct") else int(t.get("damage", 10))
			var r: float = float(t.get("radius", 2.0)) * Combat.TILE
			for vt: Node2D in Combat.query_circle(center, r, DamageInfo.Team.PLAYER):
				_deal(vt, maxi(dmg, 1), str(t.get("element", "fire")), "explode")
			Combat.spawn_ring(center, r, Color(1.0, 0.6, 0.25), 0.25)
			Combat.spawn_burst(center, Color(1.0, 0.6, 0.25), 18, r * 2.0)
		"nova":
			var r2: float = float(t.get("radius", 4.0)) * Combat.TILE
			for vt: Node2D in Combat.query_circle(pc.global_position, r2, DamageInfo.Team.PLAYER):
				_deal(vt, int(t.get("damage", 20)), str(t.get("element", "")), "nova")
			Combat.spawn_ring(pc.global_position + Vector2(0.0, -16.0), r2, Color(1.0, 0.7, 0.3), 0.3)
		"summon":
			for i: int in maxi(int(t.get("count", 1)), 1):
				var s := AccessorySpirit.new()
				s.setup(str(t.get("kind", "spirit")), int(t.get("damage", 10)), pc, 4 + i)
				Combat.root().add_child(s)
				s.global_position = pc.global_position + Vector2(float(i * 6 - 6), -24.0)
		"heal":
			(pc.get("health") as Health).heal(int(t.get("amount", 1)))
		"mana":
			pc.set("mana", minf(float(pc.get("mana")) + float(t.get("amount", 1)), float(pc.get("max_mana"))))
		"buff":
			var rt: Node = player.get_node_or_null("StatsRuntime")
			if rt != null:
				var mods: Dictionary = {}
				for k: String in ["add", "pct", "final"]:
					if t.has(k):
						mods[k] = t[k]
				rt.call("set_buff", "acc:" + str(t.get("source", id)), mods, float(t.get("time", 3.0)))
		"iframes":
			(pc.get("health") as Health).grant_iframes(float(t.get("time", 0.5)))
		"slow_time":
			var r3: float = float(t.get("radius", 10.0)) * Combat.TILE
			for vt: Node2D in Combat.query_circle(pc.global_position, r3, DamageInfo.Team.PLAYER):
				EnemyAffliction.on(vt).afflict("frost", {"slow": t.get("slow", 0.5), "time": t.get("time", 4.0)})
			Combat.spawn_ring(pc.global_position + Vector2(0.0, -16.0), r3, Color(0.75, 0.7, 1.0), 0.6)
		"star_fall":
			for i: int in maxi(int(t.get("count", 1)), 1):
				var aim: Node2D = Combat.nearest_target(pc.global_position, 420.0, DamageInfo.Team.PLAYER)
				var goal: Vector2 = aim.global_position if aim != null else pc.global_position + Vector2(float(i * 24 - 24), 0.0)
				_star(goal + Vector2(float(i * 10 - 10), -6.0), int(t.get("damage", 30)))
		"teleport":
			_teleport(float(t.get("tiles", 6.0)), target)
		"echo":
			if target != null and is_instance_valid(target) and not _is_player(target):
				var again := DamageInfo.make(maxi(int(round(float(dealt) * float(t.get("pct", 1.0)))), 1),
					DamageInfo.Team.PLAYER, info.knockback * 0.5, self)
				again.element = info.element
				again.weapon_id = "acc:echo"
				Combat.hit(target, again)


func _deal(target: Node2D, amount: int, element: String, what: String) -> int:
	if target == null or not is_instance_valid(target) or _is_player(target):
		return 0
	var info := DamageInfo.make(amount, DamageInfo.Team.PLAYER, Vector2.ZERO, self)
	info.element = element
	info.weapon_id = "acc:" + what
	return Combat.hit(target, info)


func _nearest_except(from: Vector2, radius: float, skip: Array[int]) -> Node2D:
	var best: Node2D = null
	var best_d: float = radius
	for t: Node2D in Combat.query_circle(from, radius, DamageInfo.Team.PLAYER):
		if skip.has(t.get_instance_id()):
			continue
		var d: float = from.distance_to(t.global_position)
		if d <= best_d:
			best_d = d
			best = t
	return best


func _star(goal: Vector2, dmg: int) -> void:
	var pr := Projectile.new()
	var origin := goal + Vector2(-60.0, -STAR_HEIGHT)
	pr.velocity = (goal - origin).normalized() * 520.0
	pr.damage = dmg
	pr.team = DamageInfo.Team.PLAYER
	pr.hits_tiles = false
	pr.lifetime = origin.distance_to(goal) / 520.0 + 0.1
	pr.color = Color(1.0, 0.95, 0.6)
	pr.element = "light"
	pr.weapon_id = "acc:star_fall"
	pr.pierce = 2
	Combat.root().add_child(pr)
	pr.global_position = origin


# Blink `tiles` away from the attacker to the first spot the body fits.
func _teleport(tiles: float, foe: Node2D) -> void:
	var dir: float = 1.0
	if foe != null and is_instance_valid(foe):
		dir = -signf(foe.global_position.x - player.global_position.x)
		if dir == 0.0:
			dir = 1.0
	var start: Vector2 = player.position
	for side: float in [dir, -dir]:
		for k: int in range(int(tiles), 1, -1):
			for dz: int in [0, -1, 1, -2, 2]:
				player.position = start + Vector2(side * float(k) * Combat.TILE, float(dz) * Combat.TILE)
				if PlayerMotion.fits(player, float(player.get("body_h"))) and not PlayerMotion.inside_solid(player):
					Combat.spawn_burst(start + Vector2(0.0, -20.0), Color(0.7, 0.5, 1.0), 12, 90.0)
					Combat.spawn_burst(player.position + Vector2(0.0, -20.0), Color(0.7, 0.5, 1.0), 12, 90.0)
					if player.has_method("_sync_from_screen"):
						player.call("_sync_from_screen")
					return
	player.position = start


func _text(at: Node2D, s: String, col: Color) -> void:
	var r: Node = Combat.root()
	if r == null or at == null:
		return
	var lbl := Label.new()
	lbl.text = s
	lbl.z_index = 100
	lbl.z_as_relative = false
	lbl.add_theme_font_override("font", UITheme.font())
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.08))
	lbl.add_theme_constant_override("outline_size", 3)
	r.add_child(lbl)
	lbl.global_position = at.global_position + Vector2(-14.0, -40.0)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.6)
	tw.tween_callback(lbl.queue_free)


func _line(a: Vector2, b: Vector2, col: Color) -> void:
	var r: Node = Combat.root()
	if r == null:
		return
	var ln := Line2D.new()
	ln.width = 1.5
	ln.default_color = col
	ln.z_index = 30
	ln.z_as_relative = false
	var mid: Vector2 = (a + b) * 0.5 + Vector2(0.0, -6.0)
	ln.points = PackedVector2Array([a, mid, b])
	r.add_child(ln)
	var tw := ln.create_tween()
	tw.tween_property(ln, "modulate:a", 0.0, 0.2)
	tw.tween_callback(ln.queue_free)


# ------------------------------------------------------------ death

func _on_player_died() -> void:
	var acc: PlayerAccessories = _acc()
	var pc: Node2D = _pc()
	if acc == null or pc == null:
		return
	var ab: Dictionary = acc.abilities({})
	if ab.has("quick_respawn"):
		pc.set("respawn_left", minf(float(pc.get("respawn_left")), float((ab["quick_respawn"] as Dictionary).get("time", 5.0))))
	if ab.has("respawn_at_death"):
		_respawn_restore = pc.get("respawn_point")
		pc.set("respawn_point", player.global_position)


func _on_player_respawned() -> void:
	if _respawn_restore != null:
		_pc().set("respawn_point", _respawn_restore)
		_respawn_restore = null
