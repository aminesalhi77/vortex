class_name DecorLayer
extends Node2D

# ============================================================
#	Decor layer — small non-solid props scattered on the surface
# ============================================================
#	Props are added to entities_root rather than to this node so they take part
#	in that container's Y sort. Standing on a tile puts the prop's origin at the
#	same height as the player's feet, so Y sorting alone would not separate them;
#	the small negative z_index below is what puts props behind the player.
#
#	Grass tufts and flowers are colored per surface biome: each biome gets its
#	own tuft and flower colors.
# ============================================================

enum Kind { TUFT, FLOWER, PEBBLE, MUSHROOM, ROCK }

# Per-column spawn chance for each prop, rolled independently.
const CHANCE_TUFT := 0.30
const CHANCE_FLOWER := 0.15
const CHANCE_PEBBLE := 0.10
const CHANCE_MUSHROOM := 0.03
const CHANCE_ROCK := 0.04

# A prop belongs on a grass, sand or snow top tile.
const SURFACE_TILES := [
	Constants.T_GRASS, Constants.T_SAND, Constants.T_SNOW,
]

# Props sit behind the player (z_index 0) but in front of the world mesh,
# which main.gd puts at -10.
const PROP_Z := -1

# Distinct hash salts so two prop kinds on one column do not correlate.
const SALT_TUFT := 7201
const SALT_FLOWER := 7202
const SALT_PEBBLE := 7203
const SALT_MUSHROOM := 7204
const SALT_ROCK := 7205
const SALT_PICK := 7210
const SALT_JITTER := 7211

# Per-biome grass palettes: surface biomes each get unique tuft and flower colors.
const BIOME_GRASS_PALETTES: Dictionary = {
	"verdant": {"tuft": Color(0.34, 0.58, 0.24), "flower": Color(0.96, 0.86, 0.30)},
	"wildwood": {"tuft": Color(0.28, 0.50, 0.20), "flower": Color(0.94, 0.55, 0.22)},
	"dunes": {"tuft": Color(0.62, 0.56, 0.38), "flower": Color(0.88, 0.70, 0.30)},
	"frostreach": {"tuft": Color(0.88, 0.92, 0.96), "flower": Color(0.94, 0.96, 1.00)},
	"mirefen": {"tuft": Color(0.38, 0.42, 0.34), "flower": Color(0.70, 0.60, 0.40)},
	"crag": {"tuft": Color(0.44, 0.44, 0.48), "flower": Color(0.60, 0.60, 0.66)},
	"sky_islands": {"tuft": Color(0.38, 0.56, 0.38), "flower": Color(0.80, 0.90, 0.80)},
	"the_mouth": {"tuft": Color(0.30, 0.28, 0.34), "flower": Color(0.70, 0.50, 0.60)},
}

static var _tex_tuft_by_biome: Dictionary = {}
static var _tex_flower_by_biome: Dictionary = {}
static var _tex_pebble: Texture2D
static var _tex_mushroom: Texture2D
static var _tex_rock: Texture2D
static var _tex_ready := false

var world: WorldData
var chunk_manager: ChunkManager
var entities_root: Node2D

# column x -> array of prop nodes placed on it
var spawned: Dictionary = {}

# column x -> Z of the tile those props stand on. Placement is memoized in
# `spawned`, so without this the layer would never notice that the tile under a
# prop was dug out and the prop would hang in mid-air until the chunk unloaded.
var spawned_support_z: Dictionary = {}

# The Z band the world mesh is drawing this frame. The renderer owns this
# (WorldRenderer.view_z_min / view_z_max) and main.gd mirrors it in, so props
# standing outside the band are hidden rather than left floating in the void
# above a player who has dug down past the surface. Z increases upward, so
# view_band_min is the bottom of the band and view_band_max the top. The default
# spans the whole world, which culls nothing until the first band arrives.
var view_band_min: int = 0
var view_band_max: int = 1 << 20
var _band_dirty: bool = false

var _last_version: int = -1


func _ready() -> void:
	# Props parent themselves into entities_root, so this container does not
	# need to sort anything itself.
	y_sort_enabled = false
	# TreeLayer is ticked from main.gd. Self-ticking keeps the wire-in in
	# main.gd to construction alone; update() stays public either way.
	set_process(true)


func _process(_delta: float) -> void:
	# The editor's 2D view has no live world, so stay idle there.
	if Engine.is_editor_hint():
		return
	update()


func setup(world_ref: WorldData, manager_ref: ChunkManager, entities: Node2D, _seed_val: int) -> void:
	world = world_ref
	chunk_manager = manager_ref
	entities_root = entities
	_ensure_textures()


