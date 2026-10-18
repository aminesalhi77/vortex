class_name CharacterData
extends RefCounted

# ============================================================
#	CharacterData — the character block, its rules and its palette (task 15a)
# ============================================================
# 15_character_creation.md §2 (options, palettes) and §4 (save format).
# Everything is static: the character is a plain Dictionary so it survives
# scene changes inside GameSession and goes straight into a save file.
#
#   new_character(race, gender, class_id, name) -> full block (§4.1)
#   normalize(d)        -> { ok, character, warnings, error }   (§4.2 rules)
#   to_json(c) / from_json(text)
#   allowed(field, race, gender) -> Array of ids this field accepts
#   switch_race(app, race) / switch_gender(app, gender)          (§3.4)
#   randomize(rng, app, race, locks, tab)                        (§3.5)
#   palette_image(app) -> Image 8x32 RGBA8                       (§2.2)
#   random_name(rng, race)
#
# Every id is a string. Indices are never stored, so reordering or adding an
# option never breaks a save.

const FORMAT := "vortex.character"
const VERSION := 1
const OPTIONS_PATH := "res://data/character_options.json"
const RACES_PATH := "res://data/races.json"
const CLASSES_PATH := "res://data/classes.json"
const PALETTES_PATH := "res://data/character_palettes.json"
const DEFAULT_NAME := "Wanderer"
const NAME_MAX := 20

const SLOT := {
	"fixed": 0, "skin": 1, "pattern_a": 2, "pattern_b": 3, "pattern_c": 4, "lips": 5, "hair": 6,
	"hair_highlight": 7, "brows": 8, "facial_hair": 9, "iris": 10, "sclera": 11, "hand": 12, "wrist": 13,
	"cloth_main": 14, "cloth_trim": 15, "cloth_bottom": 16, "leather": 17, "metal": 18, "ink": 19,
	"feature": 20, "glow": 21, "armor_helmet_main": 22, "armor_helmet_accent": 23, "armor_chest_main": 24,
	"armor_chest_accent": 25, "armor_legs_main": 26, "armor_legs_accent": 27, "armor_boots_main": 28,
	"armor_boots_accent": 29, "hair_back": 30,
}

# The appearance block, in save order (§4.1).
const FIELDS: Array[String] = ["gender", "body", "height", "skin", "pattern", "pattern_color", "head", "ears",
	"feature", "feature_color", "eyes", "eye_color", "brows", "brow_color", "nose", "mouth", "lip_color",
	"facial_hair", "facial_hair_color", "hair", "hair_color", "highlight", "highlight_color", "top", "top_color",
	"trim_color", "bottom", "bottom_color", "footwear", "leather", "neckwear", "belt", "metal", "hands", "scar",
	"marking", "ink", "accessory"]
const RACE_SPECIFIC: Array[String] = ["skin", "pattern", "pattern_color", "head", "ears", "feature", "feature_color"]

static var _options: Dictionary = {}
static var _races: Dictionary = {}
static var _classes: Dictionary = {}
static var _palettes: Dictionary = {}
static var _cats: Dictionary = {}          # category id -> category dict (types and colors)
static var _allowed_cache: Dictionary = {}
static var _name_re: RegEx = null


# ------------------------------------------------------------ data

static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[CharacterData] missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func ensure_loaded() -> void:
	if not _options.is_empty():
		return
	_options = _load_json(OPTIONS_PATH)
	_races = _load_json(RACES_PATH)
	_classes = _load_json(CLASSES_PATH)
	_palettes = _load_json(PALETTES_PATH)
	for c: Variant in _options.get("type_categories", []):
		_cats[(c as Dictionary)["id"]] = c
	for c: Variant in _options.get("color_categories", []):
		_cats[(c as Dictionary)["id"]] = c


static func reload() -> void:
	_options = {}
	_races = {}
	_classes = {}
	_palettes = {}
	_cats = {}
	_allowed_cache = {}
	ensure_loaded()


