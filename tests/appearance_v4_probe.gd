extends SceneTree

# SB-08 probe: the v4 appearance data.
#   defaults valid for every race x gender, old saves migrate, 1,000 random
#   looks are valid and pass the contrast rule, the look never changes the stats.
# Run: godot --headless --path . -s res://tests/appearance_v4_probe.gd

var _pass: int = 0
var _fail: int = 0

# A 15a (v3) default appearance.
const V3_DEFAULT := {
	"gender": "male", "body": "average", "height": "average", "skin": "skin_human_tan",
	"pattern": "none", "pattern_color": "pat_human_sienna", "head": "human_m_oval",
	"ears": "human_round_small", "feature": "none", "feature_color": "pat_human_sienna",
	"eyes": "round", "eye_color": "eye_brown", "brows": "straight", "brow_color": "match_hair",
	"nose": "straight", "mouth": "neutral", "lip_color": "lip_natural", "facial_hair": "none",
	"facial_hair_color": "match_hair", "hair": "windswept", "hair_color": "hair_brown",
	"highlight": "none", "highlight_color": "hair_golden", "top": "wanderer_tunic",
	"top_color": "cloth_teal", "trim_color": "cloth_bone", "bottom": "trousers",
	"bottom_color": "cloth_umber", "footwear": "tall_boots", "leather": "leather_brown",
	"neckwear": "neckerchief", "belt": "buckle_belt", "metal": "metal_iron", "hands": "bare",
	"scar": "none", "marking": "none", "ink": "ink_soot", "accessory": "none",
}


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	CharacterData.reload()
	print("-- v4 shape")
	_check(CharacterData.APPEARANCE_VERSION == 4, "the appearance version is 4")
	_check(CharacterData.FIELDS.size() == 14, "the appearance block has 14 fields")
	var opt: Dictionary = CharacterData.options()
	_check(int(opt.get("version", 0)) == 4, "character_options.json is v4")
	var tabs: Array = opt["tabs"]
	_check(tabs.size() == 4, "4 tabs: Outfit, Hair, Face, Colours")
	var legacy: Dictionary = opt.get("legacy", {})
	_check((legacy.get("type_categories", []) as Array).size() == 22, "the v3 type categories live under legacy")
	var legacy_cats: Array = []
	for t: Variant in opt["type_categories"]:
		legacy_cats.append(str((t as Dictionary)["id"]))
	for cat: Variant in ["outfit", "hair", "facial_hair"]:
		_check(legacy_cats.has(cat), "the v4 type category '%s' is there" % cat)
	print("-- defaults")
	var defaults_ok: bool = true
	var msg: String = ""
	for r: Variant in CharacterData.race_ids():
		for g: String in ["male", "female"]:
			var app: Dictionary = CharacterData.default_appearance(str(r), g)
			if int(app.get("version", 0)) != 4:
				defaults_ok = false
				msg = "%s %s version" % [r, g]
			if str(app.get("gender", "")) != g:
				defaults_ok = false
				msg = "%s %s gender" % [r, g]
			if not CharacterData.allowed("outfit", str(r), g).has(str(app.get("outfit", ""))):
				defaults_ok = false
				msg = "%s %s outfit" % [r, g]
			if not CharacterData.allowed("hair", str(r), g).has(str(app.get("hair", ""))):
				defaults_ok = false
				msg = "%s %s hair" % [r, g]
			if not CharacterData.allowed("facial_hair", str(r)).has(str(app.get("facial_hair", ""))):
				defaults_ok = false
				msg = "%s %s beard" % [r, g]
			for f: String in CharacterData.COLOUR_FIELDS:
				if str(app.get(f, "")) != "original":
					defaults_ok = false
					msg = "%s %s %s" % [r, g, f]
			if str(app.get("outfit", "")) != CharacterData.default_outfit_for(str(r)):
				defaults_ok = false
				msg = "%s outfit is not the art's default" % r
	_check(defaults_ok, "12 race x gender defaults are valid v4 blocks %s" % msg)
	_check(CharacterData.default_appearance("human", "male")["hair"] == "windswept", "the first hair id of the race's list")
	_check(CharacterData.default_appearance("elf", "male")["facial_hair"] == "none", "no beard by default")
	_check(CharacterData.default_appearance("dwarf", "male")["outfit"] == "miner", "the dwarf's default outfit is Miner")
	_check(CharacterData.beard_options("elf").size() == 1 and CharacterData.beard_options("dwarf").size() == 7,
		"the elf has no beard row, the dwarf has six beards")
	print("-- migration")
	_migration()
	print("-- randomize")
	_randomize()
	print("-- stats")
	_stats()
	print("-- the v3 fallback rig")
	_legacy_bridge()
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _v3(race_id: String, overrides: Dictionary) -> Dictionary:
	var app: Dictionary = V3_DEFAULT.duplicate()
	for k: Variant in overrides.keys():
		app[k] = overrides[k]
	return {"format": CharacterData.FORMAT, "version": 1, "name": "Brann", "race": race_id,
		"class": "warrior", "appearance": app, "progress": {"level": 0, "xp": 0}}


