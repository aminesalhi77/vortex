extends SceneTree

# Rig suite (tasks 37 and 38): CharacterRig bones, layers and the 13 animations;
# the worn-armor overlays and their palette shader; and, in the real game scene,
# the rig on the player following the equipment and the HUD set-bonus line.
# Task 38's checks run once its files exist.
# Run headless: godot --headless -s res://tests/rig_probe.gd

const LAYER_PATH := "res://scripts/entities/armor_layer.gd"
const OVERLAY_DIR := "res://assets/armor/overlays/"
const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _player: Node2D = null


func _initialize() -> void:
	_rig_checks()
	if ResourceLoader.exists(LAYER_PATH):
		_overlay_checks()
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_scene_checks_a()
	elif _frame == 14:
		_scene_checks_b()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


# ------------------------------------------------------------ the rig itself

func _rig_checks() -> void:
	var rig := CharacterRig.new()
	_check(CharacterRig.FRAME == Vector2i(48, 72) and CharacterRig.STRIDE == Vector2i(50, 74),
		"frame 48x72 on a 50x74 stride")
	_check(CharacterRig.LAYERS == ["body", "hair", "clothing", "armor", "held", "effects"],
		"layer order body > hair > clothing > armor > held > effects")
	_check(CharacterRig.ANIMS.size() == 13, "13 animations (%d)" % CharacterRig.ANIMS.size())
	var bones_ok: bool = true
	for b: String in CharacterRig.BONE_ORDER:
		bones_ok = bones_ok and rig.bone(b) != null
	_check(bones_ok and CharacterRig.BONE_ORDER.size() == 9, "9 bones built")
	_check(rig.bone("foot_front").position.y < 0.0 and rig.bone("head").position.y < rig.bone("torso").position.y,
		"origin is at the feet: every bone sits above it, head above torso")
	_check(CharacterRig.z_for("armor", "torso") > CharacterRig.z_for("clothing", "head"),
		"armor draws above clothing on every bone")
	_check(CharacterRig.z_for("held", "leg_back") > CharacterRig.z_for("armor", "head"),
		"held item draws above all armor")
	_check(CharacterRig.z_for("armor", "leg_back") < CharacterRig.z_for("armor", "torso")
		and CharacterRig.z_for("armor", "torso") < CharacterRig.z_for("armor", "leg_front"),
		"inside a layer: back leg, then torso, then front leg")

	for a: String in CharacterRig.ANIMS:
		var p0: Dictionary = CharacterRig.pose(a, 0.13)
		var p1: Dictionary = CharacterRig.pose(a, 0.41)
		rig.play(a)
		rig.update(0.1)
		var moves: bool = not p0.is_empty() and (p0 != p1 or a in ["jump", "fall", "cast", "dash"])
		_check(moves and rig.anim == a, "animation '%s' poses the bones" % a)

	rig.set_facing(false)
	_check(rig.scale.x == -1.0, "facing left mirrors the rig")
	rig.set_facing(true)
	_check(CharacterRig.pick_anim(true, Vector2.ZERO) == "idle", "standing still -> idle")
	_check(CharacterRig.pick_anim(true, Vector2(60, 0)) == "walk", "slow move -> walk")
	_check(CharacterRig.pick_anim(true, Vector2(220, 0)) == "run", "fast move -> run")
	_check(CharacterRig.pick_anim(false, Vector2(0, -100)) == "jump", "rising -> jump")
	_check(CharacterRig.pick_anim(false, Vector2(0, 100)) == "fall", "falling -> fall")
	_check(CharacterRig.pick_anim(true, Vector2.ZERO, "", false, true) == "land", "touching down -> land")
	_check(CharacterRig.pick_anim(true, Vector2(60, 0), "attack") == "attack", "an action overrides movement")
	_check(CharacterRig.pick_anim(true, Vector2.ZERO, "", true) == "climb", "on a ladder -> climb")
	var s: Sprite2D = rig.part("armor", "head")
	_check(s != null and s.get_parent() == rig.bone("head") and rig.part("armor", "head") == s,
		"a part rides its bone and is created once")
	rig.free()


# ------------------------------------------------------------ overlays (task 38)

