class_name TreeLayer
extends Node2D

# ============================================================
#	Tree layer — infinite trees that stream with the player
# ============================================================
#	Trees spawn only in the loaded chunks around the player.
#	Trees outside the unload radius get freed. Since placement is
#	deterministic (hash of x, y), walking back over the same area
#	re-creates the same trees.
# ============================================================

enum Kind { OAK, PINE, PALM, DEAD, MUSHROOM, CRYSTAL }

const TREE_CHANCE := 0.08
const UNDERGROUND_CHANCE := 0.02
const SHADOW_COLOR := Color(0, 0, 0, 0.30)
const UNLOAD_PADDING := 2	# chunks of extra margin before despawning

static var _tex_trunk_oak: Texture2D
static var _tex_trunk_pine: Texture2D
static var _tex_trunk_palm: Texture2D
static var _tex_trunk_dead: Texture2D
static var _tex_canopy_oak: Texture2D
static var _tex_canopy_pine: Texture2D
static var _tex_canopy_palm: Texture2D
static var _tex_canopy_dead: Texture2D
static var _tex_mushroom: Texture2D
static var _tex_crystal: Texture2D
static var _tex_shadow: Texture2D
static var _tex_ready := false

var world: WorldData
var chunk_manager: ChunkManager
var entities_root: Node2D

# Tracks spawned trees by cell key Vector2i(x, y)
var spawned: Dictionary = {}

# cell key -> Z of the tile the tree stands on. Placement is memoized in
# `spawned`, so without this the layer would never notice that the tile under a
# tree was dug out and the trunk would hang in mid-air until the chunk unloaded.
var spawned_support_z: Dictionary = {}

# cell key -> Kind, and cell key -> how many tiles above its support the tree
# reaches. Used to decide which cells the cursor can chop.
var spawned_kind: Dictionary = {}
var spawned_height: Dictionary = {}

# What a felled tree drops: Kind -> [item_id, min_count, max_count].
const DROPS := {
	Kind.OAK: ["wood", 3, 5],
	Kind.PINE: ["wood", 4, 6],
	Kind.PALM: ["wood", 3, 5],
	Kind.DEAD: ["wood", 2, 3],
	Kind.MUSHROOM: ["glow_mushroom", 1, 2],
	Kind.CRYSTAL: ["crystal_shard", 1, 2],
}

# The Z band the world mesh is drawing this frame. The renderer owns this
# (WorldRenderer.view_z_min / view_z_max) and main.gd mirrors it in, so a prop
# standing outside the band is hidden rather than left hanging over the void
# above a player who has dug down past the surface. Z increases upward, so
# view_band_min is the bottom of the band and view_band_max the top. The default
# spans the whole world, which culls nothing until the first band arrives.
var view_band_min: int = 0
var view_band_max: int = 1 << 20
var _band_dirty: bool = false


func _ready() -> void:
	y_sort_enabled = true


func setup(world_ref: WorldData, manager_ref: ChunkManager, entities: Node2D, seed_val: int) -> void:
	world = world_ref
	chunk_manager = manager_ref
	entities_root = entities
	_ensure_textures()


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
# player does not walk every spawned tree each frame.
func set_view_band(band_min: int, band_max: int) -> void:
	if band_min == view_band_min and band_max == view_band_max:
		return
	view_band_min = band_min
	view_band_max = band_max
	_band_dirty = true


func _apply_band() -> void:
	_band_dirty = false
	for key in spawned.keys():
		var node: Node = spawned[key]
		if not is_instance_valid(node):
			continue
		var support_z: int = int(spawned_support_z.get(key, view_band_min))
		node.visible = support_z >= view_band_min and support_z <= view_band_max


var _last_version: int = -1


# ============================================================
#	Spawn / despawn
# ============================================================

func _spawn_around_player() -> void:
	var loaded: Array = chunk_manager.get_loaded_chunks()

	# 1) Spawn new trees in cells not yet processed. Only the y = 0 slice is
	# scanned: the 2D world is a single vertical sheet, so the chunks that matter
	# are the ones covering that line, and the chunk row containing y = 0.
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
				# cell. Re-check it: still valid means skip, otherwise the
				# stale tree is already freed and a fresh one is placed.
				if _revalidate(wx, 0, key):
					continue
			_try_place_at(wx, 0, key)

	# 2) Despawn trees in cells no longer within 1 chunk of loaded set
	var to_remove: Array = []
	for key in spawned.keys():
		var c := Vector2i(
			int(floor(float(key.x) / float(Constants.CHUNK_X))),
			int(floor(float(key.y) / float(Constants.CHUNK_Y))),
		)
		if not chunk_manager.is_chunk_loaded(c.x, c.y):
			to_remove.append(key)

	for key in to_remove:
		_free_cell(key)


# True when the memoized tree for this cell is still standing on the tile it was
# placed on. Returns false — after clearing the stale entry — when the surface
# moved, so the caller falls through and spawns a fresh tree.
func _revalidate(x: int, y: int, key: Vector2i) -> bool:
	var stored: int = int(spawned_support_z.get(key, -99999))
	if stored == world.get_top_solid_z(x, y):
		return true
	_free_cell(key)
	return false


