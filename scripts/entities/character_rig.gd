class_name CharacterRig
extends Node2D

# ============================================================
#	CharacterRig — the layered player (task 15b)
# ============================================================
# 15_character_creation.md §2.3 (layers), §6 (rendering), §7 (animation).
#
# One Sprite2D per layer, back to front (doc §2.3, 24 layers; "Marks" is two
# nodes and "Eyes, Brows, Nose, Mouth" four, so there are 28 nodes):
#   HairBack RaceBack ArmBack SleeveBack BodyLower FootwearUnder Bottom
#   FootwearOver BodyUpper Top Belt Neckwear Head Ears Scar Marking Eyes Brows
#   Nose Mouth FacialHair HairFront RaceFeature HeadAccessory HeldSlot ArmFront
#   SleeveFront Glow
# plus 6 armor nodes (palette slots 22-29, armor pack v2):
#   ArmorArmBack ArmorLegs ArmorBoots ArmorChest ArmorHelmet ArmorArmFront
#
# Every texture is an index map (charsmith); one ShaderMaterial carries the
# 8x32 palette, so a colour change is one texture upload (doc §3.4).
#
# Frames: lower layers show the lower frame (locomotion); upper layers show the
# upper frame (locomotion, or an action pose while a tool/weapon is used) and are
# offset by the lower frame's hip anchor + the height delta. Head-space parts
# hang on the upper frame's head anchor (quarter-turned on die/dodge frames).
#
# Rig-local units are ART pixels with the origin at the feet (bottom centre).
# The player scales the rig by 2/3 (48x72 art -> 32x48 world px, doc D1).

signal anim_changed(lower: String, upper: String)

const RIG_PATH := "res://data/character_rig.json"
const ANCHORS_PATH := "res://data/character_rig_anchors.json"
const ART_DIR := "res://assets/sprites/character/"
const HD_ART_DIR := "res://assets/sprites/character/armor_hd/"
const SHADER_PATH := "res://assets/shaders/character_layer.gdshader"
const FRAME := Vector2i(48, 72)
const STRIDE := Vector2i(50, 74)
const ORIGIN := Vector2i(24, 72)
const MARGIN := 8
const PALETTE_SLOTS := 32

# node -> doc layer number (§2.3) and kind
const LAYERS: Array[String] = ["HairBack", "RaceBack", "ArmBack", "SleeveBack", "ArmorArmBack", "BodyLower",
	"FootwearUnder", "Bottom", "ArmorLegs", "FootwearOver", "ArmorBoots", "BodyUpper", "Top", "ArmorChest", "Belt",
	"Neckwear", "Head", "Ears", "Scar", "Marking", "Eyes", "Brows", "Nose", "Mouth", "FacialHair", "HairFront",
	"ArmorHelmet", "RaceFeature", "HeadAccessory", "HeldSlot", "ArmFront", "SleeveFront", "ArmorArmFront", "Glow"]
const DOC_LAYER := {"HairBack": 1, "RaceBack": 2, "ArmBack": 3, "SleeveBack": 4, "BodyLower": 5,
	"FootwearUnder": 6, "Bottom": 7, "FootwearOver": 8, "BodyUpper": 9, "Top": 10, "Belt": 11, "Neckwear": 12,
	"Head": 13, "Ears": 14, "Scar": 15, "Marking": 15, "Eyes": 16, "Brows": 16, "Nose": 16, "Mouth": 16,
	"FacialHair": 17, "HairFront": 18, "RaceFeature": 19, "HeadAccessory": 20, "HeldSlot": 21, "ArmFront": 22,
	"SleeveFront": 23, "Glow": 24}
const KIND := {"HairBack": "hair", "RaceBack": "head", "ArmBack": "upper", "SleeveBack": "upper",
	"ArmorArmBack": "upper", "BodyLower": "lower", "FootwearUnder": "lower", "Bottom": "lower", "ArmorLegs": "lower",
	"FootwearOver": "lower", "ArmorBoots": "lower", "BodyUpper": "upper", "Top": "upper", "ArmorChest": "upper",
	"Belt": "hip", "Neckwear": "neck", "Head": "head", "Ears": "head", "Scar": "head", "Marking": "head",
	"Eyes": "head", "Brows": "head", "Nose": "head", "Mouth": "head", "FacialHair": "head", "HairFront": "hair",
	"ArmorHelmet": "hair", "RaceFeature": "head", "HeadAccessory": "head", "ArmFront": "upper",
	"SleeveFront": "upper", "ArmorArmFront": "upper"}
# Glow copies (doc §2.3 row 24): RaceBack, ArmBack, BodyLower, BodyUpper, Head, RaceFeature, ArmFront
const GLOW_OF: Array[String] = ["RaceBack", "ArmBack", "BodyLower", "BodyUpper", "Head", "RaceFeature", "ArmFront"]
const ARMOR_NODES := {"helmet": ["ArmorHelmet"], "chest": ["ArmorChest", "ArmorArmFront", "ArmorArmBack"],
	"legs": ["ArmorLegs"], "boots": ["ArmorBoots"]}
