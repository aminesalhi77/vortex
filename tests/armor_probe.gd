extends SceneTree

# Armor suite (tasks 36 and 40): the 120 class sets load with the right shape,
# every piece and recipe is valid and craftable, every icon exists, and — once
# task 40 is in — the four equipment slots, set detection and save round trip.
# Run headless: godot --headless -s res://tests/armor_probe.gd

const BANDS := {"T0": [4, 1, 4], "T1": [5, 3, 12], "T2": [5, 4, 20], "T3": [5, 6, 32],
	"T4": [5, 7, 48], "T5": [5, 9, 72], "NG+": [1, 10, 88]}   # sets per class, tier, set defense
const CLASSES: Array[String] = ["warrior", "mage", "ranger", "summoner"]
const SLOTS: Array[String] = ["head", "body", "legs", "feet"]
const NEW_ITEMS: Array[String] = ["warrior_sigil", "mage_sigil", "ranger_sigil", "summoner_sigil",
	"sigil_forge"]
const STAT_KEYS := {
	"warrior": {"head": ["melee_damage", "knockback_resist"], "body": ["max_hp", "melee_damage"],
		"legs": ["move_speed", "knockback_resist"], "feet": ["move_speed", "jump_height"]},
	"mage": {"head": ["max_mana", "magic_damage"], "body": ["max_mana", "cast_speed"],
		"legs": ["mana_regen", "move_speed"], "feet": ["move_speed", "max_mana"]},
	"ranger": {"head": ["crit_chance", "ranged_damage"], "body": ["ranged_damage", "crit_damage"],
		"legs": ["move_speed", "crit_chance"], "feet": ["move_speed", "jump_height", "dash_distance"]},
	"summoner": {"head": ["minion_damage", "minion_count"], "body": ["minion_hp", "minion_damage"],
		"legs": ["minion_speed", "move_speed"], "feet": ["move_speed", "minion_lifesteal"]},
}
const REQUIRED := ["id", "name", "category", "desc", "stack_size", "slot", "defense", "tier", "icon",
	"icon_color", "armor_set", "set_bonus", "class_affinity", "armor_band", "source"]

var _pass: int = 0
var _fail: int = 0
var _pieces: Array = []


func _initialize() -> void:
	_data_checks()
	_recipe_checks()
	_icon_checks()
	if ResourceLoader.exists("res://scripts/entities/player_equipment.gd"):
		_equip_checks()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _read_items(path: String) -> Array:
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return (p as Dictionary).get("items", []) if p is Dictionary else []


# ------------------------------------------------------------ data

