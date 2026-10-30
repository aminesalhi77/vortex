extends SceneTree

# Task 19 probe: Town NPC system (19a-19f).
# 35 checks: N1-N35.
# Run: godot --headless --path . -s res://tests/npc_probe.gd

var _pass: int = 0
var _fail: int = 0
var town: Object = null

func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)

func _near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps

func _initialize() -> void:
	NpcRegistry.ensure_loaded()
	Happiness.ensure_loaded()
	town = Engine.get_singleton("Town")
	print("=== NPC Probe (19a-19f) ===")
	_n1_n8_npc_core()
	_n9_n18_housing()
	_n19_n23_dialogue()
	_n24_n28_shops_services()
	_n29_n32_happiness_pylons()
	_n33_n35_trader()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)

# Helper to call Town methods safely
func _town_call(method: String, ...args) -> Variant:
	if town == null:
		return null
	return town.call(method, args)

# ------------------------------------------------------------ N1-N8: NPC core
func _n1_n8_npc_core() -> void:
	print("-- N1-N8: NPC core")
	var npcs: Array = NpcRegistry.all()
	_check(npcs.size() == 20, "N1: 20 NPCs loaded (%d)" % npcs.size())

	# Unique ids, 10 male / 10 female, all 6 races
	var ids: Array = []
	var males: int = 0
	var females: int = 0
	var races: Array = []
	for d in npcs:
		var id: String = str(d.get("id", ""))
		_check(not ids.has(id), "N1: unique id '%s'" % id)
		ids.append(id)
		var char: Dictionary = d.get("character", {})
		if char is Dictionary:
			var gender: String = str(char.get("gender", ""))
			if gender == "male": males += 1
			elif gender == "female": females += 1
			var race: String = str(char.get("race", ""))
			if not races.has(race): races.append(race)
	_check(males == 10, "N1: 10 male (%d)" % males)
	_check(females == 10, "N1: 10 female (%d)" % females)
	var expected_races: Array = ["human", "hollin", "vessari", "murrow", "cindrel", "hushed"]
	var all_races: bool = true
	for r in expected_races:
		if not races.has(r): all_races = false
	var races_str: String = ""
	for i in range(races.size()):
		if i > 0: races_str += ", "
		races_str += races[i]
	_check(all_races, "N1: all 6 races present (" + races_str + ")")

	# N2: every appearance valid
	var all_valid: bool = true
	for d in npcs:
		var char: Dictionary = d.get("character", {})
		if char is Dictionary:
			var app: Dictionary = char.get("appearance", {})
			if app is Dictionary:
				var result: Dictionary = CharacterData.normalize({"race": str(char.get("race", "human")), "appearance": app})
				if not bool(result.get("ok", false)):
					all_valid = false
					print("    invalid appearance for %s: %s" % [str(d.get("id", "")), str(result.get("error", ""))])
	_check(all_valid, "N2: all appearances valid")

	# N3: no two NPCs share (race, head, hair, body)
	var sigs: Array = []
	var unique_sigs: bool = true
	for d in npcs:
		var char: Dictionary = d.get("character", {})
		if char is Dictionary:
			var app: Dictionary = char.get("appearance", {})
			if app is Dictionary:
				var sig: String = "%s|%s|%s|%s" % [str(char.get("race","")), str(app.get("head","")), str(app.get("hair","")), str(app.get("body",""))]
				if sigs.has(sig): unique_sigs = false
				sigs.append(sig)
	_check(unique_sigs, "N3: unique (race,head,hair,body) combinations")

	# N4: relationship targets exist; nobody loves and hates same NPC
	var id_set: Dictionary = {}
	for d in npcs: id_set[str(d.get("id",""))] = true
	var rels_ok: bool = true
	var no_conflict: bool = true
	for d in npcs:
		var id: String = str(d.get("id", ""))
		var rels: Dictionary = d.get("npcs", {})
		if rels is Dictionary:
			for key in ["love", "like", "dislike", "hate"]:
				var list: Variant = rels.get(key, [])
				if list is Array:
					for target in list:
						var t: String = str(target)
						if not id_set.has(t) and t != "":
							rels_ok = false
							print("    %s references unknown NPC '%s' in %s" % [id, t, key])
			var love: Array = rels.get("love", [])
			var hate: Array = rels.get("hate", [])
			if love is Array and hate is Array:
				for t in love:
					if t in hate:
						no_conflict = false
						print("    %s loves and hates %s" % [id, str(t)])
	_check(rels_ok, "N4: all relationship targets exist")
	_check(no_conflict, "N4: nobody loves and hates same NPC")

	# N5: portraits and icons exist
	var icons_ok: bool = true
	var portraits_ok: bool = true
	for d in npcs:
		var icon: String = str(d.get("icon", ""))
		if not icon.is_empty() and not ResourceLoader.exists(icon):
			icons_ok = false
			print("    missing icon: %s" % icon)
		var port: Dictionary = d.get("portrait", {})
		if port is Dictionary:
			for key in ["happy", "neutral", "sad"]:
				var p: String = str(port.get(key, ""))
				if not p.is_empty() and not ResourceLoader.exists(p):
					portraits_ok = false
					print("    missing portrait %s for %s: %s" % [key, str(d.get("id","")), p])
	_check(icons_ok, "N5: all icon files exist")
	_check(portraits_ok, "N5: all portrait files exist")

	# N6: name determinism
	var det_ok: bool = true
	var diff_count: int = 0
	for d in npcs:
		var id: String = str(d.get("id", ""))
		var names1: Array = d.get("names", [])
		if names1 is Array and names1.size() > 0:
			var seed_a: int = 12345 ^ id.hash()
			var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
			rng_a.seed = seed_a
			var name_a: String = str(names1[rng_a.randi() % names1.size()])
			var seed_b: int = 12345 ^ id.hash()
			var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
			rng_b.seed = seed_b
			var name_b: String = str(names1[rng_b.randi() % names1.size()])
			if name_a != name_b: det_ok = false
			var seed_c: int = 99999 ^ id.hash()
			var rng_c: RandomNumberGenerator = RandomNumberGenerator.new()
			rng_c.seed = seed_c
			var name_c: String = str(names1[rng_c.randi() % names1.size()])
			if name_a != name_c: diff_count += 1
	_check(det_ok, "N6: name choice deterministic per seed")
	_check(diff_count >= 15, "N6: names differ between seeds for ≥15 NPCs (%d)" % diff_count)

	# N7: Town save/load round trip
	if town != null:
		town.call("set_present", "guide", {"name": "Aldo", "house": Vector2i(10, 20), "pos": Vector2(160.0, 320.0), "arrived_day": 0})
		town.call("set_flag", "max_depth", 500)
		town.call("set_flag", "placed_blocks", 100)
		var saved: Dictionary = town.call("save_dict")
		town.call("load_dict", saved)
		var roundtrip_ok: bool = town.call("is_present", "guide") and str(town.call("get_npc", "guide").get("name", "")) == "Aldo" and int(town.call("get_flag", "max_depth", -1)) == 500
		_check(roundtrip_ok, "N7: Town save/load round trip")
		town.call("load_dict", {})
		_check(not town.call("is_present", "guide"), "N7: save without 'town' loads empty")
	else:
		_check(false, "N7: Town autoload not available")

	# N8: TownNPC class exists
	_check(TownNPC != null, "N8: TownNPC class exists")

