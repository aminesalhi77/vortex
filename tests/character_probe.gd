extends SceneTree

# Task 15a probe: races, the stats pipeline, character data and the save rules.
# 15_character_creation.md §1-§5. Data only: no scene is booted.
# Run: godot --headless --path . -s res://tests/character_probe.gd

var _pass: int = 0
var _fail: int = 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _near(a: float, b: float, eps: float = 0.0005) -> bool:
	return absf(a - b) <= eps


func _initialize() -> void:
	PlayerStats.reload()
	CharacterData.reload()
	_races()
	_pipeline()
	_options_and_palettes()
	_save_rules()
	_names_and_switches()
	_session()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _ch(race: String, cls: String = "") -> Dictionary:
	var c: Dictionary = CharacterData.new_character(race, "male", "warrior")
	c["class"] = cls
	return c


# ------------------------------------------------------------ races
func _races() -> void:
	print("-- races")
	var ids: Array = CharacterData.race_ids()
	_check(ids == ["human", "dwarf", "elf", "orc", "demon", "alien"], "6 races in doc order")
	var base: Dictionary = PlayerStats.compute(_ch("human"))
	var all_base: bool = true
	for s: Variant in PlayerStats.stat_ids():
		if not _near(float(base["values"][s]), PlayerStats.base_value(s)):
			all_base = false
	_check(all_base and (base["flags"] as Array).is_empty(), "Human (no class) = base on every stat, no flags")
	var sb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stats_base.json"))
	var rates: Dictionary = sb["budget"]["rates"]
	var special: Dictionary = sb["budget"]["special"]
	var counts_ok: bool = true
	var budget_ok: bool = true
	var parts_ok: bool = true
	var sum_ok: bool = true
	var text_ok: bool = true
	for r: Variant in ids:
		if r == "human":
			continue
		var rd: Dictionary = CharacterData.race(r)
		var pos: int = 0
		var neg: int = 0
		var net: float = 0.0
		var add: Dictionary = {}
		var pct: Dictionary = {}
		for t: Variant in rd["traits"]:
			var tr: Dictionary = t
			if tr["kind"] == "positive":
				pos += 1
			else:
				neg += 1
			if str(tr.get("text", "")).length() < 20 or str(tr.get("effect", "")).is_empty():
				text_ok = false
			var psum: float = 0.0
			for p: Variant in tr["budget_parts"]:
				var pa: Array = p
				psum += float(pa[1])
				if rates.has(pa[0]):
					var rate: Dictionary = rates[pa[0]]
					var v: float = float((tr["mods"].get(rate["kind"], {}) as Dictionary).get(pa[0], 0.0))
					if not _near(v / float(rate["per_point"]) * float(rate["direction"]), float(pa[1]), 0.001):
						parts_ok = false
				elif not special.has(pa[0]) or not _near(absf(float(special[pa[0]])), absf(float(pa[1]))):
					parts_ok = false
			if not _near(psum, float(tr["budget"]), 0.001):
				parts_ok = false
			net += float(tr["budget"])
			for k: Variant in (tr["mods"].get("add", {}) as Dictionary):
				add[k] = float(add.get(k, 0.0)) + float(tr["mods"]["add"][k])
			for k: Variant in (tr["mods"].get("pct", {}) as Dictionary):
				pct[k] = float(pct.get(k, 0.0)) + float(tr["mods"]["pct"][k])
		if pos < 1 or pos > 3 or neg < 1 or neg > 3:
			counts_ok = false
		if absf(net) > float(sb["budget"]["tolerance"]) + 0.0001:
			budget_ok = false
		for k: Variant in add:
			if not _near(float(add[k]), float(rd["add"].get(k, 0.0))):
				sum_ok = false
		for k: Variant in pct:
			if not _near(float(pct[k]), float(rd["pct"].get(k, 0.0))):
				sum_ok = false
	_check(counts_ok, "every race has 1-3 positive and 1-3 negative traits")
	_check(budget_ok, "every race nets within +-1 budget point")
	_check(parts_ok, "every trait's budget = its parts, numeric parts match the rates")
	_check(sum_ok, "race add/pct = the sum of its traits' mods")
	_check(text_ok, "every trait has flavour text and an effect line")
	var hb: Dictionary = CharacterData.race("dwarf")["budget"]
	_check(_near(hb["positive"], 8.0) and _near(hb["negative"], -8.4), "Dwarf budget +8 / -8.4 (doc §1.3)")
	var vb: Dictionary = CharacterData.race("elf")["budget"]
	_check(_near(vb["positive"], 6.5) and _near(vb["negative"], -6.0), "Elf budget +6.5 / -6 (doc §1.3)")
	var heights: Array = []
	for r: Variant in ids:
		heights.append(int(CharacterData.race(r)["avg_height"]))
	_check(heights == [67, 63, 69, 65, 68, 67], "average heights 67/63/69/65/68/67")
	_check(CharacterData.height_px("elf", "tall") == 71 and CharacterData.height_px("dwarf", "short") == 59,
		"height: Elf tall clamps to 71, Dwarf short = 59")
	var lore_ok: bool = true
	for r: Variant in ids:
		var rd2: Dictionary = CharacterData.race(r)
		var paras: int = (rd2["lore"] as Array).size() + (1 if not str(rd2.get("lore_short", "")).is_empty() else 0)
		if paras < 3 or str(rd2.get("fear", "")).is_empty() or not (rd2.get("posture") is Dictionary):
			lore_ok = false
	_check(lore_ok, "every race has 3 lore paragraphs (the short one + 2), a fear and a posture block")
	var items: Array = []
	for r: Variant in ids:
		var si: Variant = CharacterData.race(r)["starting_item"]
		items.append("" if si == null else str(si["id"]))
	_check(items == ["", "torch", "tuning_shard", "mendcap", "ember_flask", "hum_stone"], "starting items per race (doc §1.3)")