const ARMOR_SLOTS := {"helmet": [22, 23], "chest": [24, 25], "legs": [26, 27], "boots": [28, 29]}
const LOWER_LAYERS: Array[String] = ["BodyLower", "FootwearUnder", "Bottom", "ArmorLegs", "FootwearOver", "ArmorBoots"]
const ARM_LAYERS: Array[String] = ["ArmBack", "SleeveBack", "ArmorArmBack", "ArmFront", "SleeveFront", "ArmorArmFront"]
# HD armor pack: full-frame single-frame sprites that bypass the palette shader.
const HD_HEAD_SUFFIXES := ["_helm", "_helmet", "_hood", "_cowl"]
const HD_BODY_SUFFIXES := ["_chestplate", "_plate", "_robe", "_jerkin", "_vestment", "_coat", "_shell"]
const HD_LEGS_SUFFIXES := ["_leggings", "_greaves", "_breeches"]
const HD_FEET_SUFFIXES := ["_boots", "_treads", "_slippers", "_sandals"]
const HD_ARM_BACK_SUFFIX := "_arm_back"
const HD_ARM_FRONT_SUFFIX := "_arm_front"

static var _rig: Dictionary = {}
static var _anchors: Dictionary = {}
static var _anim_index: Dictionary = {}
static var _tex_cache: Dictionary = {}       # path -> Texture2D (or null)
static var _img_cache: Dictionary = {}       # path -> Image
static var _band_cache: Dictionary = {}      # "path|delta" -> ImageTexture
# Tiers that have art (Route C: all three). Fallbacks resolve anything else (doc §7.1).
static var available_tiers: Array = [1, 2, 3]

var race_id: String = "human"
var app: Dictionary = {}
var class_id: String = "warrior"
var fit: String = "male_average"
var height_delta: int = 0
var posture: Dictionary = {}
var facing_right: bool = true
var sharp: bool = true

var lower_anim: String = "idle"
var lower_i: int = 0
var upper_anim: String = "idle"
var upper_i: int = 0
var eye_state: String = ""         # "" = the frame's own state (blink/hurt override from outside)
var mouth_state: String = ""
var hair_sway: String = ""
var posture_phase: float = 0.0     # seconds, drives the Hushed drift

var held_slot: Node2D
var material_main: ShaderMaterial
var material_glow: ShaderMaterial
var palette: Image
var palette_tex: ImageTexture

var _sprites: Dictionary = {}       # layer -> Sprite2D
var _hd_sprites: Dictionary = {}    # hd node name -> Sprite2D (full-frame, shader bypass)
var _glow: Dictionary = {}          # layer -> Sprite2D (inside the Glow node)
var _keys: Dictionary = {}          # layer -> art key ("" = hidden)
var _armor: Dictionary = {}         # piece -> {key, main, accent, hair_mode}
var _feature_anchor: String = "head"
var _glow_extra: int = -1
var _off: Vector2i = Vector2i.ZERO  # current upper offset
var _hip: Vector2i = Vector2i.ZERO


# ------------------------------------------------------------ static data

static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return p if p is Dictionary else {}


static func ensure_loaded() -> void:
	if not _rig.is_empty():
		return
	_rig = _load_json(RIG_PATH)
	_anchors = _load_json(ANCHORS_PATH)
	_anim_index = {}
	for a: Variant in _rig.get("anims", []):
		_anim_index[str((a as Dictionary)["name"])] = a


static func rig_data() -> Dictionary:
	ensure_loaded()
	return _rig


static func anim_info(anim: String) -> Dictionary:
	ensure_loaded()
	return _anim_index.get(anim, {})


static func anim_names() -> Array:
	ensure_loaded()
	return _anim_index.keys()


static func has_art() -> bool:
	ensure_loaded()
	return not _rig.is_empty() and ResourceLoader.exists(ART_DIR + "body/human_male_average_lower.png")


# Fallback chain (doc §7.1): an anim whose tier has no art, or that has no
# lower strip when one is needed, resolves to its fallback.
static func resolve_anim(anim: String, need_lower: bool = false) -> String:
	ensure_loaded()
	var seen: Dictionary = {}
	var a: String = anim
	while not seen.has(a):
		seen[a] = true
		var info: Dictionary = _anim_index.get(a, {})
		if info.is_empty():
			return "idle"
		var ok: bool = available_tiers.has(int(info.get("tier", 1)))
		if need_lower and not info.has("start_lower"):
			ok = false
		if ok:
			return a
		a = str(info.get("fallback", "idle"))
	return "idle"


static func frame_count(anim: String) -> int:
	return int(anim_info(anim).get("frames", 1))


static func anchors_for(fit_id: String, kind: String, anim: String, i: int) -> Dictionary:
	ensure_loaded()
	var info: Dictionary = anim_info(anim)
	var start: int = int(info.get("start_" + kind, -1))
	var fits: Dictionary = _anchors.get("fits", {})
	var f: Dictionary = fits.get(fit_id, fits.get("male_average", {}))
	var list: Array = f.get(kind, [])
	var n: int = start + clampi(i, 0, int(info.get("frames", 1)) - 1)
	if start < 0 or n >= list.size():
		return {}
	return list[n]


# Source row of output row y for a lower frame stretched by `delta` rows
# (doc §2.3 height; the same integer maths as charsmith band_rows()).
static func band_source_row(y: int, delta: int) -> int:
	var band: Array = rig_data().get("band", [49, 63])
	var b0: int = int(band[0])
	var b1: int = int(band[1])
	var n: int = b1 - b0
	if delta == 0 or y >= b1:
		return y
	if y >= b0 - delta:
		return b0 + ((y - (b0 - delta)) * n) / (n + delta)
	var s: int = y + delta
	return s if s >= 0 and s < FRAME.y else -1


static func texture_for(key: String) -> Texture2D:
	if key.is_empty():
		return null
	var path: String = ART_DIR + key + ".png"
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[path] = t
	return t


