extends SceneTree

# Armor pack v2 probe (task 15c, only when tasks 36-40 are in the project):
# armor drawn by task 15's CharacterRig on the in-game body. Replaces the
# in-game half of task 37's rig_probe (task 37's rig is retired by 15b).
# Run: godot --headless --path . -s res://tests/armor_rig_probe.gd

const TEST_SEED := 20260227
const DT := 1.0 / 60.0
const STYLE := {"warrior": "plate", "mage": "robe", "ranger": "leather", "summoner": "wraps"}
const HELM := {"warrior": "helm", "mage": "hood", "ranger": "cowl", "summoner": "circlet"}
const HAIR := {"warrior": "hidden", "mage": "partial", "ranger": "partial", "summoner": "full"}

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _player: Node2D = null
var _pa: Node = null
var _eq: RefCounted = null


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	root.get_node("GameSession").set("world_draft", {"name": "T", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 12:
		_run()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _wear(set_id: String) -> void:
	for slot: String in ["head", "body", "legs", "feet"]:
		_eq.call("unequip", slot)
	for p: Variant in (ArmorSets.get_set(set_id).get("pieces", []) as Array):
		_eq.call("equip", str(p))
	_pa.call("_physics_process", DT)


func _first_set(cls: String) -> String:
	var ids: Array = ArmorSets.all_ids(cls)
	return str(ids[0]) if not ids.is_empty() else ""


func _lum(hex: String) -> float:
	var c := Color(hex)
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


func _armor_px(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				var slot: int = int(round(c.r * 255.0)) / 8
				if slot >= 22 and slot <= 29:
					n += 1
	return n


func _run() -> void:
	_main.set_process(false)
	_player = _main.get("player")
	_player.set_physics_process(false)
	var body: Node = _player.get("body")
	var rig: CharacterRig = body.get("rig") if body != null else null

	print("-- task 37's rig is retired")
	_pa = _player.get_node_or_null("PlayerArmor")
	_check(_pa != null, "the player has a PlayerArmor child (v2)")
	_check(_player.get_node_or_null("CharacterRig") == null, "no separate task-37 CharacterRig under the player")
	_check(rig != null and bool(body.get("active")) and _pa.call("body_rig") == rig,
		"PlayerArmor dresses the body's own CharacterRig (PlayerBody.rig)")
	_eq = _player.get("equipment")
	_check(_eq != null, "player.equipment (task 40) is there")
	if _pa == null or rig == null or _eq == null:
		return

	print("-- ability key")
	var ib: Node = root.get_node("InputBindings")
	var defaults: Dictionary = ib.get("DEFAULT_BINDINGS")
	var g_ok: bool = false
	for ev: InputEvent in InputMap.action_get_events("armor_ability"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_G:
			g_ok = true
	_check(int(defaults.get("armor_ability", 0)) == KEY_G and g_ok, "armor_ability = G, in InputBindings (rebindable)")
	_check(int(defaults.get("interact", 0)) == KEY_F and int(defaults.get("armor_ability", 0)) != KEY_F,
		"F stays 'interact' (no double binding)")

	print("-- class styles")
	for cls: String in ["warrior", "mage", "ranger", "summoner"]:
		var sid: String = _first_set(cls)
		_wear(sid)
		var ap: Dictionary = rig.armor_pieces()
		var fit: String = rig.fit
		var ok: bool = ap.size() == 4 \
			and str((ap["chest"] as Dictionary)["key"]) == "armor/%s_chest_%s" % [STYLE[cls], fit] \
			and str((ap["legs"] as Dictionary)["key"]) == "armor/%s_legs_%s" % [STYLE[cls], fit] \
			and str((ap["boots"] as Dictionary)["key"]) == "armor/%s_boots_%s" % [STYLE[cls], fit] \
			and str((ap["helmet"] as Dictionary)["key"]) == "armor/helmet_%s" % HELM[cls] \
			and str((ap["helmet"] as Dictionary)["hair_mode"]) == HAIR[cls]
		_check(ok, "%s set (%s) -> %s + %s, hair %s" % [cls, sid, STYLE[cls], HELM[cls], HAIR[cls]])
	var art_ok: bool = true
	var missing: Array = []
	for st: String in STYLE.values():
		for piece: String in ["chest", "legs", "boots"]:
			var k: String = "armor/%s_%s_%s" % [st, piece, rig.fit]
			if CharacterRig.texture_for(k) == null:
				art_ok = false
				missing.append(k)
	for h: String in HELM.values():
		if CharacterRig.texture_for("armor/helmet_%s" % h) == null:
			art_ok = false
			missing.append(h)
	_check(art_ok, "art exists for 4 styles x 3 pieces + 4 helmets on this body %s" % [missing])

	print("-- colours")
	var sid_w: String = _first_set("warrior")
	_wear(sid_w)
	var piece0: String = str((ArmorSets.get_set(sid_w).get("pieces", []) as Array)[1])
	var r: Array = ArmorLayer.ramps_for(piece0)
	var mono: bool = (r[0] as Array).size() == 6
	for i: int in range(1, 6):
		mono = mono and _lum(str(r[0][i])) > _lum(str(r[0][i - 1]))
	_check(mono, "main ramp: 6 shades, dark -> light %s" % [r[0]])
	var def: ItemDef = ItemRegistry.get_item(piece0)
	var mid := Color(str(r[0][3]))
	_check(absf(mid.h - def.icon_color.h) < 0.08 or absf(absf(mid.h - def.icon_color.h) - 1.0) < 0.08 or def.icon_color.s < 0.12,
		"the ramp keeps the icon's hue (icon %s, mid %s)" % [def.icon_color.to_html(false), str(r[0][3])])
	var pal: Image = rig.palette
	_check(pal.get_pixel(3, 24).to_html(false) == Color(str(r[0][3])).to_html(false),
		"palette slot 24 (chest main) carries the ramp")
	_check(rig.layer_sprite("ArmorChest").visible and rig.layer_sprite("ArmorChest").texture != null
		and rig.layer_sprite("ArmorHelmet").visible and rig.layer_sprite("ArmorBoots").visible,
		"armor layers draw on the in-game body")
	_check(not rig.layer_sprite("HairFront").visible, "a helm hides the hair")
	_wear(_first_set("summoner"))
	var hair_id: String = str(rig.app.get("hair", "bald"))
	_check(hair_id == "bald" or rig.layer_sprite("HairFront").visible, "a circlet keeps the hair")
	_eq.call("unequip", "head")
	_eq.call("unequip", "body")
	_pa.call("_physics_process", DT)
	_check(not rig.armor_pieces().has("helmet") and not rig.armor_pieces().has("chest")
		and not rig.layer_sprite("ArmorChest").visible, "unequip removes the piece")
	for slot: String in ["head", "body", "legs", "feet"]:
		_eq.call("unequip", slot)
	_eq.call("equip", "copper_helmet")
	_eq.call("equip", "copper_chestplate")
	_pa.call("_physics_process", DT)
	_check(str((rig.armor_pieces().get("chest", {}) as Dictionary).get("key", "")).begins_with("armor/plate_chest_"),
		"base ore armor (no set) is drawn as plate in its own colour")

	print("-- every animation")
	_wear(_first_set("ranger"))
	var anims_ok: bool = true
	var bad: Array = []
	for a: Variant in CharacterRig.anim_names():
		var an: String = str(a)
		var lo: String = CharacterRig.resolve_anim(an, true)
		var img: Image = rig.render_index(lo, 0, an, 0, rig.height_delta)
		if _armor_px(img) < 40:
			anims_ok = false
			bad.append(an)
	_check(anims_ok, "armor pixels in frame 0 of all %d animations %s" % [CharacterRig.anim_names().size(), bad])

	print("-- refit on a new body")
	var c2: Dictionary = CharacterData.new_character("hollin", "female", "warrior", "Probe")
	(c2["appearance"] as Dictionary)["body"] = "muscular"
	_player.set("character", c2)
	body.call("set_character", c2)
	_pa.call("_physics_process", DT)
	_check(str((rig.armor_pieces().get("chest", {}) as Dictionary).get("key", "")) == "armor/leather_chest_%s" % rig.fit
		and rig.fit == "female_muscular", "a new body (female muscular) -> the armor refits (%s)" % rig.fit)

	print("-- ability, glow, HUD, fx")
	var ab_set: String = ""
	for sid: Variant in ArmorSets.all_ids():
		if not ArmorSets.ability_name(str(sid)).is_empty():
			ab_set = str(sid)
			break
	_wear(ab_set)
	for i: int in 3:
		_pa.call("_physics_process", DT)
	var hud: String = str(_pa.call("hud_text"))
	_check(hud.contains("[G]") and not hud.contains("[F]"), "HUD names the G key ('%s')" % hud)
	var it: Dictionary = _pa.call("use_ability")
	# the cast pose needs 15e's PlayerBody.force_action; before 15e only PlayerArmor.action is set
	var pose_ok: bool = str(body.get("forced_action")) == "cast" if body.has_method("force_action") else str(_pa.get("action")) == "cast"
	_check(not it.is_empty() and pose_ok, "G -> the ability fires and the body plays cast (from 15e)")
	ArmorLayer.set_glow(rig, 1.0)
	_check(rig.layer_sprite("ArmorChest").self_modulate.r > 1.2, "set_glow brightens the armor layers")
	ArmorLayer.set_glow(rig, 0.0)
	var fx: Node = _player.get_node_or_null("ArmorFx")
	_check(fx != null and (fx as Node2D).z_index == CharacterRig.z_for("effects"), "ArmorFx rides the player in front of the body")
