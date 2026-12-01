# Screenshot tour (measurement only, not part of the project).
# Run with a real window:  godot --path . -s res://tests/vortex_tour.gd
extends SceneTree

const OUT := "user://tour_shots/"
const WEAPONS := [
	["warrior_swing", "ember_blade"],
	["warrior_thrust", "abyss_rapier"],
	["warrior_slam", "solar_warhammer"],
	["ranger_bow", "royal_shortbow"],
	["ranger_throw", "royal_shuriken"],
	["mage_cast", "storm_staff"],
	["mage_meteor", "marrow_comet_staff"],
	["summoner_summon", "solar_slime_staff"],
	["summoner_whip", "sun_thorn_whip"],
]
const ATTACK_LEN := 30
const ATTACK_EVERY := 3

var _f: int = 0
var _main: Node = null
var _p: Node2D = null
var _plan: Array = []	# [frame, Callable]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	var t := 60
	_at(t, func() -> void:
		_p = _main.get("player")
		_p.set("zoom_target", 2.5))
	# Walk cycle: hold right, grab the player every 2 frames.
	t = 100
	_at(t, func() -> void: Input.action_press("move_right"))
	for i in 16:
		var n := i
		_at(t + 10 + i * 2, func() -> void: _crop("walk_%02d" % n))
	t += 50
	_at(t, func() -> void: Input.action_release("move_right"))
	# Attacks.
	t += 20
	for w: Array in WEAPONS:
		var label: String = w[0]
		var id: String = w[1]
		_at(t, func() -> void:
			var atk: Node = _p.get_node_or_null("PlayerAttack")
			if atk == null:
				print("[tour] no PlayerAttack node")
				return
			atk.call("force_attack", id, _p.global_position + Vector2(90.0, -20.0)))
		for k in ATTACK_LEN / ATTACK_EVERY:
			var kk := k
			_at(t + 1 + k * ATTACK_EVERY, func() -> void: _crop("atk_%s_%02d" % [label, kk]))
		t += ATTACK_LEN + 25
	# Wide shots: time of day, then weather.
	_at(t, func() -> void: _p.set("zoom_target", 1.0))
	t += 30
	for hh: float in [6.5, 12.0, 18.8, 23.0]:
		var hv := hh
		_at(t, func() -> void: root.get_node("/root/Bosses").call("set_clock", hv * 60.0))
		_at(t + 70, func() -> void: _full("time_%04.1f" % hv))
		t += 75
	_at(t, func() -> void:
		root.get_node("/root/Bosses").call("set_clock", 12.0 * 60.0)
		root.get_node("/root/Weather").call("set_weather", "rain"))
	_at(t + 60, func() -> void: _full("weather_rain"))
	t += 65
	_at(t, func() -> void: root.get_node("/root/Weather").call("set_weather", "clear"))
	# Biomes: jump to the first column of a few surface biomes.
	for b: String in ["wildwood", "dunes", "frostreach", "mirefen", "crag"]:
		var bid := b
		_at(t, func() -> void: _goto_biome(bid))
		_at(t + 70, func() -> void: _full("biome_" + bid))
		t += 75
	_at(t, func() -> void:
		print("[tour] done")
		quit(0))


func _at(frame: int, fn: Callable) -> void:
	_plan.append([frame, fn])


func _process(_d: float) -> bool:
	_f += 1
	for e: Array in _plan:
		if int(e[0]) == _f:
			(e[1] as Callable).call()
	return false


func _full(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(OUT + name + ".png")
	print("[tour] saved ", name)


func _crop(name: String) -> void:
	if _p == null:
		return
	var img: Image = root.get_texture().get_image()
	var c: Vector2 = _p.get_global_transform_with_canvas().origin
	var r := Rect2i(int(c.x) - 110, int(c.y) - 130, 220, 170)
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(OUT + name + ".png")


func _goto_biome(bid: String) -> void:
	var w: WorldData = _main.get("world")
	for x in range(w.min_x + 300, w.max_x - 300, 40):
		if BiomeData.id_of(w.surface_biome_at(x)) == bid:
			var z: int = w.get_top_solid_z(x + 20, 0)
			_p.call("set_tile_pos", Vector2(float(x + 20) + 0.5, float(z + 1)))
			_p.set("_cam_ready", false)
			print("[tour] biome %s at x=%d" % [bid, x + 20])
			return
	print("[tour] biome %s not found" % bid)