static func image_for(key: String) -> Image:
	if key.is_empty():
		return null
	var path: String = ART_DIR + key + ".png"
	if _img_cache.has(path):
		return _img_cache[path]
	var img: Image = null
	var t: Texture2D = texture_for(key)
	if t != null:
		img = t.get_image()
		if img != null and img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	_img_cache[path] = img
	return img


# A lower strip with every "band" frame stretched by delta rows. Cached.
static func band_texture(key: String, delta: int) -> Texture2D:
	if delta == 0:
		return texture_for(key)
	var ck: String = "%s|%d" % [key, delta]
	if _band_cache.has(ck):
		return _band_cache[ck]
	var src: Image = image_for(key)
	if src == null:
		return null
	var out: Image = band_image(src, delta)
	var tex: ImageTexture = ImageTexture.create_from_image(out)
	_band_cache[ck] = tex
	return tex


static func band_image(src: Image, delta: int) -> Image:
	var out: Image = src.duplicate()
	var rows: PackedInt32Array = PackedInt32Array()
	for y: int in FRAME.y:
		rows.append(band_source_row(y, delta))
	for a: Variant in rig_data().get("anims", []):
		var info: Dictionary = a
		if not info.has("start_lower") or str(info.get("height", "band")) != "band":
			continue
		for i: int in int(info["frames"]):
			var k: int = int(info["start_lower"]) + i
			var x0: int = k * STRIDE.x + 1
			out.fill_rect(Rect2i(x0, 1, FRAME.x, FRAME.y), Color(0, 0, 0, 0))
			for y: int in FRAME.y:
				var s: int = rows[y]
				if s >= 0:
					out.blit_rect(src, Rect2i(x0, 1 + s, FRAME.x, 1), Vector2i(x0, 1 + y))
	return out


# ------------------------------------------------------------ build

func _init() -> void:
	name = "CharacterRig"
	ensure_loaded()
	var shader: Shader = load(SHADER_PATH) as Shader
	material_main = ShaderMaterial.new()
	material_main.shader = shader
	material_glow = ShaderMaterial.new()
	material_glow.shader = shader
	material_glow.set_shader_parameter("glow_only", true)
	palette = Image.create(8, PALETTE_SLOTS, false, Image.FORMAT_RGBA8)
	palette_tex = ImageTexture.create_from_image(palette)
	material_main.set_shader_parameter("palette", palette_tex)
	material_glow.set_shader_parameter("palette", palette_tex)
	for layer: String in LAYERS:
		if layer == "HeldSlot":
			held_slot = Node2D.new()
			held_slot.name = "HeldSlot"
			add_child(held_slot)
			continue
		if layer == "Glow":
			var g := Node2D.new()
			g.name = "Glow"
			add_child(g)
			for src: String in GLOW_OF:
				var gs := _make_sprite("Glow_" + src, material_glow)
				g.add_child(gs)
				_glow[src] = gs
			continue
		var s := _make_sprite(layer, material_main)
		add_child(s)
		_sprites[layer] = s

	# HD armor pack sprites: full-frame single-frame art, each on its own
	# ShaderMaterial bypass (material = null). Z-order back -> front:
	# arm_back(-2) < torso(-1) < legs(0) < boots(1) < head(2) < arm_front(3).
	var hd_defs: Array[Dictionary] = [
		{"name": "HDArmBack", "z": 0},
		{"name": "HDTorso", "z": 0},
		{"name": "HDLegs", "z": 0},
		{"name": "HDBoots", "z": 0},
		{"name": "HDHead", "z": 0},
		{"name": "HDArmFront", "z": 0},
	]
	for def in hd_defs:
		var s := Sprite2D.new()
		s.name = str(def["name"])
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.material = null
		s.visible = false
		s.z_index = int(def["z"])
		add_child(s)
		_hd_sprites[str(def["name"])] = s


func _make_sprite(n: String, mat: ShaderMaterial) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = mat
	s.visible = false
	return s


func layer_sprite(layer: String) -> Sprite2D:
	return _sprites.get(layer, null)


func glow_sprite(layer: String) -> Sprite2D:
	return _glow.get(layer, null)


func set_sharp(on: bool) -> void:
	sharp = on
	material_main.set_shader_parameter("sharp", on)
	material_glow.set_shader_parameter("sharp", on)
	for s: Variant in _sprites.values():
		(s as Sprite2D).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if on else CanvasItem.TEXTURE_FILTER_NEAREST


# The whole character block (§4.1), or just a race + appearance.
func set_character(c: Dictionary) -> void:
	set_look(str(c.get("race", "human")), c.get("appearance", {}), str(c.get("class", "warrior")))


func set_look(race: String, appearance: Dictionary, class_name_id: String = "warrior") -> void:
	race_id = race
	class_id = class_name_id
	app = appearance.duplicate()
	if app.is_empty():
		app = CharacterData.default_appearance(race_id, "male")
	fit = "%s_%s" % [str(app.get("gender", "male")), str(app.get("body", "average"))]
	height_delta = CharacterData.height_delta(race_id, str(app.get("height", "average")))
	posture = (CharacterData.race(race_id).get("posture", {}) as Dictionary)
	var feats: Dictionary = (CharacterData.category("feature").get("anchors", {}) as Dictionary)
	var fid: String = str(app.get("feature", "none"))
	_feature_anchor = str((feats.get(fid, {}) as Dictionary).get("anchor", "head"))
	_glow_extra = -1
	var glows: Array = CharacterData.category("pattern").get("glows", [])
	var pats: Array = (CharacterData.race(race_id).get("looks", {}) as Dictionary).get("patterns", [])
	var pat: String = str(app.get("pattern", "none"))
	if glows.has(pat):
		_glow_extra = 2 + pats.find(pat)
	material_glow.set_shader_parameter("glow_slot_extra", _glow_extra)
	rebuild_palette()
	_refresh_keys()
	apply()


