class_name TreeLayer
extends Node2D

# ============================================================
#	Tree layer — upright trees with Y-sorting and shadows
# ============================================================
#	For each tree:
#	  - A shadow ellipse on the ground below the base
#	  - A trunk sprite (brown)
#	  - A canopy sprite (green, varies by type)
#	  - Node Y position = tile base center → YSort handles ordering
# ============================================================

enum Kind { OAK, PINE, PALM, DEAD }

const TREE_COUNT_FACTOR := 0.08	  # ~8% of eligible grass tiles get a tree
const SHADOW_COLOR := Color(0, 0, 0, 0.28)

# Texture caches — built once, reused for every tree
static var _tex_trunk_oak: Texture2D
static var _tex_trunk_pine: Texture2D
static var _tex_trunk_palm: Texture2D
static var _tex_trunk_dead: Texture2D
static var _tex_canopy_oak: Texture2D
static var _tex_canopy_pine: Texture2D
static var _tex_canopy_palm: Texture2D
static var _tex_canopy_dead: Texture2D
static var _tex_shadow: Texture2D
static var _tex_ready := false

var heightmap: Heightmap
var rng: RandomNumberGenerator
var trees: Array = []  # list of Node2D, stored for potential unload


func _ready() -> void:
	y_sort_enabled = true


func setup(hm: Heightmap, seed_val: int) -> void:
	heightmap = hm
	rng = RandomNumberGenerator.new()
	rng.seed = seed_val + 9001
	_ensure_textures()
	_generate_trees()


# ============================================================
#	Public
# ============================================================

func clear_all() -> void:
	for t in trees:
		if is_instance_valid(t):
			t.queue_free()
	trees.clear()


# ============================================================
#	Generation
# ============================================================

func _generate_trees() -> void:
	clear_all()
	for y in heightmap.height:
		for x in heightmap.width:
			var tile := heightmap.get_tile(x, y)
			if tile != Constants.T_GRASS and tile != Constants.T_SNOW:
				continue

			# Don't cluster — check that no neighbor already has a tree
			var skip := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					if _has_tree_at(x + dx, y + dy):
						skip = true
						break
				if skip:
					break
			if skip:
				continue

			if rng.randf() > TREE_COUNT_FACTOR:
				continue

			var biome := heightmap.get_biome(x, y)
			var kind := _pick_kind(biome, tile)
			_spawn_tree(x, y, kind)


func _has_tree_at(x: int, y: int) -> bool:
	# Cheap check — look through existing trees
	for t in trees:
		if not is_instance_valid(t):
			continue
		if int(t.get_meta("cell_x", -9999)) == x and int(t.get_meta("cell_y", -9999)) == y:
			return true
	return false


func _pick_kind(biome: int, tile: int) -> int:
	if tile == Constants.T_SNOW or biome == 3:
		return Kind.PINE
	if biome == 2:
		return Kind.DEAD
	if biome == 1:
		return Kind.OAK
	# Plains — mix oak and pine
	return Kind.OAK if rng.randf() < 0.65 else Kind.PINE


func _spawn_tree(x: int, y: int, kind: int) -> void:
	var h := heightmap.get_height(x, y)
	var base := Constants.iso_to_screen(x, y, h)

	var node := Node2D.new()
	node.position = base
	node.set_meta("cell_x", x)
	node.set_meta("cell_y", y)

	# Shadow — flat ellipse, drawn as a wide thin sprite offset below the trunk
	var shadow := Sprite2D.new()
	shadow.texture = _tex_shadow
	shadow.position = Vector2(0, 0)
	shadow.z_index = -1
	shadow.modulate = SHADOW_COLOR
	shadow.scale = Vector2(rng.randf_range(0.9, 1.2), 1.0)
	node.add_child(shadow)

	# Trunk
	var trunk_tex := _trunk_tex_for(kind)
	var trunk := Sprite2D.new()
	trunk.texture = trunk_tex
	# Offset so the base of the trunk sits at the tree's origin
	trunk.position = Vector2(0, -float(trunk_tex.get_height()) * 0.5)
	trunk.scale = Vector2(rng.randf_range(0.9, 1.15), rng.randf_range(0.9, 1.15))
	node.add_child(trunk)

	# Canopy
	var canopy_tex := _canopy_tex_for(kind)
	var canopy := Sprite2D.new()
	canopy.texture = canopy_tex
	var trunk_h := float(trunk_tex.get_height()) * trunk.scale.y
	var canopy_offset_y := -trunk_h - float(canopy_tex.get_height()) * 0.35
	canopy.position = Vector2(0, canopy_offset_y)
	canopy.scale = Vector2(rng.randf_range(0.85, 1.15), rng.randf_range(0.85, 1.15))
	# Flip canopy horizontally for variety
	if rng.randf() < 0.5:
		canopy.scale.x *= -1.0
	node.add_child(canopy)

	add_child(node)
	trees.append(node)