# Builds a named, set-up layer in one expression, so wiring it into main.gd
# is a single line rather than four.
static func new_with(world_ref: WorldData, manager_ref: ChunkManager, entities: Node2D, seed_val: int, layer_name: String) -> DecorLayer:
	var layer := DecorLayer.new()
	layer.name = layer_name
	layer.setup(world_ref, manager_ref, entities, seed_val)
	return layer


# Called every frame from main.gd
func update() -> void:
	if world == null or chunk_manager == null:
		return
	if chunk_manager.get_version() != _last_version:
		_last_version = chunk_manager.get_version()
		_spawn_around_player()
	# The band moves with the player every frame, independently of the chunk
	# set, so it is applied outside the version check above.
	if _band_dirty:
		_apply_band()


# Mirrors the renderer's cull band. Returns early when nothing moved so a still
# player does not walk every spawned prop each frame.
func set_view_band(band_min: int, band_max: int) -> void:
	if band_min == view_band_min and band_max == view_band_max:
		return
	view_band_min = band_min
	view_band_max = band_max
	_band_dirty = true


func _apply_band() -> void:
	_band_dirty = false
	for key in spawned.keys():
		var support_z: int = int(spawned_support_z.get(key, view_band_min))
		var in_band: bool = support_z >= view_band_min and support_z <= view_band_max
		var nodes: Array = spawned[key]
		for n in nodes:
			var node: Node = n
			if is_instance_valid(node):
				node.visible = in_band


# ============================================================
#	Spawn / despawn
# ============================================================

func _spawn_around_player() -> void:
	var loaded: Array = chunk_manager.get_loaded_chunks()

	# 1) Place props on columns not yet processed. Only the y = 0 slice is
	# scanned: the 2D world is a single vertical sheet, so the chunks that
	# matter are the ones covering that line, and the chunk row at y = 0.
	for coord in loaded:
		var c: Vector2i = coord
		if c.y != 0:
			continue
		var x0: int = c.x * Constants.CHUNK_X
		for lx in Constants.CHUNK_X:
			var wx := x0 + lx
			var key := Vector2i(wx, 0)
			if spawned.has(key):
				# A dug or placed tile changes the support under a memoized
				# column. Re-check it: still valid means skip, otherwise the
				# stale props are already freed and a fresh set is placed.
				if _revalidate(wx, 0, key):
					continue
			_try_place_at(wx, 0, key)

	# 2) Drop props on columns whose chunk is no longer loaded.
	var to_remove: Array = []
	for key in spawned.keys():
		var c := Vector2i(
			int(floor(float(key.x) / float(Constants.CHUNK_X))),
			int(floor(float(key.y) / float(Constants.CHUNK_Y))),
		)
		if not chunk_manager.is_chunk_loaded(c.x, c.y):
			to_remove.append(key)

	for key in to_remove:
		_free_column(key)


# True when the memoized props for this column are still standing on the tile
# they were placed on. Returns false — after clearing the stale entry — when the
# surface moved, so the caller falls through and spawns a fresh set.
func _revalidate(x: int, y: int, key: Vector2i) -> bool:
	var stored: int = int(spawned_support_z.get(key, -99999))
	if stored == world.get_top_solid_z(x, y):
		return true
	_free_column(key)
	return false


# Detach and free every prop on a column, then drop both bookkeeping entries.
# remove_child is explicit so a node is never left parented to entities_root
# while queue_free is still pending at the end of the frame.
func _free_column(key: Vector2i) -> void:
	if spawned.has(key):
		var nodes: Array = spawned[key]
		for n in nodes:
			var node: Node = n
			if not is_instance_valid(node):
				continue
			var parent := node.get_parent()
			if parent != null:
				parent.remove_child(node)
			node.queue_free()
	spawned.erase(key)
	spawned_support_z.erase(key)


