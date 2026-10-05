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

const WORLD_SCALE := 2.0 / 3.0
const FRONT_LAYERS: Array[String] = ["ArmFront", "SleeveFront", "ArmorArmFront", "Glow"]

# Tests: pretend no character art is installed.
static var force_fallback: bool = false

var rig: CharacterRig = null
var anim := PlayerAnimation.new()
var player: Node2D = null
var active: bool = false
var character: Dictionary = {}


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
	active = CharacterRig.has_art() and not force_fallback
	var spr: Variant = player.get("sprite") if player != null else null
	if not active:
		if rig != null:
			rig.queue_free()
			rig = null
		if spr is CanvasItem:
			(spr as CanvasItem).visible = true
		return
	if rig == null:
		rig = CharacterRig.new()
		add_child(rig)
		rig.scale = Vector2(WORLD_SCALE, WORLD_SCALE)
		for n: String in FRONT_LAYERS:
			var s: Node = rig.get_node_or_null(n)
			if s is CanvasItem:
				(s as CanvasItem).z_as_relative = true
				(s as CanvasItem).z_index = 1
	rig.set_character(c)
	anim.set_race_posture(rig.posture)
	if spr is CanvasItem:
		(spr as CanvasItem).visible = false
	# draw before the held item (the arms come back on top through z_index)
	var held: Node = player.get("_held_pivot") if player != null else null
	if held != null and held.get_parent() == player and get_index() > held.get_index():
		player.move_child(self, held.get_index())


func set_character(c: Dictionary) -> void:
	setup(c)


func _process(delta: float) -> void:
	if not active or rig == null or player == null:
		return
	anim.step(player, delta)
	rig.posture_phase += delta
	var f: Variant = player.get("facing")
	var right: bool = not (f is Vector2 and (f as Vector2).x < 0.0)
	rig.set_facing(right)
	rig.set_face(anim.eyes, anim.mouth, anim.sway)
	rig.set_frames(anim.lower, anim.lower_frame, anim.upper, anim.upper_frame)
	var step: Variant = player.get("_step_offset")
	position = Vector2(0.0, float(step) if step != null else 0.0)
	var held: Variant = player.get("_held_pivot")
	if held is Node2D and (held as Node2D).get_parent() == player:
		(held as Node2D).position = hand_in_player()


# The hand_front anchor in the player's space (world px, facing included).
func hand_in_player() -> Vector2:
	if rig == null:
		return Vector2.ZERO
	return position + rig.transform * rig.hand_front_local()
