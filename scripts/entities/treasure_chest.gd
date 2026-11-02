class_name TreasureChest
extends Node2D

# A chamber chest: a procedurally painted wooden box with gold trim and a warm
# glow behind it, opened by walking into it. Loot lands as DroppedItems (the
# Phase 4 system). The opened flag is written to the world, so a chest that is
# despawned and spawned again stays empty.

const CHEST_W := 28
const CHEST_H := 22
const GLOW_SIZE := 56
const GLOW_ALPHA := 0.45
const OPEN_RANGE := 1.0
const OPEN_Z_RANGE := 2
const LOOT_MIN := 5
const LOOT_MAX := 10
const TOKEN_CHANCE := 0.25

const DROPPED_ITEM_SCENE := preload("res://scenes/entities/dropped_item.tscn")

const OUTLINE := Color(0.10, 0.10, 0.18)
const WOOD := Color(0.46, 0.32, 0.19)
const WOOD_LIGHT := Color(0.58, 0.42, 0.26)
const WOOD_DARK := Color(0.27, 0.18, 0.11)
const INTERIOR := Color(0.12, 0.08, 0.06)
const GOLD := Color(0.92, 0.76, 0.32)
const GOLD_DARK := Color(0.60, 0.48, 0.18)
const GLOW := Color(0.98, 0.82, 0.42)

# Duplicates act as weights: bars and sticks are common, a potion is not.
const LOOT_POOL := [
	"copper_bar", "copper_bar", "iron_bar", "iron_bar", "gold_bar",
	"sticks", "sticks", "planks", "planks", "healing_potion",
]

var cell: Vector3i = Vector3i.ZERO
var world: WorldData = null
var player: VortexPlayer = null
var opened: bool = false

var _sprite: Sprite2D = null
var _frames: Array[ImageTexture] = []
var _loot_state: int = 1
# Structures pack: the chest's tag from the world ({"pool", "lock"}), the lock
# item it needs (if any) and the "Locked" label shown while the player stands
# at a locked chest without the key.
var _tag: Dictionary = {}
var _lock: String = ""
var _lock_label: Label = null


func setup(cell_in: Vector3i, world_ref: WorldData, player_ref: VortexPlayer) -> void:
	cell = cell_in
	world = world_ref
	player = player_ref
	opened = world != null and world.is_chest_opened(cell)
	_tag = world.chest_tag(cell) if world != null else {}
	_lock = String(_tag.get("lock", ""))
	_loot_state = _seed_from_cell()
	_frames = _build_frames()

	_build_glow()
	_sprite = Sprite2D.new()
	_sprite.texture = _frames[1 if opened else 0]
	_sprite.position = Vector2(0.0, -float(CHEST_H) * 0.5)
	add_child(_sprite)

	position = Constants.tile_to_screen(cell.x, cell.z)
	set_process(not opened)


func _process(_delta: float) -> void:
	if player == null:
		return
	if absi(player.current_z - cell.z) > OPEN_Z_RANGE:
		return
	var tp: Vector2 = player.get_tile_pos()
	# A side view has one horizontal axis, so proximity is X plus the Z level
	# already checked above.
	if absf(tp.x - float(cell.x)) > OPEN_RANGE:
		_show_locked(false)
		return
	if _lock != "" and not _unlock():
		_show_locked(true)
		return
	_show_locked(false)
	_open()


# ============================================================
#	Opening
# ============================================================

func _open() -> void:
	opened = true
	if world != null:
		world.set_chest_opened(cell)
		var renown: Node = get_node_or_null("/root/Renown")
		if renown != null:
			renown.call("on_chest_opened", maxi(0, world.get_surface_z(cell.x, 0) - cell.z))
	if _sprite != null:
		_sprite.texture = _frames[1]
	_spawn_loot()
	set_process(false)


# A locked structure chest opens when the player carries its key. Keys whose
# family says "lock_consume" (Dungeon Key, Golden Key) are used up; the Signet
# of Durn is not (it is also the iron-ore key).
func _unlock() -> bool:
	var inv: PlayerInventory = player.inventory if player != null else null
	if inv == null or inv.count_item(_lock) <= 0:
		return false
	if not StructureLoot.KEEP_KEYS.has(_lock):
		inv.remove_item(_lock, 1)
	return true


