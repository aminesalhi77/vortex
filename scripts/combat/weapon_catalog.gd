class_name WeaponCatalog
extends RefCounted
## Turns every weapon into one attack description ("rig" + numbers + sprite sheets).
## Sources, first match wins:
##   1. weapons_catalog.json from task 10A (the 208 class weapons + their sheets)
##   2. ItemRegistry items with category "weapon" (the 72 basic tier weapons)
## Static and cached, like ItemRegistry.

## Where task 10A may have put the catalog. The first file that exists is used.
const CATALOG_PATHS := [
	"res://data/weapons_catalog.json",
	"res://data/weapons/weapons_catalog.json",
	"res://assets/weapons/weapons_catalog.json",
]
## Folders that relative sprite paths ("ember_cleaver/icon.png") are tried against,
## after the catalog's own folder.
const SHEET_ROOTS := ["res://assets/weapons/", "res://assets/weapons/sheets/", "res://data/weapons/"]

const RIGS := ["swing", "thrust", "shoot", "cast", "beam", "nova", "eruption", "summon", "whip"]
## Task 10A's catalog says how each weapon attacks in rig.kind (the Armory's 15
## kinds). They map onto the 9 rigs; this wins over the name words.
const KIND_RIGS := {
	"swing": "swing", "slam": "swing", "thrust": "thrust", "shoot": "shoot", "throw": "shoot",
	"cast": "cast", "meteor": "cast", "rain": "cast", "radial": "cast", "cloud": "cast",
	"beam": "beam", "nova": "nova", "erupt": "eruption", "eruption": "eruption",
	"summon": "summon", "sentry": "summon", "whip": "whip",
}
const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.55, 0.15), "frost": Color(0.55, 0.85, 1.0), "storm": Color(0.75, 0.8, 1.0),
	"void": Color(0.7, 0.3, 1.0), "nature": Color(0.45, 0.9, 0.35), "spore": Color(0.75, 0.9, 0.4),
	"crystal": Color(0.9, 0.55, 1.0), "honey": Color(1.0, 0.8, 0.25), "bone": Color(0.92, 0.88, 0.75),
	"light": Color(1.0, 0.95, 0.65), "blood": Color(0.9, 0.15, 0.2), "tide": Color(0.25, 0.7, 0.9),
}
const TIER_DAMAGE := [8, 11, 15, 20, 27, 35, 45, 58, 74, 92]
const CLASS_WORDS := {
	"melee": "warrior", "warrior": "warrior", "ranged": "ranger", "ranger": "ranger",
	"magic": "mage", "mage": "mage", "summon": "summoner", "summoner": "summoner",
}
const SPEED_WORDS := {
	"insanely fast": 0.12, "very fast": 0.2, "fast": 0.28, "average": 0.4, "normal": 0.4,
	"slow": 0.55, "very slow": 0.7, "extremely slow": 0.85,
}
## Field names understood in a catalog entry (first match wins). Searched in the
## entry itself and in its "stats", "attack", "sprites" and "animations" dicts.
const KEYS := {
	"id": ["id", "item_id", "key"],
	"name": ["name", "display_name", "title"],
	"class": ["class", "cls", "weapon_class", "damage_class"],
	"rig": ["rig", "attack_rig", "attack_type", "attack", "family", "kind", "type", "tool_kind"],
	"element": ["element", "elem"],
	"tier": ["tier", "level"],
	"damage": ["damage", "dmg", "base_damage"],
	"use_time": ["use_time", "use_seconds", "cooldown", "use"],
	"speed_mult": ["attack_speed", "speed_mult"],
	"reach": ["reach", "range"],
	"knockback": ["knockback", "kb"],
	"crit": ["crit", "crit_chance"],
	"mana": ["mana", "mana_cost"],
	"proj_speed": ["projectile_speed", "shot_speed", "proj_speed"],
	"sprites": ["sprites", "sheets", "animations"],
}

static var catalog_path_override: String = ""   # tests only
static var _loaded: bool = false
static var _catalog: Dictionary = {}
static var _basic: Dictionary = {}
static var _catalog_dir: String = ""


static func reset() -> void:
	_loaded = false
	_catalog.clear()
	_basic.clear()


static func catalog_path() -> String:
	if catalog_path_override != "":
		return catalog_path_override
	for p: String in CATALOG_PATHS:
		if FileAccess.file_exists(p):
			return p
	return ""


