class_name PlayerBody
extends Node2D

# ============================================================
#	PlayerBody — the HD player's visual (task 15c)
# ============================================================
# 15_character_creation.md §6.1. A child of the player that owns the
# CharacterRig (24 layers, scale 2/3 -> the 48x72 art covers 32x48 world px)
# and drives it from PlayerAnimation v2 every frame. The player's physics,
# collision and held item code stay where they are:
#   * the old `sprite` is hidden while the rig is active (it remains the
#     last-resort fallback: no art installed -> PlayerSprite, never a hole);
#   * the held item pivot is moved onto the rig's hand_front anchor every frame
#     (this runs after the player's _process, so the player's swing rotation
#     is kept);
#   * the front arm layers draw over the held item (z 1), so the hand closes
#     over the grip (doc §6.3).
# 15e adds: hurt / die from task 11A's Health signals (if present), and the
# action pose from the held weapon's rig.kind (thrust / aim / cast, doc §6.3).

const WORLD_SCALE := 2.0 / 3.0
const FRONT_LAYERS: Array[String] = ["ArmFront", "SleeveFront", "ArmorArmFront", "Glow"]

# Tests: pretend no character art is installed.
static var force_fallback: bool = false

var look: CharacterSprite = null
var rig: CharacterRig = null
var anim := PlayerAnimation.new()
var player: Node2D = null
var active: bool = false
var character: Dictionary = {}
var _flash_t: float = 0.0
var _glow_sprite: Sprite2D = null


func _init() -> void:
	name = "Body"


func _ready() -> void:
	player = get_parent() as Node2D
	var c: Variant = player.get("character") if player != null else null
	if c is Dictionary and not (c as Dictionary).is_empty():
		character = c
	else:
		var gs: Node = get_node_or_null("/root/GameSession")
		if gs != null and gs.has_method("character_or_default"):
			character = gs.call("character_or_default")
		else:
			character = CharacterData.new_character()
	setup(character)


func setup(c: Dictionary) -> void:
	character = c
	active = CharacterSprite.has_art() and not force_fallback
	var spr: Variant = player.get("sprite") if player != null else null
	if not active:
		if look != null:
			look.queue_free()
			look = null
		if rig != null:
			rig.queue_free()
			rig = null
		if spr is CanvasItem:
			(spr as CanvasItem).visible = true
		return
	# Build CharacterSprite (HD art)
	if look == null:
		look = CharacterSprite.new()
		look.name = "Sprite"
		add_child(look)
		# Position: (0, _step_offset) like the rig, origin at feet
		look.position = Vector2(0.0, 0.0)
		# Scale is handled internally by CharacterSprite via set_data.scale
	if rig != null:
		rig.queue_free()
		rig = null
	look.set_look(character["race"], character["appearance"]["gender"], character["appearance"])
	anim.set_race_posture(CharacterData.race(str(character.get("race", "human"))).get("posture", {}) as Dictionary)
	if spr is CanvasItem:
		(spr as CanvasItem).visible = false
	# draw before the held item (the arms come back on top through z_index)
	var held: Node = player.get("_held_pivot") if player != null else null
	if held != null and held.get_parent() == player and get_index() > held.get_index():
		player.move_child(self, held.get_index())
	# Hurt flash setup
	if look.material_main != null:
		look.material_main.set_shader_parameter("flash", 0.0)
	# Race glow (Elf glass sheen, Demon ember cracks)
	if look.material_main != null and look.material_main.get_shader_parameter("glow") != null:
		_setup_glow()


func set_character(c: Dictionary) -> void:
	setup(c)


# ---- 15e: hurt / die hooks. Connected to task 11A's Health when the player has
# one (player.health with signals damaged / died); call them directly otherwise.
var _hooked: bool = false


func _hook_health() -> void:
	if _hooked or player == null:
		return
	_hooked = true
	var h: Variant = player.get("health")
	if h is Object:
		var o: Object = h
		if o.has_signal("damaged"):
			o.connect("damaged", func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: on_damaged())
		if o.has_signal("died"):
			o.connect("died", func(_a: Variant = null, _b: Variant = null) -> void: on_died())


func on_damaged() -> void:
	if player != null and player.get("hurt_time") != null:
		player.set("hurt_time", 0.0)
	_flash_t = 0.12


func on_died() -> void:
	if player != null and player.get("dead") != null:
		player.set("dead", true)


func on_revived() -> void:
	if player != null and player.get("dead") != null:
		player.set("dead", false)


# The action pose for the held item (doc §6.3): weapons_catalog rig.kind ->
# swing / thrust / aim / cast. Tools and blocks swing.
static func action_for_item(item_id: String) -> String:
	if item_id.is_empty():
		return "swing"
	var def: Variant = ItemRegistry.get_item(item_id)
	if def == null:
		return "swing"
	var raw: Dictionary = (def as Object).get("raw") if (def as Object).get("raw") is Dictionary else {}
	var rig_d: Variant = raw.get("rig", {})
	var kind: String = str((rig_d as Dictionary).get("kind", "swing")) if rig_d is Dictionary else "swing"
	var map: Dictionary = CharacterRig.rig_data().get("action_from_rig_kind", {})
	return str(map.get(kind, "swing"))