func _show_locked(on: bool) -> void:
	if not on:
		if _lock_label != null:
			_lock_label.visible = false
		return
	if _lock_label == null:
		_lock_label = Label.new()
		var def: ItemDef = ItemRegistry.get_item(_lock)
		_lock_label.text = "Locked · needs %s" % (def.item_name if def != null else _lock)
		_lock_label.add_theme_font_size_override("font_size", 9)
		_lock_label.add_theme_color_override("font_outline_color", OUTLINE)
		_lock_label.add_theme_constant_override("outline_size", 3)
		_lock_label.position = Vector2(-44.0, -float(CHEST_H) - 16.0)
		add_child(_lock_label)
	_lock_label.visible = true


func _spawn_loot() -> void:
	var ids: Array[String] = []
	var counts: Array[int] = []
	var pool: String = String(_tag.get("pool", ""))
	if pool != "" and StructureLoot.has_pool(pool):
		# Structures pack: the chest's own pool, rolled with the cell-seeded
		# stream, so the same chest always holds the same loot.
		for e: Variant in StructureLoot.roll(pool, _next_roll):
			ids.append(String((e as Dictionary)["id"]))
			counts.append(int((e as Dictionary)["count"]))
	else:
		var count := LOOT_MIN + int(_next_roll() * float(LOOT_MAX - LOOT_MIN + 1))
		for i in count:
			ids.append(LOOT_POOL[int(_next_roll() * float(LOOT_POOL.size()))])
			counts.append(1)
		if _next_roll() < TOKEN_CHANCE:
			ids.append("chamber_token")
			counts.append(1)
	# Rails pack: generated chests (railway stations) carry guaranteed loot.
	var extra: Array = []
	if world != null and world.grid != null:
		extra = world.grid.chest_loot.get(cell, [])
	# Mounts pack: a small chance of a mount from this depth band. Rolled after
	# every existing roll, so the rest of a chest's loot is unchanged.
	var mount_id: String = MountRegistry.chest_mount(_mount_tier(), _next_roll(), _next_roll())
	if not mount_id.is_empty():
		ids.append(mount_id)
		counts.append(1)

	var host: Node = get_parent()
	if host == null:
		host = self
	# The chest stands in the chamber's lowest air tile, so its loot belongs on
	# the tile directly beneath it.
	var drop_cell := Vector3i(cell.x, cell.y, cell.z - 1)
	for i in ids.size():
		var node: Node2D = DROPPED_ITEM_SCENE.instantiate()
		node.call("setup", ids[i], counts[i], drop_cell, world, player)
		node.position += Vector2(float(i % 4) * 6.0 - 9.0, float(i / 4) * 5.0)
		host.add_child(node)
	for j in extra.size():
		var row: Array = extra[j]
		var k: int = ids.size() + j
		var node2: Node2D = DROPPED_ITEM_SCENE.instantiate()
		node2.call("setup", str(row[0]), int(row[1]), drop_cell, world, player)
		node2.position += Vector2(float(k % 4) * 6.0 - 9.0, float(k / 4) * 5.0)
		host.add_child(node2)


# ============================================================
#	Loot rolls
# ============================================================

# The chest's depth band as a mount tier: Topsoil 1 ... The Mouth 6 (the sky
# layer counts as Topsoil).
func _mount_tier() -> int:
	if world == null:
		return 1
	return clampi(world.layer_at(cell.x, cell.z), 1, 6)


func _next_roll() -> float:
	_loot_state = (_loot_state * 1103515245 + 12345) & 0x7fffffff
	return float(_loot_state) / 2147483648.0


func _seed_from_cell() -> int:
	var h: int = (cell.x * 374761393) ^ (cell.y * 668265263) ^ (cell.z * 1274126177)
	h = (h ^ (h >> 13)) * 1103515245
	h = h ^ (h >> 16)
	return absi(h) % 2147483646 + 1


# ============================================================
#	Art
# ============================================================