# Detach and free the tree on a cell, then drop both bookkeeping entries.
# remove_child is explicit so a node is never left parented to entities_root
# while queue_free is still pending at the end of the frame.
func _free_cell(key: Vector2i) -> void:
	if spawned.has(key):
		var node: Node = spawned[key]
		if is_instance_valid(node):
			var parent := node.get_parent()
			if parent != null:
				parent.remove_child(node)
			node.queue_free()
	spawned.erase(key)
	spawned_support_z.erase(key)
	spawned_kind.erase(key)
	spawned_height.erase(key)


# ============================================================
#	Chopping
# ============================================================

# The tree whose column is x and whose body covers level z, or null.
func _tree_key_at(x: int, z: int) -> Variant:
	var key := Vector2i(x, 0)
	if not spawned.has(key):
		return null
	var node: Variant = spawned[key]
	if not is_instance_valid(node) or not (node as Node2D).visible:
		return null
	var support: int = int(spawned_support_z.get(key, -99999))
	var height: int = int(spawned_height.get(key, 0))
	if z > support and z <= support + height:
		return key
	return null


func has_tree_at(x: int, z: int) -> bool:
	return _tree_key_at(x, z) != null


# Removes the tree covering (x, z) for good and returns what it drops as
# {"item_id": String, "count": int}, or an empty Dictionary if there is none.
func fell(x: int, z: int) -> Dictionary:
	var found: Variant = _tree_key_at(x, z)
	if found == null:
		return {}
	var key: Vector2i = found
	var kind: int = int(spawned_kind.get(key, Kind.OAK))
	var drop: Array = DROPS.get(kind, ["wood", 1, 1])
	var lo: int = int(drop[1])
	var hi: int = int(drop[2])
	var count: int = lo + int(_hash01(key.x, 0, 77) * float(hi - lo + 1))
	world.set_tree_felled(key.x, key.y)
	_free_cell(key)
	return {"item_id": str(drop[0]), "count": mini(count, hi)}


# ============================================================
#	Try place at (x, y)
# ============================================================

func _try_place_at(x: int, y: int, key: Vector2i) -> void:
	if world.is_tree_felled(x, y):
		return
	# Determine what's on top of this column right now
	var top_z := world.get_top_solid_z(x, y)
	if top_z <= 0:
		return
	var top_tile := world.get_tile(x, y, top_z)
	if top_tile == Constants.T_AIR:
		return
	if top_tile == Constants.T_WATER:
		return

	# Deterministic roll
	var roll := world._hash(x, y, 0, 9001)

	# Surface trees
	if top_tile == Constants.T_GRASS or top_tile == Constants.T_SNOW:
		if roll < TREE_CHANCE:
			# Skip if adjacent cell also has a tree — avoids clumps
			if _has_tree_in_neighbors(x, y):
				return
			var kind := _pick_kind(x, y, top_tile)
			_spawn_tree(x, y, top_z, kind, key)
		return

	# Underground flora
	if top_tile == Constants.T_STONE or top_tile == Constants.T_GRAVEL:
		if top_z < 200 and roll < UNDERGROUND_CHANCE * 0.7:
			_spawn_underground(x, y, top_z, Kind.CRYSTAL, key)
		elif top_z < 500 and roll < UNDERGROUND_CHANCE:
			_spawn_underground(x, y, top_z, Kind.MUSHROOM, key)


