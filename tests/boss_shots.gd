extends SceneTree
## Screenshots of all 16 boss fights (task 14), for comparing with
## cline_tasks/reference/bosses/. Needs a real window (NOT --headless):
##   godot --path . -s res://tests/boss_shots.gd            (all bosses)
##   godot --path . -s res://tests/boss_shots.gd -- choir   (some)
## Output: res://screenshots_now/bosses/<id>_a.png (phase 1, mid-attack),
##         <id>_b.png (last phase), warning.png (the summon warning line).

const OUT := "res://screenshots_now/bosses/"
var _main: Node = null
var _bosses: Node = null
var _ids: Array = []
var _i: int = -1
var _f: int = 0
var _t: int = 0
var _boss: Node2D = null
var _warn: bool = false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var f := FileAccess.open("res://screenshots_now/.gdignore", FileAccess.WRITE)
	if f != null:
		f.close()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_ids = OS.get_cmdline_user_args()
	if _ids.is_empty():
		_ids = (load("res://scripts/bosses/boss_data.gd") as GDScript).call("ids")


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("[boss_shots] saved ", OUT + name + ".png")


func _keep_alive() -> void:
	var p: Node2D = _main.get("player")
	var pc: Node = p.get_node_or_null("PlayerCombat")
	if pc == null:
		return
	var h: Health = pc.get("health")
	if h.max_hp < 400:
		h.max_hp = 400
	if not h.dead:
		h.hp = h.max_hp
	var st: Node = p.get_node_or_null("StatusEffects")
	if st != null and bool(st.call("has", "unmade")):
		st.call("clear", "unmade")


func _process(_d: float) -> bool:
	_f += 1
	if _f < 90:
		return false
	if _bosses == null:
		_bosses = root.get_node("Bosses")
		var sp: Node = _main.find_child("EnemySpawner", true, false)
		if sp != null:
			sp.set("enabled", false)
		_bosses.call("begin_summon", "the_mouth", "shots")
		_t = 0
		_i = -1
		_warn = true
	_keep_alive()
	_t += 1
	if _warn:
		if _t == 40:
			_save("warning")
		if _t == 60:
			_bosses.set("pending", {})
			_warn = false
			_next()
		return false
	if _i >= _ids.size():
		print("[boss_shots] done")
		return true
	if _t == 260:
		_save(String(_ids[_i]) + "_a")
		var h: Health = _boss.get("health") if is_instance_valid(_boss) else null
		if h != null:
			var ph: Array = (_boss.get("data") as Dictionary)["phases"]
			var lo: float = float((ph[ph.size() - 1] as Array)[0])
			var info := DamageInfo.make(maxi(h.hp - int(h.max_hp * lo) + 5, 1), DamageInfo.Team.PLAYER)
			info.element = "_forward"
			h.set("locked", false)
			h.take_damage(info)
	if _t == 470:
		_save(String(_ids[_i]) + "_b")
		if is_instance_valid(_boss):
			_boss.queue_free()
		for e in get_nodes_in_group("enemies"):
			e.queue_free()
		for e in get_nodes_in_group("boss_parts"):
			e.queue_free()
		_bosses.set("active", null)
		var st: Node = (_main.get("player") as Node).get_node_or_null("StatusEffects")
		if st != null:
			st.call("clear_fight")
		_bosses.call("restore_erased_now")
		_next()
	return false


func _next() -> void:
	_i += 1
	_t = 0
	if _i < _ids.size():
		_boss = _bosses.call("spawn_boss", String(_ids[_i]))
