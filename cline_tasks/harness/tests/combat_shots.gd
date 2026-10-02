extends SceneTree
## Screenshots of the combat system in the real game, for the visual check of
## tasks 11C and 12. Needs a window (NOT --headless):
##   GODOT --path . -s res://tests/combat_shots.gd
## Writes res://screenshots_now/combat_<weapon>_<0..2>.png, combat_hud.png and
## combat_death.png. Compare with cline_tasks/reference/combat/.

const OUT := "res://screenshots_now/"
const RIGS := ["swing", "thrust", "shoot", "cast", "beam", "nova", "eruption", "summon", "whip"]
const LEFT_IDS := ["ember_blade", "abyss_rapier", "pyre_longbow", "bone_pistol", "storm_staff", "magma_tome",
	"coral_whip", "sun_censer"]
const EXTRA := ["shard_sword", "wildwood_halberd", "solar_warhammer", "ember_chakram", "skybreak_meteor_staff",
	"hoarfrost_grimoire", "volt_scroll", "sun_censer", "dawn_launcher", "hollow_orb", "verdant_runestone"]

var main: Node
var combat: Node
var player: Node2D
var pc: Node2D
var atk: Node2D
var cam: Camera2D
var label: Label


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("[combat_shots] saved ", OUT + name + ".png")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var gi := FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
	if gi != null:
		gi.close()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(90)
	combat = root.get_node("Combat")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	atk = player.get_node("PlayerAttack")
	var spawner: Node = main.find_child("EnemySpawner", true, false)
	if spawner != null:
		spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	cam = Camera2D.new()
	cam.zoom = Vector2(3.0, 3.0)
	main.add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 50
	main.add_child(layer)
	label = Label.new()
	label.position = Vector2(12.0, 90.0)
	label.add_theme_font_size_override("font_size", 20)
	layer.add_child(label)
	await _wait(10)

	var cat: GDScript = load("res://scripts/combat/weapon_catalog.gd")
	var ids: Array = ["copper_sword"]
	for rig: String in RIGS:
		var id: String = cat.call("find", rig)
		if id != "" and not ids.has(id):
			ids.append(id)
	# Families whose look differs inside one rig (only the ids your catalog has).
	for id: String in EXTRA:
		if bool(cat.call("is_weapon", id)) and not ids.has(id):
			ids.append(id)
	for id: String in ids:
		await _shoot_weapon(cat, id, 1.0)
	# Aiming left: weapons must flip, never hang upside down.
	for id: String in LEFT_IDS:
		if bool(cat.call("is_weapon", id)):
			await _shoot_weapon(cat, id, -1.0)

	cam.zoom = Vector2(2.0, 2.0)
	label.text = ""
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	combat.call("hit", pc, di.call("make", 45, 1))
	pc.set("mana", 47.0)
	await _wait(10)
	await _save("combat_hud")
	(pc.get("health") as Node).set("_invuln_left", 0.0)
	combat.call("hit", pc, di.call("make", 9999, 1))
	await _wait(20)
	await _save("combat_death")
	print("[combat_shots] done: compare screenshots_now/combat_*.png with cline_tasks/reference/combat/")
	quit()


func _shoot_weapon(cat: GDScript, id: String, side: float) -> void:
	var w: Dictionary = cat.call("get_weapon", id)
	if w.is_empty():
		return
	var rig: String = w["rig"]
	var feet: Vector2 = player.global_position
	cam.global_position = feet + Vector2(30.0 * side, -24.0)
	var at := feet + Vector2(30.0 * side, 0.0)
	if rig in ["shoot", "cast", "beam", "summon", "eruption"]:
		at = feet + Vector2(80.0 * side, -16.0)
	if rig == "whip":
		at = feet + Vector2(70.0 * side, 0.0)
	if rig == "eruption":
		# Eruptions rise from the ground under the target: stand it on the ground.
		at = atk.call("_ground_below", feet + Vector2(40.0 * side, -16.0))
	var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s.set("max_hp", 99999)
	s.set("contact_damage", 0)
	s.set("knockback_resist", 1.0)
	(combat.call("root") as Node).add_child(s)
	s.global_position = at
	s.set_physics_process(false)
	pc.set("mana", 100.0)
	label.text = "%s  (%s)" % [String(w["name"]), rig]
	atk.call("force_attack", id, at + Vector2(0.0, -6.0))
	await physics_frame
	await physics_frame
	var t0: float = Time.get_ticks_msec() / 1000.0
	var use: float = maxf(float(w["use_time"]), 0.3)
	var moments: Array = [use * 0.15, use * 0.45, use * 0.8]
	if rig in ["shoot", "cast", "summon"]:
		moments = [0.05, 0.18, 0.35]
	if bool(w.get("from_sky", false)):
		moments = [0.2, 0.45, 0.7]   # meteors and rain fall from 300 px up
	for i in moments.size():
		while Time.get_ticks_msec() / 1000.0 - t0 < float(moments[i]):
			await process_frame
		await _save("combat_%s%s_%d" % [id, "_left" if side < 0.0 else "", i])
	s.queue_free()
	for m in get_nodes_in_group("minions"):
		m.queue_free()
	await _wait(40)