## The attack description for an item id, or {} if it isn't a weapon.
static func get_weapon(id: String) -> Dictionary:
	if id == "":
		return {}
	_ensure_loaded()
	if _catalog.has(id):
		return _catalog[id]
	if not _basic.has(id):
		_basic[id] = _basic_weapon(id)
	return _basic[id]


static func is_weapon(id: String) -> bool:
	return not get_weapon(id).is_empty()


static func count() -> int:
	_ensure_loaded()
	return _catalog.size()


static func ids() -> Array:
	_ensure_loaded()
	return _catalog.keys()


## First catalog weapon with this rig ("" if none). Used by tests and debug keys.
static func find(rig: String) -> String:
	_ensure_loaded()
	for id: Variant in _catalog:
		if String(_catalog[id]["rig"]) == rig:
			return String(id)
	return ""


# ---------------------------------------------------------------- loading

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var path: String = catalog_path()
	if path == "":
		push_warning("WeaponCatalog: no weapons_catalog.json found (task 10A); only basic weapons attack")
		return
	_catalog_dir = path.get_base_dir()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var list: Array = []
	if parsed is Array:
		list = parsed
	elif parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("weapons") and d["weapons"] is Array:
			list = d["weapons"]
		else:
			for k: Variant in d.keys():
				if d[k] is Array:
					list.append_array(d[k])
				elif d[k] is Dictionary:
					var e: Dictionary = d[k]
					if not e.has("id"):
						e["id"] = String(k)
					list.append(e)
	for e: Variant in list:
		if e is Dictionary:
			var w := normalize(e)
			if String(w["id"]) != "":
				_catalog[w["id"]] = w


## The 72 basic weapons from items.json / items_catalog.json (copper sword, etc.).
static func _basic_weapon(id: String) -> Dictionary:
	var def: ItemDef = ItemRegistry.get_item(id)
	if def == null or def.category != "weapon":
		return {}
	var e: Dictionary = def.raw.duplicate()
	e["id"] = id
	e["name"] = def.item_name
	e["tier"] = maxi(def.tier, 1)
	if def.damage > 0:
		e["damage"] = def.damage
	if not e.has("tool_kind") and def.tool_kind != "":
		e["tool_kind"] = def.tool_kind
	return normalize(e)


# ---------------------------------------------------------------- normalize

static func _sources(e: Dictionary) -> Array:
	var out: Array = [e]
	for k: String in ["stats", "attack", "sprites", "animations"]:
		var v: Variant = e.get(k, null)
		if v is Dictionary:
			out.append(v)
	return out


static func _pick(e: Dictionary, field: String, default: Variant) -> Variant:
	for src: Variant in _sources(e):
		var sd: Dictionary = src
		for k: String in KEYS[field]:
			if not sd.has(k):
				continue
			var v: Variant = sd[k]
			if v == null:
				continue
			if v is Dictionary and field != "sprites":
				continue
			return v
	return default