func rebuild_palette() -> void:
	palette = CharacterData.palette_image(app)
	for piece: String in _armor:
		var a: Dictionary = _armor[piece]
		var sl: Array = ARMOR_SLOTS[piece]
		CharacterData.set_armor_row(palette, int(sl[0]), a.get("main", []))
		CharacterData.set_armor_row(palette, int(sl[1]), a.get("accent", []))
	palette_tex.update(palette)


# Art keys for every layer (doc §2.3 "Art key").
func art_keys(eyes: String = "open", mouth: String = "neutral", sway: String = "rest") -> Dictionary:
	var a: Dictionary = app
	var g: String = str(a.get("gender", "male"))
	var b: String = str(a.get("body", "average"))
	var hair: String = str(a.get("hair", "bald"))
	var feat: String = str(a.get("feature", "none"))
	var foot: String = str(a.get("footwear", "barefoot"))
	var over: bool = bool((CharacterData.category("footwear").get("over_bottom", {}) as Dictionary).get(foot, false))
	var hair_mode: String = str((_armor.get("helmet", {}) as Dictionary).get("hair_mode", "full"))
	var k: Dictionary = {}
	k["HairBack"] = "" if hair == "bald" or hair_mode != "full" else "hair/%s_back_%s" % [hair, sway]
	k["RaceBack"] = "" if feat == "none" or _feature_anchor != "head" else "race/%s_back" % feat
	k["ArmBack"] = "body/%s_%s_%s_arm_back" % [race_id, g, b]
	var sleeves: bool = bool((CharacterData.category("top").get("sleeves", {}) as Dictionary).get(str(a.get("top", "")), true))
	k["SleeveBack"] = "top/%s_%s_%s_sleeve_back" % [a.get("top", ""), g, b] if sleeves else ""
	k["BodyLower"] = "body/%s_%s_%s_lower" % [race_id, g, b]
	k["FootwearUnder"] = "" if foot == "barefoot" or over else "feet/%s_%s_%s" % [foot, g, b]
	k["Bottom"] = "bottom/%s_%s_%s" % [a.get("bottom", ""), g, b]
	k["FootwearOver"] = "feet/%s_%s_%s" % [foot, g, b] if over else ""
	k["BodyUpper"] = "body/%s_%s_%s_upper" % [race_id, g, b]
	k["Top"] = "top/%s_%s_%s" % [a.get("top", ""), g, b]
	k["Belt"] = "" if str(a.get("belt", "none")) == "none" else "belt/%s_%s_%s" % [a.get("belt", ""), g, b]
	var nk: String = str(a.get("neckwear", "none"))
	k["Neckwear"] = "" if nk == "none" else "neck/%s_%s_%s" % [nk, b, "trail" if sway == "trail" else "rest"]
	k["Head"] = "head/%s" % a.get("head", "")
	k["Ears"] = "ears/%s" % a.get("ears", "") if hair_mode != "hidden" else ""
	k["Scar"] = "" if str(a.get("scar", "none")) == "none" else "marks/%s" % a.get("scar", "")
	k["Marking"] = "" if str(a.get("marking", "none")) == "none" else "marks/%s" % a.get("marking", "")
	k["Eyes"] = "eyes/%s_%s" % [a.get("eyes", "round"), eyes]
	k["Brows"] = "brows/%s" % a.get("brows", "straight")
	k["Nose"] = "nose/%s" % a.get("nose", "straight")
	k["Mouth"] = "mouth/%s_%s" % [a.get("mouth", "neutral"), mouth]
	k["FacialHair"] = "" if str(a.get("facial_hair", "none")) == "none" else "facial_hair/%s" % a.get("facial_hair", "")
	if hair == "bald" or hair_mode == "hidden":
		k["HairFront"] = ""
	else:
		k["HairFront"] = "hair/%s_front_%s" % [hair, sway]
	k["RaceFeature"] = "" if feat == "none" else "race/%s" % feat
	k["HeadAccessory"] = "" if str(a.get("accessory", "none")) == "none" or hair_mode == "hidden" else "acc/%s" % a.get("accessory", "")
	k["ArmFront"] = "body/%s_%s_%s_arm_front" % [race_id, g, b]
	k["SleeveFront"] = "top/%s_%s_%s_sleeve_front" % [a.get("top", ""), g, b] if sleeves else ""
	for piece: String in ARMOR_NODES:
		var arm: Dictionary = _armor.get(piece, {})
		for node: String in ARMOR_NODES[piece]:
			var key: String = str(arm.get("key", ""))
			if key.is_empty():
				k[node] = ""
			elif piece == "chest" and node != "ArmorChest":
				k[node] = key + ("_arm_front" if node == "ArmorArmFront" else "_arm_back")
			else:
				k[node] = key
	# Chest armour covers the torso: the top, its sleeves and the belt go under it
	# (a tunic hem or a belt would otherwise poke out below a short breastplate).
	if _armor.has("chest"):
		for layer: String in ["Top", "SleeveFront", "SleeveBack", "Belt"]:
			k[layer] = ""
	return k