static func options() -> Dictionary:
	ensure_loaded()
	return _options


static func palettes() -> Dictionary:
	ensure_loaded()
	return _palettes


static func category(cat_id: String) -> Dictionary:
	ensure_loaded()
	return _cats.get(cat_id, {})


static func race_ids() -> Array:
	ensure_loaded()
	return (_races.get("order", []) as Array).duplicate()


static func race(race_id: String) -> Dictionary:
	ensure_loaded()
	return (_races.get("races", {}) as Dictionary).get(race_id, {})


static func class_ids() -> Array:
	ensure_loaded()
	return (_classes.get("order", []) as Array).duplicate()


static func class_info(class_id: String) -> Dictionary:
	ensure_loaded()
	return (_classes.get("classes", {}) as Dictionary).get(class_id, {})


static func genders() -> Array:
	ensure_loaded()
	return (_options.get("genders", ["male", "female"]) as Array).duplicate()


static func ramp(ramp_id: String) -> Array:
	ensure_loaded()
	return ((_palettes.get("ramps", {}) as Dictionary).get(ramp_id, []) as Array)


# Total height in art px for a race and height option (§1.5, max 71).
static func height_px(race_id: String, height: String) -> int:
	ensure_loaded()
	var avg: int = int(race(race_id).get("avg_height", 67))
	var d: int = int((_races.get("height_delta", {}) as Dictionary).get(height, 0))
	return mini(avg + d, int(_races.get("max_height", 71)))


# Rows the lower-body band gains (+) or loses (-) against the canonical 67 px art.
static func height_delta(race_id: String, height: String) -> int:
	ensure_loaded()
	return height_px(race_id, height) - int(_races.get("canonical_height", 67))


# ------------------------------------------------------------ allowed ids per field

static func field_category(field: String) -> String:
	ensure_loaded()
	return str((_options.get("fields", {}) as Dictionary).get(field, field))


static func _ids(list: Variant) -> Array:
	var out: Array = []
	for o: Variant in list:
		out.append(str((o as Dictionary)["id"]) if o is Dictionary else str(o))
	return out


# Every id the field accepts for this race and gender, in display order.
static func allowed(field: String, race_id: String, gender: String = "male") -> Array:
	ensure_loaded()
	var key: String = "%s/%s/%s" % [field, race_id, gender]
	if _allowed_cache.has(key):
		return _allowed_cache[key]
	var out: Array = []
	if field == "gender":
		out = genders()
	else:
		var c: Dictionary = category(field_category(field))
		if c.has("options"):
			out = _ids(c["options"])
		elif c.has("per_race_gender"):
			out = (((c["per_race_gender"] as Dictionary).get(race_id, {}) as Dictionary).get(gender, []) as Array).duplicate()
		elif c.has("per_race"):
			out = ((c["per_race"] as Dictionary).get(race_id, []) as Array).duplicate()
			if c.has("none"):
				out.push_front(str(c["none"]))
			if out.is_empty():
				out = ["none"]
		elif c.has("shared"):
			out = (c["shared"] as Array).duplicate()
			if c.has("race_only"):
				out += ((c["race_only"] as Dictionary).get(race_id, []) as Array)
	_allowed_cache[key] = out
	return out


static func is_race_specific(field: String) -> bool:
	return RACE_SPECIFIC.has(field)


# The default for one field: ★ from character_options, "race" = races.json defaults.
static func default_for(field: String, race_id: String, gender: String = "male") -> String:
	ensure_loaded()
	if field == "gender":
		return str(_options.get("default_gender", "male"))
	var rd: Dictionary = race(race_id).get("defaults", {})
	if field == "head":
		return str(rd.get("head_" + gender, ""))
	var c: Dictionary = category(field_category(field))
	var d: String = str(c.get("default", ""))
	if d == "race":
		return str(rd.get(field, ""))
	if d.is_empty():
		var a: Array = allowed(field, race_id, gender)
		return str(a[0]) if not a.is_empty() else "none"
	return d