static func normalize(e: Dictionary) -> Dictionary:
	var id: String = str(_pick(e, "id", ""))
	var nm: String = str(_pick(e, "name", id))
	var rig_v: Variant = _pick(e, "rig", "")
	var rig_text: String = str(rig_v).to_lower() if rig_v is String else ""
	var cls_raw: String = str(_pick(e, "class", "")).to_lower()
	var cls: String = str(CLASS_WORDS.get(cls_raw, cls_raw))
	var w := classify(" %s %s %s %s " % [rig_text, cls, nm, id.replace("_", " ")])
	if rig_text in RIGS and String(w["rig"]) != rig_text:
		_force_rig(w, rig_text)
	# The catalog's rig.kind beats a misleading name ("Shard Sword" is a sword,
	# "Hollow Orb" is a nova): classify again from the kind + family words only.
	var kind: String = _rig_kind(e)
	var want: String = str(KIND_RIGS.get(kind, ""))
	if want != "" and String(w["rig"]) != want:
		var reach_was: float = float(w["reach"])
		w = classify(" %s %s %s " % [kind, cls, rig_text])
		if String(w["rig"]) != want:
			_force_rig(w, want)
			if want == "swing":
				w["reach"] = maxf(float(w["reach"]), reach_was)   # polearms keep their length
	if cls != "":
		w["class"] = cls
	var elem: String = str(_pick(e, "element", "")).to_lower()
	var tier: int = maxi(int(_pick(e, "tier", 1)), 1)
	w["id"] = id
	w["name"] = nm
	w["element"] = elem
	w["tier"] = tier
	w["color"] = ELEMENT_COLORS.get(elem, Color(1.0, 0.92, 0.75))
	var base_dmg: float = float(_pick(e, "damage", TIER_DAMAGE[clampi(tier - 1, 0, TIER_DAMAGE.size() - 1)]))
	w["damage"] = maxi(1, roundi(base_dmg * float(w["dmg_mult"])))
	var ut: Variant = _pick(e, "use_time", null)
	if ut != null:
		w["use_time"] = seconds(ut)
	else:
		var mult: float = float(_pick(e, "speed_mult", 1.0))
		if mult > 0.05:
			w["use_time"] = clampf(float(w["use_time"]) / mult, 0.06, 2.0)
	var reach: float = float(_pick(e, "reach", 0.0))
	if reach > 0.0:
		w["reach"] = reach * float(Constants.TILE_W) if reach <= 12.0 else reach   # tiles or pixels
	var kb: float = float(_pick(e, "knockback", w["knockback"]))
	w["knockback"] = kb * 40.0 if kb <= 25.0 else kb
	var crit: float = float(_pick(e, "crit", 4.0))
	w["crit"] = crit / 100.0 if crit > 1.0 else crit
	w["mana"] = int(_pick(e, "mana", w["mana"]))
	var ps: float = float(_pick(e, "proj_speed", w["proj_speed"]))
	w["proj_speed"] = ps * 40.0 if ps < 40.0 else ps
	w["sheets"] = _sheets(_pick(e, "sprites", {}))
	w["projectile"] = w["sheets"].get("projectile", {})
	w["minion"] = w["sheets"].get("minion", {})
	# Censers: the lingering cloud IS the slow projectile. Drawn at its own size,
	# never rotated (a cloud fired to the left must not hang upside down).
	if (w["projectile"] as Dictionary).is_empty() and w["sheets"].has("cloud_fx"):
		w["projectile"] = w["sheets"]["cloud_fx"]
		w["size"] = 1.0
		w["upright"] = true
	return w


## rig.kind from a catalog entry ("" when the entry has none).
static func _rig_kind(e: Dictionary) -> String:
	var r: Variant = e.get("rig", null)
	if r is Dictionary:
		return str((r as Dictionary).get("kind", (r as Dictionary).get("type", ""))).to_lower()
	return ""


## Fills the numbers a rig needs when the words didn't pick that rig.
static func _force_rig(w: Dictionary, rig: String) -> void:
	var defaults := {
		"swing": {"use_time": 0.35, "reach": 30.0},
		"thrust": {"use_time": 0.3, "reach": 40.0},
		"shoot": {"class": "ranger", "use_time": 0.4, "proj_speed": 480.0},
		"cast": {"class": "mage", "use_time": 0.42, "mana": 8, "proj_speed": 380.0},
		"beam": {"class": "mage", "use_time": 0.12, "mana": 2, "dmg_mult": 0.3},
		"nova": {"class": "mage", "use_time": 0.6, "mana": 12, "aoe": 72.0},
		"eruption": {"class": "mage", "use_time": 0.6, "mana": 12, "aoe": 36.0},
		"summon": {"class": "summoner", "use_time": 0.5, "mana": 10},
		"whip": {"class": "summoner", "use_time": 0.42, "reach": 88.0},
	}
	w["rig"] = rig
	w.merge(defaults.get(rig, {}), true)


static func seconds(v: Variant) -> float:
	if v is String:
		var s: String = str(v).to_lower()
		if SPEED_WORDS.has(s):
			return float(SPEED_WORDS[s])
		v = s.to_float()
	var f: float = float(v)
	if f > 3.0:
		f /= 60.0   # given in frames, Terraria style
	return clampf(f, 0.06, 2.0) if f > 0.0 else 0.4


