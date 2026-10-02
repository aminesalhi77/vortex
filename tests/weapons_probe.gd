extends SceneTree

# Weapons regression suite: the 208 special weapons are registered as items,
# every icon and animation sheet loads, sheet sizes match the catalog, and
# every weapon has a valid attack rig.
# Run headless: godot --headless -s res://tests/weapons_probe.gd

const CLASSES := ["warrior", "ranger", "mage", "summoner"]
const KINDS := ["swing", "slam", "thrust", "throw", "shoot", "cast", "beam", "nova", "meteor",
		"rain", "erupt", "cloud", "radial", "summon", "whip"]

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	var ids: Array[String] = ItemRegistry.special_weapon_ids()
	_check(ids.size() == 208, "208 weapons registered (got %d)" % ids.size())
	for cls: String in CLASSES:
		var n: int = ItemRegistry.special_weapon_ids(cls).size()
		_check(n == 52, "%s has 52 weapons (got %d)" % [cls, n])
	_check(ItemRegistry.all_ids().size() >= 415 + 208, "the 415 catalog items are still there next to the weapons")

	var bad_icon: Array = []
	var bad_sheet: Array = []
	var bad_stats: Array = []
	var bad_rig: Array = []
	var sheets: int = 0
	for id: String in ids:
		var def: ItemDef = ItemRegistry.get_item(id)
		var tex: Texture2D = ItemRegistry.icon(id)
		if not ResourceLoader.exists(def.icon_path) or tex == null or tex.get_width() != 32 or tex.get_height() != 32:
			bad_icon.append(id)
		if def.stack_size != 1 or def.damage <= 0 or def.tier < 1 or def.tier > 9 or def.item_name.is_empty():
			bad_stats.append(id)
		var data: Dictionary = ItemRegistry.weapon_data(id)
		var rig: Dictionary = data.get("rig", {})
		var grip: Variant = rig.get("grip", null)
		if not (str(rig.get("kind", "")) in KINDS) or not (grip is Array) or not (str(data.get("weapon_class", "")) in CLASSES):
			bad_rig.append(id)
		var sprites: Dictionary = data.get("sprites", {})
		if not sprites.has("hit_fx") and str(rig.get("kind", "")) != "summon":
			bad_sheet.append(id + ":no hit_fx")
		for key: Variant in sprites.keys():
			var s: Dictionary = sprites[key]
			sheets += 1
			var t: Texture2D = load(str(s.get("file", ""))) as Texture2D
			if t == null:
				bad_sheet.append("%s:%s missing" % [id, key])
				continue
			var frames: int = int(s.get("frames", 1))
			if t.get_width() != int(s.get("w", 0)) * frames or t.get_height() != int(s.get("h", 0)):
				bad_sheet.append("%s:%s size" % [id, key])
	_check(bad_icon.is_empty(), "every weapon has a 32x32 icon (bad: %s)" % str(bad_icon.slice(0, 6)))
	_check(bad_stats.is_empty(), "every weapon has a name, damage, tier 1-9 and stack 1 (bad: %s)" % str(bad_stats.slice(0, 6)))
	_check(bad_rig.is_empty(), "every weapon has a class and a valid attack rig (bad: %s)" % str(bad_rig.slice(0, 6)))
	_check(bad_sheet.is_empty(), "all %d sprite sheets load with the catalog's frame size (bad: %s)" % [sheets, str(bad_sheet.slice(0, 6))])
	_check(sheets >= 800, "at least 800 sheets (got %d)" % sheets)

	var summons: int = 0
	for id: String in ItemRegistry.special_weapon_ids("summoner"):
		if (ItemRegistry.weapon_data(id).get("sprites", {}) as Dictionary).has("minion"):
			summons += 1
	_check(summons == 40, "40 summon staffs have a minion sheet (got %d)" % summons)

	_check(not ItemRegistry.is_special_weapon("dirt") and not ItemRegistry.is_special_weapon("copper_sword") and ItemRegistry.is_special_weapon(ids[0]),
			"is_special_weapon() is true only for the 208 special weapons")
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)
