class_name TileGenerator
extends RefCounted

# Procedural tile art. Textures are built once per session from Constants.PALETTES,
# so the world needs no image files. Every detail pixel comes from an integer hash
# instead of RNG state, so a tile type renders identically in every session.

const TOP_W := Constants.TILE_W
const TOP_H := Constants.TILE_H
const HALF_W := 32.0
const HALF_H := 16.0
const SIDE_W := Constants.TILE_W
const SIDE_H := 64
const WALL_DEPTH := 48
const WALL_MIN_PX := 6
const WALL_MAX_PX := 48
const VARIANTS := 3

const OUTLINE := Color(0.102, 0.102, 0.180, 1.0)

const TYPES := [
	Constants.T_GRASS, Constants.T_DIRT, Constants.T_STONE, Constants.T_SAND,
	Constants.T_SNOW, Constants.T_WOOD, Constants.T_LEAVES, Constants.T_WATER,
	Constants.T_GRAVEL, Constants.T_ROCK, Constants.T_ROAD, Constants.T_COPPER,
	Constants.T_IRON, Constants.T_GOLD, Constants.T_CRYSTAL, Constants.T_OBSIDIAN,
	Constants.T_BEDROCK, Constants.T_MOSS_STONE, Constants.T_DARK_STONE,
	Constants.T_DEEP_STONE, Constants.T_CAVE_GRAVEL, Constants.T_GLOW_MUSHROOM,
	Constants.T_CRYSTAL_FORMATION, Constants.T_LAVA,
	Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED, Constants.T_GOLD_EXPOSED,
	Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED,
]

static var _tops: Dictionary = {}
static var _sides: Dictionary = {}
static var _built: bool = false


# ============================================================
#	Public
# ============================================================

static func build() -> void:
	if _built:
		return
	var started := Time.get_ticks_msec()
	for entry in TYPES:
		var tile: int = entry
		var tops: Array = []
		var sides: Array = []
		for variant in VARIANTS:
			tops.append(ImageTexture.create_from_image(_build_top(tile, variant)))
			sides.append(ImageTexture.create_from_image(_build_side(tile, variant)))
		_tops[tile] = tops
		_sides[tile] = sides
	_built = true
	print("[Vortex] tiles: %d types x %d variants = %d textures in %d ms" % [
		TYPES.size(), VARIANTS, TYPES.size() * VARIANTS * 2, Time.get_ticks_msec() - started,
	])


static func top_texture(tile: int, variant: int) -> Texture2D:
	return _fetch(_tops, tile, variant)


static func side_texture(tile: int, variant: int) -> Texture2D:
	return _fetch(_sides, tile, variant)


static func variant_for(x: int, y: int) -> int:
	return mini(int(_hash01(x, y, 91) * float(VARIANTS)), VARIANTS - 1)


static func wall_px_for(drop: int) -> int:
	# One Z step overlaps the tile in front by 2px; every further step opens 14px.
	var needed := WALL_MIN_PX + maxi(drop - 1, 0) * Constants.TILE_ELEV
	return clampi(needed, WALL_MIN_PX, WALL_MAX_PX)


static func _fetch(store: Dictionary, tile: int, variant: int) -> Texture2D:
	var list: Array = store.get(tile, [])
	if list.is_empty():
		return null
	var tex: Texture2D = list[variant % VARIANTS]
	return tex


# ============================================================
#	Hash and pixel helpers
# ============================================================

static func _hash01(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393) ^ (y * 668265263) ^ (salt * 1274126177)
	h = (h ^ (h >> 13)) * 1103515245
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


static func _rnd(a: int, b: int, salt: int, lo: int, hi: int) -> int:
	var span := hi - lo + 1
	return clampi(lo + int(_hash01(a, b, salt) * float(span)), lo, hi)


