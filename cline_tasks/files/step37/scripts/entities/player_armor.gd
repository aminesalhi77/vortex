class_name PlayerArmor
extends Node

# ============================================================
#	PlayerArmor — puts the armor system on the player (tasks 37-39)
# ============================================================
# Added as a child of the player in player.gd _ready() (one line, task 37).
# Everything armor-related that runs per frame lives here, so player.gd only
# gains two lines in total (this child, and the `equipment` var from task 40).
#
#   task 37  builds the CharacterRig under the player and drives its 13 anims
#   task 38  dresses the rig's armor layer from player.equipment (ArmorLayer)
#   task 39  ticks ArmorEffects, fires timed events, shows visual effects,
#            handles the ability key (F, action "armor_ability") and the HUD line
#
# 38 and 39 are loaded by path, so after task 37 alone this already runs and
# simply has nothing to dress or tick.

const LAYER_PATH := "res://scripts/entities/armor_layer.gd"
const FX_PATH := "res://scripts/entities/armor_fx.gd"
const ABILITY_ACTION := "armor_ability"
const ABILITY_KEY := KEY_F

var player: Node2D = null
var rig: CharacterRig = null
var equipment: RefCounted = null      # PlayerEquipment (task 40)
var fx: Node2D = null                 # ArmorFx (task 39)

# Set by combat/mining for a moment so the rig plays attack/cast/mine/hurt/
# die/dash instead of the movement animation.
var action: String = ""
var action_time: float = 0.0

var still_time: float = 0.0
var _was_on_floor: bool = true
var _land_timer: float = 0.0
var _tick_1: float = 0.0
var _tick_05: float = 0.0
var _tick_20: float = 0.0
var _layer_script: Script = null
var _hud: Label = null


func _ready() -> void:
	name = "PlayerArmor"
	player = get_parent() as Node2D
	rig = CharacterRig.new()
	player.add_child.call_deferred(rig)
	_ensure_ability_action()
	if ResourceLoader.exists(LAYER_PATH):
		_layer_script = load(LAYER_PATH)
	if ResourceLoader.exists(FX_PATH):
		fx = (load(FX_PATH) as Script).new()
		rig.bone("torso").add_child(fx)
	var eq: Variant = player.get("equipment")
	if eq is RefCounted:
		equipment = eq
		equipment.connect("changed", _on_equipment_changed)
	_build_hud()
	_on_equipment_changed()


func effects() -> RefCounted:
	return equipment.get("effects") if equipment != null else null


# ------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	if player == null or rig == null:
		return
	var vel: Vector2 = player.get("velocity") if player.get("velocity") != null else Vector2.ZERO
	var on_floor: bool = player.call("is_on_floor") if player.has_method("is_on_floor") else true
	var facing: Variant = player.get("facing")
	if facing is Vector2:
		rig.set_facing((facing as Vector2).x >= 0.0)

	still_time = still_time + delta if vel.length() < 2.0 else 0.0
	if on_floor and not _was_on_floor:
		_land_timer = 0.2
	_was_on_floor = on_floor
	_land_timer = maxf(0.0, _land_timer - delta)
	if action_time > 0.0:
		action_time -= delta
		if action_time <= 0.0:
			action = ""
	rig.play(CharacterRig.pick_anim(on_floor, vel, action, false, _land_timer > 0.0))
	rig.update(delta)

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
	if fx != null:
		fx.call("show_effect", str(fxe.call("visual_id")), bool(fxe.call("visual_on", ctx)))
	rig.modulate.a = 0.45 if (str(fxe.call("visual_id")) == "unseen" and bool(fxe.call("visual_on", ctx))) else 1.0
	_update_hud(fxe)


# What ArmorEffects needs to know about this moment. Combat adds the target_*
# keys when it asks about a specific hit (see 39_set_bonuses.md).
func context() -> Dictionary:
	var ctx: Dictionary = {"still_time": still_time}
	ctx["grounded"] = player.call("is_on_floor") if player.has_method("is_on_floor") else true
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
	return it


func play_action(anim: String, duration: float) -> void:
	action = anim
	action_time = duration


func _ensure_ability_action() -> void:
	if InputMap.has_action(ABILITY_ACTION):
		return
	InputMap.add_action(ABILITY_ACTION)
	var ev := InputEventKey.new()
	ev.physical_keycode = ABILITY_KEY
	InputMap.action_add_event(ABILITY_ACTION, ev)


# ------------------------------------------------------------ dressing

func _on_equipment_changed() -> void:
	if equipment == null:
		rig.visible = false
		return
	rig.visible = not bool(equipment.call("is_empty"))
	if _layer_script != null:
		_layer_script.call("refresh", rig, equipment)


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
		line += "   [F] %s" % ("ready" if cd <= 0.0 else "%ds" % int(ceil(cd)))
	_hud.text = line


# Text the HUD is showing right now (probes read this).
func hud_text() -> String:
	return _hud.text if _hud != null else ""
