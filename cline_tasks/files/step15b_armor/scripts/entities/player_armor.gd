class_name PlayerArmor
extends Node

# ============================================================
#	PlayerArmor v2 — the armor system on task 15's player (armor pack v2)
# ============================================================
# Replaces task 37's version. Task 37 built its own placeholder CharacterRig
# (9 bones, 13 procedural poses) under the player. Task 15 retires that rig:
# the player's body IS a CharacterRig now (PlayerBody, task 15c), and armor is
# drawn by it (ArmorLayer v2 -> CharacterRig.set_armor_piece, palette slots
# 22-29). Everything else this node did stays the same:
#
#   task 38  dresses the body rig from player.equipment (ArmorLayer)
#   task 39  ticks ArmorEffects, fires timed events, shows visual effects,
#            handles the ability key (G — F is "interact"; action "armor_ability",
#            rebindable in the settings screen) and the HUD line
#
# Before task 15c (no PlayerBody yet) there is no rig to dress: the bonuses,
# the ability and the HUD still work, the armor is simply not drawn.

const LAYER_PATH := "res://scripts/entities/armor_layer.gd"
const FX_PATH := "res://scripts/entities/armor_fx.gd"
const ABILITY_ACTION := "armor_ability"
const ABILITY_KEY := KEY_G
const FX_OFFSET := Vector2(0.0, -26.0)     # chest height on the 32x48 world body

var player: Node2D = null
var rig: CharacterRig = null               # the body's rig (PlayerBody.rig), or null
var equipment: RefCounted = null           # PlayerEquipment (task 40)
var fx: Node2D = null                      # ArmorFx (task 39)

# Set by combat / mining / the ability for a moment. Forwarded to PlayerBody as
# a forced upper-body pose: cast / thrust / aim / swing.
var action: String = ""
var action_time: float = 0.0

var still_time: float = 0.0
var _tick_1: float = 0.0
var _tick_05: float = 0.0
var _tick_20: float = 0.0
var _layer_script: Script = null
var _hud: Label = null
var _dressed_for: String = ""


func _ready() -> void:
	name = "PlayerArmor"
	player = get_parent() as Node2D
	_ensure_ability_action()
	if ResourceLoader.exists(LAYER_PATH):
		_layer_script = load(LAYER_PATH)
	if ResourceLoader.exists(FX_PATH):
		fx = (load(FX_PATH) as Script).new()
		fx.position = FX_OFFSET
		player.add_child.call_deferred(fx)
	var eq: Variant = player.get("equipment")
	if eq is RefCounted:
		equipment = eq
		equipment.connect("changed", _on_equipment_changed)
	_build_hud()
	_on_equipment_changed()


func effects() -> RefCounted:
	return equipment.get("effects") if equipment != null else null


# The body's CharacterRig when the HD body is drawing (task 15c), else null.
func body_rig() -> CharacterRig:
	var body: Variant = player.get("body") if player != null else null
	if body is Object and bool((body as Object).get("active")):
		var r: Variant = (body as Object).get("rig")
		if r is CharacterRig:
			return r
	return null


# ------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	if player == null:
		return
	var r: CharacterRig = body_rig()
	if r != rig:
		rig = r
		_on_equipment_changed()
	elif rig != null and _look_key() != _dressed_for:
		_on_equipment_changed()          # new body fit (gender / build) -> refit the armor
	var vel: Vector2 = player.get("velocity") if player.get("velocity") != null else Vector2.ZERO
	still_time = still_time + delta if vel.length() < 2.0 else 0.0
	if action_time > 0.0:
		action_time -= delta
		if action_time <= 0.0:
			action = ""

	var fxe: RefCounted = effects()
	if fxe == null or not bool(fxe.call("is_active")):
		_update_hud(fxe)
		return
	fxe.call("advance", delta)
	var ctx: Dictionary = context()
	_tick_1 += delta
	_tick_05 += delta
	_tick_20 += delta
	if _tick_05 >= 0.5:
		_tick_05 -= 0.5
		fxe.call("on_event", "tick_0_5s", ctx)
	if _tick_1 >= 1.0:
		_tick_1 -= 1.0
		fxe.call("on_event", "tick_1s", ctx)
	if _tick_20 >= 20.0:
		_tick_20 -= 20.0
		fxe.call("on_event", "tick_20s", ctx)
	var vis_on: bool = bool(fxe.call("visual_on", ctx))
	if fx != null:
		fx.call("show_effect", str(fxe.call("visual_id")), vis_on)
	var body: Variant = player.get("body")
	if body is CanvasItem:
		(body as CanvasItem).modulate.a = 0.45 if (str(fxe.call("visual_id")) == "unseen" and vis_on) else 1.0
	_update_hud(fxe)