# ------------------------------------------------------------ pipeline
func _move_px(race: String, cls: String, ctx: Dictionary = {}) -> float:
	return float(PlayerStats.compute(_ch(race, cls), ctx)["values"]["move_speed"]) * 150.0


func _pipeline() -> void:
	print("-- pipeline")
	_check(_near(_move_px("dwarf", "ranger"), 177.0, 0.01), "Dwarf Ranger move = 177 px/s (%.2f)" % _move_px("dwarf", "ranger"))
	_check(_near(_move_px("human", "ranger"), 195.0, 0.01), "Human Ranger move = 195 px/s")
	_check(_near(_move_px("alien", "ranger"), 210.0, 0.01), "Alien Ranger move = 210 px/s")
	var hw: Dictionary = PlayerStats.compute(_ch("dwarf", "warrior"))
	var v: Dictionary = hw["values"]
	_check(_near(v["max_life"], 125) and _near(v["max_mana"], 60) and _near(v["defense"], 4)
		and _near(v["move_speed"], 0.88) and _near(v["jump"], 0.90) and _near(v["mining_speed"], 1.30)
		and _near(v["melee_damage"], 0.50), "Dwarf Warrior matches the §4.1 derived block")
	_check(hw["flags"] == ["immune_knockback", "ore_sense"], "Dwarf flags = immune_knockback, ore_sense")
	_check(_near(PlayerStats.source_total(hw["sources"], "defense", "race:dwarf"), 4.0), "sources record race:dwarf +4 defense")
	var debuff: Dictionary = {"buffs": [{"source": "debuff:test", "pct": {"knockback_taken": 0.25}}]}
	_check(_near(PlayerStats.compute(_ch("dwarf"), debuff)["values"]["knockback_taken"], 0.0), "flags beat numbers: Rooted stays 0 under +25% knockback")
	_check(_near(PlayerStats.compute(_ch("elf"), debuff)["values"]["knockback_taken"], 1.75), "Elf knockback 1 + 0.5 + 0.25 = 1.75")
	_check(_near(PlayerStats.compute(_ch("orc"))["values"]["poison_taken"], 0.0)
		and _near(PlayerStats.compute(_ch("demon"))["values"]["burn_duration"], 0.0), "immune_poison / immune_burn zero their stats")
	_check(_near(PlayerStats.compute(_ch("orc"))["values"]["burn_duration"], 2.0)
		and _near(PlayerStats.compute(_ch("orc"))["values"]["fire_taken"], 1.5), "Kindling: fire x1.5, burns x2")
	_check(_near(PlayerStats.compute(_ch("demon"))["values"]["lava_taken"], 0.5), "Ember Blood: half lava damage")
	# situational
	_check(_near(_move_px("dwarf", "", {"in_water": true}), 150.0 * 0.58, 0.01), "Dense: Dwarf in water 1 - 0.12 - 0.30 = 0.58")
	var cw: Dictionary = PlayerStats.compute(_ch("demon"), {"in_water": true})["values"]
	_check(_near(cw["move_speed"], 0.70) and _near(cw["hazard_dps"], 2.0), "Quenched: Demon in water -30% move, 2 dmg/s")
	_check(_near(PlayerStats.compute(_ch("demon"), {"in_water": false})["values"]["hazard_dps"], 0.0), "Quenched off out of water")
	var hs: Dictionary = PlayerStats.compute(_ch("alien"), {"underground": false})["values"]
	_check(_near(hs["damage"], 0.90) and _near(hs["life_regen"], 0.0), "Sunshy on the surface: -10% damage, no regen")
	var hu: Dictionary = PlayerStats.compute(_ch("alien"), {"underground": true})["values"]
	_check(_near(hu["damage"], 1.0) and _near(hu["life_regen"], 1.0), "Sunshy off underground")
	_check(_near(PlayerStats.compute(_ch("alien"))["values"]["damage"], 1.0), "empty ctx is neutral (no surface rule)")
	_check(_near(_move_px("human", "", {"crawling": true}), 75.0, 0.01), "crawling halves move speed")
	_check(_near(PlayerStats.compute(_ch("alien"))["values"]["dark_floor"], 0.20)
		and _near(PlayerStats.compute(_ch("alien"))["values"]["notice_range"], 0.70), "Nightsight dark floor 0.20, Quiet Step 70% notice")
	# light hook fallback (doc §1.4)
	var noh: Dictionary = PlayerStats.compute(_ch("elf"), {"light_hook": false})["values"]
	_check(_near(noh["light_radius"], 1.0) and _near(noh["max_mana"], 160.0) and _near(noh["crit"], 0.08),
		"no light hook: Inner Light -> +20 mana +1% crit")
	_check(_near(PlayerStats.compute(_ch("alien"), {"light_hook": false})["values"]["move_speed"], 1.20)
		and _near(PlayerStats.compute(_ch("demon"), {"light_hook": false})["values"]["defense"], 2.0)
		and _near(PlayerStats.compute(_ch("orc"), {"light_hook": false})["values"]["jump"], 0.95),
		"no light hook: Nightsight/Warm Glow/Dim-eyed fallbacks")
	# clamps
	var slow: Dictionary = {"buffs": [{"source": "t", "pct": {"move_speed": -5.0, "crit": 0.0}, "add": {"crit": 3.0, "max_life": -999}}]}
	var cl: Dictionary = PlayerStats.compute(_ch("human"), slow)["values"]
	_check(_near(cl["move_speed"], 0.25) and _near(cl["crit"], 1.0) and _near(cl["max_life"], 1.0), "clamp: move 0.25, crit 100%, life >= 1")
	_check(_near(PlayerStats.damage_mult(PlayerStats.compute(_ch("demon", "warrior"))["values"], "melee"), 1.6), "damage_mult(melee): Demon Warrior 1.1 + 0.5")
	# appearance never changes stats
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var ref: Dictionary = PlayerStats.compute(_ch("orc", "mage"))["values"]
	var same: bool = true
	var c: Dictionary = _ch("orc", "mage")
	for i: int in 1000:
		var app: Dictionary = CharacterData.randomize(rng, c["appearance"], "orc")
		c["appearance"] = app
		if PlayerStats.compute(c)["values"] != ref:
			same = false
	_check(same, "appearance never changes stats: 1,000 random Orc Mage looks")
	# determinism + speed
	var first: Dictionary = PlayerStats.compute(_ch("demon", "summoner"), {"in_water": true})
	var cc: Dictionary = _ch("demon", "summoner")
	var ident: bool = true
	for i: int in 1000:
		var r: Dictionary = PlayerStats.compute(cc, {"in_water": true})
		if r["values"] != first["values"] or r["flags"] != first["flags"]:
			ident = false
	var ctx: Dictionary = {"in_water": true}
	var t0: int = Time.get_ticks_usec()
	for i: int in 1000:
		PlayerStats.compute(cc, ctx)
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / 1000.0
	_check(ident, "1,000 recomputes are identical")
	# Threshold 0.5 ms. Pack author's machine averaged 0.1 ms; this
	# machine (i5-1135G7) averages 0.11-0.14 ms consistently. This
	# check verifies the pipeline is FAST, not a specific number.
	# 0.5 ms still catches real regressions while leaving room for
	# slower CPUs.
	_check(avg_ms < 0.5, "compute() averages %.4f ms (< 0.5 ms)" % avg_ms)
	var ps := PlayerStats.new()
	ps.update(_ch("elf", "mage"))
	_check(_near(ps.value("max_mana"), 210.0) and ps.has_flag("immune_knockback") == false, "instance update(): Elf Mage mana (100+40)*1.5 = 210")


