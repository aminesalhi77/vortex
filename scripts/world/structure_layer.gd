class_name StructureLayer
extends Node2D

# ============================================================
#	Structures pack: what the generated ruins need at run time
# ============================================================
#	Props      statues, candles, emblems, glyphs, stations... from grid.props,
#	           one Sprite2D each, only near the player (like the chest scan in
#	           main.gd), released again when the player walks away.
#	Guards     the enemies a structure record lists (bandits at their camp, the
#	           Hollow in a city), spawned once per session when the player
#	           first comes near, through EnemySpawner's own spawn_* functions.
#	Meteorite  the fallen_meteorite family: when the Buried King falls for the
#	           first time a meteorite lands on the surface (WorldData.place /
#	           dig, so it is an ordinary edit in edits.bin). Its site is a pure
#	           function of the seed, and "has it fallen?" is read back from the
#	           edits, so nothing new is saved.
#	Nothing here writes worldgen data or the save format.
# ============================================================

const PROP_DIR := "res://assets/sprites/structures/"
const SCAN_EVERY := 20				# frames between scans
const PROP_RADIUS := 48				# columns
const PROP_Z_RADIUS := 48			# rows
const GUARD_RADIUS := 26			# tiles from a structure's edge
const METEOR_PASS := "structures_meteorite"

var world: WorldData = null
var entities: Node2D = null
var renderer: Node = null

var _tick: int = 0
var _props: Dictionary = {}			# index in grid.props -> Sprite2D
var _textures: Dictionary = {}		# path -> Texture2D (null when missing)
var _guarded: Dictionary = {}		# index in grid.structures -> true
var _band := Vector2i(-999999, 999999)
var _restored: bool = false			# meteorite state read back on the first update


func setup(world_ref: WorldData, entities_ref: Node2D, renderer_ref: Node) -> void:
	world = world_ref
	entities = entities_ref
	renderer = renderer_ref
	var bosses: Node = get_node_or_null("/root/Bosses")
	if bosses != null and bosses.has_signal("boss_flag_changed"):
		bosses.connect("boss_flag_changed", _on_boss_flag)


func set_view_band(z_min: int, z_max: int) -> void:
	_band = Vector2i(z_min, z_max)
	for k: Variant in _props.keys():
		var spr: Sprite2D = _props[k]
		if is_instance_valid(spr):
			var p: Dictionary = world.grid.props[int(k)]
			spr.visible = int(p["z"]) >= _band.x and int(p["z"]) <= _band.y


func update(player: Node2D) -> void:
	_tick += 1
	if world == null or player == null or _tick % SCAN_EVERY != 0:
		return
	# After the save (edits, boss flags) has loaded, not at setup.
	if not _restored:
		_restored = true
		_restore_meteorite()
	var tp: Vector2 = player.call("get_tile_pos")
	var px: int = int(floor(tp.x))
	var pz: int = int(player.get("current_z"))
	_scan_props(px, pz)
	_scan_guards(px, pz)


# ------------------------------------------------------------
#	Props
# ------------------------------------------------------------

func _scan_props(px: int, pz: int) -> void:
	var props: Array = world.grid.props
	for i in props.size():
		var p: Dictionary = props[i]
		var near: bool = absi(int(p["x"]) - px) <= PROP_RADIUS and absi(int(p["z"]) - pz) <= PROP_Z_RADIUS
		if near and not _props.has(i):
			_props[i] = _make_prop(p)
		elif not near and _props.has(i):
			var spr: Sprite2D = _props[i]
			if is_instance_valid(spr):
				spr.queue_free()
			_props.erase(i)


func _make_prop(p: Dictionary) -> Sprite2D:
	var spr := Sprite2D.new()
	var kind: String = p["kind"]
	var variant: String = String(p.get("variant", ""))
	var tex: Texture2D = _texture(kind + ("_" + variant if variant != "" else ""))
	if tex == null:
		tex = _texture(kind)
	spr.texture = tex
	spr.centered = false
	spr.flip_h = bool(p.get("flip", false))
	var size: Vector2 = tex.get_size() if tex != null else Vector2(8, 8)
	# Standing in air cell z: the sprite's bottom edge sits on the floor below,
	# horizontally centred on the cell.
	spr.position = Constants.tile_to_screen(int(p["x"]), int(p["z"]) - 1) + Vector2(8.0 - size.x * 0.5, -size.y)
	spr.z_index = -1
	spr.visible = int(p["z"]) >= _band.x and int(p["z"]) <= _band.y
	if entities != null:
		entities.add_child(spr)
	else:
		add_child(spr)
	return spr


func _texture(file: String) -> Texture2D:
	var path: String = PROP_DIR + file + ".png"
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path]


# ------------------------------------------------------------
#	Guards
# ------------------------------------------------------------

func _scan_guards(px: int, pz: int) -> void:
	var recs: Array = world.grid.structures
	for i in recs.size():
		if _guarded.has(i):
			continue
		var r: Dictionary = recs[i]
		var foes: Array = r.get("enemies", [])
		if foes.is_empty():
			continue
		var x0: int = int(r["x0"])
		var z0: int = int(r["z0"])
		if px < x0 - GUARD_RADIUS or px > x0 + int(r["w"]) + GUARD_RADIUS:
			continue
		if pz < z0 - GUARD_RADIUS or pz > z0 + int(r["h"]) + GUARD_RADIUS:
			continue
		_guarded[i] = true
		for f: Variant in foes:
			var e: Array = f
			_spawn_guard(String(e[0]), int(e[1]), int(e[2]))