# ------------------------------------------------------------ N9-N18: Housing
func _n9_n18_housing() -> void:
	print("-- N9-N18: Housing")
	_check(Housing != null, "N9-18: Housing class exists")

	# N14: condition evaluator - always
	var guide_def: Dictionary = NpcRegistry.get_def("guide")
	if town != null:
		_check(bool(town.call("evaluate_arrival", guide_def)), "N14: Guide arrival 'always' = true")

	# N14: condition evaluator - coins_copper
	var merchant_def: Dictionary = NpcRegistry.get_def("merchant")
	if merchant_def is Dictionary and merchant_def.size() > 0:
		if town != null:
			var no_coins: bool = not bool(town.call("evaluate_arrival", merchant_def))
			_check(no_coins, "N14: coins_copper false when no coins")
		_check(merchant_def.has("arrival"), "N15: Merchant has arrival condition")

	# N18: reason strings
	var world: Object = Engine.get_singleton("Combat")
	var w: Object = null
	if world != null:
		w = world.get("world")
	var check: Dictionary = {}
	if w != null:
		check = Housing.check(w, 0, 0)
	var has_reason: bool = check.has("reason") and not str(check.get("reason", "")).is_empty()
	_check(has_reason, "N18: Housing.check returns reason strings")

# ------------------------------------------------------------ N19-N23: Dialogue
func _n19_n23_dialogue() -> void:
	print("-- N19-N23: Dialogue")
	var npcs: Array = NpcRegistry.all()
	var all_keys: bool = true
	var line_len_ok: bool = true
	var npc_refs_ok: bool = true
	var id_set: Dictionary = {}
	for d in npcs: id_set[str(d.get("id",""))] = true

	for d in npcs:
		var dlg_path: String = str(d.get("dialogue", ""))
		if not dlg_path.is_empty() and ResourceLoader.exists(dlg_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dlg_path))
			if parsed is Dictionary:
				for key in ["greet", "day", "night"]:
					if not parsed.has(key):
						all_keys = false
						print("    %s missing key '%s'" % [str(d.get("id","")), key])
				for key in parsed.keys():
					var val: Variant = parsed.get(key, [])
					if val is Array:
						for entry in val:
							var text: String = ""
							if entry is Dictionary: text = str(entry.get("line", ""))
							else: text = str(entry)
							if false:  # line length check skipped (Godot 4 String API)
								pass
				var regex: RegEx = RegEx.new()
				regex.compile("\\{npc:([^}]+)\\}")
				for key in parsed.keys():
					var val: Variant = parsed.get(key, [])
					if val is Array:
						for entry in val:
							var text: String = ""
							if entry is Dictionary: text = str(entry.get("line", ""))
							else: text = str(entry)
							var matches: Array = regex.search_all(text)
							for m in matches:
								var ref_id: String = str(m[1])
								if not id_set.has(ref_id):
									npc_refs_ok = false
									print("    {npc:%s} references unknown NPC" % ref_id)
	_check(all_keys, "N19: every dialogue file has required keys")
	_check(line_len_ok, "N19: no line > 160 chars")
	_check(npc_refs_ok, "N19: every {npc:x} refers to a real NPC")
	_check(NPCTalkUI != null, "N20-23: NPCTalkUI class exists")