func _refresh_keys() -> void:
	_keys = art_keys(_eyes(), _mouth(), _sway())
	for layer: String in _sprites:
		var s: Sprite2D = _sprites[layer]
		var key: String = str(_keys.get(layer, ""))
		var tex: Texture2D = null
		if not key.is_empty():
			tex = band_texture(key, height_delta) if LOWER_LAYERS.has(layer) else texture_for(key)
		s.texture = tex
		s.region_enabled = KIND[layer] in ["lower", "upper"]
		s.visible = tex != null
	for src: String in _glow:
		var gs: Sprite2D = _glow[src]
		var base: Sprite2D = _sprites[src]
		gs.texture = base.texture
		gs.region_enabled = base.region_enabled
		gs.visible = base.visible
	# the hand-anchored feature (Hollin ore-studs) draws over the front sleeve
	var rf: Sprite2D = _sprites["RaceFeature"]
	rf.z_as_relative = true
	rf.z_index = 1 if _feature_anchor == "hand_front" else 0


# ------------------------------------------------------------ armor (pack v2)

# Compatibility with the armor pack's task-37 rig, which this class replaces:
# task 39's ArmorFx asks z_for("effects", "torso"). Bones no longer exist; the
# answer is a z relative to the player (body 0, front arm / held 1, effects 2).
const BACK_BONES: Array[String] = ["arm_back", "leg_back", "foot_back"]
const COMPAT_Z := {"body": 0, "hair": 0, "clothing": 0, "armor": 0, "held": 1, "effects": 2}


static func z_for(layer: String, _bone: String = "") -> int:
	return int(COMPAT_Z.get(layer, 0))


# piece: helmet | chest | legs | boots. key: armor art key ("armor/plate_chest_male_average",
# "armor/helmet_helm"); main/accent: 6-hex ramps. hair_mode for helmets: full | partial | hidden.
func set_armor_piece(piece: String, key: String, main: Array, accent: Array, hair_mode: String = "full") -> void:
	if key.is_empty():
		_armor.erase(piece)
	else:
		_armor[piece] = {"key": key, "main": main, "accent": accent, "hair_mode": hair_mode}
	rebuild_palette()
	_refresh_keys()
	apply()


func clear_armor() -> void:
	_armor.clear()
	rebuild_palette()
	_refresh_keys()
	apply()


func armor_pieces() -> Dictionary:
	return _armor.duplicate(true)


# ---------------------------------------------------------------------------
# HD armor pack loading (full-frame sprites, palette shader bypass)
# ---------------------------------------------------------------------------

# Find the first existing HD texture for `base` + each suffix, e.g.
# _find_hd("iron", ["_chestplate", "_plate", "_robe"]) -> "iron_chestplate"
# or "" when none exist. Never crashes on missing files.
static func _find_hd(base: String, suffixes: Array) -> String:
	if base.is_empty():
		return ""
	for suf: String in suffixes:
		var key: String = "%s%s" % [base, suf]
		if ResourceLoader.exists(HD_ART_DIR + key + ".png"):
			return key
	return ""


# Load HD textures for up to four equipped slots. `bases` maps slot ->
# base string ("head","body","legs","feet"); empty string clears that piece.
# Arms always use <body_base>_arm_back / _arm_front. Missing textures hide
# the corresponding HD sprite instead of erroring.
func load_hd_armor(bases: Dictionary) -> void:
	var head_base: String = str(bases.get("head", ""))
	var body_base: String = str(bases.get("body", ""))
	var legs_base: String = str(bases.get("legs", ""))
	var feet_base: String = str(bases.get("feet", ""))

	# Torso / chestpiece drives the arm textures too.
	var chest_key: String = _find_hd(body_base, HD_BODY_SUFFIXES)
	var arm_back_key: String = ""
	var arm_front_key: String = ""
	if not body_base.is_empty():
		var back: String = "%s%s" % [body_base, HD_ARM_BACK_SUFFIX]
		var front: String = "%s%s" % [body_base, HD_ARM_FRONT_SUFFIX]
		if ResourceLoader.exists(HD_ART_DIR + back + ".png"):
			arm_back_key = back
		elif not chest_key.is_empty():
			# Fall back to chest-suffixed arms when the bare-base arm is absent.
			var cback: String = chest_key + HD_ARM_BACK_SUFFIX
			var cfront: String = chest_key + HD_ARM_FRONT_SUFFIX
			if ResourceLoader.exists(HD_ART_DIR + cback + ".png"):
				arm_back_key = cback
			if ResourceLoader.exists(HD_ART_DIR + cfront + ".png"):
				arm_front_key = cfront
		if ResourceLoader.exists(HD_ART_DIR + front + ".png"):
			arm_front_key = front
		elif arm_front_key.is_empty() and not chest_key.is_empty():
			var cfront: String = chest_key + HD_ARM_FRONT_SUFFIX
			if ResourceLoader.exists(HD_ART_DIR + cfront + ".png"):
				arm_front_key = cfront

	_set_hd("HDHead", _find_hd(head_base, HD_HEAD_SUFFIXES))
	_set_hd("HDTorso", chest_key)
	_set_hd("HDLegs", _find_hd(legs_base, HD_LEGS_SUFFIXES))
	_set_hd("HDBoots", _find_hd(feet_base, HD_FEET_SUFFIXES))
	_set_hd("HDArmBack", arm_back_key)
	_set_hd("HDArmFront", arm_front_key)


# Assign a texture to one HD sprite; hide it when the key is empty.
func _set_hd(node: String, key: String) -> void:
	var s: Sprite2D = _hd_sprites.get(node, null)
	if s == null:
		return
	if key.is_empty():
		s.texture = null
		s.visible = false
		return
	var tex: Texture2D = null
	var path: String = HD_ART_DIR + key + ".png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	s.texture = tex
	s.visible = tex != null
	# Keep region disabled: HD art is a single full frame, not a strip.
	s.region_enabled = false