func _spawn_guard(id: String, x: int, z_hint: int) -> void:
	var spawner: Node = get_parent().get_node_or_null("EnemySpawner") if get_parent() != null else null
	if spawner == null or not EnemySpriteFrames.has_enemy(id):
		return
	# Stand on the first floor at or under the hint.
	var z: int = z_hint
	for k in 24:
		if Constants.is_solid(world.get_tile(x, 0, z - 1)) and not Constants.is_solid(world.get_tile(x, 0, z)):
			break
		z -= 1
	var at := Vector2((float(x) + 0.5) * Combat.TILE, (float(-z) + 1.0) * Combat.TILE)
	var archetype: String = String((EnemySpriteFrames.index()[id] as Dictionary).get("archetype", ""))
	match archetype:
		"slimeling":
			spawner.call("spawn_slimeling", at)
		"slime":
			spawner.call("spawn_slime", at)
		_:
			if spawner.has_method("spawn_" + archetype):
				spawner.call("spawn_" + archetype, id, at)


# ------------------------------------------------------------
#	The fallen meteorite
# ------------------------------------------------------------

func _family() -> Dictionary:
	return StructureLib.family("fallen_meteorite")


func _on_boss_flag(id: String) -> void:
	var f: Dictionary = _family()
	if f.is_empty() or id != String(f.get("trigger_boss", "")):
		return
	var bosses: Node = get_node_or_null("/root/Bosses")
	if bosses != null and int((bosses.get("defeated") as Dictionary).get(id, 0)) == 1:
		meteorite_fall()


# On load: a crater that already fell gets its chest back (chests are world
# data, not save data); a world whose king died before this pack existed gets
# its meteorite now.
func _restore_meteorite() -> void:
	var f: Dictionary = _family()
	if f.is_empty() or world == null:
		return
	var site: Dictionary = meteorite_site(world)
	if site.is_empty():
		return
	var center := Vector3i(int(site["x"]), 0, int(site["z_core"]))
	if world.edits.has(center):
		world.add_runtime_chest(Vector3i(int(site["x"]), 0, int(site["z_chest"])), String(f.get("loot", "fallen_meteorite")))
		return
	var bosses: Node = get_node_or_null("/root/Bosses")
	if bosses != null and bool(bosses.call("is_defeated", String(f.get("trigger_boss", "")))):
		meteorite_fall()


# The crater site: a pure function of the seed and the frame (never the edits),
# on open ground away from spawn, the world edges and every structure.
static func meteorite_site(w: WorldData) -> Dictionary:
	var f: Dictionary = StructureLib.family("fallen_meteorite")
	if f.is_empty():
		return {}
	var g: WorldGrid = w.grid
	var s: int = GenRng.pass_seed(g.seed_value, METEOR_PASS)
	var radius: int = StructureLib.range_i(f.get("radius", [3, 5]), s, 1)
	var guard: int = int(f.get("spawn_guard", 400))
	var edge: int = int(f.get("edge_margin", 300))
	for a in 64:
		var x: int = g.min_x + edge + int(GenRng.hash01(a, 2, s) * float(g.width - 2 * edge))
		if absi(x) < guard:
			continue
		var r := Rect2i(x - radius - 6, g.surface_at(x) - 12, 2 * radius + 13, 30)
		var clear: bool = true
		for rec: Dictionary in g.structures:
			if r.intersects(Rect2i(int(rec["x0"]), int(rec["z0"]), int(rec["w"]), int(rec["h"])).grow(10)):
				clear = false
				break
		if not clear:
			continue
		var surf: int = g.surface_at(x)
		return {"x": x, "surface": surf, "radius": radius, "z_core": surf - radius + 1, "z_chest": surf - radius + 2}
	return {}


# Digs the bowl, lines it with meteorite ore, sets the core and the chest.
# Returns the number of tiles changed.
func meteorite_fall() -> int:
	var f: Dictionary = _family()
	var site: Dictionary = meteorite_site(world)
	if site.is_empty():
		return 0
	var x0: int = int(site["x"])
	var surf: int = int(site["surface"])
	var r: int = int(site["radius"])
	var changed: Array[Vector3i] = []
	for dx in range(-r - 2, r + 3):
		var x: int = x0 + dx
		var t: float = absf(float(dx)) / float(r + 2)
		var depth: int = int(roundf(float(r) * sqrt(maxf(1.0 - t * t, 0.0))))
		var top: int = world.get_surface_z(x, 0)
		for z in range(surf - depth + 1, maxi(top, surf) + 3):
			if world.dig(x, 0, z):
				changed.append(Vector3i(x, 0, z))
		if absi(dx) <= r:
			var floor_z: int = surf - depth
			for k in 2:
				var cz: int = floor_z - k
				if world.get_tile(x, 0, cz) != Constants.T_AIR:
					world.dig(x, 0, cz)
				if world.place(x, 0, cz, Constants.T_METEORITE):
					changed.append(Vector3i(x, 0, cz))
	# the core, under the chest
	for dx in range(-1, 1):
		var c := Vector3i(x0 + dx, 0, int(site["z_core"]))
		if world.get_tile(c.x, 0, c.z) != Constants.T_AIR:
			world.dig(c.x, 0, c.z)
		world.place(c.x, 0, c.z, Constants.T_METEORITE)
		changed.append(c)
	world.add_runtime_chest(Vector3i(x0, 0, int(site["z_chest"])), String(f.get("loot", "fallen_meteorite")))
	if renderer != null and renderer.has_method("notify_tile_edited"):
		for c: Vector3i in changed:
			renderer.call("notify_tile_edited", c)
	var bosses: Node = get_node_or_null("/root/Bosses")
	if bosses != null:
		bosses.call("shake", 6.0, 1.2)
		var hud: Variant = bosses.get("hud")
		if hud != null and (hud as Object).has_method("toast"):
			(hud as Object).call("toast", "A star has fallen to the surface...", Color(0.75, 0.85, 1.0))
	return changed.size()