func _migration() -> void:
	# 1. a 15a default
	var n1: Dictionary = CharacterData.normalize(_v3("human", {}))
	_check(n1["ok"], "a v3 default migrates without an error")
	var a1: Dictionary = n1["character"]["appearance"]
	_check(int(a1.get("version", 0)) == 4, "the migrated appearance is v4")
	_check(str(a1.get("gender", "")) == "male", "the gender is kept")
	_check(str(a1.get("outfit", "")) == "wanderer", "wanderer_tunic -> the wanderer outfit")
	_check(str(a1.get("hair", "")) == "windswept", "a hair style that still exists is kept")
	_check(str(a1.get("skin", "")) == "skin_human_tan", "a skin that still exists is kept")
	_check(str(a1.get("eye_color", "")) == "eye_brown", "an eye colour that still exists is kept")
	_check(str(a1.get("facial_hair", "")) == "none", "no beard stays no beard")
	_check((a1.get("legacy", {}) as Dictionary).has("top"), "the old fields are kept under appearance.legacy")
	_check(str((a1.get("legacy", {}) as Dictionary).get("top", "")) == "wanderer_tunic", "nothing is lost: the old top id is there")
	# 2. a fully customised v3
	var custom := {"gender": "female", "race": "dwarf", "hair": "slicked_back", "top": "padded_jacket",
		"skin": "skin_dwarf_granite", "hair_color": "hair_auburn", "eye_color": "eye_dwarf_flint",
		"top_color": "cloth_rust", "bottom_color": "cloth_bone", "facial_hair": "full_beard",
		"leather": "leather_red", "metal": "metal_brass"}
	var n2: Dictionary = CharacterData.normalize(_v3("dwarf", custom))
	var a2: Dictionary = n2["character"]["appearance"]
	_check(n2["ok"], "a fully customised v3 migrates without an error")
	_check(str(a2.get("gender", "")) == "female", "the gender is kept")
	_check(str(a2.get("outfit", "")) == "miner", "padded_jacket -> the miner outfit")
	_check(str(a2.get("hair", "")) == "slicked_back", "a hair style that still exists is kept")
	_check(str(a2.get("skin", "")) == "skin_dwarf_granite", "a race skin that still exists is kept")
	_check(str(a2.get("hair_color", "")) == "hair_auburn", "a hair colour that still exists is kept")
	_check(str(a2.get("eye_color", "")) == "eye_dwarf_flint", "a race eye colour that still exists is kept")
	_check(str(a2.get("facial_hair", "")) == "full_beard", "a beard that still exists is kept")
	_check(str(a2.get("top_color", "")) == "cloth_rust", "the cloth colours are kept")
	_check(str(a2.get("metal", "")) == "metal_brass", "the metal colour is kept")
	# 3. a v3 with unknown ids
	var bad := {"hair": "neon_mohawk", "top": "spacesuit", "skin": "skin_dragon", "eye_color": "eye_lava",
		"hair_color": "hair_magenta", "facial_hair": "muttonchops"}
	var n3: Dictionary = CharacterData.normalize(_v3("human", bad))
	var a3: Dictionary = n3["character"]["appearance"]
	_check(n3["ok"], "a v3 with unknown ids migrates without an error")
	_check(str(a3.get("hair", "")) == CharacterData.default_hair_for("human", "male"), "an unknown hair -> the race's own")
	_check(str(a3.get("outfit", "")) == "wanderer", "an unknown top -> the race's default outfit")
	_check(str(a3.get("skin", "")) == "original", "an unknown skin -> original")
	_check(str(a3.get("eye_color", "")) == "original", "an unknown eye colour -> original")
	_check(str(a3.get("facial_hair", "")) == "none", "an unknown beard -> none")
	_check((n3["warnings"] as Array).size() > 0, "the migration says what it dropped")
	# a v4 block survives a round trip
	var c: Dictionary = CharacterData.new_character("orc", "female", "summoner", "Ysolde")
	var back: Dictionary = CharacterData.from_json(CharacterData.to_json(c))
	_check(back["ok"] and (back["warnings"] as Array).is_empty(), "a v4 block round trips without a warning")
	_check((back["character"]["appearance"] as Dictionary) == (c["appearance"] as Dictionary), "the round trip keeps the look")