static func default_appearance(race_id: String = "human", gender: String = "male") -> Dictionary:
	var app: Dictionary = {}
	for f: String in FIELDS:
		app[f] = default_for(f, race_id, gender) if f != "gender" else gender
	return app


# ------------------------------------------------------------ the character block

static func new_id() -> String:
	var b: PackedByteArray = Crypto.new().generate_random_bytes(4)
	return "c_" + b.hex_encode()


static func now_iso() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


static func new_character(race_id: String = "human", gender: String = "male", class_id: String = "warrior",
		char_name: String = DEFAULT_NAME) -> Dictionary:
	ensure_loaded()
	if race(race_id).is_empty():
		race_id = "human"
	if class_info(class_id).is_empty():
		class_id = str(_classes.get("default", "warrior"))
	var c: Dictionary = {
		"format": FORMAT, "version": VERSION, "id": new_id(), "name": clean_name(char_name),
		"created": now_iso(), "race": race_id, "class": class_id,
		"appearance": default_appearance(race_id, gender),
		"progress": {"level": 0, "xp": 0, "xp_overflow": 0, "talents": {}},
	}
	c["derived"] = derived(c)
	return c


# Display cache only: recomputed on load and every tick, never read for gameplay.
static func derived(c: Dictionary) -> Dictionary:
	var r: Dictionary = PlayerStats.compute(c, {})
	var d: Dictionary = {"version": 1}
	var vals: Dictionary = r["values"]
	for s: Variant in vals:
		d[s] = snappedf(float(vals[s]), 0.0001)
	d["flags"] = r["flags"]
	return d


# Applies every §4.2 rule. Never crashes on bad input: missing -> default,
# unknown -> race default + warning, foreign race id -> race default + warning,
# newer version -> refused.
static func normalize(d: Variant) -> Dictionary:
	ensure_loaded()
	var warnings: Array = []
	if not (d is Dictionary):
		return {"ok": false, "character": {}, "warnings": [], "error": "character block is not an object"}
	var src: Dictionary = d
	var ver: int = int(src.get("version", VERSION))
	if ver > VERSION:
		return {"ok": false, "character": {}, "warnings": [],
			"error": "This character was made by a newer version of Vortex (character version %d, this game reads up to %d)." % [ver, VERSION]}
	if src.has("format") and str(src["format"]) != FORMAT:
		warnings.append("unexpected format '%s'" % str(src["format"]))
	var c: Dictionary = {"format": FORMAT, "version": VERSION}
	var cid: String = str(src.get("id", ""))
	if not cid.begins_with("c_") or cid.length() != 10:
		if src.has("id"):
			warnings.append("bad id '%s' replaced" % cid)
		cid = new_id()
	c["id"] = cid
	c["name"] = clean_name(str(src.get("name", DEFAULT_NAME)))
	c["created"] = str(src.get("created", now_iso()))
	var race_id: String = str(src.get("race", "human"))
	# SB-01b: migrate old race ids from saved characters
	const RACE_RENAME := {"hollin": "dwarf", "vessari": "elf", "murrow": "orc", "cindrel": "demon", "hushed": "alien"}
	if RACE_RENAME.has(race_id):
		race_id = RACE_RENAME[race_id]
		# Also migrate appearance values that embed the old race id
		var app_in_raw: Dictionary = src.get("appearance", {}) if src.get("appearance", {}) is Dictionary else {}
		for key: Variant in app_in_raw.keys():
			var old_val: String = str(app_in_raw[key])
			var new_val: String = old_val
			for old_id: String in RACE_RENAME.keys():
				new_val = new_val.replace(old_id, RACE_RENAME[old_id])
			if new_val != old_val:
				app_in_raw[key] = new_val
	if race(race_id).is_empty():
		warnings.append("unknown race '%s' -> human" % race_id)
		race_id = "human"
	c["race"] = race_id
	var class_id: String = str(src.get("class", _classes.get("default", "warrior")))
	if class_info(class_id).is_empty():
		var low: String = class_id.to_lower()
		if not class_info(low).is_empty():
			class_id = low
		else:
			warnings.append("unknown class '%s' -> warrior" % class_id)
			class_id = str(_classes.get("default", "warrior"))
	c["class"] = class_id
	var app_in: Dictionary = src.get("appearance", {}) if src.get("appearance", {}) is Dictionary else {}
	var gender: String = str(app_in.get("gender", default_for("gender", race_id)))
	if not genders().has(gender):
		warnings.append("unknown gender '%s' -> male" % gender)
		gender = "male"
	var app: Dictionary = {}
	for f: String in FIELDS:
		if f == "gender":
			app[f] = gender
			continue
		var dflt: String = default_for(f, race_id, gender)
		if not app_in.has(f):
			app[f] = dflt
			continue
		var v: String = str(app_in[f])
		if allowed(f, race_id, gender).has(v):
			app[f] = v
		else:
			warnings.append("%s '%s' is not valid for %s %s -> '%s'" % [f, v, race_id, gender, dflt])
			app[f] = dflt
	c["appearance"] = app
	var p_in: Dictionary = src.get("progress", {}) if src.get("progress", {}) is Dictionary else {}
	c["progress"] = {"level": maxi(int(p_in.get("level", 0)), 0), "xp": maxi(int(p_in.get("xp", 0)), 0),
		"xp_overflow": maxi(int(p_in.get("xp_overflow", 0)), 0),
		"talents": p_in.get("talents", {}) if p_in.get("talents", {}) is Dictionary else {}}
	c["derived"] = derived(c)
	for w: Variant in warnings:
		push_warning("[CharacterData] " + str(w))
	return {"ok": true, "character": c, "warnings": warnings, "error": ""}