func _data_checks() -> void:
	var all: Array = _read_items("res://data/armor_catalog.json")
	_check(all.size() == 485, "armor_catalog.json has 485 items (%d)" % all.size())
	for r: Variant in all:
		if str((r as Dictionary).get("category", "")) == "armor":
			_pieces.append(r)
	_check(_pieces.size() == 480, "480 armor pieces (%d)" % _pieces.size())
	_check(ArmorSets.all_ids().size() == 120, "120 sets in armor_sets.json (%d)" % ArmorSets.all_ids().size())

	for c: String in CLASSES:
		_check(ArmorSets.all_ids(c).size() == 30, "%s has 30 sets" % c)
		var n: int = 0
		for r: Variant in _pieces:
			if str(r["class_affinity"]) == c:
				n += 1
		_check(n == 120, "%s has 120 pieces (%d)" % [c, n])

	for band: String in BANDS.keys():
		var want: Array = BANDS[band]
		var sets_ok: bool = true
		var def_ok: bool = true
		var tier_ok: bool = true
		for c: String in CLASSES:
			var count: int = 0
			for id: String in ArmorSets.all_ids(c):
				var rec: Dictionary = ArmorSets.get_set(id)
				if str(rec["band"]) != band:
					continue
				count += 1
				var total: int = 0
				for pid: Variant in rec["pieces"]:
					var def: ItemDef = ItemRegistry.get_item(str(pid))
					total += def.defense if def != null else 0
					if def == null or def.tier != int(want[1]):
						tier_ok = false
				if total != int(want[2]):
					def_ok = false
			if count != int(want[0]):
				sets_ok = false
		_check(sets_ok, "%s: %d sets per class" % [band, int(want[0])])
		_check(def_ok, "%s: every set totals %d defense" % [band, int(want[2])])
		_check(tier_ok, "%s: every piece is tier %d" % [band, int(want[1])])

	var missing_keys: Array = []
	var slot_bad: Array = []
	var bonus_bad: Array = []
	for id: String in ArmorSets.all_ids():
		var rec: Dictionary = ArmorSets.get_set(id)
		var slots: Array = []
		var bonus: Dictionary = {}
		for pid: Variant in rec["pieces"]:
			var def: ItemDef = ItemRegistry.get_item(str(pid))
			if def == null:
				missing_keys.append(str(pid))
				continue
			slots.append(def.slot)
			bonus[str(def.raw.get("set_bonus", ""))] = true
			for k: String in REQUIRED:
				if not def.raw.has(k):
					missing_keys.append("%s.%s" % [pid, k])
		if slots != SLOTS:
			slot_bad.append(id)
		if bonus.size() != 1 or bonus.keys()[0] != str(rec["set_bonus"]):
			bonus_bad.append(id)
	_check(missing_keys.is_empty(), "every piece loads with all schema fields (bad: %s)" % str(missing_keys.slice(0, 5)))
	_check(slot_bad.is_empty(), "every set is head + body + legs + feet (bad: %s)" % str(slot_bad.slice(0, 5)))
	_check(bonus_bad.is_empty(), "the 4 pieces of every set share one set_bonus string (bad: %s)" % str(bonus_bad.slice(0, 5)))

	var bonuses: Dictionary = {}
	for id: String in ArmorSets.all_ids():
		bonuses[str(ArmorSets.get_set(id)["set_bonus"])] = true
	_check(bonuses.size() == 120, "120 different set bonuses (%d)" % bonuses.size())

	var base_ids: Dictionary = {}
	for path: String in ["res://data/items.json", "res://data/items_catalog.json", "res://data/weapons_catalog.json"]:
		for r: Variant in _read_items(path):
			base_ids[str((r as Dictionary).get("id", ""))] = true
	var clash: Array = []
	for r: Variant in all:
		if base_ids.has(str(r["id"])):
			clash.append(str(r["id"]))
	_check(clash.is_empty(), "no new id collides with an existing item (%s)" % str(clash.slice(0, 5)))
	_check(ItemRegistry.get_item("iron_helmet") != null and ItemRegistry.get_item("iron_helmet").defense == 3,
		"base armor still loads unchanged (iron_helmet def 3)")
	for id: String in NEW_ITEMS:
		_check(ItemRegistry.has_item(id), "new item %s registered" % id)
	var colors_ok: bool = true
	for r: Variant in _pieces:
		if not Color.html_is_valid(str(r["icon_color"])) or not Color.html_is_valid(str(r.get("icon_accent", "#000"))):
			colors_ok = false
	_check(colors_ok, "every icon_color and icon_accent is a valid hex colour")

	# Per-piece class stats (the brief's class identities), always on while worn.
	var stat_bad: Array = []
	for r: Variant in _pieces:
		var st: Variant = r.get("stats", null)
		var want: Array = STAT_KEYS[str(r["class_affinity"])][str(r["slot"])]
		if not (st is Dictionary) or (st as Dictionary).keys() != want:
			stat_bad.append(str(r["id"]))
			continue
		for k: Variant in (st as Dictionary).keys():
			if float((st as Dictionary)[k]) <= 0.0:
				stat_bad.append(str(r["id"]))
	_check(stat_bad.is_empty(), "every piece carries its class/slot stats, all positive (bad: %s)" % str(stat_bad.slice(0, 4)))
	var grows: bool = true
	for c: String in CLASSES:
		var lo: float = 0.0
		var hi: float = 0.0
		for r: Variant in _pieces:
			if str(r["class_affinity"]) != c or str(r["slot"]) != "body":
				continue
			var key: String = STAT_KEYS[c]["body"][0]
			var v: float = float((r["stats"] as Dictionary)[key])
			if str(r["armor_band"]) == "T0":
				lo = v
			elif str(r["armor_band"]) == "NG+":
				hi = v
		grows = grows and hi >= lo * 6.0
	_check(grows, "piece stats scale with tier (NG+ body is 7x the T0 body)")


# ------------------------------------------------------------ recipes