## Every sprite entry -> {path, frames, fps, loop, w, h}. Keys are kept as named
## in the catalog (icon, projectile, minion, swing_fx, hit_fx, whip_tip, ...).
static func _sheets(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (v is Dictionary):
		return out
	var d: Dictionary = v
	for k: Variant in d.keys():
		var s := _sheet(d[k])
		if not s.is_empty():
			out[String(k)] = s
	return out


static func _sheet(v: Variant) -> Dictionary:
	var path: String = ""
	var frames: int = 0
	var fps: float = 12.0
	var loop: bool = false
	var fw: int = 0
	var fh: int = 0
	if v is String:
		path = v
	elif v is Dictionary:
		var d: Dictionary = v
		path = str(d.get("path", d.get("sheet", d.get("file", ""))))
		frames = int(d.get("frames", d.get("frame_count", 0)))
		fps = float(d.get("fps", 12.0))
		loop = bool(d.get("loop", false))
		fw = int(d.get("w", d.get("frame_w", 0)))
		fh = int(d.get("h", d.get("frame_h", 0)))
	if path == "":
		return {}
	return {"path": resolve_path(path), "frames": frames, "fps": fps, "loop": loop, "w": fw, "h": fh}


static func resolve_path(path: String) -> String:
	if path.begins_with("res://"):
		return path
	var roots: Array = []
	if _catalog_dir != "":
		roots.append(_catalog_dir)
	roots.append_array(SHEET_ROOTS)
	for r: Variant in roots:
		var p: String = String(r).path_join(path)
		if ResourceLoader.exists(p):
			return p
	return String(SHEET_ROOTS[0]).path_join(path)


static func _any(t: String, words: Array) -> bool:
	for wd: Variant in words:
		if t.contains(String(wd)):
			return true
	return false


## Turns words in the rig / class / name / id into attack parameters.
## Every weapon family's feel (speed, reach, spread, mana) is tuned here.
static func classify(text: String) -> Dictionary:
	var t: String = text.to_lower()
	var w := {
		"rig": "swing", "class": "warrior", "use_time": 0.35, "reach": 30.0, "knockback": 5.0,
		"count": 1, "spread": 0.0, "burst": 1, "pierce": 1, "gravity": 0.0, "homing": 0.0,
		"explode": 0.0, "returns": false, "from_sky": false, "crescent": false, "shockwave": false,
		"mana": 0, "proj_speed": 400.0, "lifetime": 1.4, "radius": 4.0, "size": 1.0,
		"dmg_mult": 1.0, "aoe": 70.0, "minion_mode": "dash", "hits_tiles": true,
		"hold": "diag",
	}
	# summoner
	if _any(t, ["whip", "lash"]):
		w.merge({"rig": "whip", "class": "summoner", "reach": 88.0, "use_time": 0.42, "knockback": 2.0}, true)
	elif _any(t, ["summon", "minion", "lantern", "hive staff", "sporeling"]):
		var shoots: bool = _any(t, ["turret", "spore", "hornet", "hive", " imp", " eye", "skull", "wisp", "lantern"])
		w.merge({"rig": "summon", "class": "summoner", "use_time": 0.5, "mana": 10, "minion_mode": "shoot" if shoots else "dash"}, true)
	# mage specials
	elif _any(t, ["beam", " ray", "tome", "channel"]):
		w.merge({"rig": "beam", "class": "mage", "use_time": 0.12, "mana": 2, "dmg_mult": 0.3, "knockback": 1.0, "hold": "book"}, true)
	elif _any(t, ["nova"]):
		w.merge({"rig": "nova", "class": "mage", "use_time": 0.6, "mana": 12, "aoe": 72.0, "knockback": 7.0}, true)
	elif _any(t, [" meteor "]):
		w.merge({"rig": "cast", "class": "mage", "from_sky": true, "use_time": 0.55, "mana": 12, "proj_speed": 520.0, "explode": 30.0, "size": 1.6, "radius": 6.0}, true)
	elif _any(t, [" rain", "grimoire"]):
		w.merge({"rig": "cast", "class": "mage", "from_sky": true, "count": 4, "use_time": 0.5, "mana": 10, "proj_speed": 600.0, "pierce": 2, "dmg_mult": 0.45}, true)
	elif _any(t, ["rune", "tablet", "eruption"]):
		w.merge({"rig": "eruption", "class": "mage", "use_time": 0.6, "mana": 12, "aoe": 36.0, "knockback": 8.0}, true)
	# ranger
	elif _any(t, ["shotgun", "blunderbuss"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.6, "count": 5, "spread": 0.35, "proj_speed": 560.0, "dmg_mult": 0.55, "lifetime": 0.5, "hold": "gun"}, true)
	elif _any(t, ["minigun", "gatling"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.08, "proj_speed": 640.0, "dmg_mult": 0.5, "knockback": 1.0, "hold": "gun"}, true)
	elif _any(t, ["repeater"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.5, "burst": 3, "proj_speed": 560.0, "gravity": 60.0, "dmg_mult": 0.7, "hold": "gun"}, true)
	elif _any(t, ["launcher", "rocket", "bazooka"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.75, "proj_speed": 300.0, "explode": 42.0, "size": 1.4, "knockback": 8.0, "hold": "gun"}, true)
	elif _any(t, ["rifle", "sniper", "musket"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.6, "proj_speed": 900.0, "pierce": 2, "knockback": 6.0, "hold": "gun"}, true)
	elif _any(t, ["pistol", "revolver", "flintlock", " gun"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.32, "proj_speed": 680.0, "hold": "gun"}, true)
	elif _any(t, ["crossbow"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.5, "proj_speed": 580.0, "gravity": 120.0, "pierce": 2, "hold": "gun"}, true)
	elif _any(t, ["bow"]):
		var long_bow: bool = t.contains("long")
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.5 if long_bow else 0.38, "proj_speed": 540.0 if long_bow else 460.0, "gravity": 220.0, "hold": "bow"}, true)
	elif _any(t, ["throwing", "thrown", "knife", "knives", "shuriken", "kunai", "javelin"]):
		w.merge({"rig": "shoot", "class": "ranger", "use_time": 0.24, "proj_speed": 440.0, "gravity": 260.0, "lifetime": 1.0}, true)
	elif _any(t, ["chakram", "boomerang"]):
		w.merge({"rig": "shoot", "class": "warrior", "use_time": 0.5, "proj_speed": 380.0, "returns": true, "pierce": 99, "lifetime": 0.7, "size": 1.2}, true)
	# mage projectiles
	elif _any(t, ["scepter", "sceptre", " orb"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.7, "mana": 14, "proj_speed": 170.0, "size": 1.8, "radius": 7.0, "pierce": 4, "lifetime": 2.2}, true)
	elif _any(t, ["shard", " rod"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.45, "mana": 8, "count": 3, "spread": 0.5, "homing": 4.5, "proj_speed": 300.0, "dmg_mult": 0.5}, true)
	elif _any(t, ["trident"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.45, "mana": 9, "count": 3, "spread": 0.22, "proj_speed": 460.0, "dmg_mult": 0.6}, true)
	elif _any(t, ["horn", "sonic"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.5, "mana": 8, "proj_speed": 360.0, "pierce": 6, "size": 1.5, "radius": 6.0, "lifetime": 0.7, "hits_tiles": false}, true)
	elif _any(t, ["censer", "cloud", "miasma"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.8, "mana": 10, "proj_speed": 70.0, "pierce": 99, "radius": 11.0, "size": 2.2, "lifetime": 2.5, "dmg_mult": 0.4}, true)
	elif _any(t, ["scroll"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.6, "mana": 12, "count": 8, "spread": TAU, "proj_speed": 300.0, "lifetime": 0.6, "dmg_mult": 0.5}, true)
	elif _any(t, ["wand"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.25, "mana": 5, "proj_speed": 440.0, "dmg_mult": 0.8}, true)
	elif _any(t, ["staff", "fireball", "bolt", "spell", "mage"]):
		w.merge({"rig": "cast", "class": "mage", "use_time": 0.42, "mana": 8, "proj_speed": 380.0, "explode": 16.0}, true)
	# warrior
	elif _any(t, ["rapier", "estoc"]):
		w.merge({"rig": "thrust", "use_time": 0.2, "reach": 38.0, "knockback": 2.0}, true)
	elif _any(t, ["spear", "lance", "pike", "halberd", "glaive"]):
		w.merge({"rig": "thrust", "use_time": 0.42, "reach": 50.0, "knockback": 5.0}, true)
	elif _any(t, ["dagger", "dirk", "stiletto"]):
		w.merge({"rig": "thrust", "use_time": 0.15, "reach": 24.0, "knockback": 1.5}, true)
	elif _any(t, ["scythe", "reaper", "sickle"]):
		w.merge({"use_time": 0.5, "reach": 36.0, "crescent": true, "knockback": 5.0}, true)
	elif _any(t, ["hammer", "maul", "breaker"]):
		w.merge({"use_time": 0.65, "reach": 32.0, "shockwave": true, "knockback": 9.0}, true)
	elif _any(t, ["mace", "flail", "club"]):
		w.merge({"use_time": 0.55, "reach": 30.0, "knockback": 8.0}, true)
	elif _any(t, ["cleaver", "axe"]):
		w.merge({"use_time": 0.48, "reach": 30.0, "knockback": 6.5}, true)
	elif _any(t, ["katana", "blade"]):
		w.merge({"use_time": 0.24, "reach": 32.0, "knockback": 3.0}, true)
	return w
