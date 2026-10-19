class_name CharacterSprite
extends Node2D

# ============================================================
#	CharacterSprite — the HD player look (SB pack, task SB-03)
# ============================================================
# Replaces the procedural CharacterRig look with hand-quality full-body frames
# (generated sheets cleaned by cline_tasks/starbound_pack/tools/sbclean.py).
#
#   Body      one SET per race x gender x outfit: every animation is a row of
#             full-body index-map frames (R = slot*8 + shade).
#   Beard     a PART hung on the frame's head anchor (data/character_art.json).
#   Hair      a PART on the head anchor (hidden by helmets with hair_mode hidden,
#             and on placeholder sets that have hair drawn in).
#   Headwear  a PART on the head anchor (helmets / hats).
#
# Every layer is recoloured by ONE 8x32 palette (assets/shaders/character_layer
# .gdshader, unchanged): row = palette slot, column = shade. The palette starts
# as the set's own generated colours ("original") and every colour the player
# picked replaces its slot's row with a ramp from data/character_palettes.json.
#
# Units: the node is scaled by the set's `scale` so the body is 48 world px tall
# whatever the art size. Local (0, 0) = the feet point. Facing right = +x.

signal frame_changed(anim: String, frame: int)

const ART_PATH := "res://data/character_art.json"
const PALETTES_PATH := "res://data/character_palettes.json"
const SHADER_PATH := "res://assets/shaders/character_layer.gdshader"
const PALETTE_SLOTS := 32

# palette slot numbers (data/character_palettes.json "slots")
const SLOT := {"outline": 0, "skin": 1, "lips": 5, "hair": 6, "iris": 10, "sclera": 11, "hand": 12,
	"cloth_main": 14, "cloth_trim": 15, "cloth_bottom": 16, "leather": 17, "metal": 18, "ink": 19,
	"feature": 20, "glow": 21}
# appearance colour key -> slot it recolours (CharacterData appearance ids)
const COLOR_KEYS := {"skin": "skin", "hair_color": "hair", "eye_color": "iris", "top_color": "cloth_main",
	"trim_color": "cloth_trim", "bottom_color": "cloth_bottom", "leather": "leather", "metal": "metal",
	"feature_color": "feature", "facial_hair_color": "hair"}
# armor piece -> the outfit slot its colour takes over (until armor outfits exist)
const ARMOR_SLOTS := {"chest": ["cloth_main", "cloth_trim"], "legs": ["cloth_bottom"], "boots": ["leather"]}
const LAYERS: Array[String] = ["Body", "Beard", "Hair", "Headwear"]

static var _art: Dictionary = {}
static var _ramps: Dictionary = {}
static var _tex: Dictionary = {}

var set_id: String = ""
var set_data: Dictionary = {}
var appearance: Dictionary = {}
var anim: String = "idle"
var frame: int = 0
var facing_right: bool = true
var hair_mode: String = "full"       # full | partial | hidden (helmets)
var palette: Image
var palette_tex: ImageTexture
var material_main: ShaderMaterial
var _sprites: Dictionary = {}
var _parts: Dictionary = {}          # layer -> {tex, anchor}
var _armor_colors: Dictionary = {}   # piece -> [main ramp, accent ramp]
var armor_look: String = ""          # "warrior_1" etc. (data/armor_looks.json); "" = no chest armor
var armor_fallback: String = ""      # e.g. the class look of a unique set
var _race: String = "human"
var _gender: String = "male"


# ------------------------------------------------------------ static data

static func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}


static func art() -> Dictionary:
	if _art.is_empty():
		_art = _load(ART_PATH)
	return _art


static func reload() -> void:
	_art = {}
	_ramps = {}
	_tex = {}


static func has_art() -> bool:
	return not (art().get("sets", {}) as Dictionary).is_empty()


static func ramp(id: String) -> Array:
	if _ramps.is_empty():
		_ramps = _load(PALETTES_PATH).get("ramps", {})
	return _ramps.get(id, [])