# Clear every HD armor sprite (called when nothing HD-equipped is worn).
func clear_hd_armor() -> void:
	for node: String in _hd_sprites.keys():
		_set_hd(node, "")


# ------------------------------------------------------------ frames

func set_facing(right: bool) -> void:
	facing_right = right
	scale.x = absf(scale.x) * (1.0 if right else -1.0)


func set_frames(l_anim: String, l_i: int, u_anim: String, u_i: int) -> void:
	var la: String = resolve_anim(l_anim, true)
	var ua: String = resolve_anim(u_anim, false)
	var changed: bool = la != lower_anim or ua != upper_anim
	lower_anim = la
	upper_anim = ua
	lower_i = clampi(l_i if la == l_anim else 0, 0, frame_count(la) - 1)
	upper_i = clampi(u_i if ua == u_anim else 0, 0, frame_count(ua) - 1)
	apply()
	if changed:
		anim_changed.emit(lower_anim, upper_anim)


func set_face(eyes: String = "", mouth: String = "", sway: String = "") -> void:
	var dirty: bool = eyes != eye_state or mouth != mouth_state or sway != hair_sway
	eye_state = eyes
	mouth_state = mouth
	hair_sway = sway
	if dirty:
		apply()


func _upper_anchors() -> Dictionary:
	return anchors_for(fit, "upper", upper_anim, upper_i)


func _lower_anchors() -> Dictionary:
	return anchors_for(fit, "lower", lower_anim, lower_i)


func _eyes() -> String:
	return eye_state if not eye_state.is_empty() else str(_upper_anchors().get("eyes", "open"))


func _mouth() -> String:
	return mouth_state if not mouth_state.is_empty() else str(_upper_anchors().get("mouth", "neutral"))


func _sway() -> String:
	return hair_sway if not hair_sway.is_empty() else str(_upper_anchors().get("sway", "rest"))


func effective_delta() -> int:
	return height_delta if str(anim_info(lower_anim).get("height", "band")) == "band" else 0


static func _v(a: Variant) -> Vector2i:
	if a is Array and (a as Array).size() >= 2:
		return Vector2i(int(a[0]), int(a[1]))
	return Vector2i.ZERO


# Race posture layer (brief §8): small offsets, never more than 1 px.
func posture_offsets() -> Dictionary:
	var out: Dictionary = {}
	if posture.is_empty():
		return out
	var moving: bool = lower_anim in ["walk", "run"]
	var lean: int = int(posture.get("lean_move" if moving else "lean_idle", 0)) if lower_anim in ["idle", "walk", "run"] else 0
	var up := Vector2i(clampi(lean, -1, 1), 0)
	var head := up
	# head bob: 0 = still head (cancel the stride bob), >= 1 = an extra px on the lowest frames
	if moving:
		var hip_y: int = _v(_lower_anchors().get("hip", [24, 43])).y
		var rest_y: int = _v(anchors_for(fit, "lower", "idle", 0).get("hip", [24, 43])).y
		var bob: float = float(posture.get("head_bob", 1.0))
		if bob <= 0.01:
			head.y += clampi(rest_y - hip_y, -1, 1)
		elif bob >= 1.4 and hip_y > rest_y:
			head.y += 1
	var arm := up
	var tilt: int = clampi(int(posture.get("shoulder_tilt", 0)), -1, 1)
	var swing: float = float(posture.get("arm_swing", 1.0))
	var arm_front := Vector2i(arm.x, arm.y + tilt)
	var arm_back := Vector2i(arm.x, arm.y - tilt)
	if moving and swing < 0.75:
		# a shorter arc: pull the hands 1 px toward the body at the extremes of the stride
		var phase: int = lower_i % 4
		if phase == 1:
			arm_front.x -= 1
		elif phase == 3:
			arm_back.x += 1
	var drift := Vector2i.ZERO
	if bool(posture.get("drift", false)) and lower_anim == "idle":
		drift.y = -1 if fmod(posture_phase, 3.0) < 1.5 else 0
	for layer: String in LAYERS:
		var k: String = str(KIND.get(layer, ""))
		var o := Vector2i.ZERO
		if layer in ["ArmFront", "SleeveFront", "ArmorArmFront", "HeldSlot"]:
			o = arm_front
		elif layer in ["ArmBack", "SleeveBack", "ArmorArmBack"]:
			o = arm_back
		elif k in ["head", "hair"]:
			o = head
		elif k in ["upper", "neck"]:
			o = up
		o += drift
		o.x = clampi(o.x, -1, 1)
		o.y = clampi(o.y, -1, 1)
		out[layer] = o
	return out


