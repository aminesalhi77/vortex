extends SceneTree
## Visual check of every sample weapon attack (needs a window / xvfb):
##   xvfb-run godot --path . -s res://tests/harness/shots.gd
## Writes res://shots/<weapon>_<n>.png, 3 moments per attack.

const OUT := "res://shots/"
const MOMENTS := [0.15, 0.45, 0.8]

var combat: Node
var entities: Node2D
var player: Node2D
var pc: Node2D
var atk: Node2D
var cam: Camera2D
var catalog: GDScript


class Ground extends Node2D:
	var world: RefCounted
	var x0: int
	var x1: int
	var z0: int
	var z1: int

	func _draw() -> void:
		for x in range(x0, x1):
			for z in range(z0, z1):
				var t: int = int(world.call("get_tile", x, 0, z))
				if not Constants.is_solid(t):
					continue
				var top: bool = not Constants.is_solid(int(world.call("get_tile", x, 0, z + 1)))
				var c: Color = Constants.side_color(t)
				draw_rect(Rect2(x * 16, -z * 16, 16, 16), c.darkened(0.15))
				draw_rect(Rect2(x * 16 + 1, -z * 16 + 1, 14, 14), c)
				if top:
					draw_rect(Rect2(x * 16, -z * 16, 16, 3), c.lightened(0.25))


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var gi := FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
	gi.close()
	combat = root.get_node("Combat")
	catalog = load("res://scripts/combat/weapon_catalog.gd")
	catalog.set("catalog_path_override", "res://assets/weapons/weapons_sample.json")
	RenderingServer.set_default_clear_color(Color(0.16, 0.22, 0.34))
	var main := Node2D.new()
	root.add_child(main)
	current_scene = main
	var world: RefCounted = (load("res://scripts/world/world_data.gd") as GDScript).new(20260227)
	# a flat-ish stretch: pick the spawn column
	var spawn: Vector3i = world.call("find_spawn")
	var ground_z: int = int(world.call("get_top_solid_z", spawn.x, 0))
	var g := Ground.new()
	g.world = world
	g.x0 = spawn.x - 30
	g.x1 = spawn.x + 30
	g.z0 = ground_z - 12
	g.z1 = ground_z + 20
	main.add_child(g)
	entities = Node2D.new()
	main.add_child(entities)
	combat.set("world", world)
	combat.set("effects_root", entities)
	player = (load("res://tests/harness/stub_player.gd") as GDScript).new()
	player.call("set_tile_pos", Vector2(float(spawn.x) + 0.5, float(ground_z)))
	entities.add_child(player)
	pc = (load("res://scripts/combat/player_combat.gd") as GDScript).new()
	player.add_child(pc)
	atk = (load("res://scripts/combat/player_attack.gd") as GDScript).new()
	player.add_child(atk)
	var fx: Node = (load("res://scripts/combat/weapon_fx.gd") as GDScript).new()
	main.add_child(fx)
	fx.call("setup", atk)
	cam = Camera2D.new()
	cam.zoom = Vector2(4, 4)
	main.add_child(cam)
	await _wait(30)
	cam.global_position = player.global_position + Vector2(24, -20)
	var hud := CanvasLayer.new()
	main.add_child(hud)
	hud.add_child((load("res://scripts/combat/combat_hud.gd") as GDScript).new())
	var label := Label.new()
	label.position = Vector2(10, 8)
	label.add_theme_font_size_override("font_size", 22)
	hud.add_child(label)

	var ids: Array = ["copper_sword"]
	ids.append_array(catalog.call("ids"))
	for id: Variant in ids:
		var w: Dictionary = catalog.call("get_weapon", String(id))
		var rig: String = w["rig"]
		var feet: Vector2 = player.global_position
		var at := feet + Vector2(30.0, 0.0)
		if rig in ["shoot", "cast", "beam", "summon"]:
			at = feet + Vector2(80.0, -16.0)
		if rig == "whip":
			at = feet + Vector2(70.0, 0.0)
		var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
		s.set("max_hp", 99999)
		s.set("contact_damage", 0)
		s.set("knockback_resist", 1.0)
		entities.add_child(s)
		s.global_position = at
		s.set_physics_process(false)
		s.queue_redraw()
		pc.set("mana", 100.0)
		label.text = "%s  (%s)" % [String(w["name"]), rig]
		atk.call("force_attack", String(id), at + Vector2(0.0, -6.0))
		await physics_frame
		await physics_frame
		var use: float = float(w["use_time"])
		var t0: float = Time.get_ticks_msec() / 1000.0
		for i in MOMENTS.size():
			var when: float = maxf(use, 0.3) * float(MOMENTS[i])
			if rig in ["shoot", "cast", "summon"]:
				when = [0.05, 0.18, 0.35][i]
			while Time.get_ticks_msec() / 1000.0 - t0 < when:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(OUT + "%s_%d.png" % [String(id), i]))
		s.queue_free()
		for m in get_nodes_in_group("minions"):
			m.queue_free()
		await _wait(40)
	# HUD: hearts + stars, then the death screen
	cam.zoom = Vector2(2, 2)
	label.text = ""
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	combat.call("hit", pc, di.call("make", 45, 1))
	pc.set("mana", 47.0)
	await _wait(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "hud_hearts.png"))
	(pc.get("health") as Node).set("_invuln_left", 0.0)
	combat.call("hit", pc, di.call("make", 999, 1))
	await _wait(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "death.png"))
	print("[shots] done")
	quit()