static func texture(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_tex[path] = t
	return t


# The best set for a look: exact, then the race x gender default outfit, then
# any outfit of that race x gender, then the manifest's fallback set.
static func find_set(race: String, gender: String, outfit: String) -> String:
	var sets: Dictionary = art().get("sets", {})
	var want: String = "%s_%s_%s" % [race, gender, outfit]
	if sets.has(want):
		return want
	var defaults: Dictionary = art().get("default_outfit", {})
	var d: String = "%s_%s_%s" % [race, gender, str(defaults.get(race, "wanderer"))]
	if sets.has(d):
		return d
	for k: String in sets:
		if k.begins_with("%s_%s_" % [race, gender]) and not _is_armor_set(k):
			return k
	return str(art().get("fallback_set", sets.keys()[0] if not sets.is_empty() else ""))


# Armor looks are sets too (<race>_<gender>_armor_<look>, <race>_<gender>_unique_<set_id>), but
# never a clothing outfit.
static func _is_armor_set(k: String) -> bool:
	return k.contains("_armor_") or k.contains("_unique_")


static func anim_names(sid: String) -> Array:
	return ((art().get("sets", {}) as Dictionary).get(sid, {}).get("anims", {}) as Dictionary).keys()


# ------------------------------------------------------------ build

func _init() -> void:
	name = "CharacterSprite"
	material_main = ShaderMaterial.new()
	material_main.shader = load(SHADER_PATH) as Shader
	material_main.set_shader_parameter("sharp", true)
	palette = Image.create(8, PALETTE_SLOTS, false, Image.FORMAT_RGBA8)
	palette_tex = ImageTexture.create_from_image(palette)
	material_main.set_shader_parameter("palette", palette_tex)
	for n: String in LAYERS:
		var s := Sprite2D.new()
		s.name = n
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR    # the shader's sharp filter needs LINEAR
		s.material = material_main
		s.visible = false
		add_child(s)
		_sprites[n] = s
	# hair above the beard, headwear on top (child order = draw order)


# appearance: the CharacterData appearance block (race-independent keys) plus
# "outfit", "hair", "facial_hair", "headwear". Colour values are ramp ids from
# data/character_palettes.json, or "original" / missing for the generated colours.
func set_look(race: String, gender: String, app: Dictionary) -> void:
	appearance = app.duplicate()
	_race = race
	_gender = gender
	_resolve_set()
	var body: Sprite2D = _sprites["Body"]
	body.region_enabled = true
	_parts.clear()
	_pick_part("Hair", "hair", "%s_%s" % [race, gender], str(app.get("hair", "")))
	_pick_part("Beard", "beard", race, str(app.get("facial_hair", "none")))
	_pick_part("Headwear", "headwear", "all", str(app.get("headwear", "none")))
	rebuild_palette()
	set_frame(anim, frame)


func _pick_part(layer: String, kind: String, group: String, id: String) -> void:
	if id.is_empty() or id == "none" or id == "bald":
		return
	var parts: Dictionary = (art().get("parts", {}) as Dictionary).get(kind, {})
	var g: Dictionary = parts.get(group, {})
	if g.is_empty() or not (g.get("ids", []) as Array).has(id):
		return
	var t: Texture2D = texture("%sparts/%s/%s/%s.png" % [str(art().get("art_root", "")), kind, group, id])
	if t == null:
		return
	var a: Array = g.get("anchor", [32, 32])
	_parts[layer] = {"tex": t, "anchor": Vector2(float(a[0]), float(a[1]))}


func rebuild_palette() -> void:
	palette.fill(Color(0, 0, 0, 0))
	var native: Dictionary = set_data.get("palette", {})
	for slot_name: String in native:
		if SLOT.has(slot_name):
			_write_row(int(SLOT[slot_name]), native[slot_name])
	# the hair parts and beard use the hair slot even on sets drawn bald
	if not native.has("hair") and native.has("leather"):
		_write_row(SLOT["hair"], native["leather"])
	for key: String in COLOR_KEYS:
		var v: String = str(appearance.get(key, "original"))
		if v == "original" or v == "match_hair" or v.is_empty():
			continue
		var r: Array = ramp(v)
		if not r.is_empty():
			_write_row(int(SLOT[COLOR_KEYS[key]]), r)
	for piece: String in _armor_colors:
		var slots: Array = ARMOR_SLOTS.get(piece, [])
		var ramps: Array = _armor_colors[piece]
		for i: int in slots.size():
			if i < ramps.size() and not (ramps[i] as Array).is_empty():
				_write_row(int(SLOT[slots[i]]), ramps[i])
	palette_tex.update(palette)


func _write_row(slot: int, hexes: Array) -> void:
	if hexes.is_empty():
		return
	for x: int in 8:
		palette.set_pixel(x, slot, Color(str(hexes[mini(x, hexes.size() - 1)])))


# The body set: the chest armor's look when its art exists (armor_<class>_<style>,
# then armor_<class>_0), otherwise the character's own outfit.
func _resolve_set() -> void:
	var sets: Dictionary = art().get("sets", {})
	var sid: String = ""
	if not armor_look.is_empty():
		var cands: Array[String] = []
		for look: String in [armor_look, armor_fallback]:
			if look.is_empty():
				continue
			cands.append("%s_%s_%s" % [_race, _gender, look if look.begins_with("unique_") else "armor_" + look])
			if not look.begins_with("unique_"):
				cands.append("%s_%s_armor_%s_0" % [_race, _gender, look.get_slice("_", 0)])
		for k: String in cands:
			if sets.has(k):
				sid = k
				break
	if sid.is_empty():
		sid = find_set(_race, _gender, str(appearance.get("outfit", "")))
	set_id = sid
	set_data = sets.get(set_id, {})
	var sc: float = float(set_data.get("scale", 1.0))
	scale = Vector2(sc * (1.0 if facing_right else -1.0), sc)


# Chest armor's look ("" to take it off): a class look ("warrior_1") or a unique set look
# ("unique_void_chained_warlord") with its class look as the fallback. Colours come from
# set_armor_colors(). Missing art falls back to the class's style 0, then the outfit.
func set_armor_look(look: String, fallback: String = "") -> void:
	if look == armor_look and fallback == armor_fallback:
		return
	armor_look = look
	armor_fallback = fallback
	_resolve_set()
	rebuild_palette()
	set_frame(anim, frame)


# Armor without its own art recolours the outfit (chest -> cloth, legs -> trousers,
# boots -> leather); helmets are headwear parts. main/accent: hex ramps.
func set_armor_colors(piece: String, main: Array, accent: Array = []) -> void:
	if main.is_empty():
		_armor_colors.erase(piece)
	else:
		_armor_colors[piece] = [main, accent]
	rebuild_palette()


func set_headwear(id: String, mode: String = "hidden") -> void:
	appearance["headwear"] = id
	hair_mode = mode if not id.is_empty() and id != "none" else "full"
	_parts.erase("Headwear")
	_pick_part("Headwear", "headwear", "all", id)
	set_frame(anim, frame)


# ------------------------------------------------------------ frames

func set_facing(right: bool) -> void:
	facing_right = right
	scale.x = absf(scale.x) * (1.0 if right else -1.0)


func anim_info(a: String) -> Dictionary:
	return (set_data.get("anims", {}) as Dictionary).get(a, {})


func has_anim(a: String) -> bool:
	return not anim_info(a).is_empty()


func frame_count(a: String = "") -> int:
	return int(anim_info(a if not a.is_empty() else anim).get("frames", 1))


func set_frame(a: String, i: int) -> void:
	if not has_anim(a):
		a = _fallback_anim(a)
	if a.is_empty():
		return
	var n: int = frame_count(a)
	var changed: bool = a != anim or i != frame
	anim = a
	frame = posmod(i, n)
	var cell: int = int(set_data.get("cell", 64))
	var gut: int = int(art().get("gutter", 2))
	var origin: Array = set_data.get("origin", [cell / 2, cell])
	var body: Sprite2D = _sprites["Body"]
	body.texture = texture("%ssets/%s/%s.png" % [str(art().get("art_root", "")), set_id, anim])
	body.region_rect = Rect2(frame * (cell + 2 * gut) + gut, gut, cell, cell)
	body.position = -Vector2(float(origin[0]), float(origin[1]))
	body.visible = body.texture != null
	var head: Vector2 = head_local()
	for layer: String in ["Hair", "Beard", "Headwear"]:
		var s: Sprite2D = _sprites[layer]
		var p: Dictionary = _parts.get(layer, {})
		var show: bool = not p.is_empty()
		if layer == "Hair":
			show = show and hair_mode != "hidden" and not bool(set_data.get("has_hair", false))
		s.visible = show and body.visible
		if s.visible:
			s.texture = p["tex"]
			s.position = head - (p["anchor"] as Vector2)
	if changed:
		frame_changed.emit(anim, frame)


# Missing animation -> the closest one the set has (a set may ship before all
# of its sheets exist; the placeholder set only has idle / run / jump / attack).
const FALLBACK := {"walk": "run", "run": "walk", "fall": "jump", "land": "idle", "crouch": "idle", "crawl": "walk",
	"throw": "whip", "whip": "swing", "slam": "swing", "thrust": "swing", "swing": "attack", "cast": "swing",
	"bow": "aim", "aim": "attack", "attack": "idle", "hurt": "idle", "die": "idle", "climb": "idle",
	"swim": "fall", "swim_idle": "swim", "roll": "crouch"}


func _fallback_anim(a: String) -> String:
	var seen: Dictionary = {}
	var cur: String = a
	while not seen.has(cur):
		seen[cur] = true
		if has_anim(cur):
			return cur
		cur = str(FALLBACK.get(cur, "idle"))
		if has_anim(cur):
			return cur
	var anims: Dictionary = set_data.get("anims", {})
	return "" if anims.is_empty() else str(anims.keys()[0])


func _anchor(key: String) -> Dictionary:
	var lst: Array = anim_info(anim).get("anchors", [])
	return lst[frame] if frame < lst.size() and lst[frame] is Dictionary else {}


# Head anchor in local (unscaled art) px relative to the feet. Frames without a
# detected head reuse the idle anchor so parts never jump to (0, 0).
func head_local() -> Vector2:
	var a: Variant = _anchor("head").get("head", null)
	if not (a is Array):
		var idle: Array = (anim_info("idle").get("anchors", []) as Array)
		a = (idle[0] as Dictionary).get("head", null) if not idle.is_empty() else null
	if not (a is Array):
		return Vector2(0, -40)
	var cell: int = int(set_data.get("cell", 64))
	var origin: Array = set_data.get("origin", [cell / 2, cell])
	return Vector2(float(a[0]) + 0.5 - float(origin[0]), float(a[1]) + 0.5 - float(origin[1]))


# The stand-in weapon of this frame: {"grip": Vector2 (local art px), "angle": radians,
# "length": art px} or {} when the frame holds nothing. Facing is NOT applied here;
# use weapon_in_parent() for the world-facing version.
func weapon_local() -> Dictionary:
	var w: Variant = _anchor("weapon").get("weapon", null)
	if not (w is Dictionary):
		return {}
	var cell: int = int(set_data.get("cell", 64))
	var origin: Array = set_data.get("origin", [cell / 2, cell])
	var g: Array = (w as Dictionary).get("grip", [0, 0])
	return {"grip": Vector2(float(g[0]) + 0.5 - float(origin[0]), float(g[1]) + 0.5 - float(origin[1])),
		"angle": deg_to_rad(float((w as Dictionary).get("angle", 0.0))), "length": float((w as Dictionary).get("length", 0.0))}


# Grip position and angle in the parent's space (scale + facing applied): where
# PlayerAttack draws the real weapon and where the melee hit arc is measured from.
func weapon_in_parent() -> Dictionary:
	var w: Dictionary = weapon_local()
	if w.is_empty():
		return {}
	var ang: float = float(w["angle"])
	if not facing_right:
		ang = PI - ang
	return {"grip": transform * (w["grip"] as Vector2), "angle": ang, "length": float(w["length"]) * absf(scale.y)}


func head_in_parent() -> Vector2:
	return transform * head_local()


# ------------------------------------------------------------ thumbnails
# The body art is an index map (R = slot*8 + shade), so a thumbnail is the
# idle frame 0 with the palette applied, cropped on the CPU. The character
# creator uses it for the race portraits and the outfit / hair / beard grids.

# The idle frame 0 of the current set, colourised with the current palette.
func frame_image(anim_name: String = "idle", frame_index: int = 0) -> Image:
	var body: Texture2D = texture("%ssets/%s/%s.png" % [str(art().get("art_root", "")), set_id, anim_name])
	if body == null:
		return null
	var src: Image = body.get_image()
	if src == null:
		return null
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var cell: int = int(set_data.get("cell", 64))
	var gut: int = int(art().get("gutter", 2))
	var out: Image = Image.create(cell, cell, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var x0: int = frame_index * (cell + 2 * gut) + gut
	for y: int in cell:
		for x: int in cell:
			var c: Color = src.get_pixel(x0 + x, gut + y)
			if c.a8 < 128:
				continue
			var idx: int = int(round(c.r * 255.0))
			var slot: int = idx / 8
			var shade: int = idx - slot * 8
			if slot < 0 or slot >= PALETTE_SLOTS:
				continue
			out.set_pixel(x, y, palette.get_pixel(shade, slot))
	return out


# A square thumbnail of the current look. crop: full | head | torso.
func thumbnail(crop: String = "full", size: int = 48) -> ImageTexture:
	var img: Image = thumbnail_image(crop, size)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


func thumbnail_image(crop: String = "full", size: int = 48) -> Image:
	var frame: Image = frame_image("idle", 0)
	if frame == null:
		return null
	var cell: int = int(set_data.get("cell", 64))
	var min_x: int = cell
	var min_y: int = cell
	var max_x: int = -1
	var max_y: int = -1
	for y: int in cell:
		for x: int in cell:
			if frame.get_pixel(x, y).a8 <= 8:
				continue
			min_x = mini(min_x, x)
			max_x = maxi(max_x, x)
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return null
	var bw: int = max_x - min_x + 1
	var bh: int = max_y - min_y + 1
	var rect: Rect2i = Rect2i(min_x, min_y, bw, bh)
	match crop:
		"head":
			var head: Array = (anim_info("idle").get("anchors", []) as Array)
			var hx: int = int((head[0] as Dictionary).get("head", [min_x + bw / 2, min_y])[0]) if not head.is_empty() else min_x + bw / 2
			var side: int = maxi(8, int(bh * 0.45))
			rect = Rect2i(hx - side / 2, min_y, side, side)
			rect = rect.intersection(Rect2i(0, 0, cell, cell))
		"torso":
			var th: int = maxi(8, int(bh * 0.5))
			rect = Rect2i(min_x + bw / 2 - th / 2, min_y + int(bh * 0.32), th, th)
			rect = rect.intersection(Rect2i(0, 0, cell, cell))
	var sub: Image = frame.get_region(rect)
	if sub.get_width() <= 0 or sub.get_height() <= 0:
		return null
	var k: float = float(size) / float(maxi(sub.get_width(), sub.get_height()))
	var nw: int = maxi(1, int(round(float(sub.get_width()) * k)))
	var nh: int = maxi(1, int(round(float(sub.get_height()) * k)))
	sub.resize(nw, nh, Image.INTERPOLATE_NEAREST)
	var canvas: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	canvas.blit_rect(sub, Rect2i(0, 0, nw, nh), Vector2i((size - nw) / 2, (size - nh) / 2))
	return canvas