static func to_json(c: Dictionary) -> String:
	return JSON.stringify(c, "  ", false)


static func from_json(text: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(text) != OK:
		return {"ok": false, "character": {}, "warnings": [], "error": "not valid JSON (line %d: %s)" % [j.get_error_line(), j.get_error_message()]}
	return normalize(j.data)


# ------------------------------------------------------------ names

static func _name_regex() -> RegEx:
	if _name_re == null:
		_name_re = RegEx.new()
		_name_re.compile("^[\\p{L}\\p{N} '\\-]+$")
	return _name_re


static func is_valid_name(s: String) -> bool:
	var t: String = s.strip_edges()
	if t.is_empty() or t.length() > NAME_MAX:
		return false
	return _name_regex().search(t) != null


# Trims, drops characters outside letters/digits/space/'/-, collapses spaces,
# cuts to 20; empty -> "Wanderer".
static func clean_name(s: String) -> String:
	var out: String = ""
	var one: RegEx = RegEx.new()
	one.compile("^[\\p{L}\\p{N} '\\-]$")
	for i: int in s.length():
		var ch: String = s[i]
		if one.search(ch) != null:
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	out = out.strip_edges()
	if out.length() > NAME_MAX:
		out = out.substr(0, NAME_MAX).strip_edges()
	return out if not out.is_empty() else DEFAULT_NAME


static func random_name(rng: RandomNumberGenerator, race_id: String) -> String:
	var n: Dictionary = race(race_id).get("names", {})
	if str(n.get("style", "")) == "syllables":
		var a: Array = n.get("first", ["Wan"])
		var b: Array = n.get("second", ["derer"])
		var s: String = str(a[rng.randi() % a.size()]) + str(b[rng.randi() % b.size()])
		return clean_name(s.capitalize().replace(" ", ""))
	var l: Array = n.get("list", [DEFAULT_NAME])
	return clean_name(str(l[rng.randi() % l.size()]))


# ------------------------------------------------------------ race / gender switch (§3.4)

static func switch_race(app: Dictionary, new_race: String) -> Dictionary:
	var out: Dictionary = app.duplicate()
	var gender: String = str(app.get("gender", "male"))
	for f: String in FIELDS:
		if f == "gender":
			continue
		if is_race_specific(f):
			out[f] = default_for(f, new_race, gender)
		elif not allowed(f, new_race, gender).has(str(out.get(f, ""))):
			out[f] = default_for(f, new_race, gender)
	return out


# Keeps the head SHAPE: dwarf_m_crag -> dwarf_f_crag.
static func switch_gender(app: Dictionary, race_id: String, new_gender: String) -> Dictionary:
	var out: Dictionary = app.duplicate()
	out["gender"] = new_gender
	var head: String = str(app.get("head", ""))
	var swapped: String = head.replace("_m_", "_f_") if new_gender == "female" else head.replace("_f_", "_m_")
	out["head"] = swapped if allowed("head", race_id, new_gender).has(swapped) else default_for("head", race_id, new_gender)
	return out


# ------------------------------------------------------------ randomize (§3.5)

# Fields each tab owns (randomize per tab / lock per tab).
static func tab_fields(tab: String) -> Array:
	ensure_loaded()
	var out: Array = []
	for t: Variant in _options.get("tabs", []):
		if str((t as Dictionary)["id"]) != tab:
			continue
		for cat: Variant in (t as Dictionary)["categories"]:
			for f: String in FIELDS:
				if field_category(f) == str(cat):
					out.append(f)
	return out


static func _pick(rng: RandomNumberGenerator, a: Array) -> String:
	return str(a[rng.randi() % a.size()]) if not a.is_empty() else "none"


# Cloth ramps sorted by lightness of their middle shade (for the contrast rule).
static func ramp_lightness(ramp_id: String) -> float:
	var r: Array = ramp(ramp_id)
	if r.is_empty():
		return 0.5
	var c: Color = Color(str(r[r.size() / 2]))
	return (maxf(c.r, maxf(c.g, c.b)) + minf(c.r, minf(c.g, c.b))) * 0.5


static func ramp_hue(ramp_id: String) -> float:
	var r: Array = ramp(ramp_id)
	return Color(str(r[r.size() / 2])).h if not r.is_empty() else 0.0


# Returns a new appearance. `locks` = { field_or_tab: true }; locked fields keep
# their value. `tab` limits the roll to one tab ("" = everything).
# `race_id` is the race to roll for (the caller rolls race/gender itself so the
# race panel can be locked separately).
static func randomize(rng: RandomNumberGenerator, app: Dictionary, race_id: String, locks: Dictionary = {},
		tab: String = "") -> Dictionary:
	ensure_loaded()
	var rules: Dictionary = _options.get("randomize", {})
	var out: Dictionary = app.duplicate()
	var gender: String = str(app.get("gender", "male"))
	var fields: Array = FIELDS.duplicate() if tab.is_empty() else tab_fields(tab)
	var free: Dictionary = {}
	for f: Variant in fields:
		if f == "gender":
			continue
		var t: String = _tab_of(str(f))
		if bool(locks.get(f, false)) or bool(locks.get(t, false)):
			continue
		free[f] = true
	var wild: bool = rng.randf() < float(rules.get("wild", 0.04))
	for f: Variant in free:
		out[f] = _pick(rng, allowed(f, race_id, gender))
	# weighted rules
	if free.has("pattern"):
		out["pattern"] = _pick(rng, allowed("pattern", race_id, gender).slice(1)) if rng.randf() < float(rules.get("pattern", 0.55)) else "none"
	if free.has("hair_color"):
		var nat: Array = category("hair_color").get("shared", [])
		var race_only: Array = ((category("hair_color").get("race_only", {}) as Dictionary).get(race_id, []) as Array)
		if wild or rng.randf() >= float(rules.get("hair_color_natural", 0.8)):
			out["hair_color"] = _pick(rng, race_only if not race_only.is_empty() and rng.randf() < 0.6 else nat)
		else:
			out["hair_color"] = _pick(rng, nat if race_only.is_empty() or rng.randf() < 0.35 else race_only)
	if free.has("eye_color"):
		var race_eyes: Array = ((category("eye_color").get("race_only", {}) as Dictionary).get(race_id, []) as Array)
		if not race_eyes.is_empty() and rng.randf() < 0.7:
			out["eye_color"] = _pick(rng, race_eyes)
	if free.has("brow_color"):
		out["brow_color"] = "match_hair" if rng.randf() < 0.85 else _pick(rng, allowed("brow_color", race_id))
	if free.has("facial_hair_color"):
		out["facial_hair_color"] = "match_hair" if rng.randf() < 0.85 else _pick(rng, allowed("facial_hair_color", race_id))
	if free.has("facial_hair"):
		var p: float = float(rules.get("beard_male" if gender == "male" else "beard_female", 0.35))
		out["facial_hair"] = _pick(rng, allowed("facial_hair", race_id).slice(1)) if rng.randf() < p else "none"
	for k: String in ["scar", "marking", "accessory", "highlight"]:
		if free.has(k):
			out[k] = _pick(rng, allowed(k, race_id).slice(1)) if rng.randf() < float(rules.get(k, 0.2)) else "none"
	if free.has("lip_color"):
		out["lip_color"] = "lip_natural" if rng.randf() < 0.75 else _pick(rng, allowed("lip_color", race_id))
	if free.has("feature") and str(race_id) != "human":
		out["feature"] = _pick(rng, allowed("feature", race_id).slice(1)) if rng.randf() < 0.85 else "none"
	# clothes: one base hue -> complementary or analogous main/trim/bottom,
	# top and bottom lightness differ by >= 0.15
	var cloth_fields: Array = ["top_color", "trim_color", "bottom_color"]
	var any_cloth: bool = false
	for k: String in cloth_fields:
		any_cloth = any_cloth or free.has(k)
	if any_cloth:
		_scheme(rng, out, free, wild, float(rules.get("top_bottom_lightness_gap", 0.15)))
	return out


static func _tab_of(field: String) -> String:
	var cat: String = field_category(field)
	for t: Variant in _options.get("tabs", []):
		if ((t as Dictionary)["categories"] as Array).has(cat):
			return str((t as Dictionary)["id"])
	return ""


static func _hue_dist(a: float, b: float) -> float:
	var d: float = absf(a - b)
	return minf(d, 1.0 - d)


static func _scheme(rng: RandomNumberGenerator, out: Dictionary, free: Dictionary, wild: bool, gap: float) -> void:
	var cloth: Array = category("top_color").get("shared", [])
	var main: String = str(out["top_color"])
	if free.has("top_color"):
		main = _pick(rng, cloth)
	var h: float = ramp_hue(main)
	var complementary: bool = rng.randf() < 0.5
	var target: float = fmod(h + (0.5 if complementary else 0.08), 1.0)
	if free.has("trim_color"):
		var best: Array = cloth.duplicate()
		best.sort_custom(func(a: Variant, b: Variant) -> bool:
			return _hue_dist(ramp_hue(str(a)), fmod(h + 0.04, 1.0)) < _hue_dist(ramp_hue(str(b)), fmod(h + 0.04, 1.0)))
		out["trim_color"] = str(best[rng.randi() % 3]) if not wild else _pick(rng, cloth)
		if out["trim_color"] == main:
			out["trim_color"] = str(best[1])
	if free.has("bottom_color"):
		var ok: Array = []
		for c: Variant in cloth:
			if absf(ramp_lightness(str(c)) - ramp_lightness(main)) >= gap:
				ok.append(c)
		if ok.is_empty():
			ok = cloth
		if wild:
			out["bottom_color"] = _pick(rng, ok)
		else:
			ok.sort_custom(func(a: Variant, b: Variant) -> bool:
				return _hue_dist(ramp_hue(str(a)), target) < _hue_dist(ramp_hue(str(b)), target))
			out["bottom_color"] = str(ok[rng.randi() % mini(3, ok.size())])
	out["top_color"] = main


static func contrast_ok(app: Dictionary) -> bool:
	ensure_loaded()
	var gap: float = float((_options.get("randomize", {}) as Dictionary).get("top_bottom_lightness_gap", 0.15))
	return absf(ramp_lightness(str(app.get("top_color", ""))) - ramp_lightness(str(app.get("bottom_color", "")))) >= gap - 0.0001


# ------------------------------------------------------------ palette (§2.2)

static func _pick_shades(r: Array, picks: Array) -> Array:
	var out: Array = []
	for i: Variant in picks:
		out.append(r[clampi(int(i), 0, r.size() - 1)] if not r.is_empty() else "#ff00ff")
	return out


static func _derive(name: String) -> Dictionary:
	return ((_palettes.get("derive", {}) as Dictionary).get(name, {}) as Dictionary)


static func _hair_ramp_for(color_id: String, hair_id: String) -> Array:
	return ramp(hair_id if color_id == "match_hair" else color_id)


static func _lighten(hex_list: Array, amt: float) -> Array:
	var out: Array = []
	for h: Variant in hex_list:
		out.append("#" + Color(str(h)).lightened(amt).to_html(false))
	return out


# One row per slot, darkest shade in column 0. Unused columns repeat the last
# shade so a stray index can never show garbage.
static func palette_rows(app: Dictionary) -> Array:
	ensure_loaded()
	var rows: Array = []
	rows.resize(32)
	for i: int in 32:
		rows[i] = []
	var skin: Array = ramp(str(app.get("skin", "")))
	if skin.is_empty():
		skin = ramp("skin_human_tan")
	var hair: Array = ramp(str(app.get("hair_color", "hair_brown")))
	if hair.is_empty():
		hair = ramp("hair_brown")
	rows[SLOT.fixed] = ramp("fixed")
	rows[SLOT.skin] = skin
	# patterns: the selected one (by its position in the race list) gets the colour
	var race_id: String = str(app.get("skin", "skin_human_tan")).get_slice("_", 1)
	var pats: Array = (race(race_id).get("looks", {}) as Dictionary).get("patterns", [])
	var unsel: Array = _pick_shades(skin, _derive("pattern_unselected").get("pick", [2, 3, 4]))
	var pat_col: Array = ramp(str(app.get("pattern_color", "")))
	var sel: int = pats.find(str(app.get("pattern", "none")))
	for k: int in 3:
		rows[SLOT.pattern_a + k] = pat_col if k == sel and not pat_col.is_empty() else unsel
	var lip: String = str(app.get("lip_color", "lip_natural"))
	rows[SLOT.lips] = _pick_shades(skin, _derive("lips_natural").get("pick", [1, 2, 3])) if lip == "lip_natural" or ramp(lip).is_empty() else ramp(lip)
	rows[SLOT.hair] = hair
	# highlight: tips in columns 0-2, streak in 3-5; two-tone recolours hair_back
	var hl: String = str(app.get("highlight", "none"))
	var hl_ramp: Array = ramp(str(app.get("highlight_color", "hair_golden")))
	if hl_ramp.is_empty():
		hl_ramp = hair
	var hair_mid: Array = _pick_shades(hair, [2, 3, 4])
	var hl_mid: Array = _pick_shades(hl_ramp, [2, 3, 4])
	rows[SLOT.hair_highlight] = (hl_mid if hl == "tips" else hair_mid) + (hl_mid if hl == "streak" else hair_mid)
	rows[SLOT.hair_back] = hl_ramp if hl == "two_tone" else hair
	var hair_id: String = str(app.get("hair_color", "hair_brown"))
	rows[SLOT.brows] = _pick_shades(_hair_ramp_for(str(app.get("brow_color", "match_hair")), hair_id), _derive("brows").get("pick", [0, 1, 3]))
	rows[SLOT.facial_hair] = _pick_shades(_hair_ramp_for(str(app.get("facial_hair_color", "match_hair")), hair_id), _derive("facial_hair").get("pick", [0, 1, 3, 4]))
	var eye: String = str(app.get("eye_color", "eye_brown"))
	rows[SLOT.iris] = ramp(eye) if not ramp(eye).is_empty() else ramp("eye_brown")
	rows[SLOT.sclera] = ramp("sclera_void" if eye == "eye_alien_void" else "sclera_white")
	var leather: Array = ramp(str(app.get("leather", "leather_brown")))
	var metal: Array = ramp(str(app.get("metal", "metal_iron")))
	var hand_bare: Array = _pick_shades(skin, _derive("hand_bare").get("pick", [1, 2, 3, 4]))
	match str(app.get("hands", "bare")):
		"gloves":
			rows[SLOT.hand] = _pick_shades(leather, _derive("hand_gloves").get("pick", [0, 1, 3, 4]))
			rows[SLOT.wrist] = rows[SLOT.hand]
		"bracers":
			rows[SLOT.hand] = hand_bare
			rows[SLOT.wrist] = _pick_shades(leather, [0, 1, 3]) + _pick_shades(metal, [3])
		_:
			rows[SLOT.hand] = hand_bare
			rows[SLOT.wrist] = hand_bare
	var top: Array = ramp(str(app.get("top_color", "cloth_teal")))
	rows[SLOT.cloth_main] = top
	rows[SLOT.cloth_trim] = _pick_shades(ramp(str(app.get("trim_color", "cloth_bone"))), _derive("cloth_trim").get("pick", [1, 2, 4, 5]))
	rows[SLOT.cloth_bottom] = _pick_shades(ramp(str(app.get("bottom_color", "cloth_umber"))), _derive("cloth_bottom").get("pick", [0, 1, 2, 4, 5]))
	rows[SLOT.leather] = leather
	rows[SLOT.metal] = metal
	rows[SLOT.ink] = ramp(str(app.get("ink", "ink_soot")))
	var feat_col: Array = ramp(str(app.get("feature_color", "")))
	rows[SLOT.feature] = feat_col if not feat_col.is_empty() else _pick_shades(skin, [0, 1, 2, 3, 4])
	rows[SLOT.glow] = glow_ramp(app, skin, pat_col, feat_col)
	for i: int in range(22, 30):
		rows[i] = ["#808080"]
	rows[31] = ["#000000"]
	return rows


static func glow_ramp(app: Dictionary, skin: Array, pat_col: Array, feat_col: Array) -> Array:
	var d: Dictionary = _derive("glow")
	var glows: Array = category("pattern").get("glows", [])
	if glows.has(str(app.get("pattern", ""))) and not pat_col.is_empty():
		return _lighten(pat_col, float(d.get("lighten", 0.1)))
	if not feat_col.is_empty():
		return _pick_shades(feat_col, d.get("feature_pick", [2, 3, 4]))
	return _pick_shades(skin, [3, 4, 5])


static func palette_image(app: Dictionary) -> Image:
	var rows: Array = palette_rows(app)
	var img: Image = Image.create(8, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in 32:
		var r: Array = rows[y]
		if r.is_empty():
			continue
		for x: int in 8:
			img.set_pixel(x, y, Color(str(r[mini(x, r.size() - 1)])))
	return img


# Writes one armor ramp (6 hex) into a palette image (task 38 v2).
static func set_armor_row(img: Image, slot: int, hex_ramp: Array) -> void:
	if hex_ramp.is_empty():
		return
	for x: int in 8:
		img.set_pixel(x, slot, Color(str(hex_ramp[mini(x, hex_ramp.size() - 1)])))