func _has_tree_in_neighbors(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			if spawned.has(Vector2i(x + dx, y + dy)):
				return true
	return false


func _pick_kind(x: int, y: int, tile: int) -> int:
	if tile == Constants.T_SNOW:
		return Kind.PINE
	var h := world._hash(x, y, 0, 42)
	if h < 0.25:
		return Kind.DEAD
	if h < 0.65:
		return Kind.OAK
	return Kind.PINE


# ============================================================
#	Spawn helpers
# ============================================================

func _spawn_tree(x: int, _y: int, top_z: int, kind: int, key: Vector2i) -> void:
	# A tree stands on top of its tile, so it anchors to the tile's top edge and
	# the trunk grows upward from there in screen space.
	var base: Vector2 = Constants.tile_to_screen(x, top_z)
	base.x += float(Constants.TILE_W) * 0.5

	var node := Node2D.new()
	node.position = base

	var shadow := Sprite2D.new()
	shadow.texture = _tex_shadow
	shadow.modulate = SHADOW_COLOR
	shadow.z_index = -1
	shadow.scale = Vector2(_hash01(x, 0, 11) * 0.3 + 0.9, 1.0)
	node.add_child(shadow)

	var trunk_tex := _trunk_tex_for(kind)
	var trunk := Sprite2D.new()
	trunk.texture = trunk_tex
	trunk.position = Vector2(0, -float(trunk_tex.get_height()) * 0.5)
	var sc := _hash01(x, 0, 12) * 0.25 + 0.9
	trunk.scale = Vector2(sc, sc)
	node.add_child(trunk)

	var canopy_tex := _canopy_tex_for(kind)
	var canopy := Sprite2D.new()
	canopy.texture = canopy_tex
	var trunk_h := float(trunk_tex.get_height()) * sc
	canopy.position = Vector2(0, -trunk_h - float(canopy_tex.get_height()) * 0.35)
	var csc := _hash01(x, 0, 13) * 0.3 + 0.85
	canopy.scale = Vector2(csc, csc)
	if _hash01(x, 0, 14) < 0.5:
		canopy.scale.x *= -1.0
	node.add_child(canopy)

	# Darken if underground
	if top_z < Constants.MIN_SURFACE_Z - 30:
		var dark := Constants.depth_darken(top_z)
		trunk.modulate = Color(dark, dark, dark, 1.0)
		canopy.modulate = Color(dark, dark, dark, 1.0)
		shadow.modulate = Color(0, 0, 0, 0.15)

	entities_root.add_child(node)
	spawned[key] = node
	spawned_support_z[key] = top_z
	spawned_kind[key] = kind
	spawned_height[key] = maxi(1, int(ceil((trunk_h + float(canopy_tex.get_height()) * csc * 0.5) / float(Constants.TILE_H))))


func _spawn_underground(x: int, _y: int, top_z: int, kind: int, key: Vector2i) -> void:
	var base: Vector2 = Constants.tile_to_screen(x, top_z)
	base.x += float(Constants.TILE_W) * 0.5

	var node := Node2D.new()
	node.position = base

	var shadow := Sprite2D.new()
	shadow.texture = _tex_shadow
	shadow.modulate = Color(0, 0, 0, 0.18)
	shadow.z_index = -1
	shadow.scale = Vector2(0.6, 0.6)
	node.add_child(shadow)

	var tex: Texture2D
	if kind == Kind.MUSHROOM:
		tex = _tex_mushroom
	else:
		tex = _tex_crystal

	var spr := Sprite2D.new()
	spr.texture = tex
	spr.position = Vector2(0, -float(tex.get_height()) * 0.5)
	var s := _hash01(x, 0, 15) * 0.5 + 0.8
	spr.scale = Vector2(s, s)
	if kind == Kind.CRYSTAL:
		spr.modulate = Color(0.85, 0.95, 1.0, 1.0)
	node.add_child(spr)

	entities_root.add_child(node)
	spawned[key] = node
	spawned_support_z[key] = top_z
	spawned_kind[key] = kind
	spawned_height[key] = maxi(1, int(ceil(float(tex.get_height()) * s / float(Constants.TILE_H))))


func _hash01(x: int, y: int, salt: int) -> float:
	return world._hash(x, y, 0, salt)


# ============================================================
#	Textures (unchanged)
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

	_tex_mushroom = _make_mushroom_texture()
	_tex_crystal = _make_crystal_texture()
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
		var t := float(y) / float(h - 1)
		var half_w := (1.0 - t * 0.15) * float(w) * 0.5
		var cx := float(w) * 0.5
		for x in w:
			var dx := absf(float(x) - cx + 0.5)
			if dx > half_w:
				continue
			var side := dx / half_w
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
				var ny := (float(y) - cy) / r
				var width_at_y := (ny + 1.0) * 0.5
				inside = absf(dx / r) <= width_at_y
			elif spiky:
				var ang := atan2(dy, dx)
				var lobe := 0.65 + 0.35 * cos(ang * 6.0)
				inside = dist <= lobe
			else:
				var wobble := 0.85 + 0.15 * sin(atan2(dy, dx) * 5.0)
				inside = dist <= wobble
			if not inside:
				continue
			var shade := clampf(0.5 + (dx * -0.35 + dy * -0.55) / r, 0.0, 1.0)
			var c := dark_color.lerp(base_color, shade)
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


func _make_mushroom_texture() -> Texture2D:
	var w := 12
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h - 6, h):
		for x in range(w / 2 - 1, w / 2 + 1):
			img.set_pixel(x, y, Color(0.85, 0.82, 0.72))
	var cap_cy := float(h - 6)
	for y in range(0, h - 6):
		for x in w:
			var dx := (float(x) - float(w) * 0.5) / 5.0
			var dy := (float(y) - cap_cy + 2.0) / 4.0
			if dx * dx + dy * dy <= 1.0:
				var c := Color(0.72, 0.22, 0.22)
				if (x * 7 + y * 11) % 23 < 2:
					c = Color(0.94, 0.90, 0.85)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_crystal_texture() -> Texture2D:
	var w := 14
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	for y in h:
		for x in w:
			var t := float(y) / float(h - 1)
			var half_w := (1.0 - t) * 3.5
			var dx := absf(float(x) - cx + 0.5)
			if dx > half_w:
				continue
			var edge := dx / maxf(half_w, 0.1)
			var c := Color(0.55, 0.78, 0.92)
			if edge > 0.7:
				c = Color(0.32, 0.55, 0.78)
			elif edge < 0.3:
				c = Color(0.88, 0.96, 1.0)
			img.set_pixel(x, y, c)
	for y in range(h - 12, h):
		for x in range(0, 5):
			if absf(float(x) - 2.0) <= 1.5:
				img.set_pixel(x, y, Color(0.50, 0.72, 0.88))
	return ImageTexture.create_from_image(img)