func _recipe_checks() -> void:
	for s: String in ["loom", "emberite_anvil", "sigil_forge"]:
		_check(Stations.is_valid(s), "station %s is registered" % s)
	var missing: Array = []
	var wrong_out: Array = []
	var sigil_bad: Array = []
	var t0_locked: Array = []
	for r: Variant in _pieces:
		var id: String = str(r["id"])
		var rec: Recipe = RecipeRegistry.get_recipe(id)
		if rec == null:
			missing.append(id)
			continue
		if rec.output_item_id != id:
			wrong_out.append(id)
		var cls: String = str(r["class_affinity"])
		for inp: Dictionary in rec.inputs:
			var item: String = str(inp["item_id"])
			if item.ends_with("_sigil") and item != cls + "_sigil":
				sigil_bad.append(id)
		if str(r["armor_band"]) == "T0" and not rec.unlocked_by_default:
			t0_locked.append(id)
	_check(missing.is_empty(), "all 480 pieces have a recipe (missing %d: %s)" % [missing.size(), str(missing.slice(0, 4))])
	_check(wrong_out.is_empty(), "every armor recipe outputs its own piece")
	_check(sigil_bad.is_empty(), "every piece uses only its own class sigil")
	_check(t0_locked.is_empty(), "every T0 recipe is unlocked from the start")
	for id: String in NEW_ITEMS:
		_check(RecipeRegistry.get_recipe(id) != null, "recipe for %s" % id)
	_check(RecipeRegistry.get_all().size() >= 29 + 485, "base recipes still load next to the armor ones (%d)" % RecipeRegistry.get_all().size())

	# Craft one piece per band from exactly its inputs.
	for band: String in BANDS.keys():
		var piece: String = ""
		for r: Variant in _pieces:
			if str(r["armor_band"]) == band:
				piece = str(r["id"])
				break
		var rec2: Recipe = RecipeRegistry.get_recipe(piece)
		var inv := PlayerInventory.new()
		for inp: Dictionary in rec2.inputs:
			inv.add_item(str(inp["item_id"]), int(inp["count"]))
		var crafted: bool = RecipeRegistry.craft(rec2, inv)
		var used_up: bool = true
		for inp: Dictionary in rec2.inputs:
			if inv.count_item(str(inp["item_id"])) != 0:
				used_up = false
		_check(crafted and inv.count_item(piece) == 1 and used_up,
			"%s: %s crafts at the %s and consumes its inputs" % [band, piece, rec2.station])


# ------------------------------------------------------------ icons

func _icon_checks() -> void:
	var missing: Array = []
	var bad_size: Array = []
	for r: Variant in _pieces:
		var path: String = str(r["icon"])
		if not ResourceLoader.exists(path):
			missing.append(path.get_file())
			continue
		var tex: Texture2D = load(path)
		if tex == null or tex.get_width() != 32 or tex.get_height() != 32:
			bad_size.append(path.get_file())
	_check(missing.is_empty(), "all 480 piece icons exist (missing %d: %s)" % [missing.size(), str(missing.slice(0, 4))])
	_check(bad_size.is_empty(), "every piece icon is 32x32 (bad: %s)" % str(bad_size.slice(0, 4)))
	var reagent_ok: bool = true
	for id: String in NEW_ITEMS:
		reagent_ok = reagent_ok and ResourceLoader.exists("res://assets/items/%s.png" % id)
	_check(reagent_ok, "the 6 reagent/station icons exist")
	var seen: Dictionary = {}
	var dup: int = 0
	for r: Variant in _pieces:
		var img: Image = (load(str(r["icon"])) as Texture2D).get_image()
		var h: int = hash(img.get_data())
		if seen.has(h):
			dup += 1
		seen[h] = true
	_check(dup == 0, "all 480 icons are different images (%d duplicates)" % dup)


# ------------------------------------------------------------ equip system (task 40)

# PlayerEquipment arrives with task 40, after this probe's own task, so it is
# loaded by path and used untyped: the probe must parse before task 40 exists.
func _new_eq() -> Variant:
	return (load("res://scripts/entities/player_equipment.gd") as Script).new()