# What ArmorEffects needs to know about this moment. Combat adds the target_*
# keys when it asks about a specific hit (see 39_set_bonuses.md).
func context() -> Dictionary:
	var ctx: Dictionary = {"still_time": still_time}
	ctx["grounded"] = bool(player.get("_on_floor")) if player.get("_on_floor") != null else \
		(player.call("is_on_floor") if player.has_method("is_on_floor") else true)
	var hp: Variant = player.get("hp")
	var max_hp: Variant = player.get("max_hp")
	if hp != null and max_hp != null and float(max_hp) > 0.0:
		ctx["hp_ratio"] = float(hp) / float(max_hp)
		ctx["missing_hp_pct"] = 100.0 * (1.0 - float(hp) / float(max_hp))
	var mana: Variant = player.get("mana")
	var max_mana: Variant = player.get("max_mana")
	if mana != null and max_mana != null and float(max_mana) > 0.0:
		ctx["mana_ratio"] = float(mana) / float(max_mana)
	if player.has_method("get_surface_z"):
		ctx["depth"] = float(player.call("get_surface_z"))
	return ctx


# ------------------------------------------------------------ ability key

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ABILITY_ACTION):
		use_ability()
		get_viewport().set_input_as_handled()


func use_ability() -> Dictionary:
	var fxe: RefCounted = effects()
	if fxe == null:
		return {}
	var it: Dictionary = fxe.call("activate", context())
	if not it.is_empty():
		play_action("cast", 0.4)
		if _layer_script != null and rig != null:
			_layer_script.call("set_glow", rig, 1.0)
			var tw: Tween = create_tween()
			tw.tween_method(func(v: float) -> void: _layer_script.call("set_glow", rig, v), 1.0, 0.0, 0.5)
	return it


# attack / mine -> swing, cast, thrust, aim: a forced upper-body pose on the HD
# body (PlayerBody.force_action, task 15e). hurt -> the hurt reaction.
func play_action(anim: String, duration: float) -> void:
	action = anim
	action_time = duration
	var body: Variant = player.get("body") if player != null else null
	if anim == "hurt":
		if player.get("hurt_time") != null:
			player.set("hurt_time", 0.0)
		return
	var pose: String = {"attack": "swing", "mine": "swing", "cast": "cast", "thrust": "thrust", "aim": "aim"}.get(anim, "")
	if not pose.is_empty() and body is Object and (body as Object).has_method("force_action"):
		(body as Object).call("force_action", pose, duration)


func _ensure_ability_action() -> void:
	if InputMap.has_action(ABILITY_ACTION):
		return
	# Logical keycode (the key LABELLED G on any layout), like InputBindings.
	InputMap.add_action(ABILITY_ACTION)
	var ev := InputEventKey.new()
	ev.keycode = ABILITY_KEY
	InputMap.action_add_event(ABILITY_ACTION, ev)


func ability_key_label() -> String:
	var ib: Node = get_node_or_null("/root/InputBindings")
	var code: int = int(ib.call("get_binding", ABILITY_ACTION)) if ib != null and ib.has_method("get_binding") else 0
	return OS.get_keycode_string(code if code != 0 else ABILITY_KEY)


# ------------------------------------------------------------ dressing

func _look_key() -> String:
	return "%s|%s" % [rig.fit, rig.race_id] if rig != null else ""


func _on_equipment_changed() -> void:
	if rig == null:
		rig = body_rig()
	if rig == null or equipment == null or _layer_script == null:
		return
	_layer_script.call("refresh", rig, equipment)
	_dressed_for = _look_key()


# ------------------------------------------------------------ HUD line

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ArmorHud"
	layer.layer = 5
	add_child(layer)
	_hud = Label.new()
	_hud.name = "SetBonus"
	_hud.position = Vector2(16, 96)
	_hud.add_theme_color_override("font_outline_color", Color(0.10, 0.10, 0.18))
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.text = ""
	layer.add_child(_hud)


func _update_hud(fxe: RefCounted) -> void:
	if _hud == null or equipment == null:
		return
	var name_s: String = str(equipment.call("bonus_name"))
	if name_s.is_empty():
		_hud.text = ""
		return
	var line: String = "Set bonus: %s" % name_s
	if fxe != null and bool(fxe.call("has_ability")):
		var cd: float = float(fxe.call("cooldown_left"))
		line += "   [%s] %s" % [ability_key_label(), "ready" if cd <= 0.0 else "%ds" % int(ceil(cd))]
	_hud.text = line


# Text the HUD is showing right now (probes read this).
func hud_text() -> String:
	return _hud.text if _hud != null else ""