static func _in_diamond(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= TOP_W or y >= TOP_H:
		return false
	var dx := absf(float(x) + 0.5 - HALF_W) / HALF_W
	var dy := absf(float(y) + 0.5 - HALF_H) / HALF_H
	return dx + dy <= 1.0


static func _inside_face(x: int, y: int, margin: int) -> bool:
	for my in range(-margin, margin + 1):
		for mx in range(-margin, margin + 1):
			if not _in_diamond(x + mx, y + my):
				return false
	return true


static func _px(img: Image, x: int, y: int, color: Color) -> void:
	if not _in_diamond(x, y):
		return
	img.set_pixel(x, y, color)


static func _blob(img: Image, cx: int, cy: int, r: int, color: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if absi(x - cx) + absi(y - cy) > r:
				continue
			_px(img, x, y, color)


static func _blade(img: Image, x: int, y: int, height: int, lean: int, color: Color) -> void:
	for i in height:
		_px(img, x + (i / 2) * lean, y - i, color)


static func _line(img: Image, x: int, y: int, length: int, step_x: int, step_y: int, color: Color) -> void:
	for i in length:
		_px(img, x + step_x * i, y + step_y * i, color)


static func _brick(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for by in range(y, y + h):
		for bx in range(x, x + w):
			_px(img, bx, by, color)


static func _crack(img: Image, x: int, y: int, length: int, salt: int, color: Color) -> void:
	var cx := x
	var cy := y
	for i in length:
		_px(img, cx, cy, color)
		var roll := _hash01(cx, cy, salt)
		if roll < 0.4:
			cx += 1
		elif roll < 0.7:
			cx -= 1
		else:
			cy += 1


# ============================================================
#	Faces
# ============================================================

static func _is_ore(tile: int) -> bool:
	match tile:
		Constants.T_COPPER, Constants.T_IRON, Constants.T_GOLD, Constants.T_CRYSTAL, Constants.T_OBSIDIAN:
			return true
		# The exposed variants paint over the stone body, so they want the same
		# grey base as a buried vein rather than their own tinted palette.
		Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED, Constants.T_GOLD_EXPOSED, Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED:
			return true
	return false


# Emissive cave tiles keep their own hue instead of borrowing stone's grey.
static func _is_glow(tile: int) -> bool:
	match tile:
		Constants.T_GLOW_MUSHROOM, Constants.T_CRYSTAL_FORMATION, Constants.T_LAVA:
			return true
	return false


static func _base_color(tile: int) -> Color:
	if _is_ore(tile):
		return Constants.top_color(Constants.T_STONE)
	return Constants.top_color(tile)


static func _base_side_color(tile: int) -> Color:
	if _is_ore(tile):
		return Constants.side_color(Constants.T_STONE)
	return Constants.side_color(tile)


static func _build_top(tile: int, variant: int) -> Image:
	var img := Image.create(TOP_W, TOP_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base := _base_color(tile)
	var salt := 977 * tile + 7 + 1009 * variant
	_face(img, base, salt)
	_detail(img, tile, salt)
	return img


static func _face(img: Image, base: Color, salt: int) -> void:
	for y in TOP_H:
		var t := absf(float(y) + 0.5 - HALF_H) / HALF_H
		var half_w := HALF_W * (1.0 - t)
		var x0 := TOP_W / 2 - int(round(half_w))
		var w := maxi(int(round(half_w * 2.0)), 1)
		for x in range(x0, x0 + w):
			var shade := 0.90 + _hash01(x, y, salt) * 0.20
			img.set_pixel(x, y, Color(base.r * shade, base.g * shade, base.b * shade, 1.0))
		img.set_pixel(x0, y, OUTLINE)
		img.set_pixel(x0 + w - 1, y, OUTLINE)


static func _build_side(tile: int, variant: int) -> Image:
	var img := Image.create(SIDE_W, SIDE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base := _base_side_color(tile)
	var left_face := base
	var right_face := base.darkened(0.18)
	var streak := base.darkened(0.30)
	var salt := 977 * tile + 31 + 1009 * variant
	# Emissive tiles keep a bright band at the top of the wall so a mushroom
	# cluster or lava pool still reads once the depth curve has dimmed it.
	var glow := Color(0, 0, 0, 0)
	if _is_glow(tile):
		glow = base.lightened(0.35)
	for x in SIDE_W:
		var top_y := _v_top(x)
		var y0 := int(ceil(top_y))
		var y1 := mini(int(floor(top_y + float(WALL_DEPTH))), SIDE_H - 1)
		if y1 < y0:
			continue
		var face := left_face
		if x >= SIDE_W / 2:
			face = right_face
		img.fill_rect(Rect2i(x, y0, 1, y1 - y0 + 1), face)
		if _is_glow(tile):
			var band := mini(y0 + 3, y1)
			for y in range(y0, band + 1):
				img.set_pixel(x, y, glow)
		if x == 0 or x == SIDE_W - 1:
			for y in range(y0, y1 + 1):
				img.set_pixel(x, y, OUTLINE)
		if _hash01(x, 1, salt) < 0.35:
			var streak_px := 3 + int(_hash01(x, 2, salt) * 20.0)
			var streak_end := mini(y0 + 2 + streak_px, y1)
			for y in range(y0 + 2, streak_end):
				img.set_pixel(x, y, streak)
	return img


static func _v_top(x: int) -> float:
	return HALF_H - absf(float(x) + 0.5 - HALF_W) * 0.5


# ============================================================
#	Detail patterns
# ============================================================

static func _detail(img: Image, tile: int, salt: int) -> void:
	match tile:
		Constants.T_GRASS:
			_detail_blades(img, Constants.top_color(Constants.T_GRASS), salt, 22)
			_detail_patches(img, Constants.top_color(Constants.T_GRASS).darkened(0.14), salt, 3)
		Constants.T_LEAVES:
			_detail_blades(img, Constants.top_color(Constants.T_LEAVES), salt, 26)
			_detail_patches(img, Constants.top_color(Constants.T_LEAVES).darkened(0.20), salt, 4)
		Constants.T_DIRT:
			_detail_pebbles(img, Constants.top_color(Constants.T_DIRT), salt, 8)
			_detail_patches(img, Constants.top_color(Constants.T_DIRT).darkened(0.15), salt, 3)
		Constants.T_STONE:
			_detail_stone(img, salt)
		Constants.T_ROCK:
			_detail_rock(img, salt)
		Constants.T_GRAVEL:
			_detail_gravel(img, salt)
		Constants.T_SAND:
			_detail_sand(img, salt)
		Constants.T_SNOW:
			_detail_snow(img, salt)
		Constants.T_WOOD:
			_detail_wood(img, salt)
		Constants.T_WATER:
			_detail_water(img, salt)
		Constants.T_ROAD:
			_detail_road(img, salt)
		Constants.T_BEDROCK:
			_detail_bedrock(img, salt)
		Constants.T_COPPER, Constants.T_IRON, Constants.T_GOLD, Constants.T_CRYSTAL, Constants.T_OBSIDIAN:
			_detail_ore(img, Constants.top_color(tile), salt)
		Constants.T_COPPER_EXPOSED:
			_detail_exposed_ore(img, Constants.top_color(Constants.T_COPPER), salt)
		Constants.T_IRON_EXPOSED:
			_detail_exposed_ore(img, Constants.top_color(Constants.T_IRON), salt)
		Constants.T_GOLD_EXPOSED:
			_detail_exposed_ore(img, Constants.top_color(Constants.T_GOLD), salt)
		Constants.T_CRYSTAL_EXPOSED:
			_detail_exposed_ore(img, Constants.top_color(Constants.T_CRYSTAL), salt)
		Constants.T_OBSIDIAN_EXPOSED:
			_detail_exposed_ore(img, Constants.top_color(Constants.T_OBSIDIAN), salt)
		Constants.T_MOSS_STONE:
			_detail_moss_stone(img, salt)
		Constants.T_DARK_STONE:
			_detail_veined_stone(img, Constants.T_DARK_STONE, salt, 4, 0.30)
		Constants.T_DEEP_STONE:
			_detail_veined_stone(img, Constants.T_DEEP_STONE, salt, 6, 0.22)
		Constants.T_CAVE_GRAVEL:
			_detail_cave_gravel(img, salt)
		Constants.T_GLOW_MUSHROOM:
			_detail_glow_mushroom(img, salt)
		Constants.T_CRYSTAL_FORMATION:
			_detail_crystal_formation(img, salt)
		Constants.T_LAVA:
			_detail_lava(img, salt)


static func _detail_blades(img: Image, base: Color, salt: int, count: int) -> void:
	var light := base.lightened(0.20)
	var dark := base.darkened(0.25)
	for i in count:
		var px := _rnd(i, 10, salt, 5, TOP_W - 6)
		var py := _rnd(i, 11, salt, 8, TOP_H - 8)
		if not _inside_face(px, py, 2):
			continue
		var height := 3 + _rnd(i, 12, salt, 0, 2)
		var lean := -1
		if _hash01(i, 13, salt) >= 0.5:
			lean = 1
		var color := light
		if _hash01(i, 14, salt) >= 0.6:
			color = dark
		_blade(img, px, py, height, lean, color)


static func _detail_patches(img: Image, color: Color, salt: int, count: int) -> void:
	for i in count:
		var px := _rnd(i, 20, salt, 9, TOP_W - 9)
		var py := _rnd(i, 21, salt, 9, TOP_H - 9)
		_blob(img, px, py, 2 + _rnd(i, 22, salt, 0, 1), color)


static func _detail_pebbles(img: Image, base: Color, salt: int, count: int) -> void:
	var light := base.lightened(0.18)
	var shade := base.darkened(0.30)
	for i in count:
		var px := _rnd(i, 30, salt, 5, TOP_W - 6)
		var py := _rnd(i, 31, salt, 7, TOP_H - 7)
		if not _inside_face(px, py, 2):
			continue
		_px(img, px, py, light)
		_px(img, px + 1, py, light)
		_px(img, px, py + 1, shade)


static func _detail_stone(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_STONE)
	var crack := base.darkened(0.35)
	var fleck := base.lightened(0.20)
	for i in 5:
		_crack(img, _rnd(i, 40, salt, 8, TOP_W - 8), _rnd(i, 41, salt, 9, TOP_H - 9), 4 + _rnd(i, 42, salt, 0, 5), salt + i, crack)
	for i in 3:
		_px(img, _rnd(i, 43, salt, 10, TOP_W - 10), _rnd(i, 44, salt, 11, TOP_H - 11), fleck)


static func _detail_rock(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_ROCK)
	var crack := base.darkened(0.35)
	var fleck := base.lightened(0.20)
	var warm := base.lerp(Color(0.54, 0.44, 0.29), 0.30)
	for i in 4:
		_crack(img, _rnd(i, 50, salt, 8, TOP_W - 8), _rnd(i, 51, salt, 9, TOP_H - 9), 6 + _rnd(i, 52, salt, 0, 8), salt + i, crack)
	for i in 4:
		_px(img, _rnd(i, 53, salt, 10, TOP_W - 10), _rnd(i, 54, salt, 11, TOP_H - 11), fleck)
	_detail_patches(img, warm, salt, 2)


static func _detail_gravel(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_GRAVEL)
	var tones := [base.lightened(0.12), base, base.darkened(0.18)]
	for i in 40:
		var px := _rnd(i, 60, salt, 4, TOP_W - 6)
		var py := _rnd(i, 61, salt, 6, TOP_H - 6)
		var c: Color = tones[_rnd(i, 62, salt, 0, 2)]
		_px(img, px, py, c)
		_px(img, px + 1, py, c)


static func _detail_sand(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_SAND)
	var speck := base.lightened(0.10)
	var ripple := base.darkened(0.10)
	for i in 26:
		_px(img, _rnd(i, 70, salt, 6, TOP_W - 6), _rnd(i, 71, salt, 8, TOP_H - 8), speck)
	for i in 3:
		_line(img, _rnd(i, 72, salt, 6, TOP_W - 20), _rnd(i, 73, salt, 8, TOP_H - 8), 12, 2, 1, ripple)


static func _detail_snow(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_SNOW)
	var shadow := base.lerp(Color(0.56, 0.69, 0.85), 0.40)
	for i in 4:
		_blob(img, _rnd(i, 80, salt, 10, TOP_W - 10), _rnd(i, 81, salt, 14, TOP_H - 14), 3 + _rnd(i, 82, salt, 0, 1), shadow)
	for i in 5:
		_px(img, _rnd(i, 83, salt, 8, TOP_W - 8), _rnd(i, 84, salt, 10, TOP_H - 10), Color(1, 1, 1))


static func _detail_wood(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_WOOD)
	var grain := base.darkened(0.25)
	var knot := base.darkened(0.35)
	for i in 5:
		_line(img, _rnd(i, 90, salt, 6, TOP_W - 26), _rnd(i, 91, salt, 10, TOP_H - 12), 10 + _rnd(i, 92, salt, 0, 8), 2, 1, grain)
	_blob(img, _rnd(0, 93, salt, 12, TOP_W - 12), _rnd(0, 94, salt, 12, TOP_H - 12), 2, knot)
	_px(img, _rnd(0, 95, salt, 14, TOP_W - 14), _rnd(0, 96, salt, 14, TOP_H - 14), base.lightened(0.15))


static func _detail_water(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_WATER)
	var wave := base.darkened(0.15)
	var gleam := base.lightened(0.18)
	for i in 3:
		_line(img, _rnd(i, 100, salt, 6, TOP_W - 24), _rnd(i, 101, salt, 8, TOP_H - 8), 4 + _rnd(i, 102, salt, 0, 6), 2, 1, wave)
	for i in 4:
		_px(img, _rnd(i, 103, salt, 8, TOP_W - 8), _rnd(i, 104, salt, 10, TOP_H - 10), gleam)


static func _detail_road(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_ROAD)
	var dark := base.darkened(0.12)
	var mortar := base.darkened(0.30)
	var row := 0
	for y in range(4, TOP_H - 4, 4):
		var offset := 0
		if row % 2 == 1:
			offset = 4
		for x in range(2 + offset, TOP_W - 4, 8):
			var shade := dark
			if _hash01(x, y, salt) < 0.5:
				shade = base
			_brick(img, x, y, 8, 4, shade)
			_brick(img, x, y, 8, 1, mortar)
		row += 1


static func _detail_ore(img: Image, metal: Color, salt: int) -> void:
	var crack := Constants.top_color(Constants.T_STONE).darkened(0.35)
	var light := metal.lightened(0.24)
	for i in 4:
		_crack(img, _rnd(i, 110, salt, 8, TOP_W - 8), _rnd(i, 111, salt, 9, TOP_H - 9), 4 + _rnd(i, 112, salt, 0, 5), salt + i, crack)
	for i in 5:
		var px := _rnd(i, 113, salt, 8, TOP_W - 8)
		var py := _rnd(i, 114, salt, 8, TOP_H - 8)
		if not _inside_face(px, py, 3):
			continue
		_blob(img, px, py, 1 + _rnd(i, 115, salt, 0, 1), metal)
		_px(img, px - 1, py - 1, light)


# An exposed vein is the stone body with the metal breaking through the surface:
# the same fracture language as _detail_ore, but the ore reads as horizontal
# streaks with a lit edge rather than as blobs sitting inside the rock.
static func _detail_exposed_ore(img: Image, metal: Color, salt: int) -> void:
	var crack := Constants.top_color(Constants.T_STONE).darkened(0.35)
	var light := metal.lightened(0.30)
	var shadow := metal.darkened(0.35)
	for i in 3:
		_crack(img, _rnd(i, 200, salt, 8, TOP_W - 8), _rnd(i, 201, salt, 9, TOP_H - 9), 5 + _rnd(i, 202, salt, 0, 6), salt + i, crack)
	for i in 4:
		var px := _rnd(i, 203, salt, 8, TOP_W - 13)
		var py := _rnd(i, 204, salt, 10, TOP_H - 10)
		if not _inside_face(px, py, 3):
			continue
		var length := 4 + _rnd(i, 205, salt, 0, 5)
		_line(img, px, py, length, 1, 0, shadow)
		_line(img, px, py - 1, length, 1, 0, metal)
		_px(img, px + length, py - 1, light)
	_px(img, _rnd(0, 206, salt, 14, TOP_W - 14), _rnd(0, 207, salt, 14, TOP_H - 14), light)
	_px(img, _rnd(1, 208, salt, 12, TOP_W - 12), _rnd(1, 209, salt, 15, TOP_H - 12), light)


static func _detail_bedrock(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_BEDROCK)
	var lighter := base.lightened(0.10)
	var darker := base.darkened(0.20)
	var crack := base.darkened(0.40)
	for i in 6:
		var color := darker
		if _hash01(i, 122, salt) < 0.5:
			color = lighter
		_brick(img, _rnd(i, 120, salt, 8, TOP_W - 16), _rnd(i, 121, salt, 10, TOP_H - 10), 5 + _rnd(i, 123, salt, 0, 3), 3 + _rnd(i, 124, salt, 0, 2), color)
	for i in 4:
		_crack(img, _rnd(i, 125, salt, 8, TOP_W - 8), _rnd(i, 126, salt, 9, TOP_H - 9), 5, salt + i, crack)


# Cave stone: same fracture language as surface stone, tinted by the palette
# entry so dark and deep stone read as colder and older rather than just dimmer.
static func _detail_veined_stone(img: Image, tile: int, salt: int, cracks: int, fleck_count: int) -> void:
	var base := Constants.top_color(tile)
	var crack := base.darkened(0.35)
	var fleck := base.lightened(0.20)
	for i in cracks:
		_crack(img, _rnd(i, 130, salt, 8, TOP_W - 8), _rnd(i, 131, salt, 9, TOP_H - 9), 5 + _rnd(i, 132, salt, 0, 6), salt + i, crack)
	for i in fleck_count:
		_px(img, _rnd(i, 133, salt, 10, TOP_W - 10), _rnd(i, 134, salt, 11, TOP_H - 11), fleck)


static func _detail_moss_stone(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_MOSS_STONE)
	var stone := Constants.top_color(Constants.T_DARK_STONE)
	var crack := stone.darkened(0.30)
	var moss := base.lightened(0.16)
	var moss_dark := base.darkened(0.20)
	for i in 4:
		_crack(img, _rnd(i, 140, salt, 8, TOP_W - 8), _rnd(i, 141, salt, 9, TOP_H - 9), 4 + _rnd(i, 142, salt, 0, 5), salt + i, crack)
	for i in 6:
		var px := _rnd(i, 143, salt, 7, TOP_W - 7)
		var py := _rnd(i, 144, salt, 8, TOP_H - 8)
		if not _inside_face(px, py, 2):
			continue
		var r := 2 + _rnd(i, 145, salt, 0, 2)
		_blob(img, px, py, r, moss)
		_blob(img, px, py - 1, maxi(r - 1, 1), moss_dark)


static func _detail_cave_gravel(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_CAVE_GRAVEL)
	var tones := [base.lightened(0.14), base, base.darkened(0.22)]
	for i in 46:
		var px := _rnd(i, 150, salt, 4, TOP_W - 6)
		var py := _rnd(i, 151, salt, 6, TOP_H - 6)
		if not _inside_face(px, py, 1):
			continue
		var c: Color = tones[_rnd(i, 152, salt, 0, 2)]
		_blob(img, px, py, 1 + _rnd(i, 153, salt, 0, 1), c)
		_px(img, px, py - 1, base.lightened(0.22))


static func _detail_glow_mushroom(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_GLOW_MUSHROOM)
	var gill := Color(0.98, 0.86, 0.62)
	var spot := base.darkened(0.42)
	var rim := base.lightened(0.24)
	for i in 5:
		var px := _rnd(i, 160, salt, 7, TOP_W - 7)
		var py := _rnd(i, 161, salt, 8, TOP_H - 8)
		if not _inside_face(px, py, 2):
			continue
		_blob(img, px, py, 1 + _rnd(i, 162, salt, 0, 1), spot)
		_px(img, px, py - 1, rim)
	_detail_patches(img, gill, salt, 3)


static func _detail_crystal_formation(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_CRYSTAL_FORMATION)
	var deep := base.darkened(0.40)
	var hot := base.lightened(0.28)
	var shards := 5
	for i in shards:
		var px := _rnd(i, 170, salt, 9, TOP_W - 9)
		var py := _rnd(i, 171, salt, 10, TOP_H - 9)
		if not _inside_face(px, py, 2):
			continue
		var height := 4 + _rnd(i, 172, salt, 0, 4)
		_line(img, px, py, height, 0, -1, deep)
		_px(img, px + 1, py, base)
		_px(img, px + 1, py - height + 1, hot)


static func _detail_lava(img: Image, salt: int) -> void:
	var base := Constants.top_color(Constants.T_LAVA)
	var crust := base.darkened(0.58)
	var hot := Color(1.0, 0.85, 0.42)
	for i in 7:
		_crack(img, _rnd(i, 180, salt, 7, TOP_W - 7), _rnd(i, 181, salt, 8, TOP_H - 8), 5 + _rnd(i, 182, salt, 0, 6), salt + i, crust)
	for i in 4:
		var px := _rnd(i, 183, salt, 7, TOP_W - 7)
		var py := _rnd(i, 184, salt, 8, TOP_H - 8)
		if not _inside_face(px, py, 2):
			continue
		_blob(img, px, py, 1 + _rnd(i, 185, salt, 0, 1), hot)