# A short action pose ordered from outside (the armor pack's ability: "cast" for
# 0.4 s). Wins over the held-item action until it runs out.
var forced_action: String = ""
var forced_time: float = 0.0
var forced_len: float = 0.0


func force_action(act: String, seconds: float) -> void:
	forced_action = act
	forced_time = maxf(seconds, 0.0)
	forced_len = maxf(seconds, 0.001)


func _update_action(delta: float) -> void:
	if player.get("hurt_time") != null and float(player.get("hurt_time")) >= 0.0:
		var ht: float = float(player.get("hurt_time")) + delta
		player.set("hurt_time", ht if ht < 2.0 else -1.0)
	if player.get("action") == null:
		return
	if forced_time > 0.0:
		forced_time -= delta
		player.set("action", forced_action)
		player.set("action_progress", clampf(1.0 - forced_time / forced_len, 0.0, 1.0))
		return
	var swinging: bool = bool(player.get("_swinging"))
	var held: String = str(player.get("_held_id")) if player.get("_held_id") != null else ""
	var act: String = action_for_item(held) if swinging else ""
	if act == "swing":
		act = ""             # PlayerAnimation drives the swing from the swing timer
	player.set("action", act)
	var period: float = float(player.get("SWING_PERIOD")) if player.get("SWING_PERIOD") != null else 0.32
	player.set("action_progress", clampf(float(player.get("_swing_t")) / maxf(period, 0.001), 0.0, 1.0) if swinging else 0.0)
	if act == "aim" and player.is_inside_tree():
		var to: Vector2 = player.get_global_mouse_position() - player.global_position - Vector2(0, -24)
		var fx: float = -1.0 if (player.get("facing") as Vector2).x < 0.0 else 1.0
		player.set("aim_angle", atan2(-to.y, absf(to.x) * fx * fx))


func _process(delta: float) -> void:
	if not active or look == null or player == null:
		return
	_hook_health()
	_update_action(delta)
	anim.step(player, delta)
	var f: Variant = player.get("facing")
	var right: bool = not (f is Vector2 and (f as Vector2).x < 0.0)
	look.set_facing(right)
	look.set_frame(anim.lower, anim.lower_frame)
	var step: Variant = player.get("_step_offset")
	position = Vector2(0.0, float(step) if step != null else 0.0)
	# Held item: follow weapon anchor when available, else rest at hand
	var held: Variant = player.get("_held_pivot")
	if held is Node2D and (held as Node2D).get_parent() == player:
		var wp: Dictionary = look.weapon_in_parent()
		if not wp.is_empty():
			(held as Node2D).global_position = wp["grip"]
			(held as Node2D).global_rotation = wp["angle"]
		else:
			var head: Vector2 = look.head_in_parent()
			var fx: float = -1.0 if not right else 1.0
			(held as Node2D).position = head + Vector2(6.0 * fx, 18.0) * absf(look.scale.y)
	(held as Node2D).scale = Vector2(1.0 if right else -1.0, 1.0) if held is Node2D else null

	# Step offset visual easing
	player._apply_step_offset(delta)

	# Hurt flash
	if _flash_t > 0.0:
		_flash_t -= delta
		if look.material_main != null:
			look.material_main.set_shader_parameter("flash", _flash_t / 0.12)

	# Race glow sprite follows body
	if _glow_sprite != null and look != null:
		_glow_sprite.global_position = global_position + look.head_in_parent()
		_glow_sprite.global_rotation = global_rotation
		_glow_sprite.scale = look.scale


# Returns the head position in world space (for speech bubbles, sparks, RaceEffects).
func head_world() -> Vector2:
	if look != null:
		return global_position + look.head_in_parent()
	return global_position


# Race glow (Elf glass sheen, Demon ember cracks): uses the glow palette slot.
func _setup_glow() -> void:
	if look == null or look.material_main == null:
		return
	var glow_tex: Texture2D = look.material_main.get_shader_parameter("glow")
	if glow_tex == null:
		return
	if _glow_sprite != null:
		_glow_sprite.queue_free()
	_glow_sprite = Sprite2D.new()
	_glow_sprite.name = "Glow"
	_glow_sprite.texture = glow_tex
	_glow_sprite.material = look.material_main.duplicate()
	_glow_sprite.material.set_shader_parameter("glow_only", true)
	_glow_sprite.z_as_relative = true
	_glow_sprite.z_index = 2  # above body
	add_child(_glow_sprite)
	# Mirror body/parts positioning by copying transform each frame
	# (handled in _process by copying position/rotation/scale from look's body sprite)