# Places every sprite for the current frames. Cheap: region rects and positions.
func apply() -> void:
	var lA: Dictionary = _lower_anchors()
	var uA: Dictionary = _upper_anchors()
	if lA.is_empty() or uA.is_empty():
		return
	var d: int = effective_delta()
	_hip = _v(lA.get("hip", [24, 43])) - Vector2i(0, d)
	_off = _hip - _v(uA.get("hip", [24, 43]))
	var keys_now: Dictionary = art_keys(_eyes(), _mouth(), _sway())
	if keys_now != _keys:
		_refresh_keys()
	var post: Dictionary = posture_offsets()
	var l_start: int = int(anim_info(lower_anim).get("start_lower", 0)) + lower_i
	var u_start: int = int(anim_info(upper_anim).get("start_upper", 0)) + upper_i
	var top_left := Vector2(-ORIGIN.x, -ORIGIN.y)
	for layer: String in _sprites:
		var s: Sprite2D = _sprites[layer]
		if not s.visible:
			continue
		var k: String = KIND[layer]
		var po: Vector2i = post.get(layer, Vector2i.ZERO)
		s.rotation = 0.0
		s.offset = Vector2.ZERO
		if k == "lower":
			s.region_rect = Rect2(l_start * STRIDE.x + 1, 1, FRAME.x, FRAME.y)
			s.position = top_left + Vector2(po)
		elif k == "upper":
			s.region_rect = Rect2(u_start * STRIDE.x + 1, 1, FRAME.x, FRAME.y)
			s.position = top_left + Vector2(_off + po)
		else:
			_place_anchored(s, layer, k, uA, lA, po)
	for src: String in _glow:
		var gs: Sprite2D = _glow[src]
		var base: Sprite2D = _sprites[src]
		gs.visible = base.visible
		gs.region_rect = base.region_rect
		gs.position = base.position
		gs.offset = base.offset
		gs.rotation = base.rotation
	# Position HD armor sprites (full-frame single-frame art, no region) at the
	# frame origin so they align with the body layers beneath them.
	for node: String in _hd_sprites:
		var s: Sprite2D = _hd_sprites[node]
		if not s.visible:
			continue
		s.rotation = 0.0
		s.offset = Vector2.ZERO
		s.position = top_left
	if held_slot != null:
		held_slot.position = hand_front_local()


func _space(kind: String) -> Dictionary:
	match kind:
		"hair":
			return _rig.get("hair_space", {"pivot": [16, 30]})
		"neck":
			return _rig.get("neck_space", {"pivot": [12, 8]})
		"hip":
			return _rig.get("belt_space", {"pivot": [12, 7]})
		"back":
			return _rig.get("back_space", {"pivot": [12, 12]})
		"hand_front":
			return _rig.get("hand_space", {"pivot": [6, 6]})
	return _rig.get("head_space", {"pivot": [12, 21]})


func _place_anchored(s: Sprite2D, layer: String, k: String, uA: Dictionary, lA: Dictionary, po: Vector2i) -> void:
	var kind: String = k
	if layer == "RaceFeature" and _feature_anchor != "head":
		kind = _feature_anchor
	var anc := Vector2i.ZERO
	var q: int = 0
	match kind:
		"head", "hair":
			anc = _v(uA.get("head", [25, 20])) + _off
			q = int(uA.get("head_rot", 0))
		"neck":
			anc = _v(uA.get("neck", [25, 23])) + _off
			q = int(uA.get("torso_rot", 0))
		"hip":
			anc = _hip
			q = int(lA.get("torso_rot", 0))
		"back":
			anc = _v(uA.get("back", [20, 28])) + _off
			q = int(uA.get("torso_rot", 0))
		"hand_front":
			anc = _v(uA.get("hand_front", [27, 44])) + _off
	var pv: Vector2i = _v(_space(kind).get("pivot", [12, 21]))
	# rotate about the pivot pixel's centre: lossless for quarter turns
	s.offset = -Vector2(pv) - Vector2(0.5, 0.5)
	s.rotation = float(q) * PI * 0.5
	s.position = Vector2(-ORIGIN.x, -ORIGIN.y) + Vector2(anc + po) + Vector2(0.5, 0.5)


# ------------------------------------------------------------ anchors for the game

# Current frame anchor in rig-local art px (origin = feet), pixel centre.
func anchor_local(anchor_name: String) -> Vector2:
	var uA: Dictionary = _upper_anchors()
	var lA: Dictionary = _lower_anchors()
	var p := Vector2i.ZERO
	if anchor_name == "hip":
		p = _hip
	elif uA.has(anchor_name):
		p = _v(uA[anchor_name]) + _off
	elif lA.has(anchor_name):
		p = _v(lA[anchor_name])
	return Vector2(p - ORIGIN) + Vector2(0.5, 0.5)


func hand_front_local() -> Vector2:
	var po: Vector2i = posture_offsets().get("HeldSlot", Vector2i.ZERO)
	return anchor_local("hand_front") + Vector2(po)


# The same point in the parent's space (includes the rig's scale and facing).
func hand_front_in_parent() -> Vector2:
	return transform * hand_front_local()


# ------------------------------------------------------------ CPU compositor
# Same maths as charsmith's cs_compose.compose(): rig_probe checks the two agree
# pixel for pixel. Used for creation-screen thumbnails and portraits.