func _overlay_checks() -> void:
	var layer: Script = load(LAYER_PATH)
	var shared: int = 0
	var shared_ok: bool = true
	for c: String in ["warrior", "mage", "ranger", "summoner"]:
		for style in 5:
			for part: String in ["head", "body", "leg", "foot"]:
				var path: String = OVERLAY_DIR + "%s_%d_%s.png" % [c, style, part]
				if ResourceLoader.exists(path):
					shared += 1
				else:
					shared_ok = false
	_check(shared_ok and shared == 80, "80 shared overlays (%d)" % shared)
	var custom: int = 0
	var paths_ok: bool = true
	for id: String in ArmorSets.all_ids():
		var rec: Dictionary = ArmorSets.get_set(id)
		for slot: String in ["head", "body", "legs", "feet"]:
			var p: String = ArmorSets.overlay_path(id, slot)
			paths_ok = paths_ok and ResourceLoader.exists(p)
			if bool(rec["custom_overlay"]) and p.contains(id):
				custom += 1
	_check(custom == 96, "96 custom overlays for the 24 signature sets (%d)" % custom)
	_check(paths_ok, "every set's 4 overlay paths resolve to a file")
	var sizes := {"head": Vector2i(20, 20), "body": Vector2i(20, 22), "leg": Vector2i(12, 22), "foot": Vector2i(16, 13)}
	var size_ok: bool = true
	for part: String in sizes.keys():
		var t: Texture2D = load(OVERLAY_DIR + "warrior_2_%s.png" % part)
		size_ok = size_ok and Vector2i(t.get_width(), t.get_height()) == sizes[part]
	_check(size_ok, "overlay parts are 20x20 / 20x22 / 12x22 / 16x13")
	var shader: Shader = load("res://assets/shaders/armor_palette.gdshader")
	_check(shader != null and shader.code.contains("base_color") and shader.code.contains("accent_color"),
		"armor_palette.gdshader loads with base_color and accent_color")

	var rig := CharacterRig.new()
	var eq: Variant = (load("res://scripts/entities/player_equipment.gd") as Script).new()
	var warlord: Dictionary = ArmorSets.get_set("void_chained_warlord")
	for pid: Variant in warlord["pieces"]:
		eq.equip(str(pid))
	layer.call("refresh", rig, eq)
	var shown: Array = []
	for spr: Sprite2D in rig.parts_in_layer("armor"):
		if spr.visible and spr.texture != null and spr.material is ShaderMaterial:
			shown.append(spr.name)
	_check(shown.size() == 6, "a full set dresses 6 parts: head, torso, 2 legs, 2 feet (%d)" % shown.size())
	var head: Sprite2D = rig.part("armor", "head")
	_check(head.texture.resource_path.ends_with("void_chained_warlord_head.png"), "a T5 set wears its own custom overlay")
	var mat: ShaderMaterial = head.material
	var want: Color = ItemRegistry.get_item(str(warlord["pieces"][0])).icon_color
	_check((mat.get_shader_parameter("base_color") as Color).is_equal_approx(want), "the overlay is tinted by the piece's icon_color")
	_check(is_equal_approx(float((rig.part("armor", "leg_back").material as ShaderMaterial).get_shader_parameter("shade")), 0.72),
		"the back leg is shaded darker")
	var silver: Dictionary = ArmorSets.get_set("silver_warden")
	eq.equip(str(silver["pieces"][1]))
	layer.call("refresh", rig, eq)
	_check(rig.part("armor", "torso").texture.resource_path.contains("warrior_"), "a non-signature piece uses its shared class overlay")
	eq.equip("iron_helmet")
	layer.call("refresh", rig, eq)
	_check(rig.part("armor", "head").visible and rig.part("armor", "head").texture.resource_path.ends_with("warrior_0_head.png"),
		"base ore armor shows on the player with the plain design")
	eq.unequip("head")
	layer.call("refresh", rig, eq)
	_check(not rig.part("armor", "head").visible, "an empty slot hides its part")
	rig.free()


# ------------------------------------------------------------ in the real game

func _scene_checks_a() -> void:
	_player = _main.get("player")
	var pa: Node = _player.get_node_or_null("PlayerArmor")
	_check(pa != null, "the player has a PlayerArmor child")
	var rig: Node = _player.get_node_or_null("CharacterRig")
	_check(rig is CharacterRig, "the player has a CharacterRig")
	if rig == null or pa == null:
		return
	_check(not (rig as Node2D).visible, "with nothing worn the rig stays hidden (the old sprite shows)")
	var eq: Variant = _player.get("equipment")
	_check(eq != null, "player.equipment exists")
	if eq == null:
		return
	for pid: Variant in ArmorSets.get_set("legions_crown")["pieces"]:
		eq.equip(str(pid))
	_player.set("velocity", Vector2(60, 0))


func _scene_checks_b() -> void:
	var rig: CharacterRig = _player.get_node_or_null("CharacterRig")
	var pa: Node = _player.get_node_or_null("PlayerArmor")
	if rig == null or pa == null:
		return
	_check(rig.visible, "wearing armor shows the rig on the player")
	_check(rig.anim != "", "the rig is animating on the player (%s)" % rig.anim)
	_check(InputMap.has_action("armor_ability"), "the armor_ability action (F) exists")
	if ResourceLoader.exists(LAYER_PATH):
		_check(rig.part("armor", "torso").visible, "the worn set is drawn on the player's torso bone")
	if ResourceLoader.exists("res://scripts/combat/armor_effects.gd"):
		_check(str(pa.call("hud_text")).contains("Legion"), "HUD shows the set bonus and the F ability ('%s')" % str(pa.call("hud_text")))
		var it: Dictionary = pa.call("use_ability")
		_check(str(it.get("do", "")) == "summon", "pressing F on the player casts Legion")
