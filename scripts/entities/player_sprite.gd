class_name PlayerSprite
extends RefCounted

const W := 32
const H := 48
const IDLE_FRAMES := 2
const WALK_FRAMES := 6
const TOTAL_FRAMES := 8

const D_E := 0
const D_SE := 1
const D_S := 2
const D_SW := 3
const D_W := 4
const D_NW := 5
const D_N := 6
const D_NE := 7

const OUTLINE := Color(0.102, 0.102, 0.180, 1.0)

const SKIN := Color(0.91, 0.75, 0.60)
const SKIN_LIGHT := Color(0.98, 0.85, 0.73)
const SKIN_DARK := Color(0.80, 0.62, 0.45)
const HAIR := Color(0.32, 0.20, 0.12)
const HAIR_LIGHT := Color(0.45, 0.30, 0.18)
const HAIR_DARK := Color(0.22, 0.13, 0.08)
const TUNIC := Color(0.74, 0.24, 0.22)
const TUNIC_LIGHT := Color(0.87, 0.36, 0.30)
const TUNIC_DARK := Color(0.55, 0.15, 0.16)
const BELT := Color(0.30, 0.20, 0.12)
const BELT_DARK := Color(0.20, 0.13, 0.08)
const GOLD := Color(0.92, 0.76, 0.32)
const TROUSERS := Color(0.33, 0.35, 0.43)
const TROUSERS_LIGHT := Color(0.43, 0.45, 0.55)
const TROUSERS_DARK := Color(0.24, 0.26, 0.33)
const BOOTS := Color(0.42, 0.28, 0.17)
const BOOTS_LIGHT := Color(0.55, 0.38, 0.23)
const BOOTS_DARK := Color(0.26, 0.17, 0.10)
const EYE := Color(0.10, 0.12, 0.20)
const EYE_GLINT := Color(0.95, 0.97, 1.00)

static var _cache: Dictionary = {}
static var _built: bool = false

static func build() -> void:
	if _built:
		return
	var started: int = Time.get_ticks_msec()
	for dir in range(8):
		for index in range(TOTAL_FRAMES):
			var key := Vector2i(dir, index)
			_cache[key] = ImageTexture.create_from_image(_build_frame(dir, index))
	_built = true
	print("[Vortex] player: 8 facings x 8 frames = %d textures in %d ms" % [_cache.size(), Time.get_ticks_msec() - started])

static func frame(dir: int, index: int) -> Texture2D:
	if not _built:
		build()
	var key := Vector2i(wrapi(dir, 0, 8), clampi(index, 0, TOTAL_FRAMES - 1))
	var tex: Texture2D = _cache.get(key, null)
	return tex

static func dir_from_facing(v: Vector2) -> int:
	if v.length_squared() < 0.0001:
		return D_S
	var ang: float = v.angle()
	var bucket: int = int(round(ang / (PI * 0.25)))
	if bucket < 0:
		bucket += 8
	return wrapi(bucket, 0, 8)