# ============================================================
#	Texture generation (once per game run)
# ============================================================

func _ensure_textures() -> void:
	if _tex_ready:
		return
	_tex_shadow = _make_shadow_texture(48, 18)
	_tex_trunk_oak = _make_trunk_texture(8, 40, Color(0.32, 0.22, 0.14))
	_tex_trunk_pine = _make_trunk_texture(6, 56, Color(0.26, 0.18, 0.12))
	_tex_trunk_palm = _make_trunk_texture(7, 48, Color(0.44, 0.34, 0.22))
	_tex_trunk_dead = _make_trunk_texture(6, 36, Color(0.30, 0.28, 0.26))

	_tex_canopy_oak = _make_canopy_texture(56, Color(0.24, 0.48, 0.20), Color(0.16, 0.34, 0.14))
	_tex_canopy_pine = _make_canopy_texture(48, Color(0.16, 0.34, 0.18), Color(0.10, 0.24, 0.12), true)
	_tex_canopy_palm = _make_canopy_texture(60, Color(0.30, 0.52, 0.22), Color(0.20, 0.38, 0.16), false, true)
	_tex_canopy_dead = _make_canopy_texture(32, Color(0.40, 0.36, 0.30), Color(0.28, 0.24, 0.20))
	_tex_ready = true


func _trunk_tex_for(kind: int) -> Texture2D:
	match kind:
		Kind.OAK: return _tex_trunk_oak
		Kind.PINE: return _tex_trunk_pine
		Kind.PALM: return _tex_trunk_palm
		_: return _tex_trunk_dead


func _canopy_tex_for(kind: int) -> Texture2D:
	match kind:
		Kind.OAK: return _tex_canopy_oak
		Kind.PINE: return _tex_canopy_pine
		Kind.PALM: return _tex_canopy_palm
		_: return _tex_canopy_dead


func _make_trunk_texture(w: int, h: int, base_color: Color) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark := base_color.darkened(0.25)
	var light := base_color.lightened(0.15)
	for y in h:
		# Slight taper — trunk is narrower at the top
		var t := float(y) / float(h - 1)
		var half_w := (1.0 - t * 0.15) * float(w) * 0.5
		var cx := float(w) * 0.5
		for x in w:
			var dx := absf(float(x) - cx + 0.5)
			if dx > half_w:
				continue
			var side := dx / half_w	 # 0 center, 1 edge
			var c := base_color
			if side > 0.65:
				c = dark
			elif side < 0.35:
				c = light
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_canopy_texture(diameter: int, base_color: Color, dark_color: Color, conical := false, spiky := false) -> Texture2D:
	var size := diameter
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(size) * 0.5
	var cy := float(size) * 0.5
	var r := float(size) * 0.5 - 1.0

	for y in size:
		for x in size:
			var dx := float(x) - cx + 0.5
			var dy := float(y) - cy + 0.5
			var dist := sqrt(dx * dx + dy * dy) / r

			var inside := false
			if conical:
				# Pine: cone shape — wide at bottom, narrow at top
				var ny := (float(y) - cy) / r  # -1 top, +1 bottom
				var width_at_y := (ny + 1.0) * 0.5	# 0 top, 1 bottom
				inside = absf(dx / r) <= width_at_y
			elif spiky:
				# Palm: 6 fronds radiating from center
				var ang := atan2(dy, dx)
				var lobes := 6.0
				var lobe := 0.65 + 0.35 * cos(ang * lobes)
				inside = dist <= lobe
			else:
				# Oak: roundish blob with some irregularity
				var wobble := 0.85 + 0.15 * sin(atan2(dy, dx) * 5.0)
				inside = dist <= wobble

			if not inside:
				continue

			# Shade: lighter on top-left (sun), darker on bottom-right
			var shade := clampf(0.5 + (dx * -0.35 + dy * -0.55) / r, 0.0, 1.0)
			var c := dark_color.lerp(base_color, shade)
			# Darken deep bottom
			if dy > r * 0.4:
				c = c.darkened(0.15)
			img.set_pixel(x, y, c)

	return ImageTexture.create_from_image(img)


func _make_shadow_texture(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var rx := float(w) * 0.5
	var ry := float(h) * 0.5
	for y in h:
		for x in w:
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var a := (1.0 - d) * 0.7
			img.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(img)