func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var valid: bool = true
	var contrast: bool = true
	var originals: int = 0
	var seen_outfits: Dictionary = {}
	for i: int in 1000:
		var r: String = str(CharacterData.race_ids()[i % CharacterData.race_ids().size()])
		var g: String = "male" if i % 2 == 0 else "female"
		var app: Dictionary = CharacterData.default_appearance(r, g)
		var rolled: Dictionary = CharacterData.randomize(rng, app, r)
		var n: Dictionary = CharacterData.normalize({"race": r, "appearance": rolled})
		if not n["ok"] or not (n["warnings"] as Array).is_empty():
			valid = false
		if not CharacterData.contrast_ok(rolled):
			contrast = false
		if str(rolled.get("outfit", "")) == "original":
			valid = false
		if str(rolled.get("hair", "")) == "original":
			valid = false
		seen_outfits[str(rolled.get("outfit", ""))] = true
		if str(rolled.get("skin", "")) == "original":
			originals += 1
	_check(valid, "1,000 randomized looks are valid for their race")
	_check(contrast, "1,000 randomized looks pass the top/bottom contrast rule")
	_check(originals > 200 and originals < 800, "the colours keep their 'original' half the time (%d/1000)" % originals)
	_check(seen_outfits.size() >= 5, "the randomizer rolls the outfit too (%d outfits seen)" % seen_outfits.size())


func _stats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var same: bool = true
	var bases: Dictionary = {}
	for r: Variant in CharacterData.race_ids():
		bases[str(r)] = PlayerStats.compute({"race": str(r), "class": "warrior"}, {})["values"]
	for i: int in 1000:
		var r: String = str(CharacterData.race_ids()[i % CharacterData.race_ids().size()])
		var app: Dictionary = CharacterData.default_appearance(r, "male")
		var rolled: Dictionary = CharacterData.randomize(rng, app, r)
		var c: Dictionary = CharacterData.new_character(r, "male", "warrior", "Probe")
		c["appearance"] = rolled
		var values: Dictionary = PlayerStats.compute(c, {})["values"]
		if str(values) != str(bases[r]):
			same = false
	_check(same, "the look never changes the stats (1,000 looks)")


# The procedural fallback rig still draws the v3 layers: the v4 block is
# mapped onto them.
func _legacy_bridge() -> void:
	print("-- the v3 fallback rig")
	var app: Dictionary = CharacterData.default_appearance("dwarf", "female")
	var leg: Dictionary = CharacterData.legacy_appearance(app, "dwarf", "female")
	var ok: bool = true
	for f: String in ["body", "height", "head", "ears", "pattern", "eyes", "brows", "nose", "mouth",
			"top", "bottom", "footwear", "belt", "hands", "ink", "lip_color", "brow_color",
			"pattern_color", "facial_hair_color", "highlight"]:
		if str(leg.get(f, "")).is_empty():
			ok = false
			print("     missing ", f)
	_check(ok, "the v4 block maps onto the v3 rig fields")
	_check(str(leg.get("head", "")) == "dwarf_f_heavy_brow" and str(leg.get("skin", "")) == "skin_dwarf_granite"
		and str(leg.get("top", "")) == "padded_jacket", "the race's own head, skin and outfit are used")
	_check(str(leg.get("hair", "")) == "topknot" and str(leg.get("facial_hair", "")) == "none",
		"a v4 hair the v3 art has is kept, the beard falls back")
	var elf: Dictionary = CharacterData.legacy_appearance(CharacterData.default_appearance("elf", "male"), "elf", "male")
	_check(str(elf.get("hair", "")) == "windswept", "a v4 hair the v3 art does not have falls back")
	_check(str(elf.get("top", "")) == "robe_top", "the outfit maps onto the v3 top")
	# the rig draws with it
	var rig := CharacterRig.new()
	root.add_child(rig)
	rig.set_character(CharacterData.new_character("dwarf", "female", "warrior"))
	var want: Image = CharacterData.palette_image(leg)
	var pal_ok: bool = true
	for y: int in 22:
		for x: int in 8:
			if rig.palette.get_pixel(x, y) != want.get_pixel(x, y):
				pal_ok = false
	_check(pal_ok, "the rig's palette matches the mapped appearance")
	var head: Sprite2D = rig.layer_sprite("Head")
	_check(head != null and head.texture != null, "the rig's head layer has a texture")
	rig.queue_free()