func _try_place_at(x: int, y: int, key: Vector2i) -> void:
	var top_z: int = world.get_top_solid_z(x, y)
	if top_z <= 0:
		return
	var top_tile: int = world.get_tile(x, y, top_z)
	if not SURFACE_TILES.has(top_tile):
		return
	# Only decorate the open surface: if anything is stacked on the tile the
	# prop stands on, there is no room left to show it.
	if world.get_tile(x, y, top_z + 1) != Constants.T_AIR:
		return

	# Determine biome for grass/flower colors
	var biome_id: String = world.biome_id_at(x, top_z)

	var nodes: Array = []
	if _roll(x, y, SALT_TUFT, CHANCE_TUFT):
		nodes.append(_spawn_tuft(x, y, top_z, biome_id))
	if _roll(x, y, SALT_FLOWER, CHANCE_FLOWER):
		nodes.append(_spawn_flower(x, y, top_z, biome_id))
	if _roll(x, y, SALT_PEBBLE, CHANCE_PEBBLE):
		nodes.append(_spawn_pebble(x, y, top_z))
	if _roll(x, y, SALT_MUSHROOM, CHANCE_MUSHROOM):
		nodes.append(_spawn_mushroom(x, y, top_z))
	if _roll(x, y, SALT_ROCK, CHANCE_ROCK):
		nodes.append(_spawn_rock(x, y, top_z))

	if nodes.is_empty():
		return
	# Keep only the nodes that actually got parented.
	var live: Array = []
	for n in nodes:
		var node: Node = n
		if is_instance_valid(node):
			live.append(node)
	spawned[key] = live
	spawned_support_z[key] = top_z


# Deterministic 0..1 roll for one prop kind on one column.


# ============================================================
#	Spawn helpers
# ============================================================

# A prop stands on the top edge of its tile, so it anchors to that edge and
# grows upward in screen space, exactly like a tree trunk.
func _anchor(x: int, top_z: int) -> Vector2:
	var base: Vector2 = Constants.tile_to_screen(x, top_z)
	# Nudge across the tile so a column does not always look identical to its
	# neighbour; the offset is hashed, so it never changes between sessions.
	base.x += float(Constants.TILE_W) * (0.25 + _hash01(x, 0, SALT_JITTER) * 0.5)
	return base