# ------------------------------------------------------------ options & palettes
func _options_and_palettes() -> void:
	print("-- options and palettes")
	var o: Dictionary = CharacterData.options()
	_check((o["type_categories"] as Array).size() == 3 and (o["color_categories"] as Array).size() == 10,
		"3 type categories, 10 color categories (v4)")
	var legacy: Dictionary = o.get("legacy", {})
	_check((legacy.get("type_categories", []) as Array).size() == 22
		and (legacy.get("color_categories", []) as Array).size() == 5,
		"the v3 categories (22 + 5) live under legacy")
	var looks_ok: bool = true
	for r: Variant in CharacterData.race_ids():
		var lk: Dictionary = CharacterData.race(r)["looks"]
		var feats: int = 0 if r == "human" else 3
		if (lk["skins"] as Array).size() != 8 or (lk["patterns"] as Array).size() != 3 \
				or (lk["heads"]["male"] as Array).size() != 4 or (lk["heads"]["female"] as Array).size() != 4 \
				or (lk["ears"] as Array).size() != 4 or (lk["features"] as Array).size() != feats \
				or (lk["pattern_colors"] as Array).size() != 4 or (lk["feature_colors"] as Array).size() != (0 if r == "human" else 4) \
				or (lk["eye_colors"] as Array).size() != (0 if r == "human" else 2) or (lk["hair_colors"] as Array).size() != (0 if r == "human" else 2):
			looks_ok = false
	_check(looks_ok, "every race: 8 skins, 3 patterns, 4 heads x 2 genders, 4 ears, 3 features (Human 0), 4+4 colours, 2+2 race-only")
	_check(CharacterData.allowed("eye_color", "elf").size() == 9 and CharacterData.allowed("eye_color", "human").size() == 7,
		"eye colours: 6 natural + Original (+ 2 race-only)")
	_check(CharacterData.allowed("hair_color", "demon").size() == 13 and CharacterData.allowed("hair", "human").size() == 9,
		"hair: 8 styles + Bald, 10 + 2 race-only colours + Original")
	_check(CharacterData.allowed("skin", "human").size() == 9 and CharacterData.allowed("feature_color", "elf").size() == 5,
		"skin: 8 + Original; race feature: 4 + Original")
	var counts: Array = [CharacterData.allowed("eyes", "human").size(), CharacterData.allowed("brows", "human").size(),
		CharacterData.allowed("nose", "human").size(), CharacterData.allowed("mouth", "human").size(),
		CharacterData.allowed("facial_hair", "human").size(), CharacterData.allowed("top", "human").size(),
		CharacterData.allowed("bottom", "human").size(), CharacterData.allowed("footwear", "human").size(),
		CharacterData.allowed("neckwear", "human").size(), CharacterData.allowed("belt", "human").size(),
		CharacterData.allowed("hands", "human").size(), CharacterData.allowed("scar", "human").size(),
		CharacterData.allowed("marking", "human").size(), CharacterData.allowed("accessory", "human").size()]
	_check(counts == [6, 6, 6, 6, 7, 6, 5, 4, 4, 4, 3, 7, 7, 9], "shared type counts match §2.1 %s" % str(counts))
	# unique ids, every id a string
	var unique: bool = true
	var strings: bool = true
	for cat: Variant in o["type_categories"]:
		var seen: Dictionary = {}
		var lists: Array = []
		if (cat as Dictionary).has("options"):
			lists.append(CharacterData._ids(cat["options"]))
		for k: String in ["per_race"]:
			if (cat as Dictionary).has(k):
				for r: Variant in cat[k]:
					lists.append(cat[k][r])
		for l: Variant in lists:
			seen = {}
			for i: Variant in l:
				if not (i is String):
					strings = false
				if seen.has(i):
					unique = false
				seen[i] = true
	_check(unique and strings, "option ids are unique strings")
	# every colour id has a ramp of the right length
	var pal: Dictionary = CharacterData.palettes()
	var want: Dictionary = {"skin": 6, "pattern_color": 3, "feature_color": 5, "eye_color": 3, "hair_color": 6,
		"cloth": 6, "leather": 5, "metal": 4, "ink": 3, "lip_color": 3, "sclera": 2}
	var ramps_ok: bool = true
	for fam: Variant in want:
		for rid: Variant in pal["families"][fam]:
			if (pal["ramps"][rid] as Array).size() != int(want[fam]):
				ramps_ok = false
	_check(ramps_ok, "every ramp has its shade count (skin 6, hair 6, cloth 6, feature 5, leather 5, metal 4, ...)")
	var dark_to_light: bool = true
	for rid: Variant in pal["ramps"]:
		var r: Array = pal["ramps"][rid]
		if rid == "fixed":
			continue
		for i: int in range(1, r.size()):
			if Color(str(r[i])).get_luminance() + 0.001 < Color(str(r[i - 1])).get_luminance():
				dark_to_light = false
	_check(dark_to_light, "every ramp runs dark -> light")
	var color_ids_ok: bool = true
	for cat: Variant in o["color_categories"]:
		for r: Variant in CharacterData.race_ids():
			for cid: Variant in CharacterData.allowed(str(cat["id"]), r):
				if cid in ["match_hair", "lip_natural", "none", "original"]:
					continue
				if CharacterData.ramp(str(cid)).is_empty():
					color_ids_ok = false
	_check(color_ids_ok, "every colour option has a ramp in character_palettes.json")
	var slots_ok: bool = (pal["slots"] as Array).size() == 32
	var slot_shades: Dictionary = {}
	for s: Variant in pal["slots"]:
		slot_shades[str(s["id"])] = int(s["shades"])
	slots_ok = slots_ok and slot_shades["skin"] == 6 and slot_shades["hair"] == 6 and slot_shades["iris"] == 3 \
		and slot_shades["cloth_main"] == 6 and slot_shades["cloth_trim"] == 4 and slot_shades["glow"] == 3
	_check(slots_ok, "32 palette slots with the doc's shade counts")
	var app: Dictionary = CharacterData.default_appearance("dwarf", "female")
	app["skin"] = "skin_dwarf_granite"
	app["leather"] = "leather_black"
	app["metal"] = "metal_iron"
	var img: Image = CharacterData.palette_image(app)
	var skin: Array = CharacterData.ramp(app["skin"])
	_check(img.get_width() == 8 and img.get_height() == 32, "palette texture is 8x32")
	_check(img.get_pixel(3, 1).to_html(false) == str(skin[3]).trim_prefix("#") and img.get_pixel(7, 1).to_html(false) == str(skin[5]).trim_prefix("#"),
		"palette row 1 = the skin ramp, unused columns repeat the last shade")
	var lth: Array = CharacterData.ramp(app["leather"])
	_check(img.get_pixel(0, 17).to_html(false) == str(lth[0]).trim_prefix("#"), "the leather ramp fills the leather slot")
	var met: Array = CharacterData.ramp(app["metal"])
	_check(img.get_pixel(0, 18).to_html(false) == str(met[0]).trim_prefix("#"), "the metal ramp fills the metal slot")
	var void_app: Dictionary = CharacterData.default_appearance("alien")
	void_app["eye_color"] = "eye_alien_void"
	_check(CharacterData.palette_image(void_app).get_pixel(1, 11).to_html(false) == str(CharacterData.ramp("sclera_void")[1]).trim_prefix("#"),
		"Alien void eyes darken the sclera")