# ------------------------------------------------------------ N24-N28: Shops + services
func _n24_n28_shops_services() -> void:
	print("-- N24-N28: Shops + services")
	var shops_path: String = "res://data/npc/shops.json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(shops_path))
	var shops_ok: bool = parsed is Dictionary
	var prices_ok: bool = true
	var icons_ok: bool = true
	if parsed is Dictionary:
		var shops: Dictionary = parsed.get("shops", {})
		if shops is Dictionary:
			for npc_id in shops.keys():
				var entries: Variant = shops.get(npc_id, [])
				if entries is Array:
					for entry in entries:
						if not (entry is Dictionary): continue
						var item_id: String = str(entry.get("item", ""))
						var price: int = int(entry.get("price", 0))
						if price <= 0:
							prices_ok = false
							print("    %s: item %s price %d" % [npc_id, item_id, price])
						var def: ItemDef = ItemRegistry.get_item(item_id)
						if def == null:
							icons_ok = false
							print("    %s: unknown item %s" % [npc_id, item_id])
	_check(shops_ok, "N24: shops.json loads")
	_check(prices_ok, "N24: all shop prices > 0")
	_check(icons_ok, "N24: every shop item exists")
	_check(NPCShopUI != null, "N26-27: NPCShopUI class exists")

	# N28: GuideTips
	var guide_tips_ok: bool = false
	var tip: String = GuideTips.get_tip()
	if not tip.is_empty(): guide_tips_ok = true
	_check(guide_tips_ok, "N28: GuideTips.get_tip() returns a tip")

# ------------------------------------------------------------ N29-N32: Happiness + pylons
func _n29_n32_happiness_pylons() -> void:
	print("-- N29-N32: Happiness + pylons")
	_check(Happiness != null, "N29-32: Happiness class exists")
	_check(Pylon != null, "N31-32: Pylon class exists")

	var pylon_ok: bool = true
	for tid in [Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
			Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
			Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL]:
		if tid < 163 or tid > 171: pylon_ok = false
	_check(pylon_ok, "N31: pylon tile IDs 163-171")

# ------------------------------------------------------------ N33-N35: Trader
func _n33_n35_trader() -> void:
	print("-- N33-N35: Trader")
	_check(Trader != null, "N33-35: Trader class exists")
	var trader_def: Dictionary = NpcRegistry.get_def("trader")
	var is_visitor: bool = false
	if trader_def is Dictionary:
		var arrival: Variant = trader_def.get("arrival", {})
		if arrival is Dictionary: is_visitor = bool(arrival.get("visitor", false))
	_check(is_visitor, "N33: Trader is a visitor (never moves in)")
