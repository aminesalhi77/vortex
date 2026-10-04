class_name BossMinion
extends Enemy
## A boss's summon (courtiers, shardlings, sporelings, bees, debtors, void spawn...).
## Drawn from a sprite cut from the boss art. Behaviours: walk, hop, fly, float, static.

var tex: Texture2D = null
var tint: Color = Color.WHITE
var behavior: String = "walk"
var speed: float = 70.0
var boss: Node2D = null
var on_hit_fx: String = ""
var explode_dmg: int = 0
var explode_radius: float = 40.0
var life: float = 0.0            # > 0: dies after this many seconds
var hatch: float = 0.0           # larvae: become `hatch_into` after this
var buff: float = 0.0            # adds to the boss's damage while alive (singing choristers)
var glow: bool = false
var _age: float = 0.0
var _hop: float = 0.6
var _bob: float = 0.0


func _ready() -> void:
	if behavior in ["fly", "float", "static"]:
		gravity = 0.0
	if tex != null:
		box_size = Vector2(minf(tex.get_width() * 0.8, 40.0), minf(tex.get_height() * 0.85, 48.0))
	blood_color = tint if tint != Color.WHITE else Color(0.8, 0.8, 0.9)
	despawn_distance = 2400.0
	super._ready()
	add_to_group("boss_minions")


func _ai(delta: float) -> void:
	_age += delta
	_bob += delta
	if life > 0.0 and _age >= life:
		health.take_damage(DamageInfo.make(99999, DamageInfo.Team.NEUTRAL))
		return
	var pc: Node2D = Combat.player_combat
	if pc == null or bool(pc.get("dead")):
		velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		return
	var to: Vector2 = pc.global_position + Vector2(0.0, -14.0) - (global_position + Vector2(0.0, -box_size.y * 0.5))
	facing = 1 if to.x > 0.0 else -1
	match behavior:
		"walk":
			velocity.x = move_toward(velocity.x, signf(to.x) * speed, 600.0 * delta)
			if on_floor and is_on_wall_hint():
				velocity.y = -300.0
		"hop":
			if on_floor:
				velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
				_hop -= delta
				if _hop <= 0.0:
					_hop = Combat.rng.randf_range(0.5, 1.0)
					velocity = Vector2(signf(to.x) * speed * 1.4, -Combat.rng.randf_range(240.0, 320.0))
		"fly":
			velocity = velocity.lerp(to.normalized() * speed, minf(3.0 * delta, 1.0))
		"float":
			velocity = velocity.lerp(to.normalized() * speed * 0.6 + Vector2(0.0, sin(_bob * 3.0) * 30.0), minf(2.0 * delta, 1.0))
		"static":
			velocity = Vector2.ZERO


func is_on_wall_hint() -> bool:
	var ahead: Vector2 = global_position + Vector2(facing * (box_size.x * 0.5 + 4.0), -6.0)
	return Combat.is_solid_px(ahead)


func _touch_player() -> void:
	var pc: Node2D = Combat.player_combat
	if pc == null or contact_damage <= 0 or bool(pc.get("dead")):
		return
	var pr: Rect2 = pc.call("hurt_rect")
	if not pr.intersects(hurt_rect()):
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	if boss != null and is_instance_valid(boss):
		boss.call("hurt_player", contact_damage, Vector2(dir * 200.0, -160.0), on_hit_fx, 1)
	else:
		Combat.hit(pc, DamageInfo.make(contact_damage, DamageInfo.Team.ENEMY, Vector2(dir * 200.0, -160.0), self))


func _on_died(info: DamageInfo) -> void:
	if explode_dmg > 0:
		Combat.spawn_ring(global_position + Vector2(0.0, -box_size.y * 0.5), explode_radius, blood_color, 0.3)
		var pc: Node2D = Combat.player_combat
		if pc != null and pc.global_position.distance_to(global_position) < explode_radius + 10.0 and boss != null and is_instance_valid(boss):
			boss.call("hurt_player", explode_dmg, Vector2(signf(pc.global_position.x - global_position.x) * 240.0, -200.0), on_hit_fx, 1)
	if boss != null and is_instance_valid(boss) and boss.has_method("on_minion_died"):
		boss.call("on_minion_died", self)
	super._on_died(info)


func _draw() -> void:
	if tex == null:
		draw_rect(Rect2(-box_size.x * 0.5, -box_size.y, box_size.x, box_size.y), tint)
		return
	var sz: Vector2 = tex.get_size()
	var bob: float = sin(_bob * 6.0) * (1.5 if behavior in ["fly", "float"] else 0.0)
	var r := Rect2(Vector2(-sz.x * 0.5, -sz.y + bob), sz)
	if facing < 0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect(tex, r, false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
