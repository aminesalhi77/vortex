extends Boss
## O1 · The Grinning Trader — a smiling merchant who fights through debt.
## Art parts in the fight: he juggles his coins (they circle him) and flicks
## them at you in Coin Toss and rains them in Coin Rain; the wagon wheel rolls
## and bounces off walls; his shadow is a separate sprite that slides across
## the floor to you before the hands burst up; debtors are his checkered ghosts.

var _shadow_on: bool = false
var _shadow_pos: Vector2 = Vector2.ZERO
var _shadow_tex: Texture2D
var _offered: bool = false
var _rain_i: int = 0
var _rain_t: float = 0.0
var _arm_hit: bool = false


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(1.0, 0.85, 0.4, 0.35)
	glow_radius = 50.0
	light_color = Color(1.0, 0.85, 0.45)
	light_tiles = 3.0
	leash_tiles = 60.0
	enrage_time = 99999.0
	orbit_regrow = 2.5
	_shadow_tex = BossData.sprite(id, "shadow")
	add_orbiters(["coin", "coin", "coin", "coin", "coin", "coin"], 26.0, 3.0, 0.9)
	orbit_center = Vector2(-10.0, -box.y * 0.35)


func flips() -> bool:
	return true


func on_hit_player(dealt: int) -> void:
	super.on_hit_player(dealt)


func on_phase(p: int) -> void:
	if p == 3 and not _offered:
		_offered = true
		go("final_offer")


func tick_sidle(delta: float) -> void:
	var want: float = ppos().x - signf(pdx() if pdx() != 0.0 else 1.0) * 8.0 * TILE
	walk_to_x(want, walk_speed, delta)
	face_player()


func on_coin_toss() -> void:
	sfx("projectile")
	var n: int = int(S("coin_toss", "count", 5))
	for k in n:
		var i: int = pick_orbiter(false)
		var from: Vector2 = orbiter_pos(i) if i >= 0 else center()
		if i >= 0:
			orbiters[i]["alive"] = false
			orbiters[i]["regrow"] = orbit_regrow
			(orbiters[i]["spr"] as Sprite2D).visible = false
		var v: Vector2 = Vector2(pdx() * (0.6 + k * 0.12), -260.0 - k * 25.0)
		bouncer(from, v, dmg_of("coin_toss"), "coin", 2, "indebted", {"life": 1.6, "radius": 5.0, "color": Color(1.0, 0.85, 0.3), "glow": true, "min_hop": 120.0})


func tele_scale_judgement() -> void:
	velocity.x = 0.0
	sfx("spell")


func on_scale_judgement() -> void:
	var ph: Health = pc().get("health")
	var mine: float = float(health.hp) / float(health.max_hp)
	var yours: float = float(ph.hp) / float(ph.max_hp)
	if yours > mine:
		var h: BossHazard = zone_rect(Rect2(ppos().x - TILE, ppos().y - 8 * TILE, 2 * TILE, 8 * TILE), 0.35, dmg_of("scale_judgement"), "price_tag", 0.25)
		h.color = Color(1.0, 0.85, 0.3)
		h.sfx_on_active = "aoe"
		say("hit", 0)
	else:
		var me: Vector2 = global_position
		var p: Node2D = Bosses.player()
		if p != null:
			var you: Vector2 = p.global_position
			if p.has_method("set_tile_pos"):
				p.call("set_tile_pos", Vector2(me.x / TILE, roundf(-me.y / TILE)))
			global_position = you
		Bosses.fx_flash(Color(1.0, 0.85, 0.4), 0.12)
		say("taunt")


func on_wheel_roll() -> void:
	sfx("projectile")
	var from: Vector2 = global_position + Vector2(facing * box.x * 0.4, -16.0)
	bouncer(from, Vector2(facing * 230.0, -60.0), dmg_of("wheel_roll"), "wheel", int(S("wheel_roll", "bounces", 3)) + 4, "", {"life": 1.2, "radius": 10.0, "min_hop": 50.0, "bounce_k": 0.25, "color": Color(0.7, 0.5, 0.3)})