func render_index(l_anim: String, l_i: int, u_anim: String, u_i: int, delta: int = 0,
		only: Array = []) -> Image:
	var W: int = FRAME.x + 2 * MARGIN
	var H: int = FRAME.y + 2 * MARGIN
	var canvas: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var lA: Dictionary = anchors_for(fit, "lower", l_anim, l_i)
	var uA: Dictionary = anchors_for(fit, "upper", u_anim, u_i)
	if lA.is_empty() or uA.is_empty():
		return canvas
	var d: int = delta if str(anim_info(l_anim).get("height", "band")) == "band" else 0
	var hip: Vector2i = _v(lA.get("hip", [24, 43])) - Vector2i(0, d)
	var off: Vector2i = hip - _v(uA.get("hip", [24, 43]))
	var keys: Dictionary = art_keys(str(uA.get("eyes", "open")), str(uA.get("mouth", "neutral")), str(uA.get("sway", "rest")))
	var l_n: int = int(anim_info(l_anim).get("start_lower", 0)) + l_i
	var u_n: int = int(anim_info(u_anim).get("start_upper", 0)) + u_i
	var order: Array = LAYERS.duplicate()
	if _feature_anchor == "hand_front":
		order.erase("RaceFeature")
		order.insert(order.find("SleeveFront") + 1, "RaceFeature")
	for layer: Variant in order:
		if not only.is_empty() and not only.has(layer):
			continue
		var key: String = str(keys.get(layer, ""))
		if key.is_empty() or not KIND.has(layer):
			continue
		var img: Image = image_for(key)
		if img == null:
			continue
		var k: String = KIND[layer]
		if layer == "RaceFeature" and _feature_anchor != "head":
			k = _feature_anchor
		if k == "lower":
			var fr: Image = img.get_region(Rect2i(l_n * STRIDE.x + 1, 1, FRAME.x, FRAME.y))
			if d != 0:
				fr = _band_frame(fr, d)
			_stamp(canvas, fr, Vector2i(MARGIN, MARGIN))
		elif k == "upper":
			var fu: Image = img.get_region(Rect2i(u_n * STRIDE.x + 1, 1, FRAME.x, FRAME.y))
			_stamp(canvas, fu, Vector2i(MARGIN, MARGIN) + off)
		else:
			var anc := Vector2i.ZERO
			var q: int = 0
			match k:
				"head", "hair":
					anc = _v(uA.get("head", [25, 20])) + off
					q = int(uA.get("head_rot", 0))
				"neck":
					anc = _v(uA.get("neck", [25, 23])) + off
					q = int(uA.get("torso_rot", 0))
				"hip":
					anc = hip
					q = int(lA.get("torso_rot", 0))
				"back":
					anc = _v(uA.get("back", [20, 28])) + off
					q = int(uA.get("torso_rot", 0))
				"hand_front":
					anc = _v(uA.get("hand_front", [27, 44])) + off
			var pv: Vector2i = _v(_space(k).get("pivot", [12, 21]))
			var r: Array = _rot_quarter(img, q, pv)
			var ri: Image = r[0]
			var rp: Vector2i = r[1]
			_stamp(canvas, ri, Vector2i(MARGIN, MARGIN) + anc - rp)
	return canvas


func _band_frame(fr: Image, d: int) -> Image:
	var out: Image = Image.create(FRAME.x, FRAME.y, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y: int in FRAME.y:
		var s: int = band_source_row(y, d)
		if s >= 0:
			out.blit_rect(fr, Rect2i(0, s, FRAME.x, 1), Vector2i(0, y))
	return out


static func _rot_quarter(img: Image, q: int, pivot: Vector2i) -> Array:
	q = posmod(q, 4)
	if q == 0:
		return [img, pivot]
	var out: Image = img.duplicate()
	var p: Vector2i = pivot
	var h: int = img.get_height()
	for i: int in q:
		out.rotate_90(CLOCKWISE)
		p = Vector2i(h - 1 - p.y, p.x)
		h = out.get_height()
	return [out, p]


# Opaque pixels of src overwrite dst (index maps are 0/255 alpha).
static func _stamp(dst: Image, src: Image, at: Vector2i) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)


# Index canvas -> colours through this rig's palette.
func colorize(idx: Image) -> Image:
	var out: Image = Image.create(idx.get_width(), idx.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var lut: Array = []
	lut.resize(256)
	for i: int in 256:
		lut[i] = palette.get_pixel(i % 8, i / 8) if i / 8 < PALETTE_SLOTS else Color(0, 0, 0, 0)
	for y: int in idx.get_height():
		for x: int in idx.get_width():
			var c: Color = idx.get_pixel(x, y)
			if c.a8 > 0:
				out.set_pixel(x, y, lut[c.r8])
	return out


# A thumbnail texture (creation screen): "body" = whole figure, "head" = head crop,
# "torso" / "legs" = clothes crops. Rendered from this character's real art; only
# the crop is colourised, so a row of 15 thumbnails costs a few ms.
func thumbnail(kind: String = "head", size: int = 48) -> ImageTexture:
	var idx: Image = render_index("idle", 0, "idle", 0, height_delta)
	var head: Vector2i = _v(anchors_for(fit, "upper", "idle", 0).get("head", [25, 20])) + Vector2i(MARGIN, MARGIN) \
		+ Vector2i(0, -effective_delta_for("idle"))
	var d: int = effective_delta_for("idle")
	var r := Rect2i(MARGIN, MARGIN - 4, FRAME.x, FRAME.y + 4)
	match kind:
		"head":
			r = Rect2i(head.x - 11, head.y - 19, 22, 22)
		"torso":
			r = Rect2i(MARGIN + 13, MARGIN + 21 - d, 22, 22)
		"legs":
			r = Rect2i(MARGIN + 13, MARGIN + 40 - d, 22, 22)
		"feet":
			r = Rect2i(MARGIN + 13, MARGIN + 50, 22, 22)
	r = r.intersection(Rect2i(0, 0, idx.get_width(), idx.get_height()))
	var c: Image = colorize(idx.get_region(r))
	var fit: float = minf(float(size) / float(c.get_width()), float(size) / float(c.get_height()))
	if fit >= 1.0:
		var s: int = int(floor(fit))
		c.resize(c.get_width() * s, c.get_height() * s, Image.INTERPOLATE_NEAREST)
	else:
		c.resize(maxi(1, int(c.get_width() * fit)), maxi(1, int(c.get_height() * fit)), Image.INTERPOLATE_NEAREST)
	var out: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i((size - c.get_width()) / 2, (size - c.get_height()) / 2))
	return ImageTexture.create_from_image(out)


func effective_delta_for(anim: String) -> int:
	return height_delta if str(anim_info(anim).get("height", "band")) == "band" else 0
