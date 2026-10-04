class_name BossPart
extends Node2D
## A separately hittable piece of a boss: the Choir's three singers, The Mouth's
## Watchers, the Forgotten King's anchor crystals, the Keeper's banner, the
## Vigil's spear turret, root-cage pillars, The Mouth's thrown rune stones.
## forward = true sends its damage to the boss's own HP instead.

signal destroyed(part: BossPart)

var boss: Node2D = null
var tex: Texture2D = null
var tint: Color = Color.WHITE
var box_size: Vector2 = Vector2(24, 24)
var max_hp: int = 100
var forward: bool = false
var contact: int = 0
var contact_fx: String = ""
var tag: String = ""
var health: BossHealth
var flip: bool = false
var bob: float = 0.0
var glow_color: Color = Color(0, 0, 0, 0)
var _flash: float = 0.0
var _t: float = 0.0
var _glow: Sprite2D


func _ready() -> void:
	z_index = 8
	health = BossHealth.new()
	health.name = "Health"
	health.max_hp = max_hp
	health.team = DamageInfo.Team.ENEMY
	health.owner_node = self
	if boss != null and "data" in boss:
		health.class_mult = (boss.get("data") as Dictionary).get("class_mult", {})
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	Combat.register(self)
	add_to_group("boss_parts")
	_glow = Sprite2D.new()
	_glow.texture = Boss._radial_tex()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = gm
	_glow.show_behind_parent = true
	add_child(_glow)


func _exit_tree() -> void:
	Combat.unregister(self)


func hurt_rect() -> Rect2:
	return Rect2(global_position - Vector2(box_size.x * 0.5, box_size.y * 0.5), box_size)


func apply_knockback(_kb: Vector2) -> void:
	pass


func allow_hit(info: DamageInfo) -> bool:
	if boss != null and is_instance_valid(boss) and boss.has_method("allow_part_hit"):
		return bool(boss.call("allow_part_hit", self, info))
	return true


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	_flash = 0.1
	if forward and boss != null and is_instance_valid(boss):
		var fwd := DamageInfo.make(dealt, info.team, Vector2.ZERO, info.source)
		fwd.element = BossHealth.FORWARD
		(boss.get("health") as Health).take_damage(fwd)
	if boss != null and is_instance_valid(boss) and boss.has_method("on_part_damaged"):
		boss.call("on_part_damaged", self, info, dealt)


func _on_died(_info: DamageInfo) -> void:
	Combat.spawn_burst(global_position, tint if tint != Color.WHITE else Color(0.9, 0.9, 1.0), 20, 140.0)
	destroyed.emit(self)
	if boss != null and is_instance_valid(boss) and boss.has_method("on_part_destroyed"):
		boss.call("on_part_destroyed", self)
	queue_free()


func _physics_process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	if contact > 0:
		var pc: Node2D = Combat.player_combat
		if pc != null and not bool(pc.get("dead")) and (pc.call("hurt_rect") as Rect2).intersects(hurt_rect()) and boss != null and is_instance_valid(boss):
			boss.call("hurt_player", contact, Vector2(signf(pc.global_position.x - global_position.x) * 200.0, -160.0), contact_fx, 1)
	queue_redraw()


func _draw() -> void:
	if _glow != null:
		_glow.visible = glow_color.a > 0.0
		_glow.modulate = Color(glow_color, glow_color.a * (0.75 + 0.25 * sin(_t * 4.0)))
		_glow.scale = Vector2.ONE * minf(box_size.x, box_size.y) * 2.2 / 128.0
	var c: Color = tint * (Color(2.2, 2.2, 2.2) if _flash > 0.0 else Color.WHITE)
	if tex == null:
		draw_rect(Rect2(-box_size * 0.5, box_size), c)
		return
	var sz: Vector2 = tex.get_size()
	var y: float = sin(_t * 2.0) * bob
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect(tex, Rect2(-sz * 0.5 + Vector2(0, y), sz), false, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
