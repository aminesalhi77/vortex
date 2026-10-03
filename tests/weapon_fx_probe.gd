extends SceneTree
## Task 12 probe: every weapon plays its own animation sheets.
## Tests one weapon per (rig + set of sheets) group, so all kinds are covered
## without attacking with all 208. Prints sprite names WeaponFX doesn't know.
## Run: GODOT --headless --path . -s res://tests/weapon_fx_probe.gd

const EVENT_KEYS := {
	"swing": ["swing_fx", "slash_fx"],
	"thrust": ["thrust_fx", "stab_fx"],
	"slam": ["slam_fx", "shockwave_fx", "quake_fx"],
	"cast": ["cast_fx", "summon_fx", "portal_fx"],
	"muzzle": ["muzzle_fx", "flash_fx"],
	"trail": ["trail_fx"],
	"exhaust": ["exhaust_fx"],
	"beam": ["beam_fx", "ray_fx"],
	"nova": ["nova_fx", "ring_fx", "burst_fx"],
	"erupt": ["erupt_fx", "eruption_fx", "pillar_fx"],
	"hit": ["hit_fx", "impact_fx", "explosion_fx", "explode_fx"],
}

var _pass: int = 0
var _fail: int = 0
var main: Node
var combat: Node
var player: Node2D
var pc: Node2D
var atk: Node2D
var fx: Node
var cat: GDScript
var fx_script: Script
var proj_script: Script
var _seen: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label, ("  (" + extra + ")") if extra != "" else "")


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _on_child(n: Node) -> void:
	if n.get_script() == fx_script:
		var t: Texture2D = n.get("tex")
		if t != null:
			_seen.append(t.resource_path)
	if n.get_script() == proj_script:
		n.child_entered_tree.connect(_on_child)


func _sheet_key(w: Dictionary, event: String) -> String:
	var sheets: Dictionary = w["sheets"]
	for k: String in EVENT_KEYS[event]:
		if sheets.has(k):
			return k
	return ""


## Sheets this attack must play: [event key names actually in the catalog].
func _expected(w: Dictionary) -> Array:
	var ev: Array = []
	match String(w["rig"]):
		"swing":
			ev.append("swing")
			if bool(w["shockwave"]):
				ev.append("slam")
		"thrust":
			ev.append("thrust")
		"shoot":
			ev.append_array(["muzzle", "trail", "exhaust"])
		"cast":
			ev.append("cast")
		"nova":
			ev.append_array(["cast", "nova"])
		"eruption":
			ev.append_array(["cast", "erupt"])
		"beam":
			ev.append_array(["cast", "beam"])
		"summon":
			ev.append("cast")
	if String(w["rig"]) != "summon":
		ev.append("hit")
	var keys: Array = []
	for e: String in ev:
		var k := _sheet_key(w, e)
		if k != "":
			keys.append(k)
	return keys


func _run() -> void:
	print("== weapon_fx_probe (12) ==")
	cat = load("res://scripts/combat/weapon_catalog.gd")
	fx_script = load("res://scripts/combat/fx_sprite.gd")
	proj_script = load("res://scripts/combat/projectile.gd")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(90)
	combat = root.get_node("Combat")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	atk = player.get_node("PlayerAttack")
	fx = main.find_child("WeaponFX", true, false)
	_check("WeaponFX is in the main scene and attached to PlayerAttack", fx != null and atk.get("fx") == fx)
	if fx == null:
		_end()
		return
	var spawner: Node = main.find_child("EnemySpawner", true, false)
	if spawner != null:
		spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	var fx_root: Node = combat.call("root")
	fx_root.child_entered_tree.connect(_on_child)

	# unknown sprite names (not a failure: add them to WeaponFX.KEYS if they are effects)
	var unknown := {}
	for id: Variant in cat.call("ids"):
		for k: Variant in (fx.get_script() as GDScript).call("unknown_keys", cat.call("get_weapon", String(id))):
			unknown[k] = int(unknown.get(k, 0)) + 1
	if not unknown.is_empty():
		print("  WARN  sprite names WeaponFX doesn't use yet: ", unknown)

	# one weapon per (rig + sheet set) group
	var groups := {}
	for id: Variant in cat.call("ids"):
		var w: Dictionary = cat.call("get_weapon", String(id))
		var sig: String = String(w["rig"]) + ":" + ",".join(_expected(w))
		if not groups.has(sig):
			groups[sig] = String(id)
	print("  info  %d weapon groups to test" % groups.size())
	var feet: Vector2 = player.global_position
	var failed: Array = []
	for sig: String in groups:
		var id: String = groups[sig]
		var w: Dictionary = cat.call("get_weapon", id)
		var want: Array = _expected(w)
		if want.is_empty():
			continue
		var rig: String = w["rig"]
		var at := feet + Vector2(26.0, 0.0)
		if rig in ["shoot", "cast", "beam", "nova", "eruption"]:
			at = feet + Vector2(70.0, -30.0)
		if rig == "nova":
			at = feet + Vector2(30.0, -10.0)
		if rig == "whip":
			at = feet + Vector2(70.0, 0.0)
		if rig == "eruption":
			# Eruptions rise from the ground under the cursor: stand the target on
			# that ground (real terrain is rarely flat 70 px from the player).
			at = atk.call("_ground_below", feet + Vector2(70.0, -30.0))
		var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
		s.set("max_hp", 99999)
		s.set("contact_damage", 0)
		s.set("knockback_resist", 1.0)
		fx_root.add_child(s)
		s.global_position = at
		s.set_physics_process(false)
		_seen.clear()
		pc.set("mana", 100.0)
		atk.call("force_attack", id, at + Vector2(0.0, -5.0))
		await _wait(75)
		var miss: Array = []
		for k: String in want:
			var ok := false
			for p: String in _seen:
				if p.get_file().contains(k):
					ok = true
			if not ok:
				miss.append(k)
		if not miss.is_empty():
			failed.append("%s (%s) missing %s" % [id, rig, miss])
		s.queue_free()
		for m in get_nodes_in_group("minions"):
			m.queue_free()
		await _wait(5)
	_check("every weapon group plays its animation sheets (%d groups)" % groups.size(), failed.is_empty(), "; ".join(failed.slice(0, 4)))

	_seen.clear()
	var s2: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s2.set("max_hp", 9999)
	s2.set("contact_damage", 0)
	fx_root.add_child(s2)
	s2.global_position = feet + Vector2(24.0, 0.0)
	s2.set_physics_process(false)
	atk.call("force_attack", "copper_sword", s2.global_position + Vector2(0.0, -5.0))
	await _wait(40)
	_check("copper sword (no sheets) still works with drawn effects", _seen.is_empty() and int((s2.get("health") as Node).get("hp")) < 9999)
	s2.queue_free()
	await _wait(150)
	var left: int = 0
	for c in fx_root.get_children():
		if c.get_script() == fx_script:
			left += 1
	_check("finished animations free themselves", left == 0, str(left))
	_end()


func _end() -> void:
	print("WEAPON_FX_PROBE PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