# Builds one prop node parented into entities_root.
func _make_prop(x: int, top_z: int, tex: Texture2D, z_off: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = _anchor(x, top_z) + Vector2(0.0, z_off - float(tex.get_height()) * 0.5)
	sprite.z_index = PROP_Z
	var sc: float = _hash01(x, 0, SALT_PICK) * 0.25 + 0.88
	sprite.scale = Vector2(sc, sc)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if entities_root != null:
		entities_root.add_child(sprite)
	return sprite


func _spawn_tuft(x: int, y: int, top_z: int, biome_id: String = "") -> Sprite2D:
	var tex: Texture2D = _get_tuft_tex(biome_id)
	return _make_prop(x, top_z, tex, 1.0)


func _spawn_flower(x: int, y: int, top_z: int, biome_id: String = "") -> Sprite2D:
	var tex: Texture2D = _get_flower_tex(biome_id)
	return _make_prop(x, top_z, tex, 0.0)


func _spawn_pebble(x: int, y: int, top_z: int) -> Sprite2D:
	return _make_prop(x, top_z, _tex_pebble, 1.0)


func _spawn_mushroom(x: int, y: int, top_z: int) -> Sprite2D:
	return _make_prop(x, top_z, _tex_mushroom, 0.0)


func _spawn_rock(x: int, y: int, top_z: int) -> Sprite2D:
	return _make_prop(x, top_z, _tex_rock, 0.0)


# ============================================================
#	Textures — per-biome tufts and flowers
# ============================================================

func _ensure_textures() -> void:
	if _tex_ready:
		return
	_tex_pebble = _make_pebble_texture()
	_tex_mushroom = _make_mushroom_texture()
	_tex_rock = _make_rock_texture()
	_tex_ready = true


# Get (or create) a tuft texture for a biome. Cached by biome id.
func _get_tuft_tex(biome_id: String) -> Texture2D:
	if _tex_tuft_by_biome.has(biome_id):
		return _tex_tuft_by_biome[biome_id]
	var pal: Dictionary = BIOME_GRASS_PALETTES.get(biome_id, {"tuft": Color(0.34, 0.58, 0.24), "flower": Color(0.96, 0.86, 0.30)})
	var tuft_col: Color = pal.get("tuft", Color(0.34, 0.58, 0.24))
	var tex := _make_tuft_texture(0, tuft_col)
	_tex_tuft_by_biome[biome_id] = tex
	return tex


# Get (or create) a flower texture for a biome. Cached by biome id.
func _get_flower_tex(biome_id: String) -> Texture2D:
	if _tex_flower_by_biome.has(biome_id):
		return _tex_flower_by_biome[biome_id]
	var pal: Dictionary = BIOME_GRASS_PALETTES.get(biome_id, {"tuft": Color(0.34, 0.58, 0.24), "flower": Color(0.96, 0.86, 0.30)})
	var flower_col: Color = pal.get("flower", Color(0.96, 0.86, 0.30))
	var tex := _make_flower_texture(flower_col)
	_tex_flower_by_biome[biome_id] = tex
	return tex


static func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


# A handful of blades rising from the tile's top edge, colored by biome.
static func _make_tuft_texture(variant: int, base_color: Color) -> Texture2D:
	var w := 12
	var h := 10
	var img := _blank(w, h)
	var base := h - 1
	var blades: int = 3 + variant
	for b in blades:
		var slot: int = w / blades
		var bx: int = mini(b * slot + variant, w - 2)
		var bh: int = 4 + (b + variant) % 3
		var tip: int = base - bh
		var c := base_color
		if (b + variant) % 2 == 0:
			c = base_color.lightened(0.12)
		for i in bh + 1:
			var y: int = base - i
			if y < 0:
				continue
			img.set_pixel(bx, y, c)
		# Lean the tip one pixel over so a blade is not a bare vertical rule.
		if tip >= 0:
			img.set_pixel(bx + 1, tip, c.darkened(0.12))
	return ImageTexture.create_from_image(img)


# A stem with a small round head on top, colored by biome.
static func _make_flower_texture(petal: Color) -> Texture2D:
	var w := 9
	var h := 12
	var img := _blank(w, h)
	var stem := Color(0.30, 0.50, 0.22)
	var cx := 4
	for y in range(3, h):
		img.set_pixel(cx, y, stem)
	img.set_pixel(cx - 1, h - 3, stem)
	img.set_pixel(cx + 1, h - 3, stem)
	var cy := 3
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var d := sqrt(float(dx * dx + dy * dy))
			if d > 2.3:
				continue
			var c := petal
			if d > 1.4:
				c = petal.darkened(0.22)
			img.set_pixel(cx + dx, cy + dy, c)
	img.set_pixel(cx, cy, Color(0.99, 0.95, 0.78))
	return ImageTexture.create_from_image(img)


# A low grey lump: reads as a loose stone sitting in the ground.
static func _make_pebble_texture() -> Texture2D:
	var w := 7
	var h := 6
	var img := _blank(w, h)
	var cx := 3.0
	var cy := 2.5
	for y in h:
		for x in w:
			var dx := (float(x) - cx) / 2.6
			var dy := (float(y) - cy) / 2.0
			if dx * dx + dy * dy > 1.0:
				continue
			var c := Color(0.50, 0.51, 0.55)
			if dy < -0.3:
				c = Color(0.64, 0.65, 0.69)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# A squat brown cap on a pale stalk, sized to sit inside one tile.
static func _make_mushroom_texture() -> Texture2D:
	var w := 9
	var h := 10
	var img := _blank(w, h)
	var cap := Color(0.62, 0.38, 0.26)
	var stalk := Color(0.88, 0.84, 0.74)
	for y in range(6, h):
		img.set_pixel(4, y, stalk)
		img.set_pixel(3, y, stalk)
	var cy := 6.0
	var cap_w := 3.6
	var cap_h := 3.0
	for y in range(0, 7):
		for x in w:
			var dx := (float(x) - 4.0) / cap_w
			var dy := (float(y) - cy) / cap_h
			if dx * dx + dy * dy > 1.0:
				continue
			var c := cap
			if dy < -0.2:
				c = cap.lightened(0.14)
			img.set_pixel(x, y, c)
	# Speckles, but only where the cap actually is — placing them on fixed
	# coordinates put pixels outside the dome and notched its silhouette.
	for i in 3:
		var sx: int = 2 + i
		var sy: int = 5 - (i % 2)
		var ddx := (float(sx) - 4.0) / cap_w
		var ddy := (float(sy) - cy) / cap_h
		if ddx * ddx + ddy * ddy <= 1.0:
			img.set_pixel(sx, sy, cap.lightened(0.30))
	return ImageTexture.create_from_image(img)


# A slightly larger, angular stone — reads as bedrock poking through.
static func _make_rock_texture() -> Texture2D:
	var w := 11
	var h := 9
	var img := _blank(w, h)
	var base := Color(0.42, 0.43, 0.48)
	var top := Color(0.58, 0.59, 0.64)
	for y in h:
		var inset: int = 0
		if y < 2:
			inset = 2
		elif y < 4:
			inset = 1
		for x in range(inset, w - inset):
			var c := base
			if y <= 2:
				c = top
			elif y == h - 1:
				c = base.darkened(0.20)
			img.set_pixel(x, y, c)
	img.set_pixel(4, 2, top.lightened(0.10))
	return ImageTexture.create_from_image(img)


func _roll(x: int, y: int, salt: int, chance: float) -> bool:
	if chance <= 0.0:
		return false
	return world._hash(x, y, 0, salt) < chance


func _hash01(x: int, y: int, salt: int) -> float:
	return world._hash(x, y, 0, salt)