static func _build_frame(dir: int, index: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pose: Dictionary = _pose_for(index)
	var parts: Dictionary = _layout_for(dir, pose)
	_draw_parts(img, parts, dir, index)
	_outline_pass(img)
	return img


static func _pose_for(index: int) -> Dictionary:
	if index < IDLE_FRAMES:
		if index == 1:
			return {"upper": -1, "leg_l": 0, "leg_r": 0, "arm_l": 0, "arm_r": 0}
		return {"upper": 0, "leg_l": 0, "leg_r": 0, "arm_l": 0, "arm_r": 0}
	var walk: int = (index - IDLE_FRAMES) % WALK_FRAMES
	match walk:
		0:
			return {"upper": 0, "leg_l": 0, "leg_r": 2, "arm_l": -1, "arm_r": 1}
		1:
			return {"upper": -1, "leg_l": 0, "leg_r": 1, "arm_l": -1, "arm_r": 0}
		2:
			return {"upper": 0, "leg_l": 2, "leg_r": 0, "arm_l": 1, "arm_r": -1}
		3:
			return {"upper": -1, "leg_l": 1, "leg_r": 0, "arm_l": 0, "arm_r": -1}
		4:
			return {"upper": 0, "leg_l": 0, "leg_r": 0, "arm_l": 0, "arm_r": 0}
		_:
			return {"upper": 0, "leg_l": 0, "leg_r": 0, "arm_l": 0, "arm_r": 0}


static func _layout_for(dir: int, pose: Dictionary) -> Dictionary:
	match dir:
		D_E:
			return _canonical(0, pose)
		D_SE:
			return _canonical(1, pose)
		D_S:
			return _canonical(2, pose)
		D_NE:
			return _canonical(3, pose)
		D_N:
			return _canonical(4, pose)
		D_NW:
			return _mirror(_canonical(3, pose))
		D_W:
			return _mirror(_canonical(0, pose))
		D_SW:
			return _mirror(_canonical(1, pose))
	return _canonical(2, pose)


static func _part(base: Rect2i, dy: int, near_lift: int = 0) -> Rect2i:
	var lift: int = near_lift
	if lift > 0:
		return Rect2i(base.position + Vector2i(0, dy - lift), Vector2i(base.size.x, base.size.y + lift))
	return Rect2i(base.position + Vector2i(0, dy), base.size)


static func _canonical(kind: int, pose: Dictionary) -> Dictionary:
	var upper: int = int(pose.get("upper", 0))
	var leg_l: int = int(pose.get("leg_l", 0))
	var leg_r: int = int(pose.get("leg_r", 0))
	var arm_l: int = int(pose.get("arm_l", 0))
	var arm_r: int = int(pose.get("arm_r", 0))
	if kind == 0:
		return _profile_layout(upper, leg_l, leg_r, arm_l, arm_r)
	if kind == 1:
		return _three_quarter_layout(upper, leg_l, leg_r, arm_l, arm_r)
	if kind == 3:
		return _back_quarter_layout(upper, leg_l, leg_r, arm_l, arm_r)
	if kind == 4:
		return _back_layout(upper, leg_l, leg_r, arm_l, arm_r)
	return _front_layout(upper, leg_l, leg_r, arm_l, arm_r)


static func _front_layout(upper: int, leg_l: int, leg_r: int, arm_l: int, arm_r: int) -> Dictionary:
	var parts: Dictionary = {}
	parts["leg_l"] = _part(Rect2i(10, 32, 5, 10), 0, leg_l)
	parts["leg_r"] = _part(Rect2i(17, 32, 5, 10), 0, leg_r)
	parts["boot_l"] = _part(Rect2i(9, 42, 7, 5), 0, leg_l)
	parts["boot_r"] = _part(Rect2i(16, 42, 7, 5), 0, leg_r)
	parts["torso"] = _part(Rect2i(9, 18, 14, 12), upper)
	parts["belt"] = _part(Rect2i(9, 30, 14, 2), 0)
	parts["buckle"] = _part(Rect2i(15, 30, 2, 2), 0)
	parts["neck"] = _part(Rect2i(14, 16, 4, 2), upper)
	parts["face"] = _part(Rect2i(11, 9, 10, 7), upper)
	parts["hair"] = _part(Rect2i(10, 3, 12, 9), upper)
	parts["arm_l"] = _part(Rect2i(5, 18, 4, 12), upper + arm_l)
	parts["arm_r"] = _part(Rect2i(23, 18, 4, 12), upper + arm_r)
	return parts


static func _three_quarter_layout(upper: int, leg_l: int, leg_r: int, arm_l: int, arm_r: int) -> Dictionary:
	var parts: Dictionary = {}
	parts["leg_l"] = _part(Rect2i(11, 32, 5, 10), 0, leg_l)
	parts["leg_r"] = _part(Rect2i(17, 32, 5, 10), 0, leg_r)
	parts["boot_l"] = _part(Rect2i(10, 42, 7, 5), 0, leg_l)
	parts["boot_r"] = _part(Rect2i(16, 42, 7, 5), 0, leg_r)
	parts["torso"] = _part(Rect2i(10, 18, 13, 12), upper)
	parts["belt"] = _part(Rect2i(10, 30, 13, 2), 0)
	parts["buckle"] = _part(Rect2i(16, 30, 2, 2), 0)
	parts["neck"] = _part(Rect2i(15, 16, 4, 2), upper)
	parts["face"] = _part(Rect2i(12, 9, 9, 7), upper)
	parts["hair"] = _part(Rect2i(11, 3, 11, 9), upper)
	parts["arm_l"] = _part(Rect2i(6, 18, 4, 12), upper + arm_l)
	parts["arm_r"] = _part(Rect2i(22, 18, 4, 12), upper + arm_r)
	return parts


static func _profile_layout(upper: int, leg_l: int, leg_r: int, arm_l: int, arm_r: int) -> Dictionary:
	var parts: Dictionary = {}
	parts["leg_l"] = _part(Rect2i(11, 32, 5, 10), 0, leg_l)
	parts["leg_r"] = _part(Rect2i(17, 32, 5, 10), 0, leg_r)
	parts["boot_l"] = _part(Rect2i(9, 42, 8, 5), 0, leg_l)
	parts["boot_r"] = _part(Rect2i(16, 42, 8, 5), 0, leg_r)
	parts["torso"] = _part(Rect2i(11, 18, 11, 12), upper)
	parts["belt"] = _part(Rect2i(11, 30, 11, 2), 0)
	parts["buckle"] = _part(Rect2i(17, 30, 2, 2), 0)
	parts["neck"] = _part(Rect2i(14, 16, 4, 2), upper)
	parts["face"] = _part(Rect2i(12, 9, 9, 7), upper)
	parts["hair"] = _part(Rect2i(10, 3, 11, 9), upper)
	parts["arm_l"] = _part(Rect2i(12, 18, 4, 12), upper + arm_l)
	parts["arm_r"] = _part(Rect2i(17, 18, 5, 12), upper + arm_r)
	return parts


static func _back_quarter_layout(upper: int, leg_l: int, leg_r: int, arm_l: int, arm_r: int) -> Dictionary:
	var parts: Dictionary = {}
	parts["leg_l"] = _part(Rect2i(11, 32, 5, 10), 0, leg_l)
	parts["leg_r"] = _part(Rect2i(17, 32, 5, 10), 0, leg_r)
	parts["boot_l"] = _part(Rect2i(10, 42, 7, 5), 0, leg_l)
	parts["boot_r"] = _part(Rect2i(16, 42, 7, 5), 0, leg_r)
	parts["torso"] = _part(Rect2i(10, 18, 13, 12), upper)
	parts["belt"] = _part(Rect2i(10, 30, 13, 2), 0)
	parts["buckle"] = _part(Rect2i(16, 30, 2, 2), 0)
	parts["neck"] = _part(Rect2i(15, 16, 4, 2), upper)
	parts["face"] = _part(Rect2i(12, 9, 9, 7), upper)
	parts["hair"] = _part(Rect2i(11, 3, 11, 9), upper)
	parts["arm_l"] = _part(Rect2i(6, 18, 4, 12), upper + arm_l)
	parts["arm_r"] = _part(Rect2i(22, 18, 4, 12), upper + arm_r)
	return parts


static func _back_layout(upper: int, leg_l: int, leg_r: int, arm_l: int, arm_r: int) -> Dictionary:
	var parts: Dictionary = {}
	parts["leg_l"] = _part(Rect2i(10, 32, 5, 10), 0, leg_l)
	parts["leg_r"] = _part(Rect2i(17, 32, 5, 10), 0, leg_r)
	parts["boot_l"] = _part(Rect2i(9, 42, 7, 5), 0, leg_l)
	parts["boot_r"] = _part(Rect2i(16, 42, 7, 5), 0, leg_r)
	parts["torso"] = _part(Rect2i(9, 18, 14, 12), upper)
	parts["belt"] = _part(Rect2i(9, 30, 14, 2), 0)
	parts["buckle"] = _part(Rect2i(20, 30, 2, 2), 0)
	parts["neck"] = _part(Rect2i(14, 16, 4, 2), upper)
	parts["face"] = _part(Rect2i(12, 8, 9, 6), upper)
	parts["hair"] = _part(Rect2i(11, 3, 10, 11), upper)
	parts["arm_l"] = _part(Rect2i(5, 18, 4, 12), upper + arm_l)
	parts["arm_r"] = _part(Rect2i(23, 18, 4, 12), upper + arm_r)
	return parts


static func _mirror(parts: Dictionary) -> Dictionary:
	var mirrored: Dictionary = {}
	for name in parts:
		var rect: Rect2i = parts[name]
		mirrored[name] = Rect2i(Vector2i(W - rect.position.x - rect.size.x, rect.position.y), rect.size)
	return mirrored


static func _palette_for(name: String) -> Array:
	match name:
		"face", "neck":
			return [SKIN, SKIN_LIGHT, SKIN_DARK]
		"hair":
			return [HAIR, HAIR_LIGHT, HAIR_DARK]
		"torso", "arm_l", "arm_r":
			return [TUNIC, TUNIC_LIGHT, TUNIC_DARK]
		"belt":
			return [BELT, BELT, BELT_DARK]
		"buckle":
			return [GOLD, GOLD, GOLD]
		"leg_l", "leg_r":
			return [TROUSERS, TROUSERS_LIGHT, TROUSERS_DARK]
		"boot_l", "boot_r":
			return [BOOTS, BOOTS_LIGHT, BOOTS_DARK]
	return [SKIN, SKIN_LIGHT, SKIN_DARK]


static func _draw_parts(img: Image, parts: Dictionary, dir: int, index: int) -> void:
	var order: Array = ["leg_l", "leg_r", "boot_l", "boot_r", "torso", "belt", "buckle", "neck", "face", "hair", "arm_l", "arm_r"]
	var part_id := 0
	for name in order:
		if not parts.has(name):
			continue
		part_id += 1
		var rect: Rect2i = parts[name]
		var tones: Array = _palette_for(name)
		var base: Color = tones[0]
		var light: Color = tones[1]
		var dark: Color = tones[2]
		var salt: int = part_id * 131 + dir * 17 + index
		_fill_part(img, rect, base, light, dark, salt)
		if name == "boot_l" or name == "boot_r":
			_boot_sole(img, rect, salt)
		if name == "face":
			_features(img, rect, dir, parts)
		if name == "hair":
			_hair_detail(img, rect, dir, salt)
		if name == "torso":
			_tunic_detail(img, rect, salt)


static func _fill_part(img: Image, rect: Rect2i, base: Color, light: Color, dark: Color, salt: int) -> void:
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		if y < 0 or y >= H:
			continue
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			if x < 0 or x >= W:
				continue
			var u: float = 0.5
			if rect.size.x > 1:
				u = float(x - rect.position.x) / float(rect.size.x - 1)
			var c: Color = base
			if u < 0.33:
				c = light
			elif u > 0.66:
				c = dark
			if y == rect.position.y:
				c = c.lerp(light, 0.35)
			if y == rect.position.y + rect.size.y - 1:
				c = c.lerp(dark, 0.25)
			var grain: float = 0.94 + _hash01(x, y, salt) * 0.12
			img.set_pixel(x, y, Color(c.r * grain, c.g * grain, c.b * grain, 1.0))


static func _boot_sole(img: Image, rect: Rect2i, salt: int) -> void:
	var y: int = rect.position.y + rect.size.y - 1
	for x in range(rect.position.x, rect.position.x + rect.size.x):
		if x < 0 or x >= W or y < 0 or y >= H:
			continue
		var grain: float = 0.94 + _hash01(x, y, salt + 7) * 0.12
		img.set_pixel(x, y, Color(BOOTS_DARK.r * grain, BOOTS_DARK.g * grain, BOOTS_DARK.b * grain, 1.0))


static func _solid(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= W or y >= H:
		return
	if img.get_pixel(x, y).a <= 0.0:
		return
	img.set_pixel(x, y, c)


static func _features(img: Image, face: Rect2i, dir: int, parts: Dictionary) -> void:
	if dir == D_N or dir == D_NE or dir == D_NW:
		return
	if dir == D_E or dir == D_W:
		var ex: int = face.position.x + int(float(face.size.x) * 0.62)
		var ey: int = face.position.y + 2
		_solid(img, ex, ey, EYE)
		_solid(img, ex, ey + 1, EYE)
		_solid(img, ex, ey, EYE_GLINT)
		_solid(img, face.position.x + face.size.x - 1, face.position.y + 3, SKIN_DARK)
		return
	var ey2: int = face.position.y + 2
	var lx: int = face.position.x + 2
	var rx: int = face.position.x + face.size.x - 4
	for dy in range(0, 2):
		_solid(img, lx, ey2 + dy, EYE)
		_solid(img, lx + 1, ey2 + dy, EYE)
		_solid(img, rx, ey2 + dy, EYE)
		_solid(img, rx + 1, ey2 + dy, EYE)
	_solid(img, lx, ey2, EYE_GLINT)
	_solid(img, rx, ey2, EYE_GLINT)
	var mx: int = face.position.x + int(face.size.x * 0.5) - 1
	var my: int = face.position.y + face.size.y - 2
	_solid(img, mx, my, SKIN_DARK)
	_solid(img, mx + 1, my, SKIN_DARK)
	if parts.has("hair"):
		var hair: Rect2i = parts["hair"]
		_solid(img, face.position.x, face.position.y, HAIR_DARK)
		_solid(img, face.position.x + face.size.x - 1, face.position.y, HAIR_DARK)
		_solid(img, hair.position.x + 1, hair.position.y + hair.size.y - 1, HAIR_DARK)


static func _hair_detail(img: Image, hair: Rect2i, dir: int, salt: int) -> void:
	for i in range(3):
		var y: int = hair.position.y + 2 + i * 2
		var x0: int = hair.position.x + 1
		if dir == D_N or dir == D_NE or dir == D_NW:
			x0 = hair.position.x + 2 + i
		for x in range(x0, mini(x0 + 4, hair.position.x + hair.size.x - 1)):
			_solid(img, x, y, HAIR_DARK)
	_solid(img, hair.position.x + 1, hair.position.y + 1, HAIR_LIGHT)
	_solid(img, hair.position.x + 2, hair.position.y + 1, HAIR_LIGHT)


static func _tunic_detail(img: Image, torso: Rect2i, salt: int) -> void:
	var y: int = torso.position.y + torso.size.y - 3
	for x in range(torso.position.x + 1, torso.position.x + torso.size.x - 1):
		var wave: float = _hash01(x, 3, salt + 11)
		if wave < 0.45:
			_solid(img, x, y, TUNIC_DARK)
	_solid(img, torso.position.x + 1, torso.position.y + 1, TUNIC_LIGHT)


static func _outline_pass(img: Image) -> void:
	var mask := PackedByteArray()
	mask.resize(W * H)
	for y in range(H):
		for x in range(W):
			if img.get_pixel(x, y).a > 0.0:
				mask[y * W + x] = 1
	for y in range(H):
		for x in range(W):
			if mask[y * W + x] != 0:
				continue
			var hit: bool = false
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if ox == 0 and oy == 0:
						continue
					var nx: int = x + ox
					var ny: int = y + oy
					if nx < 0 or ny < 0 or nx >= W or ny >= H:
						continue
					if mask[ny * W + nx] == 1:
						hit = true
				if hit:
					break
			if hit:
				img.set_pixel(x, y, OUTLINE)


static func _hash01(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393) ^ (y * 668265263) ^ (salt * 1274126177)
	h = (h ^ (h >> 13)) * 1103515245
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0