func _equip_checks() -> void:
	var eq: Variant = _new_eq()
	_check(eq.get_equipped("head") == "" and eq.get_equipped("body") == "" and eq.get_equipped("legs") == "" and eq.get_equipped("feet") == ""
		and eq.total_defense() == 0, "equipment starts empty with 0 defense")
	var set_a: Dictionary = ArmorSets.get_set("berserkers_harness")
	var set_b: Dictionary = ArmorSets.get_set("ironclad_guard")
	var first: String = str(set_a["pieces"][0])
	var first_def: ItemDef = ItemRegistry.get_item(first)
	_check(eq.equip(str(first_def.raw.get("slot", "")), first) and eq.get_equipped("head") == first, "equipping a helm fills the head slot")
	_check(eq.total_defense() == first_def.defense, "defense sums the worn pieces")
	_check(eq.active_set_ids().is_empty(), "one piece is not a set")
	var fired: Array = []
	eq.set_bonus_changed.connect(func(set_id: String, active: bool) -> void:
		if active:
			fired.append(set_id))
	for pid: Variant in set_a["pieces"]:
		var d: ItemDef = ItemRegistry.get_item(str(pid))
		if d != null:
			eq.equip(str(d.raw.get("slot", "")), str(pid))
	_check(eq.active_set_ids().has("berserkers_harness"), "four pieces of one set activate it")
	_check(fired == ["berserkers_harness"], "set_bonus_changed fires once when the set completes (%s)" % str(fired))
	_check(ArmorSets.bonus_name("berserkers_harness") == "First Blood", "HUD name of the active bonus is 'First Blood' (%s)" % ArmorSets.bonus_name("berserkers_harness"))
	_check(eq.total_defense() == 4, "T0 set totals 4 defense (%d)" % eq.total_defense())
	var melee: float = 0.0
	var kb: float = 0.0
	var move: float = 0.0
	for pid: Variant in set_a["pieces"]:
		var d2: ItemDef = ItemRegistry.get_item(str(pid))
		var st: Dictionary = d2.raw.get("stats", {})
		melee += float(st.get("melee_damage", 0.0))
		kb += float(st.get("knockback_resist", 0.0))
		move += float(st.get("move_speed", 0.0))
	_check(is_equal_approx(melee, 0.04) and is_equal_approx(kb, 0.06) and is_equal_approx(move, 0.03),
		"piece stats sum over the worn set (+4% melee, +6% knockback resist, +3% speed)")
	var feet_pid: String = str(set_b["pieces"][3])
	var feet_def: ItemDef = ItemRegistry.get_item(feet_pid)
	eq.equip(str(feet_def.raw.get("slot", "")), feet_pid)
	_check(eq.active_set_ids().is_empty(), "mixing pieces from two sets switches the bonus off")
	_check(not eq.equip("head", "iron_shield"), "an offhand shield is refused by the 4 armor slots")
	_check(not eq.equip("head", "iron_pickaxe"), "a non-armor item is refused")
	_check(eq.equip("head", "iron_helmet") and eq.get_equipped("head") == "iron_helmet", "base ore armor can be worn; equipping replaces the previous piece")
	_check(eq.unequip("head") and eq.get_equipped("head") == "", "unequip empties the slot")

	var inv := PlayerInventory.new()
	eq.set_inventory(inv)
	var bag_item: String = str(set_b["pieces"][0])
	inv.add_item(bag_item, 1)
	inv.remove_item(bag_item, 1)
	_check(eq.equip("head", bag_item) and inv.count_item(bag_item) == 0
		and eq.get_equipped("head") == bag_item, "wearing from the bag moves the piece out of the bag")
	_check(eq.unequip("head") and inv.count_item(bag_item) == 1,
		"taking it off puts it back in the bag")

	for pid: Variant in set_b["pieces"]:
		var d3: ItemDef = ItemRegistry.get_item(str(pid))
		if d3 != null:
			eq.equip(str(d3.raw.get("slot", "")), str(pid))
	var saved: String = JSON.stringify(eq.to_dict())
	var eq2: Variant = _new_eq()
	eq2.from_dict(JSON.parse_string(saved))
	_check(eq2.equipped == eq.equipped and eq2.active_set_ids().has("ironclad_guard"),
		"save round trip keeps the 4 pieces and the active set")
	var eq3: Variant = _new_eq()
	eq3.from_dict({"equipped": {"head": "no_such_item", "body": "iron_pickaxe", "legs": str(set_b["pieces"][2])}})
	_check(eq3.get_equipped("head") == "" and eq3.get_equipped("body") == "" and eq3.get_equipped("legs") == str(set_b["pieces"][2]),
		"a bad save entry is dropped, the good ones load")
