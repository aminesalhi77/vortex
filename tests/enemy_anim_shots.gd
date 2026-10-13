extends SceneTree

# Screenshots of the enemy animation sheets playing inside the real game:
# the player is moved into a cave and a line-up of enemies is placed on the
# cave floor around them, each playing a different animation.
# Needs a window: godot --path . -s res://tests/enemy_anim_shots.gd
# Output: res://screenshots_now/enemies_*.png

const OUT := "res://screenshots_now/"
const SETS := [
	["surface", ["roadside_bandit", "blightback_boar", "hill_wolf", "hedge_hermit", "bandit_chief", "thornbee_swarm", "satchel_fox"]],
	["caves", ["mother_slime", "slimeling", "cave_troll", "rat_lord", "web_lurker", "lamp_mole", "spore_caller"]],
	["stone", ["rock_golem", "stone_mimic", "deep_worm", "geomancer", "ironclad_golem", "pebble_crab", "quake_archer"]],
	["crystal", ["prism_golem", "crystal_mage", "crystal_spider", "choral_wisp", "reflection", "prism_bat", "crystal_countess"]],
	["fungal", ["mushroom_knight", "rot_troll", "spore_priest", "rot_hound", "spore_wyrm", "great_sporeling", "poison_cloud"]],
	["ash", ["cinder_knight", "slag_golem", "ember_wisp", "molten_archer", "magma_hound", "fire_lord", "ashen_ogre"]],
	["mouth", ["pale_echo", "unmade_man", "smiling_sheet", "voidwarden", "silent_archivist", "hollow_paladin", "shattered_expeditioner"]],
	["bosses", ["tunnel_tyrant", "mimic_mother", "obsidian_king", "wisp_choir"]],
]
const PLAY := {"slime": ["idle", "hop", "crouch"], "brawler": ["walk", "strike", "idle"], "ranged": ["aim", "walk", "release"],
	"charger": ["run", "telegraph", "idle"], "brute": ["walk", "windup", "slam"], "flyer": ["fly", "swoop", "fly"],
	"burrower": ["exposed", "bite", "emerge"], "sentinel": ["watch", "attack", "telegraph"],
	"summoner": ["channel", "walk", "release"], "bomber": ["move", "arm", "move"]}

var _f := 0
var _main: Node = null
var _set := 0
var _nodes: Array = []
var _floor := Vector2i.ZERO


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var f := FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
	if f != null:
		f.close()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _floor_z(w: WorldData, x: int, near: int) -> int:
	# Highest standing spot in this column with 3 tiles of air above it.
	var top := w.get_surface_z(x, 0) + 4
	for z in range(top, top - 120, -1):
		if not Constants.is_solid(w.get_tile(x, 0, z)) and not Constants.is_solid(w.get_tile(x, 0, z + 1)) \
				and not Constants.is_solid(w.get_tile(x, 0, z + 2)) and Constants.is_solid(w.get_tile(x, 0, z - 1)) \
				and not w.get_tile(x, 0, z - 1) in [Constants.T_WOOD, Constants.T_LEAVES]:
			return z
	return near


func _place_set() -> void:
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	var ids: Array = SETS[_set][1]
	var w: WorldData = _main.get("world")
	var ents: Node2D = _main.get("entities_root")
	var spacing := 4 if ids.size() > 4 else 7
	# Columns level with the stage floor, nearest to the player first, sorted left to right.
	var cols: Array = []
	for d in range(0, 80):
		for tx in [_floor.x - d, _floor.x + d]:
			if absi(tx - _floor.x) < 2 or _floor_z(w, tx, _floor.y) != _floor.y:
				continue
			var free := true
			for c: int in cols:
				if absi(c - tx) < spacing:
					free = false
			if free:
				cols.append(tx)
			if cols.size() >= ids.size():
				break
		if cols.size() >= ids.size():
			break
	cols.sort()
	for i in ids.size():
		var id: String = ids[i]
		var e: Dictionary = EnemySpriteFrames.index()[id]
		var tx: int = cols[i] if i < cols.size() else _floor.x + i * spacing
		var z := _floor_z(w, tx, _floor.y)
		var s := AnimatedSprite2D.new()
		s.sprite_frames = EnemySpriteFrames.build(id)
		s.centered = true
		s.offset = EnemySpriteFrames.offset_for(id)
		# Feet rest on the top edge of the solid tile below (tile z - 1).
		s.position = Constants.tile_to_screen(tx, z - 1) + Vector2(Constants.TILE_W * 0.5, 0.0)
		s.z_index = 50
		s.flip_h = tx > _floor.x
		var anims: Array = PLAY[e["archetype"]]
		s.play(anims[i % anims.size()])
		ents.add_child(s)
		_nodes.append(s)
		if _set == 1: print("[place] ", id, " tx=", tx, " z=", z, " pos=", s.position, " player=", (_main.get("player") as Node2D).position, " pz=", _main.get("player").get("current_z"), " below=", (_main.get("world") as WorldData).get_tile(tx, 0, z - 1))


func _process(_d: float) -> bool:
	_f += 1
	if _main == null:
		return false
	var p: Node2D = _main.get("player")
	if _f == 40:
		var w: WorldData = _main.get("world")
		var best := 999
		for x in range(-400, 400, 3):
			var lo := 9999
			var hi := -9999
			for dx in range(-18, 19, 2):
				var z := _floor_z(w, x + dx, 0)
				lo = mini(lo, z)
				hi = maxi(hi, z)
			if hi - lo < best:
				best = hi - lo
				_floor = Vector2i(x, _floor_z(w, x, 0))
			if best <= 1:
				break
		if _floor == Vector2i.ZERO:
			_floor = Vector2i(10, w.get_surface_z(10, 0) + 1)
		p.call("set_tile_pos", Vector2(float(_floor.x) + 0.5, float(_floor.y)))
		p.set("_cam_ready", false)
		p.set("zoom_target", 1.7)
		# Light the stage like a torch-lit cave so the sprites are readable.
		_main.set("_debug_fullbright", true)
	if _f >= 120 and (_f - 120) % 50 == 0:
		var k := (_f - 120) / 50
		if k > 0:
			var img: Image = root.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(OUT + "enemies_%d_%s.png" % [k, SETS[_set][0]]))
			print("[enemy shots] saved ", SETS[_set][0])
			_set += 1
			if _set >= SETS.size():
				return true
		_place_set()
	return false