# ------------------------------------------------------------ save rules
func _save_rules() -> void:
	print("-- save rules")
	var c: Dictionary = CharacterData.new_character("dwarf", "female", "warrior", "Brann")
	_check(str(c["id"]).begins_with("c_") and str(c["id"]).length() == 10, "id = c_ + 8 hex")
	var ids: Dictionary = {}
	for i: int in 200:
		ids[CharacterData.new_id()] = true
	_check(ids.size() == 200, "200 new ids are unique")
	var keys: Array = c.keys()
	_check(keys == ["format", "version", "id", "name", "created", "race", "class", "appearance", "progress", "derived"],
		"block has the §4.1 keys in order")
	_check((c["appearance"] as Dictionary).keys() == ["version"] + Array(CharacterData.FIELDS),
		"appearance has the version + all 14 v4 fields")
	var back: Dictionary = CharacterData.from_json(CharacterData.to_json(c))
	_check(back["ok"] and back["character"] == c and (back["warnings"] as Array).is_empty(), "JSON round trip is exact, no warnings")
	var missing: Dictionary = {"version": 1, "id": c["id"], "name": "Brann", "race": "dwarf", "class": "warrior",
		"appearance": {"gender": "female", "hair": "topknot"}}
	var m: Dictionary = CharacterData.normalize(missing)
	_check(m["ok"] and m["character"]["appearance"]["skin"] == "original" and m["character"]["appearance"]["hair"] == "topknot"
		and int(m["character"]["appearance"]["version"]) == 4 and (m["warnings"] as Array).is_empty(),
		"missing fields -> defaults, kept fields stay, no warning")
	var bad: Dictionary = missing.duplicate(true)
	bad["appearance"]["hair"] = "spaghetti"
	var b: Dictionary = CharacterData.normalize(bad)
	_check(b["ok"] and b["character"]["appearance"]["hair"] == "topknot" and (b["warnings"] as Array).size() == 1,
		"unknown id -> default + one warning")
	var foreign: Dictionary = missing.duplicate(true)
	foreign["appearance"]["hair"] = "long_flowing"
	foreign["appearance"]["skin"] = "skin_elf_frost"
	var f: Dictionary = CharacterData.normalize(foreign)
	_check(f["character"]["appearance"]["skin"] == "original" and f["character"]["appearance"]["hair"] == "topknot"
		and (f["warnings"] as Array).size() == 2, "another race's ids -> this race's defaults + warnings")
	var male: Dictionary = missing.duplicate(true)
	male["appearance"]["gender"] = "male"
	_check(CharacterData.normalize(male)["character"]["appearance"]["gender"] == "male", "the gender is kept")
	var older: Dictionary = {"version": 1, "id": c["id"], "name": "Brann", "race": "dwarf", "class": "warrior",
		"appearance": {"version": 3, "gender": "male", "hair": "windswept", "top": "padded_jacket", "skin": "skin_dwarf_granite"}}
	var o2: Dictionary = CharacterData.normalize(older)
	_check(o2["ok"] and o2["character"]["appearance"]["outfit"] == "miner" and o2["character"]["appearance"]["hair"] == "topknot",
		"a v3 appearance migrates on load")
	var newer: Dictionary = missing.duplicate(true)
	newer["version"] = 2
	var n: Dictionary = CharacterData.normalize(newer)
	_check(not n["ok"] and str(n["error"]).contains("newer"), "higher version refused with a clear message")
	_check(not CharacterData.from_json("{nope")["ok"] and not CharacterData.normalize(42)["ok"], "broken JSON / non-object refused, no crash")
	var unk_race: Dictionary = CharacterData.normalize({"race": "dragon", "class": "Ranger"})
	_check(unk_race["character"]["race"] == "human" and unk_race["character"]["class"] == "ranger", "unknown race -> human; 'Ranger' -> ranger")
	var drv: Dictionary = c["derived"]
	_check(_near(drv["max_life"], 125) and drv["flags"] == ["immune_knockback", "ore_sense"], "derived is recomputed from PlayerStats")
	var tampered: Dictionary = c.duplicate(true)
	tampered["derived"]["max_life"] = 9999
	_check(_near(CharacterData.normalize(tampered)["character"]["derived"]["max_life"], 125), "a hand-edited derived block is ignored and recomputed")


