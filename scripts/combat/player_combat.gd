class_name PlayerCombat
extends Node2D
## Player life, mana, hurt feedback, death and respawn.
## main.gd adds it as a child of the player (VortexPlayer, origin = feet).
## Weapons live in PlayerAttack (task 11C); this node only owns the body.

const HITBOX := Vector2(14.0, 26.0)   # VortexPlayer.HALF_W * 2, VortexPlayer.BODY_H

@export var max_hp: int = 100
@export var max_mana: int = 100
@export var mana_regen: float = 12.0      # per second, after MANA_DELAY
@export var hp_regen: float = 1.0         # per second, after REGEN_DELAY without damage
@export var respawn_time: float = 5.0

const MANA_DELAY := 0.9
const REGEN_DELAY := 8.0
const HURT_INVULN := 0.66

var health: Health
var mana: float = 100.0
var respawn_point: Vector2 = Vector2.ZERO   # main.gd: the player's spawn position (feet)
var dead: bool = false
var respawn_left: float = 0.0
var mana_denied: float = 0.0               # HUD flashes the stars red while > 0
## Set every frame by Bosses: true while Silenced / stunned (no spells).
var cast_blocked: bool = false

var _mana_delay: float = 0.0
var _regen_delay: float = 0.0
var _regen_acc: float = 0.0


func _ready() -> void:
	health = Health.new()
	health.name = "Health"
	health.max_hp = max_hp
	health.invuln_time = HURT_INVULN
	health.team = DamageInfo.Team.PLAYER
	add_child(health)
	health.damaged.connect(_on_hurt)
	health.died.connect(_on_died)
	mana = float(max_mana)
	Combat.player_combat = self
	Combat.register(self)
	if respawn_point == Vector2.ZERO:
		_capture_spawn.call_deferred()


func _capture_spawn() -> void:
	if respawn_point == Vector2.ZERO:
		respawn_point = _body().global_position


func _exit_tree() -> void:
	Combat.unregister(self)
	if Combat.player_combat == self:
		Combat.player_combat = null


func _body() -> Node2D:
	return get_parent() as Node2D


# ---------------------------------------------------------------- public API

## The player's collision box. VortexPlayer's origin is its feet (bottom-center).
## Task 15c: width is HALF_W * 2, height follows the live body_h (14x44 standing,
## 14x28 crawling), so the hurtbox is the box the player actually collides with.
func hurt_rect() -> Rect2:
	var p: Node = _body()
	var h: float = float(p.get("body_h")) if "body_h" in p else HITBOX.y
	# Mounts pack: the live width (the mount's hitbox while riding).
	var w: float = float(p.get("half_w")) * 2.0 if "half_w" in p else HITBOX.x
	return Rect2(p.global_position - Vector2(w * 0.5, h), Vector2(w, h))


func apply_knockback(kb: Vector2) -> void:
	var p: Node = _body()
	# Mounts pack: heavy mounts (and a dashing or shelled one) are not moved.
	var m: Node = p.get_node_or_null("Mount")
	if m != null and kb != Vector2.ZERO and bool(m.call("blocks_knockback")):
		return
	if "velocity" in p:
		p.set("velocity", kb)


## True and spends the mana if there is enough; false (and the HUD flashes) if not.
func spend_mana(cost: int) -> bool:
	if cost <= 0:
		return true
	if cast_blocked or mana < float(cost):
		mana_denied = 0.35
		return false
	mana -= float(cost)
	_mana_delay = MANA_DELAY
	return true


func heal(amount: int) -> void:
	health.heal(amount)


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	mana_denied = maxf(mana_denied - delta, 0.0)
	if dead:
		_tick_respawn(delta)
		return
	_blink()
	_regen(delta)


func _regen(delta: float) -> void:
	if _mana_delay > 0.0:
		_mana_delay -= delta
	else:
		mana = minf(mana + mana_regen * delta, float(max_mana))
	_regen_delay -= delta
	if _regen_delay <= 0.0 and health.hp < health.max_hp:
		_regen_acc += hp_regen * delta
		if _regen_acc >= 1.0:
			health.heal(int(_regen_acc))
			_regen_acc -= floorf(_regen_acc)


func _blink() -> void:
	var p: Node2D = _body()
	if health.is_invulnerable():
		p.modulate.a = 0.4 if posmod(floori(Time.get_ticks_msec() / 70.0), 2) == 0 else 1.0
	elif p.modulate.a < 1.0:
		p.modulate.a = 1.0


# ---------------------------------------------------------------- life & death

func _on_hurt(_info: DamageInfo, _dealt: int) -> void:
	_regen_delay = REGEN_DELAY
	_regen_acc = 0.0
	if AudioManager != null:
		var gender: String = "male"
		var player_node: Node = _body()
		if player_node != null and player_node.has("character"):
			var char: Variant = player_node.get("character")
			if char is Dictionary:
				var app: Variant = char.get("appearance", {})
				if app is Dictionary:
					gender = str(app.get("gender", "male"))
		var hurt_sfx: String = "hurt_female" if gender == "female" else "hurt_male"
		AudioManager.play_sfx_2d(hurt_sfx)


func _on_died(_info: DamageInfo) -> void:
	dead = true
	respawn_left = respawn_time
	var p: Node2D = _body()
	Combat.spawn_burst(p.global_position + Vector2(0.0, -13.0), Color(0.85, 0.15, 0.2), 30, 160.0)
	p.visible = false
	p.set_physics_process(false)
	for m in get_tree().get_nodes_in_group("minions"):
		m.queue_free()
	Combat.player_died.emit()
	if AudioManager != null:
		var gender: String = "male"
		if p != null and p.has("character"):
			var char: Variant = p.get("character")
			if char is Dictionary:
				var app: Variant = char.get("appearance", {})
				if app is Dictionary:
					gender = str(app.get("gender", "male"))
		var death_sfx: String = "death_female" if gender == "female" else "death_male"
		AudioManager.play_sfx_2d(death_sfx)
	if MusicManager != null:
		MusicManager.play_stinger("death")


func _tick_respawn(delta: float) -> void:
	respawn_left -= delta
	if respawn_left > 0.0:
		return
	dead = false
	var p: Node2D = _body()
	apply_knockback(Vector2.ZERO)
	# VortexPlayer derives its screen position from its tile position, so move it
	# with set_tile_pos() (tile x, stand z), not by writing global_position.
	if p.has_method("set_tile_pos"):
		p.call("set_tile_pos", Vector2(respawn_point.x / Combat.TILE, roundf(-respawn_point.y / Combat.TILE)))
	else:
		p.global_position = respawn_point
	p.modulate.a = 1.0
	p.visible = true
	p.set_physics_process(true)
	health.revive()
	mana = float(max_mana)
	Combat.player_respawned.emit()