func on_call_debtors() -> void:
	sfx("summon")
	var n: int = mini(int(S("call_debtors", "count", 3)), int(S("call_debtors", "max_alive", 6)) - alive_minions())
	for k in n:
		var x: float = global_position.x + (k - 1) * 2.5 * TILE
		summon("debtor", Vector2(x, global_position.y - 2.0), int(S("call_debtors", "minion_hp", 80)), dmg_of("call_debtors"), "float",
				{"speed": 65.0, "fx": "indebted", "drops": [{"id": "copper_coin", "min": 5, "max": 20, "chance": 1.0}], "tint": Color(1, 1, 1, 0.85)})


func tele_shadow_hands() -> void:
	_shadow_on = true
	_shadow_pos = global_position
	sfx("spell")


func tele_tick_shadow_hands(delta: float) -> void:
	_shadow_pos = _shadow_pos.move_toward(Vector2(ppos().x, floor_y_at(ppos().x, ppos().y - 2 * TILE, 8)), 18 * TILE * delta)


func on_shadow_hands() -> void:
	_shadow_on = false
	sfx("melee")
	for k in int(S("shadow_hands", "hands", 3)):
		var x: float = _shadow_pos.x + (k - 1) * 1.6 * TILE
		var h: BossHazard = pillar_at(x, 1.2, 2.5, 0.15 + k * 0.08, dmg_of("shadow_hands"), "indebted", 0.3)
		h.color = Color(0.5, 0.3, 0.8)


func tele_long_arm() -> void:
	face_player()
	velocity.x = 0.0


func on_long_arm() -> void:
	sfx("melee")
	var reach: float = float(S("long_arm", "reach_tiles", 7)) * TILE
	var x0: float = global_position.x if facing > 0 else global_position.x - reach
	var r := Rect2(x0, global_position.y - box.y * 0.6, reach, 18.0)
	var h: BossHazard = zone_rect(r, 0.0, dmg_of("long_arm"), "crowns_tithe", 0.25)
	h.color = Color(0.4, 0.3, 0.6)
	if player_in_rect(r):
		Bosses.status_apply("indebted", self)
		pull_player(center() + Vector2(facing * 30.0, 0), 300.0, 0.25)


func on_final_offer() -> void:
	hold = true
	velocity.x = 0.0
	health.locked = true
	_roar_left = 0.0
	say("phase", 0)
	var coins: int = Bosses.carrying("silver_coin")
	Bosses.hud.choice("The Final Offer", "\"Let's not be hasty, friend. Hand me a quarter of your purse and we part as partners. Refuse... and I collect the rest the hard way.\"",
			["Accept the deal (pay %d silver)" % maxi(coins / 4, 1), "Refuse"], _offer_answer, float(S("final_offer", "dur", 10.0)))


func _offer_answer(i: int) -> void:
	health.locked = false
	hold = false
	if i == 0:
		var inv: PlayerInventory = Bosses.inventory()
		if inv != null:
			inv.remove_item("silver_coin", maxi(inv.count_item("silver_coin") / 4, 1))
		say("taunt", 0)
		Bosses.hud.toast("The Trader tips his hat and vanishes with your coin.", Color(1.0, 0.85, 0.4))
		Bosses.boss_despawned(self, "deal")
		queue_free()
		return
	say("enrage")
	finish()


func tele_coin_rain() -> void:
	sfx("roar")


func on_coin_rain() -> void:
	_rain_i = 0
	_rain_t = 0.0


func tick_coin_rain(delta: float) -> void:
	_rain_t -= delta
	var n: int = int(S("coin_rain", "count", 30))
	while _rain_t <= 0.0 and _rain_i < n:
		_rain_t += float(S("coin_rain", "dur", 3.0)) / n
		_rain_i += 1
		var x: float = ppos().x + _rng.randf_range(-12.0, 12.0) * TILE
		var h: BossHazard = drop_at(x, 0.45, dmg_of("coin_rain"), "coin", "indebted")
		h.color = Color(1.0, 0.85, 0.3)
		h.tex_scale = 1.5


func draw_fx(ci: Node2D) -> void:
	if _shadow_on and _shadow_tex != null:
		var p: Vector2 = ci.to_local(_shadow_pos)
		ci.draw_texture(_shadow_tex, p - Vector2(_shadow_tex.get_width() * 0.5, _shadow_tex.get_height() - 4.0), Color(1, 1, 1, 0.8))