func _build_frames() -> Array[ImageTexture]:
	var frames: Array[ImageTexture] = []
	frames.append(ImageTexture.create_from_image(_draw_chest(false)))
	frames.append(ImageTexture.create_from_image(_draw_chest(true)))
	return frames


# Same language as the tiles: flat fills, a lit top edge, a shaded bottom edge,
# and a 1px deep-indigo outline traced around the silhouette.
func _draw_chest(lid_open: bool) -> Image:
	var img := Image.create(CHEST_W, CHEST_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	_fill(img, 2, 10, CHEST_W - 3, CHEST_H - 3, WOOD)
	_fill(img, 2, 10, CHEST_W - 3, 10, WOOD_LIGHT)
	_fill(img, 2, CHEST_H - 5, CHEST_W - 3, CHEST_H - 3, WOOD_DARK)
	_vline(img, 8, 11, CHEST_H - 4, WOOD_DARK)
	_vline(img, 18, 11, CHEST_H - 4, WOOD_DARK)

	if lid_open:
		_fill(img, 3, 2, CHEST_W - 4, 6, WOOD)
		_fill(img, 3, 2, CHEST_W - 4, 3, WOOD_LIGHT)
		_fill(img, 3, 6, CHEST_W - 4, 7, WOOD_DARK)
		_fill(img, 3, 9, CHEST_W - 4, 11, INTERIOR)
	else:
		_fill(img, 3, 5, CHEST_W - 4, 10, WOOD)
		_fill(img, 5, 3, CHEST_W - 6, 5, WOOD)
		_fill(img, 7, 2, CHEST_W - 8, 3, WOOD_LIGHT)
		_fill(img, 3, 9, CHEST_W - 4, 10, WOOD_DARK)

	_fill(img, 2, 8, CHEST_W - 3, 9, GOLD_DARK)
	_fill(img, 6, 3, 7, CHEST_H - 4, GOLD)
	_fill(img, CHEST_W - 8, 3, CHEST_W - 7, CHEST_H - 4, GOLD)
	_fill(img, 13, 8, 14, 13, GOLD)
	_set_px(img, 13, 8, GOLD_DARK)

	_outline(img)
	return img


# Soft radial falloff behind the box. Built here rather than in the renderer
# because Phase 9 owns real lighting; this is just the hint of a lit chamber.
func _build_glow() -> void:
	var img := Image.create(GLOW_SIZE, GLOW_SIZE, false, Image.FORMAT_RGBA8)
	var half := float(GLOW_SIZE) * 0.5
	for y in GLOW_SIZE:
		for x in GLOW_SIZE:
			var dx := float(x) + 0.5 - half
			var dy := float(y) + 0.5 - half
			var d := sqrt(dx * dx + dy * dy) / half
			var falloff := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(GLOW.r, GLOW.g, GLOW.b, falloff * falloff * GLOW_ALPHA))
	var glow := Sprite2D.new()
	glow.texture = ImageTexture.create_from_image(img)
	glow.position = Vector2(0.0, -float(CHEST_H) * 0.5)
	glow.z_index = -1
	add_child(glow)


func _fill(img: Image, x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_set_px(img, x, y, color)


func _vline(img: Image, x: int, y0: int, y1: int, color: Color) -> void:
	_fill(img, x, y0, x, y1, color)


func _set_px(img: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= CHEST_W or y >= CHEST_H:
		return
	img.set_pixel(x, y, color)


func _outline(img: Image) -> void:
	var edges: Array[Vector2i] = []
	for y in CHEST_H:
		for x in CHEST_W:
			if img.get_pixel(x, y).a <= 0.0:
				continue
			if _is_edge(img, x, y):
				edges.append(Vector2i(x, y))
	for p: Vector2i in edges:
		img.set_pixel(p.x, p.y, OUTLINE)


func _is_edge(img: Image, x: int, y: int) -> bool:
	if x == 0 or y == 0 or x == CHEST_W - 1 or y == CHEST_H - 1:
		return true
	if img.get_pixel(x - 1, y).a <= 0.0:
		return true
	if img.get_pixel(x + 1, y).a <= 0.0:
		return true
	if img.get_pixel(x, y - 1).a <= 0.0:
		return true
	if img.get_pixel(x, y + 1).a <= 0.0:
		return true
	return false