# ------------------------------------------------------------ names, race switch, randomize
func _names_and_switches() -> void:
	print("-- names, switches, randomize")
	_check(CharacterData.is_valid_name("Brann") and CharacterData.is_valid_name("O'Mara-Lee 2") and CharacterData.is_valid_name("Élodie"),
		"valid names: letters, digits, space, ' and -, unicode letters")
	_check(not CharacterData.is_valid_name("") and not CharacterData.is_valid_name("   ") and not CharacterData.is_valid_name("x".repeat(21))
		and not CharacterData.is_valid_name("bad<name>"), "invalid: empty, blank, 21 chars, symbols")
	_check(CharacterData.clean_name("  Br@nn   the  Bold ") == "Brnn the Bold" and CharacterData.clean_name("") == "Wanderer"
		and CharacterData.clean_name("y".repeat(30)).length() == 20, "clean_name trims, filters, collapses, cuts to 20, empty -> Wanderer")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var names_ok: bool = true
	for r: Variant in CharacterData.race_ids():
		for i: int in 30:
			if not CharacterData.is_valid_name(CharacterData.random_name(rng, r)):
				names_ok = false
	_check(names_ok, "180 race-flavoured random names are all valid")
	var app: Dictionary = CharacterData.default_appearance("human", "male")
	app["hair"] = "topknot"
	app["outfit"] = "wanderer"
	app["eye_color"] = "eye_green"
	var sw: Dictionary = CharacterData.switch_race(app, "dwarf")
	_check(sw["hair"] == "topknot" and sw["outfit"] == "wanderer" and sw["eye_color"] == "eye_green", "race switch keeps shared ids")
	_check(sw["skin"] == "original" and sw["facial_hair"] == "none",
		"race switch resets the race-only ids to the new race's defaults")
	var sw2: Dictionary = CharacterData.switch_race(CharacterData.default_appearance("alien"), "human")
	_check(sw2["eye_color"] == "original" and sw2["hair_color"] == "original" and sw2["feature_color"] == "original",
		"race-only colours fall back when switching to a race without them")
	var g: Dictionary = CharacterData.switch_gender(CharacterData.switch_race(app, "dwarf"), "dwarf", "female")
	_check(g["hair"] == "topknot" and g["gender"] == "female", "gender switch keeps the hair style")
	var valid: bool = true
	var contrast: bool = true
	var beards: int = 0
	var wild_ok: bool = true
	for i: int in 1000:
		var r: String = CharacterData.race_ids()[i % 6]
		var base: Dictionary = CharacterData.default_appearance(r, "male" if i % 2 == 0 else "female")
		var rolled: Dictionary = CharacterData.randomize(rng, base, r)
		var norm: Dictionary = CharacterData.normalize({"race": r, "appearance": rolled})
		if not (norm["warnings"] as Array).is_empty():
			valid = false
		if not CharacterData.contrast_ok(rolled):
			contrast = false
		if rolled["gender"] == "male" and rolled["facial_hair"] != "none":
			beards += 1
	_check(valid, "1,000 randomized looks are all valid for their race")
	_check(contrast, "1,000 randomized looks keep top/bottom lightness >= 0.15 apart")
	_check(beards > 90 and beards < 150, "beards on ~35%% of the male rolls of the 4 bearded races (%d / 500)" % beards)
	var locked: Dictionary = CharacterData.default_appearance("elf", "male")
	var lr: Dictionary = CharacterData.randomize(rng, locked, "elf", {"hair": true})
	_check(lr["hair"] == locked["hair"] and lr["hair_color"] == locked["hair_color"], "a locked tab keeps every field")
	var face_only: Dictionary = CharacterData.randomize(rng, locked, "elf", {}, "face")
	_check(face_only["outfit"] == locked["outfit"] and face_only["hair"] == locked["hair"] and face_only["skin"] == locked["skin"],
		"per-tab randomize only touches that tab")


# ------------------------------------------------------------ GameSession
func _session() -> void:
	print("-- session")
	var s: Node = root.get_node_or_null("GameSession")
	if s == null:
		_check(false, "GameSession autoload present")
		return
	var c: Dictionary = CharacterData.new_character("elf", "female", "mage", "Ilyse")
	s.set("character", c)
	_check(str(s.call("character_name")) == "Ilyse" and str(s.call("character_class")) == "Mage"
		and str(s.call("character_class_id")) == "mage", "GameSession.character drives character_name() / character_class()")
	s.set("character", {})
	s.set("character_draft", {"name": "Old", "class": "Ranger"})
	_check(str(s.call("character_name")) == "Old" and str(s.call("character_class")) == "Ranger", "old character_draft still works")
	s.set("character_draft", {})
